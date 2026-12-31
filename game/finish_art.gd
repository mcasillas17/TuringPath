@tool
extends "res://game/pixel_art.gd"

const ENTRANCES := {
	"exit": preload("res://art/door.svg"),
	"lift": preload("res://art/lift.svg")
}
const FLAG_FRAMES := 18
const PULSE := [1,1,2,2,3,3,4,4,4,3,3,2,2,1,1]
static var _flags := {}
static var _lights := {}

static func flag(tick: int) -> Texture2D:
	var frame := tick%FLAG_FRAMES
	if not _flags.has(frame):
		var art := new()
		art.paint_flag(TAU*frame/FLAG_FRAMES)
		_flags[frame] = ImageTexture.create_from_image(art.image)
	return _flags[frame]

func paint_flag(phase: float) -> void:
	# Brass finial, striped shaft and weighted foot stay planted.
	oval(9,36,8,3,INK)
	oval(9,35,7,2,"a64f32")
	oval(9,34,6,2,"ffc052")
	box(5,34,9,1,"fff6ad")
	box(6,4,6,31,INK)
	box(7,4,4,30,"a44c30")
	box(7,4,3,29,"ffba44")
	box(7,5,1,27,CREAM)
	oval(9,4,4,4,INK)
	oval(9,4,3,3,"df7629")
	oval(8,3,2,2,"ffcf4e")
	box(7,2,2,2,CREAM)
	# A ripple grows from the pinned edge to the tip. The checks and hems
	# follow the same folds so the far edge moves without sliding the pattern.
	var length := 26+roundi(sin(phase))
	var badge_y := 15
	for x in range(11,13+length):
		var u := float(x-11)/(length+1)
		var wave := u*TAU*0.92-phase+0.35
		var y := 7+roundi(2.35*sqrt(u)*sin(wave))
		var shade := cos(wave)
		box(x,y-2,1,24,INK)
		if x==11 or x==12+length:
			continue
		box(x,y-1,1,22,"f79b3a" if shade<0 else "ffda70")
		var col := floori((x-12)*6.0/length)
		for row in 5:
			var light := (col+row)%2==0
			var color := CREAM if light else "343551"
			if shade < -0.25:
				color = "c4c2d4" if light else "24243e"
			elif shade>0.55:
				color = "ffffff" if light else "505275"
			box(x,y+row*4,1,4,color)
		if x==24:
			badge_y = y+9
	# Keep the little paw legible, even at the smallest board scale.
	oval(24,badge_y,8,8,INK)
	oval(24,badge_y,7,7,"ffca54")
	oval(24,badge_y,6,6,"b72a3e")
	oval(24,badge_y-1,6,5,"ed483e")
	stamp(20,badge_y-4,PAW,CREAM)

## Draw the light at the native pixel scale of the existing door or elevator.
static func draw_entrance(canvas: CanvasItem, kind: String, rect: Rect2, tick: int) -> void:
	canvas.draw_texture_rect(ENTRANCES[kind],rect,false)
	var frame := tick%40-9
	if frame<0 or frame>=PULSE.size():
		return
	var strength: int = PULSE[frame]
	var key := [kind,strength]
	if not _lights.has(key):
		var art := new()
		if kind=="exit":
			art.door_light(strength)
		else:
			art.lift_light(strength)
		_lights[key] = ImageTexture.create_from_image(art.image)
	canvas.draw_texture_rect(_lights[key],rect,false)

func door_light(strength: int) -> void:
	image = Image.create_empty(32,32,false,Image.FORMAT_RGBA8)
	# Light spills through the opening and across the sill to the right.
	var warm := Color("ffad46")
	warm.a = strength*0.17
	image.fill_rect(Rect2i(20,5,4,21),warm)
	var glow := Color("ffe483")
	glow.a = strength*0.22
	image.fill_rect(Rect2i(20,22-strength*3,3,4+strength*3),glow)
	for step in 3:
		image.fill_rect(Rect2i(20,25+step,5+step,1),glow)
	glint(15,16,maxi(0,strength-1))

func lift_light(strength: int) -> void:
	image = Image.create_empty(24,24,false,Image.FORMAT_RGBA8)
	# The down arrow lights from top to bottom, followed by the call button.
	for row in strength:
		box(8+row,1+row,8-row*2,1,"ffed86" if row==strength-1 else "ff9845")
	if strength>=3:
		box(19,11,2,2,CREAM)
	if strength==4:
		glint(20,11,1)
