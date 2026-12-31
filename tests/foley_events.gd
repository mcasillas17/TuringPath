extends SceneTree

## Check the actual board-to-player route without starting an audio device,
## loading samples or opening the player's book and progress files.
class Recorder extends "res://journey/foley.gd":
	var cues: Array[String] = []
	func play(event: String) -> void:
		cues.append(event)

class Session extends "res://journey/walk.gd":
	func save_profile() -> void:
		pass

var session := Session.new()
var board := session.board
var sound := Recorder.new()
var errors := 0

func check(ok: bool, label: String) -> void:
	if not ok:
		errors+=1
		printerr("FAIL ",label)

func expect(expected: Array, label: String) -> void:
	check(sound.cues==expected,"%s %s instead of %s"%[label,sound.cues,expected])
	sound.cues.clear()

func start(items := {}, goal := 4, balls := [], tower := {}, crossing := false) -> void:
	var field := {"start":20,"goal":goal,"items":items,"balls":balls,"blocked":[]}
	if not tower.is_empty():
		field.tower=tower
	var boards := [field]
	if crossing:
		boards.append({"size":4,"start":12,"goal":5,"balls":[],"blocked":[]})
	session.screen="walk"
	session.day="test"
	session.course={"place":"park","size":5,"boards":boards}
	board.setup(session.course,30)

func begin(tile: int, power := false) -> void:
	board.tap(board.run.state.y)
	if power:
		board.toggle_power(board.run.powers()[0])
	check(tile in board.highlights(),"Legal tap %s"%tile)
	board.tap(tile)

func move(tile: int, expected: Array, label: String, power := false) -> void:
	begin(tile,power)
	board.advance_time(2.0)
	expect(expected,label)

func _initialize() -> void:
	session.audio.free()
	session.audio=sound
	sound.enabled=false
	board.changed.connect(session.board_event)
	start()
	board.tap(11)
	board.tap(20)
	board.tap(20)
	board.advance_time(10)
	expect([],"Selection, idle and invalid taps stay quiet")
	begin(11)
	board.advance_time(board.HOP_SECONDS-0.01)
	expect(["jump"],"Takeoff before contact")
	board.advance_time(0.02)
	expect(["land"],"Touchdown")
	board.advance_time(1.0)
	expect([],"No echo on return to idle")
	start({},4,[11])
	move(11,["jump","fetch"],"Ball pickup")
	move(20,["jump","land"],"Return")
	move(11,["jump","land"],"Already fetched")
	for kind: String in ["ice1","ice2","ice3","dig","hoop"]:
		start({11:kind})
		move(11,["jump","ice" if kind.begins_with("ice") else kind],kind)
	start({},4,[],{"large":11,"medium":2,"small":17,"peg":13})
	move(17,["jump","land"],"Out-of-order ring stays silent")
	move(20,["jump","land"],"Return from the ring")
	begin(11)
	board.advance_time(board.HOP_SECONDS+0.25)
	expect(["jump"],"Wait for the ring to reach its peg")
	board.advance_time(0.05)
	expect(["ring"],"Ring placement")
	board.advance_time(1.0)
	move(2,["jump","ring"],"Long frame still seats a ring once")
	start({},4,[],{"large":11,"medium":2,"small":17,"peg":13})
	begin(11)
	board.advance_time(board.HOP_SECONDS+0.04)
	expect(["jump"],"No sound before a pending ring lands")
	start()
	board.advance_time(2.0)
	expect([],"Restart cancels a pending placement")
	start({11:"mud_e",12:"mud_e"})
	begin(11)
	board.advance_time(board.HOP_SECONDS+0.01)
	expect(["jump","mud"],"First slide")
	board.advance_time(1.0)
	expect([],"Mud chain has one cue")
	start({11:"mud_e",12:"dig"})
	move(11,["jump","mud","dig"],"Pickup at the slide exit")
	start({11:"tunnel_a",8:"tunnel_a"})
	begin(11)
	board.advance_time(board.HOP_SECONDS+0.02)
	expect(["jump","tunnel"],"Sound at the tunnel entrance")
	board.advance_time(1.0)
	expect([],"No duplicate at exit")
	start({11:"mud_e",12:"tunnel_b",8:"tunnel_b"})
	move(11,["jump","tunnel"],"Tunnel takes precedence over a mud chain")
	start({11:"dash",12:"diagonal"})
	move(11,["jump","pickup"],"Pocket a power")
	move(12,["power","pickup"],"Dash onto another power",true)
	move(6,["power","land"],"Diagonal",true)
	start({11:"bark",13:"rock",7:"sheep"})
	move(11,["jump","pickup"],"Collect Bark")
	move(13,["bark","rock"],"Break a rock without jumping",true)
	start({11:"bark",7:"sheep"})
	move(11,["jump","pickup"],"Collect Bark again")
	move(11,["bark","sheep"],"Scatter the sheep while stationary",true)
	start({11:"bark",0:"sheep",1:"rock",5:"rock",14:"blue_n"})
	move(11,["jump","pickup"],"Pickup overrides traffic")
	move(11,["bark"],"Stationary Bark without a moving sheep has no landing",true)
	start({12:"sheep",13:"pen",0:"blue_e"})
	move(11,["jump","pen"],"Pen takes precedence over passing traffic")
	start({12:"sheep",0:"green_e"})
	move(11,["jump","sheep"],"Shepherding takes precedence over ambient traffic")
	for family: String in ["dog","bike","scooter","blue","green","roam"]:
		var event: String = {"blue":"truck","green":"truck","roam":"sheep"}.get(family,family)
		start({0:family+"_e"})
		move(11,["jump",event],"Actor "+family)
	start({0:"blue_n",5:"rock"})
	move(11,["jump","land"],"Stationary truck stays quiet")
	start({0:"blue_e",14:"dog_n"})
	move(11,["jump","truck"],"Nearest motion only")
	move(20,["jump","land"],"Ambient cooldown")
	move(11,["jump","land"],"Cooldown shared by all actors")
	move(20,["jump","dog"],"The closer dog is heard after three turns")
	start({0:"green_e"},11,[],{},true)
	move(11,["jump","travel"],"Transfer beats incidental motion")
	board.skip_ride()
	expect([],"Skip does not repeat the crossing")
	move(5,["jump","land","win"],"Finish sound once after landing")
	board.free()
	sound.free()
	session.free()
	print("Foley event checks, ",errors," failures")
	quit(int(errors>0))
