# Turing Path playtest notes

The campaign has 840 walks across 48 chapters. The first 29 layouts are unchanged. The pass kept each walk number in the same place on the map. Of the 811 later puzzles, 327 have revised boards and 496 changed position within their chapter. Those counts overlap.

| Measurement | Previous | Revised |
| --- | ---: | ---: |
| Largest rise in shortest moves from one walk to the next | 22 | 6 |
| Rises of seven or more moves | 101 | 0 |
| Average absolute change in shortest moves | 4.56 | 2.80 |
| Walks with Fetch | 776 | 573 |
| Longest Fetch streak on two-board walks | 545 | 4 |
| Different combinations of mechanics across the boards | 526 | 631 |

The combination count records the kinds of objects, powers, terrain and characters separately for each board, in board order. It ignores positions, counts, colors, direction and board size. All 1,480 boards have distinct geometry. The ten consecutive Fetch lessons at Marymoor remain together by design.

All 840 solutions from playtest build 2 still finish within the limits in build 3. Carrying several powers changes 13 example routes. Three walks have a shorter solution. Their original extra move allowances and layouts are unchanged.

| Walk | Shortest route | Move limit |
| --- | --- | --- |
| 69 | 8 → 7 | 10 → 9 |
| 538 | 21 → 20 | 23 → 22 |
| 792 | 17 → 16 | 21 → 20 |

The updated worksheet covers 15,058 moves. On 68 routes, Turing carries a power across the transition.

## What to look for

| Walks | First encounter or playtest question |
| --- | --- |
| 1–29 | L-shaped moves, Fetch at 11 and ordered rings at 21. Check the switch from rings to a short hoop puzzle at 30. |
| 30–40 | Hoops at 30, tunnels at 33, mud at 36 and two tunnel pairs at 40. Can players match the letters? |
| 41–56 | Blue trucks at 41, green at 43, Dash at 45, Diagonal at 51, dogs at 53, scooters at 55. Use both powers at 56. |
| 69 | Collect both powers before spending either. The shortest route takes seven moves. Holding only one power at a time requires eleven, beyond the nine-move budget. |
| 71–101 | Dig at 71. Break a rock at 75. Herd at 81. Read a roaming sheep at 85. Scatter sheep at 88. Hold a gate at 91. Read ice at 101. |
| 141 | Does the bike’s right turn at a barrier make sense? |
| 201–260 | Both boards use the same size. Test the shared move allowance at 201 and carrying a power at 211 and 212. Average shortest route is 15.9 moves. |
| 261–520 | The first size change is at 261. At 300, five decisions on the sample route have just one move that still allows a win. Average shortest route is 19.7 moves. |
| 521–840 | Average shortest route is 22.4 moves. Watch which powers players save at 538, the many tempting shortcuts at 649 and 675, and fatigue at 700 and 840. |

At Washington Orchards, walks 696 and 697 used to take 15 and 37 moves. The last five walks in the chapter now take 23, 25, 29, 33 and 37. Walk 700 remains a long challenge. Check whether it feels satisfying to retry both boards.

## How the check works

Run the following from the project root. Supply a new absolute output path for the measurements.

```sh
godot --headless --script res://tools/pacing.gd -- /tmp/turing-walks.json
godot --headless --script res://tests/pacing.gd
godot --headless --script res://tests/journey.gd
```

The solver searches through the allowed move limit. A reverse search from all wins measures the shortest remaining distance from each reachable state. For every step of one shortest solution, `moves` records the number of legal actions and how many can still finish in time. The second number includes any recovery route. `forced` counts decisions with multiple options and exactly one viable action. `pressure` sums log₂(legal / viable) over those steps and all other steps on the same route. A high number flags walks worth trying by hand. Players may take other routes, remember clues differently or find some mechanics harder to read. These measurements cannot predict completion rates.

The [tour plan](../tools/tour.txt) freezes the selected order. An optional @ number retains the original seed when a puzzle moves. The [worksheet](../CAMPAIGN.csv) always uses current walk numbers. The tests check first appearances, spikes, repeated combinations, collecting powers, distinct boards, budgets, cached answers and the printed route of every puzzle. Saved editor overrides are separate from these measurements.

## Sound checks

The first time Turing barks is walk 75. Listen for trucks at 41, a playmate at 53, a scooter at 55, the first sheep at 81 and the tamalero’s bell at 141. A passing car is a street sound on entering an urban walk. It does not occupy a tile. A retry does not trigger it. The speaker button and the sound setting control every effect.

The voice clips, vehicles, bell, digging, mud, ice and ball impacts in [art/foley](../art/foley) were made with Sound and edited into short mono samples. Turing rotates through three barks. The wood and ball contacts use different cuts of the same bounce recording. [Foley](../journey/foley.gd) synthesizes the other effects, including the scooter wheels. No music plays. Nearby actors share a three-turn interval, with per-sound cooldowns in real time. Pickups take priority over background movement.

```sh
godot --headless --script res://tests/foley_events.gd
godot --headless --script res://tests/cue_sweep.gd
godot --headless --script res://tests/foley.gd -- /tmp/turing-effects.wav
```

The first check covers timing and priority. The second plays all the board solutions with sound routing observed. The last captures Godot’s actual mixer using a silent driver, checks volume and muting, then optionally writes a listening copy. Omit the final two arguments to skip the file.
