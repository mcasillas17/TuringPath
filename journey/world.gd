extends "res://journey/stamp_book.gd"

# Coordinates use the source painting's 1024 × 1536 grid. The tour order
# comes from the campaign, including the different first ferry crossing.
const Marker := preload("res://journey/waymark.gd")
const WASHINGTON := preload("res://art/worlds/washington.png")
const MEXICO := preload("res://art/worlds/mexico.png")
const CLOUDS := preload("res://art/worlds/clouds.png")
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
const WA_GLINTS := [Vector2(47,314),Vector2(382,374),Vector2(548,328),Vector2(932,361),Vector2(363,608),Vector2(486,689),Vector2(63,686),Vector2(780,865),Vector2(912,814),Vector2(379,860),Vector2(969,968),Vector2(354,1016),Vector2(431,1310),Vector2(784,1434)]
const MX_GLINTS := [Vector2(211,311),Vector2(340,249),Vector2(483,175),Vector2(292,150),Vector2(473,338),Vector2(793,306),Vector2(199,768),Vector2(284,781),Vector2(466,940),Vector2(575,1022),Vector2(496,1298),Vector2(479,1386)]
const SEA := Color("09576d")
const HALF := Vector2(.5,.5)
var world_stop := 0
var cloud_time := 1.0
var world_zoom := 1.0
var world_at := HALF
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

func goto(view: String) -> void:
	if view=="world" and screen!="directory":
		world_stop=find_chapter(route_index) if screen=="title" else chapter
		world_zoom=1.0
		world_at=world_pin(world_stop)
	cloud_time=1.0
	dive_to=-1
	super.goto(view)

func regional_chart(mexico: bool) -> Texture2D:
	return MEXICO if mexico else WASHINGTON

func region_start(mexico: bool) -> int:
	return floori(world_stop/float(TOUR_SIZE))*TOUR_SIZE+(WA_COUNT if mexico else 0)

func region_end(mexico: bool) -> int:
	return region_start(false)+(TOUR_SIZE if mexico else WA_COUNT)

func switch_region(mexico: bool) -> void:
	if dive_to>=0 or mexico==region(world_stop):
		return
	var first := region_start(mexico)
	var last := region_end(mexico)
	var current := find_chapter(route_index)
	world_stop=clampi(current,first,last-1)
	world_zoom=1.0
	world_at=world_pin(world_stop)
	cloud_time=0 if travel_motion else 1.0
	hits.clear()
	queue_redraw()

func world_pin(id: int) -> Vector2:
	return PINS[chapters[id].place]/regional_chart(region(id)).get_size()

func world_field() -> Rect2:
	var pane := map_area()
	pane.position.y+=78
	pane.size.y-=84 if spread() else 170
	return pane

func world_size() -> Vector2:
	var field := world_field()
	var width := minf(field.size.x,maxf(field.size.y*.77,270))
	return Vector2(width,clampf(field.size.y,width*1.24,width*1.85))*world_zoom

func keep_world_in_view() -> void:
	var half := (world_field().size*.5/world_size()).min(HALF)
	world_at=world_at.clamp(half,Vector2.ONE-half)

func pan_world(delta: Vector2) -> void:
	if dive_to<0:
		world_at-=delta/world_size()
		keep_world_in_view()
		queue_redraw()

func zoom_world(factor: float, anchor: Vector2) -> void:
	if dive_to>=0:
		return
	var before := world_zoom
	world_zoom=clampf(before*factor,1.0,2.8)
	pan_world((anchor-world_field().get_center())*(1.0-world_zoom/before))

func find_turing() -> void:
	world_stop=find_chapter(route_index)
	world_zoom=1.0
	world_at=world_pin(world_stop)
	queue_redraw()

func browse_world() -> void:
	directory()
	directory_page=floori(world_stop/4.0)

func enter_place(id: int) -> void:
	if dive_to>=0:
		return
	world_stop=id
	var target := playable_in(chapters[id])
	queue_redraw()
	if target<0:
		return
	if not travel_motion:
		travel(target)
		return
	dive_to=target
	dive_time=0
	dive_scale=world_zoom
	dive_from=world_at
	velocity=Vector2.ZERO
	hits.clear()

func finish_dive() -> void:
	var target := dive_to
	dive_to=-1
	if target>=0:
		travel(target)

func advance_world(delta: float) -> void:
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

func world_route(scene: Rect2, first: int) -> void:
	var unit := scene.size/regional_chart(region(first)).get_size()
	for id in range(first,region_end(region(first))-1):
		var place: String=chapters[id].place
		var across := first>=TOUR_SIZE and CHANNELS.has(place)
		var path: Array=(CHANNELS if across else BENDS)[place]
		var start: Vector2=PINS[place]
		var distance := 0.0
		var active: bool=playable_in(chapters[id+1])>=0 and chapters[id].count==chapters[id].last-chapters[id].start+1
		var gap := 23.0 if active else 32.0
		for step in range(path.size()+1):
			var end: Vector2=path[step] if step<path.size() else PINS[chapters[id+1].place]
			var length := end.distance_to(start)
			while distance<length:
				var p := (scene.position+start.lerp(end,distance/length)*unit).round()
				var d := clampf(unit.x*11,4.0,9)
				draw_circle(p,d*.5+1.5,Color("583239") if active else Color("173443bb"))
				draw_circle(p,d*.5,GOLD[0] if active else Color("fff4cc"))
				distance+=gap
			distance-=length
			start=end

func world_marker(center: Vector2, id: int, field: Rect2, extent: Vector2, companion: int) -> void:
	var area := chapters[id]
	var locked := playable_in(area)<0
	var here := id==world_stop
	var done: bool=area.count==area.last-area.start+1
	var d := 46 if here else (35 if done else 32)
	var pos := center.round()
	var state := "here" if here else ("done" if done else "later")
	mounted(Marker.button(state),pos,d)
	if locked:
		glyph("lock",pos-Vector2(0,1),1.45,PLUM)
	elif done:
		glyph("check",pos-Vector2(0,2),1.55,PLUM if here else WHITE)
	else:
		paw(pos-Vector2(0,1),20,PLUM)
	if id==companion:
		var saved := outfit
		outfit=book.outfit_for(area.place)
		var span := clampf((pos.y-field.position.y-17)*1.02,33,68)
		if pos.y-field.position.y<44:
			sitting(pos+Vector2(0,35),span,idle_pose())
		else:
			sitting(pos-Vector2(0,17+span*.445),span,idle_pose())
		outfit=saved
	# Both the landmark and its pin open the place.
	var target := (extent*Vector2(.22,.16)).clamp(Vector2(43,43),Vector2(156,140))
	var hit := centered(pos-Vector2(0,target.y*.5-22),target)
	touch(hit.intersection(field),"place%d"%id,enter_place.bind(id),field)

func world_footer() -> void:
	var c := chapters[world_stop]
	var target := playable_in(c)
	var locked := target<0
	var label := Places.name_of(c.place)
	var sub := "Walks %d–%d   •   %d/%d" % [c.start+1,c.last+1,c.count,c.last-c.start+1]
	if locked:
		sub="Locked · Finish walk %d"%c.start
	var p := Vector2(216,size.y-46)
	if spread():
		var photo := Rect2(16,17,400,size.y-139)
		plaque(photo)
		Places.backdrop(self,photo.grow(-6),c.place,.24)
		note_sign(TOURS[world_stop/TOUR_SIZE],Vector2(216,64),304,34)
		var d := minf(photo.size.y*.51,188)
		sitting(Vector2(216,photo.end.y-d*.55-8),d,idle_pose())
	var icon := centered(p-Vector2(168,0),Vector2(60,60))
	button(icon,"","locate",find_turing,CREAM)
	sitting(icon.get_center(),55,0)
	var card := centered(p+Vector2(38,0),Vector2(325,66))
	plaque(card,CREAM if locked else GOLD)
	lettering(label,p+Vector2(14,-13),32,258,PLUM)
	small(sub,230,p.y+12,17,251,PLUM)
	glyph("lock" if locked else "play",p+Vector2(171,0),2,PLUM)
	if not locked:
		touch(card,"explore",enter_place.bind(world_stop))

func region_tab(center: Vector2, width: float, mexico: bool) -> void:
	var active := region(world_stop)==mexico
	var first := region_start(mexico)
	var last := region_end(mexico)-1
	var tab := centered(center,Vector2(width,57))
	var label := "México" if mexico else "Washington"
	var id := "mexico" if mexico else "washington"
	plaque(tab,GOLD if active else JADE,1 if held_id==id else 3)
	lettering(label,center-Vector2(0,11),29,width-10,PLUM if active else WHITE)
	small("%d – %d"%[chapters[first].start+1,chapters[last].last+1],center.x,center.y+12,16,width-9,PLUM if active else MINT)
	touch(tab,id,switch_region.bind(mexico))

func world_view() -> void:
	var pane := map_area()
	var field := world_field()
	keep_world_in_view()
	var extent := world_size()
	var scene := Rect2((field.get_center()-world_at*extent).round(),extent.round())
	box(view_rect(),SEA)
	# Wide displays leave room for the gold edge of the chart.
	if extent.x<field.size.x-2 or extent.y<field.size.y-2:
		for y in range(int(field.position.y)+11,int(field.end.y),31):
			for x in range(int(field.position.x)+(y%3)*25,int(field.end.x),79):
				if not scene.grow(20).has_point(Vector2(x,y)):
					box(Rect2(x,y,11,2),Color("1a7183"))
					box(Rect2(x+11,y-2,8,2),Color("1a7183"))
		box(scene.grow(7),NIGHT)
		box(scene.grow(5),GOLD[0])
		box(scene.grow(2),NIGHT)
	var mexico := region(world_stop)
	draw_texture_rect(regional_chart(mexico),scene,false)
	var first := region_start(mexico)
	if ambient_motion:
		var sparkles := MX_GLINTS if mexico else WA_GLINTS
		for i in sparkles.size():
			var t := fposmod(clock*.4+i*.35,1)
			if t<.21:
				var point: Vector2=sparkles[i]/regional_chart(mexico).get_size()
				glint(scene.position+scene.size*point,5*sin(PI*t/.21),WHITE)
	world_route(scene,first)
	var companion := world_stop if playable_in(chapters[world_stop])>=0 else find_chapter(route_index)
	for id in range(first,region_end(mexico)):
		var p := scene.position+world_pin(id)*scene.size
		if field.grow(-22).has_point(p):
			world_marker(p,id,field,scene.size,companion)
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
	# Carry the illustrated sky through the camera inset above the tabs.
	var sky := bar if spread() else view_rect()
	var drift := sin(clock*.20)*8 if ambient_motion else 0.0
	var bank := Vector2(sky.size.x*1.14,maxf(sky.size.x*.48,bar.end.y-sky.position.y+40))
	draw_texture_rect(CLOUDS,Rect2(Vector2(sky.get_center().x+drift-bank.x*.5,bar.end.y+18-bank.y).round(),bank),false)
	var center := bar.get_center()
	var dx := minf(pane.size.x*.5-35,184)
	button(centered(center-Vector2(dx,0),Vector2.ONE*50),"","home",goto.bind("title"),CREAM,"back")
	button(centered(center+Vector2(dx,0),Vector2.ONE*50),"","show",browse_world,CREAM,"map")
	var tab_width := dx-41
	var offset := Vector2(tab_width*.5+5,0)
	region_tab(center-offset,tab_width,false)
	region_tab(center+offset,tab_width,true)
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
	world_footer()
	if dive_to>=0:
		hits.clear()
		touch(view_rect(),"land",finish_dive)
		box(view_rect(),Color(1,.99,.91,smoothstep(.55,1,dive_time)*.85))
