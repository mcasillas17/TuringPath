extends SceneTree

const Board := preload("res://game/board.gd")
const Rules := preload("res://core/rules.gd")
var surface := SubViewport.new()
var board := Board.new()
var failures := 0

func _initialize() -> void:
	call_deferred("test")

func check(ok: bool, why: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL  ",why)

func capture() -> Image:
	board.redraw_layers(true, true)
	board.queue_redraw()
	await RenderingServer.frame_post_draw
	return surface.get_texture().get_image()

func cell(image: Image, tile: int) -> Image:
	return image.get_region(Rect2i(Vector2i(board.cell_center(tile))-Vector2i(48,48),Vector2i(96,96)))

func check_ground() -> void:
	# Render the same two destinations on every surface. Tapping Turing must
	# replace the decorative material and leave the ice underneath its tint.
	var level := {"size":4,"place":"home","extra":1,
		"boards":[{"start":12,"goal":3,"balls":[],"blocked":[],"items":{10:"ice2"}}]}
	var plain_target := PackedByteArray()
	var ice_target := PackedByteArray()
	for place in ["redmond", "home", "park", "xochimilco"]:
		level.place = place
		board.setup(level, 8)
		var rest := await capture()
		var ground := cell(rest, 5).get_data()
		if place != "redmond":
			# Both strip orientations must be textured. A transposed destination
			# with the width and height already swapped leaves the sides blank.
			var corner := Vector2i(board.grid().position)
			for axis in [Vector2i.RIGHT, Vector2i.DOWN]:
				var shades := {}
				var origin := corner - Vector2i(axis.y, axis.x) * 6
				for step in int(board.grid().size.x):
					shades[rest.get_pixelv(origin + axis * step)] = true
				check(shades.size() > 1, "Painted frame along %s in %s" % [axis, place])
			check(ground != cell(rest, 7).get_data(), "Same-color squares vary in " + place)
		board.tap(12)
		var selected := await capture()
		if place == "redmond":
			plain_target = cell(selected, 5).get_data()
			ice_target = cell(selected, 10).get_data()
			check(plain_target != ground and ice_target != cell(rest, 10).get_data(), "Visible landing cues")
		check(cell(selected, 5).get_data() == plain_target, "Consistent normal landing in " + place)
		check(cell(selected, 10).get_data() == ice_target, "Consistent icy landing in " + place)
		board.tap(12)
		check(cell(await capture(), 5).get_data() == ground, "Deselect restores the same square in " + place)
		board.setup(level, 8, 0)
		check(cell(await capture(), 5).get_data() == ground, "Editor matches play in " + place)

func check_flight() -> void:
	var level := {"title":"Blue first","size":4,"extra":1,"place":"park",
		"boards":[{"start":12,"goal":7,"balls":[8,5],"blocked":[]}]}
	board.setup(level,8)
	var empty := cell(await capture(),7).get_data()
	board.tap(12)
	board.tap(5)
	board.advance_time(board.HOP_SECONDS)
	check(board.run.remaining()==1 and board.run.turns==1,"Pickup commits on landing")
	check(cell(await capture(),7).get_data()==empty,"Basket waits for the ball to arrive")
	board.advance_time(0.145)
	var shot := await capture()
	var crest := cell(shot,2)
	var blue := 0
	for y in crest.get_height():
		for x in crest.get_width():
			var color := crest.get_pixel(x,y)
			if color.b>0.76 and color.b-color.g>0.12:
				blue += 1
	check(blue>60,"Blue ball arcs through the space above the path")
	check(cell(shot,7).get_data()==empty,"Only one copy of the flying ball")
	board.tap(5)
	check(board.busy() and not board.selected,"No input while the ball flies")
	board.advance_time(0.17)
	var filled := cell(await capture(),7).get_data()
	check(filled!=empty and not board.busy(),"Ball is seated by the end of the turn")
	board.setup(level,8,-1,[5])
	board.advance_time(0.5)
	board.advance_time(board.HOP_SECONDS+0.05)
	check(cell(await capture(),7).get_data()==empty and board.run.remaining()==1,"Replay uses the same flight")
	board.setup(level,8)
	check(cell(await capture(),7).get_data()==empty,"Restart cancels the flight")
	board.tap(12)
	board.tap(5)
	board.advance_time(1.0)
	check(cell(await capture(),7).get_data()==filled,"Large time steps finish the pickup exactly once")
	level.boards[0].balls = [5]
	board.setup(level,8)
	empty = cell(await capture(),7).get_data()
	board.tap(12)
	board.tap(5)
	board.advance_time(board.HOP_SECONDS+0.10)
	check(cell(await capture(),7).get_data()==empty,"A single ball with a color offset also waits for arrival")
	board.advance_time(0.22)
	check(cell(await capture(),7).get_data()!=empty,"Single ball reaches its basket")
	level.boards.append({"start":12,"goal":7,"balls":[],"blocked":[]})
	board.setup(level,8)
	board.tap(12)
	board.tap(5)
	board.advance_time(board.HOP_SECONDS)
	check(board.run.remaining()==0 and board._picked_ball==-1,"No ball flight to an elevator")

func check_plant_timing(place: String) -> void:
	# Include two positions with the same old wind delay and two identical sprites.
	var tiles := [1,8,2,4,6]
	var level := {"title":"A gentle breeze","size":4,"extra":1,"place":place,
		"boards":[{"start":12,"goal":3,"balls":[],"blocked":tiles}]}
	board._random.seed = 831
	board.setup(level,8)
	var peaks := {}
	var previous := {}
	var quiet := {}
	for tile in tiles:
		peaks[tile] = []
		previous[tile] = 0
		quiet[tile] = 0
	var independent := false
	var rested := true
	for tick in 540:
		board.advance_time(1.0/12.0)
		var moving := 0
		for tile in tiles:
			var pose := board.wind_pose(tile)
			if pose==3 and previous[tile]!=3:
				peaks[tile].append(tick)
			if pose!=0:
				moving += 1
				if not peaks[tile].is_empty() and tick-peaks[tile].back()>30 and previous[tile]==0:
					rested = rested and quiet[tile]>=34
				quiet[tile] = 0
			else:
				quiet[tile] += 1
			previous[tile] = pose
		independent = independent or moving==1
	check(rested and independent,"Plants sway individually, then rest for several seconds in "+place)
	var rhythms := {}
	for tile in tiles:
		var intervals := []
		for i in range(1,peaks[tile].size()):
			intervals.append(peaks[tile][i]-peaks[tile][i-1])
		check(intervals.size()>=3 and intervals.min()>=50 and intervals.max()<=114 and intervals.min()!=intervals.max(),
			"Plant %d varies the wait between sways in %s" % [tile,place])
		rhythms[intervals] = true
	check(rhythms.size()==tiles.size(),"Separate rhythms even with the same art in "+place)

func check_finishes() -> void:
	for goal in ["door","park flag","snow flag","basket","full basket","lift"]:
		var floor_data := {"start":12,"goal":3,"balls":[],"blocked":[]}
		var level := {"title":goal,"size":4,"extra":1,"place":"park","boards":[floor_data]}
		if goal=="door" or goal=="lift":
			level.place = "home"
		if goal=="snow flag":
			level.place = "snow"
		if goal=="lift":
			level.boards.append(floor_data.duplicate(true))
		if goal.ends_with("basket"):
			floor_data.balls = [5]
		board.setup(level,8)
		if goal=="full basket":
			board.run.state.z = 0
		var before := board.run.state
		var frames := {}
		var initial := cell(await capture(),3)
		var base := Rect2i(0,78,96,18)
		var planted := true
		for tick in 32:
			board.advance_time(0.125)
			var art := cell(await capture(),3)
			frames[hash(art.get_data())] = true
			if goal.ends_with("flag"):
				planted = planted and art.get_region(base).get_data()==initial.get_region(base).get_data()
		check(frames.size()>=(8 if goal.ends_with("flag") else 4),"Visible animation for "+goal)
		check(planted,"The flag base stays fixed")
		check(board.run.state==before and board.run.turns==0,"Idle finish leaves gameplay alone for "+goal)
		board.setup(level,8,0)
		var preview := cell(await capture(),3)
		board.advance_time(2.0)
		check(cell(await capture(),3).get_data()==preview.get_data(),"Stable finish in Editor for "+goal)

func check_breeze() -> void:
	# Check the whole base of every cel before any passing petals are drawn.
	var base := Rect2i(0,30,41,11)
	for kind in ["block","bush"]:
		for style in 4:
			var rest := Board.GardenArt.sprite(kind,style,0).get_image().get_region(base).get_data()
			for pose in range(-2,4):
				var art := Board.GardenArt.sprite(kind,style,pose).get_image()
				check(art.get_region(base).get_data()==rest,"Anchored base for %s %d pose %d" % [kind,style,pose])
	for place in ["home","park"]:
		var level := {"title":"A breeze","size":4,"extra":1,"place":place,
			"boards":[{"start":12,"goal":3,"balls":[],"blocked":[0,1,2,4]}]}
		board._random.seed = 512
		board.setup(level,8)
		var poses := [{},{},{},{}]
		var first := await capture()
		var drops := 0
		var falling := false
		var first_bush := -1
		var peak := -1
		for tick in 78:
			board.advance_time(1.0/12.0)
			var shot := await capture()
			for i in 4:
				var tile: int = level.boards[0].blocked[i]
				if place=="park" and first_bush<0 and board.wind_pose(tile)==3:
					first_bush = tile
					peak = tick
				var area := cell(shot,tile)
				poses[i][hash(area.get_region(Rect2i(0,0,96,50)).get_data())] = true
				if peak>=0 and tick-peak>=32:
					continue
				var bottom := Rect2i(0,71,96,25)
				var changed := area.get_region(bottom).get_data()!=cell(first,tile).get_region(bottom).get_data()
				if tile==first_bush:
					if changed and not falling:
						drops += 1
					falling = changed
				else:
					check(not changed,"Petals stay on the active park bush")
		check(drops==(2 if place=="park" else 0),"Two staggered petals in the park only")
		for i in 4:
			check(poses[i].size()>=4,"Visible movement for foliage %d in %s" % [i,place])
		check(board.run.turns==0,"Breeze leaves the game state alone")
		board.setup(level,8,0)
		first = await capture()
		board.advance_time(2.0)
		check((await capture()).get_data()==first.get_data(),"Foliage stays still while editing")

func test() -> void:
	surface.size = Vector2i(520,520)
	surface.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(surface)
	surface.add_child(board)
	board.size = Vector2(520,520)
	board.set_process(false)
	await check_ground()
	# Compare the prop centers so variations in the ground cannot fool us.
	var center := Rect2i(36,36,24,24)
	var floor_data := {"start":12,"goal":7,"balls":[0,2,5,8,10,13],"blocked":[1,3,4,6],"items":{9:"rock",11:"rock"}}
	var design := {"title":"Dog toys","size":4,"extra":1,"place":"home","boards":[floor_data]}
	for place in ["home","snow","park"]:
		design.place = place
		board.setup(design,25)
		var start := await capture()
		check(cell(start,1).get_region(center).get_data() != cell(start,3).get_region(center).get_data(),"Distinct obstacles for "+place)
		check(cell(start,9).get_region(center).get_data() != cell(start,11).get_region(center).get_data(),"Rock variations for "+place)
		board.setup(design,25,0)
		var preview := await capture()
		check(cell(start,1).get_data() == cell(preview,1).get_data(),"Editor and play show the same style")
	board.setup(design,25)
	var rest := await capture()
	check(cell(rest,0).get_region(center).get_data() != cell(rest,2).get_region(center).get_data(),"Two distinguishable balls")
	var before := board.run.state
	var moving := {}
	for tick in 52:
		board.advance_time(0.16)
		var view := await capture()
		for tile in [0,1,9]:
			if cell(view,tile).get_data() != cell(rest,tile).get_data():
				moving[tile] = true
	check(moving.size()==3,"Ball, leaves and rock have gentle ambient frames")
	check(board.run.state==before and board.run.turns==0,"Decoration cannot spend moves or collect balls")
	var last := cell(rest,7)
	for i in Rules.MAX_BALLS:
		board.run.state.z &= ~(1 << i)
		var next := cell(await capture(),7)
		check(last.get_data()!=next.get_data(),"Basket shows pickup %d" % (i+1))
		last = next
	board.setup(design,25)
	check(cell(await capture(),7).get_data()==cell(rest,7).get_data(),"Restart empties the basket")
	await check_flight()
	for place in ["home","park"]:
		check_plant_timing(place)
	await check_breeze()
	await check_finishes()
	print("Scenery checks, ",failures," failures")
	surface.queue_free()
	await process_frame
	quit(int(failures>0))
