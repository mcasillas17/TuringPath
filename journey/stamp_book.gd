class_name StampBookView
extends "res://journey/atlas.gd"
## Fixed controls sit above the landscape, independent of its zoom.
const DOWN := ["##       ##","###     ###"," ###   ### ","  ### ###  ","   #####   ","    ###    ","     #     "]
const LEATHER := [Color("87402d"),Color("d5884d"),Color("49262c")]

func map_header(p: Vector2, width: float, place: String, landmark: String, choose: Callable) -> void:
	var span := minf(420,width-12)
	var r := centered(p,Vector2(span-128,66))
	trail_sign(r,false)
	var detour := route_index!=focus_index
	lettering(Places.name_of(place),p-Vector2(0,12),31 if detour else 33,r.size.x-24)
	if detour:
		# Explicit warm pill affordance so players know "Back to walk N" is tappable.
		var pill := centered(p+Vector2(0,14),Vector2(minf(r.size.x-24,188),24))
		cut(pill,GOLD[2],6)
		cut(pill.grow(-1.5),GOLD[0],5)
		lettering("Back to walk %d"%(route_index+1),pill.get_center(),14,pill.size.x-10,PLUM,0,SANS_BOLD)
		touch(r,"route",travel.bind(route_index))
	else:
		lettering(landmark,p+Vector2(0,14),22,r.size.x-28,YELLOW)
	var dx := span*.5-28
	button(centered(p-Vector2(dx,0),Vector2(50,50)),"","home",goto.bind("world"),CREAM,"back")
	labeled_button(centered(p+Vector2(dx,0),Vector2(54,52)),"List","show",choose,"list",CREAM)

func map_footer(play: Callable, locate: Callable, stamps: Callable, opened: bool) -> void:
	var base := size.y-93
	var sheet := Rect2(Vector2.ZERO,size) if spread() else view_rect()
	plaque(Rect2(sheet.position.x-7,base,sheet.size.x+14,sheet.end.y-base+12),LEATHER)
	for i in range(int(sheet.position.x)+8,int(sheet.end.x),11):
		box(Rect2(i,base+7,6,2),Color("ffc06d"))
	var p := Vector2(216,base+47)
	var label := ("Replay " if focus_index in complete else "Play walk ")+str(focus_index+1)
	var show_book := not spread() and not opened
	var r := centered(p if show_book else p+Vector2(39,0),Vector2(245 if show_book else 320,62))
	plaque(r,GOLD,1 if held_id=="playpin" else 4)
	var center := r.get_center()
	lettering(label,center-Vector2(0,12),33,r.size.x-24,PLUM)
	small(book.levels[focus_index].title,center.x,center.y+14,16,r.size.x-18,PLUM)
	touch(r,"playpin",play)
	var icon := p-Vector2(169,0)
	button(centered(icon,Vector2(60,60)),"","locate",locate,CREAM)
	sitting(icon+Vector2(0,-4 if held_id=="locate" else -6),42,0)
	lettering("Find",icon+Vector2(0,20),12,52,PLUM,0,SANS_BOLD)
	if show_book:
		labeled_button(centered(p+Vector2(169,0),Vector2(60,60)),"Stamps","stamps",stamps,"stamps",CREAM)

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

static var _stamp_frames := {}

static func _stamp_frame(w: int, h: int, state: String) -> Texture2D:
	var key := [w,h,state]
	if _stamp_frames.has(key):
		return _stamp_frames[key]
	if _stamp_frames.size() >= 32:
		_stamp_frames.clear()
	var paper := Color("ffcf52") if state=="cur" else (Color("e4f3d6") if state=="won" else (Color("e8deca") if state=="lock" else Color("fffcef")))
	var edge := Color("af592d") if state=="cur" else (EMERALD if state=="won" else (Color("bb9e7d") if state=="lock" else Color("b78661")))
	var pad := 4
	var iw := w+pad*2
	var ih := h+pad*2
	var img := Image.create_empty(iw,ih,false,Image.FORMAT_RGBA8)
	img.fill_rect(Rect2i(pad-1,pad-1,w+2,h+2),edge)
	img.fill_rect(Rect2i(pad+1,pad+1,w-2,h-2),paper)
	for u in range(6,w-3,10):
		for y in [pad,pad+h]:
			img.fill_rect(Rect2i(pad+u-1,y-3,6,6),edge)
			img.fill_rect(Rect2i(pad+u,y-2,4,4),PARCHMENT)
	for v in range(7,h-4,10):
		for x in [pad,pad+w]:
			img.fill_rect(Rect2i(x-3,pad+v-1,6,6),edge)
			img.fill_rect(Rect2i(x-2,pad+v,4,4),PARCHMENT)
	var inner := Color(edge,0.45)
	img.fill_rect(Rect2i(pad+6,pad+6,w-12,2),inner)
	img.fill_rect(Rect2i(pad+6,pad+h-8,w-12,2),inner)
	img.fill_rect(Rect2i(pad+6,pad+6,2,h-12),inner)
	img.fill_rect(Rect2i(pad+w-8,pad+6,2,h-12),inner)
	if state=="cur":
		for i in 18:
			var cx := pad+w-17+i
			var cy := pad+i
			img.fill_rect(Rect2i(cx-3,cy,9,2),Color("9e3430"))
			img.fill_rect(Rect2i(cx-1,cy,6,2),CORAL)
	_stamp_frames[key] = ImageTexture.create_from_image(img)
	return _stamp_frames[key]

func walk_stamp(r: Rect2, index: int, preview: Callable, ready_to_tap: bool) -> void:
	var locked := not walk_unlocked(index)
	var current := focus_index==index
	var won := index in complete
	var id := "level%d"%index
	var face := r
	if held_id==id:
		face.position.y+=2
	var state := "lock" if locked else ("cur" if current else ("won" if won else "open"))
	var fw := maxi(16,int(face.size.x))
	var fh := maxi(16,int(face.size.y))
	draw_texture_rect(_stamp_frame(fw,fh,state),Rect2(face.position.round()-Vector2(4,4),Vector2(fw+8,fh+8)),false)
	var mid := face.get_center()
	if locked:
		var ink := Color("70594c")
		glyph("lock",mid-Vector2(face.size.x*.26,0),1.5,ink)
		lettering(str(index+1),mid+Vector2(11,0),mini(34,int(r.size.y*.62)),r.size.x-36,ink)
		return
	lettering(str(index+1),mid-Vector2(3 if won else 0,2 if won else 0),mini(45,int(r.size.y*.76)),r.size.x-22,DEEP if won and not current else PLUM)
	if won:
		if book.is_optimal(index):
			paw(face.end-Vector2(15,13),20,PLUM)
			paw(face.end-Vector2(16,14),18,GOLD[0])
		else:
			paw(face.end-Vector2(16,14),18,EMERALD)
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
			button(centered(center+Vector2(158,11),Vector2(45,45)),"","fold_page",dismiss,CREAM,"down")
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
