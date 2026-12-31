extends "res://journey/atlas.gd"

## The route is local to the current stretch of the journey. Browsing moves
## the camera and the little dog, never the Continue point or level saves.
const Art := preload("res://journey/waymark.gd")
const FlightCloud := preload("res://journey/flight.gd")
const STEP := 108.0
const BENDS := [
	[-93,24,133,15,-116,-6,116,-4],
	[96,-19,-130,-12,113,8,-119,-3],
	[-5,119,11,-112,0,129,11,-126]
]
const MAP_ICONS := {
	"number":["   ##  ##  ","   ##  ##  ","###########","###########","  ##  ##   ","  ##  ##   ","###########","###########"," ##  ##    "," ##  ##    "],
	"pin":["   #####   ","  #rrrrr#  "," #rrWWrrr# "," #rW##Wrr# "," #rW##Wrr# "," #rrWWrrr# ","  #rrrrR#  ","   #rrR#   ","    #R#    ","     #     "],
	"cabin":["    #      ","   ###  ## ","  ##r## ## "," ##rrr#### ","##rrrrr### ","###########"," #YYYYYYY# "," #YY###YY# "," #YY# #YY# "," ######### "]
}
var travel_from := ""
var travel_sign := 1
var dog_index := -1
var hop_from := -1
var hop_clock := 1.0
var snap_wait := 0.0

func goto(view: String) -> void:
	super.goto(view)
	travel_from=""
	if screen=="map":
		dog_index=nearest_stop()
		hop_from=dog_index
		hop_clock=1.0
		snap_wait=0

func arrive(index: int, play: bool) -> void:
	var previous := chapter
	var slide := not play and screen=="map" and travel_motion and ambient_motion
	super.arrive(index,play)
	if slide and chapter!=previous:
		travel_from=chapters[previous].place
		travel_sign=signi(chapter-previous)

func nearest_stop() -> int:
	var c := chapters[chapter]
	return clampi(roundi(focus_index),c.start,c.last)

func track_area() -> Rect2:
	# Keep the skyline open at the top, and a clear gap above the dock.
	var top := 12.0 if spread() else roundf(size.y*0.225)
	return Rect2(0,top,432,size.y-top-(12 if spread() else 187))

func stride() -> float:
	return STEP*zoom

func pin(index: float) -> Vector2:
	var c := chapters[chapter]
	var local := index-float(c.start)
	var shape: Array=BENDS[chapter%BENDS.size()]
	var a := floori(local)
	var t := local-a
	var x := cubic_interpolate(shape[posmod(a,shape.size())],shape[posmod(a+1,shape.size())],
		shape[posmod(a-1,shape.size())],shape[posmod(a+2,shape.size())],t)
	var area := track_area()
	var y := area.get_center().y+26
	# Give a new trail room to stretch out in front of Turing. Ease the
	# framing back toward the previous stops at the far end of a chapter.
	var approach := 1.0-smoothstep(0,2,focus_index-c.start)
	var end := 1.0-smoothstep(0,2,c.last-focus_index)
	var drift := maxf(0,minf(y-area.position.y-115,area.end.y-y-68))
	y+=drift*(approach-end)
	return Vector2(216+x*clampf(zoom,0.91,1.05),y+(focus_index-index)*stride()).round()

func move_map(dy: float) -> void:
	var c := chapters[chapter]
	focus_index=clampf(focus_index+dy/stride(),c.start,c.last)
	snap_wait=0.10
	queue_redraw()

func magnify(factor: float, anchor_y: float) -> void:
	var old := zoom
	var origin := pin(focus_index).y
	zoom=clampf(zoom*factor,0.72,1.55)
	move_map((anchor_y-origin)*(1-zoom/old))

func advance_trail(delta: float, captured: bool) -> void:
	snap_wait=maxf(0,snap_wait-delta)
	if not captured and absf(velocity)>2:
		var before := focus_index
		move_map(delta*velocity)
		velocity=velocity*exp(-7.8*delta) if before!=focus_index else 0.0
		if absf(velocity)<92:
			velocity=0
			snap_wait=0
	if not captured and snap_wait<=0 and absf(velocity)<=2 and focus_index!=roundf(focus_index):
		var target := roundf(focus_index)
		focus_index=lerpf(focus_index,target,1.0-exp(-delta*20))
		if absf(focus_index-target)<0.006:
			focus_index=target
		queue_redraw()
	var nearest := nearest_stop()
	if not ambient_motion:
		dog_index=nearest
		hop_clock=1.0
		return
	if nearest!=dog_index and (hop_clock>=0.27 or absi(nearest-dog_index)>1):
		hop_from=dog_index
		dog_index=nearest
		hop_clock=0 if absi(dog_index-hop_from)==1 else 1.0
		queue_redraw()
	if hop_clock<0.46:
		hop_clock+=delta
		queue_redraw()
	if not travel_from.is_empty():
		queue_redraw()
		if age>=0.42:
			travel_from=""

func region_label(place: String) -> String:
	if place=="marquesa":
		return "Estado de México"
	return "Mexico City" if place in Catalog.MEXICO else "Washington"

# Use the whole painting. The camera reveals more of the skyline as the
# player climbs, while the nearby path scrolls at finger speed.
func vista(place: String, frame: Rect2, progress: float) -> void:
	var extra := frame.size.y*0.125
	var x := roundf(14*sin(progress*PI*2))
	var photo := Rect2(frame.position-Vector2(18+x,roundf(extra*(1.0-progress))),frame.size+Vector2(36,extra))
	Places.backdrop(self,photo,place,lerpf(0.41,0.055,progress))

func trail_backdrop(place: String) -> void:
	var c := chapters[chapter]
	var part: float=(focus_index-c.start)/maxf(1,c.last-c.start)
	var frame := view_rect()
	if spread():
		frame=Rect2(Vector2(0,view_rect().position.y),Vector2(view_rect().end.x,view_rect().size.y))
		if extra_pane.end.x>=0:
			frame=Rect2(Vector2(view_rect().position.x,0),Vector2(view_rect().size.x,view_rect().end.y))
	var slide := 0.0
	if not travel_from.is_empty() and age<0.42 and travel_motion and ambient_motion:
		slide=1.0-smoothstep(0,0.42,age)
		vista(travel_from,frame,0.5)
		frame.position.x+=travel_sign*roundf((frame.size.x+36)*slide)
	vista(place,frame,part)
	if slide>0:
		var edge := frame.position.x-18 if travel_sign>0 else frame.end.x+18
		for i in 13:
			var center := Vector2(edge+26*sin(i*9+slide*3),view_rect().position.y+i*view_rect().size.y/12)
			draw_texture_rect(FlightCloud.part("cloud"),centered(center,Vector2(164,87)),false,Color(1,1,1,0.93))
	if not spread():
		# A quiet foreground tint keeps the raised wooden route legible.
		var r := view_rect()
		var top := r.position.y+r.size.y*0.22
		var quad := PackedVector2Array([Vector2(r.position.x,top),Vector2(r.end.x,top),r.end,Vector2(r.position.x,r.end.y)])
		var deep := Color("132d3d59")
		var clear := Color(deep,0.0)
		draw_polygon(quad,PackedColorArray([clear,clear,deep,deep]))
	weather(place)

func weather(place: String) -> void:
	if not ambient_motion:
		return
	if place=="snow":
		flecks(true)
		return
	var t := clock
	if place in ["san_angel","coyoacan","redmond","orchard","xochimilco","park"]:
		for i in 12:
			var y := fposmod(i*141+t*(33+i%4*5),size.y+20)-10
			var x := fposmod(i*89+46*sin(t*0.86+i*3)+t*13,476)-22
			var c := Color("f6c3ff") if place in ["coyoacan","san_angel"] else Color("fff0bc")
			var p := Vector2(x,y).round()
			box(Rect2(p,Vector2(6,3)),c)
			box(Rect2(p+Vector2(2,2*signf(sin(i+t*5))),Vector2(3,3)),WHITE)
	if place in ["park","orchard","marquesa","ajusco","redmond","san_angel","coyoacan","home"]:
		var f := fposmod(t/9,1.0)
		var p := Vector2(25+f*105+18*sin(20*f),size.y*0.65-f*size.y*0.45+10*cos(f*29))
		if place=="home":
			for i in 9:
				var phase := fposmod(t*0.135+i*0.71,1)
				var pt := Vector2(90+sin(i*3.2+t*0.4)*91,phase*size.y*0.6+100)
				box(centered(pt.round(),Vector2.ONE*3),Color(WHITE,0.66*sin(phase*PI)))
		else:
			draw_texture_rect(Art.butterfly(int(t*10)%4,place=="marquesa" or place=="redmond"),centered(p.round(),Vector2(28,23)),false,Color(1,1,1,minf(1,5*sin(f*PI))))
	if place in ["alki","kirkland","bainbridge","orcas","xochimilco","seattle","museo"]:
		for i in 11:
			var p := Vector2(fposmod(i*124.7+t*3,407)+12,size.y*(0.33+fposmod(i*0.216,0.24)))
			var d := maxf(0,sin(t*2.8+i*5.3))
			glint(p,5*d,Color("e7fff7"))
		if place not in ["xochimilco","museo"]:
			for i in 3:
				var x := fposmod(t*37+33*i+90,580)-76
				var y := (size.y*0.18 if not spread() else 42.0)+7*sin(t+i)+i*10
				var wings := roundf(4*sin(t*4+i*0.4))
				for side in [-1,1]:
					for j in 4:
						var p := Vector2(x+side*j*3,y-j*wings/3.0).round()
						box(Rect2(p,Vector2(4,3)),Color("383650"))
						box(Rect2(p,Vector2(4,1)),WHITE)

# A chain of small stepping stones leaves the horizon open. Its last
# few footprints disappear into the distance as the camera passes.
func road(place: String, start: int, end: int, area: Rect2) -> void:
	var water := place in Art.WATER
	var snow := place=="snow"
	var ink := Color("562e31") if not water and not snow else Color("18405b")
	var edge := Color("cf8345") if not water and not snow else Color("279caa")
	var face := Color("fff1b9")
	if water:
		face=Color("84f5db")
	elif snow:
		face=Color("e5fdff")
	elif place in Art.STREET:
		face=Color("ffe2a4")
	for i in range(start,end):
		var finished := i in complete and i+1 in complete
		var hops := 8 if zoom<=1.06 else 10
		for j in range(1,hops):
			var at := i+float(j)/hops
			var p := pin(at)
			if p.y<area.position.y-47 or p.y>area.end.y+24:
				continue
			var scale_by := 1.0 if spread() else smoothstep(area.position.y-47,area.position.y+44,p.y)
			var k := (1.0+0.12*sin(j+2*i))*scale_by*clampf(zoom,0.88,1.14)
			if k<0.2:
				continue
			var r := roundf((7.0 if j*2!=hops else 10.0)*k)
			var block := centered(p,Vector2(2*r,1.7*r))
			cut(Rect2(block.position+Vector2(0,2),block.size).grow(2),ink,4)
			cut(Rect2(block.position+Vector2(0,1),block.size).grow(1),edge,4)
			cut(block,Color("92ebbf") if finished else face,4)
			if j*2==hops and r>6:
				var v := pin(at+0.06)-pin(at-0.06)
				draw_set_transform(p,v.angle()+PI/2,Vector2.ONE*r*0.13)
				paw(Vector2.ZERO,10,Color("136458") if finished or water or snow else Color("9f5735"))
				draw_set_transform(Vector2.ZERO)

func draw_stop(place: String, index: int, point: Vector2, current: bool, radius: float) -> void:
	var won := index in complete
	var id := "level%d"%index
	var face := point+Vector2(0,3 if held_id==id else 0)
	var unit := radius/18.0
	var span := Vector2(53,41)*unit
	shadow(point+Vector2(0,17*unit),25*unit,0.32)
	draw_texture_rect(Art.pin(place,current,won),centered(face+Vector2(0,3*unit),span),false)
	var ink := WHITE if won and not current else PLUM
	lettering(str(index+1),face-Vector2(0,1),roundi(20*unit),30*unit,ink)
	if won:
		var check := face+Vector2(14,10)*unit
		draw_circle(check,8.1*unit,NIGHT)
		draw_circle(check,6.9*unit,EMERALD)
		glyph("check",check,unit*0.75,WHITE)
	if current:
		for side in [-1,1]:
			var glow := sin(clock*4.4+side)*2.6 if ambient_motion else 0.0
			glint(face+Vector2(side*22,-10)*unit,6.5+glow,YELLOW)
	touch(centered(point,Vector2(2.18,1.83)*radius),id,level_chosen.emit.bind(index))

func travel_dog(place: String, nearest: int, radius: float) -> void:
	var saved := outfit
	outfit=book.favorite if book.favorite!="auto" else (place if place in book.unlocked else "home")
	var d := clampf(radius*2.5,69,97)
	var rest := Vector2(0,-radius*0.58-d*0.445)
	var here := pin(nearest)+rest
	if ambient_motion and dog_index==nearest and hop_clock<0.46 and dog_index!=hop_from:
		var before := pin(hop_from)+rest
		if hop_clock<0.29:
			board_hop(before,here,d,hop_clock/0.29,false)
		else:
			var delta := here-before
			on_ground(here,d,Vector2i(signi(int(delta.x)),signi(int(delta.y))),0.15+hop_clock-0.29)
	elif ambient_motion and entering and age<0.36:
		# A short bound onto the first preview. No input is gated on landing.
		var dir := -1 if here.x>216 else 1
		board_hop(here+Vector2(73*dir,30),here,d,age/0.36,false)
	else:
		sitting(here,d,idle_pose())
	outfit=saved
	touch(centered(here-Vector2(0,8),Vector2(0.74,0.66)*d),"pup",level_chosen.emit.bind(nearest))

func trail_view() -> void:
	var c := chapters[chapter]
	var nearest := nearest_stop()
	var area := track_area()
	var radius := clampf(zoom*34,28,39)
	var start := maxi(c.start,floori(focus_index-11))
	var end := mini(c.last,ceili(focus_index+11))
	trail_backdrop(c.place)
	road(c.place,start,end,area)
	for index in range(end,start-1,-1):
		var point := pin(index)
		if index!=nearest and (point.y<area.position.y+(radius if spread() else 9) or point.y>area.end.y-radius+8):
			continue
		var r := radius
		if not spread() and index!=nearest:
			r*=lerpf(0.78,1,smoothstep(area.position.y,area.get_center().y,point.y))
		draw_stop(c.place,index,point,index==nearest,r)
	travel_dog(c.place,nearest,radius)
	trail_controls(nearest)

func location_sign(c: Dictionary, mid: Vector2, width: float) -> void:
	var frame := centered(mid,Vector2(width-123,84))
	var y := mid.y-roundf((1.0-settle(0.19))*14)
	trail_sign(centered(Vector2(mid.x,y),frame.size),false)
	var span := frame.size.x-25
	lettering(Places.name_of(c.place),Vector2(mid.x,y-14),37,span,WHITE)
	var label := "%s   •   %d/%d"%[region_label(c.place),c.count,c.last-c.start+1]
	small(label,mid.x,y+16,17,span,YELLOW)
	touch(frame,"where",directory)
	var dx := width*0.5-26
	if chapter>0:
		square(mid.x-dx,mid.y,"prev",neighbor.bind(-1))
	if chapter+1<chapters.size():
		square(mid.x+dx,mid.y,"next",neighbor.bind(1))

func journey_ticket(nearest: int, rect: Rect2) -> void:
	var tall := rect.size.y>116
	plaque(rect,CREAM,3)
	var w := rect.size.x
	var cy := rect.get_center().y
	var cx := rect.get_center().x
	var split := rect.end.x-141
	var title_center := cx if tall else (rect.position.x+split)*0.5
	var title_width := w-26 if tall else split-rect.position.x-19
	var text_y := cy-39 if tall else cy
	var heading := "Walk %d"%(nearest+1)
	if nearest in complete:
		heading+="   •   Done"
	lettering(heading,Vector2(title_center,text_y-17),28,title_width,EMERALD)
	lettering(book.levels[nearest].title,Vector2(title_center,text_y+13),36,title_width,PLUM)
	if not tall:
		for y in range(int(cy)-30,int(cy)+34,10):
			box(Rect2(split,y,2,6),SEAM)
	var pos := Vector2(cx,cy+32) if tall else Vector2(split+70,cy-2)
	var action := "Replay" if nearest in complete else "Play"
	button(centered(pos,Vector2(w-38 if tall else 118,56)),action,"playpin",level_chosen.emit.bind(nearest),GOLD,"play",33)

func navigation_dock(rect: Rect2) -> void:
	var return_pin := route_index!=selected
	var trail := ["My trail","locate","pin",arrive.bind(selected,false)]
	if return_pin:
		trail=["Walk %d"%(route_index+1),"route","pin",travel.bind(route_index)]
	var tabs := [
		["Home","home","cabin",view_requested.emit.bind("title")],
		["Places","show","map",directory],
		trail,
		["Go to walk","jump","number",open_jump]
	]
	plaque(rect,JADE,3)
	var start := rect.position.x+7
	var step := (rect.size.x-14)/4.0
	for i in 4:
		var tab: Array=tabs[i]
		var r := Rect2(start+i*step,rect.position.y+4,step,rect.size.y-8)
		if i>0:
			box(Rect2(r.position.x-1,r.position.y+8,2,r.size.y-16),Color("408574"))
		var pressed: bool=held_id==tab[1]
		if pressed:
			cut(r.grow(-2),DEEP,5)
		var center := r.get_center()+Vector2(0,2 if pressed else 0)
		var symbol := center-Vector2(0,13)
		if MAP_ICONS.has(tab[2]):
			stamp(MAP_ICONS[tab[2]],symbol,2.15,YELLOW if i==3 else NIGHT)
		else:
			glyph(tab[2],symbol,2.05,NIGHT)
		lettering(tab[0],center+Vector2(0,15),25,step-6,WHITE)
		touch(r,tab[1],tab[3])

func trail_controls(nearest: int) -> void:
	var c := chapters[chapter]
	if not spread():
		if nearest==c.last and chapter+1<chapters.size() and pin(nearest).y>287:
			var tag := centered(Vector2(216,138),Vector2(299,51))
			button(tag,Places.name_of(chapters[chapter+1].place),"nextstop",neighbor.bind(1),JADE,"next",28)
		location_sign(c,Vector2(216,56),406)
		journey_ticket(nearest,Rect2(16,size.y-181,400,86))
		navigation_dock(Rect2(16,size.y-85,400,70))
		return
	var panel := extra_pane
	var cx := panel.get_center().x
	var width := minf(398,panel.size.x-20)
	var h := minf(876,panel.size.y-22)
	var top := panel.get_center().y-h*0.5
	var base := top+h
	var tall := h>540
	var ticket_h := 155.0 if tall else 84.0
	box(panel,SPRUCE)
	var picture := Rect2(cx-width*0.5,top+111,width,h-ticket_h-209)
	if picture.size.y>=65:
		destination_card(picture)
	location_sign(c,Vector2(cx,top+43),width)
	journey_ticket(nearest,Rect2(cx-width*0.5,base-ticket_h-81,width,ticket_h))
	navigation_dock(Rect2(cx-width*0.5,base-70,width,70))

# A second panel is a window onto the next destination, never a second
# copy of the route. A chapter can be visited without clearing the first.
func destination_card(r: Rect2) -> void:
	var next := chapter+1<chapters.size()
	var target := chapter+1 if next else 0
	var place: String=chapters[target].place
	var caption := "Next stop" if next else "Back home"
	var face := r
	face.position.y+=3 if held_id=="nextstop" else 0
	var short := face.size.y<156
	var photo := face.grow(-7)
	box(Rect2(face.position+Vector2(0,5),face.size),Color("0b2528"))
	box(face,PARCHMENT)
	if short:
		photo.size.x=face.size.x*0.29
	else:
		photo.size.y-=67
	Places.backdrop(self,photo,place,0.18)
	var tabs := face.get_center()
	var available := face.size.x-78
	if short:
		tabs.x=photo.end.x+(face.end.x-photo.end.x-28)/2
		available=face.end.x-photo.end.x-41
	else:
		tabs.y=face.end.y-38
		draw_set_transform(Vector2(photo.position.x+44,photo.position.y-6),-0.10)
		box(Rect2(-31,-9,62,18),Color("ffdc8fde"))
		for x in range(-27,31,8):
			box(Rect2(x,-8,3,16),Color("92553245"))
		draw_set_transform(Vector2.ZERO)
	small(caption,tabs.x,tabs.y-14,17,available,EMERALD)
	lettering(Places.name_of(place),tabs+Vector2(0,11),33,available,PLUM)
	glyph("next",Vector2(face.end.x-21,tabs.y),2,EMERALD)
	touch(r,"nextstop",travel.bind(first_unplayed(target)))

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
