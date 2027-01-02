class_name PostcardCanvas
extends "res://game/illustration.gd"

## A 4:5 souvenir print. The design has no dependency on the puzzle, route
## or save file. The caller supplies only the details intended for sharing.
const Places := preload("res://game/places.gd")
const TITLE := preload("res://art/type/Jersey10-Regular.ttf")
const BODY := preload("res://art/type/PixelifySans.ttf")
const VANILLA := Color("fff4d4")
const CREAM := Color("fffce4")
const CARAMEL := Color("d59b5a")
const JADE := Color("116968")
const DEEP := Color("164455")
const ROSE := Color("dc4254")
const GOLD := Color("ffcd45")
const SPARK := ["    x    ","    x    ","   xxx   ","  xxxxx  ","xxxxxxxxx","  xxxxx  ","   xxx   ","    x    ","    x    "]
const HEART := [" xx   xx ","xxxxxxxxx","xxxxxxxxx"," xxxxxxx ","  xxxxx  ","   xxx   ","    x    "]
var place_key := "park"
var backdrop_key := ""
var level_title := ""
var detail := ""
var author := ""

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

func _draw() -> void:
	box(Rect2(0,0,864,1080),VANILLA)
	airmail()
	var photo := Rect2(32,32,800,710)
	box(photo.grow(6),INK)
	Places.backdrop(self,photo,backdrop_key if backdrop_key in Places.CITY else place_key,0.36)
	deck()
	sitting(Vector2(433,431),488,3)
	for p in [Vector2(151,328),Vector2(673,521),Vector2(616,196),Vector2(212,488)]:
		mark(SPARK,p,5,INK)
		mark(SPARK,p,4,GOLD)
		mark(SPARK,p,2,CREAM)
	for p in [Vector2(192,245),Vector2(716,351)]:
		mark(HEART,p,6,INK)
		mark(HEART,p,5,ROSE)
		box(Rect2(p-Vector2(13,10),Vector2(9,5)),CREAM)
	wordmark()
	postage()
	ribbon(Places.name_of(backdrop_key if backdrop_key in Places.CITY else place_key))
	var credit := author.strip_edges()
	var offset := 23 if credit.is_empty() else 0
	var title := level_title.strip_edges()
	var mid := floori(title.length()*0.5)
	var before := title.rfind(" ",mid)
	var after := title.find(" ",mid)
	var split := before if before>0 and (after<0 or mid-before<after-mid) else after
	if split>0 and TITLE.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,60).x>742:
		label(title.left(split),Vector2(432,814+offset),58,730,INK,TITLE)
		label(title.substr(split+1),Vector2(432,861+offset),58,730,INK,TITLE)
	else:
		label(title,Vector2(432,836+offset),105,742,INK,TITLE)
	label(detail,Vector2(432,922+offset),42,740,JADE,BODY)
	if not credit.is_empty():
		label("With "+credit,Vector2(432,985),36,616,DEEP,BODY)
		for x in [79,785]:
			paw(Vector2(x,986),40,ROSE)
	else:
		for x in [330,534]:
			box(Rect2(x-60,1004,120,4),CARAMEL)
		paw(Vector2(432,1006),40,ROSE)

func label(value: String, center: Vector2, pts: int, width: int, color: Color, font: Font, outline := 0) -> void:
	var text := value.replace("\n"," ").replace("\r"," ").strip_edges()
	var measured := font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,pts).x
	if measured>width:
		pts = maxi(24,floori(pts*width/measured))
	while text.length()>1 and font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,pts).x>width:
		text = text.left(-2)+"…"
	var y := center.y+(font.get_ascent(pts)-font.get_descent(pts))*0.5
	var p := Vector2(center.x-width*0.5,y).round()
	if outline>0:
		draw_string_outline(font,p,text,HORIZONTAL_ALIGNMENT_CENTER,width,pts,outline,INK)
	draw_string(font,p,text,HORIZONTAL_ALIGNMENT_CENTER,width,pts,color)

func mark(rows: Array, center: Vector2, unit: int, color: Color) -> void:
	var origin := (center-Vector2(rows[0].length(),rows.size())*unit*0.5).round()
	for y in rows.size():
		for x in rows[y].length():
			if rows[y][x]!=" ":
				box(Rect2(origin+Vector2(x,y)*unit,Vector2.ONE*unit),color)

func airmail() -> void:
	# A printed red and teal chevron border around the cream card stock.
	for i in 21:
		for j in 4:
			for y in [6,1058]:
				box(Rect2(6+i*40+12-j*4,y+4*j,24,4),JADE if i%2 else ROSE)
	for i in 26:
		for j in 4:
			for x in [6,842]:
				box(Rect2(x+4*j,24+i*40+12-j*4,4,24),ROSE if i%2 else JADE)

func wordmark() -> void:
	# The two words lock together into one sign, outlined over the scenery.
	var size_pt := 90
	var left := 62
	for word in ["Turing","Path"]:
		var width := ceili(TITLE.get_string_size(word,HORIZONTAL_ALIGNMENT_LEFT,-1,size_pt).x)+6
		var p := Vector2(left+width*0.5,103)
		label(word,p+Vector2.DOWN*6,size_pt,width,INK,TITLE,14)
		label(word,p,size_pt,width,CREAM if word=="Turing" else GOLD,TITLE,11)
		left += width+13

func postage() -> void:
	# Printed cancellation lines and a perforated keepsake stamp.
	for i in 3:
		for j in 32:
			box(Rect2(544+j*5,113+i*15+roundi(sin(j*0.27)*6),6,6),Color("382d49bf"))
	box(Rect2(677,64,117,117),INK)
	box(Rect2(673,60,117,117),CREAM)
	for i in 9:
		for edge in [669,786]:
			box(Rect2(edge,63+i*13,8,7),CREAM)
			box(Rect2(676+i*13,edge-613,7,8),CREAM)
	box(Rect2(681,68,101,101),DEEP)
	box(Rect2(685,72,93,93),JADE)
	for x in [695,768]:
		for y in [82,155]:
			mark(SPARK,Vector2(x,y),2,GOLD)
	paw(Vector2(732,120),72,GOLD)
	paw(Vector2(732,116),63,CREAM)

func deck() -> void:
	# Warm planks under the paws give the same horizon to each photograph.
	box(Rect2(32,603,800,139),INK)
	for row in 4:
		var y := 609+34*row
		box(Rect2(32,y,800,29),Color("b4643f"))
		box(Rect2(32,y,800,21),Color("e9984f"))
		box(Rect2(32,y,800,6),Color("ffd57e"))
		for i in 5:
			var x := 52+i*154+(row%2)*66
			box(Rect2(x,y+12,57,4),Color("cf7c47"))
			box(Rect2(x+22,y+17,15,3),Color("f9b764"))
		for x in [59,793]:
			box(Rect2(x,y+10,10,10),BROWN)
			box(Rect2(x,y+10,6,6),PAPER)
	# Two little arrangements frame the subject without covering the print.
	for i in 2:
		var planted := place_key in GardenArt.POTTED
		var location := backdrop_key if backdrop_key in ["bellas_artes","reforma"] else place_key
		var style := GardenArt.style_for(location,(2-i) if planted else (i*2))
		var flower := GardenArt.sprite("block" if planted else "bush",style,0)
		var p := Vector2(123 if i==0 else 741,586)
		shadow(p+Vector2.DOWN*69,67,0.25)
		draw_texture_rect(flower,centered(p,Vector2.ONE*166),false)

func ribbon(value: String) -> void:
	var span := clampf(TITLE.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,57).x+124,352,660)
	for sign_x: int in [-1,1]:
		var x := 432+sign_x*span*0.5
		for row in 16:
			var width := 53+4*absi(row-8)
			var p := Vector2(x-25 if sign_x>0 else x+25-width,713+row*5)
			box(Rect2(p,Vector2(width,5)),INK)
			if row in range(1,15):
				box(Rect2(p+Vector2(7,0),Vector2(width-14,5)),DEEP)
	var band := centered(Vector2(432,728),Vector2(span,86))
	box(band.grow(5),INK)
	box(band,GOLD)
	box(band.grow(-5),JADE)
	for sign_x: int in [-1,1]:
		mark(SPARK,Vector2(432+sign_x*(span*0.5-30),729),3,GOLD)
	label(value,Vector2(432,727),57,int(span-110),CREAM,TITLE)
