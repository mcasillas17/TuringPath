# Turing Path · A good boy on a walk

Design for review · January 1, 2027

## The promise

Someone playing for the first time should know who Turing is, why we're going out together, and how to make a move before spending one. Every unfamiliar rule gets a small introduction when it first matters. Familiar puzzles open straight into play.

Turing is already a good boy. He solves puzzles as he finds places to play fetch, watch animals and be a shepherd. There is no prize for proving himself. His human wants to share some favorite places in México with him.

## Approaches

We considered the human telling the whole story, Turing speaking in words, and a combination. We chose the combination. The human tells little first-person stories. Turing answers with a head tilt, a wag, or the occasional picture in a thought bubble. His human can miss the interesting part of a scene. Turing rarely does.

The existing sign tips can be missed because most appear after selecting Turing on a particular walk. A full lesson at the start would explain things that players won't meet for hours. Small popups teach one idea in context. I propose checking the live board for unfamiliar rules so taking a different route still works.

## The story players see

Use the existing journal art, Turing's current bandana and a short caption on an opaque background. Narration is written. A reaction never carries an essential instruction. These are proposed lines for the game.

**Leaving Redmond.** Open the first campaign walk with Turing holding out a paw, a ball in his thought bubble.

> This is Turing, my little shepherd. I asked if he wanted to go for a walk. He brought me a ball. Then he brought me another one.

On the first apartment puzzle, finish with “First, let's get to the door.” Pair this moment with the jumping lesson in one card. Use the actual destination if the player starts elsewhere.

**On the way.** Give each place one first-visit line. Use the existing Journal captions as the voice and keep the first-visit photo as the payoff. A line can sit above a new rule or in the existing arrival banner when there's nothing to teach. Never require a second acknowledgement just for a joke.

| Place | Human | Turing |
| --- | --- | --- |
| Marymoor Park | “I said one throw. We both know how this ends.” | A tennis ball bounces once in his bubble. |
| Downtown Redmond | “I heard the garbage truck. Turing had been expecting it for three blocks.” | One ear tips toward the truck. |
| Kirkland | “We watched the sailboats until someone on the shore bounced a ball.” | He turns toward the sound. |
| Bainbridge Island | “We stood together at the ferry rail. I looked back at Seattle. He looked straight ahead.” | His nose lifts. |
| Downtown Seattle | “I looked up at the Space Needle. He looked up at me.” | A familiar head tilt. |
| Alki Beach | “I dug a little hole in the sand. Turing had some suggestions.” | A sandy paw appears. |
| Orcas Island | “For once we sat still and looked at the same view.” | He settles beside me. |
| Washington Orchards | “I thought we were here for apples. Then he saw the sheep.” | His ears perk up. |
| Cascade Pass | “I lost sight of his white paws in the snow. The tracks gave him away.” | He looks down. |

### Taking Turing to México

Make the first trip a change of perspective. In Washington, Turing showed me the places he loves. Now it's my turn.

**Departure · ¡Vámonos!** An open suitcase. Turing nudges a ball into it.

> Turing's shown me his favorite spots in Washington. “My turn,” I told him. “I want to show you some of my favorite places in México.”
>
> He packed the essentials.

Use the existing red plane and clouds between pages. Tapping to skip the plane still lands on the arrival. With travel animations off, go straight from departure to arrival. Let players skip the whole story separately and reread it in the Journal.

**Arrival · Xochimilco, Ciudad de México.** The picture opens on a trajinera. A duck paddles past. Turing's head follows it.

> I pointed out the flowers on the boats. Turing pointed out a duck.
>
> We stayed until it swam out of sight.

**Later moments.** Give the other five stops their own first-visit lines. Keep the focus on what the two of them notice together.

| Place | Human |
| --- | --- |
| Coyoacán | “He waited for one of the bronze coyotes to blink. I didn't have the heart to tell him.” |
| San Ángel | “We walked under the jacarandas. He wore a purple petal on his ear for two blocks.” |
| Museo Nacional de Antropología | “I wanted to show him El Paraguas. He wanted to know where all that water went.” |
| Ajusco | “We came for a walk in the mountains. Turing found a flock that needed counting.” |
| La Marquesa | “I sat down to rest. He checked on every last sheep before he joined me.” |

On the next two tours that bring us to Xochimilco, use a single arrival line each. “He remembered exactly where we'd seen the duck.” Then “This time, I was the one who spotted it first.” When all 840 walks are complete, let the existing Journal close the loop with “Back home, I took off my shoes. Turing brought me his ball.”

## Small first-encounter popups

A single, compact card shows a familiar pixel sprite, a short title, a plain-language rule and one thumb-sized **Got it** button. Leave room for a short narrator line or picture bubble. Show exactly what to tap and what changes. Use the real goal sprite. Keep essential instructions visible until dismissed. On narrow screens shorten flavor text first. Show any additional new rules in the same card with **Next** and a page count. Independently track each rule explained, including ones covered together.

| Example | What the player reads | Visual |
| --- | --- | --- |
| First jump | “Tap Turing, then a highlighted square. He jumps two squares straight and one to the side. Reach the door in four moves or fewer.” | One little L diagram. No solution overlay on the board. |
| First Fetch | “Land on each ball to fetch it. Then jump to the basket.” | Ball arcs into the woven basket. |
| Green truck | “Green trucks move two squares. Avoid the striped landing. The square in between is safe.” | Show the truck and its striped destination. |
| First sheep | “Land on a sheep or right beside it to move it away. Guide one into each pen.” | A sheep takes one step toward a pen. |
| Wandering sheep | “This sheep moves even when you're far away. It turns around at obstacles.” | Same sheep sprite and heading as on the board. |
| Dash | “Land on the arrow to collect Dash. Tap Dash, then a highlighted square in the same row or column. It costs one move.” | Show the pickup and the corresponding tray button. |

Use the actual move limit and finish on that board in every example. The final allowed move can win. Keep the rule in text even when a small demonstration plays. Demonstrations are illustrations inside the card, never real moves. Tapping Turing still reveals the actual valid landings. Preserve the existing Snappy pace preference.

### Coverage to verify

Walk numbers below describe a straight playthrough of the shipped levels. They are examples for testing. Only the board contents and the player's experience determine what appears.

| First opportunity | Teaching point |
| --- | --- |
| 1, 3 | L jump, move budget and finish. Plants block landings, and Turing can jump over them. |
| 11, 14, 21, 22 | Fetch and basket. Multiple balls can be collected in any order. Red, yellow, blue rings automatically stack on the peg, then reach the flag. Combine objectives in either order while keeping the ring sequence. |
| 30, 33, 36, 40 | Land in every hoop. Matching tunnel ends cost one move. Slide along mud arrows in the same move. Distinguish two tunnel pairs. |
| 41, 43, 53, 55, 141 | Stripes and blue trucks, green trucks, dogs, diagonal scooters and tamale bikes each get their own introduction. Show travel distance, turning behavior and reserved destination. |
| 45, 51, 56, 75 | Dash, Diagonal, carrying several powers and Bark with rocks. Each pickup grants one use this walk. Using a power spends one move. |
| 71, 101 | Dig for bones and avoid the pits. Show all three ice states and remaining visits. You can leave a broken tile. |
| 81, 85, 88, 91 | Sheep and pens, wandering sheep, Bark scattering sheep, gates held open only by sheep on plates. Show the Bark traffic pause if that combination occurs. |
| 201, 202, 209, 221, 261 | Elevator, shared moves, restart and Board 2 preview. Finish all tasks before taking the elevator even on Fetch walks. Carry an unused power forward. Follow a trail sign outdoors. Plan for a change of grid size. |

## When to show it

- Check the live board before its first input, including the second board after travel or skip. Teach shared moves, carrying and changes in size on board one, while planning can still help. Previewing board two never consumes a lesson. Introduce a new use for a held power when the relevant situation first appears.
- Use the Field Guide's board knowledge and artwork. Split distinct behaviors even when the guide groups them. Keep one source for each rule. Retire the duplicative numbered first-turn tips. Keep useful live feedback and the **?** button for revisiting rules.
- Order new material by basic movement, objective, hazards, then powers. Combine closely related items such as sheep and pen. With several pages let players skip the remaining tips for this attempt. Only acknowledged pages stay dismissed across sessions. A retry of this attempt stays quiet. Unread tips remain available from **?** and may appear on a later walk.
- Campaign and Daily Walk share learned rules. Daily Walk never advances campaign narration. Editor, solver, automated replay and locked map previews cannot consume discoveries. The story follows the first actual campaign visit to a place. Place lines other than the México trip appear when starting a walk. Show the México story when traveling to a playable destination, even if the trip ends at its map. A visit through the map must not consume a walk lesson. Preserve the intended map or gameplay destination after the story.
- The first trip to México normally leads to Walk 121. Returning tours normally begin their Mexican chapters at 401 and 721. Use destination region and tour, including out-of-order play, rather than equality to those numbers. Only use the duck arrival in Xochimilco. If arriving elsewhere first, use that place's line and save the canal moment for Xochimilco. One departure per profile. Give each distinct tour of Xochimilco its scene in order of first visit, even if the player starts with the Grand tour. Record the ordered tour IDs so reopening a tour or replaying a Journal page never advances the duck story. A separate **Skip story** action files the relevant pages in the Journal and preserves any pending rule popups.
- Reuse the local profile's extra sections for stable lesson and story IDs. Save on acknowledgement, return cleanly after interruption, and keep cloud wins, levels, outfits and move counts untouched. Local dismissals stay device-specific.
- When upgrading an existing profile, credit completed campaign puzzles once, including indistinguishable older playtest wins. Derive familiar rules from the boards actually completed. A later win alone never marks all earlier lessons seen. Make past stories available in the Journal without forcing a catch-up sequence. Credit the departure if any Mexican walk was completed. For completed Xochimilco tours with no recorded order, reconstruct the scenes in campaign order. Ignore Daily scores for story history. Record completion of this migration even for empty profiles so new editor sessions never create tutorial history.

## Implementation boundaries and checks

Use the existing Godot player, modal input handling, Field Guide, Journal and travel flow. Freeze board input while a card is open and consume its closing tap, including Android Back and touch release. Back dismisses without taking a turn. Keep the current board, held powers and valid targets unchanged. Use keyboard focus, accessible text, at least 48-pixel touch targets in the existing UI scale, and static alternatives when motion is off. Respect the device safe area and fold. The builder can choose the detailed art, layout, code organization and animation timings.

Check all 840 walks, Daily variants and saved designs against the lesson list. Test a fresh start, Walk 12 before 11, Walk 85 before the ordinary sheep lesson via a test fixture, a power carried to board two, interrupted cards, an existing profile with gaps, and a cold restart. Test all three trips, skipping the flight, skipping the story, direct entry, visits in a different tour order, older playtest saves, and motion off. Inspect phone, tablet, unfolded and landscape renders. Replay solutions with popups acknowledged to confirm identical outcomes and no extra moves.

This covers story and teaching. Optional solution hints, puzzle changes, new rewards, voice recording and a release are separate decisions.
