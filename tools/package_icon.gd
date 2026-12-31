extends SceneTree

## Render the launcher's portrait from Turing's resting pose and starter
## accessory. Only run this script when the source art changes.
const Bandana := preload("res://game/bandana.gd")

func _initialize() -> void:
	var dog := Image.load_from_file("res://art/turing-idle.png")
	var frame: Rect2i = Bandana.NECK[Vector2i.ZERO].grow(4)
	var scarf := Bandana.cloth(dog,frame,"home").get_image()
	# A few dark stitches in the underlying winter scarf show through at
	# launcher scale. Cover only gaps surrounded by the printed fabric.
	for y in range(1,frame.size.y-1):
		for x in range(1,frame.size.x-1):
			if scarf.get_pixel(x,y).a == 0 and scarf.get_pixel(x,y-1).a > 0 and scarf.get_pixel(x,y+1).a > 0:
				scarf.set_pixel(x,y,scarf.get_pixel(x,y-1))
	dog.blend_rect(scarf,Rect2i(Vector2i.ZERO,frame.size),frame.position)
	var icon := Image.create_empty(320,320,false,Image.FORMAT_RGBA8)
	for y in 80:
		for x in 80:
			var p := Vector2i(x,y)
			var halo := p.distance_to(Vector2i(40,36))
			var shade := "ffd253" if halo<38 else "ffb33c"
			if halo<33:
				shade = "ffe97f"
			elif halo>=46:
				shade = "ff923c"
			icon.fill_rect(Rect2i(p*4,Vector2i(4,4)),Color(shade))
	for p: Vector2i in [Vector2i(28,182),Vector2i(78,38),Vector2i(288,191),Vector2i(258,244)]:
		for delta in range(-3,4):
			var reach := maxi(0,2-absi(delta))
			icon.fill_rect(Rect2i(p.x-reach*5,p.y+delta*5,5+reach*10,5),Color("fffce0"))
	icon.blend_rect(dog,Rect2i(16,0,320,298),Vector2i(0,22))
	icon.convert(Image.FORMAT_RGB8)
	icon.resize(1024,1024,Image.INTERPOLATE_NEAREST)
	quit(icon.save_png("res://art/app-icon.png"))
