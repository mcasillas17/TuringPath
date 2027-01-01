class_name FlightScene
extends "res://game/pixel_art.gd"

## A little open-cockpit plane. The whole seated Turing cel sits between
## the cockpit and its near wall. He always faces us, on both journeys.
const RED := "e33b3c"
const PEACH := "ff7950"
const RUBY := "a42b41"
const LEMON := "fff584"
const GOLD := "ffc73b"
const AMBER := "df7828"
const METAL := "484260"
const SIZE := Vector2(148,100)
const HEART := [" xxx xxx ","xxxxxxxxx","xxxxxxxxx"," xxxxxxx ","  xxxxx  ","   xxx   ","    x    "]
static var _parts := {}

static func draw(canvas: Control, progress: float, to_mexico: bool, offset := Vector2.ZERO) -> void:
	var t := clampf(progress,0.0,1.0)
	var width := canvas.size.x
	var k := minf(width/216.0,canvas.size.y/275.0)
	var sign_x := 1.0 if to_mexico else -1.0
	# Clouds drift at two depths. Keep the middle clear for the passenger.
	for i in 6:
		var u := fposmod(i*0.37-t*(1.25 if i%2 else 0.67)-i*0.023*t,1.0)
		var p := offset+Vector2((u-0.5)*sign_x*(width+140)+width*0.5,canvas.size.y*(0.29+0.38*(i%2)))
		p.y += sin(i*7.4)*23*k
		var extent := Vector2(56,15)*k*(0.85+0.16*(i%3))
		canvas.draw_texture_rect(part("cloud"),Rect2((p-extent*0.5).round(),extent),false,Color(1,1,1,0.52))
	var center := offset+position_at(canvas.size,k,t,sign_x)
	var tick := floori(t*45)
	# The prop wash follows earlier points of the actual flight path.
	for i in range(20,0,-1):
		var age := fposmod(t*44,1.0)+i
		var p := offset+position_at(canvas.size,k,t-age*0.012,sign_x)
		p.x -= sign_x*(68+age*3.2)*k
		p.y += (4+sin(age*0.56+t*8)*age*0.32)*k
		var a := maxf(0,1.0-age/21.0)
		if (tick-i)%8==0:
			var span := Vector2(9,7)*k*(0.8+a*0.2)
			canvas.draw_texture_rect(part("heart"),Rect2((p-span*0.5).round(),span),false,Color(1,1,1,a))
		else:
			var span := Vector2(5,3)*k*(0.5+a)
			canvas.draw_rect(Rect2((p-span*0.5).round(),span),Color(1.0,0.98,0.89,a))
	var rect := Rect2((center-SIZE*k*0.5).round(),SIZE*k)
	var flipped := not to_mexico
	canvas.draw_texture_rect(part("back",flipped),rect,false)
	var pose := 0
	if tick in [12,13,14,31,32,33]:
		pose = 2 if tick in [13,32] else 1
	elif tick in range(20,28):
		pose = 3
	var seat := center+Vector2(9*sign_x,-17)*k
	canvas.sitting(seat.round(),61*k,pose)
	canvas.draw_texture_rect(part("body",flipped),rect,false)
	var prop := center+Vector2(59*sign_x,5)*k
	canvas.draw_texture_rect(part("blade",flipped,floori(t*96)%6),Rect2((prop-Vector2(10,32)*k).round(),Vector2(21,65)*k),false)
	if tick%10<4:
		var light := center+Vector2(-57*sign_x,-35)*k
		canvas.draw_rect(Rect2(light.round(),Vector2(3,2)*k),Color(LEMON))

static func position_at(size: Vector2, k: float, t: float, sign_x: float) -> Vector2:
	# A brisk arrival and departure frame a longer glide past the viewer.
	var drift := 0.43*(t-0.5)
	var flyby := pow(maxf(0,(absf(t-0.5)-0.235)/0.265),2)*0.70
	var x := (drift+signf(t-0.5)*flyby)*sign_x
	var y := 0.50+0.12*cos(t*TAU)*0.44
	return size*Vector2(0.5+x,y)+Vector2.DOWN*4*k*sin(t*TAU*3)

static func part(kind: String, flipped := false, phase := 0) -> Texture2D:
	var key := [kind,flipped,phase]
	if not _parts.has(key):
		var art := new()
		art.image = Image.create_empty(int(SIZE.x),int(SIZE.y),false,Image.FORMAT_RGBA8)
		match kind:
			"body": art.body()
			"back": art.cockpit()
			"blade": art.blade(phase)
			"cloud": art.cloud()
			"heart":
				art.image = Image.create_empty(9,7,false,Image.FORMAT_RGBA8)
				art.stamp(0,0,HEART,RUBY)
				art.stamp(0,1,HEART.slice(0,5),PEACH)
				art.box(2,1,2,2,CREAM)
		if flipped:
			art.image.flip_x()
		_parts[key] = ImageTexture.create_from_image(art.image)
	return _parts[key]

func cloud() -> void:
	image = Image.create_empty(56,15,false,Image.FORMAT_RGBA8)
	for p in [[13,9,6],[21,7,10],[30,9,9],[39,10,5]]:
		oval(p[0],p[1],p[2],p[2]-3,"d9bade")
		oval(p[0]+2,p[1]-2,p[2]-1,maxi(1,p[2]-5),"ffdec5")
		box(p[0],p[1]-p[2]+3,4,2,CREAM)
	box(3,10,45,2,"f5cee0")
	box(0,13,17,1,"ffe7d0")
	box(34,8,19,1,CREAM)

func cockpit() -> void:
	# Far wing, gold instrument panel, curved glass windscreen.
	for j in 25:
		var x := 25+2*j
		box(x,24+j,31,1,INK)
		if j>1:
			box(x+4,24+j,23,1,AMBER if j<18 else RUBY)
			box(x+7,24+j,15,1,GOLD)
			if j in [4,5,8,9]:
				box(x+4,24+j,23,1,RED)
	oval(82,46,29,12,INK)
	oval(82,46,27,10,AMBER)
	oval(82,47,26,9,METAL)
	for j in 18:
		var w := 4+roundi(14*sqrt(float(j)/17))
		box(103,27+j,w,1,INK)
		if j>2:
			box(105,27+j,w-4,1,"50c9ea")
			box(105,27+j,3,1,"a3f6fa")
	stamp(109,34,["   xx","  xx "," xx  ","xx   "],CREAM)

func body() -> void:
	# Swept tail with a paw crest and matching horizontal stabilizer.
	for j in 38:
		var x := 7+floori(j*0.2)
		var span := 17+floori(j*0.64)
		box(x,15+j,span,1,INK)
		if j>1:
			box(x+2,15+j,span-4,1,RUBY)
			box(x+3,15+j,span-8,1,PEACH if j<5 else RED)
			if j in [5,6,7]:
				box(x+2,15+j,span-4,1,GOLD)
	oval(23,33,10,10,INK)
	oval(23,33,8,8,GOLD)
	stamp(18,29,PAW,RUBY)
	for j in 10:
		var x := 1+j
		box(x,45+j,34,1,INK)
		if j>1 and j<8:
			box(x+3,45+j,28,1,LEMON if j<4 else AMBER)
	# Taper the fuselage at the tail, rounding it off near the spinner.
	for x in range(14,128):
		var u := float(x-14)/114
		var top := 46-roundi(5*u)-roundi(4*sin(u*PI))
		if x in range(54,107):
			top += roundi(9*sin((x-54)*PI/52))
		var base := 53+roundi(21*sin(u*PI*0.80))
		if x>117:
			top += roundi(pow(float(x-117)/10,2)*10)
			base -= roundi(pow(float(x-117)/10,2)*8)
		box(x,top,1,base-top,INK)
		if x<126:
			box(x,top+2,1,base-top-4,RUBY)
			box(x,top+2,1,base-top-6,RED)
			box(x,top+2,1,2,PEACH)
		if x>19 and x<117:
			var stripe := 48+roundi(6*u)
			box(x,stripe,1,4,GOLD)
			box(x,stripe,1,2,LEMON)
		if x>46 and x<115:
			box(x,base-5,1,3,METAL)
	# Brass engine fairing, cylinder vents and a small heart on the cowling.
	box(114,40,7,28,INK)
	box(116,41,3,25,GOLD)
	box(116,43,3,5,LEMON)
	for i in 3:
		box(104+3*i,57,2,6,RUBY)
		box(104+3*i,57,2,4,INK)
	stamp(99,44,HEART,CREAM)
	box(125,52,9,7,INK)
	box(125,54,9,2,"9799ac")
	# The near wing has an ivory leading edge and two red racing stripes.
	for j in 30:
		var x := 65-roundi(1.42*j)
		var span := 39-floori(j*0.36)
		box(x,63+j,span,1,INK)
		if j>1 and j<27:
			box(x+4,63+j,span-8,1,AMBER)
			box(x+8,63+j,span-12,1,GOLD)
			box(x+span-9,63+j,5,1,LEMON)
			if j in [16,17,20,21,22,23]:
				box(x+4,63+j,span-8,1,RED)
	box(32,92,9,2,RUBY)

func blade(phase: int) -> void:
	image = Image.create_empty(21,65,false,Image.FORMAT_RGBA8)
	var axis := Vector2(sin(PI*phase/6)*5.0,cos(PI*phase/6)*29.0)
	for i in range(-29,30):
		var pos := Vector2i((Vector2(10,32)+axis*i/29.0).round())
		oval(pos.x,pos.y,3,3,INK)
	for i in range(-29,30):
		var pos := Vector2i((Vector2(10,32)+axis*i/29.0).round())
		oval(pos.x,pos.y,1,2,GOLD if absi(i)>23 else METAL)
	oval(10,32,6,7,INK)
	oval(11,32,4,5,RED)
	oval(11,30,3,2,PEACH)
	box(11,29,2,1,CREAM)
