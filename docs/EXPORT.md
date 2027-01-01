# Local playtest builds

The build script uses the [Godot 4.7.2 standard editor and matching export templates](https://godotengine.org/download/archive/4.7.2-stable/) on macOS. Keep the standard .tpz archive anywhere outside the project. The script verifies its SHA-256 digest against the official release and extracts the requested platforms into a temporary directory. It also accepts an extracted template directory.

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
python3 tools/package.py android --android-playtest 9 \
  --templates "$HOME/Downloads/Godot_v4.7.2-stable_export_templates.tpz" \
  --output exports/phone
```

Transfer `exports/phone/TuringPath-playtest.apk` to the phone, open it with the phone’s file manager and choose **Install** or **Update**. Leave the existing playtest installed when updating. Its app ID is `org.turingpath.game.playtest`. It can coexist with the debug app and starts with separate saves.

The default APK targets ARM64. Add `--android-universal` to the playtest command to also support 32-bit ARMv7 devices. Build 9 with the seven additional maps measured 56.1 MB for ARM64. Build 8 measured 48.9 MB. Build 6 measured 46.7 MB for ARM64 and 72.6 MB for both architectures. Build 5 used 100.0 MB for both. These figures measure the APK file. Installed storage can differ.

The first playtest build creates a dedicated test key under `~/Library/Application Support/Turing Path/Android Playtest/`. Keep that folder private and back up both files together. Subsequent builds reuse the key. A different key cannot update the installed app. Neither file belongs in Git, the APK or the transfer folder.

## Outputs

- **Mac** — Open `Turing Path.app` locally. `TuringPath-Mac.zip` holds the same universal Apple Silicon and Intel app. It is ad-hoc signed for local testing. It has no Developer ID signature or notarization. The build checks the signature and launches the exported game headlessly with disposable settings.
- **Android debug** — Without `--android-playtest`, `TuringPath-debug.apk` targets ARM64 Android phones, tablets and foldables. The debug build uses a temporary signing key and cannot update a copy signed with a different key. Removing an installed copy can erase local game progress. Both Android builds verify the APK with `apksigner`. No device connection is required.
- **iOS** — Extract `TuringPath-iOS.zip` and open `TuringPath.xcodeproj` in Xcode. The archive contains project files, frameworks and game data. The Apple team is blank. Choose your own team and bundle identifier in Xcode before building for a device. The script checks Xcode project syntax without signing, building an IPA or contacting a developer account.

The iOS project supports iPhone and iPad in landscape and portrait. The supplied 4.7.2 library has ARM64 device code and x86_64 simulator code. The packager checks the actual library and sets the simulator architecture accordingly. Use a compatible Intel or Rosetta simulator destination or a signed device build. An ARM64-only simulator needs an engine template with the matching simulator slice.

For Android, the defaults are `~/Library/Android/sdk` and Homebrew's OpenJDK 17 under `/opt/homebrew`. Set `ANDROID_HOME` and `JAVA_HOME` for other locations. The SDK needs platform-tools and build-tools with apksigner. The script uses the prebuilt Godot Android template and skips Gradle. See [Godot's Android export guide](https://docs.godotengine.org/en/4.7/tutorials/export/exporting_for_android.html) for prerequisites.

## What ships

Each package starts at `game/main.tscn`. The script stages only runtime code, artwork, sound effects, fonts, the opening and journey layouts, solver routes, examples and checked-in `levels/edits/level_NNN.json` checkpoints. The packages include both font licenses and Godot's engine and third-party notices. Keep the adjacent `Licenses` directory with redistributed builds.

The build runs in a temporary home and project. It leaves the source import cache, editor settings, player progress, drafts, signing profiles and user keystores alone. It performs no installation or deployment. The iOS exporter requires a nonempty team field during project generation, so the script uses a temporary placeholder and clears it in the output.

For all packaged platforms, the script imports painted scenery at full resolution with lossy WebP quality set to 0.95 in the temporary project. This covers `art/worlds/`, `art/trails-*.png` and `art/marymoor-route.png`. Turing, board sprites and interface art keep their original import settings. The source PNGs stay unchanged.

To refresh the launcher portrait after editing Turing's resting pose or Red Heart bandana, run the following from the project root.

```sh
/Applications/Godot.app/Contents/MacOS/Godot --headless --path . --script res://tools/package_icon.gd
```
