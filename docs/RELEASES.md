# Release Engineering & CI/CD

This document describes the design, security model, signing lifecycle, and operational procedures for building and publishing Turing Path Android releases via GitHub Actions and `tools/package.py`.

For day-to-day local packaging commands (macOS, iOS, Android playtests, and manual Play Store AAB exports), see [docs/EXPORT.md](EXPORT.md). For Google Play Console, Play Games Services v2, and Supabase backend setup, see [docs/CONNECTED-PLAY.md](CONNECTED-PLAY.md).

---

## 1. Pipeline Overview

`tools/package.py` is the single source of truth for staging, exporting, signing, and verifying packages on both developer machines (macOS/Linux) and GitHub Actions (`ubuntu-latest`). The CI workflow in `.github/workflows/android-release.yml` orchestrates toolchain setup, secret handling, checksum generation, and GitHub Release publication around that script.

```mermaid
flowchart LR
    T["Trigger: git tag v* or workflow_dispatch"] --> B["Job 1: build (ubuntu-latest, contents: read)"]
    B --> C["Resolve config & validate secrets"]
    C --> G["Restore/verify Godot 4.7.2-stable + Android templates"]
    G --> Q["Staging policy, import, boot and 27 headless suites"]
    Q --> P["tools/package.py android (isolated stage, import, export, apksigner verify, ABI & asset checks)"]
    P --> S["Zip Licenses + generate SHA256SUMS.txt + upload artifact"]
    S -->|"should_release == true"| R["Job 2: release (ubuntu-latest, contents: write)"]
    R --> V["Download artifact & verify sha256sum -c SHA256SUMS.txt"]
    V --> H["gh release create / gh release upload --clobber"]
```

---

## 2. Workflow Security & Permissions

`.github/workflows/android-release.yml` follows least-privilege and supply-chain hardening defaults:

- **Split job permissions**: Workflow-level `permissions: {}` denies all token scopes by default. The `build` job receives only `contents: read`; only the downstream `release` job receives `contents: write` to publish tags/releases.
- **Pinned GitHub Actions**: Every `uses:` step is pinned to a 40-character commit SHA with its tag comment:
  - `actions/checkout` (`v7.0.1`) with `persist-credentials: false`
  - `actions/setup-java` (`v6.3.0`, Temurin JDK 17)
  - `actions/cache` (`v6.1.0`)
  - `actions/upload-artifact` (`v7.0.2`, 14-day retention)
  - `actions/download-artifact` (`v8.0.2`)
- **Zero script injection**: Untrusted workflow inputs (`inputs.*`), refs (`github.ref_name`), and cross-job outputs are never interpolated inside `run:` scripts; they are passed exclusively via `env:` and validated in Python before use (`release_tag` must match `^[A-Za-z0-9][A-Za-z0-9._+-]{0,63}$`, `version_code` must be an integer in `1..2100000000`).
- **Concurrency**: Grouped by `android-release-${{ github.ref }}` with `cancel-in-progress: false` so active release builds are never terminated mid-publish.
- **Cross-job integrity**: The `release` job re-verifies `sha256sum -c SHA256SUMS.txt` on the downloaded artifact bundle before calling `gh release create` / `gh release upload`.

---

## 3. Toolchain Verification & Caching

The `build` job runs on `ubuntu-latest` with deterministic, checksum-verified Godot 4.7.2-stable tooling:

| Component | Source / Setup | Verification |
| --- | --- | --- |
| Godot editor (`4.7.2-stable`) | `Godot_v4.7.2-stable_linux.x86_64.zip` from `godotengine/godot` | SHA-256 `cadd3204e728a35d3f13adb7fd0d7902636b79f6b95c40c265eb73b6c35329e4` |
| Android export templates | `Godot_v4.7.2-stable_export_templates.tpz` from `godotengine/godot` | SHA-256 `f298490b8d44d934be425a5a65a51bf15f422428b229a06a6e11d9ffea248011` |
| JDK 17 | `actions/setup-java` (`temurin`, `17`) | Verified `bin/java` and `bin/keytool` in `tools/package.py` |
| Android SDK & `apksigner` | Preinstalled `ANDROID_HOME` (`/usr/local/lib/android/sdk`) | Highest numeric `build-tools/*/apksigner`; falls back to `sdkmanager "build-tools;35.0.1"` if absent |

To keep CI cache restore fast (~3s instead of caching the full ~1.1 GB `.tpz` containing desktop/iOS/web templates), cache-miss installation extracts only `templates/android_debug.apk` and `templates/android_release.apk` into `~/.cache/turing-path-godot/4.7.2-stable/templates/` alongside `Godot_v4.7.2-stable_linux.x86_64`. The cache key embeds both upstream SHA-256 digests so any engine or template upgrade automatically invalidates the cache.

---

## 4. Android Build Variants & Signing Modes

| Variant (`build_type`) | Application ID | Display Name | Godot Template | Signing Source | GitHub Release Allowed? |
| --- | --- | --- | --- | --- | --- |
| `release` | `org.turingpath.game` | Turing Path | `android_release.apk` | Repository keystore secrets | Yes (stable, or pre-release if tag has `-` or `prerelease=true`) |
| `playtest` | `org.turingpath.game.playtest` | Turing Path Playtest | `android_release.apk` | Repository keystore secrets (or local key on dev machines) | Yes (always marked pre-release) |
| `debug` | `org.turingpath.game` | Turing Path | `android_debug.apk` | Disposable Godot debug keystore | Yes via `workflow_dispatch` with `release_tag` (always marked pre-release) |
| `unsigned` (`allow_unsigned=true`) | `org.turingpath.game` or `.playtest` | Matches variant | `android_release.apk` | None (`package/signed=false`) | **No** — blocked in config validation; artifact-only dry run |

### Public Android debug APKs

Use the minor-version rule in [AGENTS.md](../AGENTS.md). The public debug channel uses the local Playtest key and the Godot debug runtime. The original workflow debug variant uses an ephemeral key and a different package. Use the local command below for a compatible update from 1.1.0-debug or beta 2.

```sh
python3 tools/package.py android --android-playtest 15 --debug-playtest \
  --version-name 1.2.0-debug --android-apk-name TuringPath-v1.2.0-debug-arm64.apk \
  --output exports/debug-1.2
```

For this release the tag is `android-v1.2.0-debug`. Android must report `org.turingpath.game.playtest`, version code 15, version name `1.2.0-debug` and a debuggable application. Compare the certificate with the preceding Playtest APK before distributing it. Publish as a GitHub prerelease for testing only.

### Android beta 2

The manually signed GitHub prerelease `android-v1.0.0-beta.2` uses the Playtest package and the local test key. The `android-` prefix keeps this tag separate from the `v*` production build trigger. The signing files stay on the build machine. Use the same key and a higher version code for future Playtest updates.

```sh
python3 tools/package.py android --android-playtest 13 --version-name 1.0.0-beta.2 \
  --android-apk-name TuringPath-v1.0.0-beta.2-arm64.apk --output exports/beta2
```

Beta 1 used an ephemeral debug key with a different package. Verify that both apps can coexist and that upgrading a previous Playtest build retains progress. Check the APK manifest, signer, bundled music, license archive and checksums before publishing.

### How APK Signing Works in `tools/package.py`

1. **Pre-flight validation**: In CI, the workflow checks that `ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`, and `ANDROID_KEY_ALIAS` are present before downloading Godot. When decoding the keystore, Python creates `$RUNNER_TEMP/android-release.keystore` with mode `0600` (`os.open(..., 0o600)`), validates the file, password, and alias immediately with `keytool -list -storepass:env`, and registers both a `trap EXIT` cleanup and an `if: always()` cleanup step so key material never lingers on the runner.
2. **PKCS12 / matching key password**: `tools/package.py` passes `GODOT_ANDROID_KEYSTORE_RELEASE_PATH`, `GODOT_ANDROID_KEYSTORE_RELEASE_USER`, and `GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD` to Godot with `package/signed=true` and verifies the resulting APK with `apksigner verify`.
3. **Distinct JKS private key password**: Godot 4.7.2's built-in `apksigner` invocation passes `--ks-pass` but not `--key-pass`. When `ANDROID_KEY_PASSWORD` (`GODOT_ANDROID_KEYSTORE_RELEASE_KEY_PASSWORD`) differs from the keystore password, `tools/package.py` exports a zip-aligned unsigned APK (`package/signed=false`), signs it directly via `apksigner sign --ks ... --ks-key-alias ... --ks-pass env:TP_KEYSTORE_PASS --key-pass env:TP_KEY_PASS`, and runs `apksigner verify`. Passwords never appear on process command lines and are redacted from any captured failure output.

---

## 5. Repository Secrets Lifecycle

Configure secrets in GitHub under **Settings → Secrets and variables → Actions**:

| Secret | Required For | Notes |
| --- | --- | --- |
| `ANDROID_KEYSTORE_BASE64` | `release`, `playtest` | Base64-encoded PKCS12 (`.keystore` / `.p12`) or JKS (`.jks`) keystore. Whitespace/newlines are stripped during decoding. |
| `ANDROID_KEYSTORE_PASSWORD` | `release`, `playtest` | Keystore password. |
| `ANDROID_KEY_ALIAS` | `release`, `playtest` | Key alias inside the keystore. |
| `ANDROID_KEY_PASSWORD` | Optional | Only required for JKS keystores whose private key password differs from `ANDROID_KEYSTORE_PASSWORD`. |

### Key Custody & Rotation Rules

- **Never commit keystores or passwords** (`.gitignore` excludes `*.keystore`, `*.jks`, `*.p12`, `playtest.pass`, and `export_credentials.cfg`).
- **Back up the keystore outside GitHub**: GitHub Actions secrets are write-only and cannot be read back. Store the original keystore file and passwords in an encrypted password manager or hardware-backed vault.
- **In-place updates depend on key continuity**: Android rejects APK updates whose signing certificate differs from the installed app; uninstalling to switch keys erases local save files unless cloud sync is enabled.
- **Google Play App Signing**: When distributing AABs through Google Play, enroll in Play App Signing so Google holds the final app signing key and your local/CI keystore serves as a rotatable **upload key**. Keep direct-sideload GitHub Release keystores separate from temporary debug keys.

---

## 6. Triggering Releases, Tagging & `versionCode`

### Triggers

1. **Tag push (`v*`)**:
   - Pushing a tag such as `v1.0.0` automatically triggers `build` → `release` (`build_type=release`, ARM64, stable GitHub Release).
   - Tags containing `-playtest` (e.g., `v1.0.0-playtest.11`) automatically build `build_type=playtest` (`org.turingpath.game.playtest`) and publish as a pre-release.
   - Any tag containing `-` (e.g., `v1.0.0-rc.1`) is automatically marked as a pre-release.
2. **Manual `workflow_dispatch`**:
   - Leaving `release_tag` empty runs an artifact-only dry run (the `release` job is skipped).
   - Supplying `release_tag` creates the tag at the exact built `GITHUB_SHA` (`--target`) and publishes the GitHub Release.
   - Re-running against an existing release tag is idempotent: the `release` job detects the existing release with `gh release view` and updates assets via `gh release upload --clobber`.
   - Inputs: `release_tag`, `build_type` (`release` | `playtest` | `debug`), `version_code`, `android_universal` (ARM64 + ARMv7), `allow_unsigned` (dry runs only), `prerelease`, and `draft`.

### Automatic `versionCode` Derivation

When `version_code` is not explicitly overridden, tags matching `vMAJOR.MINOR.PATCH` (with `MAJOR <= 2099`, `MINOR <= 99`, `PATCH <= 99`) map to a deterministic, strictly increasing Android `versionCode`:

- **Stable (`vMAJOR.MINOR.PATCH`)**: `MAJOR * 1_000_000 + MINOR * 10_000 + PATCH * 100 + 99` (e.g., `v1.0.0` → `1000099`, `v1.0.1` → `1000199`).
- **Pre-release (`vMAJOR.MINOR.PATCH-<label>.<N>`)**: `base + offset + N` where `alpha` uses offset `0` (`N <= 19`), `beta` uses `20` (`N <= 29`), `rc` uses `50` (`N <= 48`), and `playtest` uses `0` (`N <= 98`). Thus `v1.0.0-alpha.1` (`1000001`) < `v1.0.0-beta.1` (`1000021`) < `v1.0.0-rc.1` (`1000051`) < `v1.0.0` (`1000099`).
- **Fallback**: Non-semver tags and artifact-only dry runs fall back to `github.run_number`.

### Published Assets

Every GitHub Release and workflow artifact bundle contains:

1. `TuringPath-<tag>[-playtest|-debug][-unsigned]-<arm64|universal>.apk`
2. `TuringPath-<tag>-Licenses.zip` (Godot engine/third-party notices in `Godot-notices.txt` plus all font OFL licenses `OFL-*.txt`)
3. `SHA256SUMS.txt` covering both files, verified before publication

Release notes prepend structured APK metadata (filename, size, Application ID, version name, `versionCode`, ABI list, SHA-256, and install/update instructions) above GitHub's `--generate-notes` changelog.

---

## 7. Direct APK Releases vs. Google Play Store AAB

Turing Path maintains two distinct Android export presets in `export_presets.cfg`:

| Aspect | Direct APK (`[preset.1]` `"Android"`) | Play Store AAB (`[preset.3]` `"Android Play Store (AAB)"`) |
| --- | --- | --- |
| Primary channel | GitHub Releases, local phone playtests, sideloading | Google Play Console (Internal / Closed / Production tracks) |
| Packaging command | `tools/package.py android [--android-release N \| --android-playtest N]` | `tools/package.py android --android-aab N [--connected --play-games-app-id ID]` |
| Build backend | Prebuilt Godot template (`android_release.apk` / `android_debug.apk`), no Gradle | Gradle build from `android_source.zip` (`minSdk 24`, `targetSdk 36`) |
| ABIs | `arm64-v8a` by default (`--android-universal` adds `armeabi-v7a`) | Always dual-ABI (`arm64-v8a` + `armeabi-v7a`) for Play Store delivery |
| Permissions & plugins | Fully offline (`permissions/internet=false`); no Android plugin required | With `--connected`, enables `addons/turing_android` AARs, Play Games Services v2, `INTERNET` + `ACCESS_NETWORK_STATE` |
| Signature check | `apksigner verify` (supports distinct JKS key password) | `jarsigner -verify` (requires matching store/key password; PKCS12 recommended) |

The current `.github/workflows/android-release.yml` automates direct APK releases (`[preset.1]`). Play Store AAB exports (`[preset.3]`) with sign-in run through `tools/package.py android --android-aab N --connected` after building the Kotlin plugin AARs (`addons/turing_android`) and configuring `connected_play.json` / `TURING_PLAY_GAMES_APP_ID`; see [docs/CONNECTED-PLAY.md](CONNECTED-PLAY.md) for the complete Play Console and Supabase checklist.

---

## 8. Cross-Platform Packaging Architecture (`tools/package.py`)

`tools/package.py` guarantees reproducible, side-effect-free builds on both macOS and Linux:

- **Isolated temp home & project**: Each run stages into a fresh `tempfile.TemporaryDirectory`, leaving `.godot/`, local saves, drafts, editor settings, and user keystores untouched. On macOS, Godot config and data live under `<temp>/home/Library/Application Support/Godot`; on Linux, `tools/package.py` sets `XDG_CONFIG_HOME`, `XDG_DATA_HOME`, and `XDG_CACHE_HOME` inside `<temp>/home` so Godot reads `<temp>/home/.config/godot/editor_settings-4.7.tres` and `<temp>/home/.local/share/godot/export_templates/4.7.2.stable/`.
- Standard packages omit native identity plugins and configuration. Use [Connected Play](CONNECTED-PLAY.md) for the explicit `--connected` export path.
- The packager imports the isolated project, runs `tools/package_notices.gd`, imports the generated assets and checks the exported contents, including music. A connected export must include the public client configuration.
- **Environment knobs**: `GODOT_BIN`, `ANDROID_HOME` / `ANDROID_SDK_ROOT`, `JAVA_HOME` / `JAVA_HOME_17_X64`, `GODOT_COMMAND_TIMEOUT` (default `600` seconds), `TURING_PLAY_GAMES_APP_ID`, and `GODOT_ANDROID_KEYSTORE_RELEASE_*`.
