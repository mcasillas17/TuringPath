extends SceneTree
const Workbench := preload("res://game/workbench.gd")
const Designs := preload("res://core/designs.gd")
var folder := "user://progress-test-%d" % Time.get_ticks_usec()
var failures := 0

func _initialize() -> void:
	call_deferred("exercise")

func check(ok: bool, why: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL  ",why)

func launch() -> Workbench:
	var app := Workbench.new()
	app.book = Designs.new(folder)
	app.size = Vector2(390,844)
	root.add_child(app)
	app.board.set_process(false)
	return app

func finish(app: Workbench, index: int) -> void:
	app.choose(index)
	app.restart()
	for cell: int in app.book.answer.route:
		app.board.tap(app.board.run.state.y)
		app.board.tap(cell)
		app.board.advance_time(1.0)
	check(app.board.run.won(),"Win level %d" % (index+1))

func exercise() -> void:
	var app := launch()
	var other := launch()
	app.choose(3)
	app.replay()
	for tick in 80:
		app.board.advance_time(0.5)
	check(app.board.run.won(),"Solver reaches the exit")
	finish(app,0)
	finish(app,10)
	finish(other,1)
	app.queue_free()
	other.queue_free()
	app = launch()
	check(app.done.has(0) and app.done.has(1) and app.done.has(10),"Restore manual wins from both windows")
	check(not app.done.has(3),"No credit for replay")
	app.choose(10)
	app.edit()
	app.rename_puzzle("Find it, Turing")
	app.toggle_room()
	check(app.done.has(10),"Rename and scenery preserve a win")
	app.adjust(1)
	check(not app.done.has(10),"A different move limit still needs a test")
	finish(app,10)
	app.queue_free()
	app = launch()
	check(app.done.has(10) and app.book.dirty(),"Wins on a draft survive a restart")
	app.edit()
	app.revert()
	check(app.done.has(10) and not app.book.dirty(),"Reverting restores the old layout’s win")
	app.book.active().boards[0].blocked.reverse()
	app.refresh()
	check(app.done.has(10),"Reordering equal obstacles has no gameplay effect")
	app.choose(app.book.levels.size())
	var custom := app.book.current
	app.save()
	finish(app,custom)
	app.queue_free()
	app = launch()
	check(app.done.has(custom) and app.done.size()==4,"Custom puzzle counted once without crediting other layouts")
	app.queue_free()
	await process_frame
	for file in DirAccess.get_files_at(folder):
		DirAccess.remove_absolute(folder.path_join(file))
	DirAccess.remove_absolute(folder)
	print("Completion checks, ",failures," failures")
	quit(int(failures>0))
