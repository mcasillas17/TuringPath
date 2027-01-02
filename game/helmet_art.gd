@tool
extends "res://game/pixel_art.gd"

## Open-face racing lid. Registration is measured from the planted foot,
## in the same 144-unit pose sheet as the preview. Ears sit outside the shell.
# Each entry is (horizontal offset, brow height, width).
const REAR := [Vector3(7,90,50),Vector3(6,113,49),Vector3(5,121,47),Vector3(7,108,48)]
const SIDE := [Vector3(10,91,46),Vector3(6,111,46),Vector3(9,108,45),Vector3(7,104,47)]
const ACROSS := [Vector3(10,92,47),Vector3(10,104,46),Vector3(9,97,47),Vector3(10,99,46)]
# The approaching poses are distinct drawings. Both tilt toward the blue eye.
const FRONT_R := [Vector3(13,78,61),Vector3(11,95,61),Vector3(9,100,62),Vector3(8,94,62)]
const FRONT_L := [Vector3(-8,78,61),Vector3(-8,92,61),Vector3(-9,97,62),Vector3(-10,89,62)]
const ANGLE_R := [Vector3(20,77,61),Vector3(17,98,59),Vector3(14,102,60),Vector3(15,93,61)]
const ANGLE_L := [Vector3(-20,76,61),Vector3(-17,85,59),Vector3(-15,88,59),Vector3(-19,87,60)]
const BROW := Vector2(22.5,22.5)
static var _caps := {}

static func sprite(view: String, degrees: int) -> Texture2D:
	var key := [view,degrees]
	if not _caps.has(key):
		var art := new()
		art.image=Image.create_empty(45,38,false,Image.FORMAT_RGBA8)
		art.paint(view,degrees)
		_caps[key]=pack(art.image)
	return _caps[key]

# Rasterize once on the pixel grid. The stripe, pins and visor all follow
# the same head angle, pivoting around the white blaze between his eyes.
func paint(view: String, degrees: int) -> void:
	var side := view=="side"
	var rear := view=="rear"
	var angle := deg_to_rad(-degrees)
	var stripe := 7.0 if side else 0.0
	for j in image.get_height():
		for i in image.get_width():
			var point := (Vector2(i+0.5,j+0.5)-BROW).rotated(angle)
			var x := point.x
			var y := point.y
			var u := absf(x)
			var radius := Vector2(x,(y-0.2)*1.21).length()
			var hem := y-1.2*pow(u/16.0,2.0)
			var flap := clampf((u-12.0)*1.26,0.0,5.0) if not side or x<0 else 0.0
			# Cut away the shell at both ear roots. The ears and the tuft
			# above each remain part of the original dog sprite.
			var ear := Vector2(u-17.2,y+13.2).length() if view=="front" else 99.0
			if radius>18.6 or hem>flap or ear<7.4:
				continue
			var shade := INK
			if radius<17.25 and hem<flap-1.25 and ear>8.6:
				shade="eb382a"
				if x>8 or hem>-7:
					shade="a92336"
				elif radius>15:
					shade="ff8743"
				elif x<-4 and radius>13 and y<-6:
					shade=CREAM
				if absf(x-stripe)<3.2 and hem<-4:
					shade=CREAM if absf(x-stripe)<2 else "ffbf47"
				if hem>=-5.8 and hem<-1 and (rear or (side and x<0)):
					shade=CREAM if (floori(x/2.5)+floori(hem/2.5))%2==0 else INK
				elif hem>=-5 and u<15:
					shade=INK
					if hem>=-3.9 and hem<-1.1:
						shade="56c5db" if hem<-2.75 else "1b4869"
						if x<-5 and x>-11 and hem<-2.75:
							shade="b5f4ed"
			if not rear:
				var pin := Vector2(x+1.0 if side else u-14.4,hem+1.95).length()
				if pin<2.8:
					shade=INK if pin>1.65 else ("fff9dc" if hem<-3.1 else "ffbb30")
			image.set_pixel(i,j,Color(shade))

static func draw(canvas: CanvasItem, foot: Vector2, factor: float, fit: Vector3, view: String, degrees: int, mirror := false) -> void:
	var k := factor*fit.z/37.0*1.09
	var brow := foot+Vector2(-fit.x if mirror else fit.x,-fit.y)*factor
	var tex := sprite(view,degrees)
	var dest := Rect2((brow-BROW*k).round(),tex.get_size()*k)
	if mirror:
		dest.size.x*=-1
	canvas.draw_texture_rect(tex,dest,false)

static func seated(canvas: CanvasItem, foot: Vector2, d: float, frame: int) -> void:
	var tilt := frame==3
	var fit := Vector3(1.4,103,54) if tilt else Vector3(4.3,104,54)
	draw(canvas,foot,d/144.0,fit,"front",-21 if tilt else -12)

static func jump(canvas: CanvasItem, foot: Vector2, d: float, delta: Vector2, phase: int, turn: bool, profile: bool) -> void:
	var steep := absf(delta.y)>absf(delta.x)
	var left := delta.x<=0
	var fit: Vector3
	var view := "front"
	var angle := -11
	if turn:
		fit=Vector3(17,86,53)
		angle=-21
	elif delta.y>0:
		var poses := (FRONT_L if left else FRONT_R) if steep else (ANGLE_L if left else ANGLE_R)
		draw(canvas,foot,d/144.0,poses[phase],"front",angle)
		return
	elif delta.y<0 and steep and not profile:
		fit=REAR[phase]
		view="rear"
	else:
		fit=(ACROSS if delta.y==0 and not left else SIDE)[phase]
		view="side"
		angle=-18 if delta.y<0 else -7
	draw(canvas,foot,d/144.0,fit,view,angle,left)
