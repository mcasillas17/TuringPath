class_name FieldGuideView
extends "res://journey/journal.gd"

# Keep each line short enough for a 320 px screen. A walk replaces the
# general finish lesson with the actual exit on this board.
const LESSONS := {
	"jump":["L-shaped jumps","Tap Turing, then a blue","square. Go two squares","one way, then one across."],
	"flag":["Heading home","Finish the tasks, then land","on the flag, door or basket.","Only landings count."],
	"ball":["Fetch!","Land on every ball. Fetch","them in any order, even","between other tasks."],
	"ring":["Stack the rings","Land on red, then yellow,","then blue. Turing stacks","each ring for you."],
	"hoop":["Agility course","Land in every striped hoop","in any order. Each hoop","vanishes as you go."],
	"tunnel_a":["Agility tunnel","Land on a letter to pop out","at its twin. Either way, it","takes just one move."],
	"mud":["Muddy paws","Slide one square per arrow.","A chain of arrows counts","as a single move."],
	"ice1":["Watch for cracks","Clear ice lasts three visits.","One crack means two left.","Many cracks mean one."],
	"dig":["Buried treasure","Land on each mound to dig","up a bone. You can’t land","on the hole it leaves."],
	"blue":["Trash day","Blue trucks move one tile,","green two (middle is safe).","Avoid trucks and stripes."],
	"scooter":["Lime scooters","Scooters go two diagonally","(middle is safe) and turn","around at barriers."],
	"bike":["Tamales by bike","Cyclists move one square.","At barriers they turn right","until the way is clear."],
	"dog":["A new friend","Dogs take one step, then","turn right. Leave their next","square free."],
	"sheep":["Round them up","Land on or beside sheep to","push them away. Guide one","sheep into each pen."],
	"roam":["Wandering sheep","These sheep move even","when you’re far away. They","reverse at obstacles."],
	"gate":["Hold the gate","Keep a sheep on the plate","to open the gate. It shuts","when the sheep moves."],
	"dash":["Dash","Pick up the arrow. Tap","Turing, then Dash for","a row or column jump."],
	"diagonal":["Diagonal","Pick up the arrow, then tap","Turing and Diagonal","for one diagonal jump."],
	"bark":["Bark","Tap a rock to break it and","scatter sheep, or tap Turing","to scatter & pause traffic."],
	"treat":["Papá’s treats","Land on steak or chicken","to gain one move. Each","bite works once."],
	"pit":["Pit stop","Pick up one car. Land on","the matching garage before","taking another car."],
	"lap":["Final lap","Land on gates 1, 2 and 3","in order. Then land on","the flag."],
	"inventory":["Carry powers","Keep every pickup this walk.","Tap Turing, then a power.","Using it costs one move."],
	"sign":["Two stops","Both boards share a move","limit. Each retry takes you","back to board one."]
}
const GUIDE_CATS := [
	["all", "All", []],
	["goals", "Goals", ["jump","flag","ball","ring","hoop","dig","sheep","pit","lap"]],
	["terrain", "Terrain", ["tunnel_a","mud","ice1","gate"]],
	["actors", "Actors", ["blue","scooter","bike","dog","roam"]],
	["powers", "Powers", ["dash","diagonal","bark","treat","inventory","sign"]]
]
var guide_from := "title"
var guide_place := "park"
var guide_page := 0
var guide_cat := "all"
var tips: Array[Array] = []

func guide(from: String, course: Dictionary = {}, floor_id := 0, run: Rules = null) -> void:
	guide_from=from
	guide_place=Places.walk_scenery(course,selected+1 if day.is_empty() else 0) if course.has("place") else "park"
	guide_page=0
	guide_cat="all"
	tips.clear()
	if course.is_empty():
		_load_guide_category("all")
	else:
		board_lessons(course,floor_id,run)
	goto("guide")

func _load_guide_category(cat: String) -> void:
	guide_cat=cat
	guide_page=0
	tips.clear()
	var allowed: Array = []
	for entry: Array in GUIDE_CATS:
		if entry[0]==cat:
			allowed=entry[2]
			break
	for key: String in LESSONS:
		if allowed.is_empty() or key in allowed:
			tips.append([key]+LESSONS[key])
	queue_redraw()

static func board_exit(course: Dictionary, floor_id: int) -> String:
	if floor_id+1<course.boards.size():
		return "lift" if course.place=="home" else "sign"
	if not course.boards[floor_id].balls.is_empty() and not course.boards[floor_id].has("race"):
		return "basket"
	return "exit" if course.place=="home" else "flag"

func finish_lesson(course: Dictionary, floor_id: int, tasks_left: bool) -> Array:
	var kind := board_exit(course,floor_id)
	if kind in ["lift","sign"]:
		var name_text := "Take the elevator" if kind=="lift" else "Follow the sign"
		var next_side := Rules.side(course,floor_id+1)
		if next_side!=Rules.side(course,floor_id):
			return [kind,name_text,"Land here for board two.","The grid changes to %d × %d."%[next_side,next_side],"Save moves for both."]
		if not tasks_left:
			return [kind,name_text,"Land here for board two.","Both boards share the","same move limit."]
		return [kind,name_text,"Finish your tasks and land","here. Your powers and spare","moves go to board two."]
	if kind=="basket":
		return [kind,"Back to the basket","When all tasks are done,","land on the basket. Save a","move for the trip back."]
	var heading := "Find the door" if kind=="exit" else "Reach the flag"
	if tasks_left:
		return [kind,heading,"Finish every task, then","land here. Save a move","for the last jump."]
	return [kind,heading,"Land here to finish. You","can jump over obstacles.","Only the landing counts."]

func board_lessons(course: Dictionary, floor_id: int, run: Rules) -> void:
	var field: Dictionary = course.boards[floor_id]
	var kinds: Array = field.get("items",{}).values()
	var remaining := run.items.values() if run else kinds
	var present := {}
	var goals := {}
	if field.has("tower"):
		present.ring=true
		if not run or run.rings_left()>0:
			goals.ring=true
	if not field.balls.is_empty():
		present.ball=true
		if not run or run.remaining()>0:
			goals.ball=true
	for goal: String in ["pen","dig","hoop"]:
		if goal in remaining:
			goals["sheep" if goal=="pen" else goal]=true
	var powers := 0
	for kind: String in kinds:
		var family := kind.get_slice("_",0)
		var key: String = {"tunnel":"tunnel_a","ice2":"ice1","ice3":"ice1","pen":"sheep","plate":"gate","rock":"bark"}.get(family,family)
		present["treat" if kind in Items.TREATS else key]=true
		if kind in Items.POWERS:
			powers+=1
	# Keep held powers (including any from board one), the trick on
	# this board and the outstanding tasks ahead of completed objectives.
	var priorities := {}
	if field.has("race"):
		present.erase("ball")
		goals.erase("ball")
		priorities[field.race]=true
	var held := run.powers() if run else []
	for kind: String in held:
		priorities[kind]=true
	if powers>1 or held.size()>1 or (powers>0 and held.any(func(k: String) -> bool: return k not in kinds)):
		priorities.inventory=true
	if present.has("green") and not present.has("blue"):
		priorities.green=true
	for mechanic: String in ["treat","gate","roam","tunnel_a","mud","ice1","blue","scooter","bike","dog","bark","dash","diagonal"]:
		if not priorities.is_empty():
			break
		if mechanic in present:
			priorities[mechanic]=true
	if present.is_empty() and course.boards.size()==1:
		priorities.jump=true
	priorities.merge(goals)
	var finish_slot := mini(2,priorities.size())
	# Once the tasks are done, show the exit first. Also introduce changes
	# of board size on simple crossings without a power to carry.
	if goals.is_empty() and not priorities.has("jump") and not priorities.has("gate"):
		finish_slot=0
	elif floor_id+1<course.boards.size() and goals.size()==1 and powers==0 and Rules.side(course,floor_id)!=Rules.side(course,floor_id+1):
		finish_slot=0
	if floor_id>0:
		priorities.sign=true
	for key: String in LESSONS:
		if key in present:
			priorities[key]=true
	priorities.jump=true
	for key: String in priorities:
		var lesson: Array
		if key=="ball" and field.has("errands"):
			lesson=[field.errands[0],"Family errands","Land on the pictured items","in any order. Then bring","them back to the basket."]
		elif key=="ring" and present.has("ball"):
			lesson=["ring","Stack the rings","Jump on red, then yellow,","then blue. You can fetch","a ball at any time."]
		elif key=="sheep" and "pen" not in kinds:
			lesson=["sheep","Move the sheep","Land beside a sheep to","push it away, or land on it","to nudge it forward."]
		elif key=="green":
			lesson=["green","Trash day","Green trucks move two tiles;","the middle square is safe.","Avoid trucks and stripes."]
		elif key=="sign":
			lesson=["again"]+LESSONS.sign
		else:
			lesson=[key]+LESSONS[key]
		tips.append(lesson)
	tips.insert(finish_slot,finish_lesson(course,floor_id,not goals.is_empty()))

func turn_guide(step: int) -> void:
	guide_page=posmod(guide_page+step,ceili(tips.size()/3.0))
	queue_redraw()

func jump_diagram(center: Vector2, diameter: float, progress := 1.0) -> void:
	# A two-by-three inset, with the turn and the landing both on tile centers.
	var cell := floorf(diameter/3)
	var origin := (center-Vector2(cell,cell*1.5)).round()
	box(Rect2(origin,Vector2(2,3)*cell).grow(2),NIGHT)
	for y in 3:
		for x in 2:
			var tile := Rect2(origin+Vector2(x,y)*cell,Vector2.ONE*cell)
			var landing := x==1 and y==0
			box(tile,BLUE[0] if landing else (Color("b7d483") if (x+y)%2 else Color("f5e6ac")))
	var start := origin+Vector2(0.5,2.5)*cell
	var end := origin+Vector2(1.5,0.5)*cell
	var line := maxf(2,floorf(cell*0.2))
	box(Rect2(start.x-line/2,end.y-line/2,line,2*cell+line),PLUM)
	box(Rect2(start.x,end.y-line/2,cell*0.5,line),PLUM)
	# Trace the two straight squares before turning into the blue landing.
	if progress<1.0:
		var dot := start+Vector2(maxf(0.0,progress*3-2),-minf(2.0,progress*3))*cell
		draw_circle(dot,cell*0.20,NIGHT)
		draw_circle(dot,cell*0.15,GOLD[0])
	draw_circle(start,cell*0.36,NIGHT)
	draw_circle(start,cell*0.29,YELLOW)
	paw(start,cell*0.42,PLUM)
	glyph("next",end,maxf(1,floorf(cell/12)),WHITE)

func lesson_icon(key: String, center: Vector2, d: float) -> void:
	if key != "ball" and key in ErrandArt.NAMES:
		mounted(ErrandArt.icon(key),center,d)
		return
	match key:
		"treat","pit","lap":
			var icons: Array={"treat":["steak","chicken"],"pit":["car1","garage1"],"lap":["arch1","arch2","arch3"]}[key]
			for i in icons.size():
				mounted(ErrandArt.icon(icons[i]),center+Vector2((i-(icons.size()-1)*0.5)*d/icons.size(),0),d/icons.size()*1.08)
		"jump": jump_diagram(center,d*1.15)
		"flag","exit","lift": item(key,center,d,0,int(clock*12) if ambient_motion else 0)
		"basket": FetchArt.draw_basket(self,centered(center.round(),Vector2.ONE*d),1,1,0)
		"again": glyph("again",center,d/19,EMERALD)
		"ball": item("ball",center,d*1.3)
		"ring": mounted(preload("res://game/ring_art.gd").tower(3),center,d)
		"inventory":
			mounted(FieldArt.icon("dash"),center-Vector2.ONE*d*0.19,d*0.56)
			mounted(FieldArt.icon("diagonal"),center+Vector2.ONE*d*0.19,d*0.56)
		_: mounted(FieldArt.icon(key),center,d*0.93)

func guide_view() -> void:
	scenery(guide_place)
	box(view_rect(),Color("1d172c69"))
	var pages := ceili(tips.size()/3.0)
	var show_cats := guide_from=="title" and not compact()
	var top := 148.0 if show_cats else 101.0
	var step := floorf((size.y-top-94)/3)
	var center := Vector2(216,size.y-51)
	var span := 306.0
	var header := Vector2(216,46)
	if compact():
		top=6
		step=floorf((size.y-4)/3)
		center=extra_pane.get_center()+Vector2(0,139)
		span=minf(span,extra_pane.size.x-80)
		header=extra_pane.get_center()-Vector2(0,146)
		if guide_from=="title":
			perched(extra_pane.get_center(),minf(190,extra_pane.size.x*0.52))
		else:
			var art := extra_pane.get_center()-Vector2(0,31)
			lesson_icon(tips[guide_page*3][0],art,minf(118,extra_pane.size.x*0.42))
			note_sign(Places.name_of(guide_place),art+Vector2(0,100),extra_pane.size.x-24,30)
	square(header.x-span/2-15,header.y,"back",view_requested.emit.bind(guide_from))
	title_sign("Field guide",header+Vector2(8,0),span-34,43)
	if show_cats:
		# Category pills let players jump straight to Goals, Terrain, Actors, or Powers.
		var tab_w := 76.0
		var gap := 6.0
		var start_x := 216.0 - (GUIDE_CATS.size()*tab_w + (GUIDE_CATS.size()-1)*gap)*0.5
		for i in GUIDE_CATS.size():
			var cat: Array = GUIDE_CATS[i]
			var key: String = cat[0]
			var tr := Rect2(start_x + i*(tab_w+gap), 94, tab_w, 42)
			var active: bool = guide_cat==key
			plaque(tr, GOLD if active else JADE, 1 if held_id=="gcat_"+key else 3)
			lettering(String(cat[1]), tr.get_center(), 15, tab_w-8, PLUM if active else WHITE, 0, SANS_BOLD)
			touch(tr, "gcat_"+key, _load_guide_category.bind(key))
	var count := mini(3,tips.size()-guide_page*3)
	top+=step*(3-count)*0.5
	for i in count:
		var lesson := tips[guide_page*3+i]
		var r := Rect2(12,top+step*i,408,step-12)
		paper_card(r)
		var cy := r.get_center().y
		lesson_icon(lesson[0],Vector2(58,cy),minf(76, r.size.y-16))
		left_text(lesson[1],104,cy-33,31,300,DEEP,TITLE)
		var pts := 17
		for line: String in lesson.slice(2):
			pts=_fit_type(SANS,line,pts,298)
		for row in 3:
			left_text(lesson[row+2],104,cy-5+row*21,pts,298,PLUM,SANS)
	if pages>1:
		square(center.x-span/2,center.y,"prev",turn_guide.bind(-1))
		square(center.x+span/2,center.y,"next",turn_guide.bind(1))
		note_sign("Page %d of %d"%[guide_page+1,pages],center,span-70,28)
	else:
		var back_label := "Back to the walk" if guide_from=="walk" else ("Back to results" if guide_from=="lost" else "Done")
		button(centered(center,Vector2(span,54)),back_label,"return",view_requested.emit.bind(guide_from),GOLD,"back",30)
