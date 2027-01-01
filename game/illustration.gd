@tool
extends Control

## Complete, independently illustrated poses. Coordinates register each cel by its paws.
const Bandana := preload("res://game/bandana.gd")
var outfit := "snow"
static var _hop_right: Texture2D
static var _hop_left: Texture2D
static var _hop_down: Texture2D
static var _bg: Texture2D
const PixelArt := preload("res://game/pixel_art.gd")
const FetchArt := preload("res://game/fetch_art.gd")
const GardenArt := preload("res://game/garden_art.gd")
const FinishArt := preload("res://game/finish_art.gd")
# All seated drawings use the same canvas, with the paws at (165,376).
# Only the eyes, tilted head or tail differ from the resting cel. Register
# these once at source resolution so the artwork never shimmers at tile size.
const SEATED := Rect2i(0,0,344,390)
const PAWS := Vector2i(165,376)
const IDLE_ROOTS := [
	Vector2i(165,376), Vector2i(479,376), Vector2i(793,376), Vector2i(1106,376),
	Vector2i(165,794), Vector2i(480,794), Vector2i(792,794), Vector2i(1106,794),
	Vector2i(165,1211), Vector2i(478,1211), Vector2i(789,1211), Vector2i(1105,1211)]
# Pass behind the haunches before swinging out to the other side.
const WAG_SWEEP := [7,6,5,4,5,6,7,9,10,11,10,9,8]
static var _idle_atlas: ImageTexture
static var _seated: Array[Texture2D] = []
# Each row follows one heading through crouch, push off, tuck and reach.
# Rectangles measure the visible drawings, excluding the transparent gutters.
# The side sheets also provide a three-quarter turn between sitting and hopping.
const TURN_RIGHT := Rect2(35,993,243,248)
const TURN_LEFT := Rect2(43,975,259,249)
const RIGHT_POSES := [
	[Rect2(33,66,249,237), Rect2(344,28,255,278), Rect2(667,7,238,258), Rect2(949,29,277,275)],
	[Rect2(31,379,255,233), Rect2(330,339,267,273), Rect2(647,323,258,225), Rect2(947,342,284,266)],
]
const LEFT_POSES := [
	[Rect2(43,31,264,249), Rect2(362,5,239,265), Rect2(660,4,244,257), Rect2(969,45,259,267)],
	[Rect2(44,351,262,233), Rect2(366,325,248,260), Rect2(667,325,245,222), Rect2(973,352,256,258)],
]
const ACROSS_POSES := [Rect2(32,686,254,238), Rect2(330,649,270,262), Rect2(647,636,258,211), Rect2(949,658,279,256)]
const DOWN_POSES := [
	[Rect2(13,68,296,233), Rect2(328,18,277,276), Rect2(634,8,286,245), Rect2(937,31,304,266)],
	[Rect2(15,378,282,234), Rect2(331,330,268,264), Rect2(643,317,260,237), Rect2(954,341,268,274)],
	[Rect2(34,691,268,235), Rect2(344,642,259,256), Rect2(658,633,251,225), Rect2(956,660,285,263)],
	[Rect2(14,1009,292,230), Rect2(326,963,279,239), Rect2(633,952,276,218), Rect2(939,979,302,262)],
]
const PAW_LIFT := [0.0, 0.022, 0.132, 0.0]
const LOOK_SECONDS := 0.15
const TURN_SECONDS := 0.16
enum View { HEADING, PROFILE, THREE_QUARTER }
const INK := Color("#322333")
const PAPER := Color("#fff6d9")
const RIM := Color("#f8c35e")
const BROWN := Color("#9d5432")
const PAW := ["  ## ##  ","  ## ##  ","##     ##","##  #  ##","   ###   ","  #####  ","  #####  "]

func box(r: Rect2, color: Color) -> void:
	draw_rect(r, color)

func centered(c: Vector2, span: Vector2) -> Rect2:
	return Rect2(c - span * 0.5, span)

static var _paw_cache := {}

func paw(c: Vector2, w: float, tint: Color) -> void:
	var d := maxf(1.0, floorf(w/9.0))
	if not _paw_cache.has("paw"):
		var img := Image.create_empty(9,7,false,Image.FORMAT_RGBA8)
		for y in PAW.size():
			for x in PAW[y].length():
				if PAW[y][x] == "#":
					img.set_pixel(x,y,Color.WHITE)
		_paw_cache["paw"] = PixelArt.pack(img)
	var span := Vector2(9,7)*d
	draw_texture_rect(_paw_cache["paw"],Rect2((c-span*0.5).round(),span),false,tint)

func shadow(foot: Vector2, radius: float, alpha: float = 0.25) -> void:
	var span := Vector2(radius*2.0,radius*0.46)
	draw_texture_rect(PixelArt.shadow_sprite(),Rect2(foot-span*0.5,span),false,Color(0.16,0.10,0.16,alpha))

static func prepare_idle() -> void:
	var idle_tex: Texture2D = load("res://art/turing-idle.png")
	var atlas := idle_tex.get_image()
	if atlas.is_compressed():
		atlas.decompress()
	var rest := atlas.get_region(SEATED)
	# The tail starts curled around his left side. Cel 7 shows the same
	# haunch with the tail behind him, ready for the right-hand sweep.
	var wag := rest.duplicate() as Image
	var tucked := Rect2i(32,175,64,207)
	wag.blit_rect(atlas,Rect2i(tucked.position+IDLE_ROOTS[7]-PAWS,tucked.size),tucked.position)
	# Pack all 12 registered cels into one shared ImageTexture so turing-idle.png
	# does not stay resident in VRAM and portrait/button frames share 1 texture bind.
	var packed := Image.create_empty(SEATED.size.x*4,SEATED.size.y*3,false,Image.FORMAT_RGBA8)
	for i in IDLE_ROOTS.size():
		var cel := (wag if i >= 4 else rest).duplicate() as Image
		var offset: Vector2i = IDLE_ROOTS[i]-PAWS
		var changes: Array[Rect2i] = []
		if i in [1,2]:
			changes = [Rect2i(122,79,52,65),Rect2i(198,73,53,60)]
		elif i == 3:
			changes = [Rect2i(32,0,275,210)]
		elif i in [4,5,6]:
			changes = [Rect2i(254,175,86,207)]
		elif i >= 8:
			changes = [Rect2i(0,175,96,207)]
		for area in changes:
			cel.blit_rect(atlas,Rect2i(area.position+offset,area.size),area.position)
		var dst := Vector2i((i%4)*SEATED.size.x,floori(i/4.0)*SEATED.size.y)
		packed.blit_rect(cel,SEATED,dst)
	_idle_atlas = ImageTexture.create_from_image(packed)
	for i in IDLE_ROOTS.size():
		var at := AtlasTexture.new()
		at.atlas = _idle_atlas
		at.region = Rect2((i%4)*SEATED.size.x,floori(i/4.0)*SEATED.size.y,SEATED.size.x,SEATED.size.y)
		_seated.append(at)

func sitting(c: Vector2, d: float, frame: int) -> void:
	if _seated.is_empty():
		prepare_idle()
	var scale_factor := d * 0.89/372.0
	var foot := c+Vector2(0,d*0.445)
	shadow(foot,d*0.34)
	var target := Rect2((foot-Vector2(PAWS)*scale_factor).round(),Vector2(SEATED.size)*scale_factor)
	draw_texture_rect(_seated[frame],target,false)
	Bandana.draw(self,_seated[0],Rect2(SEATED),target,outfit)

func item(kind: String, c: Vector2, d: float, style := 0, phase := 0) -> void:
	if kind=="ball":
		shadow(c+Vector2.DOWN*d*0.23,d*0.21,0.18)
		draw_texture_rect(FetchArt.ball(style,phase),centered(c,Vector2.ONE*d*0.54),false)
	elif kind=="block" or kind=="bush":
		shadow(c+Vector2.DOWN*d*0.37,d*(0.34 if kind=="bush" else 0.26),0.19)
		draw_texture_rect(GardenArt.sprite(kind,style,phase),centered(c,Vector2.ONE*d*0.89),false)
	elif kind=="flag":
		shadow(c+Vector2(-0.25,0.39)*d,d*0.20,0.18)
		draw_texture_rect(FinishArt.flag(phase),centered(c,Vector2.ONE*d*0.93),false)
	elif kind=="exit" or kind=="lift":
		FinishArt.draw_entrance(self,kind,centered(c,Vector2.ONE*d*0.83),phase)

func landscape(pane: int) -> void:
	if _bg == null:
		_bg = load("res://art/marymoor-route.png")
	var region := Vector2(508,1020)
	var src := size/maxf(size.x/region.x,size.y/region.y)
	var corner := Vector2(512*pane+2,2)+(region-src)*Vector2(0.5,0.36)
	draw_texture_rect_region(_bg,Rect2(Vector2.ZERO,size),Rect2(corner,src))

func hop_pose(delta: Vector2, foot: Vector2, d: float, phase: int, view := View.HEADING) -> void:
	var steep := absf(delta.y) > absf(delta.x)
	var right := delta.x > 0
	var sheet: Texture2D
	if delta.y > 0 and view != View.THREE_QUARTER and not (delta.y == 0 and right):
		if _hop_down == null:
			_hop_down = load("res://art/turing-hop-down.png")
		sheet = _hop_down
	elif right:
		if _hop_right == null:
			_hop_right = load("res://art/turing-hop-right.png")
		sheet = _hop_right
	else:
		if _hop_left == null:
			_hop_left = load("res://art/turing-hop-left.png")
		sheet = _hop_left
	var src: Rect2
	if view == View.THREE_QUARTER:
		src = TURN_RIGHT if right else TURN_LEFT
	elif delta.y == 0 and right:
		src = ACROSS_POSES[phase]
	elif delta.y > 0:
		var row := 1 if steep else 0
		src = DOWN_POSES[row if right else 3-row][phase]
	else:
		var row := 0 if steep and view != View.PROFILE else 1
		src = (RIGHT_POSES if right else LEFT_POSES)[row][phase]
	# Keep his weight centered over the shadow even with the tail trailing.
	var anchor := Vector2(src.size.x * (0.565 if right else 0.435),src.size.y)
	var k := d*0.86/278.0
	var paws := foot - Vector2(0,d * PAW_LIFT[phase])
	var margin := Vector2.ONE*3
	var target := Rect2((paws-(anchor+margin)*k).round(),src.grow(3).size*k)
	draw_texture_rect_region(sheet,target,src.grow(3))
	Bandana.draw(self,sheet,src,target.grow(-3*k),outfit)

func on_ground(c: Vector2, d: float, direction: Vector2i, age: float, idle: int = 0) -> void:
	if direction == Vector2i.ZERO or age >= LOOK_SECONDS + TURN_SECONDS:
		sitting(c,d,idle)
		return
	var view := View.HEADING
	if age >= LOOK_SECONDS:
		var turning_from_back := direction.y == -2 and age < LOOK_SECONDS + TURN_SECONDS * 0.5
		view = View.PROFILE if turning_from_back else View.THREE_QUARTER
	var foot := c + Vector2.DOWN*d*0.445
	shadow(foot,d*0.34)
	hop_pose(Vector2(direction),foot,d,0,view)

func board_hop(start: Vector2, end: Vector2, d: float, t: float, show_trail := true) -> void:
	if t < 0.05:
		sitting(start,d,0)
		return
	# Touch down at the end of the flight. Only LOOK_SECONDS holds the pose.
	var u := clampf((t-0.28)/0.72,0,1)
	var height := 4.0*u*(1.0-u)
	var ground := start.lerp(end,u) + Vector2(0,d*0.445)
	var foot := ground-Vector2(0,height*d*0.34)
	# A fading L on the ground explains the rule while the dog jumps directly.
	var across := end-start
	if show_trail:
		landing_trail(start,end,d,t,u)
	shadow(ground,d*(0.34-0.13*height),0.25-0.11*height)
	var phase := 0
	if t >= 0.28 and t < 1.0:
		phase = 1 if t < 0.47 else (2 if t < 0.78 else 3)
	var view := View.HEADING
	if t < 0.12:
		view = View.THREE_QUARTER
	elif t < 0.20:
		view = View.PROFILE
	hop_pose(across,foot,d,phase,view)

func landing_trail(start: Vector2, end: Vector2, d: float, t: float, u: float) -> void:
	var across := end-start
	var elbow := Vector2(end.x,start.y) if absf(across.x)>absf(across.y) else Vector2(start.x,end.y)
	for i in range(1,15):
		var f := i/15.0
		var fade := clampf((u-f)*6.0,0,1)*(1.0-smoothstep(0.72,0.97,t))
		var point := start.lerp(elbow,f*1.5) if i<=10 else elbow.lerp(end,(i-10)/5.0)
		box(centered(point,Vector2.ONE*d*0.073),Color(0.21,0.14,0.16,fade*0.48))
		box(centered(point,Vector2.ONE*d*0.047),Color(1.0,1.0,0.86,fade))

func lift_passenger(deck: Vector2, k: float, t: float) -> void:
	var d := 56.0*k
	var seat := deck - Vector2.DOWN*d*0.445
	var span := Vector2.RIGHT * 80.0*k
	if t < 0.24:
		board_hop(seat-span,seat,d,t/0.24,false)
	elif t < 0.33:
		on_ground(seat,d,Vector2i.RIGHT,(LOOK_SECONDS+TURN_SECONDS)*(t-0.24)/0.09)
	elif t < 0.74:
		var frames := [0,0,1,2,1,0]+WAG_SWEEP+[0]
		var index := clampi(floori((t-0.33)*frames.size()/0.41),0,frames.size()-1)
		sitting(seat,d,frames[index])
	elif t < 0.97:
		board_hop(seat,seat+span,d,(t-0.74)/0.23,false)
	else:
		on_ground(seat+span,d,Vector2i.RIGHT,0.0)

func lift_scene(t: float) -> void:
	# Cross-section of the building. The cab and its passenger move together.
	box(Rect2(Vector2.ZERO,size),Color("#26293f"))
	var k := minf(size.x/224.0,size.y/220.0)
	var center := size*0.5
	var floor_y := lerpf(-11.0,94.0,smoothstep(0.28,0.71,t))
	for i in range(-3,4):
		var y := i*40.0
		box(Rect2(center+Vector2(-44,y)*k,Vector2(88,38)*k),Color("#36425d"))
		for sign_x in [-1,1]:
			box(Rect2(center+Vector2(sign_x*42-2,y)*k,Vector2(4,40)*k),Color("#778499"))
			box(Rect2(center+Vector2(sign_x*36-2,y+15)*k,Vector2(4,5)*k),RIM)
	for i in 2:
		var x := -49.0 if i == 0 else 49.0
		var y := -11.0 if i == 0 else 94.0
		var room := Rect2(0,center.y+(y-93)*k,center.x+x*k,93*k) if i==0 else Rect2(center.x+x*k,center.y+(y-93)*k,center.x-x*k,93*k)
		box(room,Color("#c68051"))
		box(Rect2(room.position+Vector2.DOWN*6*k,Vector2(room.size.x,64*k)),Color("#ffda8b"))
		box(Rect2(room.position+Vector2.DOWN*93*k,Vector2(room.size.x,8*k)),BROWN)
		box(Rect2(room.position+Vector2.DOWN*93*k,Vector2(room.size.x,3*k)),RIM)
		var lamp := center + Vector2(x*1.5,y-54)*k
		box(centered(lamp,Vector2(13,18)*k),INK)
		box(centered(lamp,Vector2(9,14)*k),PAPER)
	var deck := center+Vector2.DOWN*floor_y*k
	for x in [-19,19]:
		box(Rect2(deck.x+x*k,0,3*k,deck.y-77*k),Color("#adb4b2"))
	box(Rect2(deck+Vector2(-50,-92)*k,Vector2(100,100)*k),INK)
	box(Rect2(deck+Vector2(-46,-88)*k,Vector2(92,88)*k),BROWN)
	box(Rect2(deck+Vector2(-43,-78)*k,Vector2(86,75)*k),Color("#fbbb69"))
	box(Rect2(deck+Vector2(-42,-75)*k,Vector2(84,55)*k),PAPER)
	box(Rect2(deck+Vector2(-50,0)*k,Vector2(100,4)*k),RIM)
	box(Rect2(deck+Vector2(-51,-94)*k,Vector2(102,7)*k),RIM)
	var gate := smoothstep(0.235,0.32,t) - smoothstep(0.67,0.75,t)
	for sign_x in [-1,1]:
		box(Rect2(deck+Vector2(sign_x*45-2,-85)*k,Vector2(4,85)*k),Color("#985234"))
		if gate>0:
			box(Rect2(deck+Vector2(sign_x*39-3,-85)*k,Vector2(6,85*gate)*k),Color("#95573c"))
	lift_passenger(deck,k,t)
