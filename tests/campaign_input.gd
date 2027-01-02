extends SceneTree
## Replay every route with pointer events. The solver supplies destinations,
## but only the real board and power buttons may change the game state.
const Main := preload("res://game/main.gd")
const Rules := preload("res://core/rules.gd")
const Catalog := preload("res://core/catalog.gd")
const SCREEN := Vector2i(864,1873)
var shell := Main.new()
var app := Main.Player.new()
var folder := "user://campaign-input-%d"%Time.get_ticks_usec()
var failed := 0
var moves := 0
var uses := {"dash":0,"diagonal":0,"bark":0}
var powered_walks := 0
var multi := 0
var taps := 0

func _initialize() -> void:
	call_deferred("start")

func fail(reason: String) -> void:
	failed+=1
	if failed<=12:
		printerr("FAIL walk ",app.selected+1," turn ",app.board.run.turns," ",reason)

func draw_controls() -> void:
	app.queue_redraw()
	await process_frame
	await process_frame

func click(point: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position=point
	motion.global_position=point
	root.push_input(motion,true)
	for down in [true,false]:
		var e := InputEventMouseButton.new()
		e.position=point
		e.global_position=point
		e.button_index=MOUSE_BUTTON_LEFT
		e.pressed=down
		root.push_input(e,true)
	taps+=1

func tile(index: int) -> void:
	click(app.board.get_global_transform()*app.board.cell_center(index))

func press(id: String) -> bool:
	for hit: Dictionary in app.hits:
		if hit.id==id:
			click(app.get_global_transform()*hit.surface.get_center())
			return true
	return false

func acknowledge() -> void:
	while app.screen=="story":
		await draw_controls()
		if not press("story_next"):
			fail("No button to acknowledge the illustrated story or lesson")
			return
		await draw_controls()

func replay(index: int, route: Array) -> void:
	app.start_level(index)
	await acknowledge()
	var board := app.board
	var run := board.run
	var has_power := false
	var had_multiple := false
	if not run.powers().is_empty() or run.turns!=0 or route.is_empty():
		fail("Start state or missing route")
		return
	await draw_controls()
	for input: int in route:
		var turns := run.turns
		var held := run.powers()
		var previous_items := run.items.duplicate()
		var floor_id := run.state.x
		var kind := Rules.action_power(input)
		var target := input%Rules.USE
		if board.busy() or board.selected or board.powered or app.screen!="walk":
			fail("Not ready to start a new move")
			return
		tile(run.state.y)
		if not board.selected or run.turns!=turns:
			fail("Selecting Turing")
			return
		if not kind.is_empty():
			await draw_controls()
			if not press("power_"+kind) or board.active_power!=kind:
				fail("Cannot arm "+kind)
				return
			if run.turns!=turns or run.powers()!=held:
				fail("Arming spent a turn or charge")
				return
			has_power=true
			had_multiple=had_multiple or held.size()>1
			uses[kind]+=1
		if target not in board.highlights():
			fail("Missing highlighted target "+str(target))
			return
		tile(target)
		if not board.busy() or run.turns!=turns:
			fail("Input was rejected or debited before landing")
			return
		board.advance_time(2.0)
		if board.riding:
			await draw_controls()
			if not press("skip") or board.riding:
				fail("Could not skip the crossing")
				return
			await draw_controls()
		if app.screen=="story":
			await acknowledge()
		if run.turns!=turns+1:
			fail("Expected exactly one turn for "+str(input))
			return
		# Compute the expected charges from the pre-move board. Mud can
		# change the landing. The exit and next start never contain items.
		if not kind.is_empty():
			held.erase(kind)
		if kind!="bark" and run.state.x==floor_id:
			var item: String=previous_items.get(run.state.y,"")
			if item in Rules.Items.POWERS:
				held.append(item)
				held.sort()
		if run.powers()!=held:
			fail("Wrong charge count after action "+str(input))
			return
		moves+=1
	if not run.won() or app.screen!="won" or run.turns>app.limit:
		fail("Did not win inside the current budget")
	if has_power:
		powered_walks+=1
	if had_multiple:
		multi+=1

func start() -> void:
	root.size=SCREEN
	app.book=app.Designs.new(folder)
	app.profile_path=folder+"/profile.cfg"
	shell.player=app
	root.add_child(shell)
	shell.size=SCREEN
	app.audio.enabled=false
	app.set_process(false)
	app.board.set_process(false)
	shell.apply_layout(Rect2(0,146,864,1727),[])
	var book := app.book
	var earned: Array[String]=["home"]
	for i in book.originals.size():
		if app.route_index!=i or not app.walk_unlocked(i) or (i+app.FRONTIER<book.originals.size() and app.walk_unlocked(i+app.FRONTIER)):
			printerr("FAIL unexpected access before walk ",i+1)
			failed+=1
			break
		await replay(i,app.Solver.campaign_answer(i,book.originals[i]).route)
		var expected: String=app.Designs.MILESTONES.get(i+1,"")
		if not expected.is_empty():
			earned.append(expected)
		if app.reward!=expected or app.book.unlocked!=earned:
			fail("Unexpected bandana collection or reward")
		if (i+1)%100==0:
			print("Walk ",i+1," / ",failed," failures")
		if failed>=12:
			break
	if app.complete.size()!=840 or app.next_walk()!=-1:
		printerr("FAIL campaign did not end at the final walk")
		failed+=1
	print("Campaign: ",moves," turns, ",taps," taps, ",uses," on ",powered_walks," walks, ",multi," used a power while holding several.")
	var edited := 0
	for file in DirAccess.get_files_at("res://levels/edits"):
		if not file.begins_with("level_") or not file.ends_with(".json"):
			continue
		var i := file.trim_prefix("level_").trim_suffix(".json").to_int()-1
		if i<0 or i>=book.originals.size():
			continue
		var design := Catalog.decode(JSON.parse_string(FileAccess.get_file_as_string("res://levels/edits/"+file)))
		if design.is_empty():
			fail("Invalid checkpoint "+file)
			continue
		design.erase("_edited_at")
		book.levels[i]=design
		await replay(i,app.Solver.solve(design).route)
		edited+=1
	print("Also played ",edited," checkpoints. Total failures: ",failed)
	shell.queue_free()
	await process_frame
	for file in DirAccess.get_files_at(folder):
		DirAccess.remove_absolute(folder.path_join(file))
	DirAccess.remove_absolute(folder)
	quit(int(failed>0))
