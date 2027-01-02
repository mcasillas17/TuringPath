class_name WalkStageView
extends "res://journey/guide.gd"

const Board := preload("res://game/board.gd")
const Daily := preload("res://core/daily.gd")
const Achievements := preload("res://core/achievements.gd")
const Foley := preload("res://journey/foley.gd")
const Rings := preload("res://game/ring_art.gd")
var family_index := -1
var walk_backdrop := ""
const BoardView := preload("res://game/board_view.tscn")
var board := BoardView.instantiate() as PuzzleBoard
var audio := Foley.new()
var course: Dictionary
var limit := 0
var optimal_moves := 0
var reward := ""
var first_memory := false
var last_pickup := ""
var pickup_time := 0.0
var observed_run: Rules
var previous_goals := []
var previous_board := 0
var previous_turn := 0
var confirming_restart := false
var dead_state_reason := ""

func _init() -> void:
	board.action_effect.connect(_play_board_effect)

func _play_board_effect(event: String) -> void:
	if screen=="walk":
		audio.play(event)
		match event:
			"land": haptic(10, 0.25)
			"fetch","ring","dig","hoop","pickup","pen": haptic(16, 0.45)
			"bark","rock": haptic(22, 0.60)

func start_level(index: int) -> void:
	if not walk_unlocked(index):
		return
	day=""
	chapter=find_chapter(index)
	last_chapter=chapter
	selected=index
	focus_index=index
	book.select(index)
	course=book.active()
	limit=book.answer.limit
	optimal_moves=book.answer.minimum
	remember_walk(index)
	save_profile()
	begin_attempt(true)
	# A passing car belongs to the street scene, not to a blocked tile.
	if course.place in ["redmond","seattle","kirkland","coyoacan","san_angel"]:
		audio.play("car")

func daily_walk() -> void:
	day=Time.get_date_string_from_system(true)
	var generated := Daily.generate_with_limit(day)
	course=generated.level
	limit=generated.limit
	optimal_moves=generated.minimum
	begin_attempt(true)

func retry() -> void:
	begin_attempt(false)

func begin_attempt(arriving: bool) -> void:
	walk_backdrop=Places.walk_scenery(course,selected+1 if day.is_empty() else 0)
	if screen=="walk":
		notice_time=0
	reward=""
	first_memory=false
	dead_state_reason=""
	board.setup(course,limit)
	board.outfit=current_outfit(course.place)
	collect_feedback()
	goto("walk")
	entering=arriving
	if arriving and complete.is_empty() and learning():
		board.attention_tile=board.run.state.y
		board.attention_time=0.46
	layout_board()

func layout_board() -> void:
	board.show_behind_parent = (screen=="confirm") or (board.riding and not spread())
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
	var scenic := walk_backdrop in Places.CITY
	var spare := maxf(0.0,size.y-w-304)
	var top := 164.0+(minf(spare,maxf(136.0,spare*0.82)) if scenic else spare*0.57)
	board.position=Vector2((432-w)/2,roundf(top))
	board.size=Vector2(w,w)

# Keep early-turn retries quick, but protect multi-move attempts (>= 3 turns)
# and second-board progress from accidental thumb taps.
func leave_attempt(restart := false) -> void:
	if restart and board.floor_id==0 and board.run.turns<3:
		retry()
	elif board.run.turns==0:
		exit_walk()
	else:
		confirming_restart=restart
		goto("confirm")

func confirm_view() -> void:
	# Keep the live board visible and dimmed underneath the modal by slicing the
	# single unbroken backdrop cleanly around board.get_rect().
	var vr := view_rect()
	var br := board.get_rect()
	if board.visible and br.has_area():
		var top_r := Rect2(vr.position, Vector2(vr.size.x, maxf(0.0, br.position.y - vr.position.y)))
		var bot_r := Rect2(Vector2(vr.position.x, br.end.y), Vector2(vr.size.x, maxf(0.0, vr.end.y - br.end.y)))
		var left_r := Rect2(Vector2(vr.position.x, br.position.y), Vector2(maxf(0.0, br.position.x - vr.position.x), br.size.y))
		var right_r := Rect2(Vector2(br.end.x, br.position.y), Vector2(maxf(0.0, vr.end.x - br.end.x), br.size.y))
		for strip in [top_r, bot_r, left_r, right_r]:
			if strip.has_area():
				walk_background(strip)
	else:
		walk_background()
	box(vr,Color("1510269c"))
	var center := Vector2(216,size.y*0.5)
	var r := centered(center,Vector2(388,332)*(0.96+0.04*settle(0.18)))
	plaque(r)
	var heading := "Restart both boards?" if confirming_restart and board.floor_id>0 else ("Restart this walk?" if confirming_restart else "Leave this walk?")
	var detail := "You’ll start again on board one." if board.floor_id>0 else "Your moves on this walk will reset."
	lettering(heading,center-Vector2(0,112),39,356,DEEP)
	small(detail,216,center.y-58,18,348)
	button(centered(center+Vector2(0,20),Vector2(315,61)),"Keep playing","stay",goto.bind("walk"),GOLD,"play",33)
	button(centered(center+Vector2(0,100),Vector2(315,56)),"Restart" if confirming_restart else "Leave walk","confirm",retry if confirming_restart else exit_walk,CREAM,"again" if confirming_restart else "back",31)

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
		if book != null:
			book.save_repo.record_daily(day, board.run.turns, course, limit)
	else:
		first_memory=not chapters.any(func(c: Dictionary) -> bool: return c.place==course.place and c.count>0)
		book.record_completion(board.run.turns)
		reward=book.award_bandana()
		if book.completed(selected) and selected not in complete:
			complete[selected]=true
			chapters[chapter].count+=1
		if first_memory and book.progress_error.is_empty():
			record_memory(course.place,selected+1,board.outfit)
		Achievements.record_perfect_walk(profile,course,board.run.turns,book.answer.minimum)
		remember_walk(selected,true)
		if not book.progress_error.is_empty() or not book.wardrobe_error.is_empty():
			say("Couldn’t save this walk. Try again.")
	for field: Dictionary in course.boards:
		var stats := counting(field)
		for key in stats:
			profile.set_value("stats",key,int(profile.get_value("stats",key,0))+stats[key])
	save_profile()
	if connected != null and connected.has_method("notify_walk_completed"):
		connected.call("notify_walk_completed",book,profile,complete)
	audio.play("win")
	goto("won")

func board_event() -> void:
	if screen!="walk":
		return
	layout_board()
	var run := board.run
	if not board.busy():
		var entered_b2 := board.floor_id==1 and board.floor_id!=previous_board
		if run!=observed_run or run.turns!=previous_turn or board.floor_id!=previous_board:
			collect_feedback()
			check_dead_state(entered_b2)
		if run.won():
			finish_walk()
		elif run.lost():
			goto("lost")
	queue_redraw()

func toggle_peek() -> void:
	if course.boards.size()<2 or board.floor_id!=0 or board.busy() or board.riding:
		return
	board.peeking=not board.peeking
	board.selected=false
	board.active_power=""
	board.redraw_layers(true, true)
	queue_redraw()

func check_dead_state(entered_b2: bool) -> void:
	var run := board.run
	if run==null or run.won() or run.lost():
		dead_state_reason=""
		return
	var vals := run.items.values()
	var held := run.powers()
	if "rock" in vals and "bark" not in held and "bark" not in vals:
		dead_state_reason="No Bark left for rock"
		return
	var need_sheep := "pen" in vals or ("gate" in vals and not Items.gate_open(course.boards[board.floor_id],run.items))
	if need_sheep and vals.filter(Items.sheep).is_empty():
		dead_state_reason="No loose sheep left"
		return
	if entered_b2:
		var left := run.limit-run.turns
		if Solver.min_moves_from(course,run.state,run.items,left)==-1:
			dead_state_reason="Not enough moves for Board 2"
			return
	if board.floor_id==0:
		dead_state_reason=""

# Each entry is one independent task. The three rings share ONE ordered
# task. A ball, hoop or sheep can be addressed at any point in that order.
const GOAL_LABELS := {"rings":"Stack in order","balls":"Fetch","hoop":"Hoops","dig":"Dig","pen":"Sheep"}
const GOAL_NAMES := {"rings":"ring","balls":"ball","hoop":"hoop","dig":"bone","pen":"pen"}
const HINT := Color("ffebae")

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

func pickups() -> Array:
	return course.boards[board.floor_id].get("errands", [])

func collect_feedback() -> void:
	var goals := goal_items()
	last_pickup=""
	if observed_run==board.run and board.floor_id==previous_board:
		if board.run.last_treat:
			last_pickup="+1 move!"
		for i in goals.size():
			var g: Dictionary=goals[i]
			if g.done>previous_goals[i].done:
				match g.kind:
					"rings": last_pickup=["Red ring stacked","Yellow ring stacked","Tower complete!"][g.done-1]
					"balls":
						last_pickup="Ball collected!"
						var slot: int = course.boards[board.floor_id].balls.find(board.run.state.y)
						if slot >= 0 and slot < pickups().size():
							var key: String=pickups()[slot]
							if key.begins_with("garage"):
								last_pickup="Car %s parked!"%key.right(1)
							elif key.begins_with("arch"):
								last_pickup="Gate %s!"%key.right(1)
							else:
								last_pickup="Found the %s!" % ErrandArt.NAMES[key]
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
			FetchArt.draw_basket(self,centered(center.round(),Vector2.ONE*d),(1<<total)-1,total,tick,pickups())
		_: item(finish_kind(),center,d,0,tick)

func learning() -> bool:
	if family_index >= 0:
		return false
	return selected<2 if day.is_empty() else complete.is_empty()

# The ticket always carries the objective. Reserve the sign for the title,
# a short introductory cue or feedback. Nothing covers the live grid.
func walk_cue() -> String:
	if board.busy():
		return ""
	if board.peeking:
		return "Board 2 preview · Tap to return"
	if board.powered:
		return board.active_power.capitalize()
	if board.selected:
		if learning():
			return "Two, then one across"
		if board.run.targets().is_empty() and not board.run.powers().is_empty():
			return "Choose a power"
	elif not last_pickup.is_empty():
		return last_pickup
	elif not dead_state_reason.is_empty():
		return dead_state_reason
	elif learning():
		return "Tap Turing" if board.run.turns==0 else "Tap Turing again"
	return ""

func move_count(n: int) -> String:
	return "1 move" if n==1 else "%d moves"%n

func power_pressed(kind: String) -> void:
	if board.busy() or board.peeking or kind not in board.run.powers():
		return
	if board.run.targets(kind).is_empty():
		say("No target for "+kind.capitalize())
		return
	# One-tap power activation: auto-select Turing if he isn't selected yet.
	if not board.selected:
		board.attention_time=0.0
		board.selected=true
	notice_time=0
	haptic(12, 0.35)
	board.toggle_power(kind)

func walk_heading(height: float) -> void:
	# Always expose a visible '?' Guide button alongside Back and Sound so rules
	# are discoverable before failing, while keeping the title sign uncluttered.
	var cy := roundf(minf(58,height*0.5))-2
	var loss := screen=="lost"
	square(34,cy,"back",exit_walk if loss else leave_attempt)
	button(Rect2(316,cy-24,48,48),"","guide" if loss else "help",guide.bind("lost" if loss else "walk",course,board.floor_id,board.run),CREAM,"help")
	square(398,cy,"sound" if audio.enabled else "quiet",view_requested.emit.bind("sound"))
	var tag := "Walk %d"%(selected+1) if day.is_empty() else "Daily Walk  •  "+day
	if family_index >= 0:
		tag = "Family walk %d" % (family_index+1)
	if course.boards.size()>1:
		tag+="   •   Board %d/2"%(board.floor_id+1)
	elif day.is_empty():
		tag+="   •   "+walk_place_name()
	var panel_h := minf(81,height-9)
	var panel_w := 244.0
	var x := 187.0
	var y := cy-roundf(16*(1.0-settle(0.17)))
	trail_sign(centered(Vector2(x,y),Vector2(panel_w,panel_h)),false)
	var cue := "" if loss else walk_cue()
	if not loss and notice_time>0:
		cue=notice
	elif learning() and not loss and not board.selected and not board.busy() and day.is_empty() and course.boards.size()==1:
		tag="Walk %d   •   %s"%[selected+1,cue]
		cue=""
	small(tag,x,y-roundf(panel_h*0.19),16,panel_w-24,HINT)
	lettering(course.title if cue.is_empty() else cue,Vector2(x,y+13),35 if panel_h>=76 else 31,panel_w-24,WHITE)

func draw_moves(x: float, y: float, width: float) -> void:
	var left := board.run.limit-board.run.turns
	var color: Color=ROSE[0] if left<=2 or not dead_state_reason.is_empty() else DEEP
	if width<118:
		lettering(str(left),Vector2(x,y-10),44,width-6,color)
		small("move left" if left==1 else "moves left",x,y+17,15,width-6,DEEP)
	else:
		lettering(str(left),Vector2(x-28,y),56,width*0.48,color)
		small("move" if left==1 else "moves",x+26,y-10,16,61,DEEP)
		small("left",x+26,y+10,16,61,DEEP)

func ring_slots(x: float, y: float, width: float, done: int) -> void:
	var gap := minf(52.0,width*0.30)
	for i in 3:
		var at := Vector2(x+(i-1)*gap,y)
		mounted(Rings.ring(i),at,minf(46,gap*0.88))
		if i<done:
			var p := at+Vector2(gap*0.22,7)
			cut(centered(p,Vector2(20,17)),EMERALD,4)
			glyph("check",p,1.15,WHITE)
		elif i==done:
			box(centered(at+Vector2(0,18),Vector2(minf(27,gap*0.64),3)),DEEP)
		if i<2:
			glyph("next",at+Vector2(gap*0.54,0),0.95,PLUM)

func task_counter(g: Dictionary, x: float, y: float, w: float, tall: bool) -> void:
	if g.kind=="balls" and not pickups().is_empty():
		var mode: String=course.boards[board.floor_id].get("race","")
		var label_text: String="Find" if g.done<g.total else "Found!"
		if mode=="lap":
			label_text="Gate %d next"%(g.done+1) if g.done<g.total else "Reach the flag"
		elif mode=="pit":
			label_text="Find a car" if g.done<g.total else "Reach the flag"
			if g.done%2:
				for slot in range(1,g.total,2):
					if board.run.state.z & (1<<slot) and Rules.race_target(mode,board.run.state.z,slot):
						label_text="Park car %d"%((slot+1)/2)
		small(label_text,x,y-17,16,w-8,DEEP)
		var gap := minf(43.0,(w-10)/pickups().size())
		for i in pickups().size():
			var at := Vector2(x+(i-(pickups().size()-1)*0.5)*gap,y+14)
			mounted(ErrandArt.icon(pickups()[i]),at,minf(34.0,gap-2))
			if not (board.run.state.z & (1<<i)):
				glyph("check",at+Vector2(13,6),1.2,EMERALD)
		return
	var label: String=GOAL_LABELS[g.kind]
	if g.kind=="balls" and board.run.rings_left()>0 and w>=145:
		label="Fetch anytime"
	small(label,x,y-(20 if tall else 16),17 if tall else 15,w-8,DEEP)
	var at := Vector2(x,y+(16 if tall else 13))
	if g.kind=="rings":
		ring_slots(x,at.y,w-6,g.done)
		return
	var tex := FetchArt.ball(0,0) if g.kind=="balls" else FieldArt.icon("sheep" if g.kind=="pen" else g.kind)
	mounted(tex,at-Vector2(minf(24,w*0.23),0),minf(34,w*0.36))
	at.x+=minf(22,w*0.21)
	if g.done==g.total:
		glyph("check",at,1.8,EMERALD)
	else:
		lettering("%d/%d"%[g.done,g.total],at,30,w*0.49,DEEP)

func status_strip(goals: Array, y: float, tall := false) -> void:
	var start := 20.0
	var tower: bool=not goals.is_empty() and goals[0].kind=="rings"
	var width := 154.0 if goals.is_empty() else (122.0 if goals.size()<3 else 96.0)
	draw_moves(start+width*0.5,y,width)
	start+=width
	box(Rect2(start,y-28,2,56),SEAM)
	if goals.is_empty():
		var x := (start+414)*0.5
		var label_width := minf(405-start-56,TITLE.get_string_size(finish_text(),HORIZONTAL_ALIGNMENT_LEFT,-1,30).x)
		finish_icon(Vector2(x-label_width*0.5-7,y),55)
		lettering(finish_text(),Vector2(x+30,y),30,405-start-56,DEEP)
		return
	# On 3+ goal boards, stack cleanly in two compact rows on the right of Moves
	# so icons and counters never crowd dividers.
	if goals.size()>=3:
		var right_w := 412.0-start
		var top_y := y-17.0
		var bot_y := y+18.0
		if tower:
			var ring_w := right_w*0.52
			ring_slots(start+ring_w*0.5,y+2,ring_w-8,goals[0].done)
			small(GOAL_LABELS["rings"],start+ring_w*0.5,y-22,13,ring_w-6,DEEP)
			var col_x := start+ring_w+2
			box(Rect2(col_x-2,y-28,2,56),SEAM)
			var rem_w := 412.0-col_x
			var others := goals.slice(1)
			for idx in others.size():
				var g: Dictionary = others[idx]
				var ry := top_y if idx==0 else bot_y
				var tex := FetchArt.ball(0,0) if g.kind=="balls" else FieldArt.icon("sheep" if g.kind=="pen" else g.kind)
				mounted(tex,Vector2(col_x+22,ry),24)
				left_text(GOAL_LABELS[g.kind],col_x+38,ry,14,rem_w-82,DEEP,SANS_BOLD)
				if g.done==g.total:
					glyph("check",Vector2(col_x+rem_w-22,ry),1.5,EMERALD)
				else:
					lettering("%d/%d"%[g.done,g.total],Vector2(col_x+rem_w-24,ry),24,44,DEEP)
			return
		var cols := ceili(goals.size()/2.0)
		var cw := right_w/cols
		for idx in goals.size():
			var g: Dictionary = goals[idx]
			var cx := start+(idx%cols)*cw
			var ry := top_y if idx<cols else bot_y
			var tex := FetchArt.ball(0,0) if g.kind=="balls" else FieldArt.icon("sheep" if g.kind=="pen" else g.kind)
			mounted(tex,Vector2(cx+20,ry),24)
			if g.done==g.total:
				glyph("check",Vector2(cx+cw*0.5+14,ry),1.5,EMERALD)
			else:
				lettering("%d/%d"%[g.done,g.total],Vector2(cx+cw*0.5+14,ry),24,cw-42,DEEP)
		return
	var space := 412.0-start
	var ring_width := minf(space,clampf(space-(goals.size()-1)*93,128,177)) if tower else 0.0
	if tower and goals.size()==1:
		ring_width=space
	var column := (space-ring_width)/maxi(1,goals.size()-int(tower))
	for i in goals.size():
		var g: Dictionary=goals[i]
		var w := ring_width if g.kind=="rings" else column
		if i>0:
			box(Rect2(start,y-26,2,52),SEAM)
		task_counter(g,start+w*0.5,y,w,tall)
		start+=w

# Reserve one stable position per power that exists in this puzzle. Keep
# counts visible across both boards, even when an ability is depleted.
func walk_powers() -> Array[String]:
	var result: Array[String]=[]
	for kind: String in Items.POWERS:
		for field: Dictionary in course.boards:
			if kind in field.get("items",{}).values():
				result.append(kind)
				break
	return result

func power_slot(rect: Rect2, kind: String, amount: int) -> void:
	var active := board.active_power==kind
	var id := "power_"+kind
	var center := rect.get_center().round()
	var face := center+Vector2(0,3 if held_id==id else 0)
	if active:
		cut(centered(face,rect.size-Vector2(4,2)),GOLD[0],10)
		cut(centered(face,rect.size-Vector2(10,8)),EMERALD,8)
	var icon := face-Vector2(4,12)
	var tint := Color.WHITE if amount else Color("98b5b0")
	draw_texture_rect(FieldArt.icon(kind),centered(icon,Vector2(46,46)),false,tint)
	var badge := icon+Vector2(18,12)
	cut(centered(badge,Vector2(24,22)),NIGHT,6)
	cut(centered(badge,Vector2(20,18)),YELLOW if amount else Color("30544f"),5)
	lettering(str(amount),badge,21,18,PLUM if amount else WHITE)
	lettering(kind.capitalize(),face+Vector2(0,22),15,rect.size.x-8,WHITE if amount else Color("c7dcd2"),0,SANS_BOLD)
	if amount:
		touch(rect,id,power_pressed.bind(kind))

func play_actions(y: float) -> void:
	var types := walk_powers()
	var can_peek: bool = course.boards.size()>1 and board.floor_id==0 and not board.riding
	if types.is_empty():
		if can_peek:
			var peek_label := "Board 1" if board.peeking else "Board 2"
			button(Rect2(34,y-33,164,66),peek_label,"peek",toggle_peek,JADE if board.peeking else CREAM,"map",30)
			button(Rect2(212,y-33,186,66),"Restart","again",leave_attempt.bind(true),CREAM,"again",32)
		else:
			# Demote Restart to secondary Cream so destructive resets never compete as hero Gold.
			button(centered(Vector2(216,y),Vector2(214,66)),"Restart","again",leave_attempt.bind(true),CREAM,"again",36)
		return
	var held := board.run.powers()
	var any_held := not held.is_empty()
	if can_peek:
		var slot_w := 66.0 if types.size()==3 else (82.0 if types.size()==2 else 90.0)
		var rack_width := types.size()*slot_w+14
		var peek_w := 76.0 if types.size()==3 else (86.0 if types.size()==2 else 112.0)
		var restart_width := minf(164.0,404.0-rack_width-peek_w-16.0)
		var total_w := rack_width+8+peek_w+8+restart_width
		var start := roundf((432.0-total_w)*0.5)
		var rack := Rect2(start,y-46,rack_width,92)
		if any_held:
			trail_sign(rack,false)
		else:
			signboard(rack)
		for i in types.size():
			var kind := types[i]
			var area := Rect2(start+7+i*slot_w,y-38,slot_w,76)
			power_slot(area,kind,held.count(kind))
		var peek_label := ("B1" if board.peeking else "B2") if peek_w<96 else ("Board 1" if board.peeking else "Board 2")
		button(Rect2(rack.end.x+8,y-33,peek_w,66),peek_label,"peek",toggle_peek,JADE if board.peeking else CREAM,"",26)
		button(Rect2(rack.end.x+16+peek_w,y-33,restart_width,66),"Restart","again",leave_attempt.bind(true),CREAM,"again" if restart_width>=118 else "",28)
		return
	var width := 78.0 if types.size()==3 else 94.0
	var rack_width := types.size()*width+18
	var restart_width := minf(178,392-rack_width)
	var start := roundf((432-rack_width-12-restart_width)*0.5)
	var rack := Rect2(start,y-46,rack_width,92)
	if any_held:
		trail_sign(rack,false)
	else:
		# Quiet dark-spruce tray when no powers have been collected yet.
		signboard(rack)
	for i in types.size():
		var kind := types[i]
		var area := Rect2(start+9+i*width,y-38,width,76)
		power_slot(area,kind,held.count(kind))
	button(Rect2(rack.end.x+12,y-33,restart_width,66),"Restart","again",leave_attempt.bind(true),CREAM,"again",32)

func walk_view() -> void:
	if board.riding:
		crossing_view()
	else:
		draw_playfield()

func walk_background(clip := Rect2()) -> void:
	var vr := view_rect()
	var key: String=walk_backdrop if not walk_backdrop.is_empty() else course.place
	var bounds := vr.intersection(clip) if clip.has_area() else vr
	if not bounds.has_area():
		return
	# Keep the skyline clear of the header. The foreground runs underneath
	# the grid, so neither piece needs to be stretched to a portrait aspect.
	# A short window cannot fit the full market sign above the move panel.
	var top := 102.0 if key=="pike_place" else 96.0
	var room := board.position.y-86-top
	var required := vr.size.x*0.25 if key=="pike_place" else 68.0
	if spread() or key not in Places.CITY or room<required or vr.size.x>=554:
		var margin := board.position.x-vr.position.x
		if spread() and key=="reforma":
			# Frame the column between the board and controls in landscape.
			vr=vr.grow_side(SIDE_LEFT,vr.size.x*0.065)
		Places.backdrop(self,vr,key,0.24,bounds,margin)
		return
	var split := board.position.y+6
	var header := Rect2(vr.position,Vector2(vr.size.x,top-vr.position.y)).intersection(bounds)
	if header.has_area():
		box(header,SPRUCE)
	var sky := Rect2(vr.position.x,top,vr.size.x,split-top)
	var upper := sky.intersection(bounds)
	if upper.has_area():
		Places.backdrop(self,sky,key,0.22 if key=="reforma" else 0.0,upper)
	var lower := Rect2(vr.position.x,split,vr.size.x,vr.end.y-split).intersection(bounds)
	if lower.has_area():
		Places.backdrop(self,vr,key,1.0,lower)

func draw_playfield() -> void:
	var goals := goal_items()
	var loss := screen=="lost"
	# Draw right up to the glass. Only interactive elements need to stay
	# below the camera inset. The grid stays fixed when a power is picked up.
	walk_background()
	warm_vignette(view_rect(), 0.24)
	if spread():
		spread_playfield(goals,loss)
		return
	var top := board.position.y
	var bottom := top+board.size.y
	walk_heading(top-86)
	paper_card(Rect2(12,top-86,408,80))
	status_strip(goals,top-45)
	if loss:
		cut(Rect2(10,bottom+3,412,size.y-bottom-8),SPRUCE,10)
		retry_panel(bottom,size.y-bottom,goals)
		return
	play_actions(roundf((bottom+size.y)*0.5)-3)

func spread_playfield(goals: Array, loss: bool) -> void:
	var h := size.y
	var top := clampf(h*0.26,88,h-310)
	walk_heading(top)
	var strip_h := clampf(h*0.19,86,112)
	var base := top+strip_h+12
	var footer := h-clampf(h*0.17,74,104)
	if not loss and not compact():
		# Unify the right pane on book/wide screens into a cohesive journal sheet.
		var sheet := Rect2(8,top-6,416,footer+56-(top-6))
		paper_card(sheet)
	else:
		paper_card(Rect2(12,top,408,strip_h))
	status_strip(goals,top+strip_h*0.5,strip_h>=105)
	if loss:
		paper_card(Rect2(12,base,408,h-base-9))
		retry_panel(base,h-base-9,goals,true)
		return
	var space := footer-60-base
	if course.boards.size()>1 and space>=123:
		var height := minf(159,space)
		var cy := base+space*0.5
		if compact():
			paper_card(centered(Vector2(216,cy),Vector2(368,height)))
		route_diagram(cy,height-14)
	elif not compact() and space>=96:
		# Give single-board book/wide walks a helpful rule card inside the clipboard.
		var tip_y := base+space*0.5
		box(Rect2(34,base+2,364,2),SEAM)
		small(walk_place_name(),216,tip_y-16,17,340,MUTED)
		lettering(course.title,Vector2(216,tip_y+14),34,352,DEEP)
	play_actions(roundf(footer))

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
		scenery(walk_backdrop)
		box(view_rect(),Color("1e213895"))
		plaque(Rect2(board.position,board.size).grow(6),GOLD)
		var panel := centered(Vector2(216,size.y*0.5),Vector2(338,181))
		plaque(panel,CREAM)
		var mid := panel.get_center()
		lettering("Next board",mid-Vector2(0,48),32,292,DEEP)
		var side := Rules.side(course,1)
		lettering("%d × %d"%[side,side],mid,61,260,PLUM)
		small(move_count(board.run.limit-board.run.turns)+" left",mid.x,mid.y+52,20,270)
	title_sign(walk_place_name(),Vector2(216,76),358,36)
	note_sign("Tap to skip",Vector2(216,size.y-64),248)
	touch(view_rect(),"skip",board.skip_ride)

func retry_detail(goals: Array) -> String:
	var outstanding: PackedStringArray=[]
	for g: Dictionary in goals:
		var n: int=g.total-g.done
		if n>0:
			if g.kind=="balls" and not pickups().is_empty():
				for i in pickups().size():
					if board.run.state.z & (1<<i):
						outstanding.append(ErrandArt.NAMES[pickups()[i]])
				continue
			var noun: String=GOAL_NAMES[g.kind]
			outstanding.append("%d %s%s"%[n,noun,"s" if n!=1 else ""])
	if outstanding.is_empty():
		if finish_kind()=="basket":
			return "Return to the basket."
		return finish_text()+" to finish."
	return ", ".join(outstanding)+" left"

func retry_panel(top: float, height: float, goals: Array, paper := false) -> void:
	var room := minf(height,280)
	var start := top+(height-room)*0.5
	var second := board.floor_id>0
	var ink := DEEP if paper else WHITE
	var reason := "Out of moves" if board.run.turns>=board.run.limit else "No landings left"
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


func walk_place_name() -> String:
	if walk_backdrop in Places.CITY:
		return Places.name_of(walk_backdrop)
	var catalog := get_node_or_null("/root/AppCatalog") if is_inside_tree() else null
	return catalog.place_name(course.place) if catalog else Places.name_of(course.place)
