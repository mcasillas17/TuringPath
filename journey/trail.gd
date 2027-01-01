class_name TrailMapView
extends "res://journey/world.gd"

## The preview can move freely. Only starting a puzzle writes the last walk.
const Footpath := preload("res://journey/footpath.gd")
var route: Dictionary
const Landmarks := preload("res://journey/landmarks.gd")
const Atmosphere := preload("res://journey/atmosphere.gd")
var map_sheet: Texture2D
var panel_uv := Rect2()
var map_key := ""
var sections: Array[Dictionary]=[]
var section_id := 0
var revealed := 0
var previous_visit := 0
var camera_at := Vector2(.5,.5)
var camera_from := Vector2.ZERO
var zoom_from := 1.0
var target_zoom := 1.0
var target_at := Vector2.ZERO
var camera_time := 1.0
var steps: Stroll
var page_open := false
var page_slide := 0.0
var slide_from := 0.0
var slide_time := 1.0
var return_zoom := 1.0
var _last_dot := -1

func current_section() -> Dictionary:
	return sections[section_id]

func map_width() -> float:
	# A portrait tablet can have extra horizontal space outside the
	# 432-unit controls. Extend the painting through both margins.
	var frame := view_rect()
	var pane := map_area()
	if spread() and pane.end.x<0:
		frame.end.x=pane.end.x
	var center := pane.get_center().x
	return ceilf(2*maxf(center-frame.position.x,frame.end.x-center))

func field_rect() -> Rect2:
	var r := map_area()
	r.position.y+=85
	r.size.y-=98 if spread() else 178
	if not spread():
		r.size.y-=page_slide*book_height()
	return r

func goto(view: String) -> void:
	var returning := screen=="directory" and directory_from=="map" and not map_key.is_empty()
	var after_win := screen=="won" and day.is_empty()
	if view=="map" and after_win and advanced_route and find_chapter(route_index)!=chapter:
		travel(route_index)
		return
	super.goto(view)
	if screen!="map":
		if screen!="directory":
			map_sheet=null
		return
	if returning:
		previous_visit=revealed
		return
	if after_win and advanced_route and route_index<=chapters[chapter].last:
		focus_index=route_index
	else:
		focus_index=selected
	chapter=find_chapter(focus_index)
	load_landscape()
	section_id=site_for(focus_index)
	var origin := walk_point(selected) if find_chapter(selected)==chapter else walk_point(focus_index)
	previous_visit=clampi(int(profile.get_value("discoveries",map_key,0)),0,2)
	revealed=maxi(previous_visit,current_section().visit)
	for site in sections:
		if chapters[site.chapter].count>0:
			revealed=maxi(revealed,site.visit)
	if revealed>previous_visit:
		profile.set_value("discoveries",map_key,revealed)
		save_profile()
	page_open=false
	page_slide=0
	slide_time=1
	camera_time=1
	steps=null
	_last_dot=-1
	zoom=overview_zoom()
	camera_at=framed(walk_point(focus_index),zoom)
	constrain_camera()
	if after_win and selected!=focus_index:
		camera_at=origin
		constrain_camera()
		ease_camera(walk_point(focus_index),zoom,origin)

func arrive(index: int, play: bool) -> void:
	# A directory selection can replace the current painting, unlike Back.
	if not play and walk_unlocked(index):
		map_key=""
	super.arrive(index,play)

func load_landscape() -> void:
	var place: String=chapters[chapter].place
	map_key=place
	var c := chapters[chapter]
	route=Footpath.build(chapter,c.last-c.start+1,place)
	sections=Landmarks.sections(chapters,place)
	var file := "park"
	var half := 0
	var count := 1
	for pair: Array in Landmarks.PAIRS:
		if place in pair:
			file="-".join(pair)
			half=pair.find(place)
			count=pair.size()
			break
	map_sheet=Places.load_texture("res://art/worlds/"+file+".png")
	Places.preload_place_async(place)
	var full := map_sheet.get_size()
	if count>1:
		full.x/=count
	panel_uv=Rect2(Vector2(full.x*half,0),full).grow(-3)

func load_campaign() -> void:
	super.load_campaign()
	# Only wins from before the illustrated maps count as already seen.
	# A new win via Next or Continue still gets its first reveal.
	if profile.has_section("discoveries"):
		return
	var visits := {}
	for c in chapters:
		var visit := int(visits.get(c.place,0))
		if visit==0 or c.count>0:
			profile.set_value("discoveries",c.place,visit)
		visits[c.place]=visit+1

func site_for(index: int) -> int:
	for i in sections.size():
		if index>=sections[i].start and index<=sections[i].last:
			return i
	return 0

func walk_point(index: int) -> Vector2:
	return route.points[index-chapters[chapter].start]

func overview_zoom() -> float:
	return 1.0

func open_section(id: int) -> void:
	if id<0 or id>=sections.size() or sections[id].visit>revealed:
		return
	var site := sections[id]
	var target := playable_in(site)
	if target<0:
		say("Unlocks after walk %d"%site.start)
		return
	if not page_open and not spread():
		return_zoom=zoom
		slide_page(true)
	var origin := walk_point(focus_index)
	if site.chapter!=chapter:
		chapter=site.chapter
		load_landscape()
		origin=walk_point(target)
	section_id=id
	if focus_index<site.start or focus_index>site.last or not walk_unlocked(focus_index):
		focus_index=target
	var aim := walk_point(focus_index)
	if not spread():
		aim.y-=.05
	ease_camera(aim,1.2,origin)
	queue_redraw()

func slide_page(show: bool) -> void:
	page_open=show
	slide_from=page_slide
	slide_time=0 if ambient_motion else 1
	if not ambient_motion:
		page_slide=float(show)

func close_page() -> void:
	slide_page(false)
	ease_camera(walk_point(focus_index),return_zoom,walk_point(focus_index))
	queue_redraw()

func preview_stamp(index: int) -> void:
	if not walk_unlocked(index) or find_chapter(index)!=chapter:
		return
	var origin := walk_point(focus_index)
	focus_index=index
	_last_dot=-1
	section_id=site_for(index)
	ease_camera(walk_point(index),target_zoom if steps else zoom,origin)

func tap_dot(index: int) -> void:
	if index==focus_index and _last_dot==index and not page_open and steps==null:
		play_preview()
		return
	preview_stamp(index)
	_last_dot=index

func locked_dot_at(pos: Vector2) -> int:
	if page_open or page_slide>.01 or route.is_empty():
		return -1
	var area := field_rect()
	if not area.has_point(pos):
		return -1
	var scene := painting()
	var start: int=chapters[chapter].start
	for i in route.points.size():
		var idx: int = start+i
		if walk_unlocked(idx):
			continue
		var p: Vector2=scene.position+scene.size*route.points[i]
		if pos.distance_to(p)<=28:
			return idx
	return -1

func recenter() -> void:
	if page_open:
		close_page()
	ease_camera(walk_point(focus_index),overview_zoom(),walk_point(focus_index))

func framed(target: Vector2, scale_to: float) -> Vector2:
	# When centering on a walk, prefer a break between numbers at the
	# top and bottom of the view. Never snap a manual pan or pinch.
	if page_open:
		return target
	var height := map_extent().y*scale_to/zoom
	var radius := (map_area().size.y-(98 if spread() else 178))*.5
	var edge := minf(.5,radius/height)
	var aim := clampf(target.y,edge,1.0-edge)
	var best := aim
	var least := INF
	for delta in [0,-12,12,-24,24,-36,36,-48,48,-60,60]:
		var y := clampf(aim+delta/height,edge,1.0-edge)
		var cost := absf(delta)*.09
		for p: Vector2 in route.points:
			var gap := absf(absf(p.y-y)*height-radius)
			cost+=maxf(0,30-gap)
		if cost<least:
			best=y
			least=cost
			if cost==0:
				break
	return Vector2(target.x,best)

func ease_camera(target: Vector2, scale_to: float, origin: Vector2) -> void:
	camera_from=camera_at
	zoom_from=zoom
	target_zoom=scale_to
	target_at=framed(target,scale_to)
	steps=null
	var first: int=route.points.find(origin)
	var last: int=focus_index-chapters[chapter].start
	if travel_motion and ambient_motion and first>=0 and first!=last:
		steps=Stroll.new(Vector2(432,route.depth))
		for i in range(mini(first,last),maxi(first,last)):
			for point: Vector2 in route.segments[i]:
				steps.append(point*steps.size)
		steps.start(first>last,true)
	camera_time=0.0 if ambient_motion else 1.0
	velocity=Vector2.ZERO
	if not ambient_motion:
		camera_at=target_at
		zoom=scale_to
		constrain_camera()
	queue_redraw()

func map_extent() -> Vector2:
	var pane := map_area()
	var width := maxf(pane.size.x,364)
	var depth: float=route.depth*clampf(width/432,.91,1.35)
	return Vector2(width,maxf(pane.size.y-(98 if spread() else 178),depth))*zoom

func constrain_camera() -> void:
	var half := (field_rect().size*.5/map_extent()).min(HALF)
	camera_at=camera_at.clamp(half,Vector2.ONE-half)

func painting() -> Rect2:
	var extent := map_extent()
	return Rect2((field_rect().get_center()-extent*camera_at).round(),extent.round())

func pan_map(delta: Vector2) -> void:
	if screen=="world":
		pan_world(delta)
		return
	if page_open:
		return
	camera_time=1
	steps=null
	camera_at-=delta/map_extent()
	constrain_camera()
	queue_redraw()

func magnify(factor: float, anchor: Vector2) -> void:
	if screen=="world" and map_area().has_point(anchor):
		zoom_world(factor,anchor)
		return
	if page_open or not map_area().has_point(anchor):
		return
	var before := zoom
	zoom=clampf(zoom*factor,1.0,2.45)
	velocity=Vector2.ZERO
	var offset := anchor-field_rect().get_center()
	pan_map(offset*(1.0-zoom/before))

func advance_trail(delta: float, captured: bool) -> void:
	if slide_time<1.0:
		slide_time=minf(1.0,slide_time+delta/.27)
		page_slide=lerpf(slide_from,float(page_open),smoothstep(0,1,slide_time))
		queue_redraw()
	if camera_time<1.0:
		if steps:
			steps.advance(delta)
			camera_time=steps.progress()
			var follow := smoothstep(0,.35,steps.time)
			var arrive_at := smoothstep(steps.duration+steps.lead-.13,steps.duration+steps.lead+steps.settle,steps.time)
			camera_at=camera_from.lerp(steps.focus,follow).lerp(target_at,arrive_at)
			zoom=lerpf(lerpf(zoom_from,maxf(target_zoom,1.22),follow),target_zoom,arrive_at)
			if camera_time>=1:
				steps=null
		else:
			camera_time=minf(1.0,camera_time+delta/.39)
			var progress := smoothstep(0,1,camera_time)
			camera_at=camera_from.lerp(target_at,progress)
			zoom=lerpf(zoom_from,target_zoom,progress)
		constrain_camera()
		queue_redraw()
	if not captured and velocity.length()>4:
		pan_map(velocity*delta)
		velocity*=exp(-delta*7.8)
	if previous_visit<revealed and age<1.4 and ambient_motion:
		queue_redraw()

func scenery_rect() -> Rect2:
	# Move the scenery more slowly than the trail. Long visits can run
	# across three screens without stretching the landscape to that height.
	var width := map_width()
	var bounds := map_area()
	var height := maxf(width*1.30,bounds.size.y+100)
	var extent := Vector2(width,height)*(1.04+.34*(zoom-1))
	var center := bounds.get_center()+(HALF-camera_at)*(extent-bounds.size)
	return Rect2((center-extent*.5).round(),extent.round())

func draw_clouds(scene: Rect2) -> void:
	var t := clock if ambient_motion else 0.0
	var phase := smoothstep(.1,1.34,age) if ambient_motion else 1.0
	var lift := lerpf(float(previous_visit),float(revealed),phase)
	var width := scene.size.x*1.18
	var h := width*.48
	var bottom := field_rect().position.y+48-lift*32+sin(t*.3)*4
	draw_texture_rect(clouds_texture(),Rect2(scene.get_center().x-width/2+sin(t*.21)*9,bottom-h,width,h),false)

func walk_node(index: int, p: Vector2, area: Rect2) -> void:
	var active := index==focus_index
	var won := index in complete
	var optimal := won and book.is_optimal(index)
	var open := walk_unlocked(index)
	var id := "dot%d"%index
	var diameter := 60 if active else (52 if open else 48)
	var face := centered(p.round(),Vector2.ONE*diameter)
	if held_id==id:
		face.position.y+=2
	var pos := face.get_center()
	var state := "here" if active or (open and not won) else ("done" if won else "later")
	mounted(Marker.button(state),pos,diameter)
	var ink := PLUM if open else Color("604637")
	lettering(str(index+1),pos-Vector2(0,2),36 if active else 29,diameter*.72,WHITE if won and not active else ink)
	if won or not open:
		var mark := face.end-Vector2(5,6)
		cut(centered(mark,Vector2.ONE*22),NIGHT,6)
		cut(centered(mark,Vector2.ONE*18),GOLD[0] if optimal else (EMERALD if won else Color("694c48")),5)
		glyph("check" if won else "lock",mark,1.1,PLUM if optimal else WHITE)
	if open and not page_open and page_slide<=.01 and area.grow(-22).has_point(pos):
		touch(face.intersection(area),id,tap_dot.bind(index),area)

func trail_view() -> void:
	constrain_camera()
	var scene := painting()
	var pane := map_area()
	var site := current_section()
	var area := field_rect()
	var header := pane.position+Vector2(pane.size.x*.5,44)
	var art := scenery_rect()
	box(view_rect(),SPRUCE)
	draw_texture_rect_region(map_sheet,art,panel_uv)
	if ambient_motion:
		Atmosphere.draw(self,map_key,art,clock)
	box(view_rect(),Color("13283320"))
	draw_clouds(art)
	var saved := outfit
	outfit=book.outfit_for(map_key)
	var start: int=chapters[chapter].start
	Footpath.road(self,route,scene,area,start,route_index)
	# Subtle wooden section mileposts where a new landmark begins along the trail.
	for s: Dictionary in sections:
		if s.chapter!=chapter or s.start<=start:
			continue
		var idx: int = s.start - start
		if idx>=0 and idx<route.points.size():
			var sp: Vector2 = scene.position + scene.size * route.points[idx]
			if area.grow(-18).has_point(sp):
				var side := -1.0 if sp.x > area.get_center().x else 1.0
				var tag_w := clampf(SANS_BOLD.get_string_size(s.name,HORIZONTAL_ALIGNMENT_CENTER,-1,13).x+16,74,132)
				var tx := clampf(sp.x + side*(36 + tag_w*0.5), area.position.x + tag_w*0.5 + 6, area.end.x - tag_w*0.5 - 6)
				var badge := centered(Vector2(tx, sp.y).round(), Vector2(tag_w, 22))
				cut(badge.grow(2), NIGHT, 5)
				cut(badge, Color("fff4d7"), 4)
				lettering(s.name, badge.get_center(), 13, tag_w-10, DEEP, 0, SANS_BOLD)
	for i in route.points.size():
		var p: Vector2=scene.position+scene.size*route.points[i]
		if area.grow(12).has_point(p):
			walk_node(i+start,p,area)
	draw_companion(scene,area)
	map_header(header,pane.size.x,map_key,site.name,directory)
	if spread():
		var paper := view_rect()
		if pane.end.x<0:
			paper.position.x=pane.end.x+2
		else:
			paper.position.y=pane.end.y+2
		paper.end=view_rect().end
		box(paper,SPRUCE)
	if spread() or page_slide>0:
		stamp_page(site,1.0 if spread() else page_slide,preview_stamp,close_page)
	map_footer(play_preview,recenter,open_section.bind(section_id),page_open)
	outfit=saved

func play_preview() -> void:
	level_chosen.emit(focus_index)

func companion_offset(scene: Rect2, area: Rect2, pos: Vector2) -> Vector2:
	# At a tight bend Turing can sit beside his dot instead of covering
	# the number directly above it. Keep his paws clear of the footer.
	var side := 62 if pos.x<area.get_center().x else -62
	for offset: Vector2 in [Vector2(0,-64),Vector2(side,0),Vector2(-side,0),Vector2(0,64)]:
		var target := pos+offset
		if not area.grow(-33).has_point(target):
			continue
		var clear := true
		for point: Vector2 in route.points:
			if (scene.position+point*scene.size).distance_squared_to(target)<58*58:
				clear=false
				break
		if clear:
			return offset
	return Vector2(side*.85,-32)

func draw_companion(scene: Rect2, area: Rect2) -> void:
	if steps:
		var foot := scene.position+scene.size*steps.position
		if area.grow(12).has_point(foot):
			# Move between the trail and the seated position beside the
			# number only while the camera is settling at either end.
			var rest := 1.0-steps.departure()+steps.arrival()
			var height := 59.0
			if rest>0:
				var offset := companion_offset(scene,area,foot)
				height=lerpf(height,(77.0 if offset.y==-64 else 63.0)*.89,rest)
				foot+=(offset+Vector2(0,height*.5))*rest
			steps.draw(self,foot,height,outfit)
		return
	var point := walk_point(focus_index)
	var pos := scene.position+scene.size*point
	if not area.grow(-23).has_point(pos):
		return
	var offset := companion_offset(scene,area,pos)
	var d := 77.0 if offset.y==-64 else 63.0
	sitting((pos+offset).round(),d,idle_pose())

func region_label(place: String) -> String:
	if place=="marquesa":
		return "Estado de México"
	return "Mexico City" if place in Catalog.MEXICO else "Washington"

# Map gestures, a directory choice, and Next walk use a single trip.
# Keep the title and the skip target clear of the passenger on both panes.
func travel_view() -> void:
	var dest := find_chapter(destination)
	var place: String=chapters[dest].place
	var origin: String=chapters[last_chapter].place
	var scenery_key := Transit.background(origin,place,vehicle)
	var t := clampf(age/Transit.length(vehicle),0.0,1.0)
	var forward := region(dest) if vehicle=="plane" else destination>selected
	var frame := extra_pane if spread() else view_rect()
	if spread():
		box(view_rect(),SPRUCE)
	var delta := roundf(46*t)
	var shift := delta if forward else 46-delta
	# Crop Bainbridge ferry to open Puget Sound horizon (0.0) and Xochimilco to its
	# lower reflective canal & willow reflections (1.0) so no painted boat collides.
	var focus := 1.0 if vehicle=="trajinera" else (0.0 if vehicle=="ferry" else 0.22)
	Places.backdrop(self,Rect2(frame.position-Vector2(shift,0),frame.size+Vector2(46,0)),scenery_key,focus)
	var saved := outfit
	outfit=book.outfit_for(place)
	Transit.travel(self,vehicle,t,forward)
	outfit=saved
	var y := size.y*0.50 if spread() else size.y*0.14
	if spread():
		var page := Rect2(Vector2.ZERO,size)
		var edge := view_rect()
		if extra_pane.end.x<0:
			page=Rect2(Vector2(extra_pane.end.x,edge.position.y),Vector2(edge.end.x-extra_pane.end.x,edge.size.y))
		else:
			page=Rect2(Vector2(edge.position.x,extra_pane.end.y),Vector2(edge.size.x,edge.end.y-extra_pane.end.y))
		box(page,SPRUCE)
		small("From "+Places.name_of(origin),216,y-130,20,360,WHITE)
		for i in 13:
			var at := Vector2(72+i*24,y-89)
			if i==roundi(t*12):
				paw(at,24,YELLOW)
			else:
				box(centered(at,Vector2(9,4)),MINT if i<t*12 else Color("48776c"))
	var center := Vector2(216,y-roundf(15*(1-settle(0.21))))
	trail_sign(centered(center,Vector2(364,107)))
	small("Next stop   •   "+region_label(place),216,center.y-22,18,313,YELLOW)
	lettering(Places.name_of(place),center+Vector2(0,14),49,309,WHITE)
	note_sign("Tap to skip",Vector2(216,y+118 if spread() else size.y-58),271,28)
	touch(view_rect(),"land",finish_trip)
