class_name JourneyAtlas
extends "res://journey/canvas.gd"

const Transit := preload("res://journey/transit.gd")
const Designs := preload("res://core/designs.gd")
const Catalog := Designs.Catalog
const Family := preload("res://core/family_walks.gd")
const Rules := Designs.Rules
const Solver := Designs.Solver
const Items := Rules.Items
const TOURS := ["First walks","Side by side","Grand tour"]
const TOUR_RANGES := ["1–200","201–520","521–840"]
const FRONTIER := 3
var racing_set := false
var book: Designs
var chapters: Array[Dictionary] = []
var complete := {}
var chapter := 0
var selected := 0
var route_index := 0
var advanced_route := false
var directory_page := 0
var _directory_art: Array[Texture2D] = []
var directory_from := "map"
var focus_index := 0
var velocity := Vector2.ZERO
var screen_router: ScreenRouter
var screen := "title":
	get:
		return screen_router.active_screen_id() if screen_router != null else screen
	set(value):
		screen = value
		if screen_router != null:
			screen_router.navigate_canvas(value)
var destination := -1
var play_on_arrival := false
var vehicle := ""
var last_chapter := 0
var day := ""
var profile := ConfigFile.new()
var profile_path := "user://trail.cfg"
var connected: Node = null
var notice := ""
var notice_time := 0.0

signal level_chosen(index: int)
signal view_requested(view: String)

func goto(view: String) -> void:
	# Returning from a detail page restores the exact view the player left.
	# Only a new walk or a real completion starts its entrance again.
	entering = not ((screen=="guide" and view in ["walk","lost"]) or
		(screen=="confirm" and view=="walk") or (screen=="card" and view=="won"))
	if view!="directory":
		_directory_art.clear()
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
	if screen_router:
		get_node("/root/SettingsStore").apply_from_config(profile)
	if not book.save_repo.save_trail(profile).is_empty():
		say("Couldn’t save this change.")

func load_campaign() -> void:
	if not book:
		var service := get_node_or_null("/root/SaveStore") if is_inside_tree() else null
		if profile_path != "user://trail.cfg":
			book=Designs.new(profile_path.get_base_dir(), true)
		elif service != null:
			book=Designs.new("", true, service.repository())
		else:
			book=Designs.new("", true)
	# The game follows the last valid checkpoint. In-progress experiments
	# remain on disk, and are loaded only by the independent workbench.
	book.levels = book.saved.slice(0,book.originals.size(),1,false)
	if profile_path == "user://trail.cfg":
		profile_path = book.save_repo.trail_path
	book.save_repo.restore_trail(profile, profile_path)
	racing_set=race_unlocked() and profile.get_value("family","racing_set",false)==true
	if not book.save_repo.last_error.is_empty():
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

func family_next() -> int:
	for i in Family.PAGES.size():
		if not profile.has_section_key("family",str(i)):
			return i
	return Family.PAGES.size()

func current_outfit(place := "") -> String:
	if racing_set:
		return Bandana.RACING
	return book.outfit(false) if place.is_empty() else book.outfit_for(place)

func race_unlocked() -> bool:
	return family_next()>Family.PODIUM

func saved_pin(key: String, fallback: int) -> int:
	var value: Variant = profile.get_value("walk",key,fallback)
	return value if value is int and value>=0 and value<book.levels.size() else fallback

func skip_completed() -> void:
	while route_index in complete and route_index+1<book.levels.size():
		route_index+=1

func walk_unlocked(index: int) -> bool:
	return index>=0 and index<book.levels.size() and (index in complete or (index>=route_index and index<mini(book.levels.size(),route_index+FRONTIER)))

# Keep a rolling frontier open ahead of the active walk, plus per-chapter
# replay bookmarks so revisiting an earlier location remembers where you were.
func playable_in(area: Dictionary) -> int:
	if route_index>=area.start and route_index<=area.last:
		return route_index
	if profile.get_value("walk","playing",false)==true:
		var last := saved_pin("last",-1)
		if last>=area.start and last<=area.last and walk_unlocked(last):
			return last
	var ch := find_chapter(area.start)
	var bookmark: Variant = profile.get_value("replays",str(ch),-1)
	if bookmark is int and bookmark>=area.start and bookmark<=area.last and walk_unlocked(bookmark):
		return bookmark
	for index in range(area.start,area.last+1):
		if walk_unlocked(index):
			return index
	return -1

func load_route() -> void:
	# A bookmark is only a viewing preference. Rebuild access from wins
	# that match the current puzzle layouts, including pre-lock profiles.
	route_index=0
	skip_completed()
	# A win screen is a valid place to stop. Old builds kept the walk
	# just won as "last", one behind Continue at the next launch.
	selected=route_index
	var last := saved_pin("last",route_index)
	if profile.get_value("walk","playing",false)==true and walk_unlocked(last):
		selected=last
	if complete.size()==book.levels.size():
		route_index=last
		selected=last
	chapter=find_chapter(selected)
	last_chapter=chapter
	focus_index=selected
	book.select(selected)
	outfit=current_outfit()

func remember_walk(index: int, won: bool = false) -> void:
	# When a new win closes a gap, skip any replays beyond it.
	advanced_route=won and index==route_index and index in complete
	if advanced_route:
		skip_completed()
	profile.set_value("walk","last",index)
	profile.set_value("walk","next",route_index)
	profile.set_value("walk","playing",not won)
	profile.set_value("walk","updated_at",int(Time.get_unix_time_from_system()))
	if index!=route_index and index in complete:
		profile.set_value("replays",str(find_chapter(index)),index)

func apply_cloud_refresh() -> void:
	complete.clear()
	for c: Dictionary in chapters:
		c.count = 0
	for i in book.levels.size():
		if book.completed(i):
			complete[i] = true
			chapters[find_chapter(i)].count += 1
	outfit = current_outfit()
	var mid_trip: bool = get("journey") != null or int(get("dive_to")) >= 0
	if screen not in ["walk", "flight", "ride"] and not mid_trip:
		load_route()
	queue_redraw()

func find_chapter(index: int) -> int:
	for i in chapters.size():
		if chapters[i].last>=index:
			return i
	return 0

func region(id: int) -> bool:
	return chapters[id].place in Catalog.MEXICO

func travel(index: int, play: bool = false) -> void:
	if not walk_unlocked(index):
		return
	var dest := find_chapter(index)
	vehicle=Transit.mode(chapters[last_chapter].place,chapters[dest].place,region(last_chapter)!=region(dest))
	if travel_motion and not vehicle.is_empty():
		destination=index
		play_on_arrival=play
		goto("flight" if vehicle=="plane" else "ride")
	else:
		arrive(index,play)

func arrive(index: int, play: bool) -> void:
	if not walk_unlocked(index):
		return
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

func directory() -> void:
	directory_from="world" if screen=="world" else "map"
	directory_page=floori(chapter/4.0)
	goto("directory")

func turn_page(direction: int) -> void:
	directory_page=posmod(directory_page+direction,ceili(chapters.size()/4.0))
	queue_redraw()

func tour_page(tour: int) -> void:
	directory_page=clampi(tour*4,0,ceili(chapters.size()/4.0)-1)
	queue_redraw()

func directory_view() -> void:
	# A page can span more sheets than the scenery cache. Keep each draw
	# source alive until the next page takes over, including on idle frames.
	var page_art: Array[Texture2D] = []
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
		square(center.x-width/2+29,header,"back",goto.bind(directory_from))
		title_sign("Destinations",Vector2(center.x+33,header),width-78,40)
		for i in 3:
			var label: String = TOURS[i]+"   "+TOUR_RANGES[i]
			button(centered(Vector2(center.x,center.y-76+70*i),Vector2(width-22,54)),label,"tour%d"%i,tour_page.bind(i),GOLD if i==page else JADE,"",29)
		page_nav(Vector2(center.x,center.y+151),width-15,pages)
	else:
		square(42,46,"back",goto.bind(directory_from))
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
		var target := playable_in(c)
		if id==chapter:
			plaque(r,GOLD,1 if held_id=="dest%d"%id else 4)
		elif target<0:
			plaque(r,SLATE,1 if held_id=="dest%d"%id else 2)
		else:
			paper_card(r,1 if held_id=="dest%d"%id else 3)
		var photo := Rect2(27,r.position.y+10,104,r.size.y-20)
		box(photo.grow(2),PLUM)
		page_art.append(Places.backdrop(self,photo,c.place,0.14))
		var text_x := 146.0
		var text_w := 252.0
		left_text(Places.name_of(c.place),text_x,cy-18,31,text_w,DEEP if target>=0 else PLUM,TITLE)
		if target<0:
			box(photo,Color("1d283580"))
			glyph("lock",photo.get_center(),2.4,WHITE)
			left_text("Walks %d–%d  •  Finish walk %d" % [c.start+1,c.last+1,c.start],text_x,cy+14,15,text_w,PLUM)
			touch(r,"locked%d"%id,say.bind("Finish walk %d to unlock %s" % [c.start,Places.name_of(c.place)]))
			continue
		left_text("Walks %d–%d" % [c.start+1,c.last+1],text_x,cy+10,16,138,MUTED if id!=chapter else PLUM)
		paw(Vector2(304,cy+10),18,DEEP)
		left_text("%d / %d" % [c.count,c.last-c.start+1],320,cy+10,16,80,DEEP,SANS_BOLD)
		var bar := Rect2(text_x,cy+30,248,6)
		if r.size.y>90:
			cut(bar,Color("d0b183"),3)
			var fill := bar
			fill.size.x *= float(c.count)/maxi(1,c.last-c.start+1)
			if fill.size.x>0:
				cut(fill,EMERALD,3)
		touch(r,"dest%d"%id,travel.bind(target))
	_directory_art=page_art

func page_nav(center: Vector2, width: float, pages: int) -> void:
	square(center.x-width/2+26,center.y,"prev",turn_page.bind(-1))
	square(center.x+width/2-26,center.y,"next",turn_page.bind(1))
	note_sign("Page %d of %d" % [directory_page+1,pages],center,width-128,28)
