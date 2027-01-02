@tool
class_name FieldArtGenerator
extends RefCounted

## Small pixel drawings used by both the board and the brush palette.
const PixelArt := preload("res://game/pixel_art.gd")
const TrailArt := preload("res://game/trail_art.gd")
const ErrandArt := preload("res://game/errand_art.gd")
const Items := preload("res://core/items.gd")
const COLORS := {
	"#":"302338","W":"fff8df","w":"cfdbde","g":"8395a5","G":"4c5b74","b":"924727","B":"d77636","Y":"ffcb59",
	"y":"ffed95","p":"ff9d83","r":"cb4740","c":"72ddea","C":"3683c5","T":"2d6a83","l":"9ede60","L":"49a659",
	"o":"ed933c","m":"774635","M":"9d6544","P":"9857c9","v":"c792f1","V":"582c85","D":"1b756e","t":"43b9a0"
}
const FIR := [
	"        #        ",
	"       #W#       ",
	"       #Ww#      ",
	"      #WWw#      ",
	"     #WWwww#     ",
	"    #WWwttwD#    ",
	"     #tDTTD#     ",
	"    #WWwWwtD#    ",
	"   #WWWWwwwtD#   ",
	"  #WWwttwwtDDT#  ",
	"   #ttDTDDTTT#   ",
	"   #WWwwWwwtD#   ",
	"  #WWwWWWwwwtD#  ",
	" #WWwttwwwtttDD# ",
	"#WwtttDDttDDTTTT#",
	" #tDDTTTDDTTTTT# ",
	"  ###########T#  ",
	"      #MBm#      ",
	"     #wmmmw#     ",
	"     #######     "]
const SHEEP := [
	"      ####      ",
	"   ###WWWW###   ",
	"  #WWWWWWWWWW#  ",
	" #WWWWWWWWWWWW# ",
	" #WWW######WWW# ",
	"##W##GGGGGG##W##",
	"#pp#G######G#pp#",
	" ##G#W####W#G## ",
	" #wG#W####W#Gw# ",
	" #WwGGG##GGGwW# ",
	" #WWwGgppgGwWW# ",
	"  #Www####wwW#  ",
	"   ##wwwwww##   ",
	"    #G####G#    ",
	"    ##    ##    "]
const PEN := [
	"  ##        ##  ",
	" #YB########YB# ",
	" #YBBBBBBBBBYB# ",
	" #Bb########Bb# ",
	" #Bb#      #Bb# ",
	" #Bb# YY Y #Bb# ",
	" #Bb#yYyYyy#Bb# ",
	" #Bb#YYYYYY#Bb# ",
	" #YB########YB# ",
	" #YBYYYYYYYYYB# ",
	" #BbBBBBBBBBBb# ",
	" #Bb########Bb# ",
	"  ##        ##  "]
const TRUCK := [
	"  ##########       ",
	" #yyyyyyyyyy#  ##  ",
	" #hhhhhhhhhh# #oY# ",
	" #hhhhWWWhhh#######",
	"##hhhhWWhhhh#YcccW#",
	"#ghhhhWWhhhh#YccWW#",
	"#ghhhhWWhhhh#YTTTT#",
	"#ghhhWWWWWhh#BBBBY#",
	"#ghhhhhhhhhh#BoBoo#",
	"##gggggggggg#BBBYY#",
	" #G###GGGGGGG###GG#",
	" ##GgG#######GgG## ",
	"  #gWg#     #gWg#  ",
	"  #GgG#     #GgG#  ",
	"   ###       ###   "]
# Distinct twin-stripe double-cab silhouette for 2-step Green trucks (colorblind clarity).
const GREEN_TRUCK := [
	"  ###########      ",
	" #yyyyyyyyyyy# ##  ",
	" #hhWWWhhWWWh##oY# ",
	" #hhWWWhhWWWh######",
	"##hhWWWhhWWWh#YccW#",
	"#ghhhhhhhhhhh#YcWW#",
	"#ghhWWWhhWWWh#YTTT#",
	"#ghhWWWhhWWWh#BBBY#",
	"#ghhhhhhhhhhh#BBoo#",
	"##ggggggggggg#BBYY#",
	" #G###GGGGGGGG##GG#",
	" ##GgG#######GgG## ",
	"  #gWg#     #gWg#  ",
	"  #GgG#     #GgG#  ",
	"   ###       ###   "]
# A cinnamon beagle with a white blaze and a turquoise collar. Keep
# this companion visually distinct from Turing, even at eight cells across.
const DOG := [
	"           ##  ####  ",
	"          #b###YooB# ",
	"          #Bb#ooWoBo#",
	"          #BBboWWooB#",
	" ##       #Bbo#WW#oB#",
	"#WW#       #boWWWWWW#",
	"#Wo#  ######BWwwW### ",
	" #Bb##GGGGG#cWWWW##  ",
	"  #oo#GG####Tccct#   ",
	"  #Boo#####ooDTY#    ",
	"  #BoooooooooWWW#    ",
	"  #booBWWWBoWWw#     ",
	"  #BB##wwww#oo#      ",
	"  #Bo# ####BoB#      ",
	"  #WWw#   #WWw#      ",
	"   ###     ###       "]
const ROCK := [
	"     ######     ",
	"    #wwwwgg#    ",
	"   #wgg#gggg#   ",
	"  #wggg##gggg#  ",
	"  #wgggg#gggG#  ",
	" #wgggg##gggGG# ",
	" #gggg##gggGGG# ",
	"#wgg###gggGGGGG#",
	"#gggg##ggGGGGGG#",
	"#gggGG##GGGGGGG#",
	" #GGGGG#GGGGGG# ",
	"  ############  "]
const GATE := [
	" ###             ### ",
	"#YYY#           #YYY#",
	"#YBo#############oBY#",
	"#oBo#YYYYYYYYYYY#oBo#",
	"#BMB#BooBoooBooB#BMB#",
	"#YBM#############MBY#",
	"#oBM#B#  ###  #B#MBo#",
	"#oBM#Y# #YBY# #Y#MBo#",
	"#YBM#Bo##YrY##oB#MBY#",
	"#oBM#BBo#YrY#oBB#MBo#",
	"#oBM#B#Bo###oB#B#MBo#",
	"#oBM#B# #BoB# #B#MBo#",
	"#YBM#B#  #B#  #B#MBY#",
	"#oBM#############MBo#",
	"#oBM#YYYYYYYYYYY#MBo#",
	"#BMM#BBBBBBBBBBB#MMB#",
	"#MMm#############mMM#",
	" ###             ### "]
const TUNNEL := [
	"      ########       ",
	"    ##yyyyyyyy##     ",
	"   #yyBBooooBByy#    ",
	"  #yBo########oBy#   ",
	" #yBo#yyyyyyyy#oBy#  ",
	" #yo#yBB####BBy#oy#  ",
	"#yBo#B##GGGG##B#oBy# ",
	"#yo#B#GG######GB#oy# ",
	"#yo#B#G########B#oy# ",
	"#Bo#B#G########B#oB# ",
	"#Bo#B#G########B#oB# ",
	"#Bo#B#G########B#oB# ",
	"#Bo#B#G########B#oB# ",
	"#Bo#B#G########B#oB# ",
	"#BB#B#GGGGGGGGGB#BB# ",
	"###BBBBBBBBBBBBBB### ",
	"   ##############    "]
const MUD := [
	"    ######      ",
	"  ##BBBBMM###   ",
	" #BBMMMMMMMMM#  ",
	" #MMMMMmMMMMm#  ",
	"#BMMmmmmmmmMM## ",
	"#MMmmmmmmmmmMm# ",
	"#MmmmmmmmmmmmMm#",
	"#MmmmmmmmmmmmMm#",
	"#MmmmmmmmmmmmMm#",
	" #MmmmmmmmmmMm# ",
	" #MMmmmmmmmMMm# ",
	"  #MMMMMMMMMm#  ",
	"   ##mmmmm###   ",
	"     #####      "]
const CHARMS := {
	"dash":["     W     ","    WWW    ","   W W W   ","  W  W  W  "," W   W   W ","WWWWWWWWWWW"," W   W   W ","  W  W  W  ","   W W W   ","    WWW    ","     W     "],
	"diagonal":["WWWW  WWWW","WW      WW","W W    W W","W  W  W  W","    WW    ","    WW    ","W  W  W  W","W W    W W","WW      WW","WWWW  WWWW"],
	"bark":["   W  W  ","  WW   W "," WWW W  W","WWWW  W W","WWWW  W W"," WWW W  W","  WW   W ","   W  W  "]
}
const NATURAL_COLORS := [
	{},
	{"t":"67b86a","D":"257957","T":"204b54","g":"ba8971","G":"7b5153","w":"ffe1b6"},
	{"t":"4288af","D":"386595","T":"303c6b","g":"9087bb","G":"5a507d","w":"ded5fc"}
]
static var cache := {}

static func pixels(img: Image, art: Array, x: int, y: int, paint := "", palette: Dictionary = {}) -> void:
	for row in art.size():
		for col in art[row].length():
			var code: String = art[row][col]
			if code==" ":
				continue
			if code=="h":
				code = "C" if paint=="blue" else "L"
			if paint=="green" and code=="y":
				code = "l"
			img.set_pixel(x+col,y+row,Color(palette.get(code,COLORS[code])))

static func obstacle(kind: String, style: int, phase: int) -> Texture2D:
	var key := [kind,style,phase]
	if not cache.has(key):
		var img := Image.create_empty(21,21,false,Image.FORMAT_RGBA8)
		var tree := kind=="fir"
		pixels(img,FIR if tree else ROCK,2,0 if tree else 5,"",NATURAL_COLORS[style])
		if tree and style==1:
			pixels(img,["r r"," r "],12,12)
		elif not tree and style==1:
			pixels(img,[" lL","lLL "],5,9)
		if phase>0:
			var spot := Vector2i(12,10) if tree else Vector2i(7,8)
			img.set_pixelv(spot,Color.WHITE)
			if phase==2:
				img.set_pixelv(spot+Vector2i.RIGHT,Color(COLORS.W))
				img.set_pixelv(spot+Vector2i.UP,Color(COLORS.W))
		cache[key] = PixelArt.pack(img)
	return cache[key]

static func sprite(kind: String) -> Texture2D:
	if cache.has(kind):
		return cache[kind]
	var img := Image.create_empty(21,21,false,Image.FORMAT_RGBA8)
	match kind:
		"fir": pixels(img,FIR,2,0)
		"pen": pixels(img,PEN,2,4)
		"sheep": pixels(img,SHEEP,2,3)
		"roam":
			pixels(img,SHEEP,2,3)
			pixels(img,["rYr"," Y "],8,13)
		"dog": pixels(img,DOG,0,4)
		"penned":
			pixels(img,SHEEP,2,1)
			pixels(img,PEN.slice(8),2,13)
		"rock": pixels(img,ROCK,2,5)
		"blue": pixels(img,TRUCK,1,3,kind)
		"green": pixels(img,GREEN_TRUCK,1,3,kind)
		"gate","gate_open":
			pixels(img,GATE,0,2)
			if kind=="gate_open":
				img.fill_rect(Rect2i(5,2,11,18),Color.TRANSPARENT)
				for x in [1,16]:
					img.fill_rect(Rect2i(x,3,4,2),Color("a7f454"))
		"plate","plate_on":
			var lit := kind=="plate_on"
			img.fill_rect(Rect2i(1,6,19,13),Color(COLORS["#"]))
			img.fill_rect(Rect2i(2,7,17,11),Color("317a65" if lit else "854933"))
			var y := 8 if lit else 4
			img.fill_rect(Rect2i(2,y,17,9),Color(COLORS["#"]))
			img.fill_rect(Rect2i(3,y+1,15,7),Color("a7f454" if lit else "ffcd5b"))
			pixels(img,[" # # ","#   #","  #  "," ### ","## ##"],8,y+2)
		"tunnel_a","tunnel_b":
			for row in TUNNEL.size():
				var strip: String = TUNNEL[row]
				if kind=="tunnel_b":
					strip = strip.replace("y","c").replace("o","C").replace("B","T")
				pixels(img,[strip],0,3+row)
			# Bold high-contrast rooftop letter plaque (readable at 8x8 & colorblind-safe).
			img.fill_rect(Rect2i(5,0,11,9),Color(COLORS["#"]))
			img.fill_rect(Rect2i(6,1,9,7),Color("d7582c" if kind=="tunnel_a" else "1f6ba3"))
			var badge := [" WWW ","W   W","WWWWW","W   W","W   W"] if kind=="tunnel_a" else ["WWWW ","W   W","WWWW ","W   W","WWWW "]
			pixels(img,badge,8,2)
		"mud": pixels(img,MUD,2,4)
		"dash","diagonal","bark":
			var colors: Array = {"dash":["D","t","c"],"diagonal":["V","P","v"],"bark":["b","o","Y"]}[kind]
			for y in range(1,20):
				for x in range(1,20):
					var distance := Vector2(x-10,y-10).length()
					if distance > 9:
						continue
					var code: String = "#" if distance>8 else (colors[0] if y>=11 else colors[2])
					if distance<=7 and y>=4 and y<17:
						code = colors[1] if y<9 else colors[0]
					img.set_pixel(x,y,Color(COLORS[code]))
			pixels(img,CHARMS[kind],6 if kind=="bark" else 5,7 if kind=="bark" else 5)
			img.set_pixel(4,6,Color(COLORS.W))
	cache[kind] = PixelArt.pack(img)
	return cache[kind]

static func icon(kind: String, phase := 0) -> Texture2D:
	if kind in Items.TREATS:
		return ErrandArt.icon(kind)
	var family := kind.get_slice("_",0)
	if family in ["dig","pit","hoop","sign","scooter","bike"]:
		return TrailArt.icon(family,phase)
	if kind in ["ice1","ice2","ice3","hole"]:
		return ice(kind)
	if kind in Items.TUNNELS or kind in ["gate_open","plate_on"]:
		return sprite(kind)
	return sprite(family)

## A 24-pixel frozen surface. Hairline cracks stay in exactly the same
## places when the next landing adds the long, branching fractures.
static func ice(kind: String) -> Texture2D:
	if cache.has(kind):
		return cache[kind]
	var img := Image.create_empty(24,24,false,Image.FORMAT_RGBA8)
	for y in 24:
		for x in 24:
			var code := "71d2ef" if x+y < 26 else "5cb7e8"
			if x+y in [5,6,10,18,19,20,23,32,33]:
				code = "b1f0ff"
			if x==0 or y==0:
				code = "e4ffff"
			if y>21 or x==23:
				code = "3987c2"
			img.set_pixel(x,y,Color(code))
	for p: Vector2i in [Vector2i(4,5),Vector2i(18,15)]:
		img.fill_rect(Rect2i(p-Vector2i(0,2),Vector2i(1,5)),Color.WHITE)
		img.fill_rect(Rect2i(p-Vector2i(1,0),Vector2i(3,1)),Color.WHITE)
	var cracks := []
	if kind!="ice3":
		cracks.append([12,0, 13,4, 10,7, 13,10, 11,12, 11,14])
		cracks.append([10,7, 7,8, 5,11])
	if kind in ["ice1","hole"]:
		cracks.append([11,14, 9,15, 11,18, 6,23])
		cracks.append([13,10, 17,9, 18,6, 23,4])
		cracks.append([11,14, 15,16, 15,19, 20,23])
		cracks.append([9,15, 5,14, 0,18])
		cracks.append([17,9, 20,12, 23,12])
	for layer in 2:
		for path: Array in cracks:
			for i in range(2,path.size(),2):
				var a := Vector2(path[i-2],path[i-1])
				var b := Vector2(path[i],path[i+1])
				var steps := ceili(a.distance_to(b))
				for j in steps+1:
					var point := Vector2i(a.lerp(b,float(j)/steps).round())
					point.x += 1-layer
					if point.x < 24:
						img.set_pixelv(point,Color("e7ffff" if layer==0 else "154775"))
	if kind=="hole":
		for y in range(2,22):
			var edge := absi(12-y)/2.0
			for x in range(2+floori(edge)+y%3,22-floori(edge)-(y*2)%3):
				img.set_pixel(x,y,Color("203855" if y<10 else "294b6a"))
	cache[kind] = PixelArt.pack(img)
	return cache[kind]

## A single outlined pixel silhouette avoids frayed line joins on small
## cardinal arrows and keeps the diagonal scooter arrow equally legible.
static func arrow(heading: Vector2i) -> Texture2D:
	if not cache.has(heading):
		var img := Image.create_empty(17,17,false,Image.FORMAT_RGBA8)
		var axis := Vector2(heading).normalized()
		for rim: int in [2,0]:
			for y in 17:
				for x in 17:
					var p := Vector2(x-8,y-8)
					var along := p.dot(axis)
					var across := absf(p.dot(axis.orthogonal()))
					var stem := absf(along)<=6+rim and across<=1.4+rim
					var head := absf(along+across-6)<1.8+rim and along>=-rim and across<6+rim
					if stem or head:
						img.set_pixel(x,y,Color(COLORS["#"] if rim else COLORS.W))
		cache[heading] = PixelArt.pack(img)
	return cache[heading]
