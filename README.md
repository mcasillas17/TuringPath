# Turing Path

Take Turing, a blue merle Miniature American Shepherd, from his Redmond apartment to Marymoor Park, across Washington and on to Mexico City. This offline-first Godot 4.7.2 puzzle adventure has 840 campaign walks with 1,480 boards, 18 bonus family walks, 16 illustrated locations across seven subworlds, a Daily Walk, four regional music loops and a ranchera at the grill, haptics, and optional [Play Games and Game Center achievements and Supabase cloud sync](docs/CONNECTED-PLAY.md).

<p align="center">
  <img src="docs/screens/area-redmond.png" alt="The apartment, footbridge and agility field at Marymoor Park" width="30%">
  <img src="docs/screens/area-sound.png" alt="The ferry route between four Puget Sound stops" width="30%">
  <img src="docs/screens/area-canals.png" alt="The canals of Xochimilco and the plaza in Coyoacán" width="30%">
</p>

## Play

[**Download Android 1.2.0-debug**](https://github.com/mcasillas17/TuringPath/releases/tag/android-v1.2.0-debug) for testing on ARM64 phones and tablets. Choose **Update** to keep progress from **Turing Path Playtest** 1.1.0-debug or beta 2. The first GitHub debug beta uses a different app ID. Keep that app installed to retain its separate save.

On Mac, open **Turing Path.app** from the playtest folder. To run from source, double-click **Play.command** or open **project.godot** and press **F5**. Use **Editor.command** for the level designer. See [mobile and desktop builds](docs/EXPORT.md) for packaging, Android installation considerations and iOS signing.

- **Start walking** opens walk 1. After a win, **Continue** and **Map** both follow the next unfinished walk, even if you closed the game on the win screen. Replays and map browsing keep your place in the campaign. If you stopped during a replay in an earlier location, opening that place offers the replay again. The game remembers the walk number. A new attempt starts on the first board.
- **Journal → Stories** opens 18 family walks in Mexico City. Earn the family photo at 10, visit Papá’s grill at 11–15, then finish the Mini Grand Prix at 16–18. The Grand Prix wardrobe set pairs a racing helmet with a checkered bandana. Family wins, the racing set and dismissed tips stay on this device.
- **New mechanics** get a short illustrated tip before your first move. The **?** button reopens the board guide.
- **Map** opens on Turing’s current subworld. Swipe sideways or use the arrows beside the name to browse. Tap a destination or its label to open the trail or check when it unlocks. Tap Turing’s portrait to find him. World maps and short trails stay at a fixed scale. Scroll vertically on longer trails by dragging, using the mouse wheel or pressing the up and down arrows. The camera follows Turing between places.
- **Travel** with Turing by tapping an unlocked destination on its detailed map. The camera follows him along the dotted road and onto the ferry where the trail meets the Sound. [Watch him cross the bridge to Marymoor](docs/screens/walk-bridge.png). Tap anywhere or use Back to skip a trip. Switching maps to look around leaves him where he was.
- **Regional maps** open from the folded map on a subworld. Switch between [Washington](docs/screens/washington.png) and [México](docs/screens/mexico.png) or change tours directly, and tap any place to inspect its subworld, including places you have yet to unlock. Back returns to the area you came from.
- **Walks** follow a winding path through each place, with one numbered dot per puzzle. A rolling three-walk frontier stays open ahead of your active walk. Choose an available dot and Turing follows the bends to it; tap it again or press **Play** / **Replay** to begin. Green checks mark wins and gold checks mark shortest-route clears. Your earlier playtest wins are still available, including ones finished out of order. See [the canal path in Xochimilco](docs/screens/xochimilco.png).
- **Stamps** sit behind the book button on a trail. Swipe sideways to browse nearby landmarks or down to close the page. On wide and folding screens the trail and stamps appear together.
- **Destinations** opens from the folded map on a regional overview or a numbered trail. Browse 48 visits across three tours. You can travel to any visit with a playable walk. Tap **Back to walk** above a trail to return to your current walk.
- **Travel** with Turing by trajinera on the canals, by bus into town, [by ferry](docs/screens/ferry.png) between islands and by plane between Washington and México. Tap anywhere to skip a trip.
- **Playtesting** is available in the level editor. Use the level selector there to try any puzzle, including walks ahead of your campaign progress.
- **Daily Walk** gives everyone on this version the same puzzle for the UTC date. The game saves your best move count locally. Connected accounts sync the best result for each day.
- **Journal** collects memories and eight keepsakes. New first visits record the walk and bandana worn in the photo. Earlier visits keep their existing progress without an inferred date or outfit. The journal counts all visits to a place, while a stamp page counts its own landmark. Tap **Profile** to set a local name and avatar. After a win choose **Postcard** to save a spoiler-free PNG to Pictures. If the phone blocks direct saving, take a screenshot of the card.
- **Back** returns to the trail and the speaker toggles sound. **Restart** sits below the board. After you make a move, leaving asks for confirmation. Restarting on the second board also asks first.
- On the title screen, use the **Android Back button or gesture** to bring up the exit question. Use Back again or tap **Exit** to close the game. Tap **Stay** or anywhere outside the panel to keep playing. The question stays open until you choose or switch apps.
- **?** on the title screen opens the field guide. During a puzzle, tap the walk title for the relevant rules and exit. On a failed attempt, tap **Guide**. A short tip appears in the title sign on the first turn of teaching walks.
- **Settings** under the gear lets you change sound effects, regional music, haptics, ambient motion, travel animations and **Snappy pace** (faster hops while keeping Turing selected). You can also read the licenses and open **Account & sync** to see whether this build supports cloud saves. Switch off travel animations to skip map walks and crossings. Switch off ambient motion to stop the map scenery and skip the title and journal animations. Those preferences are saved locally. You can still tap a trip or crossing to skip it with animations enabled.
- Use Tab or Shift+Tab to focus menu buttons, then press Enter or Space. Escape goes back. During a walk, press Space or Enter to select Turing and confirm moves, arrow keys or WASD to move between legal landings, 1–3 for powers, P to preview Board 2, H or `?` for the field guide, and R to restart. You can use the arrow keys to explore the trail.

### Tablets and foldables

Rotate or resize while playing. A tall display stacks the board and controls. A wide or book-shaped display puts the board on the left and controls on the right, leaving space across the center. The game fits the safe area and uses a separating cutout when one is reported. For a horizontal fold, open the gear on the title screen and turn on **Tabletop layout**. In portrait this puts the board above the fold and the controls below it. Turn it off to return to automatic layout. This option lasts for the session.

### Puzzle rules

- Start each turn by tapping Turing. Tap a highlighted square to move, or tap Turing again to cancel. A tap before selection brings up three small marks beside his ear. Only a valid landing or power use spends a move. Every possible landing has blue shading and inset corners, including occupied squares.
- Move two squares in one direction and one across. Each jump costs one move. Only the landing matters. Turing keeps facing the way he jumped for 0.15 seconds before looking back at you. Taps during the jump, pause and turn are ignored. Start the next move once Turing faces you again.
- Collect every ball before returning to the toy basket. When Turing lands on a ball, it arcs into the basket while he turns around. All colors play the same way. Visiting the basket early leaves the puzzle open.
- When moves or landings run out, the final position stays visible. **Try again** starts on board one and restores the full move budget. A paw on its stamp marks a completed puzzle. Wins save immediately on this device. You can tap **Next walk** as soon as the journal opens, even while the paw stamp lands. Restarting keeps your stamps.
- Levels 1–10 are apartment door puzzles. Levels 11–20 are Fetch at Marymoor Park. The board grows from 4×4 to 5×5 at level 16.
- Level 21 introduces the ring tower. Land on red (large), yellow (medium), then blue (small). Each correct ring flies to the peg. An early visit leaves that ring in place. Complete the tower, then reach the checkered paw flag.
- Levels 22–29 combine the tower with Fetch. The rings still go in order, but you can collect balls at any time. Finish at the basket with all three rings stacked and every ball fetched. The lawn grows to 6×6 at level 26.
- Walks 30–200 introduce agility, digging, herding, terrain, traffic and powers on single grids. Visit every striped hoop. Dig at each mound for a bone and leave a hole that blocks future landings.
- Walks 201–260 pair two boards of equal size. Mixed sizes begin at 261. Both boards stay in the same location and share the move budget and all collected powers. Tap **Board 2** while on Board 1 to preview the second board before committing moves. Tap the crossing animation to skip it. In Xochimilco a trajinera carries Turing between islands.
- The move limit is the shortest solution plus a level-specific allowance. The last allowed move can win. There is no undo or timer. Restart begins the whole puzzle again, for free.

## Explore the seven subworlds

| Washington | First tour | Places |
|---|---|---|
| [Home & Park](docs/screens/area-redmond.png) | 1–40 | Home in Redmond and Marymoor Park |
| [Eastside](docs/screens/area-eastside.png) | 41–55 | Downtown Redmond and Kirkland |
| [Puget Sound](docs/screens/area-sound.png) | 56–80 | Bainbridge Island, Downtown Seattle, Alki Beach and Orcas Island |
| [The Cascades](docs/screens/area-cascades.png) | 81–120 | Washington Orchards and Cascade Pass |

| México | First tour | Places |
|---|---|---|
| [Canals & Plazas](docs/screens/area-canals.png) | 121–145 | Xochimilco and Coyoacán |
| [Art & History](docs/screens/area-museo.png) | 146–160 | San Ángel and Museo de Antropología |
| [Highlands](docs/screens/area-highlands.png) | 161–200 | Ajusco and La Marquesa |

Later tours follow the same seven areas. The ferry visits Seattle and Alki Beach before Bainbridge Island on those trips.

## Turing’s bandanas

Open **Bandanas** or tap Turing on the title screen. Start with **Red Heart**. Complete walks 1–10 to earn **Tennis Ball** and each Tour 1 destination unlocks the next location’s print at walks 40, 50, 55, 60, 70, 76, 80, 100, 120, 135, 145, 150, 160 and 180. A locked print shows your progress. Tap **View trail** to find the first unfinished walk.

Earlier playtest wins count, even if you skipped ahead. For example, if you already won walk 40 but missed walk 39, Evergreen stays locked until you finish 1–39. You won’t need to replay 40. Solver replays and browsing the map earn nothing.

Tap **Wear** on a reward to equip it immediately, or choose a favorite later. **Match the location** picks a print for each place and uses Red Heart until that print unlocks. The editor can preview all 16. Your wins, Gold Paws, favorite print, journal, Daily Walk records, settings and resume point live together in `user://profile_v2.json`.

## Build a puzzle

Open **Editor.command**, run `godot -- --workbench`, or choose the **Turing Path** main screen in the Godot editor. Search by number, name or location. The standalone game reads saved campaign checkpoints on launch. Unfinished drafts and extra puzzle slots stay in the workbench.

1. Choose a puzzle, **+ New**, or **Examples**. In portrait, new puzzles and examples are at the bottom of the level menu in Editor. Each example creates an editable draft in a new slot.
2. Select a brush and tap a square. Turing and Finish move existing markers. Ball and Block replace the contents of a square. Erase clears it. With **Swap**, tap any two squares on the same board to exchange their contents. Empty squares work too. Tap the highlighted square again to cancel. The solver updates after each exchange.
3. Tap the location button to cycle through the 16 locations. Add a second board if desired. Each board has its own size from 4×4 to 8×8 and can hold up to six balls. The first finish takes Turing to the next board.
4. Adjust **Extra** from 1 to 20. The budget is the shortest solution plus this number. **Winning lengths** shows the exact attainable totals within that budget.
5. **Replay solution** runs a shortest route. **Play** tests the current design. **Editor** returns to it. Watching the solver leaves your completion record unchanged.

### Editor brushes and examples

| Group | What to try |
| --- | --- |
| Tiles | Place Turing, the finish, balls and permanent blocks. Swap and Erase work on all groups. |
| Tower | Place a peg and all three rings. The peg blocks landings. A tower and Fetch can share a board. |
| Terrain | **Thin ice** uses one to three safe landings per ice tile. Ice covers the whole square. Clear ice has three uses left, a small crack has two, and a network of cracks has one. Turing can leave spent ice but cannot land there again. **Muddy paws** slides him one square per arrow in the same turn. Arrows can chain. A slide into a blocked square, off the grid or into a loop is unavailable. |
| Actors | **Trash day** has blue trucks moving one square and green trucks moving two. Scooters move two squares diagonally and reverse at barriers. Tamaleros cycle one square, turning right at obstacles. Other dogs step once and turn right. Stripes mark reserved destinations. **Bring them home** asks you to fill every pen, then finish. |
| Powers | **Across the park** uses Diagonal and Dash. **Speak, Turing!** uses Bark on a rock from Terrain. |
| Links | **Hold the gate** uses a pressure plate. **Agility course** uses two pairs of tunnels. |

A board can have one pressure plate and several gates. The gates are legal landings only while a sheep stands on the plate. A turn starts with the current gate state. If the sheep moves away on that turn, the gates close and Turing can leave the square he just reached. Turing alone never activates the plate. He can still jump over a closed gate.

Place both ends of **Tunnel A** or both ends of **Tunnel B** on the same board. Entering either end delivers Turing to the matching letter. The whole trip costs one move, even after a mud slide. Trucks and sheep advance once. Use **Swap** to move an existing end.

Tap the same mud tile or moving vehicle again with its brush to rotate it a quarter turn. Trucks travel horizontally or vertically, reversing if blocked and waiting if neither direction has room. Occupied truck squares and reserved destinations are unsafe. A green truck’s intermediate square is still a legal landing. Traffic resolves in reading order, then sheep move.

**Sheep** responds to a landing beside it. **Roam** also steps along its arrow on each distant turn, turning around at obstacles. Tap its tile again with Roam to rotate. Either type steps one square away from an adjacent Turing when possible. Landing directly on a sheep also moves it. Each sheep favors the open neighbor farthest from Turing, using his starting point for a direct landing. Ties favor east, south, west, then north. A penned sheep stays put.

## Using powers

The tray below the board shows the powers in this walk. Each pickup adds one use. Turing keeps every unused power across both boards of a puzzle. A retry or a new walk starts with an empty tray.

Tap a collected power directly (or tap Turing, then the power) to see its targets. Switch powers or tap the selected one again to cancel for free. Choosing a valid target spends **one move and one use** of that power.

- **Dash** moves along a row or column. **Diagonal** moves along a diagonal. Only the landing matters.
- **Bark** keeps Turing in place. Tap a rock to break it and scatter loose sheep, or tap Turing himself to scatter sheep and pause traffic for one turn. A vehicle landing on or passing through Turing’s square prevents Bark.

In the editor, select walk 69 and switch to Play to test collecting Dash and Diagonal together.

## Saving and recovery

On first launch after an upgrade, the game imports `user://edits/progress.json`, `user://edits/wardrobe.json` and `user://trail.cfg`. It keeps these files updated for older builds and can recover from them if it cannot read the new profile. Back up the whole `user://` folder to keep your workbench designs too.

The 149 campaign walks revised since `9e74148` keep their checkmarks when the old and new layouts match the shipped versions. Gold Paws stay with the exact puzzles you solved. Solve a revised walk in the minimum moves to earn its Gold Paw.

The workbench remembers your last level and **Play** or **Editor** tab in `user://edits/workbench.json`. Play starts a fresh attempt. A level that cannot be played yet opens in Editor. If the saved selection is missing or invalid, the most recent draft opens in Editor when available.

The editor writes a local draft after each change, even if the puzzle has no title, is missing Turing or the finish, or cannot be solved yet. Look for **Draft autosaved**. A dot before a level number marks a draft. All drafts stay available from the level menu.

- **Save level** (⌘S on Mac, Ctrl+S elsewhere) sets a checkpoint for a named, solvable puzzle.
- Your profile records which versions you solved in each slot. Changing the title, scenery or Turing’s outfit preserves your checkmark. A change to the layout or move allowance needs its own win. Restoring a solved version brings its checkmark back.
- **Revert edits** returns to that checkpoint. **Previous save** opens the preceding checkpoint as a draft. **Restore original** opens the original campaign layout. Save again to make that draft your new checkpoint.
- Source builds write checkpoints to `levels/edits/level_NNN.json`. Local copies, drafts and one previous checkpoint per level live in `user://edits`. On macOS this is `~/Library/Application Support/Godot/app_userdata/Turing Path/edits`. Exported games use this local folder for workbench files.
- If another window has changed the same level, the editor reports the conflict and keeps a separate `conflict_<process>_NNN.json` in the local folder. Reopen to load the latest draft. To recover a conflict copy, close the editor, back up the current draft and copy the desired file to `draft_NNN.json` in that folder.

## Project map

### Design & engineering docs

- [Architecture](docs/ARCHITECTURE.md) — Module layering, scene lifecycle, state ownership, and service boundaries.
- [Mechanics & solver](docs/MECHANICS.md) — Puzzle rules, solver invariants, campaign progression, and Daily Walk design.
- [Visual & UX design](docs/DESIGN.md) — Art direction, bundled OFL typography (Nunito, Pixelify Sans, Jersey 10), board craft, audio, and UI hierarchy.
- [Performance](docs/PERFORMANCE.md) — Checked-in ETC2/S3TC VRAM textures, draw-call batching, memory budgets, low-processor mode, and solver optimizations.
- [Connected Play](docs/CONNECTED-PLAY.md) — Optional Play Games achievements, Android Google and iOS Apple identity, and Supabase sync.
- [Release engineering & CI/CD](docs/RELEASES.md) — GitHub Actions APK release pipeline, permissions, signing modes, secrets lifecycle, and APK vs. Play Store AAB packaging.
- [Local & CI exports](docs/EXPORT.md) — Local macOS/Linux builds, Android playtests and AABs, iOS Xcode projects, and release triggers.
- [Pacing and sound checks](docs/PACING.md) — Teaching sequence, before-and-after measurements, suggested playtests, and audio checks.
- [UI review](docs/UI-REVIEW.md) — Layout review criteria and graphical screenshot checks.
- [Roadmap](ROADMAP.md) — Completed milestones and upcoming work.

### Source & data

- [Opening levels](levels/opening.json) are the original layouts. A tile index increases left to right, starting at zero in the upper left. The level numbers come from the array order.
- [Campaign worksheet](CAMPAIGN.csv) has 840 original puzzles with example routes and move budgets. It is independent of workbench edits. The [examples](levels/examples.json) are separate.
- [Tour plan](tools/tour.txt) specifies the titles, board sizes and mechanics for 30–840. The [generator](tools/build_journey.gd) uses a repeatable seed per board and checks candidate layouts with the solver. Running `godot --headless --script res://tools/build_journey.gd` rewrites `levels/journey.json`, `levels/routes.json` and `CAMPAIGN.csv`. It leaves the opening puzzles and personal saves alone.
- [Rules](core/rules.gd) and [solver](core/solver.gd) share legal destinations and landing effects. Saved solutions are reused only for matching layouts. An edited board gets a fresh search. The editor decomposes independent two-board walks and caps searches at 120,000 states while keeping the draft.
- [Board](game/board.gd) commits each move on landing. [Player](journey/player.gd) handles navigation and gestures. [Services](services/) host optional offline-first Play Games and Supabase adapters. See [sprite notes](art/NOTES.md) and [scenery and prompts](art/TRAILS.md).

## Verify

Run from the project directory with Godot 4.7.2 on your PATH or set `GODOT_BIN` to its executable. The runner uses disposable saves. It fails on engine errors even when Godot exits successfully.

```sh
python3 -m unittest tools.test_package
python3 tools/verify.py --graphics
```

The release workflow omits `--graphics` and runs the import, main scene boot and 27 headless suites. The final eight suites require a graphical display. See the [UI review](docs/UI-REVIEW.md) to repeat the screenshot checks. The journey suite solves every original puzzle and replays the worksheet moves, independently of saved edits. The guide suite checks first lessons, carried powers, prompts and matching exits during every stored solution. The layout suite tests selection, rotation during a jump, hinge clearance and tabletop controls.
