# Turing Path performance and resource footprint

Turing Path is a 2D GL Compatibility game targeting Android, iOS, and macOS with 840 walks (1,480 boards), 16 illustrated locations, seven detailed subworlds, and two regional overviews. This document records the performance architecture, memory and rendering budgets, verified before/after measurements, and contributor guardrails introduced in PR #6 (`dbb56cb`) and kept current with subsequent `main` changes.

## Verified before / after benchmarks

Measurements below compare the pre-optimization baseline (`9e74148`, post-PR #2) against the PR #6 optimization pass (`dbb56cb`) on Godot 4.7.2 (Apple Silicon, 432 × 844 phone viewport, isolated headless/graphical benchmarks):

| Metric | Before (`9e74148`) | After (`dbb56cb`) | Improvement |
| --- | ---: | ---: | --- |
| Shipped 29 PNG `.ctex` (PCK / APK ZIP) | `70.68 MiB` checked-in / `27.91 MiB` temp WebP `q=0.95` | **`24.78 MiB` PCK / `18.71 MiB` APK ZIP** | **-73.5% vs. checked-in / -33.0% (-9.20 MiB) vs. WebP `q=0.95` APK** |
| Total 29-texture GPU VRAM | `174.01 MiB` (uncompressed RGBA8) | **`24.78 MiB`** (ETC2 / S3TC) | **-85.8% VRAM** |
| World chart sync `load()` (5-chart avg) | `42.49 ms` (WebP `q=0.95`) / `25.33 ms` (lossless) | **`0.24 ms`** (ETC2 / S3TC) | **177× faster than WebP `q=0.95`** |
| Peak static RAM (headless benchmark) | `120.26 MiB` | **`70.82 MiB`** | **-41.1% (-49.44 MiB)** |
| `Designs.new()` heap RAM (player mode) | `+12.87 MiB` (+`3.32 MiB` 4th copy in `atlas.gd`) | **`+6.28 MiB`** | **-51.2% (-6.59 MiB+)** |
| `Bandana._sheets` retained CPU RAM | `~24.5 MiB` (5 full sheets) | **`0 B`** (`~166 KiB` cloth masks) | **-99.3% CPU RAM** |
| `Bandana` map-walk paint per pose | `1.30 ms/pose` (`23.0 ms` 1st-stroll spike) | **`0.18 ms/pose`** | **7.2× faster** |
| `Board` 8×8 idle GL batch breaks | `119` (`44` `draw_set_transform`) | **`6`** (`0` `draw_set_transform`) | **-95.0% GL draw calls** |
| `Board` 8×8 selected GL batch breaks | `123` | **`11`** | **-91.1% GL draw calls** |
| `Player[map+stamps]` draw calls / CPU | `2,097` / `4.02 ms` | **`642` / `0.57 ms`** | **-69.4% calls / 7.1× faster** |
| `Player[map:trail-park]` draw calls / CPU | `1,328` / `2.85 ms` (`39` polylines) | **`453` / `0.45 ms`** (`3` polylines) | **-65.9% calls / 6.3× faster** |
| `Player[world:overviewWA]` draw calls / CPU | `983` / `0.77 ms` (`298` circles) | **`349` / `0.36 ms`** (`0` circles) | **-64.5% calls / 2.1× faster** |
| `Player[title]` draw calls / CPU | `1,252` / `1.24 ms` | **`406` / `0.50 ms`** | **-67.6% calls / 2.5× faster** |
| `tests/journey.gd` (840-walk solve) | `28,729 ms` (longest `1,770 ms`) | **`18,657 ms` (longest `827 ms`)** | **-35.1% total / -53.3% longest** |

> At commit `23342ca` ( after PR #8 increased `MAX_STATES` to `120,000`, added two-board decomposition + `_lower_bound()` pruning, and updated campaign layouts to 15,096 moves / 71 power transfers), `tests/journey.gd` completes all 840 solves and replays in `~24.4 s`.

---

## 1. Texture, asset, and install footprint architecture

### Checked-in hardware VRAM compression (`compress/mode=2`)

The 34 compressed gameplay PNGs — two story sheets, two city sheets and the 19 world/area/regional maps under `art/worlds/`, `art/trails-0..3.png`, `art/marymoor-route.png`, `art/crossings.png`, and the 5 Turing character sheets (`art/turing-idle.png`, `art/turing-hop-right.png`, `art/turing-hop-left.png`, `art/turing-hop-down.png`, `art/turing-map-walk.png`) — use checked-in hardware VRAM compression:

- `project.godot` enables both `textures/vram_compression/import_etc2_astc=true` (Android/iOS ETC2) and `textures/vram_compression/import_s3tc_bptc=true` (macOS S3TC).
- Every shipped runtime `.png.import` sets `compress/mode=2` and `compress/high_quality=false` (`4 bpp` RGB / `8 bpp` RGBA hardware blocks).
- Each platform exporter packs only its own variant (`.etc2.ctex` on Android/iOS, `.s3tc.ctex` on macOS).

**Why ETC2/S3TC replaced temporary WebP `q=0.95`**: PR #2 temporarily overrode scenery `.import` files to Lossy WebP `q=0.95` inside `tools/package.py`. Because WebP `q=0.95` sits on the flat tail of the rate-distortion curve for noisy painted artwork, it produced a larger APK texture payload (`27.91 MiB` vs. `18.71 MiB` ZIP-deflated ETC2), saved **0% GPU VRAM** (decompressing every chart into `6.00 MiB` RGBA8 on CPU), and caused a `42.49 ms/chart` synchronous decode stall on Apple Silicon (`120–200+ ms` on mid-range mobile) when swiping between subworlds. Hardware ETC2/S3TC uploads compressed blocks directly (`0.24 ms/chart`, **177× faster**) while reducing total 29-texture VRAM by **85.8%**.

### Trimmed and right-sized textures

- **`art/worlds/marquesa.png`**: Cropped from `1536 × 1024` to `768 × 1024` (removing the unused right 50% panel). `journey/trail.gd` computes `panel_uv` dynamically from `pair.size()` in `Landmarks.PAIRS` so single-panel sheets (`park`, `marquesa`) and two-panel sheets share one code path.
- **`art/worlds/clouds.png`**: Downscaled from `1774 × 887` to `888 × 444` (multiples of 4 for clean 4×4 ETC2/S3TC blocks), cutting cloud VRAM by 16× (`6.00 MiB → 0.38 MiB`) with visually indistinguishable soft scrolling clouds.

### Audio, fonts, and scripts

- **Audio (`art/foley/*.wav`)**: All 13 mono 24 kHz sound effects use Godot's Quite OK Audio codec (`compress/mode=2` in `.wav.import`), compressing `474.7 KiB` of raw PCM WAV down to **`97.1 KiB`** of `.sample` files (80% reduction). Procedural effects in `journey/foley.gd` synthesize lazily on demand into ~`121 KiB` of RAM.
- **Music** uses four 32-second mono Vorbis loops and one 12-second stereo patio cue in `art/music/` (about 503 KiB total). This removes runtime music synthesis and the looping PCM buffer from the Android audio path.
- **Fonts (`art/type/*.ttf`)**: Dynamic font files (`Jersey10-Regular`, `PixelifySans`, `Nunito-Bold`, `Nunito-SemiBold`) ship with `compress=true` inside `.fontdata`.
- **Scripts**: All export presets use `script_export_mode=2` (tokenized GDScript bytecode).

### Export filters and packaging hygiene

- **`tools/package.py`**: Uses checked-in `.import` settings directly (no temporary `compress_scenery()` WebP override) and filters `EXCLUDED_ART` (`turing-sit.png`, `sprites.png`, `turing-leap-frames.png`, `turing-walk-frames.png`, `turing-hop.png`, `blanket.svg`, `exit.svg`, `flag.svg`, `plant.svg`) during `stage()` so excluded legacy assets are neither imported nor staged.
- **`export_presets.cfg`**:
  - All presets (`[preset.0]` macOS, `[preset.1]` Android APK, `[preset.2]` iOS, `[preset.3]` Android Play Store AAB) exclude tests, tools, docs, `supabase/*`, `ios/*`, `connected_play.example.json`, `CAMPAIGN.csv`, legacy reference PNGs, unused SVGs, and `art/android-icon.png` from `.pck`/APK assets.
  - Mobile presets (`[preset.1]`, `[preset.2]`, `[preset.3]`) also exclude workbench-only runtime files (`art/arrow.svg`, `game/workbench.gd`, `game/wardrobe.gd`, `game/interface.gd`) that are unreachable without `--workbench`.

### Future optional binary-size reduction (custom Godot templates)

Because Turing Path uses **zero 3D, zero 2D/3D physics, zero navigation, zero XR, zero Vulkan/Metal/D3D12 (GL Compatibility only), and zero multiplayer/WebRTC**, stock Godot 4.7.2 templates account for roughly half of an ARM64 APK (`~26.7 MB`). For Play Store releases, use `[preset.3]` (`--android-aab`) so devices receive a single ABI slice. To shrink binaries further (~50–65% smaller engine binaries across Android, iOS, and macOS), compile custom Godot 4.7.2 release templates with unused subsystems disabled:

```sh
scons target=template_release optimize=size lto=full \
  disable_3d=yes disable_physics_2d=yes disable_physics_3d=yes \
  disable_navigation_2d=yes disable_navigation_3d=yes disable_xr=yes \
  vulkan=no metal=no d3d12=no opengl3=yes
```

*(Keep `text_server_adv` or verify `text_server_fb` renders Spanish diacritics such as `Ángel`, `Coyoacán`, and `México` cleanly before stripping ICU/HarfBuzz.)*

---

## 2. Memory (RAM & VRAM) and asset lifecycle rules

### Bandana cloth masks (`game/bandana.gd`)

Previously, `Bandana._sheets` retained full CPU `Image` copies of all 5 Turing sheets (`~24.5 MiB` RAM) permanently, re-ran pixel flood-fills per theme (`1.30 ms/pose`, causing `23 ms` mid-stroll hitches on Apple Silicon), and created up to `51 × 15 = 765` separate `ImageTexture` objects.

Current architecture:
- `_mask_for_sheet()` calls `sheet.get_image()` **at most once per sheet** (automatically calling `img.decompress()` when the texture is ETC2/S3TC VRAM-compressed), extracts compact 1-byte `PackedByteArray` cloth masks for every registered pose in `SHEET_ORIGINS` (`~166 KiB` total across all 51 poses — **150× smaller than `24.5 MiB`**), and immediately lets the full `Image` be freed (`0 B` retained).
- `_paint_mask()` linearly renders a theme from the cached mask (`0.18 ms/pose`) and packs the resulting patch onto a shared `SpriteAtlas` (`512 × 512`), returning an `AtlasTexture`.
- `Bandana.cloth(atlas, window, theme)` remains available for offline icon tooling (`tools/package_icon.gd`).

### Character and scenery lazy loading & eviction

| Resource | Owner | Lifecycle rule |
| --- | --- | --- |
| `turing-idle.png` & `_seated` cels | `game/illustration.gd` | `prepare_idle()` lazy-loads `turing-idle.png`, registers all 12 cels into one packed `1376 × 1170` `_idle_atlas` (12 `AtlasTexture` handles sharing 1 GPU bind), and lets `turing-idle.png` release immediately. |
| `turing-hop-{right,left,down}.png` | `game/illustration.gd` | Lazy-loaded on first hop in each direction (`_hop_right`, `_hop_left`, `_hop_down`) instead of preloaded at boot. |
| `turing-map-walk.png` | `journey/stroll.gd` | Lazy-loaded via `Stroll.sheet()` on first map stroll instead of preloaded at boot. |
| `art/worlds/clouds.png` | `journey/world.gd` | Lazy-loaded via `clouds_texture()` and cleared (`_clouds = null`) whenever leaving both `"world"` and `"map"`. |
| Subworld / regional `chart` | `journey/world.gd` | Only the current and previous chart stay resident for quick return trips. Both are released when leaving `"world"` except for a detour through `"directory"`. Unvisited neighbors are never queued. |
| Trail destination `map_sheet` | `journey/trail.gd` | Cleared (`map_sheet = null`) when leaving `"map"` (except `"directory"`), avoiding co-residency with `chart` or active gameplay. |
| `trails-0..3.png` & `marymoor-route.png` | `game/places.gd`, `game/illustration.gd` | The two-sheet cache holds up to 1.5 MiB ETC2. The visible directory page keeps references to all its thumbnails, including a third sheet on pages 2, 6 and 10. Switching pages replaces those references. The home painting loads on demand. |
| Trail map background overdraw | `journey/trail.gd` | `trail_view()` fills `view_rect()` with solid `SPRUCE` behind `map_sheet` instead of rendering occluded `scenery(map_key)` (`trails-*.png`) full-screen underneath. |
| Postcard `print_image` / `print_texture` | `journey/results.gd` | Both `864 × 1080` buffers (`3.56 MiB` RAM + `3.56 MiB` VRAM) are cleared in `goto()` when leaving `"card"` (guarded by `print_image != null` so mock test textures remain intact). |
| `game/workbench.gd` | `game/main.gd` | Loaded dynamically via `load()` only when `--workbench` is passed on the command line. |
| `PixelifySans.ttf` | `journey/canvas.gd` | Unused `BODY` preload removed from `canvas.gd` (loaded only by `journey/postcard.gd`). |
| Duplicate procedural caches | `game/trail_art.gd`, `game/journey_art.gd` | `TrailArt.landmark()` keys `_frames` by species (`sandcastle`/`apple_tree`/`pine`) instead of 4 duplicate pine place keys; `JourneyArt.boat()` keys `_boats` by hull (`trajinera`/`sailboat`/`ferry`) instead of 3 duplicate ferry place keys. |

### Campaign level storage and progress hashing (`core/designs.gd`, `journey/atlas.gd`)

- **Copy-on-Write level arrays**: Previously, `Designs._init()` plus `Atlas.load_campaign()` created **4 full deep copies** of all 840 levels (1,480 boards, `~16.2 MiB` heap RAM for `428 KiB` of JSON). Now:
  - `Designs._init(path, readonly)` initializes `levels` and `saved` as shallow array copies sharing immutable level dictionaries.
  - `Atlas.load_campaign()` constructs `Designs.new("", true)` (`_readonly = true`) and slices `book.saved` shallowly (`deep = false`), keeping a single copy in memory (`+6.28 MiB`) and skipping workbench draft scans.
  - In workbench mode (`_readonly = false`), `active()` calls `_detach(current)` to deep-copy only the single slot being inspected/edited.
- **Cached `_win_key()` & edit validation**: `_win_keys` caches SHA-256 layout digests per `[index, same_saved]` (invalidated on `_edited()`, `save()`, and `_load_files()`), eliminating duplicate startup hashing between `Designs._advance_bandanas()` and `Atlas.load_campaign()`. `_load_files()` validates checkpoints via `Solver.campaign_answer(slot, data)` so unchanged edits hit `routes.json` instead of running live BFS at boot.

---

## 3. Rendering, batching, battery, and solver budgets

### Low-processor mode and dirty-only redraw gating

- **`project.godot`**: Enables `application/run/low_processor_mode=true` with `run/low_processor_mode_sleep_usec=6900` (Godot's recommended sleep interval that lets the GPU sleep at **0 FPS** when idle while preserving smooth 60/120 Hz pacing during active hops and map strolls).
- **`journey/player.gd` (`_needs_idle_redraw()`)**:
  - **0 Hz (never redraws while idle)** on `"settings"`, `"licenses"`, `"account"`, `"delete_confirm"`, `"directory"`, `"confirm"`, `"card"`, `"lost"`, `"walk"` HUD while goals remain, `"album"` medals view, `"closet"` grid or locked non-snow views, and `"guide"` pages without animated `flag`/`exit`/`lift` icons. Event-driven updates (taps, `account.state_changed`, `notice_time` expiry, `pickup_time` expiry) explicitly call `queue_redraw()`.
  - **Pose-change-only wakeups** (`idle_pose() != _last_idle_pose`) on `"profile"`, scrapbook `"album"`, and settled `"won"` screens.
  - **Active ambient cadence** (`0.018s` / ~55 fps when `ambient_motion` is enabled) only on screens with continuous ambient motion (`title`, `map`, `world`, unlocked `closet`, and short entrance transitions).
- **`game/board.gd` (`advance_time()` / `_scenery_tick_changed()`)**: Advances scenery at `SCENERY_FPS = 12` but calls `queue_redraw()` **only** when `advance_plants()` changes a plant pose/petal or `_scenery_tick_changed()` detects a visible finish-frame or ambient-glint transition (`editing or run == null` returns `false`, and negative pocket keys in `run.items` are skipped with `tile >= 0`).
- **Graphical `SubViewport` test invariant**: Under `low_processor_mode=true`, Godot 4's `RenderingServerDefault::_draw()` resets `changes = 0` *after* emitting `frame_post_draw`. Any coroutine awaiting `RenderingServer.frame_post_draw` repeatedly (such as `tests/{hop,scenery,motion,walk_ui,menus,trail}.gd`) must execute `await process_frame` **before** `queue_redraw()` and `await RenderingServer.frame_post_draw`, so the dirty flag is never wiped by the previous draw's cleanup. Similarly, `journey/results.gd:print_postcard()` explicitly calls `card.queue_redraw()` before awaiting `frame_post_draw`.

### Shared `SpriteAtlas` and CanvasItem draw-call batching

- **`game/sprite_atlas.gd` (`SpriteAtlas`)**: A shelf-packing dynamic RGBA8 atlas (`512 × 512` pages with 1 px transparent gutters) that returns `AtlasTexture` handles. On real GPUs it updates in place via `ImageTexture.update()`; under Godot's `--headless` Dummy renderer (`DisplayServer.get_name() == "headless"`), it refreshes via `ImageTexture.create_from_image()` and rebinds page handles so `AtlasTexture.get_image()` unit tests remain pixel-exact.
- **Board rendering (`game/pixel_art.gd`, `game/board.gd`, `game/fetch_art.gd`, `game/*_art.gd`)**:
  - All small board props (`FetchArt`, `GardenArt`, `FieldArt`, `TrailArt`, `FinishArt`, `RingArt`, `Waymark`), UI bitmap stamps (`canvas.gd`, `journal.gd`), and a pre-rendered `64 × 16` oval shadow (`PixelArt.shadow_sprite()`) pack into `PixelArt._atlas`.
  - `Illustration.shadow()` draws `PixelArt.shadow_sprite()` instead of calling `draw_set_transform()` + `draw_circle()`, eliminating all 44 matrix-transform batch breaks on an 8×8 board.
  - BoardView separates grid, actors, highlights, effects and crossing layers. Each redraws only when needed. The older draw-call benchmarks above predate the layered renderer and shader overlays.
  - `Board` caches `Items.traffic()` into `_plans` (`_plans_dirty`), recomputing only on `setup()`, `land()`, `skip_ride()`, or while `editing`.
  - `FetchArt.draw_basket()` composites the basket from **12 fixed sprites** (`_basket_back`, 6 seated ball icons, 5 `_basket_fronts`, and glint) on `PixelArt._atlas`, replacing unbounded per-`(bitmask, total, swing)` GPU textures.
- **Map, world, and UI batching**:
  - `journey/footpath.gd`: `Footpath.road()` merges consecutive visible open/locked segments into contiguous polylines (`39 → 3` polylines on `map:trail-park`).
  - `journey/world.gd`: `world_route()` caches normalized dot coordinates per `[overview, first, end_id, route_index, complete.size()]` and draws them with two pre-baked `_route_dot()` `AtlasTexture` sprites (`298` `draw_circle()` calls → `0`).
  - `journey/canvas.gd` & `journey/journal.gd`: `stamp()`, `paw()`, and `sprig()` pack onto `PixelArt._atlas`; `_fit_type()` uses a bounded 512-entry cache with proportional initial point-size estimation; `_print_line()` quantizes text oversampling to `maxf(0.5, snappedf(scale.x, 0.25))` to prevent font-atlas churn during fractional window resizes.
  - `journey/stamp_book.gd`: `walk_stamp()` caches perforated stamp frame textures (`_stamp_frames`, capped at 32 entries), eliminating ~52 `draw_rect()` calls per visible stamp.

### Solver and Daily Walk hot paths (`core/daily.gd`, `core/items.gd`, `core/rules.gd`, `core/solver.gd`)

- **Daily Walk (`core/daily.gd`, `journey/walk.gd`)**: `Daily.generate_with_limit(day)` returns `{"level", "limit", "minimum"}` from the internal solver pass so `walk.gd` never runs a duplicate `Solver.solve()` when starting a Daily Walk.
- **Zero-waste BFS inner loop**:
  - `Rules.options(..., track_motion = false)` passes shared `Rules._EMPTY_MOTION` and `record_path = false` to `Items.slide()`/`Items.after()`, eliminating per-candidate `motion` dictionary allocations during search.
  - `Items.after()` returns `before` directly (zero `duplicate()` or `sort()`) when no inventory, terrain, traffic, or sheep state changes.
  - `Items.truck()` uses prefix checks (`begins_with`) instead of `get_slice()` string allocations; `Items.traffic()` fills a `reserved_out` dictionary for O(1) lookup in `Items.slide()`.
  - `Rules.options()` generates `dash` and `diagonal` targets in `O(side)` steps in ascending row-major tile order, preserving 100% identical BFS route tie-breaking with `levels/routes.json`.
  - `Solver.solve()` performs a single `ids.get(dest, -1)` lookup per neighbor (halving deep Dictionary hashing), stores neighbors in `PackedInt32Array`, decomposes independent two-board levels (when Board 1 has no power pickup), and prunes branches exceeding `budget` via admissible `_lower_bound()`. Mid-walk dead-budget checks use bounded `Solver.min_moves_from(..., state_cap = 12000)`.

---

## 4. Guardrails and repeatable checks

When adding artwork, screens, or puzzle mechanics:

1. **New PNG assets**: Set `compress/mode=2` and `compress/high_quality=false` in the `.png.import` file (dimensions ideally multiples of 4), keep unused source/reference sheets listed in both `export_presets.cfg` and `tools/package.py`'s `EXCLUDED_ART`, and never preload large world/map sheets at boot unless drawn on the title screen.
2. **New UI screens**: Add any static screen to `_needs_idle_redraw()` in `journey/player.gd` so it stays at 0 Hz under `low_processor_mode=true`, and release any screen-owned textures in `goto()` upon exit.
3. **New procedural board sprites**: Pack through `PixelArt.pack(img)` (returning an `AtlasTexture`) rather than creating standalone `ImageTexture` instances so `Board._draw()` stays batched.
4. **Validation**: Re-import and verify both headless and graphical suites after performance or asset changes:

```sh
/Applications/Godot.app/Contents/MacOS/Godot --headless --path . --import
/Applications/Godot.app/Contents/MacOS/Godot --headless --path . --script res://tests/journey.gd
/Applications/Godot.app/Contents/MacOS/Godot --path . --script res://tests/hop.gd
/Applications/Godot.app/Contents/MacOS/Godot --path . --script res://tests/scenery.gd
/Applications/Godot.app/Contents/MacOS/Godot --path . --script res://tests/motion.gd
/Applications/Godot.app/Contents/MacOS/Godot --path . --script res://tests/trail.gd
```
