extends SceneTree

## End-to-end verification of Turing Path's Godot 4.7 architecture upgrades:
## Phase 1 (InputMap, AudioBusLayout, traffic cache, bounded PlaceBackdrop LRU),
## Phase 2 (ContentRegistry .tres, CampaignCatalog, SaveRepository migration &
##          CRDT merge, Autoload services, GL Compatibility shaders),
## Phase 3 (Theme .tres, persistent Workbench off wipe(), 5-layer BoardView,
##          AppShell/ScreenRouter/MapStage w/ Curve2D/Line2D/Camera2D/Tween
##          custom_step, UiTestDriver, and native AccessKit AccessibilityOverlay).

var failures := 0
var checks := 0
var temp_folder := "user://arch-test-%d" % Time.get_ticks_usec()

func _initialize() -> void:
	call_deferred("run_all")

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL  ", label)

func _cleanup_dir(path: String) -> void:
	if not DirAccess.dir_exists_absolute(path):
		return
	for file_name: String in DirAccess.get_files_at(path):
		DirAccess.remove_absolute(path.path_join(file_name))
	DirAccess.remove_absolute(path)

func run_all() -> void:
	DirAccess.make_dir_recursive_absolute(temp_folder)
	await test_phase1()
	await test_phase2()
	await test_phase3()
	PlaceBackdrop.clear_cache()
	_cleanup_dir(temp_folder)
	print("Architecture suite: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)

func test_phase1() -> void:
	# 1. InputMap actions
	for action_name: String in ["ui_back", "nav_prev", "nav_next", "nav_up", "nav_down", "editor_save"]:
		check(InputMap.has_action(action_name), "InputMap defines action " + action_name)

	# 2. PlaceBackdrop bounded LRU sheet cache
	PlaceBackdrop.clear_cache()
	var probe_ctrl := Control.new()
	probe_ctrl.size = Vector2(200, 300)
	root.add_child(probe_ctrl)
	for place_id: String in PuzzleCatalog.PLACES:
		var path := PlaceBackdrop.atlas_path_for(place_id)
		if not path.is_empty():
			var idx := PlaceBackdrop.ORDER.find(place_id) >> 2
			PlaceBackdrop._touch_atlas(idx)
	check(PlaceBackdrop.cached_sheet_count() <= PlaceBackdrop.MAX_CACHED_SHEETS, "PlaceBackdrop LRU cache stays bounded (%d <= %d)" % [PlaceBackdrop.cached_sheet_count(), PlaceBackdrop.MAX_CACHED_SHEETS])
	PlaceBackdrop.clear_cache()
	probe_ctrl.queue_free()

	# 3. World arrow-key panning via InputMap
	var app := JourneyPlayer.new()
	app.book = PuzzleDesigns.new(temp_folder.path_join("p1"), true)
	app.profile_path = temp_folder.path_join("p1_trail.cfg")
	root.add_child(app)
	app.size = Vector2(432, 844)
	app.audio.enabled = false
	app.board.set_process(false)
	await process_frame
	app.goto("world")
	var stage := app.get_node_or_null("MapStage") as MapStage
	check(stage != null and stage.is_visible_in_tree() and stage.map_sprite.texture.resource_path.ends_with("area-redmond.png") and not stage.camera.enabled, "The world mounts a MapStage without taking over the HUD camera")
	app.world_at = Vector2(0.5, 0.5)
	var offset := Vector2(42, -32)
	var anchor := app.world_at + offset / app.world_size()
	app.zoom_world(2.0, app.world_field().get_center() + offset)
	check(anchor.is_equal_approx(app.world_at + offset / app.world_size()), "Zoom keeps the point under the pointer fixed")
	var directions := {KEY_DOWN:Vector2.DOWN, KEY_UP:Vector2.UP, KEY_RIGHT:Vector2.RIGHT, KEY_LEFT:Vector2.LEFT}
	for key: int in directions:
		var before := app.world_at
		await press_arrow(key)
		var delta := app.world_at - before
		check(delta.dot(directions[key]) > 0 and app.area_id() == 0 and app.world_zoom == 2.0, "Zoomed arrow %d pans without turning a page" % key)
	app.find_turing()
	await press_arrow(KEY_RIGHT)
	check(app.area_id() == 1, "Right browses the next chart at minimum zoom")
	await press_arrow(KEY_LEFT)
	check(app.area_id() == 0, "Left browses the previous chart at minimum zoom")
	app.closet()
	app.toggle_wardrobe_grid()
	check(stage != null and not stage.visible and stage.map_sprite.texture == null, "Leaving the world releases its painting")
	for height: int in [418, 555, 934]:
		app.size = Vector2(432, height)
		app.queue_redraw()
		await process_frame
		await process_frame
		check_wardrobe_grid(app)
	app.queue_free()
	await process_frame
	_cleanup_dir(temp_folder.path_join("p1"))

func press_arrow(key: int) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.pressed = true
	root.push_input(event, true)
	await process_frame

func check_wardrobe_grid(app: JourneyPlayer) -> void:
	var labels := app.Designs.BANDANAS.values()
	var found := 0
	for hit: Dictionary in app.hits:
		if not hit.id.begins_with("grid_"):
			continue
		found += 1
		var cell: Rect2 = hit.surface
		var label: String = labels[int(hit.id.trim_prefix("grid_"))]
		var layout := app.wardrobe_cell_layout(cell, label)
		check(" ".join(layout.lines) == label and layout.lines.size() <= 2, "Full bandana name " + label)
		for row in layout.lines.size():
			var line: Rect2 = layout.labels[row]
			var text_size := app.SANS_BOLD.get_string_size(layout.lines[row], HORIZONTAL_ALIGNMENT_LEFT, -1, app.GRID_FONT_SIZE)
			var glyphs := app.centered(line.get_center(), text_size)
			check(cell.encloses(glyphs) and not glyphs.intersects(layout.icon) and not glyphs.intersects(layout.badge), "Bandana lettering clears icon and print for " + label)
	check(found == labels.size(), "Every bandana is present on the wardrobe grid")

func test_phase2() -> void:
	# 1. Validated ContentRegistry .tres
	var reg := load("res://data/content_registry.tres") as ContentRegistry
	check(reg != null, "Load res://data/content_registry.tres")
	if reg != null:
		var errs := reg.validate()
		check(errs.is_empty(), "ContentRegistry.validate() clean: %s" % [errs])
		check(reg.places.size() == 16 and reg.bandanas.size() == 16 and reg.landmarks.size() == 87 and reg.areas.size() == 7, "ContentRegistry counts match full campaign")
		var redmond_area := reg.area(0)
		var curve := redmond_area.curve_for("home", "park")
		check(curve is Curve2D and curve.get_baked_length() > 500.0, "AreaMapData stores native Curve2D road")

	# 2. Read-only CampaignCatalog sharing in player mode (no 2x deep-copy of 840 levels)
	var player_designs := PuzzleDesigns.new(temp_folder.path_join("ro"), true)
	check(player_designs.levels.size() == 840 and is_same(player_designs.levels[0], player_designs.originals[0]), "Player mode shares CampaignCatalog originals without deep copy")
	_cleanup_dir(temp_folder.path_join("ro"))

	# 3. SaveRepository lossless migration from legacy trail.cfg + progress.json + wardrobe.json + CRDT merge
	var mig_dir := temp_folder.path_join("migrate")
	DirAccess.make_dir_recursive_absolute(mig_dir)
	var legacy_prog := FileAccess.open(mig_dir.path_join("progress.json"), FileAccess.WRITE)
	legacy_prog.store_string(JSON.stringify({"completed": ["1:abc", "2:def"]}))
	legacy_prog.close()
	var legacy_ward := FileAccess.open(mig_dir.path_join("wardrobe.json"), FileAccess.WRITE)
	legacy_ward.store_string(JSON.stringify({"unlocked": ["home", "orcas"], "favorite": "park"}))
	legacy_ward.close()
	var cfg := ConfigFile.new()
	cfg.set_value("walk", "last", 5)
	cfg.set_value("walk", "next", 2)
	cfg.set_value("walk", "playing", true)
	cfg.set_value("player", "name", "Miguel")
	cfg.set_value("player", "portrait", "park")
	cfg.set_value("player", "avatar", 1)
	cfg.set_value("discoveries", "park", 2)
	cfg.set_value("memories", "home", {"walk": 1, "style": "home"})
	cfg.set_value("daily", "2026-12-31", 7)
	cfg.set_value("stats", "balls", 14)
	cfg.set_value("audio", "effects", false)
	cfg.set_value("motion", "ambient", false)
	cfg.save(mig_dir.path_join("trail.cfg"))

	var repo := SaveRepository.new(mig_dir)
	var migrated := repo.load_or_migrate(mig_dir, mig_dir.path_join("trail.cfg"))
	check(migrated and FileAccess.file_exists(mig_dir.path_join("profile_v2.json")), "SaveRepository migrates legacy files into profile_v2.json")
	check(repo.has_win("1:abc") and repo.has_win("2:def"), "Migrated completed layout hashes")
	check(repo.profile_data.favorite_bandana == "park" and repo.profile_data.name == "Miguel", "Migrated profile identity & favorite bandana")
	check(int(repo.daily_records["2026-12-31"].best_moves) == 7 and int(repo.daily_records["2026-12-31"].rules_version) == SaveRepository.RULES_VERSION, "Migrated daily record with rules_version")
	check(int(repo.discoveries["park"]) == 2 and int(repo.stats["balls"]) == 14 and not bool(repo.local_data["sound"]), "Migrated discoveries, stats, and settings")

	# Reload from profile_v2.json & test permanent daily snapshot + CRDT merge
	var reloaded := SaveRepository.new(mig_dir)
	check(reloaded.load_or_migrate(mig_dir, mig_dir.path_join("trail.cfg")), "Reload profile_v2.json cleanly")
	var daily_course := DailyPuzzle.generate("2026-12-31")
	reloaded.record_daily("2026-12-31", 6, daily_course, 10)
	check(int(reloaded.daily_records["2026-12-31"].best_moves) == 6 and reloaded.daily_records["2026-12-31"].has("board"), "Daily Walk stores lower best_moves and permanent board snapshot")
	reloaded.merge_remote({
		"schema_version": 2,
		"updated_at_utc": 9999999999,
		"completed_layouts": {"3:ghi": 100, "1:abc": 50},
		"daily_records": {"2026-12-31": {"best_moves": 5, "puzzle_id": "daily:2026-12-31", "rules_version": 1}},
		"discoveries": {"park": 1, "seattle": 2},
		"memories": {"home": {"walk": 99, "style": "snow"}, "park": {"walk": 11, "style": "park"}},
		"stats": {"balls": 20, "dig": 4},
		"profile": {"name": "Synced", "portrait": "park", "avatar": 1, "favorite_bandana": "park", "updated_at_utc": 9999999999}
	})
	check(reloaded.has_win("3:ghi") and int(reloaded.completed_layouts["1:abc"]) == 50, "CRDT merge unions wins and keeps earliest timestamp")
	check(int(reloaded.daily_records["2026-12-31"].best_moves) == 5, "CRDT merge retains lowest daily move count")
	check(int(reloaded.discoveries["park"]) == 2 and int(reloaded.discoveries["seattle"]) == 2, "CRDT merge takes max discovery visit")
	check(int(reloaded.memories["home"].walk) == 1 and int(reloaded.memories["park"].walk) == 11, "CRDT merge preserves original first-visit memory")
	check(reloaded.profile_data.name == "Synced", "CRDT merge applies LWW profile identity")
	_cleanup_dir(mig_dir)

	# 4. Autoload service classes instantiate with test isolation
	var cat_svc: Node = load("res://services/app_catalog.gd").new()
	check(cat_svc.call("place", "park") is PlaceData, "AppCatalog service resolves PlaceData")
	check(cat_svc.call("place_name", "park") == reg.place("park").display_name, "Walk labels use the catalog display name")
	cat_svc.free()
	var save_svc: Node = load("res://services/save_store_service.gd").new()
	var iso_repo: SaveRepository = save_svc.call("use_isolated", temp_folder.path_join("iso"))
	check(iso_repo != null, "SaveStore supports isolated test folder")
	save_svc.free()
	_cleanup_dir(temp_folder.path_join("iso"))
	var settings_svc: Node = load("res://services/settings_store.gd").new()
	var emitted := []
	settings_svc.connect("setting_changed", func(k: String, v: Variant) -> void: emitted.append([k, v]))
	settings_svc.set("ambient_motion", false)
	check(emitted.size() == 1 and emitted[0][0] == "ambient", "SettingsStore emits reactive setting_changed")
	settings_svc.free()
	var platform_svc: Node = load("res://services/platform_bridge.gd").new()
	var safe_info: Dictionary = platform_svc.call("display_safe_frame", Vector2(432, 844))
	check(safe_info.frame == Rect2(0, 0, 432, 844), "PlatformBridge computes safe display frame")
	platform_svc.free()

	# 5. GL Compatibility shaders + Bandana shader material & cloth mask
	var bandana_shader := load("res://shaders/bandana_recolor.gdshader") as Shader
	var water_shader := load("res://shaders/water_ripple.gdshader") as Shader
	check(bandana_shader != null and water_shader != null, "GL Compatibility bandana & water shaders load cleanly")
	var mat := BandanaRenderer.create_shader_material("park")
	check(mat.shader == bandana_shader and mat.get_shader_parameter("motif_tex") != null, "BandanaRenderer builds ShaderMaterial with motif texture")
	var idle_tex := load("res://art/turing-idle.png") as Texture2D
	var mask_info := BandanaRenderer.cloth_mask(idle_tex, Rect2(TuringIllustration.SEATED))
	check(mask_info.has("texture") and mask_info.texture is Texture2D, "BandanaRenderer builds cloth zone mask texture")

func test_phase3() -> void:
	# 1. Shared Theme .tres
	var ui_theme := load("res://theme/turing_theme.tres") as Theme
	check(ui_theme != null and ui_theme.get_type_variation_base(&"PrimaryButton") == &"Button", "Shared turing_theme.tres loads with PrimaryButton variation")
	check(ui_theme.get_type_variation_base(&"WoodSign") == &"PanelContainer", "Shared turing_theme.tres defines WoodSign variation")

	# 2. Persistent Workbench off wipe()
	var wb_dir := temp_folder.path_join("wb")
	var wb := PuzzleWorkbench.new()
	wb.book = PuzzleDesigns.new(wb_dir)
	wb.size = Vector2(1060, 780)
	root.add_child(wb)
	await process_frame
	wb.edit()
	var field_before := wb._title_field
	check(field_before is LineEdit, "Workbench creates persistent title LineEdit")
	wb.adjust(1)
	wb.set_brush("Ball")
	wb.update_view()
	check(wb._title_field == field_before, "Workbench preserves LineEdit instance across updates")
	check(wb._wipe_count == 0, "Workbench never calls wipe() during updates")
	wb.queue_free()
	await process_frame
	_cleanup_dir(wb_dir)

	# 3. Layered BoardView .tscn + traffic cache + GridLayer skip on idle plant sway
	var board_scene := load("res://game/board_view.tscn") as PackedScene
	check(board_scene != null, "Load res://game/board_view.tscn")
	var board := board_scene.instantiate() as PuzzleBoard
	root.add_child(board)
	board.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	board.size = Vector2(420, 420)
	board.set_process(false)
	var truck_level := {
		"title": "Traffic cache test", "place": "park", "size": 5, "extra": 3,
		"boards": [{"start": 20, "goal": 4, "balls": [], "blocked": [6, 8], "items": {11: "blue_e"}}]
	}
	board.setup(truck_level, 8)
	await process_frame
	await process_frame
	check(board.grid_layer is BoardGridLayer and board.actors_layer is BoardActorsLayer and board.highlight_layer is BoardHighlightLayer and board.vfx_layer is BoardVfxLayer and board.crossing_stage is BoardCrossingStage, "BoardView wires all 5 dedicated layer nodes")
	var traffic_calls_before: int = board._traffic_recompute_count
	var grid_draws_before: int = board.grid_layer.redraw_count
	for _i in 6:
		board.advance_time(1.0 / 12.0)
		await process_frame
	check(board._traffic_recompute_count == traffic_calls_before, "Items.traffic() cached across idle redraws")
	check(board.grid_layer.redraw_count == grid_draws_before, "GridLayer skips redraws during idle plant sway")
	board.queue_free()
	await process_frame

	# 4. AppShell + ScreenRouter (Tween.custom_step) + SettingsScreen + ConfirmDialog + UiTestDriver
	var shell_scene := load("res://ui/app_shell.tscn") as PackedScene
	var shell := shell_scene.instantiate() as AppShell
	root.add_child(shell)
	shell.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	shell.size = Vector2(432, 844)
	await process_frame
	shell.apply_safe_layout(Rect2(0, 0, 844, 432), [], false)
	check(shell.split.is_spread and shell.split.secondary_pane.visible, "AdaptiveSplitContainer activates dual pane in landscape")
	var settings_scr := shell.router.goto("settings", true) as SettingsScreen
	check(settings_scr != null and shell.router.active_screen_id() == "settings", "ScreenRouter mounts SettingsScreen")
	check(settings_scr.modulate.a < 0.5, "ScreenRouter starts entrance Tween from alpha 0")
	shell.router.step_transition(0.25)
	check(is_equal_approx(settings_scr.modulate.a, 1.0), "ScreenRouter advances entrance Tween deterministically via custom_step")
	var a11y_issues := UiTestDriver.check_accessible_controls(settings_scr)
	check(a11y_issues.is_empty(), "SettingsScreen has zero unlabeled visible BaseButtons: %s" % [a11y_issues])
	var toggled_key := [""]
	settings_scr.setting_toggled.connect(func(k: String, _v: bool) -> void: toggled_key[0] = k)
	var closed := [false]
	settings_scr.closed.connect(func() -> void: closed[0] = true)
	check(UiTestDriver.press(self, settings_scr, "done") and closed[0], "UiTestDriver presses themed Control by ui_id")
	var modal := shell.router.push_modal("confirm", true) as ConfirmDialogScreen
	modal.configure("Leave?", "Attempt will reset.")
	shell.router.step_transition(0.25)
	check(shell.router.modal_count() == 1 and UiTestDriver.check_accessible_controls(modal).is_empty(), "ConfirmDialogScreen mounts as accessible modal")
	shell.router.pop_modal()
	check(shell.router.modal_count() == 0, "ScreenRouter pops modal cleanly")
	shell.queue_free()
	await process_frame

	# 5. Unified MapStage (Camera2D + Path2D/Curve2D + Line2D + Tween.custom_step) + Curve2D TrailStroll
	var stage_scene := load("res://ui/map_stage.tscn") as PackedScene
	var stage := stage_scene.instantiate() as MapStage
	root.add_child(stage)
	await process_frame
	var reg := load("res://data/content_registry.tres") as ContentRegistry
	stage.load_area_road(reg.area(0), "home", "park", true)
	check(stage.route_path.curve.point_count >= 10 and stage.road_fill.points.size() >= 10, "MapStage builds Path2D Curve2D and GPU Line2D road")
	stage.focus_on(Vector2(619, 1234), 1.8, 0.4)
	stage.step(0.45)
	check(stage.camera.position.distance_to(Vector2(619, 1234)) < 1.0 and is_equal_approx(stage.camera.zoom.x, 1.8), "MapStage Camera2D focus advances deterministically via Tween.custom_step")
	stage.start_stroll(1.0, false)
	stage.step(0.5)
	check(stage.follower.progress_ratio > 0.35 and stage.follower.progress_ratio < 0.65, "MapStage PathFollow2D advances along Curve2D")
	stage.step(0.6)
	check(is_equal_approx(stage.follower.progress_ratio, 1.0), "MapStage PathFollow2D completes stroll deterministically")
	stage.queue_free()
	await process_frame

	var stroll := TrailStroll.new(Vector2(1024, 1536))
	stroll.append(Vector2(100, 100))
	stroll.append(Vector2(300, 100))
	stroll.append(Vector2(300, 300))
	stroll.start(false, true)
	check(is_equal_approx(stroll.length, 400.0) and stroll.sample(200.0).distance_to(Vector2(300, 100)) < 1.0, "TrailStroll uses native Curve2D arc-length sampling")

	# 6. Native AccessKit AccessibilityOverlay across JourneyPlayer screens
	var player := JourneyPlayer.new()
	player.book = PuzzleDesigns.new(temp_folder.path_join("a11y"), true)
	player.profile_path = temp_folder.path_join("a11y_trail.cfg")
	root.add_child(player)
	player.size = Vector2(432, 844)
	player.audio.enabled = false
	player.board.set_process(false)
	for scr: String in ["title", "settings", "world", "map"]:
		player.goto(scr)
		player.queue_redraw()
		await process_frame
		await process_frame
		check(player.a11y_overlay.active_count() == player.hits.size() and player.a11y_overlay.active_count() > 0, "AccessibilityOverlay mirrors %d native AccessKit controls on %s" % [player.a11y_overlay.active_count(), scr])
		var issues := UiTestDriver.check_accessible_controls(player.a11y_overlay)
		check(issues.is_empty(), "All AccessibilityOverlay controls labeled on %s: %s" % [scr, issues])
	player.queue_free()
	await process_frame
	_cleanup_dir(temp_folder.path_join("a11y"))
