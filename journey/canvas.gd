extends "res://game/illustration.gd"
## A single virtual width for phone and desktop. Cut-corner buttons, printed
## signs and tiny icons are drawn on the same pixel grid as the board art.
const Places := preload("res://game/places.gd")
const TITLE := preload("res://art/type/Jersey10-Regular.ttf")
const SPRUCE := Color("103e3b")
const PARCHMENT := Color("fff4d7")
const SEAM := Color("e4c48d")
const MUTED := Color("48665f")
const NIGHT := Color("282132")
const PLUM := Color("502d38")
const WHITE := Color("fffae9")
const YELLOW := Color("ffe198")
const DEEP := SPRUCE
const EMERALD := Color("116356")
const MINT := Color("a6e0c2")
const CORAL := Color("f86553")
const CARAMEL := Color("924933")
# Each finish has a face, a narrow top highlight and a lower edge.
const GOLD := [Color("ffcc50"),Color("fff19f"),Color("db802f")]
const JADE := [Color("195e54"),Color("48947c"),Color("103d3e")]
const BLUE := [Color("285990"),Color("699bbc"),Color("243e69")]
const CREAM := [PARCHMENT,Color("fffdf0"),Color("d5aa78")]
const WOOD := [Color("975032"),Color("c78047"),Color("6a3531")]
const ROSE := [Color("aa3540"),Color("e47566"),Color("772738")]
const ICONS := {
	"back":["    ##     ","   ###     ","  ###      "," ###       ","###########","###########"," ###       ","  ###      ","   ###     ","    ##     "],
	"prev":["     ##","    ###","   ### ","  ###  "," ###   ","###    "," ###   ","  ###  ","   ### ","    ###","     ##"],
	"next":["##     ","###    "," ###   ","  ###  ","   ### ","    ###","   ### ","  ###  "," ###   ","###    ","##     "],
	"play":["##       ","####     ","#####    ","#######  ","#########","#########","#######  ","#####    ","####     ","##       "],
	"pause":["####  ####","####  ####","####  ####","####  ####","####  ####","####  ####","####  ####","####  ####","####  ####","####  ####"],
	"again":["     ####   ","##  ######  ","## ###  ### ","#####    ###","####      ##","######    ##","          ##","          ##"," ##      ###"," ###    ### ","  ########  ","    ####    "],
	"sound":["    ##    #  ","   ###     # ","  ####  #   #","######   #  #","######   #  #","######   #  #","  ####  #   #","   ###     # ","    ##    #  "],
	"quiet":["    ##       ","   ###       ","  ####  #   #","######   # # ","######    #  ","######   # # ","  ####  #   #","   ###       ","    ##       "],
	"lock":["   #####   ","  ##   ##  "," ##     ## "," ##     ## ","###########","###########","####   ####","##### #####","##### #####","###########"," ######### "],
	"check":["          ##","         ###","        ### ","       ###  ","##    ###   ","###  ###    "," ######     ","  ####      ","   ##       "],
	"close":["##      ##","###    ###"," ###  ### ","  ######  ","   ####   ","   ####   ","  ######  "," ###  ### ","###    ###","##      ##"],
	"home":["     #     ","    ###    ","   #####   ","  #######  "," ######### ","###########"," ######### "," ###   ### "," ###   ### "," ###   ### "],
	"help":["  ######  "," ######## ","###    ###","       ###","     #### ","    ###   ","    ##    ","          ","    ##    ","    ##    "],
	"settings":["     ###     ","  ## ### ##  "," ########### "," ########### ","  ###   ###  ","####     ####","####     ####","####     ####","  ###   ###  "," ########### "," ########### ","  ## ### ##  ","     ###     "],
	"fold":["###########","#         #","#         #","#         #","###########","           ","###########","#         #","#         #","#         #","###########"],
	"cross":["   ##   ","   ##   ","   ##   ","########","########","   ##   ","   ##   ","   ##   "],
	"map":["    #       p","  YY#GG   pp#"," YYY#GGG#ppp#","#YYY#GGo#ppp#","#YYo#GoG#ppp#","#YoY#oGG#pWp#","#YYY#GGG#pWp#","#YYY#GGG#ppp#","#YY #GGG#pp #","#   # GG#   #","        #    "],
	"scarf":["  #########  ","##rrrRRRRRr##","#RrrrrrrrrrR#"," #rrWrWrWrR# "," #RrWWWWWrR# ","  #rRWWWrR#  ","   #rrWrR#   ","    #rrR#    ","     #R#     ","      #      "],
	"book":["  #########  "," #WWWWWWWWW# ","#bbbbbbbbbb##","#b#bbbbbbbbW#","#b#brrbrrbbW#","#b#brrrrrbbW#","#b#bbrrrbbbW#","#b#bbbrbbbbW#","#b#bbbbbbbbW#","#bbbbbbbbbb# "," ##########  "],
	"sun":["      Y      ","  Y   Y   Y  ","   Y     Y   ","     YYY     ","    YWWYY    ","   YWWYYYY   ","YY YYYYYYY YY","   YYYYYYY   ","    YYYYY    ","     YYY     ","   Y     Y   ","  Y   Y   Y  ","      Y      "],
	"heart":["  ###   ###  "," #rrr# #rrr# ","#rWWrr#rrrrr#","#rWrrrrrrrrr#","#rrrrrrrrrrR#"," #rrrrrrrrR# ","  #rrrrrrR#  ","   #rrrrR#   ","    #rrR#    ","     #R#     ","      #      "],
	"share":["     ##     ","    ####    ","   ######   ","  ###  ###  ","   # ## #   ","     ##     ","##   ##   ##","##   ##   ##","##        ##","############","############"]
}
const PALETTE := {"r":CORAL,"R":Color("ac3848"),"G":Color("67c675"),"p":Color("66cfe2"),"o":Color("953b33"),"W":WHITE,"Y":YELLOW,"b":Color("da8644")}
signal layout_requested
var extra_pane := Rect2()
var safe_page := Rect2()
var world_rect := Rect2()
var tabletop := false
var ambient_motion := true
var travel_motion := true

func spread() -> bool:
	return extra_pane.has_area()

func compact() -> bool:
	return spread() and size.y<700

func view_rect() -> Rect2:
	return world_rect if world_rect.has_area() else Rect2(Vector2.ZERO,size)

func scenery(place: String, anchor := 0.35) -> void:
	Places.backdrop(self,view_rect(),place,anchor if not spread() else minf(0.24,anchor))

func _has_point(point: Vector2) -> bool:
	return view_rect().has_point(point)

var hits: Array[Dictionary] = []
var held_id := ""
var clock := 0.0
var age := 0.0
var entering := true

# All entrances use the current view clock. No queued tweens survive a
# navigation change, and disabling motion displays the final pose at once.
func entry_time() -> float:
	return age if entering and ambient_motion else 10.0

func settle(duration: float, delay := 0.0) -> float:
	var t := clampf((entry_time()-delay)/duration,0,1)-1.0
	return 1.0+t*t*(2.16*t+1.16)

func glint(center: Vector2, arm: float, color: Color) -> void:
	if arm<1.0:
		return
	var d := roundf(arm)
	var c := center.round()
	var w := maxf(1,roundf(d*0.36))
	box(centered(c,Vector2(w,2*d)),color)
	box(centered(c,Vector2(1.66*d,w)),color)
	box(centered(c,Vector2.ONE*w*2),color)
	box(centered(c,Vector2.ONE*w),WHITE)

func tack(p: Vector2) -> void:
	cut(centered(p,Vector2(8,8)),NIGHT,2)
	cut(centered(p-Vector2(0,1),Vector2(6,6)),Color("d98e43"),1)
	box(centered(p-Vector2(1,2),Vector2(3,2)),Color("fff2ba"))

# The wood lip and brass studs are reserved for headings. Plain labels
# retain the much quieter enamel surface.
func trail_sign(r: Rect2, studs := true) -> void:
	var lip := Rect2(r.position,r.size+Vector2(0,4))
	cut(Rect2(lip.position+Vector2(0,4),lip.size),Color("24152e55"),11)
	cut(lip,NIGHT,11)
	cut(lip.grow(-3),Color("8f4831"),9)
	cut(r.grow(-3),Color("e0a254"),9)
	cut(Rect2(r.position+Vector2(6,3),Vector2(r.size.x-12,4)),Color("ffe196"),3)
	cut(r.grow(-6),Color("193737"),6)
	cut(r.grow(-8),Color("387461"),5)
	cut(Rect2(r.position+Vector2(8,10),r.size-Vector2(16,18)),SPRUCE,5)
	if studs:
		for side in [-1,1]:
			tack(r.get_center()+Vector2(side*(r.size.x*0.5-15),0))


static var _stamp_cache := {}

func stamp(rows: Array, center: Vector2, unit: float, ink := NIGHT) -> void:
	var key := [rows,ink]
	if not _stamp_cache.has(key):
		var h := rows.size()
		var w: int = rows[0].length()
		var img := Image.create_empty(w,h,false,Image.FORMAT_RGBA8)
		for y in h:
			var row: String = rows[y]
			for x in w:
				var ch := row[x]
				if ch!=" ":
					img.set_pixel(x,y,PALETTE.get(ch,ink))
		_stamp_cache[key] = PixelArt.pack(img)
	var span := Vector2(rows[0].length(),rows.size())*unit
	draw_texture_rect(_stamp_cache[key],Rect2((center-span*0.5).round(),span),false)

func glyph(key: String, center: Vector2, unit := 2.0, ink := NIGHT) -> void:
	stamp(ICONS[key],center,unit,ink)

static var _fit_cache := {}

func _fit_type(font: Font, value: String, pts: int, width: float) -> int:
	var key := [font.get_instance_id(),value,pts,int(width)]
	if _fit_cache.has(key):
		return _fit_cache[key]
	var actual := pts
	var measured := font.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,actual).x
	if measured > width and width > 0:
		actual = clampi(floori(actual * width / measured) + 1, 12, pts)
		while actual > 12 and font.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,actual).x > width:
			actual -= 1
	if _fit_cache.size() >= 512:
		_fit_cache.clear()
	_fit_cache[key] = actual
	return actual

func _print_line(font: Font, value: String, left: Vector2, pts: int, width: float, ink: Color, align: HorizontalAlignment, outline := 0, stroke := NIGHT) -> void:
	# Keep nearest-neighbor sampling for the sprites. Rasterize the letters
	# at quantized pixel density so fine strokes survive 320px cover screens
	# without churning glyph atlases on fractional window resizes.
	var density := maxf(0.5,snappedf(scale.x,0.25))
	var baseline := left + Vector2(0,(font.get_ascent(pts)-font.get_descent(pts))*0.5)
	var p := (baseline*density).round()/density
	const JUSTIFY := TextServer.JUSTIFICATION_KASHIDA | TextServer.JUSTIFICATION_WORD_BOUND
	if outline>0:
		draw_string_outline(font,p,value,align,width,pts,outline,stroke,JUSTIFY,TextServer.DIRECTION_AUTO,TextServer.ORIENTATION_HORIZONTAL,density)
	draw_string(font,p,value,align,width,pts,ink,JUSTIFY,TextServer.DIRECTION_AUTO,TextServer.ORIENTATION_HORIZONTAL,density)

func lettering(value: String, center: Vector2, pts: int, width: float, ink := WHITE, outline := 0, font: Font = TITLE, stroke := NIGHT) -> void:
	var actual := _fit_type(font,value,pts,width)
	_print_line(font,value,center-Vector2(width*0.5,0),actual,width,ink,HORIZONTAL_ALIGNMENT_CENTER,outline,stroke)

func small(value: String, x: float, y: float, pts := 18, width := 380.0, ink := PLUM) -> void:
	# Open Sans SemiBold ships in the engine. Aim for 13 physical pixels
	# on narrow phones whenever the label has enough horizontal space.
	lettering(value,Vector2(x,y),maxi(pts,mini(18,ceili(13.0/scale.x))),width,ink,0,ThemeDB.fallback_font)

func left_text(value: String, x: float, center_y: float, pts: int, width: float, ink := PLUM, font: Font = null) -> void:
	var face := font if font else ThemeDB.fallback_font
	_print_line(face,value,Vector2(x,center_y),_fit_type(face,value,pts,width),width,ink,HORIZONTAL_ALIGNMENT_LEFT)

func cut(rect: Rect2, color: Color, corner := 6.0) -> void:
	# Non-overlapping strips keep translucent shadows a single, even tint.
	var r := Rect2(rect.position.round(),rect.end.round()-rect.position.round())
	var d := minf(roundf(corner),floorf(minf(r.size.x,r.size.y)*0.4))
	var step := floorf(d*0.44)
	box(Rect2(r.position+Vector2(0,d),r.size-Vector2(0,d*2)),color)
	for y in [r.position.y,r.end.y-step]:
		box(Rect2(r.position.x+d,y,r.size.x-d*2,step),color)
	for y in [r.position.y+step,r.end.y-d]:
		box(Rect2(r.position.x+step,y,r.size.x-step*2,d-step),color)

func plaque(rect: Rect2, palette: Array = CREAM, lift := 4.0) -> void:
	var edge := Rect2(rect.position,rect.size+Vector2(0,lift))
	cut(Rect2(rect.position+Vector2(0,lift+3),rect.size),Color("201c314d"),8)
	cut(edge,NIGHT,8)
	cut(edge.grow(-3),palette[2],7)
	cut(rect.grow(-3),palette[1],7)
	cut(Rect2(rect.position+Vector2(3,5),rect.size-Vector2(6,8)),palette[0],7)

# Opaque enamel under every caption that sits on a landscape.
func signboard(r: Rect2) -> void:
	cut(Rect2(r.position+Vector2(0,4),r.size),Color("1e152966"),8)
	cut(r,NIGHT,8)
	cut(r.grow(-3),Color("4d8370"),7)
	cut(r.grow(-5),SPRUCE,5)
	for x in [r.position.x+12,r.end.x-15]:
		box(Rect2(x,r.get_center().y-2,4,4),SEAM)

func title_sign(value: String, center: Vector2, width: float, pts := 45) -> void:
	var pos := center-Vector2(0,roundf((1.0-settle(0.19))*13.0))
	trail_sign(centered(pos,Vector2(width,63)))
	lettering(value,pos,pts,width-48,WHITE)

func note_sign(value: String, center: Vector2, width: float, pts := 29) -> void:
	var w := minf(width,TITLE.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,pts).x+50)
	signboard(centered(center,Vector2(w,46)))
	lettering(value,center,pts,w-38,WHITE)

func touch(rect: Rect2, id: String, call: Callable, bounds := Rect2()) -> void:
	# Pad independently of the artwork. Keep the original for hit precedence
	# when two buttons are close, especially pagers and the map header.
	# In 568 × 320 landscape the short pane is only 276 pixels across.
	var minimum := clampf(48.0/maxf(0.01,scale.x),54,76)
	var extent := rect.size.max(Vector2.ONE*minimum)
	var padded := centered(rect.get_center(),extent)
	if id not in ["land","skip"]:
		var pane := extra_pane if extra_pane.has_point(rect.get_center()) else Rect2(Vector2.ZERO,size)
		if bounds.has_area():
			pane=bounds
		# At a pane edge put the extra space on the inside. Intersecting
		# here would trim the target of a back or paging button.
		padded.size=padded.size.min(pane.size)
		padded.position=padded.position.clamp(pane.position,pane.end-padded.size)
	hits.append({"rect":padded,"surface":rect,"id":id,"call":call})

func button(rect: Rect2, value: String, id: String, call: Callable, palette: Array = GOLD, icon := "", pts := 33) -> void:
	var r := rect
	var down := held_id==id
	r.position.y += 3 if down else 0
	plaque(r,palette,1 if down else 4)
	var ink := PLUM if palette in [GOLD,CREAM] else WHITE
	_button_content(r.grow(-9),value,icon,TITLE,pts,ink,ink)
	touch(rect.grow(1),id,call)

func quiet_button(rect: Rect2, value: String, id: String, call: Callable, ink := WHITE, icon := "", pts := 20) -> void:
	var r := rect.grow(-4)
	if held_id==id:
		r.position.y+=2
		cut(r,Color(ink,0.13),8)
	_button_content(r,value,icon,ThemeDB.fallback_font,pts,ink,YELLOW if ink==WHITE else EMERALD)
	touch(rect,id,call)

func _button_content(r: Rect2, value: String, icon: String, font: Font, pts: int, ink: Color, accent: Color) -> void:
	var center := r.get_center()
	if value.is_empty():
		if not icon.is_empty():
			glyph(icon,center,2,accent)
		return
	if icon.is_empty():
		lettering(value,center,pts,r.size.x,ink,0,font)
		return
	# Fit the label first, then center icon + gap + actual text as a unit.
	# On a crowded navigation row keep the words before the decoration.
	var mark: float = ICONS[icon][0].length()*2.0
	var gap := 9.0
	var room := r.size.x-mark-gap
	var actual := _fit_type(font,value,pts,room)
	if actual<mini(pts,22 if font==TITLE else 17):
		lettering(value,center,pts,r.size.x,ink,0,font)
		return
	var span := font.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,actual).x
	glyph(icon,center-Vector2((span+gap)*0.5,0),2,accent)
	center.x+=(mark+gap)*0.5
	lettering(value,center,actual,room,ink,0,font)

func square(x: float,y: float,key: String,call: Callable,palette: Array = CREAM) -> void:
	button(Rect2(x-24,y-24,48,48),"",key,call,palette,key)

func mounted(texture: Texture2D, center: Vector2, diameter: float) -> void:
	draw_texture_rect(texture,centered(center.round(),Vector2.ONE*diameter),false)

func idle_pose() -> int:
	if not ambient_motion:
		return 0
	var tick := int(clock*12)%84
	if tick<WAG_SWEEP.size():
		return WAG_SWEEP[tick]
	if tick in [32,33,34]:
		return [1,2,1][tick-32]
	if tick in range(63,72):
		return 3
	return 0

func perched(center: Vector2, d: float) -> void:
	var base := center+Vector2(0,d*0.42)
	var r := centered(base,Vector2(d*1.20,d*0.13))
	cut(r.grow(3),NIGHT,8)
	cut(r,Color("9e5337"),5)
	cut(Rect2(r.position,Vector2(r.size.x,d*0.079)),Color("ffc26b"),4)
	for sign_x in [-1,1]:
		var p := base+Vector2(sign_x*d*0.49,-d*0.065)
		item("block",p,d*0.253,2 if sign_x==1 else 0)
	sitting(center,d,idle_pose())

func flecks(snow := false) -> void:
	if not ambient_motion:
		return
	for i in 18:
		var t := clock*(0.5+0.08*(i%5))
		var y := fposmod(i*137+t*46,size.y+10)-5
		var x := fposmod(i*97+sin(t+i)*22+8*t,size.x+10)-5
		var c := Color("fff9e7cb") if snow else [Color("ffcd99"),Color("fffbd197"),Color("ffaeaac7")][i%3] as Color
		box(Rect2(roundf(x),roundf(y),3 if snow else 5,3),c)
		if not snow:
			box(Rect2(roundf(x)+2*signf(sin(i+t*4)),roundf(y)-2,3,2),c)

func sparkle(center: Vector2, t: float) -> void:
	if not ambient_motion:
		return
	var d := floorf(absf(sin(t))*4)
	if d>0:
		box(centered(center,Vector2(d*4,3)),WHITE)
		box(centered(center,Vector2(3,d*4)),WHITE)
