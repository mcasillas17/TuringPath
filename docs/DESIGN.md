# Turing Path — Visual, Art Direction, Game-Feel & UX Design System

This document captures the visual language, typography, board readability rules, overworld presentation, motion/audio feel, and responsive usability standards implemented on `main` across `game/`, `journey/`, `art/`, and `tools/`.

---

## 1. Visual Identity & Color System

Turing Path uses a **warm travel-journal and national-park stationery aesthetic** anchored by a 16-location Pacific Northwest → Mexico City journey. Every screen pairs lush 16-bit illustrated scenery with opaque, tactile journal chrome so gameplay and UI stay legible on sunlit mobile displays.

### Core UI Palette (`journey/canvas.gd`)

| Role | Token | Hex | Usage |
| --- | --- | --- | --- |
| Primary Ink / Frame | `NIGHT` | `#282132` | Crisp outer contours, shadow keylines, sprite ink |
| Deep Forest / Heading Fill | `SPRUCE` / `DEEP` | `#103e3b` | `trail_sign()` headings, `signboard()`, stitched win cover |
| Journal Paper | `PARCHMENT` / `CREAM` | `#fff4d7` | Primary reading surfaces, cards, secondary buttons (`#fffdf0` highlight, `#d5aa78` lip) |
| Body Ink | `PLUM` | `#502d38` | Body copy, subtitles, secondary button labels |
| Muted Meta Ink | `MUTED` | `#48665f` | Quiet progress subtitles and secondary hints |
| Warm Divider | `SEAM` | `#e4c48d` | Row hairlines, strip dividers |
| Hero CTA | `GOLD` | `#ffcc50` | Primary forward actions (`Start walking`, `Play walk`, `Next walk`, `Keep playing`); `#fff19f` highlight, `#db802f` edge |
| Secondary / Active Accent | `JADE` / `EMERALD` | `#195e54` / `#116356` | Secondary buttons (`Daily Walk`, `Keepsakes`), active toggles, completion checkmarks |
| Locked / Neutral State | `SLATE` | `#d9d2c0` | Locked area cards, locked pin selection pills (`#f2ebdb` highlight, `#a29682` edge) |
| Warning / Destructive | `ROSE` / `CORAL` | `#aa3540` / `#f86553` | Low move budget (`<= 2` moves or dead state), destructive cloud-account deletion, bookmark ribbons |
| Light Text / Accent | `WHITE` / `YELLOW` / `MINT` | `#fffae9` / `#ffe198` / `#a6e0c2` | Text and highlights on `SPRUCE` and `JADE` surfaces |

- **Contrast floor**: All 13 core foreground/background UI palette pairs are enforced by `tests/menus.gd` (`verify_contrast()`) at **≥ 5.73:1** (exceeding WCAG 2.2 AA 4.5:1).
- **Color discipline**: Hero `GOLD` is reserved exclusively for forward primary actions and unlocked active selections. Secondary controls (`Restart`, Journal `Profile`, locked pins, utility chrome) must never use hero `GOLD`.

---

## 2. Typography System

Turing Path uses an intentional two-voice hierarchy with zero raw engine fallback fonts (`ThemeDB.fallback_font` is replaced everywhere in player UI):

| Voice | Font File | License | Usage |
| --- | --- | --- | --- |
| Display / Park Signs | `art/type/Jersey10-Regular.ttf` (`TITLE`) | `art/type/OFL-Jersey10.txt` (SIL OFL 1.1) | Screen headings, wooden trail signs, hero button labels, card titles, large numerals |
| UI Body / Controls | `art/type/Nunito-SemiBold.ttf` (`SANS`) & `art/type/Nunito-Bold.ttf` (`SANS_BOLD`) | `art/type/OFL-Nunito.txt` (SIL OFL 1.1) | Body copy, subtitles, settings descriptions, Field Guide lessons, power labels, micro-labels (`Region`, `List`, `Find`, `Stamps`), profile `LineEdit`, editor coordinates |
| Postcard Detail | `art/type/PixelifySans.ttf` (`BODY`) | `art/type/OFL-PixelifySans.txt` (SIL OFL 1.1) | Souvenir postcard subtitles (`journey/postcard.gd`) |

- **Rasterization & caching (`journey/canvas.gd`)**: Text rasterizes at quantized display density `maxf(0.5, snappedf(scale.x, 0.25))` so narrow cover screens (`320 px`) stay sharp without churning glyph atlases during resizes. `_fit_type()` caches fitted point sizes (up to 512 entries, floor `11 pt`) to eliminate per-frame layout loops.
- **Packaging**: `export_presets.cfg` (`include_filter` includes `art/type/OFL-*.txt`) and `tools/package.py` automatically bundle all `.ttf` files in `art/type/` and copy every `OFL-*.txt` into release license folders; Settings exposes an in-app **Licenses** view (`journey/player.gd`).

---

## 3. Material & Elevation Hierarchy

To prevent visual monotony where every container shouts at the same weight, UI surfaces follow three distinct tiers (`journey/canvas.gd`):

1. **Tier 1 — Hero CTAs & Interactive Plaques (`plaque()`)**: Soft 2-layer ambient drop shadow, crisp `#282132` contour, bottom bevel lip (`lift = 4`, compressing to `1` on press), and subtle top specular highlight on `GOLD` and `JADE` actions.
2. **Tier 2 — Quiet Reading Surfaces (`paper_card()`)**: Warm parchment fill (`#fff4d7`) framed by a softer warm-brown hairline (`#6e4a3a` / `#d5aa78`) and lighter ambient shadow—used for Settings, Licenses, Field Guide cards, Destinations rows, Keepsakes, Status Strip, and `book-walk`/`book-world` companion sheets.
3. **Tier 3 — Headings, Captions & Atmosphere**:
   - `trail_sign()` (wood rim + brass studs + dark spruce enamel) is reserved for top location and screen banners.
   - `signboard()` provides compact dark-spruce enamel pills over busy landscapes.
   - `warm_vignette()` adds a subtle golden upper-left sunlit wash and soft edge darkening on Title and Play views so the hero and board stand out naturally against illustrated backdrops.

---

## 4. Iconography, App Icon & Wardrobe Art

- **24×24 Illustrated UI Icons (`journey/ui_icons.gd`)**: Replaced legacy 11×11 ASCII bitmap strings with shaded 24×24 pixel icons matching Turing's dark contour weight (`back`, `prev`, `next`, `down`, `play`, `pause`, `again`, `sound`, `quiet`, `lock`, `check`, `close`, `home`, `help`, `settings`, `fold`, `cross`, `map`, `region`, `list`, `stamps`, `scarf`, `book`, `sun`, `heart`, `share`, `music`, `haptics`). Packed into `PixelArt`'s shared `SpriteAtlas` (`PixelArt.pack()`) for single-bind GL batching.
- **32×32 Bandana Medallions & 4×4 Collection Grid (`journey/journal.gd`)**: `_bandana_texture()` renders crisp 32×32 shaded cloth badges packed into `PixelArt`'s `SpriteAtlas` for locked bandana medallions (`locked_print()`), win reward strips (`reward_strip()`), and the toggleable **4×4 Bandana Grid** (`Grid` button in Bandanas).
- **App Icon (`art/app-icon.png`, `tools/package_icon.gd`)**: Generated at `320×320` and upscaled cleanly via Lanczos to `1024×1024`. Uses a 3-pass multi-directional bandana infill plus explicit turquoise pixel scrubbing inside the neck window (zero stray snowman-bandana pixels), alpha-fringe trimming on ear edges, a smooth warm golden-hour radial glow (`#fff09a` → `#ffd962` → `#ffad3e` → `#ef8433`), a soft grounded paw shadow, and crisp 4-point sparkles.

---

## 5. Board Craft, Readability & Accessibility

### Board surfaces and contrast

![Godot renders of Walk 4 at home, Walk 22 at Marymoor Park and Walk 121 in Xochimilco](screens/board-materials.png)

- **Home in Redmond** uses warm floorboards with offset seams, wood grain and brass corner studs. Downtown Redmond keeps its paving stones.
- **Marymoor Park** uses grass, clover and small daisies with a leafy border.
- **Xochimilco** uses raised garden plots edged by water. Timber docks, lily pads and flowers mark the rim. The canals are decorative and the whole square still accepts a tap.
- [Ground art](../game/ground_art.gd) draws eight variations per checker color and matching trim. Each location gets one cached sheet in the shared pixel atlas. The [grid layer](../game/board_layers/grid_layer.gd) picks a stable variation for each square in play, previews and the editor. The other locations keep their existing surface details and gold inlay.
- Keep ground details quieter than objects. Ice and holes replace the surface. Move highlights, editor selections and traffic stripes stay above it. Run `tests/scenery.gd` to check the frame, landings and editor preview.

- **Cascade Pass & Ice Contrast Rule**: `SURFACES["snow"]` uses alpine lavender-slate (`#f3f5fc` / `#cfd7eb`) so cyan Thin Ice (`#71d2ef` / `#5cb7e8`) reads unmistakably. On snow boards and any icy tile, legal landing highlights switch from aqua (`#89e6f4`) to **warm amber-gold** (`#ffe066` fill / `#ffda5268` ice tint) with `#7c3b15` / `#fffdf0` corners and `#6c3413` paws—eliminating cyan-on-cyan-on-cyan overlap.
- **Alki Beach Contrast Rule**: `SURFACES["alki"]` uses bright sunlit sand (`#fff3cc` / `#e0c694`) so tan sandcastles, grey rocks, and orange Bark charms pop cleanly.
- **Continuous Turing Ground Halo**: On idle turns in live play, a subtle pulsing warm ivory halo sits under Turing's paws so players locate him in < 100 ms even on crowded 8×8 boards; selecting Turing transitions it to a crisp aqua (or gold on snow) contact ring.
- **Board layers** keep the static board, actors, highlights, effects and crossings separate. The prop atlas and cached traffic plans are shared across redraws.

### On-Board Visual Telegraphing & Colorblind Redundancy
- **Mud & Tunnel Chain Previews (`_draw_chain_previews()`)**: Selecting Turing draws golden dotted trajectory curves and a destination ring from any legal Mud or Tunnel entrance directly to the resulting exit/resting square.
- **Actor → Reserved-Tile Links (`_draw_traffic_links()`)**: Dotted directional red-ivory arrows connect each moving vehicle/animal (`blue`, `green`, `scooter`, `bike`, `dog`) to its red-striped reserved destination square so ownership is obvious on multi-actor boards.
- **Pressure Plate ↔ Gate Circuits (`_draw_plate_circuits()`)**: Inlaid dotted floor conduits and matching corner gems link the pressure plate to every controlled gate (warm amber when closed, glowing emerald `#7af27e` when held open).
- **Shape Redundancy**:
  - **Blue (1-step) vs Green (2-step) Trucks (`game/field_art.gd`)**: Distinct silhouettes—single central stripe on Blue trucks vs extended twin-stripe double-cab silhouette on Green trucks (`GREEN_TRUCK`).
  - **Tunnel `A` vs `B`**: Bold high-contrast rooftop letter plaques (`A` orange, `B` blue) legible down to 8×8 phone scale.
  - **Roaming Sheep**: Distinct collar and live movement direction arrow (`game/field_art.gd`).
  - **Ring Tower**: Distinct diameter per rank (`large`, `medium`, `small`) in addition to red/yellow/blue hue.

### Desktop Keyboard & Accessibility
- **Keyboard Board Play (`game/board.gd`, `journey/player.gd`)**: `Arrows`/`WASD` selects Turing and cycles legal targets by direction with a golden-ivory cursor ring; `Space`/`Enter` selects Turing or jumps to the focused target; `1`/`2`/`3` one-tap activate collected powers; `R` opens Restart; `H`/`?` opens Field Guide; `Tab`/`Shift+Tab` navigates menus; `Escape` goes back.
- **Reduced Motion**: Toggling off `Ambient motion` stops all decorative animations and produces pixel-identical frames (`tests/motion.gd`); toggling off `Travel animations` skips map strolls, flights, and crossings directly.
- **Open Accessibility Item**: Full OS screen-reader semantics for custom-drawn canvas controls remain tracked for physical device certification before store launch (`docs/UI-REVIEW.md`).

---

## 6. Overworld Atlas, Footpaths & Transitions

- **3-Level Navigation & Explicit Icons (`journey/world.gd`, `journey/stamp_book.gd`, `journey/atlas.gd`)**:
  - **Area Subworlds** (7 illustrated paintings): Top-right compass button labeled **`Region`** opens the Regional Overview; bottom-left portrait labeled **`Find`** recenters on Turing.
  - **Regional Overviews** (`washington.png`, `mexico.png`): Top-right button labeled **`List`** opens Destinations; Tour `1`/`2`/`3` pills switch tours; every pin displays a compact place label (`SHORT_NAMES`) and high-contrast dark-outlined cached route dots (`_route_dot()`).
  - **Local Footpath Trail & Stamp Book**: Top-right labeled **`List`**, bottom-left labeled **`Find`**, bottom-right perforated stamp button labeled **`Stamps`**; detour headers (`Back to walk N`) display an explicit warm gold pill affordance.
- **Locked-Pin Discipline (`journey/world.gd`)**: Tapping a locked area pin previews its unlock requirement (`SLATE` footer & label pill + muted selection ring) and **never** turns the locked pin hero `GOLD`; Turing's active unlocked location retains visual priority. Locked Destinations rows show `"Walks X–Y · Finish walk N"` and provide a tap toast (`locked%d`) without granting access.
- **Sky Framing**: Top `CLOUDS` band is trimmed tightly (`bar.end.y + 3 - bank.y`, 92% alpha) so apartment roofs, Space Needle spires, and mountain peaks stay unobstructed.
- **Painting-Aware Boardwalk Footpaths (`journey/footpath.gd`, `journey/trail.gd`)**: Water-heavy locations (`park`, `xochimilco`, `kirkland`, `bainbridge`, `alki`, `orcas`) use painting-aware bends (`PLACE_BENDS`) and batched timber boardwalk plank ties; multi-section chapters display compact wooden landmark mileposts where new sections begin.
- **Map Stroll Craft (`journey/stroll.gd`)**: Turing walks with a soft sunlit ground halo so he pops against dense foliage and bridges. Left-facing profile frames use a lazily built iris-only blue→amber remap (`_brown_eye_sheet()`) that keeps white sclera highlights and dark outlines crisp.
- **Cutscenes & Crossings**:
  - **Apartment Elevator (`game/illustration.gd`)**: Illustrated brick shaft, patterned wainscoting hallways, art frames, potted plants, moving brass floor dial, glowing cab dome lamp, and brass accordion gate.
  - **Water Crossings (`journey/transit.gd`, `game/journey_art.gd`, `journey/trail.gd`)**: Puget Sound ferries frame against the open `orcas` island panorama (`anchor = 0.0`) and Xochimilco trajinera trips frame against the lower reflective canal (`anchor = 1.0`), preventing duplicate painted background vessels behind Turing's foreground boat.

---

## 7. Game Feel, Audio & Performance Discipline

- **Tactile Board Juice (`game/board.gd`)**:
  - Subtle takeoff/landing cream dust puffs (`_draw_dust()`), brief 0.18 s vertical squash-and-stretch on touchdown (`_land_bounce`), subtle 1.5 px tile press depression, 0.16 s damped horizontal micro-shake on `Bark` (`_shake_time`), and floating pill callouts (`+1 Dash`, `Fetched!`, `Red ring!`, `Bone found!`, `Penned!`, `Rock smashed!`) drifting directly above pickup tiles.
  - **~0.25 s Input Buffering**: Taps during the late hop or turn-back window buffer cleanly and execute on the first ready frame without skipping the landing-hold rule.
  - **Snappy Pace**: Optional Settings toggle for faster hops and keeping Turing selected between turns.
  - **Android Edge-Swipe Safety**: Board taps commit on pointer release and ignore `event.canceled` so Android Back edge gestures never misfire moves.
- **Win Celebration & Par Mastery (`journey/results.gd`)**:
  - All win screens—including first-visit memory Polaroids—display move count and celebrate optimal solutions (`turns <= optimal_moves`) with `"Shortest path!"` and a **Gold Paw wax seal** (`#c67d1b` / `#fff4c4`) synced to the 180 ms second win note.
  - Perspective win snapshots pair Turing with grounded toys (woven toy basket + flying ball, or completed 3-ring peg tower) rather than pasting flat top-down door/flag tile sprites onto rugs or paths.
- **Audio & Haptics (`journey/foley.gd`, `journey/canvas.gd`)**:
  - Each region loops a 32-second Ogg Vorbis arrangement of its original theme. Music and the 26 sound cues have independent controls. Use `tools/render_regions.py` to render edited arrangements with NumPy and SoundFile.
  - Gentle mobile haptics (`Input.vibrate_handheld`) trigger on power selection, landings, pickups, and Bark impacts, gated by the **Haptics** toggle.
- **Battery & Redraw Discipline (`project.godot`, `journey/player.gd`)**:
  - Runs with `application/run/low_processor_mode=true` (`6900 µs` sleep).
  - 100% static screens (`settings`, `licenses`, `account`, `delete_confirm`, `directory`, `confirm`, `card`, `lost`, `closet` grid/locked) redraw at **0 Hz** once settled.
  - Active animated screens (`title`, `world`, `map`, `won` reveal, animated `guide`/`closet`) redraw smoothly at **~55 fps** (`0.018 s`) when `ambient_motion` is enabled, lifting ambient petals, glints, and butterflies off the old 13.3 fps stutter without waking static screens.

---

## 8. Usability & Responsive Layout Rules

- **Destructive Action Guard (`journey/walk.gd`)**: `Restart` sits in secondary `CREAM` (never hero `GOLD`). Retries on Board 1 with `< 3` moves remain instant; restarting at `turns >= 3` or on Board 2 opens `confirm_view()`, which keeps the live puzzle board visible and dimmed behind a seamless UV-sliced backdrop (`Places.backdrop(..., clip)`) while setting `board.mouse_filter = MOUSE_FILTER_IGNORE` so modal buttons stay 100% clickable.
- **Discoverable Help (`journey/walk.gd`, `journey/guide.gd`)**: An always-visible `?` button sits cleanly in the gameplay header (`x = 340`) beside Back (`x = 34`) and Sound (`x = 398`). Opening Field Guide from Title exposes **category tabs** (`All`, `Goals`, `Terrain`, `Actors`, `Powers`); opening during play prioritizes active board rules. The L-jump diagram stamps a Turing paw marker on the start square.
- **1-Tap Powers & Clean Tray (`journey/walk.gd`)**: Tapping any collected power auto-selects Turing and activates that power in one tap. Empty (`0`-charge) racks use quieter dark-spruce `signboard()` chrome and crisp `15 pt` `SANS_BOLD` labels with clear bottom margin even at `320×568`.
- **Two-Board Clarity**: Two-board walks expose **Board 2 Peek** and dead-state move-budget cues, plus a visual `Board 1 → Board 2` route diagram in wide/book layouts.
- **2-Row 3-Goal Status Strip (`journey/walk.gd`)**: Boards with 3+ objectives split into a clean left Moves column and a 2-row right goal layout so icons and counters never collide with vertical dividers.
- **Meta-Screen Scannability (`journey/journal.gd`, `journey/atlas.gd`, `journey/player.gd`)**:
  - Journal `Profile` button uses quiet `CREAM` (never competing with primary gold CTAs); Keepsakes left-align titles/subtitles with per-row mini progress bars; Scrapbook shows page index (`N/16`).
  - Destinations left-align chapter names, ranges, and progress bars beside thumbnails.
  - Settings groups 8 compact rows (`Sound effects`, `Cozy music`, `Haptics`, `Ambient motion`, `Travel animations`, `Snappy pace`, `Tabletop layout (this session)`, `Account & sync`) plus `Licenses` and `Done`.
- **Responsive Breakpoints (`game/main.gd`, `journey/layout.gd`, `journey/world.gd`, `journey/walk.gd`, `journey/journal.gd`)**:
  - **Touch targets**: Minimum `48` preview pixels enforced across all 7 test layouts (`320×568`, `390×844`, `844×390`, `768×1024`, `1024×768`, `713×817`, `400×840`) by `tests/menus.gd` and `tests/trail.gd`.
  - **Portrait Tablets (`>= 680×900`, single pane)**: Expands virtual height to `>= 826` so UI scale caps near **~1.24×** instead of inflating phone controls across iPads.
  - **Landscape Title**: Anchors `?` to the top-left viewport corner (`extra_pane.position.x + 41`) rather than stranding it on the split seam.
  - **Book Fold (`713×817`)**: `book-world` frames a balanced ~4:3 destination preview card with area/progress summary beneath; `book-walk` unifies right-pane controls onto a single `paper_card()` clipboard.
  - **Landscape & Tabletop World**: Relaxed `world_size()` width clamp keeps subworld and regional maps generous on short horizontal panes.
