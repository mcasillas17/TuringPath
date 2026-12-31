extends "res://journey/canvas.gd"

const Transit := preload("res://journey/transit.gd")
const Designs := preload("res://core/designs.gd")
const Catalog := Designs.Catalog
const Rules := Designs.Rules
const Solver := Designs.Solver
const Items := Rules.Items
const TOURS := ["First walks","Side by side","Grand tour"]
const TOUR_RANGES := ["1–200","201–520","521–840"]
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
var focus_index := 0
var velocity := Vector2.ZERO
var screen := "title"
var destination := -1
var play_on_arrival := false
var vehicle := ""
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
	velocity=Vector2.ZERO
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
	vehicle=Transit.mode(chapters[last_chapter].place,chapters[dest].place,region(last_chapter)!=region(dest))
	if travel_motion and not vehicle.is_empty():
		destination=index
		play_on_arrival=play
		goto("flight" if vehicle=="plane" else "ride")
	else:
		arrive(index,play)

func arrive(index: int, play: bool) -> void:
	chapter=find_chapter(index)
	last_chapter=chapter
	selected=index
	focus_index=selected
	velocity=Vector2.ZERO
	if play:
		level_chosen.emit(index)
	else:
		goto("map")

func finish_trip() -> void:
	if screen in ["flight","ride"]:
		arrive(destination,play_on_arrival)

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
