# Turing Android Services Plugin (Godot 4.7.2 Android Plugin v2)

First-party Kotlin plugin bridging:
- **Google Play Games Services v2** (`play-services-games-v2:21.0.0`): cold-start init, silent & manual sign-in, achievements (`unlock`, `setSteps`, `load`, native overlay), and `requestServerSideAccess`.
- **Android Credential Manager** (`androidx.credentials` + `googleid`): native Google Sign-In returning an OIDC `id_token` for Supabase Auth.
- **Android Keystore AES-256-GCM**: encrypted `SharedPreferences` storage for Supabase refresh tokens.

## Build the AAR binaries

Prerequisites: OpenJDK 17 (`JAVA_HOME`) and Android SDK Platform 36 (`ANDROID_HOME`).

```sh
cd addons/turing_android
gradle :plugin:copyAars
```

This builds and copies:
- `addons/turing_android/bin/debug/TuringAndroid-debug.aar`
- `addons/turing_android/bin/release/TuringAndroid-release.aar`

The compiled `.aar` binaries are gitignored; rebuild them before exporting an Android Play Store AAB with `python3 tools/package.py android --android-aab <BUILD>`.
