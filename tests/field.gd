extends SceneTree

const Rules := preload("res://core/rules.gd")
const Designs := preload("res://core/designs.gd")
const Solver := preload("res://core/solver.gd")
var failures := 0

func check(ok: bool, label: String) -> void:
	if not ok:
		printerr("FAIL  ",label)
		failures += 1

func puzzle(items: Dictionary, goal := 4) -> Dictionary:
	return {"title":"Field test","size":5,"extra":2,"place":"snow",
		"boards":[{"start":20,"goal":goal,"balls":[],"blocked":[],"items":items}]}

func play(items: Dictionary, goal := 4) -> RefCounted:
	return Rules.new(puzzle(items,goal),30)

func _initialize() -> void:
	var treats:=puzzle({11:"steak",2:"chicken"},9)
	treats.extra=1
	treats.boards[0].blocked=[17,8,22]
	var run: RefCounted=Rules.new(treats,1)
	check(run.move_to(11) and not run.lost() and run.turns==1 and run.limit==2,"A last-move steak keeps the run alive")
	check(run.move_to(2) and run.limit==3 and run.move_to(9) and run.won(),"Chain a second treat and finish")
	check(Solver.min_moves_from(treats,Rules.enter(treats,0),Rules.starting_items(treats,0),1)==3,"Search sees both refunds")
	var second:=Rules.new(treats,3)
	check(second.move_to(11) and second.move_to(20) and second.move_to(11) and second.limit==4,"Revisiting a treat cannot farm moves")
	check(treats.boards[0].items.size()==2 and second.powers().is_empty(),"One-shot treats do not modify the design or inventory")
	var slide:=Rules.new(puzzle({11:"mud_e",12:"chicken",1:"blue_e"}),1)
	check(slide.move_to(11) and slide.limit==2 and slide.state.y==12 and slide.items.get(2)=="blue_e","Slide eats chicken and traffic moves")
	var snack:=Solver.solve(treats)
	check(snack.minimum==3 and snack.limit==2 and snack.lengths==[3],"Budget uses net cost, winning length counts jumps")
	var pair:=treats.duplicate(true)
	pair.boards.append(treats.boards[0].duplicate(true))
	var both:=Solver.solve(pair)
	check(both.minimum==6 and both.limit==3,"Both boards share earned moves")
	var double_run:=Rules.new(pair,both.limit)
	for move: int in both.route:
		check(double_run.play_action(move),"Treat replay across boards")
	check(double_run.won() and double_run.limit==7,"Four unique bites on two boards")
	check(Rules.race_target("pit",15,2) and not Rules.race_target("pit",15,1),"Either car first, no empty garage")
	check(Rules.race_target("pit",14,1) and not Rules.race_target("pit",14,3) and not Rules.race_target("pit",14,2),"One car, matching garage only")
	check(not Rules.race_target("lap",7,2) and Rules.race_target("lap",6,1),"Gate order")
	run = play({11:"ice1"})
	check(run.move_to(11) and run.move_to(20) and 11 not in run.targets(), "Used ice closes behind Turing")
	run = play({11:"ice2"})
	check(run.move_to(11) and run.move_to(20) and 11 in run.targets(), "Two-use ice survives the first visit")
	check(run.move_to(11) and run.move_to(20) and 11 not in run.targets(), "Two-use ice breaks on the second visit")
	run = play({11:"mud_e"},12)
	check(run.move_to(11) and run.won() and run.turns == 1, "Mud slides to the finish in a single turn")
	run = play({11:"mud_e",12:"rock"})
	check(11 not in run.targets(), "A blocked mud exit is not a valid landing")
	run = play({11:"mud_e",12:"mud_w"})
	check(11 not in run.targets(), "A mud loop cannot trap the engine")
	run = play({10:"blue_e"})
	check(11 not in run.targets() and run.move_to(17) and run.items.has(11), "Blue truck reserves one square ahead")
	run = play({13:"green_w"})
	check(11 not in run.targets() and run.move_to(17) and run.items.has(11), "Green truck reserves two squares ahead")
	check(run.move_to(20) and run.items.has(13), "Truck reverses when it reaches the edge")
	run = play({11:"blue_e"})
	check(11 not in run.targets() and run.items.has(11) and run.turns == 0, "No parking on a truck")
	run = play({11:"dash",2:"diagonal"})
	check(run.move_to(11) and run.powers()==["dash"] and 14 in run.targets("dash"), "Dash gives a one-off straight move")
	check(run.move_to(2) and not run.items.has(2) and run.powers()==["dash","diagonal"], "Keep both pickups")
	check(14 in run.targets("diagonal") and 4 not in run.targets("diagonal") and 4 in run.targets("dash"), "Diagonal permits only diagonal destinations")
	check(not run.move_to(14,"dash") and run.turns==2, "A mismatched power cannot spend a turn")
	check(run.move_to(14,"diagonal") and run.powers()==["dash"] and run.turns==3, "Spend only Diagonal")
	check(run.move_to(4,"dash") and run.powers().is_empty() and run.turns==4, "Use the saved Dash later")
	run = play({11:"dash",2:"dash"})
	check(run.move_to(11) and run.move_to(2) and run.powers().count("dash")==2,"Two pickups grant two uses")
	check(run.move_to(1,"dash") and run.powers()==["dash"] and run.move_to(4,"dash"),"Spend duplicate charges separately")
	run = play({11:"bark",2:"dash",13:"rock"})
	check(run.move_to(11) and run.move_to(2) and run.move_to(13,"bark") and run.powers()==["dash"] and run.turns==3 and run.state.y==2,"Bark costs a turn and preserves Dash")
	var crossing := puzzle({11:"dash",2:"diagonal"},9)
	crossing.boards.append({"start":20,"goal":4,"balls":[],"blocked":[],"items":{11:"bark",13:"rock"}})
	run=Rules.new(crossing,20)
	check(run.move_to(11) and run.move_to(2) and run.move_to(9),"Enter the second board")
	check(run.state.x==1 and run.powers()==["dash","diagonal"],"Carry every unused power across boards")
	check(run.move_to(11) and run.powers()==["bark","dash","diagonal"],"Collect all three kinds")
	check(run.move_to(13,"bark") and run.powers()==["dash","diagonal"] and run.turns==5,"Spend one Bark and keep the rest")
	run = play({11:"bark",13:"rock",7:"sheep"})
	check(run.move_to(11) and 13 in run.targets("bark"), "Bark targets rocks")
	check(run.move_to(13,"bark") and not run.items.has(13) and run.powers().is_empty() and run.state.y==11, "Bark clears a rock from a distance")
	check(not run.items.has(7), "Bark scatters a distant sheep")
	run = play({12:"sheep",13:"pen"})
	check(run.move_to(11) and run.items.get(13) == "penned", "Adjacent sheep move away into pens")
	run = play({11:"sheep"})
	check(run.move_to(11) and not run.items.has(11), "A sheep yields its square")
	run = play({6:"sheep",1:"pen"})
	check(run.move_to(11) and run.items.has(1) and run.items[1]=="penned","Sheep directly north move north when free")
	run = play({14:"rock",21:"blue_w"})
	run.items[Rules.Items.POCKET] = "bark"
	check(run.targets("bark").is_empty(),"No stationary Bark on a truck destination")
	run = play({1:"roam_e"})
	check(run.move_to(11) and run.items.get(2)=="roam_e","Roaming sheep take a step even at a distance")
	check(run.move_to(20) and run.items.get(3)=="roam_e","Roaming sheep keep their heading")
	check(run.move_to(11) and run.items.get(2)=="roam_w","Roaming sheep turn at a blocked square")
	run = play({12:"roam_n",13:"pen"})
	check(run.move_to(11) and run.items.get(13)=="penned","Herding takes priority over wandering")
	run = play({11:"mud_e",13:"blue_w"})
	check(11 not in run.targets(), "Mud cannot slide into an arriving truck")
	run = play({10:"green_e"})
	check(11 in run.targets() and run.move_to(11) and run.items.get(12)=="green_e","A green truck only reserves its destination")
	run = play({6:"sheep",1:"plate",2:"gate"},9)
	check(run.move_to(11) and 2 in run.targets() and run.items.get(1)=="sheep","Sheep on the plate opens a landing")
	check(run.move_to(2) and run.items.get(1)=="plate" and run.items.get(0)=="sheep","Plate is restored on sheep departure")
	check(run.move_to(11) and 2 not in run.targets(),"Stepping off the gate does not latch it open")
	run = play({11:"plate",14:"sheep",2:"gate"})
	check(run.move_to(11) and 2 not in run.targets(),"Turing alone cannot press the plate")
	run = play({11:"tunnel_a",8:"tunnel_a",1:"tunnel_b",7:"tunnel_b",10:"roam_n"})
	check(run.move_to(11) and run.state.y==8 and run.turns==1 and run.items.get(5)=="roam_n","A tunnel moves actors exactly once")
	check(run.move_to(1) and run.state.y==7 and run.turns==2,"Each tunnel has an independent pair")
	run = play({11:"mud_e",12:"tunnel_b",3:"tunnel_b"})
	check(run.move_to(11) and run.state.y==3 and run.turns==1,"Sliding into a tunnel exits its partner once")
	run = play({17:"tunnel_a",2:"tunnel_a"})
	check(run.move_to(17) and run.move_to(5) and run.move_to(2) and run.state.y==17,"Tunnels work both ways")
	check(Solver.solve(puzzle({11:"tunnel_a"})).minimum<0,"An incomplete tunnel is a draft")
	check(Solver.solve(puzzle({11:"gate",6:"sheep"})).minimum<0,"A gate needs a plate")
	check(Solver.solve(puzzle({11:"gate",6:"plate"})).minimum<0,"Plates require a sheep")
	var level := puzzle({11:"dash"},14)
	level.boards[0].blocked = [17,3,7]
	var answer := Solver.solve(level)
	check(answer.minimum == 2, "Solver uses Dash for a shortcut")
	var replay: RefCounted = Rules.new(level,answer.limit)
	for action: int in answer.route:
		check(replay.play_action(action),"Replay uses the same rules")
	check(replay.won() and replay.powers().is_empty(), "Solver wins with a spent power")
	var folder := "user://field-test-%d" % Time.get_ticks_usec()
	var book := Designs.new(folder)
	book.create()
	var custom := book.current
	book.resize(5)
	book.paint(0,11,"mud_e")
	book.paint(0,6,"ice3")
	book.paint(0,14,"blue_e")
	book.paint(0,18,"bark")
	book.paint(0,17,"steak")
	book.paint(0,21,"chicken")
	book.swap_tiles(0,6,18)
	book.resize(6)
	check(book.active().boards[0].items.get(21)=="ice3", "Moving and resizing keep surface strength")
	var again := Designs.new(folder)
	again.select(custom)
	check(again.active()==book.active(), "Round trip the terrain and moving pieces")
	book.create()
	var linked_index := book.current
	book.resize(5)
	book.paint(0,1,"plate")
	book.paint(0,6,"sheep")
	book.paint(0,2,"gate")
	book.paint(0,11,"tunnel_a")
	var incomplete := Designs.new(folder)
	incomplete.select(linked_index)
	check(incomplete.active()==book.active() and incomplete.answer.minimum<0,"Incomplete links survive draft recovery")
	book.paint(0,8,"tunnel_a")
	book.swap_tiles(0,1,3)
	book.resize(6)
	check(book.active().boards[0].items[3]=="plate" and book.active().boards[0].items[9]=="tunnel_a","Remap plate and tunnels after swaps and resize")
	check(book.save().is_empty(),"Save the linked puzzle")
	var reloaded := Designs.new(folder)
	reloaded.select(linked_index)
	check(reloaded.active()==book.active() and reloaded.answer.route==book.answer.route,"Checkpoint preserves gate and tunnel rules")
	# Ghost-wall fix: collected balls and stacked rings become open to traffic and sheep.
	var ghost_ball := puzzle({0:"blue_e"},4)
	ghost_ball.boards[0].start = 10
	ghost_ball.boards[0].balls = [1]
	var grun := Rules.new(ghost_ball,10)
	check(grun.move_to(1) and grun.remaining()==0,"Collect ball at 1")
	check(grun.move_to(10) and grun.items.get(1)=="blue_e","Blue truck drives onto collected ball square")
	var ghost_sheep := puzzle({13:"roam_w"},4)
	ghost_sheep.boards[0].start = 0
	ghost_sheep.boards[0].balls = [11]
	var srun := Rules.new(ghost_sheep,10)
	check(srun.move_to(11) and srun.remaining()==0 and srun.items.get(12)=="roam_w","Collect ball at 11 while roaming sheep steps west")
	check(srun.move_to(0) and srun.items.get(11)=="roam_w","Roaming sheep steps onto collected ball square")
	# Bark pass-through guard: Green Truck / Scooter driving through Turing blocks stationary Bark.
	var pass_through := puzzle({10:"green_e",14:"rock"},4)
	pass_through.boards[0].start = 11
	var prun := Rules.new(pass_through,10)
	prun.items[Rules.Items.POCKET] = "bark"
	check(prun.targets("bark").is_empty(),"No stationary Bark while green truck passes through Turing")
	# Bark pauses traffic for 1 turn when safe.
	var bark_pause := puzzle({0:"blue_e"},4)
	bark_pause.boards[0].start = 20
	var bprun := Rules.new(bark_pause,10)
	bprun.items[Rules.Items.POCKET] = "bark"
	check(20 in bprun.targets("bark") and bprun.move_to(20,"bark") and bprun.items.get(0)=="blue_e","Bark pauses traffic for one turn")
	# Mud-onto-sheep push origin: jumping from 13->16 (mud_n) slides north onto sheep at 11, pushing it north to 6 (not west to 10).
	var mud_sheep := puzzle({16:"mud_n",11:"sheep"},4)
	mud_sheep.boards[0].start = 13
	var mrun := Rules.new(mud_sheep,10)
	check(mrun.move_to(16) and mrun.state.y==11 and mrun.items.get(6)=="sheep","Mud slide pushes sheep along slide direction")
	# Solver optimization: Walks 180 and 711 survive extra+2 in Editor without hitting MAX_STATES.
	for wn in [180,711]:
		var bumped: Dictionary = book.originals[wn-1].duplicate(true)
		bumped.extra += 2
		check(Solver.solve(bumped).minimum > 0,"Solver handles extra+2 on walk %d" % wn)
	for file in DirAccess.get_files_at(folder):
		DirAccess.remove_absolute(folder.path_join(file))
	DirAccess.remove_absolute(folder)
	print("Field checks, ",failures," failures")
	quit(int(failures>0))
