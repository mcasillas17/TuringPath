class_name WorldAtlasView
extends "res://journey/stamp_book.gd"

# Coordinates use the source painting's 1024 × 1536 grid. The tour order
# comes from the campaign, including the different first ferry crossing.
const Stroll := preload("res://journey/stroll.gd")
const Marker := preload("res://journey/waymark.gd")
const Areas := preload("res://journey/subworlds.gd")
const StageScene := preload("res://ui/map_stage.tscn")
const CHART_SIZE := Vector2(1024,1536)
const TOUR_SIZE := 16
const WA_COUNT := 10
const PINS := {
	"home":Vector2(192,240), "park":Vector2(517,245), "redmond":Vector2(838,257),
	"kirkland":Vector2(845,607), "bainbridge":Vector2(548,561), "seattle":Vector2(172,578),
	"alki":Vector2(242,944), "orcas":Vector2(804,922), "orchard":Vector2(799,1273),
	"snow":Vector2(212,1272), "xochimilco":Vector2(238,401), "coyoacan":Vector2(776,387),
	"san_angel":Vector2(769,859), "museo":Vector2(249,860), "ajusco":Vector2(213,1300),
	"marquesa":Vector2(764,1307)
}
# Each line starts in a clearing and follows the painted footbridges to
# the next stop. The later tours take a different ferry through the sound.
const BENDS := {
	"home":[Vector2(274,235),Vector2(350,251),Vector2(421,244),Vector2(458,256)],
	"park":[Vector2(571,278),Vector2(672,238),Vector2(725,245),Vector2(754,268)],
	"redmond":[Vector2(789,284),Vector2(836,329),Vector2(824,352),Vector2(729,380),Vector2(704,412),Vector2(718,451),Vector2(677,490),Vector2(686,524),Vector2(668,558),Vector2(718,604)],
	"kirkland":[Vector2(717,604),Vector2(689,562),Vector2(661,552),Vector2(620,561)],
	"bainbridge":[Vector2(512,516),Vector2(454,489),Vector2(422,492),Vector2(369,529),Vector2(309,540),Vector2(280,565)],
	"seattle":[Vector2(244,600),Vector2(196,631),Vector2(204,665),Vector2(306,707),Vector2(331,741),Vector2(428,765),Vector2(457,807),Vector2(331,841),Vector2(289,874)],
	"alki":[Vector2(336,957),Vector2(410,978),Vector2(482,953),Vector2(540,909),Vector2(613,923),Vector2(683,906)],
	"orcas":[Vector2(837,956),Vector2(940,1004),Vector2(983,1081),Vector2(990,1173),Vector2(947,1231),Vector2(906,1266)],
	"orchard":[Vector2(684,1285),Vector2(555,1275),Vector2(471,1239),Vector2(428,1241),Vector2(374,1270),Vector2(322,1286)],
	"xochimilco":[Vector2(311,436),Vector2(349,401),Vector2(344,368),Vector2(411,331),Vector2(466,292),Vector2(513,287),Vector2(566,326),Vector2(643,327),Vector2(669,354),Vector2(649,389),Vector2(665,414)],
	"coyoacan":[Vector2(725,423),Vector2(769,462),Vector2(840,492),Vector2(838,517),Vector2(900,543),Vector2(983,514),Vector2(1000,582),Vector2(1000,774),Vector2(949,821),Vector2(872,844)],
	"san_angel":[Vector2(680,888),Vector2(631,871),Vector2(645,832),Vector2(541,813),Vector2(521,838),Vector2(401,855),Vector2(369,879)],
	"museo":[Vector2(331,897),Vector2(280,937),Vector2(171,960),Vector2(55,996),Vector2(24,1042),Vector2(23,1179),Vector2(107,1247)],
	"ajusco":[Vector2(317,1343),Vector2(358,1324),Vector2(365,1281),Vector2(438,1237),Vector2(492,1214),Vector2(555,1238),Vector2(638,1280),Vector2(627,1322),Vector2(667,1346)]
}
const CHANNELS := {
	"kirkland":[Vector2(735,643),Vector2(570,679),Vector2(364,680),Vector2(293,634),Vector2(256,597)],
	"alki":[Vector2(310,924),Vector2(474,891),Vector2(511,805),Vector2(475,741),Vector2(543,654)],
	"bainbridge":[Vector2(608,563),Vector2(664,556),Vector2(710,595),Vector2(708,677),Vector2(633,709),Vector2(581,763),Vector2(612,863),Vector2(656,914)]
}
# Most regional roads cross bridges. Only these legs board a ferry.
const PIERS := {
	"orcas_orchard":Vector2i(1,4), "kirkland_seattle":Vector2i(0,4),
	"alki_bainbridge":Vector2i(0,4), "bainbridge_orcas":Vector2i(2,7)
}
const WA_GLINTS := [Vector2(47,314),Vector2(382,374),Vector2(548,328),Vector2(932,361),Vector2(363,608),Vector2(486,689),Vector2(63,686),Vector2(780,865),Vector2(912,814),Vector2(379,860),Vector2(969,968),Vector2(354,1016),Vector2(431,1310),Vector2(784,1434)]
const MX_GLINTS := [Vector2(211,311),Vector2(340,249),Vector2(483,175),Vector2(292,150),Vector2(473,338),Vector2(793,306),Vector2(199,768),Vector2(284,781),Vector2(466,940),Vector2(575,1022),Vector2(496,1298),Vector2(479,1386)]
const HALF := Vector2(.5,.5)
var world_stop := 0
var overview := false
var overview_from := 0
var map_stage: MapStage
var chart: Texture2D:
	get: return map_stage.map_sprite.texture if map_stage else null
var _clouds: Texture2D
var cloud_time := 1.0

func clouds_texture() -> Texture2D:
	if _clouds == null:
		_clouds = load("res://art/worlds/clouds.png")
	return _clouds
var world_zoom: float:
	get: return map_stage.camera.zoom.x if map_stage else 1.0
	set(value): map_stage.camera.zoom = Vector2.ONE * value
var world_at: Vector2:
	get: return map_stage.camera.position / CHART_SIZE if map_stage else HALF
	set(value): map_stage.camera.position = value * CHART_SIZE
var journey: Stroll
var dive_to := -1
var dive_time := 0.0
var dive_from := HALF
var dive_scale := 1.0

func map_area() -> Rect2:
	if spread():
		return extra_pane
	if safe_page.has_area():
		return Rect2(safe_page.position.x,0,safe_page.size.x,size.y)
	return Rect2(Vector2.ZERO,size)

func _exit_tree() -> void:
	Places.clear_cache()

func goto(view: String) -> void:
	if view!="world":
		journey=null
		if map_stage and view!="directory":
			map_stage.load_map_texture(null)
	elif not journey:
		if screen=="title":
			find_turing()
		elif screen!="directory" or not chart:
			show_chart(last_chapter,false)
	if map_stage:
		map_stage.visible=view=="world"
	if view not in ["world","map"]:
		_clouds=null
	cloud_time=1.0
	dive_to=-1
	super.goto(view)

func area_id() -> int:
	return Areas.index_for(world_stop%TOUR_SIZE)

func show_chart(id: int, whole: bool, animate := true) -> void:
	if not map_stage:
		map_stage=StageScene.instantiate() as MapStage
		map_stage.embed()
		add_child(map_stage)
	world_stop=id
	overview=whole
	var painting: String=("mexico" if region(id) else "washington") if whole else "area-"+Areas.FILES[area_id()]
	# Only the displayed chart stays resident while exploring the atlas.
	map_stage.load_map_texture(Places.load_texture("res://art/worlds/"+painting+".png"))
	if not whole:
		var idx := area_id()
		for neighbor_step: int in [-1, 1]:
			var next_area: int = idx + neighbor_step
			if next_area >= 0 and next_area < Areas.FILES.size():
				Places.preload_async("res://art/worlds/area-" + Areas.FILES[next_area] + ".png")
	else:
		Places.preload_async("res://art/worlds/" + ("washington" if region(id) else "mexico") + ".png")
	world_zoom=1
	world_at=world_pin(id)
	velocity=Vector2.ZERO
	cloud_time=0 if animate and travel_motion else 1
	hits.clear()
	queue_redraw()

func open_overview() -> void:
	overview_from=world_stop
	show_chart(world_stop,true)

func world_back() -> void:
	if journey:
		finish_stroll()
	elif dive_to>=0:
		finish_dive()
	elif overview:
		show_chart(overview_from,false)
	else:
		goto("title")

func turn_chart(step: int) -> void:
	if journey or dive_to>=0:
		return
	if overview:
		switch_region(step>0)
		return
	var area := area_id()+step
	if area<0 or area>=Areas.FILES.size():
		return
	var first: int=region_start(false)+Areas.START[area]
	var last: int=region_start(false)+Areas.START[area+1]-1
	show_chart(clampi(find_chapter(route_index),first,last),false)

func region_start(mexico: bool) -> int:
	return floori(world_stop/float(TOUR_SIZE))*TOUR_SIZE+(WA_COUNT if mexico else 0)

func region_end(mexico: bool) -> int:
	return region_start(false)+(TOUR_SIZE if mexico else WA_COUNT)

func switch_region(mexico: bool) -> void:
	if journey or dive_to>=0 or mexico==region(world_stop):
		return
	var first: int=region_start(mexico)
	var last := region_end(mexico)
	show_chart(clampi(find_chapter(route_index),first,last-1),true)

func switch_tour(tour: int) -> void:
	if journey or dive_to>=0 or tour<0 or tour>2:
		return
	if tour == floori(world_stop/float(TOUR_SIZE)):
		return
	var mexico := region(world_stop)
	var first: int = tour*TOUR_SIZE + (WA_COUNT if mexico else 0)
	var last: int = tour*TOUR_SIZE + (TOUR_SIZE if mexico else WA_COUNT) - 1
	show_chart(clampi(find_chapter(route_index),first,last),true)

func world_pin(id: int) -> Vector2:
	return (PINS if overview else Areas.PINS)[chapters[id].place]/CHART_SIZE

func world_field() -> Rect2:
	var pane := map_area()
	var top := 124.0 if overview and not journey and not spread() else 78.0
	pane.position.y+=top
	pane.size.y-=(top+(6.0 if spread() else 92.0))
	return pane

func chart_size() -> Vector2:
	var field := world_field()
	var width := minf(field.size.x - 8.0, maxf(field.size.y * 0.90, minf(field.size.x - 8.0, 320.0)))
	return Vector2(width, clampf(field.size.y, width * 1.12, width * 1.72))

func world_size() -> Vector2:
	return chart_size() * world_zoom

func keep_world_in_view() -> void:
	var extent := world_size()
	var half := (world_field().size*.5/extent).min(HALF)
	if journey:
		# On coastal bends allow a little sea past the paper edge so the
		# ferry, tail and muzzle stay in frame even on narrow displays.
		var room := Vector2(64,94)/extent
		half=half-(room-journey.position.min(Vector2.ONE-journey.position)).max(Vector2.ZERO)
	world_at=world_at.clamp(half,Vector2.ONE-half)

func pan_world(delta: Vector2) -> void:
	if not journey and dive_to<0:
		map_stage.pan(delta * CHART_SIZE / chart_size())
		keep_world_in_view()
		queue_redraw()

func zoom_world(factor: float, anchor: Vector2) -> void:
	if journey or dive_to>=0:
		return
	var offset := (anchor-world_field().get_center())/world_size()
	map_stage.zoom_at(factor,(world_at+offset)*CHART_SIZE)
	keep_world_in_view()
	queue_redraw()

func find_turing() -> void:
	# Find returns Turing to the frontier without changing the last replay
	# bookmark. Browsing a different chart alone never changes his location.
	last_chapter=find_chapter(route_index)
	show_chart(last_chapter,false,false)

func browse_world() -> void:
	directory()
	directory_page=floori(world_stop/4.0)

func enter_place(id: int) -> void:
	if journey or dive_to>=0:
		return
	world_stop=id
	var target := playable_in(chapters[id])
	queue_redraw()
	if not overview and target<0:
		return
	if not overview and can_stroll(id):
		start_stroll(target,false)
		return
	# In the overview even locked places can be inspected up close.
	dive_to=id
	if not travel_motion:
		finish_dive()
		return
	dive_time=0
	dive_scale=world_zoom
	dive_from=world_at
	velocity=Vector2.ZERO
	hits.clear()

func finish_dive() -> void:
	var id := dive_to
	dive_to=-1
	if id<0:
		return
	if overview:
		show_chart(id,false)
	else:
		travel(playable_in(chapters[id]))

func can_stroll(id: int) -> bool:
	return travel_motion and chapters[id].place!=chapters[last_chapter].place and region(id)==region(last_chapter)

func departure_pin(id: int) -> int:
	# The directory can jump between tours. Stand on the same physical
	# landmark in the destination tour, whose ferry order may differ.
	var first := id-id%TOUR_SIZE
	for stop in range(first,first+TOUR_SIZE):
		if chapters[stop].place==chapters[last_chapter].place:
			return stop
	return -1

func travel(index: int, play := false) -> void:
	if not walk_unlocked(index) or journey:
		return
	var id := find_chapter(index)
	if can_stroll(id):
		var origin: String=chapters[last_chapter].place
		var dest: String=chapters[id].place
		var transport := Transit.mode(origin,dest,false)
		# Keep dedicated departure scenes for story crossings. Map trips
		# stay on the chart, including the ferry lanes in Puget Sound.
		var nearby := Areas.index_for(id%TOUR_SIZE)==Areas.index_for(last_chapter%TOUR_SIZE)
		if screen=="directory" or transport.is_empty() or (nearby and transport=="bus"):
			start_stroll(index,play)
			return
	super.travel(index,play)

func road_bends(id: int, whole: bool) -> Array:
	var place: String=chapters[id].place
	if whole:
		return (CHANNELS if id>=TOUR_SIZE and CHANNELS.has(place) else BENDS)[place]
	return Areas.road(place,chapters[id+1].place)

func path_between(a: int, b: int, whole: bool) -> Stroll:
	var path := Stroll.new(CHART_SIZE)
	var pins := PINS if whole else Areas.PINS
	var first := mini(a,b)
	path.append(pins[chapters[first].place])
	for id in range(first,maxi(a,b)):
		var origin: String=chapters[id].place
		var dest: String=chapters[id+1].place
		var piers: Vector2i=(PIERS if whole else Areas.PIERS).get(origin+"_"+dest,Vector2i(-1,-1))
		var bends := road_bends(id,whole)
		var boarding := 0.0
		for i in bends.size():
			path.append(bends[i])
			if i==piers.x:
				boarding=path.length
			if i==piers.y:
				path.crossings.append(Vector2(boarding,path.length))
		path.append(pins[dest])
	path.start(a>b,false)
	return path

func start_stroll(index: int, play: bool) -> void:
	var id := find_chapter(index)
	var origin := departure_pin(id)
	if origin<0:
		super.travel(index,play)
		return
	var whole := Areas.index_for(id%TOUR_SIZE)!=Areas.index_for(origin%TOUR_SIZE)
	var same_chart := screen=="world" and not whole and area_id()==Areas.index_for(id%TOUR_SIZE)
	# A trip from Continue already has a departure. Opening its map must
	# not run the title's Find action or load a second painting.
	journey=path_between(origin,id,whole)
	if not same_chart:
		show_chart(id,whole,false)
	world_stop=id
	if screen!="world":
		goto("world")
	destination=index
	play_on_arrival=play
	vehicle=""
	map_stage.bind_path(journey.curve)
	dive_scale=world_zoom
	dive_from=world_at
	cloud_time=1
	velocity=Vector2.ZERO
	hits.clear()
	queue_redraw()

func finish_stroll() -> void:
	if journey:
		journey=null
		arrive(destination,play_on_arrival)

func advance_world(delta: float) -> void:
	if journey:
		journey.advance(delta)
		map_stage.follower.progress=journey.distance
		var follow := 1.9 if not overview else 1.65
		world_zoom=lerpf(dive_scale,maxf(dive_scale,follow),journey.departure())+.38*journey.arrival()
		world_at=dive_from.lerp(journey.focus,journey.departure()).lerp(journey.position,journey.arrival())
		keep_world_in_view()
		if journey.progress()>=1:
			finish_stroll()
		queue_redraw()
		return
	if cloud_time<1:
		cloud_time=minf(1,cloud_time+delta/.44)
		queue_redraw()
	if dive_to>=0:
		dive_time=minf(1,dive_time+delta/.43)
		var t := smoothstep(0,1,dive_time)
		world_zoom=lerpf(dive_scale,3.4,t)
		world_at=dive_from.lerp(world_pin(world_stop),t)
		if dive_time>=1:
			finish_dive()
		queue_redraw()

static var _route_dot_tex := {}
var _route_cache_key := []
var _route_active_pts := PackedVector2Array()
var _route_inactive_pts := PackedVector2Array()

static func _route_dot(active: bool) -> Texture2D:
	if not _route_dot_tex.has(active):
		var img := Image.create_empty(16,16,false,Image.FORMAT_RGBA8)
		var rim := Color("282132e6") if active else Color("172838cc")
		var fill := GOLD[0] if active else Color("fff6d2")
		for y in 16:
			for x in 16:
				var d := Vector2(x+0.5-8.0,y+0.5-8.0).length()
				if d<=5.0:
					img.set_pixel(x,y,fill)
				elif d<=7.8:
					img.set_pixel(x,y,rim)
		_route_dot_tex[active] = PixelArt.pack(img)
	return _route_dot_tex[active]

func world_route(scene: Rect2, first: int, end_id: int) -> void:
	var key := [overview,first,end_id,route_index,complete.size()]
	if _route_cache_key != key:
		_route_cache_key = key
		_route_active_pts = PackedVector2Array()
		_route_inactive_pts = PackedVector2Array()
		var pins := PINS if overview else Areas.PINS
		for id in range(first,end_id-1):
			var place: String=chapters[id].place
			var path := road_bends(id,overview)
			var start: Vector2=pins[place]
			var distance := 0.0
			var active: bool=playable_in(chapters[id+1])>=0 and chapters[id].count==chapters[id].last-chapters[id].start+1
			var gap := 22.0 if active else 30.0
			var bucket := _route_active_pts if active else _route_inactive_pts
			for step in range(path.size()+1):
				var end: Vector2=path[step] if step<path.size() else pins[chapters[id+1].place]
				var length := end.distance_to(start)
				while distance<length:
					bucket.append(start.lerp(end,distance/length)/CHART_SIZE)
					distance+=gap
				distance-=length
				start=end
	var d := clampf((scene.size.x/CHART_SIZE.x)*13.5,4.8,10.5)+3.5
	var span := Vector2.ONE*d
	var half_span := span*0.5
	if not _route_inactive_pts.is_empty():
		var tex := _route_dot(false)
		for pt: Vector2 in _route_inactive_pts:
			draw_texture_rect(tex,Rect2((scene.position+pt*scene.size).round()-half_span,span),false)
	if not _route_active_pts.is_empty():
		var tex := _route_dot(true)
		for pt: Vector2 in _route_active_pts:
			draw_texture_rect(tex,Rect2((scene.position+pt*scene.size).round()-half_span,span),false)

const SHORT_NAMES := {
	"home":"Home","park":"Marymoor","redmond":"Redmond","kirkland":"Kirkland",
	"bainbridge":"Bainbridge","seattle":"Seattle","alki":"Alki","orcas":"Orcas",
	"orchard":"Orchard","snow":"Cascades","xochimilco":"Xochimilco","coyoacan":"Coyoacán",
	"san_angel":"San Ángel","museo":"Museo","ajusco":"Ajusco","marquesa":"Marquesa"
}

func world_marker(center: Vector2, id: int, field: Rect2, extent: Vector2, companion: int) -> void:
	var area := chapters[id]
	var locked := playable_in(area)<0
	var selected_stop := id==world_stop
	var is_companion := id==companion
	var done: bool=area.count==area.last-area.start+1
	var compact_map := extent.y<420
	var d := 44 if (selected_stop or is_companion) else (35 if done else 32)
	if not overview:
		d=(45 if (selected_stop or is_companion) else 37) if compact_map else (56 if (selected_stop or is_companion) else 45)
	var pos := center.round()
	# Never turn a locked stop hero-gold when tapped; keep Turing's unlocked stop highlighted.
	var state := "later" if locked else ("here" if (selected_stop or is_companion) else ("done" if done else "later"))
	if selected_stop and locked:
		draw_circle(pos, d * 0.56 + 2.5, NIGHT)
		draw_circle(pos, d * 0.56, Color("f6e4bc"))
	mounted(Marker.button(state),pos,d)
	if locked:
		glyph("lock",pos-Vector2(0,1),1.45,PLUM)
	elif done:
		glyph("check",pos-Vector2(0,2),1.55,PLUM if state=="here" else WHITE)
	else:
		paw(pos-Vector2(0,1),20,PLUM)
	if is_companion:
		var saved := outfit
		outfit=book.outfit_for(area.place)
		var clearance := 17 if overview or compact_map else 23
		var span := clampf((pos.y-field.position.y-clearance)*1.02,33,64 if overview or compact_map else 87)
		if pos.y-field.position.y<clearance+30:
			var side := 46 if pos.x<field.get_center().x else -46
			sitting(pos+(Vector2(0,35) if overview else Vector2(side,0)),span,idle_pose())
		else:
			sitting(pos-Vector2(0,clearance+span*.445),span,idle_pose())
		outfit=saved
	# Both the landmark and its pin open the place.
	var target := (extent*Vector2(.22,.16)).clamp(Vector2(43,43),Vector2(156,140))
	var hit := centered(pos-Vector2(0,target.y*.5-22),target)
	if overview:
		var tag := overview_label(pos,field,area.place,selected_stop,locked)
		hit=hit.merge(tag)
	else:
		var tag := area_label(pos,field,extent,area.place,selected_stop,locked)
		hit=hit.merge(tag)
	touch(hit.intersection(field),"place%d"%id,enter_place.bind(id),field)

func overview_label(pos: Vector2, field: Rect2, place: String, selected_stop: bool, locked: bool) -> Rect2:
	var label: String = SHORT_NAMES.get(place, Places.name_of(place))
	var pts := 14
	var width := clampf(SANS_BOLD.get_string_size(label,HORIZONTAL_ALIGNMENT_CENTER,-1,pts).x+14,56,110)
	var x := clampf(pos.x,field.position.x+width*.5+3,field.end.x-width*.5-3)
	var y := pos.y+27
	if y+11>field.end.y:
		y=pos.y-27
	var tag := centered(Vector2(x,y),Vector2(width,22))
	cut(tag.grow(2),NIGHT,5)
	var fill := GOLD[0] if (selected_stop and not locked) else (SLATE[0] if locked else PARCHMENT)
	cut(tag,fill,4)
	lettering(label,tag.get_center(),pts,width-8,PLUM,0,SANS_BOLD)
	return tag

func area_label(pos: Vector2, field: Rect2, extent: Vector2, place: String, here: bool, locked: bool) -> Rect2:
	var label := Places.name_of(place)
	var small_chart := extent.y<420
	var limit := field.size.x*.6
	if Areas.FILES[area_id()]=="sound":
		# The two islands on each row need separate touch targets.
		limit=minf(field.size.x,extent.x)*.44
		if limit<157:
			label=label.trim_prefix("Downtown ").trim_suffix(" Island")
	var width := clampf(TITLE.get_string_size(label,HORIZONTAL_ALIGNMENT_CENTER,-1,25).x+20,80,limit)
	var x := clampf(pos.x,field.position.x+width*.5+4,field.end.x-width*.5-4)
	var tag := centered(Vector2(x,pos.y+(31 if small_chart else 38)),Vector2(width,26 if small_chart else 30))
	if tag.end.y>field.end.y:
		return centered(pos,Vector2(1,1))
	cut(tag.grow(3),NIGHT,6)
	var rim := GOLD[2] if (here and not locked) else (Color("6f6559") if locked else Color("875642"))
	var face := GOLD[0] if (here and not locked) else (SLATE[0] if (here and locked) else (Color("eee5d0") if locked else PARCHMENT))
	cut(tag.grow(1),rim,5)
	cut(tag,face,4)
	lettering(label,tag.get_center()-Vector2(0,1),25,width-10,PLUM)
	return tag

func world_footer() -> void:
	var c := chapters[world_stop]
	var target := playable_in(c)
	var locked := target<0
	var label := Places.name_of(c.place)
	var sub := "Walks %d–%d   •   %d/%d" % [c.start+1,c.last+1,c.count,c.last-c.start+1]
	if overview:
		label=Areas.NAMES[area_id()]
		sub="See area · "+Places.name_of(c.place)
		locked=false
	elif locked:
		sub="Locked · Finish walk %d"%c.start
	var p := Vector2(216,size.y-46)
	if spread():
		# Frame the preview photo cleanly at ~4:3 on spacious book/wide screens
		# instead of stretching a tall hallway strip across the right pane.
		var panel_h := size.y - 122.0
		var photo_h := minf(panel_h * 0.62, 430.0)
		var card_top := 17.0
		var pill_top := 26.0
		if panel_h > photo_h + 90.0:
			var sheet := Rect2(16, card_top, 400, panel_h)
			paper_card(sheet)
			var photo := Rect2(28, card_top + 12, 376, photo_h - 12)
			box(photo.grow(3), PLUM)
			Places.backdrop(self, photo, c.place, .26)
			if overview:
				pill_top = card_top + 18.0
			else:
				note_sign(TOURS[world_stop/TOUR_SIZE], Vector2(216, card_top + 46), 280, 30)
			var d := minf(photo.size.y * .52, 184)
			sitting(Vector2(216, photo.end.y - d * .48 - 6), d, idle_pose())
			var info_y := photo.end.y + (sheet.end.y - photo.end.y) * 0.5
			lettering(Places.name_of(c.place), Vector2(216, info_y - 34), 38, 356, DEEP)
			small(Areas.NAMES[area_id()], 216, info_y - 2, 16, 350, MUTED)
			small("Walks %d–%d  •  %d/%d complete" % [c.start+1, c.last+1, c.count, c.last-c.start+1], 216, info_y + 22, 17, 350, PLUM)
			var bar := Rect2(56, info_y + 44, 320, 8)
			cut(bar, Color("d8be96"), 4)
			var fill := bar
			fill.size.x *= float(c.count) / maxi(1, c.last - c.start + 1)
			if fill.size.x > 0:
				cut(fill, EMERALD, 4)
		else:
			var photo := Rect2(16,17,400,size.y-139)
			plaque(photo)
			Places.backdrop(self,photo.grow(-6),c.place,.24)
			if not overview:
				note_sign(TOURS[world_stop/TOUR_SIZE],Vector2(216,64),304,34)
			var d := minf(photo.size.y*.51,188)
			sitting(Vector2(216,photo.end.y-d*.55-8),d,idle_pose())
		if overview:
			var current_tour := floori(world_stop/float(TOUR_SIZE))
			var pill_w := 118.0
			var start_x := 216.0-(pill_w*3+12)*.5
			for t in 3:
				var tid := "world_tour%d"%t
				var pill := Rect2(start_x+t*(pill_w+6),pill_top,pill_w,42)
				plaque(pill,GOLD if t==current_tour else JADE,1 if held_id==tid else 3)
				lettering(TOURS[t],pill.get_center(),22,pill_w-10,PLUM if t==current_tour else WHITE)
				touch(pill,tid,switch_tour.bind(t))
	var icon := centered(p-Vector2(168,0),Vector2(60,60))
	button(icon,"","locate",find_turing,CREAM)
	sitting(icon.get_center()-Vector2(0,5),42,0)
	lettering("Find",icon.get_center()+Vector2(0,20),12,52,PLUM,0,SANS_BOLD)
	var card := centered(p+Vector2(38,0),Vector2(325,66))
	plaque(card,SLATE if locked else GOLD)
	lettering(label,p+Vector2(14,-13),32,258,PLUM)
	small(sub,230,p.y+12,16,251,PLUM)
	glyph("lock" if locked else "play",p+Vector2(171,0),1.9,PLUM)
	if not locked:
		touch(card,"explore",enter_place.bind(world_stop))

func region_tab(center: Vector2, width: float, mexico: bool) -> void:
	var active := region(world_stop)==mexico
	var first: int=region_start(mexico)
	var last := region_end(mexico)-1
	var tab := centered(center,Vector2(width,57))
	var label := "México" if mexico else "Washington"
	var id := "mexico" if mexico else "washington"
	plaque(tab,GOLD if active else JADE,1 if held_id==id else 3)
	lettering(label,center-Vector2(0,11),29,width-10,PLUM if active else WHITE)
	small("%d – %d"%[chapters[first].start+1,chapters[last].last+1],center.x,center.y+12,16,width-9,PLUM if active else MINT)
	touch(tab,id,switch_region.bind(mexico))

func area_header(center: Vector2, width: float) -> void:
	var area := area_id()
	var mexico := region(world_stop)
	var title := "México" if mexico else "Washington"
	var split := Areas.index_for(WA_COUNT)
	var page := area-split if mexico else area
	var total := Areas.FILES.size()-split if mexico else split
	trail_sign(centered(center,Vector2(width,61)),false)
	lettering(Areas.NAMES[area],center-Vector2(0,11),33,width-96)
	small("%s  ·  %d/%d"%[title,page+1,total],center.x,center.y+14,16,width-94,YELLOW)
	for step in [-1,1]:
		var p := center+Vector2(step*(width*.5-26),0)
		var available: bool=area+step>=0 and area+step<Areas.FILES.size()
		var icon := "next" if step>0 else "prev"
		var id := "area_"+icon
		glyph(icon,p+Vector2(0,2 if held_id==id else 0),2.15,GOLD[0] if available else Color("49716a"))
		if available:
			touch(centered(p,Vector2(52,58)),id,turn_chart.bind(step),map_area())

func world_view() -> void:
	var pane := map_area()
	var field := world_field()
	keep_world_in_view()
	var scene := map_stage.project_chart(view_rect(),field,world_size())
	var mexico := region(world_stop)
	var first: int=region_start(mexico) if overview else region_start(false)+Areas.START[area_id()]
	var end_id: int=region_end(mexico) if overview else region_start(false)+Areas.START[area_id()+1]
	if ambient_motion:
		var sparkles: Array=(MX_GLINTS if mexico else WA_GLINTS) if overview else Areas.GLINTS[area_id()]
		if not overview:
			Areas.ambient(self,area_id(),scene,clock)
		for i in sparkles.size():
			var t := fposmod(clock*.4+i*.35,1)
			if t<.21:
				var point: Vector2=sparkles[i]/CHART_SIZE
				glint(scene.position+scene.size*point,5*sin(PI*t/.21),WHITE)
	world_route(scene,first,end_id)
	if journey:
		var goal := scene.position+world_pin(world_stop)*scene.size
		mounted(Marker.button("here"),goal,40)
		paw(goal,19,PLUM)
		var saved := outfit
		outfit=book.outfit_for(chapters[last_chapter].place)
		var foot := scene.position+scene.size*map_stage.follower.position/CHART_SIZE
		foot.y-=23*(1-journey.departure())+18*journey.arrival()
		journey.draw(self,foot,clampf(scene.size.x*.102,56,86),outfit)
		outfit=saved
	else:
		for id in range(first,end_id):
			var p := scene.position+world_pin(id)*scene.size
			if field.grow(-22).has_point(p):
				world_marker(p,id,field,scene.size,last_chapter)
	if cloud_time<1:
		var lift := smoothstep(0,1,cloud_time)
		var clouds := Transit.Flight.part("cloud")
		for i in range(6):
			var side := 1 if i%2 else -1
			var size_px := Vector2(field.size.x*1.48,field.size.y*.29)
			var p := field.position+field.size*Vector2(.50+side*lift*1.30,(i+.5)/6.0)
			draw_texture_rect(clouds,centered(p,size_px),false,Color(1,1,1,.87*(1-lift)))
	var bar := pane
	bar.size.y=78
	# Carry the illustrated sky through the camera inset above the tabs,
	# trimmed tightly at bar.end.y so roofs and Space Needle spires stay clear.
	var sky := bar if spread() else view_rect()
	var drift := sin(clock*.20)*8 if ambient_motion else 0.0
	var bank := Vector2(sky.size.x*1.14,maxf(sky.size.x*.44,bar.end.y-sky.position.y+22))
	draw_texture_rect(clouds_texture(),Rect2(Vector2(sky.get_center().x+drift-bank.x*.5,bar.end.y+3-bank.y).round(),bank),false,Color(1,1,1,0.92))
	var center := bar.get_center()
	var dx := minf(pane.size.x*.5-35,184)
	if journey:
		trail_sign(centered(center,Vector2(dx*2,56)),false)
		lettering(Places.name_of(chapters[world_stop].place),center,35,dx*2-28)
	else:
		button(centered(center-Vector2(dx,0),Vector2.ONE*50),"","home",world_back,CREAM,"back")
		var right := centered(center+Vector2(dx,0),Vector2(54,52))
		if overview:
			labeled_button(right,"List","show",browse_world,"list",CREAM,pane)
			var tab_width := dx-43
			var offset := Vector2(tab_width*.5+5,0)
			region_tab(center-offset,tab_width,false)
			region_tab(center+offset,tab_width,true)
			if not spread():
				var tour_span := minf(pane.size.x-16,416)
				var pill_w := floorf((tour_span-12)/3.0)
				var start_x := center.x-(pill_w*3+12)*.5
				var current_tour := floori(world_stop/float(TOUR_SIZE))
				for t in 3:
					var tid := "world_tour%d"%t
					var pill := Rect2(start_x+t*(pill_w+6),bar.end.y+2,pill_w,40)
					plaque(pill,GOLD if t==current_tour else JADE,1 if held_id==tid else 3)
					lettering(TOURS[t],pill.get_center(),23,pill_w-10,PLUM if t==current_tour else WHITE)
					touch(pill,tid,switch_tour.bind(t))
		else:
			labeled_button(right,"Region","atlas",open_overview,"region",CREAM,pane)
			area_header(center,2*dx-78)
	if spread():
		var side := view_rect()
		if pane.end.x<0:
			side.position.x=pane.end.x
		else:
			side.position.y=pane.end.y
		side.end=view_rect().end
		box(side,SPRUCE)
	else:
		box(Rect2(view_rect().position.x,size.y-92,view_rect().size.x,view_rect().end.y-size.y+92),SPRUCE)
	if journey:
		if spread():
			var photo := Rect2(16,17,400,size.y-139)
			plaque(photo)
			Places.backdrop(self,photo.grow(-6),chapters[world_stop].place,.24)
		var footer := Vector2(216,size.y-48)
		var track := Rect2(60,footer.y-16,312,5)
		box(track,Color("49716a"))
		track.size.x*=journey.distance/journey.length
		box(track,GOLD[0])
		paw(Vector2(track.end.x,footer.y-14),20,GOLD[0])
		small("Tap to skip",216,footer.y+16,21,300,WHITE)
		touch(view_rect(),"land",finish_stroll)
		box(view_rect(),Color(1,.99,.91,journey.arrival()*.85))
		return
	world_footer()
	if dive_to>=0:
		hits.clear()
		touch(view_rect(),"land",finish_dive)
		box(view_rect(),Color(1,.99,.91,smoothstep(.55,1,dive_time)*.85))
