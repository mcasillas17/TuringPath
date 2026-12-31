extends SceneTree

## Walk a known solution for every story puzzle and nine Daily Walks.
## Opening the guide must preserve the next move and match the live board.
const Walk := preload("res://journey/walk.gd")
const TEACHING := {
	1:"jump",11:"ball",21:"ring",30:"hoop",33:"tunnel_a",36:"mud",
	40:"tunnel_a",41:"blue",43:"green",45:"dash",51:"diagonal",53:"dog",
	55:"scooter",56:"inventory",69:"inventory",71:"dig",75:"bark",81:"sheep",
	85:"roam",88:"bark",91:"gate",101:"ice1",141:"bike",201:"lift",
	211:"dash",212:"diagonal",261:"sign",538:"inventory"
}
var app := Walk.new()
var checks := 0
var held := 0
var prompts := 0
var failures := 0

func check(ok: bool, message: String) -> void:
	if not ok:
		failures+=1
		if failures<12:
			printerr("FAIL ",app.course.title," ",message)

func verify(level: Dictionary, plan: Dictionary) -> void:
	app.course=level
	app.board.setup(level,plan.limit)
	var run := app.board.run
	for action: int in plan.route:
		var index := run.state.x
		var field: Dictionary=level.boards[index]
		var landing := "exit" if level.place=="home" else "flag"
		if not field.balls.is_empty():
			landing="basket"
		if index+1<level.boards.size():
			landing="lift" if level.place=="home" else "sign"
		app.board.floor_id=index
		app.board.selected=true
		var goals := app.goal_items()
		var cue := app.walk_cue()
		if cue=="Two, then one across" and app.day.is_empty():
			prompts+=1
			check(app.selected<2,"Routine prompt beyond intro")
		if run.rings_left()>0 and run.remaining()>0:
			check(goals[0].kind=="rings" and goals[1].kind=="balls","Show both independent goals")
		app.guide("lost" if checks%2==0 else "walk",level,index,run)
		var keys := app.tips.map(func(tip: Array) -> String: return tip[0])
		check(landing in keys.slice(0,3) and "jump" in keys and app.guide_page==0,"Missing exit or L lesson")
		for kind: String in run.powers():
			held+=1
			check(kind in keys.slice(0,3),"Missing held power")
		check(run.play_action(action),"Guide changed the state")
		checks+=1
	check(run.won(),"Solution no longer finishes the board")

func _initialize() -> void:
	app.book=Walk.Designs.new("user://guide-check-%d"%Time.get_ticks_usec())
	var levels := app.book.originals
	for walk: int in TEACHING:
		app.course=levels[walk-1]
		for context: String in ["walk","lost"]:
			app.guide(context,app.course,0,Walk.Rules.new(app.course,20))
			check(app.tips[0][0]==TEACHING[walk] and app.guide_place==app.course.place,"Incorrect first lesson")
	for i in levels.size():
		app.selected=i
		verify(levels[i],Walk.Solver.campaign_answer(i,levels[i]))
	for i in range(1,10):
		app.day="2026-12-0%d"%i
		var daily := Walk.Daily.generate(app.day)
		verify(daily,Walk.Solver.solve(daily))
	app.record_memory("park",22,"home")
	app.record_memory("park",11,"park")
	check(app.profile.get_value("memories","park")=={"walk":22,"style":"home"},"First visit was overwritten")
	print("Guide checked ",checks," positions, ",held," held powers, ",prompts," story landing prompts, ",failures," failures")
	app.audio.free()
	app.board.free()
	app.free()
	quit(int(failures>0))
