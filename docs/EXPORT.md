# Local playtest builds

The build script uses the [Godot 4.7.2 standard editor and matching export templates](https://godotengine.org/download/archive/4.7.2-stable/). Mac and iOS exports run on macOS; Android exports run on both macOS and Linux (including GitHub Actions). Keep the standard .tpz archive anywhere outside the project. The script verifies its SHA-256 digest against the official release and extracts the requested platforms into a temporary directory. It also accepts an extracted template directory.

From the project root, use Python 3 and a fresh output folder.

```sh
python3 tools/package.py mac android ios \
  --templates "$HOME/Downloads/Godot_v4.7.2-stable_export_templates.tpz" \
  --output exports/playtest
```

List only the targets you need. If the standard templates are already installed, omit `--templates`. Set `GODOT_BIN` to override `/Applications/Godot.app/Contents/MacOS/Godot`.

## Android phone playtests

To keep progress between builds, use the dedicated **Turing Path Playtest** app. Build it on the same Mac and increase the build number for each update.

```sh
python3 tools/package.py android --android-playtest 10 \
  --templates "$HOME/Downloads/Godot_v4.7.2-stable_export_templates.tpz" \
  --output exports/phone
```

Transfer `exports/phone/TuringPath-playtest.apk` to the phone, open it with the phone’s file manager and choose **Install** or **Update**. Leave the existing playtest installed when updating. Its app ID is `org.turingpath.game.playtest`. It can coexist with the debug app and starts with separate saves.

The default APK targets ARM64. Add `--android-universal` to the playtest command to also support 32-bit ARMv7 devices. Build 10 with the walking animation measured 57.1 MB for ARM64. Build 8 measured 48.9 MB. Build 6 measured 46.7 MB for ARM64 and 72.6 MB for both architectures. Build 5 used 100.0 MB for both. These figures measure the APK file. Installed storage can differ.

The first playtest build creates a dedicated test key under `~/Library/Application Support/Turing Path/Android Playtest/` on macOS (or `~/.local/share/turing-path/android-playtest/` on Linux). Keep that folder private and back up both files together. Subsequent builds reuse the key. A different key cannot update the installed app. Neither file belongs in Git, the APK or the transfer folder.

## Outputs

- **Mac** — Open `Turing Path.app` locally. `TuringPath-Mac.zip` holds the same universal Apple Silicon and Intel app. It is ad-hoc signed for local testing. It has no Developer ID signature or notarization. The build checks the signature and launches the exported game headlessly with disposable settings.
- **Android APK (`[preset.1]` `"Android"`)** — Uses the prebuilt Godot Android template (`android_debug.apk` or `android_release.apk`), skips Gradle and keeps `permissions/internet=false`.
  - *Debug* (default): `TuringPath-debug.apk` targets ARM64 (`--android-universal` adds ARMv7) with a temporary signing key and cannot update a copy signed with a different key. Removing an installed copy can erase local game progress.
  - *Playtest* (`--android-playtest BUILD`): `TuringPath-playtest.apk` (`org.turingpath.game.playtest`) uses the local playtest key or `GODOT_ANDROID_KEYSTORE_RELEASE_*` secrets when set.
  - *Release* (`--android-release BUILD`): `TuringPath-release.apk` (`org.turingpath.game`) requires `GODOT_ANDROID_KEYSTORE_RELEASE_*` signing environment variables (or `--android-unsigned` for dry-run verification). Use `--version-name` and `--android-apk-name` to customize metadata and output filenames.
  All signed APK builds verify the output with `apksigner` and check bundled ABIs and assets. No device connection is required.
- **Android Play Store AAB (`[preset.3]` `"Android Play Store (AAB)"`)** — Pass `--android-aab BUILD` (mutually exclusive with `--android-playtest` and `--android-release`) to build a signed, dual-ABI (`arm64-v8a` + `armeabi-v7a`) Gradle bundle (`TuringPath-release.aab`, `minSdk 24`, `targetSdk 36`) using `android_source.zip` and the `addons/turing_android` Kotlin plugin (Play Games Services v2 and `INTERNET` permissions). Pass `--play-games-app-id` (or set `TURING_PLAY_GAMES_APP_ID`), supply `GODOT_ANDROID_KEYSTORE_RELEASE_*` with matching keystore and key passwords (PKCS12 recommended), and verify via `jarsigner -verify`. See [Connected Play setup](CONNECTED-PLAY.md) for building the plugin AARs and Play Console configuration.
- **iOS** — Extract `TuringPath-iOS.zip` and open `TuringPath.xcodeproj` in Xcode. The archive contains project files, frameworks and game data. The Apple team is blank. Choose your own team and bundle identifier in Xcode before building for a device. The script checks Xcode project syntax without signing, building an IPA or contacting a developer account.

The iOS project supports iPhone and iPad in landscape and portrait. The supplied 4.7.2 library has ARM64 device code and x86_64 simulator code. The packager checks the actual library and sets the simulator architecture accordingly. Use a compatible Intel or Rosetta simulator destination or a signed device build. An ARM64-only simulator needs an engine template with the matching simulator slice.

For Android, the defaults are `~/Library/Android/sdk` and Homebrew's OpenJDK 17 under `/opt/homebrew` on macOS, and `/usr/local/lib/android/sdk` (or `~/Android/Sdk`) plus `JAVA_HOME`/`JAVA_HOME_17_X64` on Linux. Set `ANDROID_HOME` (or `ANDROID_SDK_ROOT`) and `JAVA_HOME` for other locations, and optionally `GODOT_COMMAND_TIMEOUT` (default `600` seconds) for slow CI runners. The SDK needs platform-tools and build-tools with `apksigner`. See [Godot's Android export guide](https://docs.godotengine.org/en/4.7/tutorials/export/exporting_for_android.html) for prerequisites.

## What ships

Each package starts at `game/main.tscn`. The script stages only runtime code (`core/`, `services/`, `game/`, `journey/`, `art/`), optional local `connected_play.json`, sound effects, fonts, the opening and journey layouts, solver routes, examples, checked-in `levels/edits/level_NNN.json` checkpoints, and (for `--android-aab`) the `addons/turing_android` export plugin and AARs. Unused source sheets and SVGs in `EXCLUDED_ART` are skipped during staging, and `export_presets.cfg` further strips desktop-only workbench scripts (`game/workbench.gd`, `game/wardrobe.gd`, `game/interface.gd`) from Android and iOS exports. The packages include all three font licenses (`OFL-Jersey10.txt`, `OFL-Nunito.txt`, and `OFL-PixelifySans.txt`) plus Godot's engine and third-party notices (`Godot-notices.txt`). Keep the adjacent `Licenses` directory with redistributed builds.

The build runs in a temporary home and project. It leaves the source import cache, editor settings, player progress, drafts, signing profiles and user keystores alone. It performs no installation or deployment. The iOS exporter requires a nonempty team field during project generation, so the script uses a temporary placeholder and clears it in the output.

Runtime PNG artwork (`art/worlds/`, `art/trails-*.png`, `art/marymoor-route.png`, and Turing character sheets) uses checked-in hardware VRAM compression (`compress/mode=2`, ETC2 on Android/iOS and S3TC on macOS) so exports ship smaller packages, use 4×–8× less GPU VRAM, and load charts without CPU WebP decode hitches.

### Custom Godot export templates (optional size reduction)

Because Turing Path is a 2D GL Compatibility game using no 3D, physics, navigation, XR, Vulkan, or Metal features, building custom Godot 4.7.2 release templates with unused subsystems stripped reduces the engine binary by ~50–65% on Android, iOS, and macOS (for example: `scons target=template_release optimize=size lto=full disable_3d=yes disable_physics_2d=yes disable_physics_3d=yes disable_navigation_2d=yes disable_navigation_3d=yes disable_xr=yes vulkan=no metal=no d3d12=no opengl3=yes`). For Google Play distribution, export an Android App Bundle (AAB) so devices download only their single ABI slice.

To refresh the launcher portrait after editing Turing's resting pose or Red Heart bandana, run the following from the project root.

```sh
/Applications/Godot.app/Contents/MacOS/Godot --headless --path . --script res://tools/package_icon.gd
```

## GitHub Actions APK releases

The workflow in `.github/workflows/android-release.yml` builds, signs and verifies Android APKs on `ubuntu-latest` using `tools/package.py` and cached Godot 4.7.2-stable Linux binaries and Android export templates. Each release attaches the APK, `SHA256SUMS.txt` and the `Licenses` archive (Godot notices and font OFL texts). See [Release Engineering & CI/CD](RELEASES.md) for the full pipeline architecture, permissions model, `versionCode` derivation and key-custody lifecycle.

### Required repository secrets

Add these secrets under **Settings → Secrets and variables → Actions** before cutting a signed release. Never commit keystores or passwords to Git.

| Secret | Required | Purpose |
| --- | --- | --- |
| `ANDROID_KEYSTORE_BASE64` | Yes | Base64-encoded release `.keystore` / `.jks` / `.p12` file |
| `ANDROID_KEYSTORE_PASSWORD` | Yes | Password for the keystore |
| `ANDROID_KEY_ALIAS` | Yes | Alias of the signing key inside the keystore |
| `ANDROID_KEY_PASSWORD` | Optional | Private key password, only if your JKS keystore uses a separate key password (PKCS12 reuses `ANDROID_KEYSTORE_PASSWORD`) |

To generate a fresh PKCS12 release keystore and encode it for `ANDROID_KEYSTORE_BASE64`, run the following locally and back up the keystore file in a secure password manager or vault. Changing signing keys later prevents Android devices from updating in place.

```sh
keytool -genkeypair -keystore turing-release.keystore -storetype PKCS12 \
  -alias turing-release -keyalg RSA -keysize 3072 -validity 10000 \
  -dname "CN=Turing Path"
base64 < turing-release.keystore | tr -d '\n' | pbcopy
```

### Triggering a release

- **Version tag push** — Pushing a `v*` tag builds and publishes a GitHub Release automatically:
  ```sh
  git tag v1.0.0
  git push origin v1.0.0
  ```
  Stable tags like `v1.0.0` ship the release app (`org.turingpath.game`). Tags containing `-playtest` (for example `v1.0.0-playtest.11`) ship the separate playtest app (`org.turingpath.game.playtest`) marked as a pre-release. Any tag containing `-` (such as `v1.0.0-rc.1`) is also marked as a pre-release.
- **Manual dispatch** — Open **Actions → Android APK Release → Run workflow** to build on demand. Leave `release_tag` empty for a dry run that uploads workflow artifacts only (no GitHub Release). You can select `build_type` (`release`, `playtest` or `debug`), override `version_code`, enable `android_universal` (ARM64 + ARMv7), and set `draft` or `prerelease`. Before release signing secrets are configured, `build_type: debug` can run artifact-only dry runs or publish an installable debug-signed pre-release when a `release_tag` is given (`build_type: release` always requires the keystore secrets).

For local signed release exports, `tools/package.py` also accepts `--android-release BUILD`, `--version-name VERSION`, `--android-apk-name NAME`, and the `GODOT_ANDROID_KEYSTORE_RELEASE_PATH`, `GODOT_ANDROID_KEYSTORE_RELEASE_USER`, `GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD` (and optional `GODOT_ANDROID_KEYSTORE_RELEASE_KEY_PASSWORD`) environment variables.
