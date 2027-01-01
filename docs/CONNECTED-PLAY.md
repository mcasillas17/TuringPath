# Connected Play Setup — Google Play Games Services & Supabase Accounts

Standard packages run offline, even when a local `connected_play.json` exists. Settings → Account & sync shows local progress and a built-in privacy notice. A connected package requires an explicit `--connected` flag, a single compatible target, a native plugin and public configuration. The repository does not provision provider accounts, hosted pages or a Supabase project.

---

## 1. Architecture & Sync Semantics

The player saves into `profile_v2.json` through the save repository. The paths below identify compatibility mirrors and the fields used by `core/sync_merge.gd`. A completed campaign walk syncs only if its key corresponds to a known shipped layout. Gold Paws remain local.

Sign-in merges the device journal into the chosen account. Later sessions must match that account and project. A different account cannot silently import the journal. Sign-out clears this device’s session and leaves the journal bound to the original account. A confirmed cloud deletion removes the binding and keeps local progress. If local play changes during an upload, the service merges the response against the current journal and queues a follow-up upload.

- **Rolling 3-walk frontier & derived unlocks**: `journey/atlas.gd` keeps a rolling 3-walk frontier open (`FRONTIER = 3`) ahead of `route_index` while deriving `route_index`, `bandana_progress`, and `unlocked` bandanas purely from saved campaign wins in `user://edits/progress.json`. All 15 milestone bandanas unlock consecutively across **Tour 1** (`core/designs.gd` `MILESTONES`: walks `10, 40, 50, 55, 60, 70, 76, 80, 100, 120, 135, 145, 150, 160, 180`).
- **Deterministic CRDT / LWW merge (`core/sync_merge.gd` ↔ `public.sync_player_state`)**:
  - `user://edits/progress.json` (`completed`, slots `1..840`): **Set union** (`local ∪ remote`). Re-derives `bandana_progress`, `unlocked` bandanas, and `route_index` locally after merge.
  - `user://edits/wardrobe.json` (`favorite`): **LWW** via `favorite_updated_at` (clamped to `"auto"` if locked).
  - `user://trail.cfg` `[walk]` `{last, playing}`: **Atomic LWW tuple** via `walk.updated_at` (sanitized by `load_route()`).
  - `user://trail.cfg` `[daily]`: **Minimum** moves per UTC `YYYY-MM-DD` date.
  - `user://trail.cfg` `[discoveries]`: **Maximum** cloud-reveal stage (`0..2`) per place.
  - `user://trail.cfg` `[memories]` + `[memory_times]`: **First-recorded-wins** per place (`[memories]` keeps its exact `{"walk", "style"}` shape; timestamps live in `[memory_times]`).
  - `user://trail.cfg` `[stats]` (`balls`, `dig`, `pen`, `hoop`): **Per-device monotonic G-Counter** (`device_stats` keyed by random `device_id` UUID in `user://sync_state.json`), preventing double-counting across offline replays and Daily Walks.
  - `user://trail.cfg` `[player]` (`name`, `portrait`, `avatar`): **LWW** via `player.updated_at`; preserves saved `portrait` even while temporarily locked.
  - `user://trail.cfg` `[achievements]` (`shortest_paws`): monotonic logical **OR**.
- **Strictly device-local state (never uploaded)**:
  - Unfinished editor drafts, checkpoints, custom puzzle slots `> 840`, and workbench state (`workbench.json`, `draft_*.json`, `level_*.json`, `previous_*.json`, `conflict_*.json`).
  - Device preferences: `[audio]` (`effects`, `music`, `haptics`), `[motion]` (`ambient`, `travel`, `snappy`), session-only `tabletop` posture, and per-chapter `[replays]` bookmarks.
  - Local `optimal` Gold Paw array in `progress.json` (currently tracked locally on device; candidate for future schema migration alongside Daily Walk leaderboards).

---

## 2. Runtime Configuration (`connected_play.json`)

Copy `connected_play.example.json` to the ignored `connected_play.json`. Replace all placeholders, clearing `google_web_client_id` for an Apple-only package. Use a Supabase HTTPS origin and an `sb_publishable_` key. Keep server keys, signing credentials and provider secrets outside the client. Release staging validates the public fields and refuses unknown entries. Running directly from source can also use `TURING_SUPABASE_URL`, `TURING_SUPABASE_PUBLISHABLE_KEY`, `TURING_GOOGLE_WEB_CLIENT_ID`, `TURING_PRIVACY_URL` and `TURING_ACCOUNT_DELETION_URL`. The game ignores user-writable config overrides.

- Android requires a Google web client ID. Map each Play Games achievement in `achievement_ids.android` to its Console ID. The achievements UI stays hidden without mappings.
- iOS requires `apple_sign_in` set to `true` and the native plugin below. macOS, headless and plain APK builds have no native account provider.
- The built-in privacy text works without DNS. Set `privacy_url` and `account_deletion_url` to verified public HTTPS pages to add optional browser links. Leave them empty during local tests.
- Supabase gets the publishable key in `apikey` and the user access token in `Authorization`. The access token stays in memory. Only Android Keystore-backed storage or iOS Keychain holds the rotating refresh token. A per-install marker prevents restoring an orphaned Keychain entry. A secure-storage failure stops sign-in.

---

## 3. Google Play Console & Google Cloud Setup

1. **Google Cloud Project**:
   - Enable **Google Play Game Services API** (`games.googleapis.com`).
   - Configure the **OAuth Consent Screen** with scopes `games`, `games_lite`, `openid`, `.../auth/userinfo.email`, and `.../auth/userinfo.profile`, and submit **Brand Verification**.
   - Create OAuth 2.0 credentials for package `org.turingpath.game`:
     - **Android Client #1 (Play App Signing)**: SHA-1 from Play Console *Setup → App signing → App signing key certificate*.
     - **Android Client #2 (Upload Keystore)**: SHA-1 from `keytool -list -keystore upload.keystore -v`.
     - **Android Client #3 (Debug)**: SHA-1 from `~/.android/debug.keystore`.
     - **Web Application Client**: save the Client ID & Secret (used for Supabase Google Auth, Credential Manager `google_web_client_id`, and Play Games `requestServerSideAccess`).
2. **Google Play Console**:
   - Create the app as a **Game** (`org.turingpath.game`) and enroll in **Play App Signing**.
   - Under *Grow users → Play Games Services → Setup and management → Configuration*, link your Google Cloud project, record the numeric **Game Services Project ID** (`APP_ID`), and link your Android + Game server credentials.
   - Add tester Gmail addresses under *Play Games Services → Testers* and Play Console Internal Testing.
3. **Achievements Roster (`core/achievements.gd` — 15 revealed + 1 hidden = 1,075 / 2,000 pts)**:

   | ID | Name | Type | Pts | Condition |
   | --- | --- | --- | ---: | --- |
   | `first_walk` | Hello, Turing | Standard | 15 | First campaign walk completed |
   | `first_bandana` | Park regular | Standard | 25 | Consecutive walks 1–10 (`bandana_progress >= 10`, Tennis Ball) |
   | `first_daily` | Morning walk | Standard | 25 | First Daily Walk completed |
   | `fetch_25` | Fetch fanatic | Incremental (25) | 30 | `stats.balls >= 25` |
   | `home_and_park` | Across the footbridge | Standard | 40 | Consecutive walks 1–40 (Home & Park complete) |
   | `dig_10` | Treasure nose | Incremental (10) | 40 | `stats.dig >= 10` |
   | `herd_10` | Shepherd at heart | Incremental (10) | 40 | `stats.pen >= 10` |
   | `agility_25` | Agility star | Incremental (25) | 40 | `stats.hoop >= 25` |
   | `daily_7` | Walking buddies | Incremental (7) | 60 | 7 distinct Daily Walk UTC dates |
   | `mexico_bound` | Southbound pup | Standard | 50 | Any walk completed in México (first reached at Walk 121) |
   | `tour_one` | First walks | Standard | 100 | Consecutive walks 1–200 (Tour 1 complete) |
   | `all_places` | World traveler | Incremental (16) | 100 | All 16 illustrated locations visited |
   | `tour_two` | Side by side | Standard | 125 | Consecutive walks 1–520 (Tour 2 complete) |
   | `all_bandanas` | Best in show | Incremental (15) | 135 | All 15 Tour-1 milestone bandanas unlocked (walks 1–180) |
   | `whole_trail` | Long way home | Incremental (840) | 200 | All 840 campaign walks completed |
   | `shortest_paws` | Shortest paws *(Hidden)* | Standard | 50 | 5×5+ campaign walk won in exact solver minimum moves |

   - Generate 512×512 transparent medallion PNG icons and Play Console import CSVs (written to gitignored `tools/play_console/`, outside `art/`):
     ```sh
     /Applications/Godot.app/Contents/MacOS/Godot --headless --path . --script res://tools/package_achievement_icons.gd
     ```
   - Zip the generated `tools/play_console/` contents (`AchievementsMetadata.csv`, `AchievementsIconsMappings.csv`, and all 16 PNGs at the zip root) and import via *Play Games Services → Achievements → Import achievements*.
   - Rename `Hello Turing` back to `Hello, Turing` in the Play Console UI (CSV bulk import forbids commas).
   - **Important**: Test thoroughly in Draft state before clicking *Publish* — once published, achievement type and initial state are permanent and achievements cannot be deleted.
   - Runtime sync uses monotonic `setSteps` / `unlock` calls gated by a local high-water-mark cache (`user://ach_sync.json`) and automatically reconciles retroactively on sign-in and after cloud merges.

---

## 4. Build the Android Kotlin Plugin & Export Play Store AAB

1. Build the Godot 4.7.2 Android Plugin v2 AAR binaries (`compileSdk = 36`, `minSdk = 24`, `play-services-games-v2:21.0.0`, Credential Manager `1.5.0`, `googleid:1.1.1`, Android Keystore AES-256-GCM — see `addons/turing_android/README.md`):
   ```sh
   cd addons/turing_android
   gradle :plugin:copyAars
   ```
2. Export a dual-ABI (`arm64-v8a` + `armeabi-v7a`) signed AAB using the checked-in ETC2/S3TC VRAM-compressed runtime PNGs (`compress/mode=2`). Use a PKCS12 upload keystore where the keystore password and key password match:
   ```sh
   GODOT_ANDROID_KEYSTORE_RELEASE_PATH=/path/to/upload.keystore \
   GODOT_ANDROID_KEYSTORE_RELEASE_USER=turing-upload \
   GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD='...' \
   python3 tools/package.py android --connected --android-aab 1 \
     --version-name 1.0.0 \
     --play-games-app-id 123456789012 \
     --templates "$HOME/Downloads/Godot_v4.7.2-stable_export_templates.tpz" \
     --output exports/playstore
   ```
3. Standard local playtests (`python3 tools/package.py android --android-playtest <N>`) and GitHub Actions APK releases (`.github/workflows/android-release.yml`, using `--android-release` or debug pre-releases) continue using the prebuilt APK template (`[preset.1]`) without requiring Gradle or Play Console credentials.

---

## 5. Build Sign in with Apple for iOS

Use Xcode, SCons and the [Godot 4.7.2 engine sources](https://github.com/godotengine/godot/tree/4.7.2-stable) matching the export template. Build the static library and generated plugin descriptor before packaging.

```sh
GODOT_SOURCE=/absolute/path/to/godot-4.7.2-stable ios/plugins/TuringApple/build.sh
python3 tools/package.py ios --connected --templates /path/to/Godot_v4.7.2-stable_export_templates.tpz
```

This plugin targets release builds for physical arm64 devices. Enable Sign in with Apple on the registered App ID, select the matching team and provisioning profile in the generated Xcode project, and verify the entitlement and privacy manifest on the archived target. The bridge presents AuthenticationServices and uses a device-only Keychain item. Google login on iOS is outside this plugin. See [Godot iOS plugins](https://docs.godotengine.org/en/stable/tutorials/platform/ios/ios_plugin.html) and [Supabase native Apple setup](https://supabase.com/docs/guides/auth/social-sign-in/auth-apple).

### Optional Game Center achievements

Register achievements in App Store Connect with identifiers matching `achievement_ids.ios` and enable Game Center for the same App ID. For example, map `first_walk` to `org.turingpath.ach.first_walk` once registered. Leave the mappings empty to omit Game Center buttons and the entitlement. The exporter adds the Game Center entitlement only when at least one ID is configured. Verify the provisioned target before distribution.

Players tap Game Center to authenticate independently of cloud sign-in. The bridge loads progress and submits a batch of new percentages. It remembers only acknowledged reports for the current player in memory. Changing the system player requires a new sign-in. Verify the dashboard, cancellation, progress and retries with sandbox accounts.

## 6. Supabase backend

1. Create a Supabase project and apply the SQL migration:
   ```sh
   supabase db push
   ```
   Apply both migrations. The first creates user-scoped tables, the private Apple token table and the atomic sync function. The second updates the sync function for concurrent uploads and ties, restricts API access, guards the Play Games ID and enables server-only Apple token RPCs. Existing installations that have applied 0001 need only 0002. Keep `private` outside PostgREST’s exposed schemas.
2. Enable the providers used by the package. Supply Google’s web and Android client IDs, and the Apple native bundle ID where applicable. Keep nonce verification enabled.
3. Set Edge Function secrets through a secure environment or the Supabase dashboard. The server uses the provided service role credential or a dedicated `TURING_SERVICE_KEY`. Set `GOOGLE_WEB_CLIENT_ID` and `GOOGLE_WEB_CLIENT_SECRET` for binding. Apple registration and deletion require `APPLE_TEAM_ID`, `APPLE_KEY_ID`, `APPLE_CLIENT_ID` (the native bundle ID) and `APPLE_PRIVATE_KEY` (the matching private key in PEM format). Deploy only to the intended project.

   ```sh
   supabase functions deploy bind-pgs
   supabase functions deploy register-apple
   supabase functions deploy delete-account
   ```

   Each function verifies the caller through Supabase Auth before using elevated credentials. Native sign-in forwards the single-use Apple code to `register-apple` after Supabase checks the ID token and nonce. The server [exchanges the code](https://developer.apple.com/documentation/signinwithapplerestapi/generate-and-validate-tokens), checks the signed identity against the linked Apple subject, and stores a refresh token for [revocation](https://developer.apple.com/documentation/signinwithapplerestapi/revoke-tokens). If registration fails, the client signs out without syncing. Account deletion stops on a token lookup error, missing Apple grant or failed revocation. Reauthenticate with Apple to replace a missing grant. Only confirmed revocation permits deletion of an Apple-linked account.

## 7. Verification before distribution

- Run Godot headless with `--script res://tests/connected_play.gd`, `--script res://tests/sync_merge.gd` and `--script res://tests/achievements.gd` in separate runs using a disposable profile. These use synthetic data and mock native and cloud calls.
- Run `deno check supabase/functions/*/index.ts` and `deno test --allow-env supabase/tests/deletion_test.ts`. The deletion test uses fake credentials and mocked HTTP responses.
- Run `psql -v ON_ERROR_STOP=1 -f supabase/tests/accounts.sql` only against a disposable migrated local database. It inserts fixtures in a transaction and rolls them back.
- Review `docs/web/privacy.html` and `docs/web/account-deletion.html`. Verify the operator contact, account request process, response times, host and links before publishing. Replace the draft mailbox text with the verified contact link and remove the draft notices. Confirm both configured URLs resolve and serve the reviewed pages without a login.
- On signed devices and disposable staging accounts, check provider cancellation, offline play, retry, session refresh, cross-device saves, Play Games reconciliation and deletion with and without a stored Apple grant. Confirm account removal, local-save retention and the final store disclosures. Local tests cannot establish live provider or store readiness.
