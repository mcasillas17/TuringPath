# Turing Path interface review

See [the visual and UX design system](DESIGN.md) for palette tokens, material tiers, typography, board readability rules, and responsive geometry.

## Turing’s walk journal

The board stays in place during play and after a failed attempt. The location illustration fills the screen behind the phone’s camera inset, framed by a subtle warm vignette. Controls stay in the safe area, with portrait tablets capped near ~1.24× control scale so scenery breathes around refined buttons. Wider displays put the board and controls on opposite sides of the fold. The game pairs **Jersey 10** for large park-sign headings with bundled **Nunito SemiBold / Bold** for UI copy and controls (zero engine fallback sans), rasterized at quantized display density (`0.25` steps) with cached size fitting. All UI glyphs render as 24×24 pixel-art icons from `journey/ui_icons.gd`.

| Screen | What to check |
| --- | --- |
| Title | The upper plank settles in 200 ms and the ribbon follows by 280 ms. Turing’s tennis ball bounces beside his paws over a soft sunlit path glow. Tap Start walking immediately to skip ahead. On landscape splits, `?` anchors at the top-left viewport corner and the gear at top-right. |
| Exit | On Android, Back from a menu returns to its parent. On the title screen, Back opens a panel with Stay and Exit. Check that a second Back or Exit closes the game. Stay, a tap outside the panel or switching apps should dismiss it without activating a control underneath. |
| First walk | Tap an empty square. Turing perks up and three cream marks appear at his ear. The tap costs no moves. Select him to see every legal landing (including corners on occupied squares) and his continuous subtle ground halo. A visible `?` button in the header opens the Field Guide at any time to show the L diagram with Turing’s paw at the start. |
| Walk 4 | Check that the apartment extends to the top edge behind a sculpted regional board frame with subtle plank grain. The door objective appears once. Back, `?` Guide, and speaker sit above the board; secondary Cream `Restart` sits below and asks confirmation once `turns >= 3`. |
| Walk 69 | Collect Diagonal, then Dash. Tapping a collected power auto-selects Turing and arms that power in one tap; switch freely between powers or tap again to cancel for free. Spend one and verify the floating on-board pickup/spend cues, move counter, and charge count. Restart clears the inventory (confirming at 3+ moves). |
| Walk 22 | The three rings share an ordered row while a separate Fetch counter allows the ball first. On 3-goal boards (e.g. Walk 700), verify the 2-row right-hand goal layout stays uncrowded. The board keeps its position as tasks change. |
| Mechanics & contrast | On Walk 101 (Cascade Pass), confirm alpine lavender-slate snow tiles, cyan cracked ice, and warm amber-gold legal highlights stay clearly separated. On Walk 75 (Alki Beach), verify sandcastles, rocks, and Bark pop cleanly off sand. Check dotted mud/tunnel chain previews, actor→reserved-tile directional links, twin-stripe Green vs Blue truck silhouettes, bold Tunnel A/B rooftop plaques, and Pressure Plate ↔ Gate floor circuits. |
| Confirmation modal | Leaving mid-walk or restarting at 3+ moves (or Board 2) keeps the live puzzle board visible and dimmed behind the modal without blocking modal clicks. |
| Retry | A failed attempt keeps the final position visible and explains the outstanding tasks. `?` opens the contextual Guide on the same board. On board two, retry warns that both boards will restart. |
| First visit | A taped snapshot, move count (plus Gold Paw `"Shortest path!"` badge when matching par), `"Added to journal"`, and caption appear with the next action. The journal remembers the first visit’s bandana. |
| Repeat visit | Grounded toys (woven basket + flying ball or completed 3-ring tower) appear beside Turing on Fetch/Tower wins; other walks frame Turing cleanly without flat architectural door/flag stickers. Optimal solutions stamp a Gold Paw wax seal. Next is available immediately, and newly earned bandanas offer an optional Wear strip with a crisp 32×32 bandana badge. |
| Subworlds | Open Map on the current walk. Swipe through four Washington and three México paintings with trimmed top sky clouds. Tapping a locked place shows a muted Slate preview card (`Locked · Finish walk N`) without turning the locked pin hero Gold. Top-right **`Region`** opens the overview; bottom-left **`Find`** recenters on Turing. On book fold, verify the balanced ~4:3 right-hand preview card. |
| Walking between places | From Home in Redmond, tap unlocked Marymoor Park. Follow Turing (with his warm ground halo and clean iris-only brown left-profile eye) over the red bridge. Resize while he walks. Go back the other way and tap to skip. Confirm visiting an earlier place leaves Continue intact. |
| Regional maps | Tap **`Region`** from a subworld. Verify every Washington and México pin shows a compact place label, dark-outlined route dots, and Tour 1/2/3 switcher pills. Top-right **`List`** opens Destinations, where locked rows are left-aligned and report their unlock walk on tap. |
| Trails and stamps | Numbered enamel dots follow painting-aware boardwalk trails on water destinations (`park`, `xochimilco`, `kirkland`, `bainbridge`) with wooden section mileposts. Bottom-right **`Stamps`** opens the stamp book; detour headers show a tappable gold `"Back to walk N"` pill. Locked stamps show muted parchment and padlocks. |
| Journal and Bandanas | Journal header uses a quiet Cream `Profile` card (not hero Gold); Scrapbook shows page count (`N/16`); Keepsakes left-align rows with mini progress bars and an optional Play Games button when connected. In Bandanas, locked prints show a crisp 32×32 cloth medallion, padlock, and progress bar; **`Grid`** opens the 4×4 tappable Bandana collection grid. |
| Field Guide | Opened from Title, verify category tabs (`All`, `Goals`, `Terrain`, `Actors`, `Powers`). Opened from a walk or retry, verify active board rules appear first. |
| Crossings | At Walk 201, check the illustrated Redmond apartment elevator cutaway (brick shaft, wainscoting, potted plants, moving brass floor dial, glowing cab dome). On Bainbridge ferry and Xochimilco trajinera trips, verify open-water framing with no duplicate static background boat behind Turing. |
| Settings & Licenses | Verify 8 compact rows (`Sound effects`, `Cozy music`, `Haptics`, `Ambient motion`, `Travel animations`, `Snappy pace`, `Tabletop layout (this session)`, `Account & sync`) plus `Licenses` (SIL OFL 1.1 & Godot MIT notices) and `Done`. |

## Motion, audio and touch

- The first walk uses a 460 ms ear cue. Only a tap on Turing (or one-tap power activation / keyboard selection) reveals legal landings. Board taps commit on pointer release and ignore `event.canceled` so Android Back edge gestures never fire stray moves. A missed tap after selection marks the missed tile with a short coral dash.
- Taps during the final ~0.25 s of a hop or turn-back buffer cleanly in live play and execute on the first ready frame. Landings include subtle squash-and-stretch, cream dust puffs, 1.5 px tile press depression, damped micro-shake on `Bark`, and floating on-board pickup callouts.
- The walk heading settles in 170 ms. Under `low_processor_mode=true`, 100% static screens (`settings`, `licenses`, `account`, `delete_confirm`, `directory`, `confirm`, `card`, `lost`, `closet` grid/locked) idle at **0 Hz**, while active ambient screens (`title`, `world`, `map`, `won` celebration, animated `guide`/`closet`) refresh smoothly at **~55 fps** (`0.018 s`). Disabling `Ambient motion` yields pixel-identical frames over time.
- Desktop keyboard controls support full puzzle play: `Arrows`/`WASD` select Turing and steer a golden-ivory target cursor across legal destinations, `Space`/`Enter` selects or jumps, `1`–`3` activate powers, `R` restarts, `H`/`?` opens Field Guide, `Tab`/`Shift+Tab` moves menu focus, and `Escape` goes back.
- Four 32-second looping Ogg Vorbis arrangements (`home`, `pnw`, `snow`, `mexico`) and gentle mobile haptics (`Input.vibrate_handheld`) operate independently from foley SFX via Settings.
- The motion suite takes 54 samples across `0`, `80`, `180`, `350`, and `800 ms` on the title, opening walk, first visit, replay, reward, basket, and Daily Walk screens, verifying smooth entrances, static reduced-motion captures, mid-win layout rotation, and immediate first-frame taps on `Next walk`.

## Traveling with Turing

- Visit Marymoor on walks 22, 221 and 541. Look for the winding route and a numbered dot per walk on each visit. Open the stamp book and look for three, then five, then seven accessible sections as clouds lift. Go back to 22 and check that the other sections remain available. His bandana should match your choice. Tap his portrait to recenter. Check that a detour leaves Continue unchanged.
- Start walk 221 via Next before opening the second Marymoor map. Finish the puzzle, then open the map and check that the clouds part once. Reopen the map to confirm the new landmarks remain visible without replaying the reveal.
- Select walks a few bends apart in both directions. Turing should follow the numbered road. A drag should give the camera back immediately, and Play should work even while he is moving.
- From the last marker in a chapter, travel from Marymoor to Redmond by bus, from Kirkland to Bainbridge by ferry, from Cascade Pass to Xochimilco by plane and from Xochimilco to Coyoacán by trajinera. Skip once, then let the return trip run. Switch to a folded layout mid-trip and check that the destination stays in view.
- With travel animations off, changing places should take you there directly. With ambient motion off, leave the trail still and check that the scenery remains steady.
- The trail suite inspected 3,904 rendered frames and 53,284 hit targets across eight simulated layouts, including a 600 × 560 single pane. It selected all 840 numbered dots and all 840 stamps. It checked all seven detailed maps and both regional overviews on every tour, flights in both directions, the first and last walks of all 48 chapters, both zoom extremes, the four vehicles, a change of display during a trip and the separation between browsing and Continue.

## Checks and limits

- The [campaign input test](../tests/campaign_input.gd) replayed all 840 walks through the board and power buttons in 31,126 simulated taps. It checked the bandana collection and reward after every win. Across 15,096 turns, 237 walks used powers. Each of the 104 Dashes, 109 Diagonals and 81 Barks spent one turn and one charge. The test also replayed 11 saved editor puzzles separately.
- On an Android 15 Pixel 7 emulator, updating playtest build 2 to build 3 preserved a completed walk. On Walk 69, switching between Dash and Diagonal left seven moves. Using Dash left six moves and one Diagonal.
- Build 5 installed over build 4 on the Pixel 7 emulator. An unfinished bookmark at walk 22 returned to walk 1. After winning walk 1, tapping locked stamp 3 and then Play opened walk 2.
- Build 6 installed over build 5 on the Pixel 7 emulator after a win on walk 1. Continue offered walk 2. Tennis Ball showed a locked patch with 1 / 10 progress, and View trail opened the lobby with Play walk 2.
- On the Pixel 7 emulator, build 7 kept the win from build 6. The first Android Back opened the exit panel. The second closed the game. In immersive mode, Android can use a preliminary swipe to show its navigation bars. When Android takes over the edge gesture, the cancelled touch must leave the panel open until the Back notification arrives.
- Build 8 on the Pixel 7 emulator kept the walk 1 win after updating from build 7 on the victory screen. Both Continue and the Home in Redmond trail offered walk 2. Previewing México left Washington progress unchanged. After finishing walk 2 and force-stopping the game on the win screen, Continue and the trail both offered walk 3.
- Build 9 on the Pixel 7 emulator retained the walk 1 win from build 8. A swipe across each subworld reached the Highlands. The overview showed México. Turing’s portrait returned to Home & Park. Marymoor’s label reported the walk 10 lock, and tapping Home in Redmond opened the trail with walk 2 selected.
- On the Pixel 7 emulator, updating from build 9 to 10 after nine wins offered Continue at walk 10. Completing that walk unlocked Tennis Ball. After choosing Wear and Next walk, Turing crossed the red bridge in the blue print and arrived on the first Fetch board at Marymoor with all eight moves left.
- The [progression suite](../tests/progression.gd) covers fresh profiles, retries, replays, stale bookmarks and crossing into Marymoor after walk 10. A legacy save keeps a win on walk 20 while Snowman stays locked. Finishing the missing walks restores the reward and portrait without replaying walk 20.
- The Godot screenshot suite covers 16 screens in 49 states across seven layouts. It captured 343 frames and inspected 2,029 controls, including full-screen skip actions. It checks placement, center taps, artwork overlap and the size of menu hit rectangles. One custom stress fixture carries a power from a 4×4 board to an 8×8 board with three goals. It is separate from the campaign.
- The player suite exercises 524 pointer and keyboard interactions, including cancelled edge touches, the exit question, desktop keyboard board play, Bandana 4×4 grid selection, Settings music/haptics/licenses, ball-first collection, exhausting a move budget, retry after viewing help, returning to the route after restarting during a detour, and wearing a reward. Journal tests cover 1,008 input and layout checks.
- The guide suite walks 15,096 campaign moves and nine daily solutions. It checks the current exit and any held power on page one, plus both play and retry entry points for 28 teaching walks. The introductory L-shaped movement cue appeared five times across the stored campaign solutions, all in walks 1 and 2. These counts describe automated routes.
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

### Regression checks for the integrated player

- Leave the title playing for at least 80 seconds on Android. Switch music off and on with effects enabled, finish a walk, resume after backgrounding and relaunch. Check the music boundary in each region and inspect Android’s crash buffer.
- Replay an apartment walk after reaching Marymoor. Use Find and tap Marymoor. The trail should open without a second departure from Redmond. Zoom in and pan in all four directions with the arrow keys.
- Check every print in the 16-cell wardrobe. Locks and checks belong in the top corner, clear of the label. Long names wrap.
- Look for the moving boat against the [clean canal and Sound backgrounds](../art/crossings.png). The shimmer stays below the hull. Check the kelp-green canal and the blue Sound on small and wide layouts.
- For exports without provider configuration, the account screen should show local progress and open privacy information without a network request.
