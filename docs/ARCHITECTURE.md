# Turing Path — Godot 4.7 Architecture

This document describes the finalized Godot 4.7 (GL Compatibility) architecture of Turing Path across macOS, Android (APK & Play Store AAB), and iOS.

## 1. Layer Boundaries & Module Map

```mermaid
flowchart TD
    subgraph Core["core/ (Pure Simulation & Persistence)"]
        Rules["PuzzleRules / BoardItems"]
        Solver["PuzzleSolver (BFS)"]
        Daily["DailyPuzzle"]
        Cat["CampaignCatalog"]
        Save["SaveRepository (profile_v2.json)"]
        WStore["WorkbenchStore"]
        Sync["Achievements / SyncMerge"]
    end

    subgraph Data["data/ (Typed Resource Assets)"]
        Reg["ContentRegistry (.tres)"]
        Models["PlaceData · BandanaData · LandmarkData · LessonData · AreaMapData"]
        Reg --> Models
    end

    subgraph Services["services/ (Autoloads & Connected Play)"]
        AL["AppCatalog · SaveStore · SettingsStore · AudioService · PlatformBridge"]
        CP["AccountService · AndroidPlayGames · SupabaseClient"]
    end

    subgraph Presentation["game/ · journey/ · ui/ · audio/ · shaders/ · theme/"]
        Shell["AppShell.tscn · ScreenRouter · AdaptiveSplitContainer"]
        Board["BoardView.tscn (5 Layers)"]
        Map["MapStage.tscn (Camera2D + Path2D/Curve2D + Line2D)"]
        A11y["AccessibilityOverlay (AccessKit) · UiTestDriver"]
        Audio["FoleyAudio + default_bus_layout.tres"]
        Theme["turing_theme.tres + GL Compatibility Shaders"]
    end

    Presentation --> Services
    Services --> Data
    Services --> Core
    Presentation --> Core
```

| Directory | Responsibility | Engine Dependencies |
| --- | --- | --- |
| `core/` | Pure headless puzzle rules, solver, daily generator, campaign catalog, atomic player persistence, editor store, achievements & cloud sync merge | `RefCounted` only (zero SceneTree/UI/audio dependencies) |
| `data/` | Typed `@tool` `Resource` schemas and baked `content_registry.tres` unifying places, bandanas, landmarks, lessons, and subworld `Curve2D` roads | `Resource`, `Curve2D` (zero workbench/mobile-excluded preloads) |
| `services/` | Thin, test-injectable Autoload singletons + Connected Play adapters (Google Play Games v2, Supabase Auth/sync) | `Node` / `RefCounted` |
| `game/` | Entry point (`main.tscn`/`main.gd`), layered `BoardView` (`board_view.tscn` + `board_layers/`), `SpriteAtlas` & pixel-art generators, GPU bandana shader helpers, bounded LRU `PlaceBackdrop`, persistent `PuzzleWorkbench` | `Control`, `CanvasItem`, `CPUParticles2D`, `ShaderMaterial` |
| `journey/` | Player shell, adaptive layout (`AdaptiveLayout`), `Curve2D`-backed `TrailStroll`, `FoleyAudio`, postcard `SubViewport` renderer, illustrated maps & screens | `Control`, `Node`, `SubViewport`, `AudioStreamPlayer` |
| `ui/` | Modular SceneTree UI foundation: `AppShell.tscn`, `AdaptiveSplitContainer`, `ScreenRouter`, unified `MapStage.tscn`, standalone themed `.tscn` screens, `AccessibilityOverlay`, `UiTestDriver`, shared `WalkHudPresenter` | `Control`, `Container`, `Node2D`, `Camera2D`, `Path2D`, `Line2D`, `Tween` |
| `audio/` | `default_bus_layout.tres` (`Master` limiter → `SFX`, `UI`, `Ambience`, `Music`) | `AudioBusLayout`, `AudioEffectLimiter` |
| `shaders/` | GL Compatibility `canvas_item` shaders (`bandana_recolor.gdshader`, `water_ripple.gdshader`) | OpenGL ES 3.0 / GL Compatibility |
| `theme/` | `turing_theme.gd` builder & baked `turing_theme.tres` (`Theme` + semantic `StyleBoxFlat` variations) | `Theme`, `StyleBoxFlat`, OFL Nunito & Jersey 10 fonts |
| `tools/` | Campaign generator (`build_journey.gd`), asset/theme/registry baker (`bake_atlases.gd`), multi-platform export packager (`package.py`) | Headless `SceneTree` / Python 3 |

All production scripts declare explicit, non-colliding `class_name` identifiers (`PuzzleRules`, `BoardItems`, `PuzzleSolver`, `PuzzleCatalog`, `DailyPuzzle`, `PuzzleDesigns`, `CampaignCatalog`, `SaveRepository`, `WorkbenchStore`, `PuzzleBoard`, `TuringPathApp`, `JourneyPlayer`, `FoleyAudio`, etc.).

---

## 2. SceneTree Composition, `AppShell`, and `ScreenRouter`

- **Entry point (`res://game/main.tscn` / `game/main.gd`)**: Boots `JourneyPlayer` (or `PuzzleWorkbench` with `--workbench`), applies mobile safe-area and display cutout/hinge geometry via `PlatformBridge.display_safe_frame()` and `AdaptiveLayout.panes()`, and routes Android `NOTIFICATION_WM_GO_BACK_REQUEST` / app lifecycle notifications cleanly.
- **Low-processor battery mode (`project.godot`)**: `run/low_processor_mode=true` (`low_processor_mode_sleep_usec=6900`) keeps idle CPU/GPU consumption minimal on mobile; screens redraw only on active animations, input, or dirty idle frames (`_needs_idle_redraw()`).
- **Modular SceneTree shell (`res://ui/app_shell.tscn`)**:
  - `AdaptiveSplitContainer` (`res://ui/adaptive_split_container.gd`): Real `Control` container wrapping `AdaptiveLayout.panes()` for portrait, landscape, tablet, foldable hinge, and tabletop postures (`primary_pane` + `secondary_pane`).
  - `ScreenRouter` (`res://ui/screen_router.gd`): Registers screen `PackedScene`s, manages modal stacks (`push_modal`/`pop_modal`), runs `Tween` entrance transitions respecting `ambient_motion`, and exposes `step_transition(delta)` calling `Tween.custom_step(delta)` for deterministic testing.
  - **Themed `.tscn` screens (`res://ui/screens/`)**: `settings_screen.tscn` (`SettingsScreen`, wired to `SettingsStore` with `CheckButton` controls and AccessKit labels) and `confirm_dialog.tscn` (`ConfirmDialogScreen`) establish the target pattern for incrementally migrating remaining legacy `journey/` screens out of the immediate-mode inheritance chain.

---

## 3. Autoload Services & Test-Injection Seams

Five lightweight Autoloads are registered in `project.godot` `[autoload]`:

| Autoload | Script | Role | Test Isolation |
| --- | --- | --- | --- |
| `AppCatalog` | `res://services/app_catalog.gd` | Lazy-loads `res://data/content_registry.tres` and shared read-only `CampaignCatalog` | `override_for_test()` / `reset()` |
| `SaveStore` | `res://services/save_store_service.gd` | Wraps `SaveRepository` (`profile_v2.json`), forwarding progress/profile/wardrobe/daily signals | Lazy-init (never touches `user://` until called); `use_isolated(folder)` / `reset()` |
| `SettingsStore` | `res://services/settings_store.gd` | Reactive device preferences (`sound_enabled`, `ambient_motion`, `travel_motion`, `tabletop`) emitting `setting_changed` | `reset()` |
| `AudioService` | `res://services/audio_service.gd` | Wraps `FoleyAudio` with bus routing | `override_for_test(custom_foley)` |
| `PlatformBridge` | `res://services/platform_bridge.gd` | Abstracts safe-area/cutout queries, postcard saving, virtual keyboard detection, and pluggable cloud/achievement adapters | `set_cloud_adapter()` / `set_achievements_adapter()` |

**Important Godot standalone-test convention**: Because headless tests run via `godot --script res://tests/<suite>.gd` (standalone `SceneTree` without booting `main_scene`), runtime scripts look up Autoloads dynamically via `get_node_or_null("/root/<Name>")` with safe fallbacks so every script compiles and runs identically in both full app launches and standalone `--script` runners.

Connected Play adapters (`services/account_service.gd`, `services/android_play_games.gd`, `services/platform_games.gd`, `services/null_platform_games.gd`, `services/supabase_client.gd`) coexist cleanly under `services/` alongside the five Autoloads.

---

## 4. Typed `Resource` Data Model & `ContentRegistry`

Metadata previously scattered across hardcoded dictionaries is unified into typed `@tool` `Resource` classes under `res://data/`:

- `PlaceData` (`data/place_data.gd`): ID, display name, region, high-contrast board `surface_palette`, trail atlas & world sheet indices, journal caption, atmosphere lights/petals, landmark names, overview/area pins, and `BandanaData` reference.
- `BandanaData` (`data/bandana_data.gd`): ID, display name, Tour-1 unlock `milestone_walk`, wardrobe tint, 3-tone `fabric_colors`, and 7×7 `motif_pattern`.
- `LandmarkData` (`data/landmark_data.gd`): Place, display name, normalized map anchor, visit tier, and ordering.
- `LessonData` (`data/lesson_data.gd`): Field guide key, heading, and wrapped lines.
- `AreaMapData` (`data/area_map_data.gd`): Subworld ID, display name, texture key, chapter slot range, water glints, ferry `piers`, and native `Curve2D` `road_curves`.
- `ContentRegistry` (`data/content_registry.gd` → baked `res://data/content_registry.tres`): Indexed lookup container with `validate() -> PackedStringArray` asserting all 16 places, 16 bandanas, 87 landmarks, 21 lessons, 7 subworld areas, valid `Curve2D` roads, and resident textures.

**Mobile export invariant**: `data/content_registry.gd` must never `preload` editor-only scripts (`game/workbench.gd`, `game/wardrobe.gd`, `game/interface.gd`) because Android/iOS presets exclude them in `export_presets.cfg`.

Regenerate `res://data/content_registry.tres` and `res://theme/turing_theme.tres` after updating place/bandana/theme data:

```sh
godot --headless --script res://tools/bake_atlases.gd
```

---

## 5. Core Simulation & Persistence Split

- **Pure simulation (`core/rules.gd`, `core/items.gd`, `core/solver.gd`, `core/daily.gd`)**:
  - Single source of truth shared by gameplay, workbench, campaign generator, and tests.
  - `PuzzleSolver.solve()` retains lightweight `[Vector3i, Dictionary]` BFS state keys (`MAX_STATES := 120000`, with precomputed SHA-256-verified routes in `levels/routes.json`). Do **not** allocate `Resource` instances inside the solver BFS inner loop.
- **Split of `core/designs.gd` (`PuzzleDesigns`)**:
  - `CampaignCatalog` (`core/campaign_catalog.gd`): Shared read-only repository of the 840 original levels + chapter boundaries. Player mode (`PuzzleDesigns.new("", true)`) shares read-only level dictionaries via copy-on-write (`_detach`) instead of deep-copying 840 puzzles twice on launch.
  - `SaveRepository` (`core/save_store.gd`): Atomic (`temp + flush + DirAccess.rename_absolute`), schema-versioned (`schema_version = 2`) player save at `profile_v2.json`. Automatically performs lossless migration from legacy `trail.cfg` + `progress.json` + `wardrobe.json` (ignoring stale unlocked lists since consecutive wins own unlocks), records permanent Daily Walk snapshots with `rules_version`, and implements deterministic CRDT `merge_remote()` (set-union wins with earliest timestamp, `min()` daily moves, `max()` discoveries/stats, preserved first-visit memories, LWW profile identity) aligned with `core/sync_merge.gd` and `core/achievements.gd`.
  - `WorkbenchStore` (`core/workbench_store.gd`): Editor-only persistence for `level_NNN.json`, `draft_NNN.json`, `previous_NNN.json`, `conflict_<pid>_NNN.json`, multi-window `_seen` conflict protection, and `workbench.json`.

---

## 6. Layered `BoardView` & Persistent `Workbench`

### Layered `BoardView` (`res://game/board_view.tscn`)
`PuzzleBoard` (`game/board.gd`) acts as `BoardController` managing input (release-tap + Android `event.canceled`, ~0.25s late-hop input buffer, desktop keyboard cursor `handle_key`), animation clocks (`snappy` 2× pace, hop juice), Board 2 Peek (`_view_floor()`), per-turn cached `Items.traffic()` (`current_traffic_plans()`), dirty-only scenery ticks (`_scenery_tick_changed()`), and five dedicated child layer nodes under `res://game/board_layers/`:

1. `BoardGridLayer` (`grid_layer.gd`): Backdrop, sculpted 3D slab frame, GL-batched Pass 1 untextured fills + biome seams + icy batch + snow/ice gold highlights + colored traffic reservations + Nunito coordinates. **Skips redraws during idle plant sway and actor animation ticks.**
2. `BoardActorsLayer` (`actors_layer.gd`): Pass 2 shared-atlas obstacles, props, `FetchArt.draw_basket`, `Items.roam_heading`, multi-actor colored pips, plate-to-gate circuits, traffic links, moving actors, dust puffs, warm ground halo, squash/stretch bounce, and Turing.
3. `BoardHighlightLayer` (`highlight_layer.gd`): Foreground snow/ice-aware `landing_corners`, mud/tunnel chain previews, keyboard selection cursor, and Board 2 Peek border.
4. `BoardVfxLayer` (`vfx_layer.gd`): Falling petals, win finish glints, dig/hoop bursts, pickup sparks, flying ball/ring arcs, ear-perk/missed-tile cues, floating pickup callout pills, plus a `CPUParticles2D` burst emitter.
5. `BoardCrossingStage` (`crossing_stage.gd`): Dedicated crossing canvas shown only when `riding == true` (elevator, water crossing with `water_ripple.gdshader`, or land crossing) while the gameplay layers hide.

### Persistent `Workbench` (`game/interface.gd`, `game/workbench.gd`, `game/wardrobe.gd`)
`WorkbenchInterface` replaces destructive per-update `wipe()` calls with pooled persistent controls (`begin_frame()` / `end_frame()`), a cached `StyleBoxFlat` dictionary (`_style_cache`), `res://theme/turing_theme.tres`, persistent `LineEdit` widgets (preserving keyboard focus and caret across edits), and shared `WalkHudPresenter` (`res://ui/walk_hud_presenter.gd`) for Play-mode metrics and objective tags.

---

## 7. Unified `MapStage` & Texture Residency

- **`MapStage` (`res://ui/map_stage.tscn` / `ui/map_stage.gd`)**: Unified Godot 2D map engine combining `Sprite2D`, `Camera2D` (bounds-clamped `pan()`, `zoom_at()`, `Tween`-eased `focus_on()`), `Path2D`/`Curve2D`, `PathFollow2D`, and GPU-batched 3-layer `Line2D` roads (`RoadShadow`, `RoadBorder`, `RoadFill`), with deterministic `step(delta)` (`Tween.custom_step(delta)`) for tests.
- **`TrailStroll` (`journey/stroll.gd`)**: Uses Godot's native C++ `Curve2D` (`get_baked_length()`, `sample_baked()`) for constant-speed road traversal and ferry spans.
- **Bounded texture residency (`game/places.gd`, `journey/world.gd`, `journey/trail.gd`)**: `PlaceBackdrop` bounds `trails-*.png` sheets to a 2-sheet LRU (`MAX_CACHED_SHEETS := 2`), lazily loads `marymoor-route.png`, and provides `ResourceLoader.load_threaded_request()` async preloading (`preload_async()` / `preload_place_async()` / `load_texture()`) for adjacent subworlds and destinations.

---

## 8. Audio, Input, Theme, Shaders & Accessibility

- **Audio (`res://audio/default_bus_layout.tres` + `journey/foley.gd`)**:
  - Five-bus hierarchy: `Master` (with `AudioEffectLimiter`, ceiling `-0.5 dB`, threshold `-2.0 dB`) ← `SFX`, `UI`, `Ambience`, `Music`.
  - Clip events use `AudioStreamRandomizer` (sequential multi-take `bark`, pitch-varied single takes); muting toggles `AudioServer.set_bus_mute()` on gameplay/UI/ambience buses and independently on `Music` for procedural regional acoustic loops.
- **Input (`project.godot` `[input]`)**:
  - Semantic actions `ui_back`, `nav_prev`, `nav_next`, `nav_up`, `nav_down`, and `editor_save` are handled in `_unhandled_input()` in `journey/player.gd` (preserving desktop keyboard board play `Arrows`/`WASD`/`Space`/`Enter`/`1-3`/`P`/`R`/`H`/`?` and `"world"` arrow-key panning) and `game/workbench.gd`.
- **Theme (`res://theme/turing_theme.tres`)**:
  - Generated by `TuringThemeBuilder` (`theme/turing_theme.gd`) using OFL `Nunito-SemiBold.ttf` and `Jersey10-Regular.ttf`, with semantic type variations (`PrimaryButton`, `ActionButton`, `MutedButton`, `DangerButton`, `WoodSign`, `ParchmentPlaque`, `LeatherBar`, `HeadingLabel`, `CaptionLabel`).
- **GL Compatibility Shaders (`res://shaders/`)**:
  - `bandana_recolor.gdshader` + `BandanaRenderer.create_shader_material()` / `cloth_mask()` (built directly over zero-retained-CPU-Image `_mask_for_sheet()`).
  - `water_ripple.gdshader` for GPU water gradient and shimmer effects.
- **Accessibility & Testing (`res://ui/accessibility_overlay.gd`, `res://ui/ui_test_driver.gd`)**:
  - `AccessibilityOverlay` is mounted inside `JourneyPlayer` and mirrors active hit targets into real, transparent, non-blocking Godot `Button` controls with exact screen rects, semantic `accessibility_name`, and activation callbacks — exposing native VoiceOver (iOS/macOS) and TalkBack (Android) AccessKit controls across all 16 player screens.
  - `UiTestDriver` resolves interactive elements uniformly across native `Control` trees and legacy hit lists, and validates that every visible interactive `BaseButton` has an accessible label (`check_accessible_controls()`).

---

## 9. Packaging & Export Rules (`tools/package.py` & `export_presets.cfg`)

- `tools/package.py`'s `stage()` allow-list stages all runtime folders:
  `("core", "services", "game", "journey", "art", "audio", "data", "shaders", "theme", "ui")`
  and all runtime extensions:
  `{".gd", ".uid", ".tscn", ".tres", ".res", ".gdshader", ".import", ".svg", ".png", ".ttf", ".wav"}`
  while excluding dev/reference art (`EXCLUDED_ART`), tests, tools, and editor plugins (except `addons/turing_android` for Play Store AAB builds).
- `export_presets.cfg` uses `export_filter="all_resources"`, automatically packing all `.tscn`, `.tres`, `.gdshader`, `.gd`, and `.uid` assets not listed in `exclude_filter`.
- Verification runs `tools/package.py` staging checks, `godot --headless --import`, all 24 headless suites (including `tests/architecture.gd`, `tests/achievements.gd`, `tests/sync_merge.gd`, `tests/journey.gd`, and 60fps `tests/campaign_input.gd`), all 8 graphical suites (`scenery`, `hop`, `board_journey`, `journal`, `walk_ui`, `menus`, `motion`, `trail`), and a `main.tscn` Autoload boot smoke check.
