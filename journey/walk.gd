extends "res://journey/guide.gd"

const Board := preload("res://game/board.gd")
const Daily := preload("res://core/daily.gd")
const Foley := preload("res://journey/foley.gd")
const Rings := preload("res://game/ring_art.gd")
# A tip occupies the existing instruction line on first selection. Keep
# objectives visible and let players take the jump immediately.
const FIRST_JUMP := {
	11:"Land on the ball to fetch it",
	21:"Stack red, yellow, then blue",
	30:"Land inside each hoop",
	33:"Tunnels link matching letters",
	36:"Mud slides you one square",
	40:"A goes to A, B goes to B",
	41:"Blue trucks move one square",
	43:"Green trucks move two squares",
	45:"Dash along a row or column",
	51:"Use Diagonal once per pickup",
	53:"Dogs step, then turn right",
	55:"Scooters go two diagonally",
	56:"Spend or swap your power",
	69:"Swaps leave a power behind",
	71:"Dig once, then avoid the hole",
	75:"Use Bark to break a rock",
	81:"Land beside a sheep to herd it",
	85:"Roaming sheep move on their own",
	88:"Bark scatters the sheep",
	91:"Keep a sheep on the plate",
	101:"More cracks, fewer visits",
	141:"Bikes turn right at obstacles",
	201:"Both boards share your moves",
	211:"Keep Dash for board two",
	212:"Carry Diagonal to board two",
	261:"Board two changes size",
	538:"Come back for a dropped power"
}
var board := Board.new()
var audio := Foley.new()
var course: Dictionary
var limit := 0
var reward := ""
var first_memory := false
var last_pickup := ""
var pickup_time := 0.0
var observed_run: Rules
var previous_goals := []
var previous_board := 0
var previous_turn := 0
var confirming_restart := false

func _init() -> void:
	board.action_effect.connect(_play_board_effect)

func _play_board_effect(event: String) -> void:
	if screen=="walk":
		audio.play(event)

func start_level(index: int) -> void:
	day=""
	chapter=find_chapter(index)
	last_chapter=chapter
	selected=index
	focus_index=index
	book.select(index)
	course=book.active()
	limit=book.answer.limit
	remember_walk(index)
	save_profile()
	begin_attempt(true)
	# A passing car belongs to the street scene, not to a blocked tile.
	if course.place in ["redmond","seattle","kirkland","coyoacan","san_angel"]:
		audio.play("car")

func daily_walk() -> void:
	day=Time.get_date_string_from_system(true)
	course=Daily.generate(day)
	limit=Solver.solve(course).limit
	begin_attempt(true)

func retry() -> void:
	begin_attempt(false)

func begin_attempt(arriving: bool) -> void:
	reward=""
	first_memory=false
	board.setup(course,limit)
	board.outfit=book.favorite if book.favorite!="auto" else (course.place if course.place in book.unlocked else "home")
	collect_feedback()
	goto("walk")
	entering=arriving
	if arriving and complete.is_empty() and learning():
		board.attention_tile=board.run.state.y
		board.attention_time=0.46
	layout_board()

func layout_board() -> void:
	board.show_behind_parent=board.riding and not spread()
	if spread():
		var side := minf(extra_pane.size.x,extra_pane.size.y)*(0.94 if board.riding else 0.98)
		board.size=Vector2.ONE*side
		board.position=(extra_pane.get_center()-board.size*0.5).round()
		return
	if board.riding:
		board.position=Vector2.ZERO
		board.size=size
		return
	# Keep the board fixed when a power appears or an attempt ends.
	var w := minf(424,size.y-304)
	var top := 164.0+maxf(0.0,size.y-w-304)*0.57
	board.position=Vector2((432-w)/2,roundf(top))
	board.size=Vector2(w,w)

# Keep routine first-board retries instant. Prevent losing a later
# board to a stray tap, and make it clear what leaving a walk costs.
func leave_attempt(restart := false) -> void:
	if restart and board.floor_id==0:
		retry()
	elif board.run.turns==0:
		exit_walk()
	else:
		confirming_restart=restart
		goto("confirm")

func confirm_view() -> void:
	scenery(course.place)
	box(view_rect(),Color("1d172c94"))
	var center := Vector2(216,size.y*0.5)
	if spread():
		perched(extra_pane.get_center(),minf(203,extra_pane.size.x*0.6))
	var r := centered(center,Vector2(396,346)*(0.96+0.04*settle(0.18)))
	plaque(r)
	var heading := "Restart both boards?" if confirming_restart else "Leave this walk?"
	var detail := "You’ll start again on board one." if board.floor_id>0 else "This attempt will start over."
	lettering(heading,center-Vector2(0,119),39,361,DEEP)
	small(detail,216,center.y-62,19,350)
	button(centered(center+Vector2(0,20),Vector2(315,61)),"Keep playing","stay",goto.bind("walk"),GOLD,"play",33)
	button(centered(center+Vector2(0,104),Vector2(315,56)),"Restart" if confirming_restart else "Leave walk","confirm",retry if confirming_restart else exit_walk,CREAM,"again" if confirming_restart else "back",31)

func exit_walk() -> void:
	if day.is_empty():
		goto("map")
	else:
		goto("title")

func counting(field: Dictionary) -> Dictionary:
	var kinds: Array = field.get("items",{}).values()
	return {"balls":field.balls.size(),"dig":kinds.count("dig"),"pen":kinds.count("pen"),"hoop":kinds.count("hoop")}

func finish_walk() -> void:
	if not day.is_empty():
		var best := int(profile.get_value("daily",day,limit+1))
		profile.set_value("daily",day,mini(best,board.run.turns))
	else:
		first_memory=not chapters.any(func(c: Dictionary) -> bool: return c.place==course.place and c.count>0)
		book.record_completion()
		reward=book.award_bandana()
		if book.completed(selected) and selected not in complete:
			complete[selected]=true
			chapters[chapter].count+=1
		if first_memory and book.progress_error.is_empty():
			record_memory(course.place,selected+1,board.outfit)
		remember_walk(selected,true)
		if not book.progress_error.is_empty() or not book.wardrobe_error.is_empty():
			say("Couldn’t save this walk. Try again.")
	for field: Dictionary in course.boards:
		var stats := counting(field)
		for key in stats:
			profile.set_value("stats",key,int(profile.get_value("stats",key,0))+stats[key])
	save_profile()
	audio.play("win")
	goto("won")

func board_event() -> void:
	if screen!="walk":
		return
	layout_board()
	var run := board.run
	if not board.busy():
		if run!=observed_run or run.turns!=previous_turn or board.floor_id!=previous_board:
			collect_feedback()
		if run.won():
			finish_walk()
		elif run.lost():
			goto("lost")
	queue_redraw()

# Each entry is one independent task. The three rings share ONE ordered
# task. A ball, hoop or sheep can be addressed at any point in that order.
const GOAL_LABELS := {"rings":"Stack in order","balls":"Fetch","hoop":"Hoops","dig":"Dig","pen":"Sheep"}
const GOAL_NAMES := {"rings":"ring","balls":"ball","hoop":"hoop","dig":"bone","pen":"pen"}
const HINT := Color("ffebae")
const THREAD := Color("48776c")

func goal_items() -> Array:
	var run := board.run
	var field: Dictionary=course.boards[board.floor_id]
	var goals := []
	if field.has("tower"):
		goals.append({"kind":"rings","done":run.stacked(),"total":3})
	var counts := counting(field)
	for key: String in ["balls","hoop","dig","pen"]:
		if counts[key]<=0:
			continue
		var left := run.remaining() if key=="balls" else run.items.values().count(key)
		goals.append({"kind":key,"done":counts[key]-left,"total":counts[key]})
	return goals

func collect_feedback() -> void:
	var goals := goal_items()
	last_pickup=""
	if observed_run==board.run and board.floor_id==previous_board:
		for i in goals.size():
			var g: Dictionary=goals[i]
			if g.done>previous_goals[i].done:
				match g.kind:
					"rings": last_pickup=["Red ring stacked","Yellow ring stacked","Tower complete!"][g.done-1]
					"balls": last_pickup="Ball collected!"
					"hoop": last_pickup="Through the hoop!"
					"pen": last_pickup="Sheep in the pen!"
					"dig": last_pickup="Found a bone!"
	pickup_time=1.35 if not last_pickup.is_empty() else 0.0
	observed_run=board.run
	previous_goals=goals
	previous_board=board.floor_id
	previous_turn=board.run.turns

func finish_kind() -> String:
	return board_exit(course,board.floor_id)

func finish_text() -> String:
	match finish_kind():
		"lift": return "Take the elevator"
		"sign": return "Follow the trail sign"
		"basket": return "Back to the basket!"
		"exit": return "Find the door"
	return "Reach the flag"

func finish_icon(center: Vector2, d: float) -> void:
	var tick := int(clock*10) if ambient_motion else 0
	match finish_kind():
		"sign": mounted(FieldArt.icon("sign",floori(tick/5.0)%2),center,d)
		"basket":
			var total: int=course.boards[board.floor_id].balls.size()
			mounted(FetchArt.basket((1<<total)-1,total,tick),center,d)
		_: item(finish_kind(),center,d,0,tick)

func objective(goals: Array) -> String:
	var run := board.run
	if run.rings_left()>0 and run.remaining()>0:
		return "Fetch the ball anytime" if run.remaining()==1 else "Fetch the balls anytime"
	for g: Dictionary in goals:
		if g.done<g.total:
			match g.kind:
				"rings": return ["Start with the largest ring","Yellow ring next","Blue ring next"][run.stacked()]
				"dig": return "Dig up the bones"
				"pen": return "Guide the sheep into the pens"
				"hoop": return "Jump through each hoop"
				"balls": return "Fetch the balls" if run.remaining()>1 else "Fetch the ball"
	return finish_text()

func learning() -> bool:
	return selected<2 if day.is_empty() else complete.is_empty()

# Reserve the instruction area for information that changes a decision.
# The first landing is taught explicitly. Later a selection speaks through
# the corners on the board, leaving room for the objective or a new rule.
func instructions(goals: Array) -> Array[String]:
	var run := board.run
	var task := objective(goals)
	var detail := ""
	var intro := learning()
	var first := run.turns==0
	if run.rings_left()>0 and run.remaining()>0:
		detail=["Stack the rings from largest to smallest.","Yellow follows red. Blue goes last.","Blue is the last ring."][run.stacked()]
	elif task!=finish_text():
		detail="Then "+finish_text().to_lower().replace("back to","return to").trim_suffix("!")+"."
	elif intro:
		detail="Only the landing counts."
	elif board.floor_id==0 and course.boards.size()>1:
		detail="Save some moves for board two."
	if board.powered:
		match run.power():
			"bark":
				var targets := run.targets(true)
				if run.state.y not in targets:
					return ["Tap a rock to break it",task]
				if targets.size()==1:
					return ["Tap Turing to scatter the sheep",task]
				return ["Tap a rock or Turing","Break a rock or scatter sheep."]
			"diagonal": return ["Tap a blue diagonal square",task]
			"dash": return ["Dash to a blue square",task]
	if board.selected:
		if run.targets().is_empty() and not run.targets(true).is_empty():
			return ["Use "+run.power().capitalize()+" to keep going",task]
		if intro:
			return ["Two, then one across","Tap a blue square"]
		if first and day.is_empty() and FIRST_JUMP.has(selected+1) and course==book.originals[selected]:
			return [FIRST_JUMP[selected+1],task]
		if not run.power().is_empty() and run.targets(true).is_empty():
			return [task,"No "+run.power().capitalize()+" target in reach."]
	elif not board.busy():
		if intro and not first:
			return ["Tap Turing again",last_pickup if not last_pickup.is_empty() else task]
		if not last_pickup.is_empty():
			return [last_pickup,task]
		if intro or first or run.state.y==course.boards[board.floor_id].start:
			return ["Tap Turing to see his jumps",detail if goals.is_empty() and intro else task]
	return [task,detail]

func move_count(n: int) -> String:
	return "1 move" if n==1 else "%d moves"%n

func power_pressed() -> void:
	if board.busy():
		return
	if not board.selected:
		say("Tap Turing on the board first.")
	elif board.run.targets(true).is_empty():
		say("No power target in reach.")
	else:
		board.toggle_power()

func walk_heading(height: float) -> void:
	# The heading shares the painting with the current walk. Only the
	# sign moves. Map, restart, and the board are active immediately.
	var cy := roundf(minf(58,height*0.5))-2
	var loss := screen=="lost"
	var key := "map" if day.is_empty() else "home"
	square(39,cy,key,exit_walk if loss else leave_attempt)
	if loss:
		button(Rect2(352,cy-24,74,48),"Guide","guide",guide.bind("lost",course,board.floor_id,board.run),CREAM,"",25)
	else:
		square(393,cy,"again",leave_attempt.bind(true))
	var tag := "Walk %d"%(selected+1) if day.is_empty() else "Daily Walk"
	if course.boards.size()>1:
		tag+="   •   Board %d/2"%(board.floor_id+1)
	elif day.is_empty():
		tag+="   •   "+Places.name_of(course.place)
	var panel_h := minf(81,height-9)
	var panel_w := 270 if loss else 284
	var x := 207 if loss else 216
	var y := cy-roundf(16*(1.0-settle(0.17)))
	trail_sign(centered(Vector2(x,y),Vector2(panel_w,panel_h)),false)
	small(tag,x,y-roundf(panel_h*0.19),18,panel_w-25,HINT)
	lettering(course.title,Vector2(x,y+13),37 if panel_h>=76 else 32,panel_w-26,WHITE)

func stitched_paper(top: float, bottom: float) -> void:
	box(Rect2(0,top,432,bottom-top),PARCHMENT)
	box(Rect2(0,top,432,3),SEAM)
	for x in range(11,422,13):
		box(Rect2(x,top+8,7,2),SEAM)

func draw_moves(x: float, y: float, width: float) -> void:
	var left := limit-board.run.turns
	var color: Color=ROSE[0] if left<=2 else DEEP
	if width<118:
		lettering(str(left),Vector2(x,y-10),45,width-6,color)
		small("move left" if left==1 else "moves left",x,y+17,16,width-6,DEEP)
	else:
		lettering(str(left),Vector2(x-28,y),57,width*0.48,color)
		small("move" if left==1 else "moves",x+26,y-10,17,61,DEEP)
		small("left",x+26,y+10,17,61,DEEP)

func ring_slots(x: float, y: float, width: float, done: int) -> void:
	var gap := minf(57.0,width*0.32)
	for i in 3:
		var at := Vector2(x+(i-1)*gap,y)
		mounted(Rings.ring(i),at,minf(50,gap*0.91))
		if i<done:
			var p := at+Vector2(gap*0.22,7)
			cut(centered(p,Vector2(21,18)),EMERALD,4)
			glyph("check",p,1.2,WHITE)
		elif i==done:
			box(centered(at+Vector2(0,19),Vector2(minf(29,gap*0.67),3)),DEEP)
		if i<2:
			glyph("next",at+Vector2(gap*0.55,0),1.05,PLUM)

func task_counter(g: Dictionary, x: float, y: float, w: float, tall: bool) -> void:
	var label: String=GOAL_LABELS[g.kind]
	if g.kind=="balls" and board.run.rings_left()>0 and w>=145:
		label="Fetch anytime"
	small(label,x,y-(20 if tall else 16),19 if tall else 17,w-8,DEEP)
	var at := Vector2(x,y+(17 if tall else 13))
	if g.kind=="rings":
		ring_slots(x,at.y,w-5,g.done)
		return
	var tex := FetchArt.ball(0,0) if g.kind=="balls" else FieldArt.icon("sheep" if g.kind=="pen" else g.kind)
	mounted(tex,at-Vector2(minf(26,w*0.23),0),minf(37,w*0.39))
	at.x+=minf(24,w*0.21)
	if g.done==g.total:
		glyph("check",at,2,EMERALD)
	else:
		lettering("%d/%d"%[g.done,g.total],at,31,w*0.49,DEEP)

func status_strip(goals: Array, y: float, moves: bool, tall := false) -> void:
	var start := 6.0
	var tower: bool=not goals.is_empty() and goals[0].kind=="rings"
	var packed := goals.size()>3
	if moves:
		var width := 174.0 if goals.is_empty() else (132.0 if goals.size()<3 else 94.0)
		draw_moves(start+width*0.5,y,width)
		start+=width
		box(Rect2(start,y-26,2,52),SEAM)
	if goals.is_empty():
		var x := (start+432)*0.5
		var label_width := minf(405-start-56,TITLE.get_string_size(finish_text(),HORIZONTAL_ALIGNMENT_LEFT,-1,30).x)
		finish_icon(Vector2(x-label_width*0.5-7,y),55)
		lettering(finish_text(),Vector2(x+30,y),30,405-start-56,DEEP)
		return
	var space := 426.0-start
	var ring_width := minf(space,clampf(space-(goals.size()-1)*93,128,177)) if tower else 0.0
	if tower and goals.size()==1:
		ring_width=space
	var column := (space-ring_width)/maxi(1,goals.size()-int(tower))
	for i in goals.size():
		var g: Dictionary=goals[i]
		var w := ring_width if g.kind=="rings" else column
		if i>0:
			box(Rect2(start,y-26,2,52),SEAM)
		# Custom editor boards can exceed the campaign's three goals.
		if packed and g.kind!="rings" and w<68:
			var tex := FetchArt.ball(0,0) if g.kind=="balls" else FieldArt.icon("sheep" if g.kind=="pen" else g.kind)
			mounted(tex,Vector2(start+w*0.5,y-13),29)
			lettering("%d/%d"%[g.done,g.total],Vector2(start+w*0.5,y+16),26,w-2,DEEP)
		else:
			task_counter(g,start+w*0.5,y,w,tall)
		start+=w

func play_actions(y: float, paper: bool) -> void:
	var ink := DEEP if paper else WHITE
	var power := board.run.power()
	var help := guide.bind("walk",course,board.floor_id,board.run)
	var audio_key := "sound" if audio.enabled else "quiet"
	var toggle := view_requested.emit.bind("sound")
	if not power.is_empty():
		quiet_button(Rect2(10,y-26,62,52),"","help",help,ink,"help")
		quiet_button(Rect2(360,y-26,62,52),"",audio_key,toggle,ink,audio_key)
		var rect := Rect2(85,y-26,262,52)
		var palette := JADE if board.powered else (GOLD if board.selected else CREAM)
		button(rect,"","power",power_pressed,palette)
		var verb := "Cancel " if board.powered else ("Use " if board.selected else "Held • ")
		lettering(verb+power.capitalize(),Vector2(233,y),30,184,WHITE if board.powered else PLUM)
		mounted(FieldArt.icon(power),Vector2(116,y),36)
	else:
		quiet_button(Rect2(15,y-26,154,52),"Guide","help",help,ink,"help")
		paw(Vector2(216,y),21,MUTED if paper else Color("80b5a1"))
		quiet_button(Rect2(263,y-26,154,52),"Sound",audio_key,toggle,ink,audio_key)

func hint_text(words: Array[String], y: float, paper: bool, height: float) -> void:
	var demo := learning() and board.selected and not board.powered and board.run.turns==0
	var x := 255.0 if demo else 216.0
	var width := 306.0 if demo else 398.0
	var gap := minf(34,height*0.42) if not words[1].is_empty() else 0.0
	if demo:
		jump_diagram(Vector2(55,y),minf(82,height-4))
	lettering(words[0],Vector2(x,y-gap*0.5),34 if height>=70 else 30,width,DEEP if paper else WHITE)
	if gap>0:
		small(words[1],x,y+gap*0.5,19 if height>=68 else 17,width,PLUM if paper else HINT)

func walk_view() -> void:
	if board.riding:
		crossing_view()
	else:
		draw_playfield()

func draw_playfield() -> void:
	var goals := goal_items()
	var loss := screen=="lost"
	box(view_rect(),SPRUCE)
	if spread():
		spread_playfield(goals,loss)
		return
	var top := board.position.y
	var bottom := top+board.size.y
	Places.backdrop(self,Rect2(0,0,432,top-86),course.place,0.25 if course.place=="home" else 0.12)
	walk_heading(top-86)
	stitched_paper(top-86,bottom)
	status_strip(goals,top-38,true)
	if loss:
		retry_panel(bottom,size.y-bottom,goals)
		return
	var h := size.y-bottom
	var footer := size.y-clampf(h*0.24,38,57)
	var divider := footer-clampf(h*0.18,35,46)
	hint_text(instructions(goals),(bottom+divider)*0.5,false,divider-bottom)
	box(Rect2(24,divider,384,2),THREAD)
	play_actions(footer,false)

func spread_playfield(goals: Array, loss: bool) -> void:
	var left := extra_pane
	var cx := left.get_center().x
	var headroom := board.position.y-left.position.y
	var roomy := headroom>=54
	for x in [left.position.x+5,left.end.x-7]:
		for y in range(int(left.position.y)+6,int(left.end.y)-11,15):
			box(Rect2(x,y,2,8),THREAD)
	if roomy:
		var left_y := left.position.y+headroom*0.5
		var moves_left := limit-board.run.turns
		lettering(str(moves_left),Vector2(cx-72,left_y),51,74,YELLOW)
		lettering("move left" if moves_left==1 else "moves left",Vector2(cx+31,left_y+1),33,158,WHITE)
		var info := Places.name_of(course.place)
		if board.selected:
			var n := board.highlights().size()
			info="%d landing%s"%[n,"" if n==1 else "s"] if n>0 else "Use a power"
		if not loss and not board.selected and not board.busy():
			info="Tap Turing on the board"
		lettering(info,Vector2(cx,left.end.y-headroom*0.5),31,left.size.x-25,WHITE)
	var h := size.y
	var top := clampf(h*0.43,83,h-(285 if loss else 306))
	Places.backdrop(self,Rect2(0,0,432,top),course.place,0.25 if course.place=="home" else 0.12)
	walk_heading(top)
	stitched_paper(top,h)
	var strip_h := minf(126,(h-top)*0.30)
	status_strip(goals,top+strip_h*0.55,not roomy,strip_h>=105)
	var base := top+strip_h
	if loss:
		box(Rect2(30,base,372,2),SEAM)
		retry_panel(base,h-base,goals,true)
		return
	var footer := h-clampf((h-top)*0.13,40,59)
	var divider := footer-clampf((h-top)*0.105,34,49)
	var space := divider-base
	var words := instructions(goals)
	if roomy and words[0].begins_with("Tap Turing"):
		if goals.is_empty():
			words=["Two, then one across","Only the landing counts."]
		else:
			words=[objective(goals),"Stack the rings from largest to smallest." if board.run.rings_left()>0 else ""]
	if goals.is_empty() and words[0]==finish_text():
		words=["Only the landing counts.","Jump over obstacles in the way."]
	box(Rect2(30,base,372,2),SEAM)
	if space>=177 and course.boards.size()>1:
		route_diagram(base+space*0.25,space*0.5)
		base+=space*0.5
		box(Rect2(55,base,322,2),SEAM)
	elif space>=177 and not goals.is_empty() and not (learning() and board.selected):
		# A route or an exit occupies the spare page. The only dog to tap
		# is always the one on the playing board.
		var y := base+space*0.25
		finish_icon(Vector2(91,y),minf(88,space*0.43))
		var target := "Finish at the basket" if finish_kind()=="basket" else "Finish at the flag"
		lettering(target,Vector2(259,y-12),30,235,DEEP)
		var detail := "All tasks complete" if objective(goals)==finish_text() else "Finish the tasks first."
		small(detail,259,y+15,18,253,MUTED)
		base+=space*0.5
		box(Rect2(55,base,322,2),SEAM)
	hint_text(words,(base+divider)*0.5,true,divider-base)
	box(Rect2(30,divider,372,2),SEAM)
	play_actions(footer,true)

func route_diagram(y: float, height: float) -> void:
	for i in 2:
		var x := 111.0+210*i
		var side := Rules.side(course,i)
		var cell := floorf(minf(50.0,height-37)/side)
		var d := side*cell
		var origin := Vector2(x-d*0.5,y-13-d*0.5).round()
		var r := Rect2(origin,Vector2.ONE*d)
		box(r.grow(4),DEEP if i==board.floor_id else SEAM)
		for v in side:
			for u in side:
				var color := Color("a3d18b") if i==board.floor_id else Color("c3c8b4")
				box(Rect2(origin+Vector2(u,v)*cell,Vector2.ONE*cell),color if (u+v)%2 else WHITE)
		if i<board.floor_id:
			cut(r.grow(-4),EMERALD)
			glyph("check",r.get_center(),2,WHITE)
		small("Board %d   %d × %d"%[i+1,side,side],x,y+height*0.32,18,164,DEEP if i==board.floor_id else MUTED)
	glyph("next",Vector2(216,y-8),2.3,MUTED)

func crossing_view() -> void:
	if spread():
		scenery(course.place)
		box(view_rect(),Color("1e213895"))
		plaque(Rect2(board.position,board.size).grow(6),GOLD)
		var panel := centered(Vector2(216,size.y*0.5),Vector2(338,181))
		plaque(panel,CREAM)
		var mid := panel.get_center()
		lettering("Next board",mid-Vector2(0,48),32,292,DEEP)
		var side := Rules.side(course,1)
		lettering("%d × %d"%[side,side],mid,61,260,PLUM)
		small(move_count(board.run.limit-board.run.turns)+" left",mid.x,mid.y+52,20,270)
	title_sign(Places.name_of(course.place),Vector2(216,76),358,36)
	note_sign("Tap to skip",Vector2(216,size.y-64),248)
	touch(view_rect(),"skip",board.skip_ride)

func retry_detail(goals: Array) -> String:
	var outstanding: PackedStringArray=[]
	for g: Dictionary in goals:
		var n: int=g.total-g.done
		if n>0:
			var noun: String=GOAL_NAMES[g.kind]
			outstanding.append("%d %s%s"%[n,noun,"s" if n!=1 else ""])
	if outstanding.is_empty():
		if finish_kind()=="basket":
			return "Bring the balls back to the basket."
		return finish_text()+" to finish."
	return ", ".join(outstanding)+" left"

func retry_panel(top: float, height: float, goals: Array, paper := false) -> void:
	var room := minf(height,280)
	var start := top+(height-room)*0.5
	var second := board.floor_id>0
	var ink := DEEP if paper else WHITE
	var reason := "Out of moves" if board.run.turns>=limit else "No landings left"
	var y := start+clampf(room*0.17,20,49)
	lettering(reason,Vector2(216,y),39 if room>170 else 32,387,ink)
	y+=minf(room*0.18,36)
	small(retry_detail(goals),216,y,19,392,PLUM if paper else HINT)
	if second:
		y+=minf(room*0.15,28)
		small("Retry starts on board one.",216,y,18,379,ink)
	var button_h := clampf(room*0.31,51,65)
	var center_y := minf((start+room+y+14)*0.5,start+room-button_h*0.5-12)
	button(centered(Vector2(216,center_y),Vector2(306,button_h)),"Try again","nextwalk",retry,GOLD,"again",34)
