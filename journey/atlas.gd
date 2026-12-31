extends "res://journey/canvas.gd"

const Designs := preload("res://core/designs.gd")
const Catalog := Designs.Catalog
const Rules := Designs.Rules
const Solver := Designs.Solver
const Items := Rules.Items
const TOURS := ["First walks","Side by side","Grand tour"]
const TOUR_RANGES := ["1–200","201–520","521–840"]
const PIN_COLORS := [Color("ffc452"),Color("fff8c2"),Color("d97736")]
var book: Designs
var chapters: Array[Dictionary] = []
var complete := {}
var chapter := 0
var selected := 0
var route_index := 0
var directory_page := 0
var jump_from := "map"
var jump_digits := ""
var zoom := 1.0
var focus_index := 0.0
var velocity := 0.0
var screen := "title"
var flight_to := -1
var flight_play := false
var last_chapter := 0
var day := ""
var profile := ConfigFile.new()
var profile_path := "user://trail.cfg"
var notice := ""
var notice_time := 0.0

signal level_chosen(index: int)
signal view_requested(view: String)

func goto(view: String) -> void:
	# Returning from a detail page restores the exact view the player left.
	# Only a new walk or a real completion starts its entrance again.
	entering = not ((screen=="guide" and view in ["walk","lost"]) or
		(screen=="confirm" and view=="walk") or (screen=="card" and view=="won"))
	screen=view
	age=0
	velocity=0
	held_id=""
	hits.clear()
	queue_redraw()

func say(message: String) -> void:
	notice=message
	notice_time=2.6
	queue_redraw()

func save_profile() -> void:
	var temp := profile_path+".tmp.cfg"
	var code := DirAccess.make_dir_recursive_absolute(profile_path.get_base_dir())
	if code==OK:
		code=profile.save(temp)
	if code==OK:
		code=DirAccess.rename_absolute(temp,profile_path)
	if code!=OK:
		say("Couldn’t save this change.")

func load_campaign() -> void:
	if not book:
		book=Designs.new()
	# The game follows the last valid checkpoint. In-progress experiments
	# remain on disk, and are loaded only by the independent workbench.
	book.levels = book.saved.slice(0,book.originals.size(),1,true)
	if FileAccess.file_exists(profile_path):
		if profile.load(profile_path)!=OK:
			say("Couldn’t load your travel journal.")
	chapters.clear()
	complete.clear()
	for i in book.levels.size():
		var place: String = book.originals[i].place
		if chapters.is_empty() or chapters.back().place!=place:
			chapters.append({"place":place,"start":i,"last":i,"count":0})
		chapters.back().last=i
		if book.completed(i):
			complete[i]=true
			chapters.back().count+=1

func saved_pin(key: String, fallback: int) -> int:
	var value: Variant = profile.get_value("walk",key,fallback)
	return value if value is int and value>=0 and value<book.levels.size() else fallback

func skip_completed() -> void:
	while route_index in complete and route_index+1<book.levels.size():
		route_index+=1

func load_route() -> void:
	# Older journals used "next" for both the map pin and Continue.
	# Preserve that pin, but recover the route from the first missing win.
	route_index=saved_pin("next",0) if profile.has_section_key("walk","last") else 0
	skip_completed()
	selected=saved_pin("last",saved_pin("next",route_index))
	chapter=find_chapter(selected)
	last_chapter=chapter
	focus_index=selected
	book.select(selected)
	outfit=book.outfit(false)

func remember_walk(index: int, won: bool = false) -> void:
	# A detour gets its checkmark now. Skip it when we reach it later.
	if won and index==route_index:
		skip_completed()
	profile.set_value("walk","last",index)
	profile.set_value("walk","next",route_index)

func find_chapter(index: int) -> int:
	for i in chapters.size():
		if chapters[i].last>=index:
			return i
	return 0

func region(id: int) -> bool:
	return chapters[id].place in Catalog.MEXICO

func first_unplayed(id: int) -> int:
	var c := chapters[id]
	for i in range(c.start,c.last+1):
		if i not in complete:
			return i
	return c.start

func travel(index: int, play: bool = false) -> void:
	var dest := find_chapter(index)
	if travel_motion and region(last_chapter)!=region(dest):
		flight_to = index
		flight_play = play
		goto("flight")
	else:
		arrive(index,play)

func arrive(index: int, play: bool) -> void:
	chapter=find_chapter(index)
	last_chapter=chapter
	selected=index
	focus_index=selected
	velocity=0
	if play:
		level_chosen.emit(index)
	else:
		goto("map")

func finish_flight() -> void:
	if screen=="flight":
		arrive(flight_to,flight_play)

func neighbor(step: int) -> void:
	var id := clampi(chapter+step,0,chapters.size()-1)
	if id!=chapter:
		travel(first_unplayed(id))

func directory() -> void:
	directory_page=floori(chapter/4.0)
	goto("directory")

func open_jump() -> void:
	jump_from=screen
	jump_digits=""
	goto("jump")

func edit_jump(key: String) -> void:
	match key:
		"clear": jump_digits=""
		"erase": jump_digits=jump_digits.left(-1)
		_:
			# Show an extra digit as invalid instead of playing the first
			# three digits of an accidental four-digit number.
			if jump_digits.length()<=str(book.levels.size()).length():
				jump_digits+=key
	queue_redraw()

func jump_index() -> int:
	var n := jump_digits.to_int()
	return n-1 if n>=1 and n<=book.levels.size() and str(n)==jump_digits else -1

func play_jump() -> void:
	var index := jump_index()
	if index>=0:
		# Skip the region flight for a direct lookup. Use the same start
		# path as a map pin for saved layouts, progress and return focus.
		level_chosen.emit(index)

func jump_view() -> void:
	var index := jump_index()
	var valid := index>=0
	var level: Dictionary = book.levels[index] if valid else {}
	# Keep the landscape still while the digits change. Only the little
	# postcard previews the destination.
	scenery(chapters[chapter].place)
	box(view_rect(),Color("19153080"))
	# In a spread, keep the preview and action together on one side of
	# the hinge, with the entire keypad on the other.
	var mid := extra_pane.get_center()-Vector2(0,30) if spread() else size*0.5-Vector2(0,194)
	var width := minf(372,extra_pane.size.x-28) if spread() else 372.0
	var top := mid.y-113
	square(mid.x-width/2+25,top,"back",goto.bind(jump_from))
	title_sign("Go to walk",Vector2(mid.x+34,top),width-68,43)
	var preview := centered(mid+Vector2(0,9),Vector2(width,152))
	plaque(preview)
	var photo := Rect2(preview.position+Vector2(16,16),Vector2(94,120))
	box(photo.grow(3),PLUM)
	Places.backdrop(self,photo,level.place if valid else chapters[chapter].place,0.18)
	sitting(photo.get_center()+Vector2(0,18),79,idle_pose())
	var text_center := mid+Vector2(55,0)
	var text_width := width-138
	var empty := jump_digits.is_empty()
	var ink := DEEP if valid or empty else ROSE[0]
	lettering("Walk number" if empty else jump_digits,text_center-Vector2(0,31),36 if empty else 58,text_width,ink)
	box(centered(text_center,Vector2(text_width-16,2)),SEAM if empty else ink)
	if valid:
		lettering(level.title,text_center+Vector2(0,17),33,text_width,PLUM)
		small(Places.name_of(level.place),text_center.x,mid.y+53,19,text_width,EMERALD)
	else:
		var prompt := "Type or tap 1–%d"%book.levels.size()
		if not empty:
			prompt="Start with 1–9" if jump_digits.begins_with("0") else "Choose 1–%d"%book.levels.size()
		small(prompt,text_center.x,mid.y+30,20,text_width,ink)
	var keys := ["1","2","3","4","5","6","7","8","9","clear","0","erase"]
	var key_mid := size*0.5+Vector2(0,56 if not spread() else 0)
	var gap := 87 if spread() else 78
	for i in keys.size():
		var key: String = keys[i]
		var pos := key_mid+Vector2((i%3-1)*128,(floori(i/3.0)-1.5)*gap)
		var digit := key.length()==1
		button(centered(pos,Vector2(116,gap-13)),key.capitalize(),"digit_"+key,edit_jump.bind(key),CREAM if digit else JADE,"",42 if digit else 29)
	var play_at := mid+Vector2(0,146) if spread() else size*0.5+Vector2(0,264)
	var play_rect := centered(play_at,Vector2(width,65))
	if valid:
		button(play_rect,"Play walk "+jump_digits,"jump_play",play_jump,GOLD,"play",36)
		if index!=route_index:
			var note := centered(play_at+Vector2(0,59),Vector2(width-20,32))
			cut(note,DEEP)
			small("Your route stays at walk %d."%(route_index+1),note.get_center().x,note.get_center().y,18,note.size.x-14,WHITE)
	else:
		signboard(play_rect)
		lettering("Play walk",play_at,34,width-44,Color("adc6bc"))

func turn_page(direction: int) -> void:
	directory_page=posmod(directory_page+direction,ceili(chapters.size()/4.0))
	queue_redraw()

func tour_page(tour: int) -> void:
	directory_page=clampi(tour*4,0,ceili(chapters.size()/4.0)-1)
	queue_redraw()

func directory_view() -> void:
	var top := 178.0
	var page := floori(directory_page/4.0)
	var pages := ceili(chapters.size()/4.0)
	scenery(chapters[directory_page*4].place)
	box(view_rect(),Color("171735a8"))
	var step := floorf((size.y-top-97)/4)
	if compact():
		top=6
		step=floorf((size.y-4)/4)
		var center := extra_pane.get_center()
		var width := minf(391,extra_pane.size.x-16)
		var header := center.y-155
		square(center.x-width/2+29,header,"back",goto.bind("map"))
		title_sign("Destinations",Vector2(center.x+33,header),width-78,40)
		for i in 3:
			var label: String = TOURS[i]+"   "+TOUR_RANGES[i]
			button(centered(Vector2(center.x,center.y-76+70*i),Vector2(width-22,54)),label,"tour%d"%i,tour_page.bind(i),GOLD if i==page else JADE,"",29)
		page_nav(Vector2(center.x,center.y+151),width-15,pages)
	else:
		square(42,46,"back",goto.bind("map"))
		title_sign("Destinations",Vector2(216,46),274,44)
		for i in 3:
			var tab := Rect2(14+i*137,94,129,66)
			var key := "tour%d"%i
			var ink := PLUM if i==page else WHITE
			button(tab,"",key,tour_page.bind(i),GOLD if i==page else JADE)
			var label := tab.get_center()+Vector2(0,3 if held_id==key else 0)
			lettering(TOURS[i],label-Vector2(0,12),25,118,ink)
			small(TOUR_RANGES[i],label.x,label.y+12,17,115,ink)
		page_nav(Vector2(216,size.y-51),363,pages)
	for offset in 4:
		var id := directory_page*4+offset
		if id>=chapters.size():
			break
		var c := chapters[id]
		var y := top+offset*step
		var r := Rect2(16,y,400,step-13)
		if held_id=="dest%d"%id:
			r.position.y+=3
		var cy := r.get_center().y
		plaque(r,CREAM if id!=chapter else GOLD,1 if held_id=="dest%d"%id else 4)
		var photo := Rect2(27,r.position.y+10,107,r.size.y-21)
		box(photo.grow(2),PLUM)
		Places.backdrop(self,photo,c.place,0.14)
		lettering(Places.name_of(c.place),Vector2(275,cy-18),32,250,PLUM)
		small("%d – %d" % [c.start+1,c.last+1],209,cy+12,18,123)
		paw(Vector2(296,cy+12),20,DEEP)
		small("%d / %d" % [c.count,c.last-c.start+1],354,cy+12,17,85,DEEP)
		var bar := Rect2(154,cy+31,236,5)
		if r.size.y>92:
			box(bar,Color("cc9869"))
			bar.size.x *= float(c.count)/(c.last-c.start+1)
			box(bar,EMERALD)
		touch(r,"dest%d"%id,travel.bind(first_unplayed(id)))

func page_nav(center: Vector2, width: float, pages: int) -> void:
	square(center.x-width/2+26,center.y,"prev",turn_page.bind(-1))
	square(center.x+width/2-26,center.y,"next",turn_page.bind(1))
	note_sign("Page %d of %d" % [directory_page+1,pages],center,width-128,28)

func pin(index: float) -> Vector2:
	var local := index-float(chapters[chapter].start)
	var y := size.y*0.5+(focus_index-index)*106*zoom
	return Vector2(216+sin(local*1.05-0.25)*119*minf(zoom,1.0),y).round()

func move_map(dy: float) -> void:
	var c := chapters[chapter]
	focus_index=clampf(focus_index+dy/(106*zoom),c.start,c.last)
	queue_redraw()

func magnify(factor: float, anchor_y: float) -> void:
	var old := zoom
	zoom=clampf(zoom*factor,0.72,1.55)
	move_map((anchor_y-size.y*0.5)*(1-zoom/old))

func trail_backdrop(place: String) -> void:
	scenery(place,0.08)
	# Keep the skyline and fade the painted path into the map's green ink.
	var r := view_rect()
	var ink := Color("153f43")
	var sky := Color(ink,0.35)
	var horizon := r.position.y+r.size.y*0.61
	var area := PackedVector2Array([r.position,Vector2(r.end.x,r.position.y),Vector2(r.end.x,horizon),Vector2(r.position.x,horizon)])
	draw_polygon(area,PackedColorArray([sky,sky,ink,ink]))
	box(Rect2(r.position.x,horizon,r.size.x,r.end.y-horizon),ink)
	var grid := Color("fff4d711")
	for x in range(floori(r.position.x),ceili(r.end.x),52):
		box(Rect2(x,r.position.y,1,r.size.y),grid)
	for y in range(floori(r.position.y),ceili(r.end.y),52):
		box(Rect2(r.position.x,y,r.size.x,1),grid)

func trail_view() -> void:
	var c := chapters[chapter]
	trail_backdrop(c.place)
	var nearest := clampi(roundi(focus_index),c.start,c.last)
	var radius := clampf(zoom*33,26,39)
	var top := 1.0 if spread() else 164.0
	var bottom := size.y-2 if spread() else size.y-164
	var start := maxi(c.start,floori(focus_index-9))
	var end := mini(c.last,ceili(focus_index+9))
	# A few fading paw prints lead into and out of each stretch.
	for side in [-1,1]:
		var endpoint := pin(c.start if side==1 else c.last)
		for i in 6:
			var walk := endpoint+Vector2((11 if i%2==0 else -11)+sin(i*0.8)*22,side*(73+i*36))
			if walk.y>top+20 and walk.y<bottom-20:
				paw(walk,28,Color(PARCHMENT,0.50-i*0.075))
	var points := PackedVector2Array()
	for n in range(start*20,end*20+1):
		var point := pin(n/20.0)
		if point.y>top and point.y<bottom:
			points.append(point)
	if points.size()>1:
		draw_polyline(points,Color("321b2bd2"),19)
		draw_polyline(points,Color("fed38c"),13)
		for i in range(0,points.size(),3):
			draw_circle(points[i],3,Color("a66741"))
	for index in range(start,end+1):
		var point := pin(index)
		if point.y<top+maxf(50,radius+10) or point.y>bottom-radius-15:
			continue
		if held_id=="level%d"%index:
			point.y+=3
		var highlight := index==selected
		var won := index in complete
		var pal := PIN_COLORS if highlight else (JADE if won else CREAM)
		if index==nearest:
			# The white brackets follow the preview. Gold stays with Turing.
			var d := radius+13
			glyph("next",point-Vector2(d,0),1.6,WHITE)
			glyph("prev",point+Vector2(d,0),1.6,WHITE)
		if highlight:
			draw_circle(point,radius+7+(2*sin(clock*4) if ambient_motion else 0.0),Color("fff59dad"))
		draw_circle(point+Vector2(0,6),radius+2,NIGHT)
		draw_circle(point+Vector2(0,4),radius,pal[2])
		draw_circle(point,radius+2,NIGHT)
		draw_circle(point,radius-1,pal[1])
		draw_circle(point+Vector2(0,2),radius-5,pal[0])
		lettering(str(index+1),point,35,radius*1.65,WHITE if won and not highlight else PLUM)
		if won:
			var offset := point+Vector2(0.74,0.74)*radius
			draw_circle(offset,12,NIGHT)
			draw_circle(offset,10,MINT)
			glyph("check",offset,1)
		if highlight:
			var pup := point+Vector2(94 if point.x<216 else -94,-3)
			sitting(pup,83,idle_pose())
			touch(centered(pup,Vector2(62,70)),"pup",level_chosen.emit.bind(index))
		touch(centered(point,Vector2.ONE*radius*2.1),"level%d"%index,level_chosen.emit.bind(index))
	trail_controls(nearest)

func trail_controls(nearest: int) -> void:
	var c := chapters[chapter]
	var mid := extra_pane.get_center() if spread() else size*0.5
	var width := minf(extra_pane.size.x-28,400) if spread() else 400.0
	var separation := minf(240,extra_pane.size.y*0.38) if spread() else size.y*0.5-47
	var top := mid.y-separation
	var base := mid.y+separation
	var x := mid.x-width/2
	square(x+25,top,"home",view_requested.emit.bind("title"))
	var locate := Rect2(x+63,top-27,width*0.39,54)
	button(locate,"","locate",arrive.bind(selected,false),CREAM)
	var center := locate.get_center()+Vector2(0,3 if held_id=="locate" else 0)
	paw(Vector2(locate.position.x+22,center.y),24,PLUM)
	lettering("Find Turing",center+Vector2(14,-1),26,locate.size.x-44,PLUM)
	var other := Rect2(locate.end.x+11,top-27,x+width-locate.end.x-11,54)
	if selected!=route_index:
		var action := "Next · Walk %d" if selected+1==route_index else "Back to walk %d"
		button(other,action%(route_index+1),"route",travel.bind(route_index),JADE,"",26)
	else:
		cut(other,DEEP)
		small("Drag the trail",other.get_center().x,top-11,17,other.size.x-16,WHITE)
		small("or tap a number.",other.get_center().x,top+10,17,other.size.x-16,WHITE)

	# Keep the chapter arrows with their destination, away from Play.
	var y := top+83
	var header := centered(Vector2(mid.x,y),Vector2(width-121,84))
	var face := header
	face.position.y+=roundf((1.0-settle(0.18))*9)
	trail_sign(face,false)
	var baseline := face.get_center().y
	lettering(Places.name_of(c.place),Vector2(mid.x,baseline-15),36,header.size.x-27,WHITE)
	var progress := "%d–%d   ·   This stretch %d/%d"%[c.start+1,c.last+1,c.count,c.last-c.start+1]
	small(progress,mid.x,baseline+19,17,header.size.x-25,YELLOW)
	touch(header,"where",directory)
	if chapter>0:
		square(x+25,y,"prev",neighbor.bind(-1))
	if chapter+1<chapters.size():
		square(x+width-25,y,"next",neighbor.bind(1))

	var tall := spread() and separation>180
	var card := centered(Vector2(mid.x,base-(126 if tall else 83)),Vector2(width,164 if tall else 86))
	plaque(card)
	var title := card.get_center()
	var play_at := title
	var title_width := width-32
	var play_width := width-86
	if tall:
		title.y-=39
		play_at.y+=31
	else:
		play_width=width*0.43
		title_width=width-play_width-36
		title.x-=play_width*0.5+4
		play_at.x=card.end.x-play_width/2-13
	var name_text: String = book.levels[nearest].title
	var split := name_text.find(" ",maxi(1,floori(name_text.length()*0.5)-3))
	if not tall and split>0 and TITLE.get_string_size(name_text,HORIZONTAL_ALIGNMENT_LEFT,-1,26).x>title_width:
		lettering(name_text.left(split),title-Vector2(0,14),29,title_width,DEEP)
		lettering(name_text.substr(split+1),title+Vector2(0,14),29,title_width,DEEP)
	else:
		lettering(name_text,title,35,title_width,DEEP)
	button(centered(play_at,Vector2(play_width,55)),"Play walk %d"%(nearest+1),"playpin",level_chosen.emit.bind(nearest),GOLD,"play",31)
	var w := (width-12)*0.5
	button(Rect2(x,base-27,w,54),"Destinations","show",directory,JADE,"",30)
	button(Rect2(x+w+12,base-27,w,54),"Go to walk","jump",open_jump,JADE,"",30)
