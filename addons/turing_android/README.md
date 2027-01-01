# Turing Android Services Plugin (Godot 4.7.2 Android Plugin v2)

First-party Kotlin plugin (`org.turingpath.android.TuringAndroidPlugin`, Godot singleton name `TuringAndroid`) compiled against `org.godotengine:godot:4.7.2.stable`, `compileSdk = 36`, `minSdk = 24`, and Java 17 without overriding the JVM's global `UncaughtExceptionHandler`.

## Capabilities & Dependencies

- **Google Play Games Services v2** (`com.google.android.gms:play-services-games-v2:21.0.0`): cold-start `PlayGamesSdk.initialize` in `onMainCreate`, silent & manual sign-in (`isAuthenticated`, `signIn`), monotonic achievements (`unlockAchievement`, `setAchievementSteps`, `loadAchievements`, `showAchievements`), and `requestServerSideAccess`.
- **Android Credential Manager** (`androidx.credentials:credentials:1.5.0`, `androidx.credentials:credentials-play-services-auth:1.5.0`, `com.google.android.libraries.identity.googleid:googleid:1.1.1`, `kotlinx-coroutines-android:1.9.0`): native Google Sign-In (`signInWithGoogle(webClientId, hashedNonce)`) returning an OIDC `id_token` for Supabase Auth.
- **Android Keystore AES-256-GCM**: Keystore-encrypted `SharedPreferences` (`writeSecret`, `readSecret`, `deleteSecret`) for Supabase refresh tokens without requiring deprecated `androidx.security:security-crypto`.

### Emitted Signals

| Signal | Arguments | Purpose |
| --- | --- | --- |
| `pgs_auth_changed` | `(signed_in: bool)` | Cold-start & manual Play Games sign-in status |
| `pgs_server_auth_code` | `(code: String, error: String)` | Single-use auth code for Supabase `bind-pgs` Edge Function |
| `pgs_achievements_loaded` | `(payload_json: String)` | JSON array for hydrating `user://ach_sync.json` |
| `google_id_token_result` | `(id_token: String, error: String)` | Google OIDC ID token for Supabase `grant_type=id_token` |

## Export Integration (`export_plugin.gd`)

The `EditorExportPlugin` attaches only to Android Gradle builds (`[preset.3]` `"Android Play Store (AAB)"` in `export_presets.cfg`) and exposes:

- `turing_android/play_games_app_id` (also falls back to `TURING_PLAY_GAMES_APP_ID`): injects `<meta-data android:name="com.google.android.gms.games.APP_ID" android:value="\ <id>" />` (escaped leading space prevents AAPT 32-bit integer truncation on 12-digit Play Games project IDs).
- `turing_android/suppress_profile_creation` (default `false`): optionally injects `com.google.android.gms.games.SUPPRESS_GAME_PROFILE_CREATION`.

Standard prebuilt APK exports (`[preset.1]` `"Android"`), local `--android-playtest` builds (`org.turingpath.game.playtest`), and GitHub Actions APK releases (`.github/workflows/android-release.yml`) do **not** require Gradle or this plugin; runtime GDScript wrappers live in `services/` and degrade cleanly via `services/null_platform_games.gd`.

## Build the AAR binaries

Prerequisites: OpenJDK 17 (`JAVA_HOME`) and Android SDK Platform 36 (`ANDROID_HOME`).

```sh
cd addons/turing_android
gradle :plugin:copyAars
```

This builds and copies:
- `addons/turing_android/bin/debug/TuringAndroid-debug.aar`
- `addons/turing_android/bin/release/TuringAndroid-release.aar`

Set up the public `connected_play.json` for a connected release. The compiled `.aar` binaries are gitignored; rebuild them before exporting a Play Store AAB (using a PKCS12 upload keystore whose keystore and key passwords match, with checked-in ETC2/S3TC VRAM-compressed art and `services/` staged automatically):

```sh
python3 tools/package.py android --connected --android-aab <BUILD> \
  --version-name 1.0.0 \
  --play-games-app-id <NUMERIC_APP_ID> \
  --templates "$HOME/Downloads/Godot_v4.7.2-stable_export_templates.tpz" \
  --output exports/playstore
```

See [docs/CONNECTED-PLAY.md](../../docs/CONNECTED-PLAY.md) for Google Cloud OAuth SHA-1 setup (`org.turingpath.game` Play App Signing, Upload, and Debug certificates) and Supabase backend deployment.
