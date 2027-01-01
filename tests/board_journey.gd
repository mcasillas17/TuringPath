extends SceneTree

## Isolated mixed-size walk. No workbench instance, save slot or editor files.
const Board := preload("res://game/board.gd")
const Catalog := preload("res://core/catalog.gd")
var board := Board.new()
var failures := 0

func _initialize() -> void:
	call_deferred("test")

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL  ",label)

func fixture(place: String) -> Dictionary:
	return {"title":"An island crossing","size":4,"extra":2,"place":place,"boards":[
		{"start":12,"goal":10,"balls":[],"blocked":[0,1,2,7],"items":{5:"dig",3:"hoop"}},
		{"size":8,"start":56,"goal":44,"balls":[],"blocked":[54,55,60,61],
			"items":{0:"scooter_e",2:"dog_n",5:"bike_s",41:"mud_e",42:"dig",27:"hoop"}}
	]}

func check_grid(side: int) -> void:
	var rect := board.grid()
	check(rect.get_center().distance_to(board.size*0.5)<1.0,"Center the portrait board")
	check(rect.size.x<=board.size.x*0.94 and rect.size.x>board.size.x*0.91,"Fit the board")
	for i in side*side:
		check(board.tile_at(board.cell_center(i))==i,"Round-trip cell %d on side %d" % [i,side])
	check(board.cell_coords(side*side-1)==Vector2i.ONE*(side-1),"Last tile in bottom right")

func jump(to: int, item := "", slide := false) -> void:
	board.tap(board.run.state.y)
	check(to in board.highlights(),"Legal landing %d" % to)
	board.tap(to)
	board.advance_time(Board.HOP_SECONDS+0.14+(Board.SLIDE_SECONDS if slide else 0.0))
	check(board.facing!=Vector2i.ZERO and board.busy(),"Hold landing for 0.15 seconds")
	check(board._landing_item==item,"Effect for "+item)
	await process_frame
	board.advance_time(0.18)
	check(not board.busy() and board._landing_item.is_empty(),"Ready for a new turn")

func test() -> void:
	root.add_child(board)
	board.set_process(false)
	board.size = Vector2(375,420)
	board.immersive = true
	var textures := {}
	for kind in ["dig","pit","hoop","bike_e","scooter_s","dog_w","sign"]:
		var img := Board.FieldArt.icon(kind).get_image()
		check(img.get_used_rect().get_area()>100,"Visible art for "+kind)
		textures[hash(img.get_data())] = true
	check(textures.size()==7,"Distinct actors and terrain")
	for place: String in Catalog.PLACES:
		var level := fixture(place)
		board.setup(level,6)
		check_grid(4)
		await process_frame
		if place == "home":
			var cloth := board.actors_layer.get_node_or_null("Bandana") as Sprite2D
			check(cloth != null and cloth.visible and cloth.material is ShaderMaterial, "Board uses cloth shader")
		await jump(5,"dig")
		check(board.run.items[5]=="pit","Hole remains after digging")
		await jump(3,"hoop")
		check(not board.run.items.has(3),"Hoop disappears on landing")
		board.tap(3)
		board.tap(10)
		board.advance_time(Board.HOP_SECONDS)
		check(board.riding and board.busy(),"Start the crossing in "+place)
		for frame in 10:
			board.advance_time(Board.RIDE_SECONDS*0.095)
			await process_frame
		var water := place in BoardCrossingStage.WATER_PLACES
		check(board.crossing_stage.water_overlay.visible == water, "Water shader confined to water crossings")
		if water:
			var frame := root.get_texture().get_image()
			var colored := 0
			for y in range(12, mini(90, frame.get_height()), 9):
				for x in range(12, mini(300, frame.get_width()), 12):
					if frame.get_pixel(x, y).s > .1:
						colored += 1
			check(colored > 12, "Crossing background retained " + place)
		check(board.riding and board.run.turns==3,"Keep the turn count on the journey")
		board.advance_time(0.25)
		check(board.floor_id==1 and not board.busy() and board.run.state.y==56,"Arrive in "+place)
		check_grid(8)
		await process_frame
		await jump(41,"dig",true)
		check(board.run.items.get(42)=="pit","Dig after a slide on the larger board")
		await jump(27,"hoop")
		await jump(44)
		check(board.run.won() and board.run.turns==6,"Finish in "+place)
		board.setup(level,6,-1,[5,3,10,41,27,44])
		for i in 3:
			board.advance_time(0.51)
			board.advance_time(0.90)
		check(board.riding,"Crossing in replay")
		board.tap(-1)
		check(board.floor_id==1 and not board.busy() and board.run.turns==3,"Skip from outside the grid")
		for i in 3:
			board.advance_time(0.51)
			board.advance_time(1.10)
		check(board.run.won(),"Resume replay after skipping")
		board.setup(level,6,1)
		check_grid(8)
		await process_frame
	print("Journey board checks, ",failures," failures")
	board.queue_free()
	await process_frame
	quit(int(failures>0))
