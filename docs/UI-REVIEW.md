# Turing Path interface review

## Turing’s walk journal

The board stays in place during play and after a failed attempt. The location illustration fills the screen behind the phone’s camera inset. The controls stay in the safe area. Wider displays put the board and the controls on opposite sides of the fold. The game uses Jersey 10 for large labels and Godot’s built-in sans face for small text, with font rasterization adjusted for display scale.

| Screen | What to check |
| --- | --- |
| Title | The upper plank settles in 200 ms. The ribbon follows by 280 ms. Turing’s tennis ball bounces next to his paws. Tap Start walking immediately to skip ahead. |
| Exit | On Android, Back from a menu returns to its parent. On the title screen, Back opens a panel with Stay and Exit. Check that a second Back or Exit closes the game. Stay, a tap outside the panel or switching apps should dismiss it without activating a control underneath. |
| First walk | Tap an empty square. Turing perks up and three cream marks appear at his ear. The tap costs no moves. Select him to see every legal landing, including corners on occupied squares. The title sign shows a short cue. Tap the sign to see the L diagram. |
| Walk 4 | Check that the apartment extends to the top edge. The door objective appears once. The back arrow and speaker sit above the board, with a large Restart below. |
| Walk 69 | Collect Diagonal, then Dash. Switch freely between them and check the highlights. Spend one. The move counter and that power each decrease by one. Restart clears the inventory. |
| Walk 22 | The three rings share an ordered row. A separate Fetch counter allows the ball first. The board keeps its position as tasks change. |
| Retry | A failed attempt keeps the final position visible and explains the outstanding tasks. Guide opens on the same board. On board two, the retry warns that both boards will restart. |
| First visit | A taped snapshot and caption appear with the next action. The journal remembers the first visit’s bandana. Older records without this information remain unstamped. |
| Repeat visit | Turing looks at the exit or delivers the ball. Next is available immediately. A newly earned bandana has an optional Wear action. |
| Subworlds | Open Map on the current walk. Swipe through four Washington and three México paintings. Tap a name to check its unlock requirement or enter a trail. Pinch to zoom and drag to pan. The area must stay the same while zoomed. Tap the portrait to recenter. |
| Walking between places | From Home in Redmond, tap the unlocked Marymoor Park. Follow Turing over the red bridge. Resize while he walks. Go back the other way and tap to skip. Check the selected bandana and confirm that visiting an earlier place leaves Continue intact. |
| Regional maps | Tap the folded map from a subworld. Switch regions and choose any place to zoom into its area. Back from a regional overview should restore the original subworld. Check the directory and both tabs on both sides of a fold. |
| Trails and stamps | On a new save only walk 1 is available. Finish it and check that its stamp shows a paw and walk 2 opens. Locked stamps have no Play action. Try the old number and G keys on the title, map and directory to verify they do nothing. |
| Journal and Bandanas | Check that unopened places show their first walk number. A locked bandana shows the print, a padlock and the number of walks completed in order. View trail leads to the first unfinished walk. |
| Crossings | Skip the first elevator at 201 or let it play. In Xochimilco check the boat’s reflection and water lilies. |
| Settings | Each row is tappable, with labeled switches. The tabletop preference lasts for the session. |

## Motion and touch

The second review found three things that interrupted the walk. A yellow border competed with legal moves. A 75 ms redraw interval reduced a short entrance to two or three frames. The win screen separated the photo, caption and next action on a large screen.

- The first walk uses a 460 ms ear cue. Only a tap on Turing reveals legal landings. His tile can be a legal target when using Bark. On a new board he arrives without a highlight. A missed tap after selection marks the missed tile with a short coral dash.
- The walk heading settles in 170 ms. Pop-ins redraw on every frame and return to the slower idle cadence afterwards. Restarting, resuming from the guide and returning from the postcard skip their respective entrances.
- The final landing uses the existing turn animation. After landing, a taped picture settles in 160 ms. The paw seal makes contact at 180 ms with the second win sound. A roomy two-page layout gives the seal and caption their own space across from the picture. The Next walk button stays in place from the first frame.
- A follow-up inspection found that the short-screen crop put Turing on the fence. Check his paws and the ball against the path on short phones and portrait tablets. On a small board the marks beside his ear should stand out from the texture of the floor.
- The motion suite takes 54 samples. It checks live controls at 0, 80, 180, 350 and 800 ms on the title, opening walk, first visit, replay, reward, basket and Daily Walk screens. It checks that disabling ambient motion yields identical images over time. It also changes layout during a win and taps Next walk on the first frame.

## Traveling with Turing

- Visit Marymoor on walks 22, 221 and 541. Look for the winding route and a numbered dot per walk on each visit. Open the stamp book and look for three, then five, then seven accessible sections as clouds lift. Go back to 22 and check that the other sections remain available. His bandana should match your choice. Tap his portrait to recenter. Check that a detour leaves Continue unchanged.
- Start walk 221 via Next before opening the second Marymoor map. Finish the puzzle, then open the map and check that the clouds part once. Reopen the map to confirm the new landmarks remain visible without replaying the reveal.
- Select walks a few bends apart in both directions. Turing should follow the numbered road. A drag should give the camera back immediately, and Play should work even while he is moving.
- From the last marker in a chapter, travel from Marymoor to Redmond by bus, from Kirkland to Bainbridge by ferry, from Cascade Pass to Xochimilco by plane and from Xochimilco to Coyoacán by trajinera. Skip once, then let the return trip run. Switch to a folded layout mid-trip and check that the destination stays in view.
- With travel animations off, changing places should take you there directly. With ambient motion off, leave the trail still and check that the scenery remains steady.
- The trail suite inspected 3,901 rendered frames and 48,952 hit targets across eight simulated layouts, including a 600 × 560 single pane. It selected all 840 numbered dots and all 840 stamps. It checked all seven detailed maps and both regional overviews on every tour, flights in both directions, the first and last walks of all 48 chapters, both zoom extremes, the four vehicles, a change of display during a trip and the separation between browsing and Continue.

## Checks and limits

- The [campaign input test](../tests/campaign_input.gd) replayed all 840 walks through the board and power buttons in 31,050 simulated taps. It checked the bandana collection and reward after every win. Across 15,058 turns, 237 walks used powers. Each of the 104 Dashes, 109 Diagonals and 81 Barks spent one turn and one charge. The test also replayed 11 saved editor puzzles separately.
- On an Android 15 Pixel 7 emulator, updating playtest build 2 to build 3 preserved a completed walk. On Walk 69, switching between Dash and Diagonal left seven moves. Using Dash left six moves and one Diagonal.
- Build 5 installed over build 4 on the Pixel 7 emulator. An unfinished bookmark at walk 22 returned to walk 1. After winning walk 1, tapping locked stamp 3 and then Play opened walk 2.
- Build 6 installed over build 5 on the Pixel 7 emulator after a win on walk 1. Continue offered walk 2. Tennis Ball showed a locked patch with 1 / 10 progress, and View trail opened the lobby with Play walk 2.
- On the Pixel 7 emulator, build 7 kept the win from build 6. The first Android Back opened the exit panel. The second closed the game. In immersive mode, Android can use a preliminary swipe to show its navigation bars. When Android takes over the edge gesture, the cancelled touch must leave the panel open until the Back notification arrives.
- Build 8 on the Pixel 7 emulator kept the walk 1 win after updating from build 7 on the victory screen. Both Continue and the Home in Redmond trail offered walk 2. Previewing México left Washington progress unchanged. After finishing walk 2 and force-stopping the game on the win screen, Continue and the trail both offered walk 3.
- Build 9 on the Pixel 7 emulator retained the walk 1 win from build 8. A swipe across each subworld reached the Highlands. The overview showed México. Turing’s portrait returned to Home & Park. Marymoor’s label reported the walk 10 lock, and tapping Home in Redmond opened the trail with walk 2 selected.
- On the Pixel 7 emulator, updating from build 9 to 10 after nine wins offered Continue at walk 10. Completing that walk unlocked Tennis Ball. After choosing Wear and Next walk, Turing crossed the red bridge in the blue print and arrived on the first Fetch board at Marymoor with all eight moves left.
- The [progression suite](../tests/progression.gd) covers fresh profiles, retries, replays, stale bookmarks and crossing into Marymoor after walk 10. A legacy save keeps a win on walk 20 while Snowman stays locked. Finishing the missing walks restores the reward and portrait without replaying walk 20.
- The Godot screenshot suite covers 16 screens in 49 states across seven layouts. It captured 343 frames and inspected 1,782 controls, including full-screen skip actions. It checks placement, center taps, artwork overlap and the size of menu hit rectangles. One custom stress fixture carries a power from a 4×4 board to an 8×8 board with three goals. It is separate from the campaign.
- The player suite exercises 518 pointer interactions, including a cancelled edge touch, the exit question, ball-first collection, exhausting a move budget, retry after viewing help, returning to the route after restarting during a detour, and wearing a reward. Journal tests cover 958 input and layout checks.
- The guide suite walks 15,058 campaign moves and nine daily solutions. It checks the current exit and any held power on page one, plus both play and retry entry points for 28 teaching walks. The introductory L-shaped movement cue appeared five times across the stored campaign solutions, all in walks 1 and 2. These counts describe automated routes.
- The narrowest standard capture was 320 × 568. Other captures cover portrait and landscape phones, portrait and landscape tablets, a book fold and a tabletop fold. Keyboard appearance, safe areas and hinge geometry were simulated.
- Thirteen selected foreground and background pairs measured at least 5.73:1. The benchmark for ordinary text was 4.5:1 from [WCAG contrast guidance](https://www.w3.org/WAI/WCAG22/Understanding/contrast-minimum.html). These measurements use palette colors. They exclude artwork, individual rasterized edge pixels and native system widgets.
- The design references were [Apple’s guidance for games](https://developer.apple.com/design/human-interface-guidelines/designing-for-games), [Android accessibility guidance](https://developer.android.com/guide/topics/ui/accessibility/apps) and [Android foldable layouts](https://developer.android.com/develop/ui/compose/layouts/adaptive/foldables/learn-about-foldables). Apple recommends 44 pt touch targets and Android recommends 48 dp. The menu suite checks 48 preview pixels in the seven test layouts. Preview pixels alone cannot establish physical target sizes on a device.
- Verify actual touch accuracy with an 8×8 board, especially on a narrow cover screen. The precision brushes in the editor remain dense on small phones. Check moving between displays, native keyboards, screen readers, system text enlargement and gesture edges on physical devices before release. Custom-drawn menus have keyboard focus support, but full native accessibility semantics remain open.

## First-time player check

Give someone Walk 1 without coaching. Observe whether they select Turing again after landing. Ask them to point out a possible next landing before they select him. Let them try the ball first in Walk 22 and open the guide after a miss. Ask them to find a first memory, choose a bandana, visit 697 and return to their campaign. Check touch accuracy on 700 on a narrow cover screen. This session still needs a human player.

## Repeat the review

Run the following from a fresh import with a graphical display. Give the command an empty folder, or leave off the double dash and path to run checks without keeping captures.

```sh
godot --script res://tests/menus.gd -- /absolute/path/to/empty-folder
godot --script res://tests/motion.gd -- /absolute/path/to/another-empty-folder
godot --script res://tests/trail.gd -- /absolute/path/to/empty-trail-folder
```

The [playtest guide](../README.md) lists the interaction and solver suites. The captures use an isolated player profile. They show staged game states and never credit a level to the real player.
