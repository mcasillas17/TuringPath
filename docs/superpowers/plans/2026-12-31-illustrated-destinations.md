# Illustrated destinations implementation plan

> **For agentic workers:** Use superpowers:executing-plans in order. Steps use checkboxes.

**Goal** Explore 16 destinations through landscapes and stamp pages.
**Architecture** Keep the campaign and the existing travel state. Group walk IDs into landmarks and render independent map, dog, clouds, and stamp layers.
**Tech Stack** Godot 4.7, typed GDScript and PNG.
**Spec** [Illustrated destinations](../specs/2026-12-31-illustrated-destinations.md)

## Global Constraints
- Preserve 840 IDs, 48 visits, player files, direct lookup and travel.
- Respect safe areas, motion preferences and the crease on folding displays.

## Review Focus
- Missing or duplicated stamps on long visits.
- A pinch that accidentally opens a puzzle or changes destination.
- Later visits obscuring the old landmarks.
- A detour replacing the Continue point.
- Controls hidden by the journal on a short screen.

### Task 1: Landmark catalog
- [x] In tests/landmarks.gd check all indices exactly once, all three Marymoor sections and 16 places. Run godot --headless --script res://tests/landmarks.gd and see missing catalog.
- [x] Implement journey/landmarks.gd with sections(chapters: Array[Dictionary], place: String) returning ordered ranges and anchors. Rerun for zero failures and commit.

### Task 2: Illustrated travel and journal
- [x] In tests/trail.gd, tests/player.gd and tests/menus.gd replace chain assertions with landmark, pan, zoom, tap, detour, reveal, and safe bounds checks. Run godot --script res://tests/trail.gd to confirm the old map fails.
- [x] Add art/worlds textures, render the scene and book in journey/trail.gd with helper scripts, integrate journey/player.gd, journey/atlas.gd and journey/walk.gd. Preserve existing travel and direct number selection. Test every size, inspect actual renders and commit.
- [x] Run all README suites, verify the signed Android playtest locally and document interactions and checks.
