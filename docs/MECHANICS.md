# Turing Path — Mechanics & Progression Design

Canonical specification of Turing Path’s puzzle rules, turn resolution, board ergonomics, progression & rewards, Daily Walk generator, and solver/pacing architecture on `main`. Every mechanic preserves Turing Path’s core identity: **no timer, no undo, free retries, and deterministic handcrafted readability**.

---

## 1. Core Loop & State Representation

- **Grid & Coordinates** (`core/rules.gd`): Boards are square grids from `4×4` to `8×8`, indexed row-major from `0` (top-left) to `side * side - 1` (bottom-right). One walk contains `1` or `2` boards; two-board walks may mix sizes (e.g. `6×6 / 8×8`).
- **State Vector**: `state = Vector3i(floor, square, objectives)`:
  - Low 6 bits (`BALL_MASK`) track uncollected tennis balls (`MAX_BALLS = 6`).
  - Upper bits (`objectives >> MAX_BALLS`) track remaining Ring Tower rings (`0..3`) in fixed descending size order (`large` red → `medium` yellow → `small` blue).
  - Mutable board items (`items: Dictionary`) map tile index → item kind, while held powers sit in sorted negative pocket slots (`POCKET = -1, -2, ...`) so the solver merges states that collected powers in different orders.
- **Action Encoding**: `action = tile + (slot + 1) * USE` (`USE = 64`). Block `0` (`0..63`) is a normal knight jump; blocks `1..3` spend `dash`, `diagonal`, or `bark`. Every legal action costs exactly `1` move.
- **Knight Movement**: Standard chess-knight L-jumps (`STEPS`: `±2` along one axis, `±1` across). Only the landing square matters; Turing jumps freely over obstacles, actors, holes, and closed gates.
- **Win / Loss Conditions**:
  - A board is **finished** (`Rules.finished`) when `at.y == board.goal`, `at.z == 0`, and no `"dig"`, `"hoop"`, or `"pen"` items remain on the board.
  - Reaching a finished Board 1 transfers Turing to Board 2’s `start` for **0 extra moves**, carrying all remaining move budget and every unused power in pocket (`Items.carry`).
  - A walk is **won** (`Rules.complete`) when the final board is finished within the current move limit (the final allowed move can win).
  - A walk is **lost** (`Rules.lost`) when `not won()` and either `turns >= limit` or no legal actions remain.

### Family walks

- The 18 walks in Journal → Stories use a separate sequence. Walk 10 unlocks the family photo. Completing walk 18 in order unlocks the Grand Prix outfit. Its helmet and checkered bandana are worn together. Taking off the set restores the previous bandana choice. Both rewards use the local profile.
- The editor offers steak and chicken under Powers. Each treat adds one move on landing, including after a slide or a powered move. The turn still advances traffic. A collected treat disappears until the next attempt.
- On Reforma, collect three toy cars in any order, then park two cars in their matching garages one at a time. In the finale, visit gates 1, 2 and 3 in order. An out-of-order landing uses a move and leaves the objective in place. Finish each race at its basket or flag.

---

## 2. Turn Resolution Order & Rules Invariants

Each committed move resolves deterministically in `Rules.options` (`core/rules.gd`) and `Items` (`core/items.gd`):

1. **Traffic Reservation** (`Items.traffic(board, items, side, reserved_out, objectives)`):
   - Computed **before** Turing moves, in ascending tile index (reading) order.
   - **Live obstacle visibility (`Items.fixed`)**: Static obstacles (`blocked`), `goal`, the tower `peg`, and **only uncollected balls and unstacked rings** (checked via `objectives`) block traffic and sheep. Once a ball is fetched or a ring is stacked, its empty square opens to traffic and sheep (eliminating invisible ghost walls).
   - Occupied item squares (`items.has(pos)`) and already-reserved destinations (`reserved_out`) also block actors.
2. **Destination & Slide / Tunnel Resolution** (`Items.slide`):
   - **Blocked landings**: Out-of-bounds, `blocked`, `peg`, reserved traffic destinations, `"hole"`, `"pit"`, `"rock"`, `"penned"`, any occupied traffic actor tile, and a closed `"gate"`.
   - **Mud slides (`mud_e/s/w/n`)**: Turing slides `1` square per arrow in the same turn; arrows can chain across multiple mud tiles. Slides into any blocked square, off-grid, or into a cycle (`tile in visited`) make the entry tile illegal.
   - **Tunnels (`tunnel_a`, `tunnel_b`)**: Paired ends on the same board; landing on (or sliding into) either end teleports Turing to its twin in the same single move.
3. **Power Spend, Pickup & Terrain Mutation** (`Items.after`):
   - Spent power is removed from pocket; landing on a power tile (`dash`, `diagonal`, `bark`) picks it up into sorted pocket inventory (multiple charges of the same or different powers can be held simultaneously).
   - Landing on `"dig"` collects the bone and permanently converts the tile to `"pit"` (blocks future landings).
   - Landing on `"hoop"` clears the hoop, leaving an open square.
   - Landing on thin ice (`ice3` → `ice2` → `ice1` → `"hole"`) decrements remaining uses; Turing may jump off a newly formed `"hole"` on the next turn but cannot land there again.
4. **Traffic Execution (or Bark Pause)**:
   - On non-Bark moves, every planned actor moves to its reserved destination (`plans[tile] = [dest, next_kind]`).
   - **Bark traffic pause**: A safe stationary **Bark** holds all traffic actors in place for that turn instead of advancing them.
5. **Herding & Sheep Movement** (`Items.herd`):
   - Resolved in ascending tile index order after traffic moves.
   - **Stationary sheep (`sheep`)**: Moves only when Turing lands orthogonally adjacent (`distance == 1`), lands directly on the sheep (`tile == dog`), or Barks (`bark == true`).
   - **Roaming sheep (`roam_e/s/w/n`)**: Moves like a stationary sheep when adjacent, landed on, or Barked at; on distant non-Bark turns it steps `1` tile along its heading, reversing `180°` if blocked.
   - **Flee vector & mud-slide origin**: Sheep choose the open neighbor (`""`, `"pen"`, or `"plate"`, not `fixed` and not `dog`) maximizing Euclidean squared distance (`distance_squared`) from `source`, breaking ties East → South → West → North. On a direct landing (`tile == dog`), `source` is Turing’s launch square — or, if Turing slid onto the sheep via mud, the **final mud tile** (`push_origin`) so the sheep is pushed along the slide direction rather than away from Turing’s pre-jump square. If a direct-landed sheep has no legal neighbor, that landing is illegal (`{"invalid": true}`).
   - Entering a `"pen"` converts the sheep to `"penned"` (stays put and blocks landings). Leaving a `"plate"` restores `"plate"` underneath.
6. **Objective Collection** (`Rules.collect`):
   - Non-Bark moves collect a ball or the next required ring at `dest`. Early visits to out-of-order rings or the finish square leave them untouched and keep the puzzle open.

---

## 3. Mechanics Catalog

| Family | Items / Tiles | Key Rules & Synergies |
| --- | --- | --- |
| **Objectives** | `balls` (Fetch), `tower` (Peg + Red/Yellow/Blue), `hoop` (Agility), `dig` (Bone mound), `pen` (Sheep pen) | Balls, hoops, digs, and pens can be completed in any order; tower rings must stack Red → Yellow → Blue. `dig` leaves a permanent `"pit"`. |
| **Terrain** | `ice1` / `ice2` / `ice3` → `hole`, `mud_e/s/w/n`, `rock` | Ice cracks on each landing (`3 → 2 → 1 → hole`). Mud chains resolve in one turn and can feed into collectibles, sheep, or tunnels. `rock` blocks landings until broken by Bark. |
| **Links** | `tunnel_a`, `tunnel_b`, `plate` + `gate` | Each tunnel letter links exactly two squares bilaterally. A board has at most one `plate` and one or more `gate`s; gates are legal landings only while a sheep stands on the plate (`Items.gate_open`, never latched). If a sheep leaves the plate as Turing lands on a gate, Turing can safely jump off on the next turn (rendered over an open gate frame). |
| **Traffic Actors** | `blue_*` (1 orth, reverses), `green_*` (2 orth, reverses), `scooter_*` (2 diag, reverses), `bike_*` (1 orth, turns right at barriers), `dog_*` (1 orth, turns right after every step) | Only the destination tile is reserved with diagonal stripes; the intermediate square of a `green` truck or `scooter` remains a legal landing, though Turing cannot perform a stationary Bark while a 2-stride actor passes straight through his square (`Items.bark_blocked`). Multi-actor boards pair each vehicle and its reserved tile with a matching stripe/pip color and dotted traffic link. |
| **Powers** | `dash`, `diagonal`, `bark` | One use per pickup; multiple powers carry across both boards. **Dash** jumps to any open square in Turing’s row or column. **Diagonal** jumps along any diagonal. **Bark** keeps Turing in place: tapping a `rock` breaks it **and** scatters all loose sheep (and pauses traffic); tapping Turing scatters loose sheep and pauses all traffic for one turn. Blocked if any vehicle reserves or passes straight through Turing’s tile. |
| **Dual-Board Walks** | Walks `201–840` (`201–260` equal sizes, `261–840` allow mixed sizes, with 525 mixed and 55 equal pairs) | Shared move budget and carried pocket inventory. While on Board 1, **Board 2 Peek** (`Board 2` / `B2` button or `P` key) opens a read-only preview of Board 2 with a gold frame before committing moves or spending powers. |

---

## 4. Board Ergonomics, Feedback & Accessibility

- **One-Tap Power Activation** (`journey/walk.gd:power_pressed`): Tapping any collected power button in the tray automatically selects Turing and arms that power (tapping again cancels for free).
- **Android Edge-Swipe Safety** (`game/board.gd:_gui_input`, `journey/player.gd:_gui_input`): Board tile taps commit on pointer **release** (`not event.pressed`), cancel if dragged more than `24 px`, and honor `event.canceled` so Android Back edge-swipes never commit an irreversible jump.
- **Input Buffering & Snappy Pace** (`game/board.gd`, `journey/player.gd`):
  - Live play buffers taps during the final ~0.25 s of a hop/turn (`_buffered_tile`) for smooth rhythm without removing the `0.15 s` landing hold.
  - Optional **Snappy pace** toggle in Settings (`motion/snappy` in the journal) runs hop/slide/turn animations at `2×` speed and keeps Turing selected after landing.
- **Desktop Keyboard Play** (`journey/player.gd:_input`, `game/board.gd:handle_key`): `Space`/`Enter` selects Turing and confirms moves; `Arrows`/`WASD` steer the gold selection cursor across legal landings; `1`–`3` arm collected powers; `P` toggles Board 2 Peek; `R` restarts; `H`/`?` opens the Field Guide; `Escape` steps back (dismiss peek → cancel power → deselect Turing → leave walk).
- **Non-Blocking Dead-State Warnings** (`journey/walk.gd:check_dead_state`): Detects unwinnable rock/sheep softlocks and Board 2 arrival dead-budgets (`Solver.min_moves_from(...) == -1`), surfacing a calm cue in the title sign and tinting remaining moves rose without locking out controls.
- **Visual Readability** (`game/board.gd`, `game/field_art.gd`): Distinct coral/gold bell collar on `roam` sheep plus live next-step rebound/flee arrows (`Items.roam_heading`), dotted mud/tunnel endpoint previews, inlaid plate-to-gate circuits, color-paired multi-actor stripes/links, high-contrast gold landing highlights on snow/ice, and demoted Cream `Restart` with confirmation after `≥ 3` turns or on Board 2.

---

## 5. Campaign Progression, World Traversal & Rewards

### Rolling Campaign Frontier (`journey/atlas.gd`)
- `route_index` tracks the first uncompleted campaign walk (`0..839`).
- A **rolling 3-walk frontier** (`FRONTIER = 3`) keeps walks `route_index`, `route_index + 1`, and `route_index + 2` unlocked alongside every previously completed walk (`walk_unlocked`). Players can step around a tricky walk without hard-walling the campaign, while full chapter/bandana progression still requires closing gaps in order.
- Footpath dots beyond the frontier display a lock badge and toast `"Finish earlier walks to unlock Walk N"` on tap. Double-tapping the already-focused dot (`tap_dot`) launches the walk immediately.

### Seven Subworlds, Regional Overviews & Replay Bookmarks (`journey/world.gd`, `journey/subworlds.gd`, `journey/trail.gd`)
- **Map Hierarchy**: Title → Subworld (`world`, 7 painted areas across Washington & México) ↔ Regional Overview (`overview` with Washington/México tabs + **one-tap Tour 1 / 2 / 3 pill switcher**) → Numbered Footpath (`map`) → Stamp Book (`stamps`) or Destinations directory (`List`).
- **Turing Presence & Find Turing**: `world_view()` anchors Turing’s map sprite to `find_chapter(route_index)` so opening Map from Title or tapping **Find** (`find_turing()`) always frames Turing on the active campaign frontier even after replaying in an earlier subworld.
- **Per-Chapter Replay Bookmarks** (`journey/atlas.gd:playable_in`, `remember_walk`): Both mid-attempt replays (`walk/playing`) and completed replays (`replays/<chapter>`) are remembered per chapter while `route_index` always takes precedence for the active chapter and Continue button.

### Bandanas & Gold Paw Mastery (`core/designs.gd`, `journey/stamp_book.gd`, `journey/results.gd`, `core/achievements.gd`)
- **Tour 1–Aligned Bandana Milestones**: Consecutive campaign completions (`bandana_progress`) unlock all 15 milestone bandanas on the exact final walk of each preceding Tour 1 chapter so `"Match the location"` (`favorite == "auto"`) equips each destination’s scarf upon arrival and records it in first-visit Journal memories:

| Unlock Walk | Bandana | Ready For |
| ---: | --- | --- |
| Start | Red Heart (`home`) | Home in Redmond (1–10) |
| 10 | Tennis Ball (`park`) | Marymoor Park (11–40) |
| 40 | Evergreen (`redmond`) | Downtown Redmond (41–50) |
| 50 | Little Sail (`kirkland`) | Kirkland (51–55) |
| 55 | Island Ferry (`bainbridge`) | Bainbridge Island (56–60) |
| 60 | Rain Cloud (`seattle`) | Downtown Seattle (61–70) |
| 70 | Sea Star (`alki`) | Alki Beach (71–76) |
| 76 | Orca Tail (`orcas`) | Orcas Island (77–80) |
| 80 | Honeycrisp (`orchard`) | Washington Orchards (81–100) |
| 100 | Snowman (`snow`) | Cascade Pass (101–120) |
| 120 | Water Lily (`xochimilco`) | Xochimilco (121–135) |
| 135 | Blue Butterfly (`coyoacan`) | Coyoacán (136–145) |
| 145 | Dahlia (`san_angel`) | San Ángel (146–150) |
| 150 | Jade Diamond (`museo`) | Museo de Antropología (151–160) |
| 160 | Summit (`ajusco`) | Ajusco (161–180) |
| 180 | Golden Paw (`marquesa`) | La Marquesa (181–200) |

- **Multi-Milestone Unlocks**: Closing a legacy gap across multiple milestones records all earned prints in `recent_bandanas` and surfaces `"New bandanas (+N)"` on the win strip. Browsing a locked print in the closet keeps `"Match place"` accessible alongside `"View trail"`.
- **Gold Paw Mastery** records a shortest-path win under `optimal` in `user://profile_v2.json`. The win screen shows a gold wax seal, the footpath shows a gold check and the stamp shows a gold paw. The individual seals stay on this device across cloud merges. A shortest-path win on a campaign walk of at least 5×5 also triggers the hidden `shortest_paws` achievement.
- **Release upgrades** preserve progress across the 149 layout changes between `9e74148` and `bf88c4e`. [The upgrade table](../core/legacy_layouts.gd) pairs each exact old win key with its shipped replacement. Only a matching saved checkpoint receives credit. Gold Paws remain attached to the original keys. Editor changes to a puzzle or its move allowance still require a separate win.

---

## 6. Daily Walk v2 (`core/daily.gd`)

- **Deterministic UTC Seeding**: `Daily.generate_with_limit(day)` seeds a private `RandomNumberGenerator` from the UTC calendar date and returns `{"level", "limit", "minimum"}` in a single pass with zero duplicate solves.
- **11 Distinct Activities** (coprime with the 16 locations so every activity rotates through every place over 176 days):
  `Three for the Basket` (Fetch), `High Stack` (Ring Tower), `Buried Treasure` (Dig + Hoop/Ball), `Icy Footprints` (Thin Ice placed directly on solved route squares, forced to `snow`), `Tunnel Run` (Tunnel A), `Crossing Paths` (all 5 traffic actors), `Muddy Paws` (1–2 chained mud slides), `Bring Them Home` (Sheep or Roam + Pen), `Hold the Gate` (Plate + corner Gate + Sheep), `Speak, Turing!` (Bark + corner Rock), and `Power Walk` (Dash or Diagonal).
- **`_featured()` Certification**: Up to 64 seeded attempts per date require `≥ 2` opening choices, shortest solution in `6..12` moves with `≥ 2` distinct winning lengths, active traffic movement, and verified optimal-route usage of every headline mechanic (tunnels traversed, powers spent, mud slid, gates crossed, actors crossed in knight range, `≥ 2` ice landings).

---

## 7. Solver Architecture (`core/solver.gd`)

- **Exact Independent Two-Board Decomposition**: When neither board has treats and Board 1 has no power pickups (`not _has_power_pickup(boards[0])`), both boards share only the move budget; `Solver.solve()` solves each board independently and combines `minimum = a0.minimum + a1.minimum`, `route = a0.route + a1.route`, and exact `lengths` sums `l0 + l1 <= limit`.
- **Treat budgets**. The starting limit is the lowest winning cost (turns minus treats collected) plus the designer’s extra moves. The solver tracks refunds across boards. It reports actual turns for `minimum`, `route` and `lengths` and excludes paths that exceed the allowance.
- **Admissible Pruning & Bounded Exploration**: On walks without treats, once `budget = minimum + extra` is known, states whose admissible lower bound (`_lower_bound`: remaining distinct objective tiles + 1 per incomplete floor) exceeds `budget - depth` — or non-winning states on the final depth layer — are marked `PRUNED (-2)` without allocating new nodes. Combined with zero-alloc `Rules.options(..., false)`, `PackedInt32Array` adjacency lists, and `MAX_STATES = 120000`, heavy multi-sheep and multi-ice puzzles (such as Walks 180, 494, and 711) solve cleanly even when increasing `Extra` in the Editor.
- **Live Dead-Budget Probe**: `Solver.min_moves_from(level, state, items, max_depth)` runs a bounded lower-bound-pruned BFS from the live Board 2 arrival state to warn players immediately if remaining moves cannot finish Board 2.
