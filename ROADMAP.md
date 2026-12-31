# Turing Path

## Playtest · 840 walks

The [player and workbench](README.md) share the same rules and solver. The first 29 designs remain in their original file. The next 811 come from the [tour plan](tools/tour.txt) and a seeded layout generator. See the [worksheet](CAMPAIGN.csv) for each puzzle’s objectives, move allowance, playtest question and shortest route. Use the level editor to save improvements.

| Walks | What to test |
| --- | --- |
| 1–10 | Learn to tap Turing each turn and make L-shaped jumps past apartment plants. |
| 11–20 | Fetch at Marymoor Park. The board grows from 4×4 to 5×5 at walk 16. |
| 21–29 | Stack rings largest first, then mix in Fetch. Walk 26 opens the first 6×6 board. |
| 30–200 | Try the full set of locations and mechanics on one board at a time. |
| 201–260 | Learn to plan across two equal-size boards with one move budget and one carried power. |
| 261–840 | Mix board sizes and revisit the full set of locations. Both boards in a walk stay in the same place. |

## Before release

- Playtest the generated routes with people. Check for repetitive patterns, difficulty spikes, crowded boards and powers whose purpose is unclear. Use the adjustable extra moves to leave room for recovery. Keep free retries, no undo and no timer.
- Check readability, touch targets, memory use and battery life on physical Android phones, tablets, iPhones and iPads. On foldables, check cover-to-inner continuity, multi-window resizing, camera cutouts and tabletop posture. The current layout uses window geometry, reported cutouts and a manual tabletop option. Evaluate native hinge posture reporting on hardware.
- Check text entry with the on-screen keyboard and postcard saving on each OS. Add a native share sheet for Instagram, Facebook and other destinations.
- Set up long-lived signing identities, protect installed progress across updates and complete store testing. The [current packages](docs/EXPORT.md) are local playtest builds.

## Connected play

- Keep offline play available. Add optional Google and Apple sign-in through Supabase Auth. Merge each completed layout, unlocked print, daily best and profile choice across devices. Keep unfinished editor work local.
- Connect the journal’s keepsakes to Google Play Games and Apple Game Center. Add optional friend and global Daily Walk rankings, with equal ranks for equal move counts.
- Give each Daily Walk a permanent puzzle ID and a dated link. Store its board, move limit and rules version so shared puzzles remain playable after generator changes. Open the link in the game or a browser using the same Godot rules. Keep the web version focused on Daily Walks.
