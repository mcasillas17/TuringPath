extends SceneTree

const Designs := preload("res://core/designs.gd")
const Workbench := preload("res://game/workbench.gd")
const Bandana := preload("res://game/bandana.gd")
const Rules := preload("res://core/rules.gd")
var folder := "user://wardrobe-test-%d" % Time.get_ticks_usec()
var failures := 0

func _initialize() -> void:
	call_deferred("exercise")

func check(ok: bool, why: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL  ",why)

func open_game() -> Workbench:
	var app := Workbench.new()
	app.book = Designs.new(folder)
	app.size = Vector2(390,844)
	root.add_child(app)
	app.board.set_process(false)
	return app

func win(app: Workbench, number: int) -> void:
	app.choose(number-1)
	app.restart()
	for target: int in app.book.answer.route:
		app.board.tap(app.board.run.state.y)
		if target>=Rules.USE:
			app.board.toggle_power(Rules.action_power(target))
		app.board.tap(target%Rules.USE)
		app.board.advance_time(3.0)
		if app.board.riding:
			app.board.skip_ride()
	check(app.board.run.won(),"Manual win on level %d" % number)

func exercise() -> void:
	var app := open_game()
	if app.book.get("unlocked") == null:
		check(false,"A new player starts with a wardrobe")
		app.queue_free()
		quit(1)
		return
	check(app.book.unlocked == ["home"],"Only the heart is initially unlocked")
	app.choose(10)
	check(app.board.outfit == "home","Jumping straight to Fetch does not unlock the ball")
	app.wear("snow")
	check(app.board.outfit == "home","A locked choice cannot be equipped in Play")
	app.edit()
	check(app.board.outfit == "park","Editor shows the theme automatically")
	app.wear("snow")
	check(app.board.outfit == "snow" and not app.book.dirty(),"Preview a locked style without editing a puzzle")
	app.restart()
	check(app.board.outfit == "home","Preview stays in the editor")
	for milestone in [10,40]:
		app.choose(milestone-1)
		app.replay()
		for tick in 100:
			app.board.advance_time(0.5)
		check(app.board.run.won() and app.book.unlocked == ["home"],"Solver cannot earn a reward")
	win(app,40)
	check(app.book.unlocked==["home"] and app.reward.is_empty(),"An out-of-order win cannot release Evergreen")
	for number in range(1,10):
		win(app,number)
	check(app.book.unlocked == ["home"],"No early unlock")
	win(app,10)
	app.update_view()
	check(app.reward == "park" and app.book.unlocked == ["home","park"],"Reward survives a redraw")
	check(app.book.is_optimal(9),"Optimal solve earns a Gold Paw")
	win(app,10)
	check(app.reward.is_empty(),"Repeat wins do not re-award the same style")
	app.choose(10)
	check(app.board.outfit == "park","Automatic outfit follows the walk after unlock")
	app.board.tap(app.board.run.state.y)
	app.board.tap(app.book.answer.route[0])
	app.board.advance_time(1.0)
	app.board.tap(app.board.run.state.y)
	var before := app.board.run.state
	app.wear("home")
	check(app.board.outfit == "home" and app.board.selected and app.board.run.turns == 1 and app.board.run.state == before,"Changing outfits preserves the puzzle and selection")
	app.queue_free()
	app = open_game()
	check(app.board.outfit == "home" and app.book.favorite == "home" and app.book.unlocked.has("park") and app.book.is_optimal(9),"Favorite, unlocks, and Gold Paw survive a new launch")
	for number in range(11,39):
		app.book.current = number - 1
		app.book.record_completion()
	win(app,39)
	check(app.reward == "redmond" and app.board.outfit == "home","Unlocking Evergreen keeps the chosen outfit")
	win(app,40)
	check(app.reward.is_empty(),"The old milestone win cannot grant the reward twice")
	app.wear("redmond")
	app.choose(0)
	check(app.board.outfit == "redmond" and not app.book.dirty(),"Evergreen can be worn at home")
	var other := Designs.new(folder)
	check(other.favorite == "redmond" and other.unlocked.size() == 3,"Both unlocks and Evergreen persist")
	app.wear("auto")
	check(app.board.outfit == "home","Return to matching each location")
	check(Designs.BANDANAS.size()==Designs.Catalog.PLACES.size(),"Every place has a bandana")
	var motifs := {}
	for style: String in Designs.BANDANAS:
		check(Designs.Catalog.PLACES.has(style) and app.wardrobe.TINTS.has(style),"Wardrobe tint for "+style)
		if style=="snow":
			continue
		check(Bandana.FABRIC.has(style) and Bandana.PRINTS.has(style),"Fabric and print for "+style)
		for row: String in Bandana.PRINTS[style]:
			check(row.length()==7,"Seven stitches in "+style)
			for stitch: String in row:
				check(stitch==" " or Bandana.INK.has(stitch),"Known embroidery color for "+style)
		check(not motifs.has(Bandana.PRINTS[style]),"Distinct motif for "+style)
		motifs[Bandana.PRINTS[style]] = true
	app.edit()
	app.toggle_wardrobe()
	app.wardrobe.change_page(3,app.book,true,"")
	app.wear("orcas")
	check(app.wardrobe.page==3 and app.board.outfit=="orcas" and "orcas" not in app.book.unlocked,"Preview the final locked print")
	app.toggle_wardrobe()
	var through := 40
	for number: int in Designs.MILESTONES:
		if number<=40 or number>app.book.originals.size():
			continue
		# Seed earlier wins, then play the real milestone through the board.
		for index in range(through,number-1):
			app.book.current=index
			app.book.record_completion()
		through=number
		win(app,number)
		check(app.reward==Designs.MILESTONES[number],"Unlock the style at level %d" % number)
	var collection := Designs.new(folder)
	check(collection.unlocked.size()==Designs.BANDANAS.size(),"All earned prints survive a restart")
	for place: String in Designs.Catalog.PLACES:
		collection.active().place = place
		check(collection.outfit(false)==place,"Unlocked print matches "+place)
	var path := folder.path_join("wardrobe.json")
	for bad: String in ['{"favorite":"snow","unlocked":["bogus",7]}','{"favorite":"unknown","unlocked":false}','{broken']:
		var previous_favorite := Designs.new(folder).favorite
		var file := FileAccess.open(path,FileAccess.WRITE)
		file.store_string(bad)
		file.close()
		check(Designs.new(folder).favorite == previous_favorite, "A stale legacy preference cannot override v2")
		# Exercise first-launch migration from each old wardrobe independently.
		DirAccess.remove_absolute(folder.path_join("profile_v2.json"))
		var restored := Designs.new(folder)
		var expected := "snow" if bad.contains('"favorite":"snow"') else "auto"
		check(restored.favorite==expected and restored.unlocked==collection.unlocked,"Restore only valid preferences without dropping earned rewards")
	app.queue_free()
	await process_frame
	for file in DirAccess.get_files_at(folder):
		DirAccess.remove_absolute(folder.path_join(file))
	DirAccess.remove_absolute(folder)
	print("Wardrobe checks, ",failures," failures")
	quit(int(failures>0))
