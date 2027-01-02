extends SceneTree

## Render the actual sprite at a fixed size, independent of the desktop scaling.
## Turing should face the landing without changing his scale or his resting pose.
const Rules := preload("res://core/rules.gd")
class Pose extends "res://game/illustration.gd":
	var t := -1.0
	var direction := Vector2i(2,-1)

	func _draw() -> void:
		var center := Vector2(192,256)
		var offset := Vector2(direction) * 64
		if t == -20.0:
			item("ball",center,128)
		elif t < 0:
			sitting(center,128,int(-t)-1)
		elif t > 1.0:
			on_ground(center+offset,128,direction,t-1.0)
		else:
			board_hop(center-offset,center+offset,128,t)

var pose := Pose.new()
var surface := SubViewport.new()
var failures := 0

func check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL  ",what)

func _initialize() -> void:
	call_deferred("sample")

func render(t: float, direction := Vector2i(2,-1)) -> Image:
	pose.t = t
	pose.direction = direction
	await process_frame
	pose.queue_redraw()
	await RenderingServer.frame_post_draw
	return surface.get_texture().get_image()

func silhouette(image: Image) -> Rect2i:
	# Measure the largest solid shape so the trail and shadow don't affect the bounds.
	var pixels := BitMap.new()
	pixels.create_from_image_alpha(image,0.9)
	var rect := Rect2i()
	for outline in pixels.opaque_to_polygons(Rect2i(Vector2i.ZERO,image.get_size()),0.5):
		var candidate := Rect2i(Vector2i(outline[0]),Vector2i.ZERO)
		for p: Vector2 in outline:
			candidate = candidate.expand(Vector2i(p))
		if candidate.get_area() > rect.get_area():
			rect = candidate
	return rect

func sample() -> void:
	surface.size = Vector2i(384,512)
	surface.transparent_bg = true
	surface.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(surface)
	surface.add_child(pose)
	pose.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var idle := silhouette(await render(-1))
	check(idle.size.y > 90,"Reference pose visible")
	var ball := silhouette(await render(-20))
	check(ball.size.x in range(62,70),"Fetch ball occupies about half the tile, got %d px" % ball.size.x)
	var poses := []
	for step: Vector2i in Rules.STEPS:
		var offset := step*64
		check(silhouette(await render(0,step)) == Rect2i(idle.position-offset,idle.size),"Start seated %s" % step)
		var arrival := await render(0.98,step)
		var landed := await render(1,step)
		check(arrival.get_data()!=landed.get_data(),"Reach until touchdown %s" % step)
		check(silhouette(landed) != Rect2i(idle.position+offset,idle.size),"Stay facing landing %s" % step)
		var hold := await render(1.14,step)
		check(hold.get_data() == landed.get_data(),"Still facing landing at 0.14 seconds %s" % step)
		var pivot := await render(1.16,step)
		check(pivot.get_data() != hold.get_data(),"Turn through an intermediate pose %s" % step)
		check(silhouette(await render(1.32,step)) == Rect2i(idle.position+offset,idle.size),"Return to idle %s" % step)
		var air := await render(0.64,step) # halfway between launch (0.28) and touchdown
		var bounds := silhouette(air)
		check(bounds.size.y >= idle.size.y*0.68 and bounds.size.x <= idle.size.x*1.45,"Compact profile %s" % step)
		check(bounds.end.y < idle.end.y - 20,"Airborne %s" % step)
		# In a rear view the tan legs dominate the small patch of cheek.
		# The pink tongue stays at the muzzle in all eight flight drawings.
		var muzzle_offset := Vector2i.ZERO
		var count := 0
		for y in range(bounds.position.y,bounds.end.y):
			for x in range(bounds.position.x,bounds.end.x):
				var pixel := air.get_pixel(x,y)
				if pixel.a>0.9 and pixel.r-pixel.g>0.22 and pixel.b>0.34 and pixel.g>0.33 and pixel.b>pixel.g*0.88 and pixel.r>0.79:
					muzzle_offset += Vector2i(x,y) - bounds.get_center()
					count += 1
		check(count >= 5 and muzzle_offset.sign() == step.sign(),"Facing the landing %s" % step)
		var sprite := air.get_region(bounds).get_data()
		check(sprite not in poses,"Distinct pose for %s" % step)
		poses.append(sprite)
	for frames: Array in [pose.LEFT_POSES[0],pose.LEFT_POSES[1],pose.RIGHT_POSES[0],pose.RIGHT_POSES[1],pose.ACROSS_POSES,pose.DOWN_POSES[0],pose.DOWN_POSES[1],pose.DOWN_POSES[2],pose.DOWN_POSES[3],[pose.TURN_LEFT,pose.TURN_RIGHT]]:
		for cel: Rect2 in frames:
			check(pose.Bandana.NECK.has(Vector2i(cel.position)),"Bandana registered on %s" % cel)
	var colors := {}
	for costume: String in ["snow","home","park",pose.Bandana.RACING]:
		pose.outfit = costume
		var rest := await render(-1)
		var chest := Rect2i(178,263,34,23)
		var still := Rect2i(171,200,43,105)
		var fixed := true
		for i in range(1,12):
			var idle_frame := await render(-1-i)
			var region := chest if i < 4 else still
			fixed = fixed and idle_frame.get_region(region).get_data() == rest.get_region(region).get_data()
			check(idle_frame.get_data() != rest.get_data(),"Idle motion still visible for %s, frame %d" % [costume,i])
		check(fixed,"Bandana stays still through blinks, tilts and wags, face stays still while wagging in " + costume)
		var look := []
		for time in [-1.0,0.64,1.0,1.18]:
			var frame := await render(time,Vector2i(2,1))
			look.append(frame.get_data())
		colors[costume] = look
	for i in 4:
		check(colors[pose.Bandana.RACING][i]!=colors.home[i],"Racing helmet and checks on pose %s" % i)
		check(colors.home[i]!=colors.snow[i] and colors.park[i]!=colors.snow[i] and colors.park[i]!=colors.home[i],"Distinct outfit on pose %s" % i)
	print("Board hop checks, ",failures," failures")
	surface.queue_free()
	await process_frame
	quit(int(failures > 0))
