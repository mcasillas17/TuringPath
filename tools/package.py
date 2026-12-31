#!/usr/bin/env python3
"""Build local test packages in isolation using the Godot 4.7.2 editor on macOS."""

import argparse
import hashlib
import json
import os
from pathlib import Path
import plistlib
import re
import shutil
import subprocess
import tempfile
import zipfile

ROOT = Path(__file__).resolve().parents[1]
GODOT = Path(os.environ.get("GODOT_BIN", "/Applications/Godot.app/Contents/MacOS/Godot"))
VERSION = "4.7.2.stable"
ARCHIVE_SHA256 = "f298490b8d44d934be425a5a65a51bf15f422428b229a06a6e11d9ffea248011"
TEMPLATES = {"mac": "macos.zip", "android": "android_debug.apk", "ios": "ios.zip"}
APP_SUPPORT = Path("Library/Application Support/Godot")


def stage(src, dest):
    # Allow-list only runtime files. Do not copy the editor's .godot data,
    # export credentials, user saves, conflict copies, tests or editor plugins.
    for folder in ("core", "game", "journey", "art"):
        for path in (src / folder).rglob("*"):
            if path.suffix not in {".gd", ".uid", ".tscn", ".import", ".svg", ".png", ".ttf", ".wav"}:
                continue
            target = dest / path.relative_to(src)
            target.parent.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(path, target)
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
    (dest / "project.godot").write_text(re.sub(r"(?ms)^\[editor_plugins\].*?(?=^\[|\Z)", "", config))
    presets = (src / "export_presets.cfg").read_text()
    # The exporter requires a value even in project-only mode. Strip this
    # staging token from the generated Xcode files before delivery.
    presets = presets.replace('application/app_store_team_id=""', 'application/app_store_team_id="UNASSIGNED"')
    presets = presets.replace('adaptive_foreground_432x432="res://art/app-icon.png"',
                              'adaptive_foreground_432x432="res://art/android-icon.png"')
    (dest / "export_presets.cfg").write_text(presets)
    audio = [p.relative_to(src).as_posix() for p in (src / "art/foley").glob("*.wav")]
    return [p.relative_to(src).as_posix() for p in data] + audio + ["art/type/Godot-notices.txt"]


def prepare_templates(source, destination, platforms):
    destination.mkdir(parents=True)
    if source.is_dir():
        for target in platforms:
            name = TEMPLATES[target]
            shutil.copyfile(source / name, destination / name)
        return
    with source.open("rb") as stream:
        checksum = hashlib.sha256()
        for block in iter(lambda: stream.read(1024 * 1024), b""):
            checksum.update(block)
    if checksum.hexdigest() != ARCHIVE_SHA256:
        raise SystemExit("Expected the official Godot 4.7.2 standard export templates archive.")
    with zipfile.ZipFile(source) as archive:
        for target in platforms:
            name = TEMPLATES[target]
            with archive.open("templates/" + name) as entry, (destination / name).open("wb") as output:
                shutil.copyfileobj(entry, output)


def check_assets(filenames, expected):
    missing = [path for path in expected if path.encode() not in filenames]
    if missing:
        raise SystemExit(f"Missing resources in package: {missing}")


def configure_xcode(ios):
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


def build(args, temp):
    home, project, output = temp / "home", temp / "project", args.output.resolve()
    env = {"HOME": str(home), "PATH": "/usr/bin:/bin:/usr/sbin:/sbin", "LANG": "en_US.UTF-8",
           "TMPDIR": str(temp) + "/", "GODOT_SILENCE_ROOT_WARNING": "1"}
    platforms = args.platforms
    settings = home / APP_SUPPORT
    prepare_templates(args.templates, settings / "export_templates" / VERSION, platforms)
    assets = stage(ROOT, project)

    def run(*command):
        result = subprocess.run(command, env=env, cwd=temp, capture_output=True, text=True, timeout=180)
        log = result.stdout + result.stderr
        if result.returncode or "ERROR:" in log:
            raise SystemExit(log + f"\n{command[0]} exited with status {result.returncode}")

    def godot(*args):
        run(GODOT, "--headless", "--path", project, *args)

    if "android" in platforms:
        sdk = Path(os.environ.get("ANDROID_HOME", Path.home() / "Library/Android/sdk")).resolve()
        java = Path(os.environ.get("JAVA_HOME", "/opt/homebrew/opt/openjdk@17/libexec/openjdk.jdk/Contents/Home")).resolve()
        env.update(JAVA_HOME=str(java), ANDROID_HOME=str(sdk), ANDROID_USER_HOME=str(home / ".android"))
        env["PATH"] = str(java / "bin") + ":" + env["PATH"]
        # Godot generates its ordinary debug key in the disposable home.
        (settings / "editor_settings-4.7.tres").write_text(
            '[gd_resource type="EditorSettings" format=3]\n\n[resource]\n'
            f'export/android/java_sdk_path = {json.dumps(str(java))}\n'
            f'export/android/android_sdk_path = {json.dumps(str(sdk))}\n')
    print("Importing the isolated copy…", flush=True)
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
        apk = temp / "TuringPath-debug.apk"
        print("Exporting ARM64 Android debug APK…", flush=True)
        godot("--export-debug", "Android", apk)
        signer = sorted((sdk / "build-tools").glob("*/apksigner"))[-1]
        run(signer, "verify", apk)
        with zipfile.ZipFile(apk) as package:
            check_assets("\n".join(package.namelist()).encode(), assets)
        shutil.copyfile(apk, output / apk.name)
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
        configure_xcode(ios)
        run("/usr/bin/plutil", "-lint", ios / "TuringPath.xcodeproj/project.pbxproj")
        check_assets(next(ios.rglob("*.pck")).read_bytes(), assets)
        run("/usr/bin/ditto", "-c", "-k", "--keepParent", ios, output / "TuringPath-iOS.zip")
    print(f"Verified packages in {output}")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("platforms", choices=tuple(TEMPLATES), nargs="+")
    parser.add_argument("--templates", type=Path, default=Path.home() / APP_SUPPORT / "export_templates" / VERSION,
                        help="Standard Godot 4.7.2 .tpz archive or extracted template directory")
    parser.add_argument("--output", type=Path, default=ROOT / "exports", help="Destination for the finished packages")
    args = parser.parse_args()
    if not args.templates.exists():
        parser.error("Supply --templates with the standard Godot 4.7.2 archive or directory.")
    if "mac" in args.platforms and (args.output / "Turing Path.app").exists():
        parser.error("The Mac app already exists. Choose a fresh --output directory.")
    with tempfile.TemporaryDirectory(prefix="turing-path-") as scratch:
        build(args, Path(scratch))
