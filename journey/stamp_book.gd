extends "res://journey/atlas.gd"
## Fixed controls sit above the landscape, independent of its zoom.
const DOWN := ["##       ##","###     ###"," ###   ### ","  ### ###  ","   #####   ","    ###    ","     #     "]
const LEATHER := [Color("87402d"),Color("d5884d"),Color("49262c")]

func map_header(p: Vector2, width: float, place: String, choose: Callable) -> void:
	var span := minf(420,width-12)
	var r := centered(p,Vector2(span-124,66))
	trail_sign(r,false)
	var detour := route_index!=focus_index
	lettering(Places.name_of(place),p-Vector2(0,10 if detour else 0),33 if detour else 39,r.size.x-24)
	if detour:
		lettering("Back to walk %d"%(route_index+1),p+Vector2(0,14),22,r.size.x-28,YELLOW)
		touch(r,"route",travel.bind(route_index))
	var dx := span*.5-28
	button(centered(p-Vector2(dx,0),Vector2(50,50)),"","home",goto.bind("title"),CREAM,"back")
	button(centered(p+Vector2(dx,0),Vector2(50,50)),"","show",choose,CREAM,"map")

func wooden_sign(r: Rect2, label: String, current: bool, done: bool, locked: bool, id: String, action: Callable) -> void:
	var face := r
	if held_id==id:
		face.position.y+=3
	var p := face.get_center()
	for side in [-1,1]:
		var leg := centered(p+Vector2(side*(r.size.x*.5-16),25),Vector2(10,20))
		box(leg,NIGHT)
		box(leg.grow(-2),Color("90482e"))
		box(Rect2(leg.position+Vector2(2,2),Vector2(3,15)),Color("dda868"))
	cut(face.grow(2),Color("341e27"),8)
	cut(face,Color("ffc443") if current else Color("bf743b"),8)
	cut(face.grow(-2),Color("ffe68e") if current else Color("f8b260"),6)
	cut(face.grow(-4),Color("683430"),5)
	cut(face.grow(-6),Color("723e2a"),4)
	for n in 4:
		var a := face.position+Vector2(9,10+n*9)
		box(Rect2(a,Vector2((r.size.x-18)*(.28+n*.11),2)),Color("914d2e"))
		box(Rect2(face.end-Vector2(30,10+n*7),Vector2(20,2)),Color("593328"))
	lettering(label,p,27,r.size.x-17,PARCHMENT if locked else WHITE,2,TITLE,PLUM)
	if locked:
		var badge := face.position+Vector2(r.size.x-7,2)
		cut(centered(badge,Vector2(30,30)),NIGHT,7)
		cut(centered(badge,Vector2(26,26)),PARCHMENT,6)
		glyph("lock",badge,1.5,PLUM)
	if current:
		var tail := face.position+Vector2(7,-9)
		cut(Rect2(tail,Vector2(17,9)),NIGHT,3)
		box(Rect2(tail+Vector2(2,2),Vector2(13,14)),CORAL)
		for i in 5:
			for side in [-1,1]:
				box(Rect2(tail+Vector2(8+side*(3+i*.5),14+i),Vector2(3,1)),CORAL)
	if done:
		var check := face.position+Vector2(r.size.x-5,3)
		cut(centered(check,Vector2(26,26)),NIGHT,7)
		cut(centered(check,Vector2(22,22)),EMERALD,5)
		glyph("check",check,1.3,WHITE)
	touch(r,id,action,extra_pane if spread() else safe_page)

func map_footer(play: Callable, locate: Callable) -> void:
	var base := size.y-93
	var sheet := Rect2(Vector2.ZERO,size) if spread() else view_rect()
	plaque(Rect2(sheet.position.x-7,base,sheet.size.x+14,sheet.end.y-base+12),LEATHER)
	for i in range(int(sheet.position.x)+8,int(sheet.end.x),11):
		box(Rect2(i,base+7,6,2),Color("ffc06d"))
	var p := Vector2(216,base+47)
	var label := ("Replay " if focus_index in complete else "Play walk ")+str(focus_index+1)
	button(centered(p+Vector2(39,0),Vector2(320,60)),label,"playpin",play,GOLD,"play",37)
	var icon := p-Vector2(169,0)
	button(centered(icon,Vector2(60,60)),"","locate",locate,CREAM)
	sitting(icon+Vector2(0,1 if held_id=="locate" else -2),55,0)

func book_height() -> float:
	return clampf(size.y*.46,306,409)

func journal_paper(r: Rect2) -> void:
	plaque(r,LEATHER,5)
	for i in range(14,int(r.size.y)-9,10):
		for x in [r.position.x+7,r.end.x-9]:
			box(Rect2(x,r.position.y+i,2,6),Color("f5bc73"))
	var sheet := r.grow(-12)
	cut(sheet,Color("633333"),10)
	cut(sheet.grow(-2),Color("f2bd77"),8)
	for n in 2:
		var page := sheet.grow(-4)
		page.position.y-=n*3
		cut(page,Color("bd7c55"),8)
		cut(page.grow(-2),PARCHMENT,6)
	box(Rect2(sheet.position+Vector2(10,4),Vector2(sheet.size.x-20,3)),Color("fffef1"))
	var tag := Vector2(sheet.position.x+24,sheet.end.y-7)
	box(Rect2(tag,Vector2(19,20)),Color("98283c"))
	box(Rect2(tag+Vector2(2,0),Vector2(14,19)),CORAL)
	for i in 8:
		box(Rect2(tag+Vector2(0,18+i),Vector2(9-i,1)),CORAL)
		box(Rect2(tag+Vector2(9+i,18+i),Vector2(10-i,1)),CORAL)

func walk_stamp(r: Rect2, index: int, preview: Callable, ready_to_tap: bool) -> void:
	var locked := not walk_unlocked(index)
	var current := focus_index==index
	var won := index in complete
	var id := "level%d"%index
	var face := r
	if held_id==id:
		face.position.y+=2
	var paper := Color("ffcf52") if current else (Color("e4f3d6") if won else Color("fffcef"))
	var edge := Color("af592d") if current else (EMERALD if won else Color("b78661"))
	if locked:
		paper=Color("e8deca")
		edge=Color("bb9e7d")
	cut(face.grow(1),edge,5)
	cut(face.grow(-1),paper,4)
	# Register both sides of the perforation on the same grid as the page.
	for u in range(6,int(r.size.x)-3,10):
		for y in [face.position.y,face.end.y]:
			box(Rect2(face.position.x+u-1,y-3,6,6),edge)
			box(Rect2(face.position.x+u,y-2,4,4),PARCHMENT)
	for v in range(7,int(r.size.y)-4,10):
		for x in [face.position.x,face.end.x]:
			box(Rect2(x-3,face.position.y+v-1,6,6),edge)
			box(Rect2(x-2,face.position.y+v,4,4),PARCHMENT)
	draw_rect(face.grow(-6),Color(edge,.45),false,1.5)
	var mid := face.get_center()
	if locked:
		var ink := Color("70594c")
		glyph("lock",mid-Vector2(face.size.x*.26,0),1.5,ink)
		lettering(str(index+1),mid+Vector2(11,0),mini(34,int(r.size.y*.62)),r.size.x-36,ink)
		return
	lettering(str(index+1),mid-Vector2(3 if won else 0,2 if won else 0),mini(45,int(r.size.y*.76)),r.size.x-22,DEEP if won and not current else PLUM)
	if won:
		paw(face.end-Vector2(16,14),18,EMERALD)
	if current:
		for i in 18:
			var corner := face.position+Vector2(face.size.x-17+i,i)
			box(Rect2(corner-Vector2(3,0),Vector2(9,2)),Color("9e3430"))
			box(Rect2(corner-Vector2(1,0),Vector2(6,2)),CORAL)
	if ready_to_tap:
		touch(r,id,preview.bind(index))

func stamp_page(site: Dictionary, slide: float, preview: Callable, dismiss: Callable) -> void:
	var height := minf(462,size.y-109) if spread() else book_height()
	var r := Rect2(8,size.y-100-height*slide,416,height-6)
	if spread() and r.position.y>106:
		var photo := Rect2(22,18,388,r.position.y-40)
		plaque(photo,CREAM)
		Places.backdrop(self,photo.grow(-5),chapters[chapter].place,.18)
		var tape := centered(photo.position+Vector2(62,1),Vector2(77,17))
		box(tape,Color("ffdc8fdc"))
		for j in 8:
			box(Rect2(tape.position+Vector2(3+9*j,0),Vector2(4,17)),Color("c57d5044"))
	journal_paper(r)
	var center := r.position+Vector2(208,39)
	if not spread():
		cut(centered(center-Vector2(0,21),Vector2(46,5)),Color("c48d60"),2)
		if slide==1:
			button(centered(center+Vector2(158,11),Vector2(45,45)),"","fold_page",dismiss,CREAM)
			stamp(DOWN,center+Vector2(158,11),2,PLUM)
	# A flower pressed into the page picks up the palette of this place.
	var flower := center-Vector2(157,-5)
	var ink := Color("de8352")
	var place: String=chapters[chapter].place
	if place in ["snow","orcas","kirkland","bainbridge","alki"]:
		ink=Color("599bac")
	elif place in ["coyoacan","san_angel","museo","ajusco"]:
		ink=Color("a569b4")
	for k in 11:
		box(Rect2(flower+Vector2(-8+k,19-k*2),Vector2(3,4)),Color("6c9352"))
	for side in [-1,1]:
		for k in 5:
			cut(centered(flower+Vector2(side*(k*2+2)-6,13-k*1.6),Vector2(6,5)),Color("49835b"),2)
	for k in 6:
		var petal := flower+Vector2.from_angle(k*PI/3)*8
		cut(centered(petal,Vector2(10,10)),ink,3)
	cut(centered(flower,Vector2(10,10)),Color("ffce4a"),3)
	lettering(site.name,center,36,265,DEEP)
	var count: int=site.last-site.start+1
	var cols := 3 if count<=9 else 4
	var rows := ceili(float(count)/cols)
	var span := minf(99,(r.size.y-119)/rows)
	var step := 352.0/cols
	var first := r.position.y+88+span*.5+maxf(0,(r.size.y-119-span*rows)*.5)
	var stamps := 0
	for index in range(site.start,site.last+1):
		if index in complete:
			stamps+=1
		var k: int=index-site.start
		var row := floori(float(k)/cols)
		var n := mini(cols,count-row*cols)
		var p := Vector2(216+(k%cols-(n-1)*.5)*step,first+row*span)
		walk_stamp(centered(p.round(),Vector2(step-13,span-11).floor()),index,preview,slide==1)
	var text := "%s    •    %d/%d"%[book.levels[focus_index].title,stamps,count]
	small(text,216,center.y+28,17,276,MUTED)
