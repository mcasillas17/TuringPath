extends SceneTree

## Render the launcher's portrait from Turing's resting pose and starter
## accessory. Only run this script when the source art changes.
const Bandana := preload("res://game/bandana.gd")

func _initialize() -> void:
	var dog := Image.load_from_file("res://art/turing-idle.png")
	var frame: Rect2i = Bandana.NECK[Vector2i.ZERO].grow(4)
	var scarf := Bandana.cloth(dog,frame,"home").get_image()
	# Clean any remaining horizontal or vertical 1-2px gaps and residual teal
	# stitches from the original turquoise scarf so the red heart reads solidly.
	for pass_i in 3:
		var filled := scarf.duplicate() as Image
		for y in range(1,frame.size.y-1):
			for x in range(1,frame.size.x-1):
				if scarf.get_pixel(x,y).a == 0:
					var count := 0
					var sample := Color.TRANSPARENT
					for offset: Vector2i in [Vector2i(-1,0),Vector2i(1,0),Vector2i(0,-1),Vector2i(0,1)]:
						var n := scarf.get_pixel(x+offset.x,y+offset.y)
						if n.a > 0.5:
							count += 1
							sample = n
					if count >= 2:
						filled.set_pixel(x,y,sample)
		scarf = filled
	dog.blend_rect(scarf,Rect2i(Vector2i.ZERO,frame.size),frame.position)
	# Catch any stray exposed turquoise pixel inside the neck window.
	for y in range(frame.position.y+2,frame.end.y-2):
		for x in range(frame.position.x+2,frame.end.x-2):
			var c := dog.get_pixel(x,y)
			if c.a > 0.5 and c.b > c.r + 0.08 and c.g > c.r + 0.08:
				dog.set_pixel(x,y,Bandana.FABRIC["home"][0])
	# Trim dark semi-transparent cutout fringe on Turing's silhouette edges.
	for y in range(0,305):
		for x in range(16,336):
			var c := dog.get_pixel(x,y)
			if c.a > 0.0 and c.a < 0.72:
				dog.set_pixel(x,y,Color.TRANSPARENT)
	var icon := Image.create_empty(320,320,false,Image.FORMAT_RGBA8)
	var sun_center := Vector2(160,148)
	for y in 320:
		for x in 320:
			var dist := Vector2(x,y).distance_to(sun_center)/210.0
			var c: Color
			if dist < 0.45:
				c = Color("fff09a").lerp(Color("ffd962"),dist/0.45)
			elif dist < 0.80:
				c = Color("ffd962").lerp(Color("ffad3e"),(dist-0.45)/0.35)
			else:
				c = Color("ffad3e").lerp(Color("ef8433"),clampf((dist-0.80)/0.35,0.0,1.0))
			icon.set_pixel(x,y,c)
	# Soft grounded contact shadow beneath Turing's paws.
	for y in range(282,306):
		for x in range(62,258):
			var d := Vector2((x-160)/92.0,(y-294)/11.0).length()
			if d < 1.0:
				var base := icon.get_pixel(x,y)
				icon.set_pixel(x,y,base.lerp(Color("9d4c24"),0.28*(1.0-d*d)))
	# Crisp 4-point pixel sparkles matched to Turing's outline scale.
	for spec: Array in [[32,186,10],[74,40,12],[286,192,10],[258,244,8]]:
		var cx: int = spec[0]
		var cy: int = spec[1]
		var arm: int = spec[2]
		for dy in range(-arm,arm+1):
			var w := maxi(1,roundi((1.0-absf(dy)/float(arm+1))*3.0))
			icon.fill_rect(Rect2i(cx-w,cy+dy,w*2,1),Color("fffde6"))
		for dx in range(-arm,arm+1):
			var h := maxi(1,roundi((1.0-absf(dx)/float(arm+1))*3.0))
			icon.fill_rect(Rect2i(cx+dx,cy-h,1,h*2),Color("fffde6"))
	icon.blend_rect(dog,Rect2i(16,0,320,298),Vector2i(0,18))
	icon.convert(Image.FORMAT_RGB8)
	icon.resize(1024,1024,Image.INTERPOLATE_LANCZOS)
	quit(icon.save_png("res://art/app-icon.png"))
