#!/usr/bin/env python3
"""Build local and CI packages in isolation using the Godot 4.7.2 editor."""

import argparse
import copy
import hashlib
import json
import os
from pathlib import Path
import plistlib
import re
import secrets
import shutil
import subprocess
import sys
import tempfile
import zipfile

ROOT = Path(__file__).resolve().parents[1]
VERSION = "4.7.2.stable"
ARCHIVE_SHA256 = "f298490b8d44d934be425a5a65a51bf15f422428b229a06a6e11d9ffea248011"
TEMPLATES = {"mac": "macos.zip", "android": "android_debug.apk", "ios": "ios.zip"}
APP_SUPPORT = Path("Library/Application Support/Godot")
PLAYTEST_ID = "org.turingpath.game.playtest"
COMMAND_TIMEOUT = int(os.environ.get("GODOT_COMMAND_TIMEOUT", "600"))


def default_godot_bin():
    if os.environ.get("GODOT_BIN"):
        return Path(os.environ["GODOT_BIN"])
    if sys.platform == "darwin":
        return Path("/Applications/Godot.app/Contents/MacOS/Godot")
    found = shutil.which("godot")
    return Path(found) if found else Path("godot")


def godot_dirs(home):
    if sys.platform == "darwin":
        base = home / APP_SUPPORT
        return base, base
    return home / ".config/godot", home / ".local/share/godot"


def playtest_key_dir():
    if sys.platform == "darwin":
        return Path.home() / "Library/Application Support/Turing Path/Android Playtest"
    return Path.home() / ".local/share/turing-path/android-playtest"


def resolve_android_sdk():
    configured = os.environ.get("ANDROID_HOME") or os.environ.get("ANDROID_SDK_ROOT")
    if configured:
        sdk = Path(configured).expanduser().resolve()
    elif sys.platform == "darwin":
        sdk = (Path.home() / "Library/Android/sdk").resolve()
    else:
        default = Path("/usr/local/lib/android/sdk")
        sdk = default if default.exists() else (Path.home() / "Android/Sdk").resolve()
    if not sdk.is_dir():
        raise SystemExit(f"Android SDK not found at {sdk}. Set ANDROID_HOME or ANDROID_SDK_ROOT.")
    return sdk


def _version_sort_key(path):
    parts = re.split(r"[.-]", path.parent.name)
    return tuple((0, int(part)) if part.isdigit() else (1, part) for part in parts)


def find_apk_tools(sdk):
    """Use one build-tools installation with 16 KiB zipalign support."""
    candidates = (sdk / "build-tools").glob("*/apksigner")
    for signer in sorted(candidates, key=_version_sort_key, reverse=True):
        major = signer.parent.name.split(".")[0]
        aligner = signer.with_name("zipalign")
        if major.isdecimal() and int(major) >= 35 and signer.is_file() and aligner.is_file():
            return signer, aligner
    raise SystemExit("Install Android SDK build-tools 35 or newer with zipalign and apksigner.")


def resolve_java_home():
    configured = os.environ.get("JAVA_HOME") or os.environ.get("JAVA_HOME_17_X64")
    if configured:
        java = Path(configured).expanduser().resolve()
    elif sys.platform == "darwin":
        java = Path("/opt/homebrew/opt/openjdk@17/libexec/openjdk.jdk/Contents/Home").resolve()
    else:
        java_bin = shutil.which("java")
        if not java_bin:
            raise SystemExit("Java 17 JDK not found. Set JAVA_HOME.")
        java = Path(java_bin).resolve().parents[1]
    if not (java / "bin/java").is_file() or not (java / "bin/keytool").is_file():
        raise SystemExit(f"JDK binaries (java/keytool) not found under {java}. Set JAVA_HOME to a JDK 17 installation.")
    return java


def release_signing_from_env():
    """Return (godot_env, distinct_key_password) if release signing env vars are set."""
    required = (
        "GODOT_ANDROID_KEYSTORE_RELEASE_PATH",
        "GODOT_ANDROID_KEYSTORE_RELEASE_USER",
        "GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD",
    )
    values = {
        "GODOT_ANDROID_KEYSTORE_RELEASE_PATH": os.environ.get("GODOT_ANDROID_KEYSTORE_RELEASE_PATH", "").strip(),
        "GODOT_ANDROID_KEYSTORE_RELEASE_USER": os.environ.get("GODOT_ANDROID_KEYSTORE_RELEASE_USER", "").strip(),
        "GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD": os.environ.get("GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD", "").rstrip("\r\n"),
    }
    present = [name for name in required if values[name]]
    if not present:
        return None
    missing = [name for name in required if not values[name]]
    if missing:
        raise SystemExit(f"Incomplete Android release signing environment. Missing: {', '.join(missing)}")
    keystore = Path(values["GODOT_ANDROID_KEYSTORE_RELEASE_PATH"]).expanduser().resolve()
    if not keystore.is_file():
        raise SystemExit(f"Android release keystore file not found at {keystore}.")
    values["GODOT_ANDROID_KEYSTORE_RELEASE_PATH"] = str(keystore)
    key_password = os.environ.get("GODOT_ANDROID_KEYSTORE_RELEASE_KEY_PASSWORD", "").rstrip("\r\n")
    distinct_key_password = key_password if key_password and key_password != values["GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD"] else None
    return values, distinct_key_password


EXCLUDED_ART = {
    "turing-sit.png", "sprites.png", "turing-leap-frames.png", "turing-walk-frames.png",
    "turing-hop.png", "blanket.svg", "exit.svg", "flag.svg", "plant.svg",
}


def _replace_section_options(presets, section_header, options):
    pattern = re.compile(rf"(?ms)^({re.escape(section_header)}\r?\n.*?)(?=^\[|\Z)")
    match = pattern.search(presets)
    if not match:
        raise SystemExit(f"Missing export preset section {section_header}")
    block = match.group(1)
    for key, value in options.items():
        block, count = re.subn(rf"(?m)^{re.escape(key)}=.*$", lambda _, k=key, v=value: f"{k}={v}", block)
        if count != 1:
            raise SystemExit(f"Expected exactly one setting for {key} in {section_header}")
    return presets[:match.start(1)] + block + presets[match.end(1):]


def public_config(src):
    """Only validated client settings may enter an explicitly connected package."""
    config = src / "connected_play.json"
    try:
        values = json.loads(config.read_text())
    except (OSError, ValueError):
        raise SystemExit("Supply a valid connected_play.json to build with --connected.") from None
    allowed = {"supabase_url", "supabase_publishable_key", "google_web_client_id",
               "privacy_url", "account_deletion_url", "apple_sign_in", "achievement_ids"}
    if not isinstance(values, dict) or values.keys() - allowed:
        raise SystemExit("Unrecognized connected_play.json fields. Never embed server credentials.")
    for name in allowed - {"achievement_ids", "apple_sign_in"}:
        if not isinstance(values.get(name, ""), str):
            raise SystemExit(f"Invalid {name}")
    if not isinstance(values.get("apple_sign_in", False), bool):
        raise SystemExit("apple_sign_in must be boolean")
    if not re.fullmatch(r"https://[a-z0-9-]+(?:\.[a-z0-9-]+)+/?", values.get("supabase_url", "")):
        raise SystemExit("Expected an HTTPS Supabase project origin.")
    key = values.get("supabase_publishable_key", "")
    if not re.fullmatch(r"sb_publishable_[A-Za-z0-9_-]{20,}", key) or "REPLACE_ME" in key:
        raise SystemExit("Provide a Supabase publishable key. Secret keys are forbidden.")
    for field in ("privacy_url", "account_deletion_url"):
        if values.get(field) and not re.fullmatch(r"https://[a-zA-Z0-9.-]+(?:/[a-zA-Z0-9./_-]*)?", values[field]):
            raise SystemExit(f"Invalid public HTTPS URL for {field}.")
    client = values.get("google_web_client_id", "")
    if client and not re.fullmatch(r"[0-9]+-[A-Za-z0-9_-]+\.apps\.googleusercontent\.com", client):
        raise SystemExit("Invalid Google Web client ID.")
    ids = values.get("achievement_ids", {})
    if not isinstance(ids, dict) or ids.keys() - {"ios", "android"}:
        raise SystemExit("Invalid achievement platforms.")
    names = set(re.findall(r'"id":\s*"([a-z0-9_]+)"', (src / "core/achievements.gd").read_text()))
    for mapping in ids.values():
        if not isinstance(mapping, dict) or mapping.keys() - names or any(
            not isinstance(v, str) or not re.fullmatch(r"[A-Za-z0-9_.-]{0,160}", v)
            or v.startswith(("sb_secret_", "eyJ")) for v in mapping.values()
        ):
            raise SystemExit("Invalid achievement mapping.")
    return values


def stage_connected(src, dest, target, app_id):
    values = public_config(src)
    if target == "ios":
        if not values.get("apple_sign_in"):
            raise SystemExit("Connected iOS builds require apple_sign_in and a built TuringApple plugin.")
        paths = ["ios/plugins/TuringApple/TuringApple." + ext for ext in ("gdip", "a")]
    elif target == "android":
        if not re.fullmatch(r"[1-9][0-9]{0,19}", app_id) or not values.get("google_web_client_id"):
            raise SystemExit("Set a numeric Play Games APP_ID and a Google Web client ID.")
        paths = ["addons/turing_android/" + name for name in (
            "plugin.cfg", "export_plugin.gd", "bin/debug/TuringAndroid-debug.aar",
            "bin/release/TuringAndroid-release.aar")]
    else:
        raise SystemExit("Choose one connected platform per build.")
    for relative in paths:
        if not (src / relative).is_file():
            raise SystemExit(f"Build the native plugin first. Missing {relative}.")
        (dest / relative).parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(src / relative, dest / relative)
    (dest / "connected_play.json").write_text(json.dumps(values))


def stage(src, dest, playtest_build=None, android_universal=False,
          release_build=None, version_name=None, android_signed=True,
          android_aab=None, play_games_app_id=None, connected_target=None):
    # Allow-list only runtime files. Do not copy the editor's .godot data,
    # export credentials, user saves, conflict copies, tests or editor plugins.
    runtime_exts = {".gd", ".uid", ".tscn", ".tres", ".res", ".gdshader", ".import", ".svg", ".png", ".ttf", ".wav", ".ogg"}
    for folder in ("core", "services", "game", "journey", "art", "audio", "data", "shaders", "theme", "ui"):
        folder_path = src / folder
        if not folder_path.exists():
            continue
        for path in folder_path.rglob("*"):
            if path.suffix not in runtime_exts:
                continue
            if folder == "art" and (path.name in EXCLUDED_ART or path.name.removesuffix(".import") in EXCLUDED_ART):
                continue
            target = dest / path.relative_to(src)
            target.parent.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(path, target)
    app_id = (play_games_app_id or os.environ.get("TURING_PLAY_GAMES_APP_ID", "")).strip()
    if connected_target:
        if connected_target == "android" and not android_aab:
            raise SystemExit("Connected Android requires a Gradle AAB.")
        stage_connected(src, dest, connected_target, app_id)
    data = [src / "levels" / name for name in ("opening.json", "journey.json", "routes.json", "examples.json")]
    data += [p for p in (src / "levels/edits").glob("level_*.json") if re.fullmatch(r"level_\d{3,4}\.json", p.name)]
    data += list((src / "art/type").glob("OFL-*.txt"))
    for path in data:
        target = dest / path.relative_to(src)
        target.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(path, target)
    config = (src / "project.godot").read_text()
    if "textures/vram_compression/import_etc2_astc" not in config:
        config = config.replace("[rendering]", "[rendering]\ntextures/vram_compression/import_etc2_astc=true")
    config = re.sub(r"(?ms)^\[editor_plugins\].*?(?=^\[|\Z)", "", config)
    if connected_target == "android":
        config = config.rstrip() + '\n\n[editor_plugins]\n\nenabled=PackedStringArray("res://addons/turing_android/plugin.cfg")\n'
    (dest / "project.godot").write_text(config)
    presets = (src / "export_presets.cfg").read_text()
    if connected_target:
        number = 2 if connected_target == "ios" else 3
        section = f"[preset.{number}]"
        start = presets.index(section)
        presets = presets[:start] + presets[start:].replace(
            'include_filter="', 'include_filter="connected_play.json,', 1)
        if connected_target == "ios":
            presets = presets.replace("[preset.2.options]", "[preset.2.options]\nplugins/TuringApple=true")

    # The exporter requires a value even in project-only mode. Strip this
    # staging token from the generated Xcode files before delivery.
    presets = presets.replace('application/app_store_team_id=""', 'application/app_store_team_id="UNASSIGNED"')
    presets = presets.replace('adaptive_foreground_432x432="res://art/app-icon.png"',
                              'adaptive_foreground_432x432="res://art/android-icon.png"')
    android_options = {
        "architectures/armeabi-v7a": str(android_universal).lower(),
        "package/signed": str(android_signed).lower(),
    }
    if android_aab:
        aab_options = {
            "version/code": str(android_aab),
        }
        if version_name:
            aab_options["version/name"] = json.dumps(version_name)
        if connected_target == "android":
            aab_options["turing_android/play_games_app_id"] = json.dumps(app_id)
        presets = _replace_section_options(presets, "[preset.3.options]", aab_options)
    else:
        if playtest_build:
            # Give phone playtests their own save directory and update stream.
            android_options.update({
                "package/unique_name": json.dumps(PLAYTEST_ID),
                "package/name": '"Turing Path Playtest"',
                "version/code": str(playtest_build),
                "version/name": json.dumps(version_name or f"1.0.0-playtest.{playtest_build}"),
            })
        elif release_build:
            android_options.update({
                "version/code": str(release_build),
                "version/name": json.dumps(version_name or "1.0.0"),
            })
        elif version_name:
            android_options["version/name"] = json.dumps(version_name)
        presets = _replace_section_options(presets, "[preset.1.options]", android_options)
    (dest / "export_presets.cfg").write_text(presets)
    audio = [p.relative_to(src).as_posix() for p in (src / "art/foley").glob("*.wav")]
    audio += [p.relative_to(src).as_posix() for p in (src / "art/music").glob("*.ogg")]
    assets = [p.relative_to(src).as_posix() for p in data] + audio + ["art/type/Godot-notices.txt"]
    if connected_target:
        assets.append("connected_play.json")
    return assets


def install_android_source(destination, project_dir):
    build_dir = project_dir / "android/build"
    build_dir.mkdir(parents=True, exist_ok=True)
    with zipfile.ZipFile(destination / "android_source.zip") as archive:
        archive.extractall(build_dir)
    (build_dir / "gradlew").chmod(0o755)
    (build_dir / ".gdignore").touch()
    (build_dir.parent / ".build_version").write_text(VERSION)


def prepare_templates(source, destination, platforms, android_release=False, android_aab=False, project_dir=None):
    destination.mkdir(parents=True, exist_ok=True)
    templates = dict(TEMPLATES)
    if android_aab:
        templates["android"] = "android_source.zip"
    elif android_release:
        templates["android"] = "android_release.apk"
    if source.is_dir():
        for target in platforms:
            name = templates[target]
            src_template = source / name
            if not src_template.is_file():
                raise SystemExit(f"Missing export template {name} in {source}")
            shutil.copyfile(src_template, destination / name)
        if android_aab and project_dir is not None:
            install_android_source(destination, project_dir)
        return
    with source.open("rb") as stream:
        checksum = hashlib.sha256()
        for block in iter(lambda: stream.read(1024 * 1024), b""):
            checksum.update(block)
    if checksum.hexdigest() != ARCHIVE_SHA256:
        raise SystemExit("Expected the official Godot 4.7.2 standard export templates archive.")
    with zipfile.ZipFile(source) as archive:
        for target in platforms:
            name = templates[target]
            with archive.open("templates/" + name) as entry, (destination / name).open("wb") as output:
                shutil.copyfileobj(entry, output)
    if android_aab and project_dir is not None:
        install_android_source(destination, project_dir)


def check_assets(filenames, expected):
    missing = [path for path in expected if path.encode() not in filenames]
    if missing:
        raise SystemExit(f"Missing resources in package: {missing}")


def compress_apk_textures(source, destination):
    """Deflate Godot's stored ETC2 textures before zipalign and APK signing."""
    with zipfile.ZipFile(source) as original, zipfile.ZipFile(destination, "w") as packed:
        for entry in original.infolist():
            info = copy.copy(entry)  # Writing a ZipInfo updates its offsets and CRC.
            if (entry.compress_type == zipfile.ZIP_STORED
                    and entry.filename.startswith("assets/.godot/imported/")
                    and entry.filename.endswith(".etc2.ctex")):
                packed.writestr(info, original.read(entry), zipfile.ZIP_DEFLATED, compresslevel=9)
            else:
                # Retain the storage method of native libraries, resources and other assets.
                with original.open(entry) as src, packed.open(info, "w") as dst:
                    shutil.copyfileobj(src, dst)


def playtest_signing(java):
    """Reuse a test-only key across installs without touching the SDK debug key."""
    folder = playtest_key_dir()
    folder.mkdir(mode=0o700, parents=True, exist_ok=True)
    key = folder / "playtest.keystore"
    password = folder / "playtest.pass"
    alias = "turing-playtest"
    if key.exists() != password.exists():
        raise SystemExit(f"Incomplete signing files. Restore the original pair in {folder}.")
    if not key.exists():
        secret = secrets.token_urlsafe(32)
        with tempfile.TemporaryDirectory(dir=folder) as tmp:
            generated = Path(tmp) / key.name
            subprocess.run([java / "bin/keytool", "-genkeypair", "-keystore", generated,
                            "-alias", alias, "-storetype", "PKCS12", "-storepass:env", "TP_PASS",
                            "-keyalg", "RSA", "-keysize", "3072", "-validity", "10000",
                            "-dname", "CN=Turing Path Playtest"],
                           env={"TP_PASS": secret, "JAVA_HOME": str(java)}, check=True, timeout=60)
            generated.chmod(0o600)
            with password.open("x") as out:
                password.chmod(0o600)
                out.write(secret)
            generated.rename(key)
    return {"GODOT_ANDROID_KEYSTORE_RELEASE_PATH": str(key),
            "GODOT_ANDROID_KEYSTORE_RELEASE_USER": alias,
            "GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD": password.read_text().strip()}


def configure_xcode(ios, connected=False, game_center=False):
    # Read the actual library slices. Some Godot distributions advertise a
    # universal simulator library but ship only x86_64 in that directory.
    framework = ios / "TuringPath.xcframework"
    project = ios / "TuringPath.xcodeproj/project.pbxproj"
    catalog = plistlib.loads((framework / "Info.plist").read_bytes())
    for library in catalog["AvailableLibraries"]:
        if library.get("SupportedPlatformVariant") != "simulator":
            continue
        archive = framework / library["LibraryIdentifier"] / library["LibraryPath"]
        slices = subprocess.check_output(["/usr/bin/lipo", "-archs", archive], text=True).split()
        if slices == ["x86_64"]:
            setting = 'ARCHS = "arm64";'
            project.write_text(project.read_text().replace(
                setting, setting + '\n\t\t\t\t"ARCHS[sdk=iphonesimulator*]" = "x86_64";'))
    # The game uses no camera, microphone or photo picker.
    path = ios / "TuringPath/TuringPath-Info.plist"
    info = plistlib.loads(path.read_bytes())
    for name in ("NSCameraUsageDescription", "NSPhotoLibraryUsageDescription", "NSMicrophoneUsageDescription"):
        if info.get(name) == "":
            del info[name]
    path.write_bytes(plistlib.dumps(info, sort_keys=False))
    # Godot already references this resource. Merge its required-reason APIs
    # with the app declarations, without replacing Apple's project structure.
    privacy = ios / "PrivacyInfo.xcprivacy"
    if not privacy.is_file() or "PrivacyInfo.xcprivacy in Resources" not in project.read_text():
        raise SystemExit("The iOS export is missing its target privacy manifest.")
    manifest = plistlib.loads(privacy.read_bytes())
    app = plistlib.loads((ROOT / "ios/PrivacyInfo.xcprivacy").read_bytes())
    apis = {}
    for entry in manifest.get("NSPrivacyAccessedAPITypes", []) + app["NSPrivacyAccessedAPITypes"]:
        if entry.get("NSPrivacyAccessedAPIType"):
            apis.setdefault(entry["NSPrivacyAccessedAPIType"], set()).update(entry["NSPrivacyAccessedAPITypeReasons"])
    app["NSPrivacyAccessedAPITypes"] = [
        {"NSPrivacyAccessedAPIType": api, "NSPrivacyAccessedAPITypeReasons": sorted(reasons)}
        for api, reasons in apis.items()]
    if connected:
        if "TuringApple" not in project.read_text():
            raise SystemExit("Native Apple integration is absent from the Xcode target.")
        entitlements = ios / "TuringPath/TuringPath.entitlements"
        rights = plistlib.loads(entitlements.read_bytes())
        rights["com.apple.developer.applesignin"] = ["Default"]
        if game_center:
            if "GameKit.framework" not in project.read_text():
                raise SystemExit("Missing GameKit framework in connected target.")
            rights["com.apple.developer.game-center"] = True
        entitlements.write_bytes(plistlib.dumps(rights))
    else:
        app["NSPrivacyCollectedDataTypes"] = []
    privacy.write_bytes(plistlib.dumps(app, sort_keys=False))


def default_apk_name(args):
    if args.android_apk_name:
        return args.android_apk_name
    if args.debug_playtest:
        return "TuringPath-playtest-debug.apk"
    if args.android_playtest:
        return "TuringPath-playtest-unsigned.apk" if args.android_unsigned else "TuringPath-playtest.apk"
    if args.android_release:
        return "TuringPath-release-unsigned.apk" if args.android_unsigned else "TuringPath-release.apk"
    return "TuringPath-debug.apk"


def build(args, temp):
    godot_bin = default_godot_bin()
    if not godot_bin.is_file() and shutil.which(str(godot_bin)) is None:
        raise SystemExit(f"Godot binary not found at {godot_bin}. Set GODOT_BIN to the Godot 4.7.2 editor executable.")

    home, project, output = temp / "home", temp / "project", args.output.resolve()
    default_lang = "en_US.UTF-8" if sys.platform == "darwin" else "C.UTF-8"
    env = {"HOME": str(home), "PATH": "/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin",
           "LANG": os.environ.get("LANG", default_lang),
           "TMPDIR": str(temp) + "/", "GODOT_SILENCE_ROOT_WARNING": "1"}
    if sys.platform != "darwin":
        env["XDG_CONFIG_HOME"] = str(home / ".config")
        env["XDG_DATA_HOME"] = str(home / ".local/share")
        env["XDG_CACHE_HOME"] = str(home / ".cache")

    platforms = args.platforms
    config_dir, data_dir = godot_dirs(home)
    config_dir.mkdir(parents=True, exist_ok=True)
    data_dir.mkdir(parents=True, exist_ok=True)

    is_android_release_template = bool(args.android_playtest or args.android_release) and not args.debug_playtest
    external_signing = None
    distinct_key_password = None
    if "android" in platforms and (is_android_release_template or args.android_aab) and not args.android_unsigned:
        env_signing = release_signing_from_env()
        if env_signing is not None:
            external_signing, distinct_key_password = env_signing
        elif args.android_release or args.android_aab:
            raise SystemExit(
                "Signed Android release/AAB builds require GODOT_ANDROID_KEYSTORE_RELEASE_PATH, "
                "GODOT_ANDROID_KEYSTORE_RELEASE_USER, and GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD "
                "(or pass --android-unsigned for an unsigned dry-run APK)."
            )

    prepare_templates(
        args.templates,
        data_dir / "export_templates" / VERSION,
        platforms,
        android_release=is_android_release_template,
        android_aab=bool(args.android_aab),
        project_dir=project,
    )
    assets = stage(
        ROOT,
        project,
        playtest_build=args.android_playtest,
        android_universal=args.android_universal,
        release_build=args.android_release,
        version_name=args.version_name,
        android_signed=False,  # Direct APKs are signed after compression. AAB uses its own preset.
        android_aab=args.android_aab,
        play_games_app_id=args.play_games_app_id,
        connected_target=platforms[0] if args.connected else None,
    )

    def run(*command, extra_env=None):
        run_env = env if not extra_env else {**env, **extra_env}
        result = subprocess.run(command, env=run_env, cwd=temp, capture_output=True, text=True, timeout=COMMAND_TIMEOUT)
        log = result.stdout + result.stderr
        if result.returncode or "ERROR:" in log:
            for key in ("GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD", "TP_KEYSTORE_PASS", "TP_KEY_PASS"):
                if run_env.get(key):
                    log = log.replace(run_env[key], "[redacted]")
            raise SystemExit(log + f"\n{command[0]} exited with status {result.returncode}")

    def godot(*godot_args, extra_env=None):
        run(godot_bin, "--headless", "--path", project, *godot_args, extra_env=extra_env)

    sdk = None
    java = None
    signer = None
    if "android" in platforms:
        sdk = resolve_android_sdk()
        java = resolve_java_home()
        if not args.android_aab:
            signer, zipalign = find_apk_tools(sdk)
        env.update(JAVA_HOME=str(java), ANDROID_HOME=str(sdk), ANDROID_USER_HOME=str(home / ".android"))
        env["PATH"] = str(java / "bin") + ":" + env["PATH"]
        (config_dir / "editor_settings-4.7.tres").write_text(
            '[gd_resource type="EditorSettings" format=3]\n\n[resource]\n'
            f'export/android/java_sdk_path = {json.dumps(str(java))}\n'
            f'export/android/android_sdk_path = {json.dumps(str(sdk))}\n')

    print("Importing the isolated copy…", flush=True)
    # Build .godot/global_script_class_cache.cfg before invoking SceneTree scripts
    # that instantiate [autoload] singletons referencing class_name types.
    godot("--import")
    godot("--script", ROOT / "tools/package_notices.gd")
    godot("--import")
    output.mkdir(parents=True, exist_ok=True)
    notices = output / "Licenses"
    notices.mkdir(exist_ok=True)
    for text in (project / "art/type").glob("*.txt"):
        shutil.copyfile(text, notices / text.name)

    if "mac" in platforms:
        app = temp / "Turing Path.app"
        print("Exporting universal Mac app…", flush=True)
        godot("--export-release", "macOS", app)
        run("/usr/bin/codesign", "--verify", "--deep", "--strict", app)
        check_assets(next((app / "Contents/Resources").glob("*.pck")).read_bytes(), assets)
        run(next((app / "Contents/MacOS").iterdir()), "--headless", "--quit-after", "5")
        run("/usr/bin/ditto", "-c", "-k", "--keepParent", app, output / "TuringPath-Mac.zip")
        shutil.copytree(app, output / app.name, symlinks=True)

    if "android" in platforms:
        if args.android_aab:
            if distinct_key_password is not None:
                raise SystemExit("--android-aab requires the keystore password and key password to match (PKCS12 recommended).")
            aab = temp / "TuringPath-release.aab"
            print(f"Exporting Android Play Store AAB build {args.android_aab}…", flush=True)
            godot("--export-release", "Android Play Store (AAB)", aab, extra_env=external_signing)
            run(java / "bin/jarsigner", "-verify", aab)
            with zipfile.ZipFile(aab) as bundle:
                check_assets("\n".join(bundle.namelist()).encode(), assets)
                abis = {name.split("/")[2] for name in bundle.namelist()
                        if name.startswith("base/lib/") and name.endswith("/libgodot_android.so")}
                expected = {"arm64-v8a", "armeabi-v7a"}
                if abis != expected:
                    raise SystemExit(f"Unexpected Android runtimes in AAB: {sorted(abis)}")
                print(f"AAB size {aab.stat().st_size / 1_000_000:.1f} MB ({', '.join(sorted(abis))})")
            shutil.copyfile(aab, output / aab.name)
        else:
            original = temp / "original.apk"
            packed = temp / "compressed.apk"
            apk = temp / "aligned.apk"
            mode = "--export-release" if is_android_release_template else "--export-debug"
            print(f"Exporting Android APK ({mode})…", flush=True)
            godot(mode, "Android", original)
            compress_apk_textures(original, packed)
            run(zipalign, "-P", "16", "4", packed, apk)
            saved = original.stat().st_size - apk.stat().st_size
            print(f"Lossless APK compression saved {saved / 1_000_000:.1f} MB", flush=True)

            if args.android_unsigned:
                print("Unsigned dry run. This APK cannot be installed directly.", flush=True)
            else:
                if args.android_playtest or args.android_release:
                    signing = external_signing or playtest_signing(java)
                    key = signing["GODOT_ANDROID_KEYSTORE_RELEASE_PATH"]
                    alias = signing["GODOT_ANDROID_KEYSTORE_RELEASE_USER"]
                    password = signing["GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD"]
                else:
                    # Ordinary debug builds use a disposable identity, separate from Playtest.
                    key = temp / "debug.keystore"
                    alias = "androiddebugkey"
                    password = secrets.token_urlsafe(32)
                    run(java / "bin/keytool", "-genkeypair", "-keystore", key,
                        "-alias", alias, "-storetype", "PKCS12", "-storepass:env", "TP_KEYSTORE_PASS",
                        "-keyalg", "RSA", "-keysize", "2048", "-validity", "10000",
                        "-dname", "CN=Android Debug,O=Android,C=US",
                        extra_env={"TP_KEYSTORE_PASS": password})
                run(signer, "sign", "--ks", key, "--ks-key-alias", alias,
                    "--ks-pass", "env:TP_KEYSTORE_PASS", "--key-pass", "env:TP_KEY_PASS", apk,
                    extra_env={"TP_KEYSTORE_PASS": password, "TP_KEY_PASS": distinct_key_password or password})
                run(signer, "verify", apk)
            run(zipalign, "-c", "-P", "16", "4", apk)

            with zipfile.ZipFile(original) as source, zipfile.ZipFile(apk) as package:
                for entry in source.infolist():
                    result = package.getinfo(entry.filename)
                    if (result.file_size, result.CRC) != (entry.file_size, entry.CRC):
                        raise SystemExit(f"Changed content in APK: {entry.filename}")
                corrupt = package.testzip()
                if corrupt:
                    raise SystemExit(f"Corrupt APK entry: {corrupt}")
                check_assets("\n".join(package.namelist()).encode(), assets)
                abis = {name.split("/")[1] for name in package.namelist()
                        if name.startswith("lib/") and name.endswith("/libgodot_android.so")}
                expected = {"arm64-v8a", "armeabi-v7a"} if args.android_universal else {"arm64-v8a"}
                if abis != expected:
                    raise SystemExit(f"Unexpected Android runtimes in APK: {sorted(abis)}")
                print(f"APK size {apk.stat().st_size / 1_000_000:.1f} MB ({', '.join(sorted(abis))})")
            shutil.copyfile(apk, output / default_apk_name(args))
    if "ios" in platforms:
        ios = temp / "TuringPath-iOS"
        ios.mkdir()
        print("Exporting unsigned Xcode project…", flush=True)
        godot("--export-release", "iOS", ios / "TuringPath.ipa")
        for path in ios.rglob("*"):
            if path.suffix in {".pbxproj", ".plist", ".entitlements", ".xcconfig"}:
                text = path.read_bytes()
                if b"UNASSIGNED" in text:
                    path.write_bytes(text.replace(b"UNASSIGNED", b'""' if path.suffix == ".pbxproj" else b""))
        settings = json.loads((project / "connected_play.json").read_text()) if args.connected else {}
        game_center = any(settings.get("achievement_ids", {}).get("ios", {}).values())
        configure_xcode(ios, args.connected, game_center)
        run("/usr/bin/plutil", "-lint", ios / "TuringPath.xcodeproj/project.pbxproj")
        check_assets(next(ios.rglob("*.pck")).read_bytes(), assets)
        run("/usr/bin/ditto", "-c", "-k", "--keepParent", ios, output / "TuringPath-iOS.zip")
    print(f"Verified packages in {output}")


if __name__ == "__main__":
    default_templates = godot_dirs(Path.home())[1] / "export_templates" / VERSION
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("platforms", choices=tuple(TEMPLATES), nargs="+")
    parser.add_argument("--templates", type=Path, default=default_templates,
                        help="Standard Godot 4.7.2 .tpz archive or extracted template directory")
    parser.add_argument("--output", type=Path, default=ROOT / "exports", help="Destination for the finished packages")
    android_mode = parser.add_mutually_exclusive_group()
    android_mode.add_argument("--android-playtest", type=int, metavar="BUILD",
                              help="Build an optimized playtest APK (org.turingpath.game.playtest) with this Android version code")
    android_mode.add_argument("--android-release", type=int, metavar="BUILD",
                              help="Build an optimized release APK (org.turingpath.game) with this Android version code")
    android_mode.add_argument("--android-aab", type=int, metavar="BUILD",
                              help="Build a signed Play Store Gradle AAB (arm64-v8a + armeabi-v7a) with this version code")
    parser.add_argument("--debug-playtest", action="store_true",
                        help="Use the Android debug runtime with --android-playtest and the local Playtest key")
    parser.add_argument("--version-name",
                        help="Override Android version/name (e.g. 1.0.0) for release, playtest, or AAB builds")
    parser.add_argument("--connected", action="store_true",
                        help="Include validated public configuration and a native plugin for iOS or Android AAB")
    parser.add_argument("--play-games-app-id", type=str, default=None,
                        help="Optional Google Play Games Services numeric APP_ID override for --android-aab")
    parser.add_argument("--android-universal", action="store_true",
                        help="Include 32-bit ARMv7 in addition to ARM64 in the Android APK")
    parser.add_argument("--android-unsigned", action="store_true",
                        help="Export an unsigned Android release/playtest APK without keystore secrets (dry-run only)")
    parser.add_argument("--android-apk-name",
                        help="Override the output APK filename (must end with .apk and contain no path separators)")
    args = parser.parse_args()

    if sys.platform != "darwin" and ({"mac", "ios"} & set(args.platforms)):
        parser.error("mac and ios targets require macOS.")
    if args.android_universal and "android" not in args.platforms:
        parser.error("--android-universal requires android.")
    if args.debug_playtest and (not args.android_playtest or args.android_unsigned):
        parser.error("--debug-playtest requires a signed --android-playtest build.")
    if args.android_unsigned and not (args.android_playtest or args.android_release):
        parser.error("--android-unsigned requires --android-release or --android-playtest.")
    if args.version_name and "android" not in args.platforms:
        parser.error("--version-name requires android.")
    if args.connected and not (args.platforms == ["ios"] or (args.platforms == ["android"] and args.android_aab)):
        parser.error("--connected requires a single iOS or Android AAB target.")
    if args.play_games_app_id and not args.connected:
        parser.error("--play-games-app-id requires --connected.")
    if args.play_games_app_id and not args.android_aab:
        parser.error("--play-games-app-id requires --android-aab.")
    if args.android_apk_name:
        if "android" not in args.platforms or args.android_aab:
            parser.error("--android-apk-name requires an Android APK export (not --android-aab).")
        if (Path(args.android_apk_name).name != args.android_apk_name
                or not args.android_apk_name.endswith(".apk")
                or args.android_apk_name in {".apk", ".."}):
            parser.error("--android-apk-name must be a plain filename ending in .apk.")
    for flag, value in (
        ("--android-playtest", args.android_playtest),
        ("--android-release", args.android_release),
        ("--android-aab", args.android_aab),
    ):
        if value is not None and ("android" not in args.platforms or not 1 <= value <= 2_100_000_000):
            parser.error(f"{flag} requires android and a build number between 1 and 2100000000.")
    if not args.templates.exists():
        parser.error("Supply --templates with the standard Godot 4.7.2 archive or directory.")
    if "mac" in args.platforms and (args.output / "Turing Path.app").exists():
        parser.error("The Mac app already exists. Choose a fresh --output directory.")
    with tempfile.TemporaryDirectory(prefix="turing-path-") as scratch:
        build(args, Path(scratch))
