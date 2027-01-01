# Turing Path playtest notes

The campaign has 840 walks across 48 chapters (three tours across 16 illustrated locations and 7 subworlds). See [Mechanics & Progression Design](MECHANICS.md) for the complete ruleset, progression, Daily Walk v2, and solver specification.

## Campaign measurements

| Measurement | Build 1 | Revised (Build 3) | Current (`main`) |
| --- | ---: | ---: | ---: |
| Largest rise in shortest moves from one walk to the next | 22 | 6 | 6 |
| Rises of seven or more moves | 101 | 0 | 0 |
| Average absolute change in shortest moves | 4.56 | 2.80 | 2.87 |
| Walks with Fetch | 776 | 573 | 573 |
| Longest Fetch streak on two-board walks | 545 | 4 | 4 |
| Different combinations of mechanics across the boards | 526 | 631 | 647 |
| Walks with unreachable odd move limits (`extra = 3` on bipartite boards) | 4 | 4 | 0 |
| Total moves across all 840 shortest routes | — | 15,058 | 15,096 |
| Certified routes carrying a power across Board 1 → Board 2 | — | 68 | 71 |

The combination count records the kinds of objects, powers, terrain and characters separately for each board, in board order. It ignores positions, counts, colors, direction and board size. All 1,480 boards have distinct geometry. The ten consecutive Fetch lessons at Marymoor remain together by design.

### Post-review pacing, parity & rules adjustments

- **Live obstacle visibility (`Items.fixed`)**: Collected tennis balls and stacked tower rings no longer act as invisible barriers to traffic actors or sheep. Within-chapter reorderings in `tools/tour.txt` (preserving original `@seed` layouts) smoothed the 9 affected chapters back to `rise <= 6` and `Fetch streak <= 4`.
- **Parity-clean opening budgets**: Walks 4, 5, 16 (`Room to run`, first 5×5) and 21 (`Turing’s tower`, first Ring Tower) — including their committed checkpoints in `levels/edits/` — now use `extra = 4` instead of unreachable odd `extra = 3`. Across all 840 walks, **541** use `extra = 2` and **299** use `extra = 4`.
- **Power-carry teaching order**: `Hallway dash` (`@213`, which requires carrying Dash to Board 2) was moved from Walk 208 to **Walk 214** so it appears *after* power carrying is taught at Walks 211 (`Save it for later`) and 212 (`Across the lobby`). Walk 208 is now `Jump the suitcase` (`@209`).
- **Late-game allowance scaling**: High-pressure walks (`Snowfield sprint`, seed `717`; `Morning rounds`, seed `743`) were added to `EXTRA_ROOM`, and all generated walks with `minimum >= 26` now expand to `extra = 4` (clamped to attainable winning lengths), raising marathon finales such as Walk 700 (`37 + 4 = 41`) and Walk 840 (`36 + 4 = 40`) from ~5–6% margin to ~11%.
- **Progression & Bandanas**: Strict 1-by-1 campaign locking was relaxed to a rolling 3-walk frontier (`FRONTIER = 3`), and all 15 milestone bandanas now align with Tour 1 chapter endings (`10, 40, 50, 55, 60, 70, 76, 80, 100, 120, 135, 145, 150, 160, 180`) so `"Match the location"` equips each destination’s scarf on arrival.

Carrying several powers changed 13 example routes in Build 3, shortening three walks while keeping their original layouts and extra move allowances:

| Walk | Shortest route | Move limit |
| --- | --- | --- |
| 69 | 8 → 7 | 10 → 9 |
| 538 | 21 → 20 | 23 → 22 |
| 792 | 17 → 16 | 21 → 20 |

## What to look for

| Walks | First encounter or playtest question |
| --- | --- |
| 1–29 | L-shaped moves, Fetch at 11 and ordered rings at 21. Check Walks 4, 5, 16 and 21 with parity-clean `+4` budgets and the switch from rings to a short hoop puzzle at 30. |
| 30–40 | Hoops at 30, tunnels at 33, mud at 36 and two tunnel pairs at 40. Can players match the letters and read the dotted mud/tunnel endpoint previews? |
| 41–56 | Blue trucks at 41, green at 43, Dash at 45, Diagonal at 51, dogs at 53, scooters at 55. Use both powers at 56. Check Walk 49 (`Two-way street`) now that collected balls open up to trucks. |
| 69 | Collect both powers before spending either. The shortest route takes seven moves. Holding only one power at a time requires eleven, beyond the nine-move budget. |
| 71–101 | Dig at 71. Break a rock at 75. Herd at 81. Read a roaming sheep (with its bell collar and live rebound arrow) at 85. Scatter sheep at 88. Hold a gate at 91. Read ice at 101. |
| 141 | Does the bike’s right turn at a barrier make sense? |
| 201–260 | Both boards use the same size. Test the shared move allowance and **Board 2 Peek** at 201, carrying a power at 211 and 212, and mandatory Dash carry at **214** (`Hallway dash`). Average shortest route is 15.9 moves. |
| 261–520 | The first size change is at 261. At 300, five decisions on the sample route have just one move that still allows a win. Average shortest route is 19.8 moves. |
| 521–840 | Average shortest route is 22.5 moves. Watch which powers players save at 538, tempting shortcuts at 649 and 675, and whether `+4` extra moves plus Board 2 Peek make 700 and 840 satisfying to retry. |

At Washington Orchards, the final five walks (696–700) now climb `21, 23, 29 (+4), 33 (+4), 37 (+4)`. Walk 700 (`Last of the harvest`) remains a long challenge, now with four extra moves and Board 2 Peek available from turn 0.

## How the check works

Run the following from the project root. Supply a new absolute output path for the measurements.

```sh
godot --headless --script res://tools/pacing.gd -- /tmp/turing-walks.json
godot --headless --script res://tests/pacing.gd
godot --headless --script res://tests/journey.gd
```

The solver (`core/solver.gd`) searches through the allowed move limit using admissible lower-bound pruning (`MAX_STATES = 120000`) and exact independent two-board decomposition when Board 1 has no power pickups. During `tools/pacing.gd` analysis, a reverse search from all wins measures the shortest remaining distance from each reachable state and records three complementary decision metrics along one shortest route:

- `pressure`: sums `log₂(legal / viable)` against the full move limit (captures irreversible traps and tight recovery steps).
- `optimal_pressure`: sums `log₂(legal / optimal)` against shortest-path choices only (measures routing difficulty on reversible boards such as Walks 1–29, where `pressure` reads `0.0` because a wrong jump can hop back within `extra >= 2`).
- `non_power_pressure`: sums `log₂(normal_legal / normal_viable)` excluding one-shot power-burn edges (prevents held Dash/Diagonal targets from inflating perceived move pressure).
- `forced`: counts decisions with multiple options and exactly one viable action within budget.

A high number flags walks worth trying by hand. Players may take other routes, remember clues differently or find some mechanics harder to read. These measurements cannot predict completion rates.

The [tour plan](../tools/tour.txt) freezes the selected order. An optional `@` number retains the original seed when a puzzle moves. The [worksheet](../CAMPAIGN.csv) always uses current walk numbers. The tests check first appearances, spikes, repeated combinations, collecting powers, distinct boards, budgets, cached answers, Daily Walk featured validation (`tests/daily.gd`) and the printed route of every puzzle. Saved editor overrides are separate from these measurements.

## Sound checks

The first time Turing barks is walk 75. Listen for trucks at 41, a playmate at 53, a scooter at 55, the first sheep at 81 and the tamalero’s bell at 141. A passing car is a street sound on entering an urban walk. It does not occupy a tile. A retry does not trigger it. The speaker button and the sound setting control every effect.

The voice clips, vehicles, bell, digging, mud, ice and ball impacts in [art/foley](../art/foley) were made with Sound and edited into short mono samples. Turing rotates through three barks. The wood and ball contacts use different cuts of the same bounce recording. [Foley](../journey/foley.gd) synthesizes the other effects, including the scooter wheels. No music plays. Nearby actors share a three-turn interval, with per-sound cooldowns in real time. Pickups take priority over background movement.

```sh
godot --headless --script res://tests/foley_events.gd
godot --headless --script res://tests/cue_sweep.gd
godot --headless --script res://tests/foley.gd -- /tmp/turing-effects.wav
```

The first check covers timing and priority. The second plays all the board solutions with sound routing observed. The last captures Godot’s actual mixer using a silent driver, checks volume and muting, then optionally writes a listening copy. Omit the final two arguments to skip the file.
