extends SceneTree

const Catalog := preload("res://core/catalog.gd")
const Rules := Catalog.Rules
const Items := Rules.Items
const Solver := preload("res://core/solver.gd")
var failures := 0

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL ",label)

func _initialize() -> void:
	var level := {"title":"Ride","place":"redmond","size":4,"extra":2,"boards":[
		{"start":0,"goal":6,"balls":[],"blocked":[]},
		{"size":8,"start":63,"goal":53,"balls":[],"blocked":[]}]}
	var decoded := Catalog.decode(JSON.parse_string(JSON.stringify(level)))
	check(decoded==level,"Decode mixed boards")
	if not decoded.is_empty():
		var run := Rules.new(decoded,2)
		check(run.move_to(6) and run.state==Vector3i(1,63,0),"Transfer")
		check(run.move_to(53) and run.won(),"Address last row")
		check(Solver.solve(decoded).minimum==2,"Mixed grid solution")
	level.boards[1]["size"]=7
	check(not Rules.problem(level).is_empty(),"Validate per-board bounds")
	level.boards.resize(1)
	var first: Dictionary = level.boards[0]
	first.items = {9:"dig",15:"hoop"}
	var course := Rules.new(level,10)
	check(course.move_to(6) and not course.won(),"Both tasks required")
	check(course.move_to(15) and not course.items.has(15) and course.move_to(6) and not course.won(),"Pass hoop once")
	check(course.move_to(0) and course.move_to(9) and course.items.get(9)=="pit","Dig a hole")
	check(course.move_to(0) and 9 not in course.targets() and course.move_to(6) and course.won(),"Pit blocks later visits")
	first.items={}
	var plans := Items.traffic(first,{0:"scooter_e"},4)
	check(plans.get(0)==[10,"scooter_e"],"Diagonal scooter")
	check(Items.traffic(first,{10:"scooter_e"},4).get(10)==[0,"scooter_w"],"Scooter reverses")
	check(Items.traffic(first,{3:"bike_e"},4).get(3)==[7,"bike_s"],"Cyclist turns at edge")
	check(Items.traffic(first,{0:"dog_e"},4).get(0)==[1,"dog_s"],"Dog patrols clockwise")
	check(not Items.valid("scooter_nope") and not Items.valid("pit"),"Only real directions and starting items")
	print("Travel mechanics: ",failures," failures")
	quit(int(failures>0))
