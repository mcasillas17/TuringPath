extends "res://journey/stamp_book.gd"

## The preview can move freely. Only starting a puzzle writes the last walk.
const Landmarks := preload("res://journey/landmarks.gd")
const Atmosphere := preload("res://journey/atmosphere.gd")
const CLOUDS := preload("res://art/worlds/clouds.png")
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
var hop_origin := Vector2.ZERO
var page_open := false
var page_slide := 0.0
var slide_from := 0.0
var slide_time := 1.0
var return_camera := Vector2.ZERO
var return_zoom := 1.0

func current_section() -> Dictionary:
	return sections[section_id]

func map_area() -> Rect2:
	if spread():
		return extra_pane
	# Signs and gestures use the full safe width, even when the navigation
	# controls stay centered in a narrower column.
	if safe_page.has_area():
		return Rect2(safe_page.position.x,0,safe_page.size.x,size.y)
	return Rect2(Vector2.ZERO,size)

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
	var returning := screen=="directory" and not map_key.is_empty()
	var after_win := screen=="won" and day.is_empty()
	super.goto(view)
	if screen!="map":
		return
	if returning:
		previous_visit=revealed
		return
	if after_win and advanced_route and route_index<=chapters[chapter].last:
		focus_index=route_index
	else:
		focus_index=selected
	load_landscape()
	section_id=site_for(focus_index)
	var previous_site := site_for(selected)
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
	zoom=overview_zoom()
	camera_at=current_section().at
	constrain_camera()
	if after_win and previous_site!=section_id:
		camera_at=sections[previous_site].at
		constrain_camera()
		ease_camera(current_section().at,zoom,sections[previous_site].at)

func arrive(index: int, play: bool) -> void:
	# A directory selection can replace the current painting, unlike Back.
	if not play and walk_unlocked(index):
		map_key=""
	super.arrive(index,play)

func load_landscape() -> void:
	var place: String=chapters[chapter].place
	map_key=place
	sections=Landmarks.sections(chapters,place)
	var file := "park"
	var half := 0
	for pair: Array in Landmarks.PAIRS:
		if place in pair:
			file="-".join(pair)
			half=pair.find(place)
			break
	map_sheet=load("res://art/worlds/"+file+".png")
	var full := map_sheet.get_size()
	if place!="park":
		full.x*=.5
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

func overview_zoom() -> float:
	if spread() and map_area().size.y<470:
		return 1.0
	if map_key=="park" or revealed>0 or sections.size()>5:
		return 1.12
	return 1.33

func open_section(id: int) -> void:
	if id<0 or id>=sections.size() or sections[id].visit>revealed:
		return
	var site := sections[id]
	var target := playable_in(site)
	if target<0:
		say("Unlocks after walk %d"%site.start)
		return
	if not page_open and not spread():
		return_camera=camera_at
		return_zoom=zoom
		slide_page(true)
	var origin: Vector2=current_section().at
	section_id=id
	if focus_index<site.start or focus_index>site.last or not walk_unlocked(focus_index):
		focus_index=target
	var aim: Vector2=site.at
	if not spread():
		aim.y-=.05
	ease_camera(aim,1.4 if spread() else 1.72,origin)
	queue_redraw()

func slide_page(show: bool) -> void:
	page_open=show
	slide_from=page_slide
	slide_time=0 if ambient_motion else 1
	if not ambient_motion:
		page_slide=float(show)

func close_page() -> void:
	slide_page(false)
	ease_camera(return_camera,return_zoom,current_section().at)
	queue_redraw()

func preview_stamp(index: int) -> void:
	if not walk_unlocked(index):
		return
	focus_index=index
	queue_redraw()

func recenter() -> void:
	if page_open:
		close_page()
	ease_camera(current_section().at,overview_zoom(),current_section().at)

func ease_camera(target: Vector2, scale_to: float, origin: Vector2) -> void:
	camera_from=camera_at
	zoom_from=zoom
	target_zoom=scale_to
	target_at=target
	hop_origin=origin
	camera_time=0.0 if ambient_motion else 1.0
	velocity=Vector2.ZERO
	if not ambient_motion:
		camera_at=target
		zoom=scale_to
		constrain_camera()
	queue_redraw()

func map_extent() -> Vector2:
	var pane := map_area()
	var base := map_width()
	var min_width := pane.size.x if spread() else size.x
	var h := clampf(pane.size.y-(0 if spread() else 105),min_width*.94,base*1.59)
	return Vector2(base,h)*zoom

func constrain_camera() -> void:
	var half := field_rect().size*.5/map_extent()
	half.x=.5/zoom
	var lower := Vector2(half.x,half.y+.046)
	var upper := Vector2(1.0-half.x,.97-half.y)
	if upper.y<lower.y:
		lower.y=upper.y
	camera_at=camera_at.clamp(lower,upper)

func painting() -> Rect2:
	var extent := map_extent()
	return Rect2((field_rect().get_center()-extent*camera_at).round(),extent.round())

func pan_map(delta: Vector2) -> void:
	if page_open:
		return
	camera_time=1
	camera_at-=delta/map_extent()
	constrain_camera()
	queue_redraw()

func magnify(factor: float, anchor: Vector2) -> void:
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

func draw_clouds(scene: Rect2) -> float:
	var t := clock if ambient_motion else 0.0
	var stages := [.575,.323,.106]
	var phase := smoothstep(.1,1.34,age) if ambient_motion else 1.0
	var cover := lerpf(stages[previous_visit],stages[revealed],phase)
	var base := scene.position.y+cover*scene.size.y
	var drift := sin(t*.21)*scene.size.x*.014
	var height := maxf(.25*scene.size.y,base-view_rect().position.y+22)
	var width := maxf(scene.size.x*1.16,height*1.65)
	var cloud := Rect2(scene.get_center().x-width*.5+drift,base-height+sin(t*.33)*2,width,height)
	draw_texture_rect(CLOUDS,cloud,false)
	return base-height*.1

func trail_view() -> void:
	constrain_camera()
	var scene := painting()
	var pane := map_area()
	var site := current_section()
	var area := field_rect()
	var header := pane.position+Vector2(pane.size.x*.5,44)
	# The backdrop continues behind cutouts. Artwork and touch targets
	# use the same transform inside the safe area.
	scenery(map_key)
	box(view_rect(),Color("12293470"))
	draw_texture_rect_region(map_sheet,scene,panel_uv)
	if ambient_motion:
		Atmosphere.draw(self,map_key,scene,clock)
	var cloud_line := draw_clouds(scene)
	var saved := outfit
	outfit=book.favorite if book.favorite!="auto" else (map_key if map_key in book.unlocked else "home")
	var visible_sites := []
	if not page_open and page_slide<=0.01:
		for i in sections.size():
			var s := sections[i]
			if s.visit>revealed:
				continue
			var pos: Vector2=scene.position+scene.size*s.at
			if s.visit>previous_visit and pos.y<cloud_line and age<1.34 and ambient_motion:
				continue
			var width := minf(pane.size.x*.4,clampf(TITLE.get_string_size(s.name,HORIZONTAL_ALIGNMENT_LEFT,-1,27).x+32,98,166))
			var rect := centered(pos.round(),Vector2(width,49))
			if pos.y<area.position.y+19 or pos.y>area.end.y-19 or pos.x<pane.position.x+30 or pos.x>pane.end.x-30:
				continue
			rect.position.x=clampf(rect.position.x,pane.position.x+6,pane.end.x-width-6)
			visible_sites.append([i,rect])
	if page_open or page_slide>0 or visible_sites.any(func(row: Array) -> bool: return row[0]==section_id):
		draw_companion(scene,site,area)
	for row: Array in visible_sites:
		var i: int=row[0]
		var s := sections[i]
		var done := true
		for j in range(s.start,s.last+1):
			if j not in complete:
				done=false
				break
		wooden_sign(row[1],s.name,i==section_id,done,playable_in(s)<0,"site%d"%s.start,open_section.bind(i))
	map_header(header,pane.size.x,map_key,directory)
	if spread():
		var paper := view_rect()
		if pane.end.x<0:
			paper.position.x=pane.end.x+2
			paper.end=view_rect().end
		else:
			paper.position.y=pane.end.y+2
			paper.end=view_rect().end
		box(paper,SPRUCE)
	if spread() or page_slide>0:
		stamp_page(site,1.0 if spread() else page_slide,preview_stamp,close_page)
	map_footer(play_preview,recenter)
	outfit=saved

func play_preview() -> void:
	level_chosen.emit(focus_index)

func draw_companion(scene: Rect2, site: Dictionary, area: Rect2) -> void:
	var d := lerpf(clampf(scene.size.x*.171,69,105),clampf(area.size.y*.42,85,156),page_slide)
	var offset := Vector2(0,-29-d*.44)
	if map_key=="park" and section_id==1:
		offset.x=-scene.size.x*.06
	offset.y=lerpf(offset.y,-area.size.y*.1,page_slide)
	var end: Vector2=scene.position+scene.size*site.at+offset
	if end.y-d*.44<area.position.y and page_slide==0:
		end.y+=d*.89+55
	if page_slide>0:
		end.y=clampf(end.y,area.position.y+d*.45,area.end.y-d*.45)
		end.x=clampf(end.x,area.position.x+d*.4,area.end.x-d*.4)
	if camera_time<1 and hop_origin!=site.at:
		board_hop(scene.position+scene.size*hop_origin+offset,end,d,camera_time,false)
	else:
		sitting(end.round(),d,idle_pose())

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
	var focus := 0.33 if vehicle=="ferry" or vehicle=="trajinera" else 0.22
	Places.backdrop(self,Rect2(frame.position-Vector2(shift,0),frame.size+Vector2(46,0)),scenery_key,focus)
	var saved := outfit
	outfit=book.favorite if book.favorite!="auto" else (place if place in book.unlocked else "home")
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
