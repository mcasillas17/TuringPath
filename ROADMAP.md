# Turing Path

## Playtest · 840 walks

The [player and workbench](README.md) share the same rules and solver. The first 29 designs remain in their original file. The next 811 come from the [tour plan](tools/tour.txt) and a seeded layout generator across seven illustrated subworlds and 16 destinations. Campaign progression uses a rolling 3-walk frontier (`FRONTIER = 3`), awards all 15 milestone bandanas across Tour 1 (walks 10–180), tracks Gold Paw par solves, and pairs with a full-roster Daily Walk. See the [worksheet](CAMPAIGN.csv) for each puzzle’s objectives, move allowance, playtest question and shortest route. Use the level editor to save improvements.

| Walks | What to test |
| --- | --- |
| 1–10 | Learn to tap Turing each turn and make L-shaped jumps past apartment plants. |
| 11–20 | Fetch at Marymoor Park. The board grows from 4×4 to 5×5 at walk 16. |
| 21–29 | Stack rings largest first, then mix in Fetch. Walk 26 opens the first 6×6 board. |
| 30–200 | Try the full set of locations and mechanics on one board at a time across all seven subworlds (Tour 1 unlocks all 15 milestone bandanas through walk 180). |
| 201–260 | Learn to plan across two equal-size boards with one move budget and one carried power. |
| 261–840 | Mix board sizes and revisit the full set of locations. Both boards in a walk stay in the same place. |

## Completed engineering milestones

- **Core mechanics, pacing & ergonomics**: Verified solver pruning & two-board decomposition, parity-fixed opening budgets, Bark/traffic synergy, full-roster Daily Walk validation, rolling 3-walk campaign frontier, Tour-1 bandana milestones (`10..180`), Gold Paw par mastery, per-chapter replay bookmarks, commit-on-release touch input honoring Android edge-swipe cancellations, Board 2 Peek, Snappy pace, and desktop keyboard play.
- **Visual craft, audio & accessibility**: Bundled Nunito typography, 24×24 illustrated UI icons, sculpted regional board frames, procedural regional acoustic music loops, mobile haptics, in-app Licenses view, and responsive layouts verified across 7 phone, tablet, landscape, book, and tabletop form factors.
- **Performance & footprint**: Checked-in ETC2/S3TC VRAM-compressed PNGs (`compress/mode=2`), `low_processor_mode` with dirty-only redraw gating, shared `SpriteAtlas` & batched rendering, copy-on-write level storage, and LRU backdrop caching.
- **CI release automation**: Cross-platform `tools/package.py` and `.github/workflows/android-release.yml` for signed Android APK releases (plus debug pre-releases, `SHA256SUMS.txt`, and `Licenses` archives) and opt-in Play Store Gradle AAB exports (`--android-aab`).
- **Connected play foundation (offline-first)**: Implemented `core/achievements.gd` (15 revealed + 1 hidden achievements, 1,075 / 2,000 Play Games points), `core/sync_merge.gd` (deterministic CRDT/LWW merge engine keeping drafts and custom slots `>840` local), `services/` (`PlatformGames`, `AndroidPlayGames`, `SupabaseClient`, `AccountService`), Settings → Account & sync / in-app Delete Account UI, `addons/turing_android/` Kotlin v2 plugin (Play Games Services v2 + Credential Manager + Keystore AES-256-GCM), `tools/package_achievement_icons.gd`, `supabase/` SQL migration + RLS + `sync_player_state` RPC + `bind-pgs` & `delete-account` Edge Functions, static compliance pages (`docs/web/`), and `ios/PrivacyInfo.xcprivacy`. See [docs/CONNECTED-PLAY.md](docs/CONNECTED-PLAY.md).

## Before release

- Playtest the generated routes with people. Check for repetitive patterns, difficulty spikes, crowded boards and powers whose purpose is unclear. Use the adjustable extra moves to leave room for recovery. Keep free retries, no undo and no timer.
- Check readability, touch targets, memory use and battery life on physical Android phones, tablets, iPhones and iPads. On foldables, check cover-to-inner continuity, multi-window resizing, camera cutouts and tabletop posture. The current layout uses window geometry, reported cutouts and a manual tabletop option. Evaluate native hinge posture reporting on hardware.
- Check text entry with the on-screen keyboard and postcard saving on each OS. Add a native share sheet for Instagram, Facebook and other destinations.
- Provision long-lived signing identities (Play Store upload keystore + GitHub Actions secrets, Apple Developer Team ID & provisioning profiles), protect installed progress across updates, and complete Play Console Internal/Closed Testing and TestFlight reviews. See [docs/EXPORT.md](docs/EXPORT.md).

## Connected play

- **External provisioning (ready to wire per [docs/CONNECTED-PLAY.md](docs/CONNECTED-PLAY.md))**: Provision Google Cloud & Play Console (`org.turingpath.game` Game project, numeric `APP_ID`, Play App Signing / Upload / Debug OAuth SHA-1s, draft achievement import from `tools/package_achievement_icons.gd`, tester accounts), provision the Supabase project (`sb_publishable_` / `sb_secret_` keys, `supabase db push`, `bind-pgs` & `delete-account` Edge Function deployment), compile `addons/turing_android/` AARs, and host `docs/web/privacy.html` & `docs/web/account-deletion.html`.
- **Apple platforms (next phase)**: Add native iOS/macOS Sign in with Apple (`ASAuthorizationController`), Google Sign-In (`GoogleSignIn-iOS` / `ASWebAuthenticationSession`), Keychain token storage, and Apple Game Center (`IOSGameCenterBackend` plugging into `services/platform_games.gd`).
- **Sync & social follow-ups**: Optionally extend cloud sync to cover Gold Paw `optimal` mastery records and per-chapter `[replays]` bookmarks, and add optional friend and global Daily Walk rankings (equal ranks for equal move counts, leveraging `public.daily_records`).
- **Shareable Daily Walks & web player**: Give each Daily Walk a permanent puzzle ID and a dated link. Store its board, move limit and rules version so shared puzzles remain playable after generator changes. Open the link in the game or a browser using the same Godot rules. Keep the web version focused on Daily Walks.
