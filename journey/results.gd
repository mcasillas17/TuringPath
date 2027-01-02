class_name WalkResultsView
extends "res://journey/walk.gd"

const Card := preload("res://journey/postcard.gd")
var printing := false
var print_image: Image
var print_texture: Texture2D
var print_name := ""

func goto(view: String) -> void:
	if screen=="card" and view!="card" and print_image!=null:
		print_image=null
		print_texture=null
	super.goto(view)

func next_walk() -> int:
	if not day.is_empty():
		return -1
	if advanced_route:
		return route_index if route_index not in complete else -1
	if walk_unlocked(selected+1):
		return selected+1
	return route_index if route_index not in complete else -1

func onward() -> void:
	var target := next_walk()
	if target>=0:
		travel(target,true)
	else:
		view_requested.emit("title")

func print_postcard() -> void:
	if printing:
		return
	printing=true
	var surface := SubViewport.new()
	surface.size=Vector2i(864,1080)
	surface.render_target_update_mode=SubViewport.UPDATE_ONCE
	var card := Card.new()
	card.size=Vector2(surface.size)
	card.place_key=course.place
	card.backdrop_key=walk_backdrop
	card.outfit=board.outfit
	card.level_title=course.title
	card.author=author()
	var tag := "Walk %d"%(selected+1) if day.is_empty() else "Daily Walk • "+day
	card.detail=tag+"  /  "+move_count(board.run.turns)
	print_name = "Turing-Path-%s-%d.png"%[str(selected+1) if day.is_empty() else day,Time.get_unix_time_from_system()]
	add_child(surface)
	surface.add_child(card)
	card.queue_redraw()
	await RenderingServer.frame_post_draw
	print_image=surface.get_texture().get_image()
	print_texture=ImageTexture.create_from_image(print_image)
	surface.queue_free()
	printing=false
	if screen=="won":
		goto("card")

func card_view() -> void:
	scenery(walk_backdrop)
	box(view_rect(),Color("1b193496"))
	if spread():
		var width := minf(extra_pane.size.x-16,(extra_pane.size.y-20)*0.8)
		draw_texture_rect(print_texture,centered(extra_pane.get_center(),Vector2(width,width*1.25)),false)
		# Leave the save confirmation clear of the return button.
		var y := minf(size.y*0.48,size.y-258)
		signboard(Rect2(28,y-136,376,111))
		lettering("My postcard",Vector2(216,y-98),54,332)
		lettering(walk_place_name(),Vector2(216,y-56),29,332,YELLOW)
		button(Rect2(50,y,332,60),"Save image","download",save_image,GOLD,"share",34)
		button(Rect2(50,y+74,332,54),"Back to results","back",goto.bind("won"),CREAM,"back",31)
		return
	var cy := size.y*0.49
	draw_texture_rect(print_texture,Rect2(8,cy-260,416,520),false)
	square(42,43,"back",goto.bind("won"))
	title_sign("My postcard",Vector2(216,43),270,40)
	button(Rect2(62,size.y-83,308,54),"Save image","download",save_image,GOLD,"share",31)

func save_image() -> void:
	var bridge: Node = get_node_or_null("/root/PlatformBridge") if is_inside_tree() else null
	if bridge != null:
		var result: Dictionary = bridge.call("save_postcard", print_image, print_name)
		say(result.message)
		return
	var folder := OS.get_system_dir(OS.SYSTEM_DIR_PICTURES)
	if not folder.is_empty() and print_image.save_png(folder.path_join(print_name))==OK:
		say("Saved to Pictures")
		return
	if OS.has_feature("mobile"):
		say("Use a screenshot to keep this card.")
	else:
		var path := "user://"+print_name
		if print_image.save_png(path)==OK:
			say("Saved in Turing Path’s files")
			OS.shell_show_in_file_manager(ProjectSettings.globalize_path(path))
		else:
			say("Couldn’t save the postcard.")

# A stitched journal cover. Leave the center quiet for the photograph.
func journal_cover() -> void:
	var canvas := view_rect()
	box(canvas,SPRUCE)
	for side in [-1,1]:
		var edge := canvas.get_center().x+int(side)*(canvas.size.x*0.5-9)
		for y in range(int(canvas.position.y)+14,int(canvas.end.y)-12,16):
			box(Rect2(edge,y,2,8),Color("2a6357"))
		for corner in [canvas.position.y+11,canvas.end.y-12]:
			box(centered(Vector2(edge-int(side)*8,corner),Vector2(16,2)),Color("42806a"))
	if spread():
		var binding := Rect2(-3,0,6,size.y) if extra_pane.end.x<0 else Rect2(0,-3,432,6)
		box(binding,Color("0b3332"))

# First visits add a journal entry. On return visits the picture includes
# the goal Turing just reached. Keep navigation fixed through both reveals.
func result_view() -> void:
	if screen=="lost":
		draw_playfield()
		return
	journal_cover()
	var daily := not day.is_empty()
	var last := not daily and next_walk()<0
	var h := size.y
	var photo := first_memory and not daily
	var actions_y := h-clampf(h*0.156,105,146)
	var alternate := h-clampf(h*0.058,39,59)
	var badge_y := actions_y-clampf(h*0.11,92,113)
	var badge := not reward.is_empty()
	var heading := "Walk complete"
	if daily:
		heading="Daily Walk complete"
	elif last:
		heading="Last stop!"
	elif photo:
		heading="First walk together" if selected==0 else "A new memory"
	var meta := day if daily else "Walk %d   •   %s"%[selected+1,walk_place_name()]
	var header_space := badge_y-50 if badge else actions_y-49
	var title_y := clampf(h*0.07,47,71)
	var caption_y := header_space-37
	var ribbon_h := 64
	if spread():
		var separate := header_space>=250
		draw_memory(extra_pane.grow(-26),photo,not separate)
		if separate:
			# On a book display, let the postmark fill the facing page.
			var middle := header_space*0.5
			var step := clampf(header_space*0.34,85,194)
			title_y=middle-step
			caption_y=middle+step
			var radius := clampf((step-46)*0.62,24,76)
			var center := Vector2(216,middle+23)
			for side in [-1,1]:
				sprig(center+Vector2((radius+26)*side,8),side)
			paw_postmark(center,radius)
		else:
			ribbon_h=52
			title_y=clampf(header_space*0.23,38,49)
			caption_y=header_space-23
	else:
		var top := title_y+clampf(h*0.117,94,113)
		draw_memory(Rect2(28,top,376,caption_y-40-top),photo,true)
	var head := Vector2(216,title_y-roundf(minf(14.0,title_y-ribbon_h*0.5-5)*(1-settle(0.16))))
	ribbon(head,343,ribbon_h)
	lettering(heading,head+Vector2(0,2),46,321,Color("7f2733"))
	lettering(heading,head-Vector2(0,2),46,321,WHITE)
	small(meta,216,title_y+ribbon_h/2.0+23,19,390,HINT)
	if photo:
		journal_stamp(caption_y)
	else:
		small(result_detail(),216,caption_y,19,382,YELLOW if is_optimal() else HINT)
	if badge:
		reward_strip(badge_y)
	var target := next_walk()
	var next := target>=0
	var action := "Next walk" if next else "Home"
	if next and target!=selected+1:
		action="Continue · Walk %d"%(target+1)
	button(centered(Vector2(216,actions_y),Vector2(338,65)),action,"nextwalk",onward,GOLD,"play" if next else "home",37)
	quiet_button(Rect2(13,alternate-27,116,54),"Map","leave",goto.bind("map"),WHITE,"map",18)
	quiet_button(Rect2(131,alternate-27,170,54),"Postcard","postcard",print_postcard,WHITE,"share",18)
	quiet_button(Rect2(303,alternate-27,116,54),"Replay","retry",retry,WHITE,"again",18)

func is_optimal() -> bool:
	return optimal_moves>0 and board.run!=null and board.run.turns>0 and board.run.turns<=optimal_moves

# A single print lands at the second note of the win cue (180 ms).
# Matching the shortest path earns a gold paw wax seal.
func paw_postmark(center: Vector2, radius: float) -> void:
	var t := entry_time()
	if t<=0.075:
		return
	var rise := clampf((t-0.075)/0.064,0,1)
	var press := clampf((t-0.139)/0.041,0,1)
	var release := clampf((t-0.18)/0.105,0,1)
	var zoom := (1.0-pow(1.0-rise,2))*(1.0+0.28*(1-press*press)-0.08*(1-release))
	var gold_seal := is_optimal()
	var ink := Color("c67d1b") if gold_seal else Color("b12f37")
	var paper := Color("fff4c4") if gold_seal else PARCHMENT
	draw_set_transform(center.round(),-0.23,Vector2.ONE*(radius*zoom/36.0))
	draw_circle(Vector2(0,3),37,Color("281c2d73"))
	draw_circle(Vector2.ZERO,35,paper)
	for i in 24:
		draw_circle(Vector2.RIGHT.rotated(TAU*i/24)*33,4,paper)
	draw_circle(Vector2.ZERO,31,ink)
	draw_circle(Vector2.ZERO,28,paper)
	draw_circle(Vector2.ZERO,24,ink)
	draw_circle(Vector2.ZERO,22,paper)
	paw(Vector2(0,1),36,ink)
	draw_set_transform(Vector2.ZERO)
	if t>=0.18 and t<0.65:
		for i in 7:
			var u := clampf((t-0.18-(i%3)*0.035)/0.39,0,1)
			var dir := Vector2.UP.rotated(TAU*i/7.0+0.43)
			var p := center+dir*(radius+3+26*(1-pow(1-u,2)))
			glint(p,(7+i%3)*sin(PI*u),YELLOW if i%2 else MINT)

func journal_stamp(y: float) -> void:
	# Show both the move count (with par celebration) and journal stamp on first visits.
	var summary := result_detail() + "  •  Added to journal"
	glyph("book",Vector2(36,y),1.9,WHITE)
	small(summary,224,y,16,348,YELLOW if is_optimal() else WHITE)

func result_detail() -> String:
	var par := "  •  Shortest path!" if is_optimal() else ""
	if not day.is_empty():
		return "Best today  •  "+move_count(profile.get_value("daily",day,board.run.turns))+par
	if course.boards.size()>1:
		return move_count(board.run.turns)+("  •  Shortest!" if is_optimal() else "  •  Both boards")
	return move_count(board.run.turns)+par

func draw_memory(bounds: Rect2, photo: bool, stamp_on_picture: bool) -> void:
	var width := minf(bounds.size.x,484)
	var h := minf(bounds.size.y,560.0 if photo else 510.0)
	if walk_backdrop in Places.CITY:
		h=minf(h,(width-24)/1.52+(125 if photo else 78))
	var lift := 1.0-settle(0.16)
	var rect := centered(bounds.get_center()+Vector2(0,roundf(24*lift)),Vector2(width,h)*(1.0-lift*0.055))
	width=rect.size.x
	var caption_h := 113.0 if photo else 66.0
	var picture := Rect2(rect.position+Vector2(12,12),rect.size-Vector2(24,caption_h+12))
	box(Rect2(rect.position+Vector2(0,7),rect.size),Color("092f2e"))
	box(rect,PARCHMENT)
	Places.backdrop(self,picture,walk_backdrop,0.0 if walk_backdrop in Places.CITY else 0.35)
	var old := outfit
	outfit=board.outfit
	if photo:
		var entry: Dictionary=profile.get_value("memories",course.place,{})
		outfit=entry.get("style",board.outfit)
	finish_pose(picture,photo)
	outfit=old
	var tape_center := Vector2(rect.position.x+53,rect.position.y+6)
	draw_set_transform(tape_center.round(),-0.185)
	box(Rect2(-43,-12,86,24),Color("ffde99ef"))
	for x in range(-40,42,8):
		box(Rect2(x,-11,3,22),Color("ad834040"))
	draw_set_transform(Vector2.ZERO)
	if stamp_on_picture:
		var radius := clampf(picture.size.y*0.13,24,37)
		paw_postmark(Vector2(picture.end.x-radius+6,picture.position.y+radius-6),radius)
	if photo:
		memory_caption(course.place,Vector2(rect.get_center().x,rect.end.y-42),width-32)
	lettering(course.title,Vector2(rect.get_center().x,picture.end.y+31),37,width-32,DEEP)

func finish_pose(pic: Rect2, photo: bool) -> void:
	var basket := finish_kind()=="basket"
	var has_tower: bool = not course.boards.is_empty() and course.boards.back().has("tower")
	var d := minf(pic.size.x*(0.62 if photo else 0.54),pic.size.y*0.81)
	var foot := Vector2(pic.get_center().x,pic.end.y-pic.size.y*0.09)
	var t_pose := entry_time()
	var frame := int(t_pose*14.0)
	var pose := 0
	if frame<WAG_SWEEP.size():
		pose=WAG_SWEEP[frame]
	elif frame<22:
		pose=3
	elif ambient_motion:
		pose=idle_pose()
	if photo:
		sitting(foot-Vector2(0,d*0.445),d,pose)
		if course.place in ["park","alki","bainbridge","kirkland","orcas"]:
			item("ball",foot+Vector2(0.46,-0.09)*d,d*0.43,0)
		return
	# Keep grounded toys (toy basket or completed ring tower) beside Turing;
	# omit flat top-down architectural door/flag stickers on perspective photos.
	if basket or has_tower:
		foot.x-=d*0.28
		var target := foot+Vector2(0.72,-0.22)*d
		if basket:
			var total: int=course.boards.back().balls.size()
			var incoming := t_pose<0.50
			var mask := (1<<total)-1-int(incoming)
			FetchArt.draw_basket(self,centered(target.round(),Vector2.ONE*(d*0.56)),mask,total,frame)
			if incoming:
				var t := clampf(t_pose/0.50,0,1)
				var p := (foot+Vector2(0.22,-0.18)*d).lerp(target-Vector2(0,d*0.09),t)
				p.y-=4.0*t*(1.0-t)*d*0.44
				mounted(FetchArt.ball(0,0),p,d*0.19)
		else:
			shadow(target+Vector2(0,d*0.22),d*0.25,0.20)
			mounted(Rings.tower(3),target,d*0.58)
		if frame<4:
			on_ground(foot-Vector2(0,d*0.445),d,Vector2i.RIGHT,t_pose)
		else:
			sitting(foot-Vector2(0,d*0.445),d,pose)
	else:
		sitting(foot-Vector2(0,d*0.445),d*1.08,pose)
		if course.place in ["park","alki","bainbridge","kirkland","orcas"]:
			item("ball",foot+Vector2(0.44,-0.08)*d,d*0.38,0)
		if ambient_motion:
			for i in 3:
				sparkle(foot+Vector2((i-1)*d*0.42,-d*(0.62+0.12*(i%2))),clock*3.1+i*1.9)

func put_on_reward() -> void:
	if reward not in book.unlocked:
		return
	wear(reward)
	if book.wardrobe_error.is_empty():
		board.outfit=reward
	queue_redraw()

func reward_strip(y: float) -> void:
	var worn := book.favorite==reward
	var pattern_name: String=Designs.BANDANAS[reward]
	var r := Rect2(25,y-40,382,80)
	cut(r,PARCHMENT,8)
	var badge_scale := 0.78+0.22*settle(0.21,0.16)
	bandana_badge(Vector2(69,y+2), 54.0 * badge_scale, reward)
	var reward_heading := "New bandanas (+%d)"%(book.recent_bandanas.size()-1) if book.recent_bandanas.size()>1 else "New bandana"
	small(reward_heading,189,y-16,15,155,MUTED)
	lettering(pattern_name,Vector2(189,y+11),30,165,DEEP)
	if worn:
		glyph("check",Vector2(336,y-12),1.6,EMERALD)
		small("Wearing",336,y+13,16,98,DEEP)
	else:
		button(Rect2(284,y-26,108,52),"Wear","wear",put_on_reward,JADE,"",30)
