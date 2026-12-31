extends "res://journey/results.gd"

const Flight := preload("res://journey/flight.gd")
const FLIGHT_SECONDS := 3.5
var pressed_at := Vector2.ZERO
var dragging := false
var held := false
var last_pointer := Vector2.ZERO
var fingers := {}
var multitouch := false
var ticks := 0
var last_redraw := 0.0
var focus_id := ""

func _ready() -> void:
	texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	clip_contents=false
	load_campaign()
	load_route()
	ambient_motion=bool(profile.get_value("motion","ambient",true))
	travel_motion=bool(profile.get_value("motion","travel",true))
	board.ambient_motion=ambient_motion
	board.travel_motion=travel_motion
	add_child(board)
	board.immersive=true
	board.hide()
	board.changed.connect(board_event)
	add_child(audio)
	audio.enabled=bool(profile.get_value("audio","effects",true))
	level_chosen.connect(start_level)
	view_requested.connect(request)
	resized.connect(layout_board)
	set_process_input(true)

func refresh_layout() -> void:
	held=false
	held_id=""
	fingers.clear()
	multitouch=false
	velocity=0.0
	hits.clear()
	layout_board()
	queue_redraw()

func toggle_setting(key: String) -> void:
	match key:
		"sound":
			request("sound")
		"ambient":
			ambient_motion=not ambient_motion
			board.ambient_motion=ambient_motion
			profile.set_value("motion","ambient",ambient_motion)
			save_profile()
		"travel":
			travel_motion=not travel_motion
			board.travel_motion=travel_motion
			profile.set_value("motion","travel",travel_motion)
			save_profile()
		"fold":
			toggle_tabletop()
	queue_redraw()

func toggle_tabletop() -> void:
	tabletop=not tabletop
	layout_requested.emit()
	queue_redraw()

func settings_view() -> void:
	# Treat settings as a page of the journal, with one hit area per row.
	scenery("home")
	box(view_rect(),Color("102a3085"))
	var head := Vector2(216,51)
	var area := Rect2(16,105,400,size.y-212)
	if compact():
		head=extra_pane.get_center()-Vector2(0,126)
		area=Rect2(16,9,400,size.y-23)
		note_sign("Changes apply right away",head+Vector2(0,249),extra_pane.size.x-28,28)
	var span := minf(extra_pane.size.x,410) if compact() else 410.0
	square(head.x-span/2+32,head.y,"back",goto.bind("title"))
	title_sign("Settings",head+Vector2(15,0),minf(span-114,264))
	var rows := [
		["sound","Sound effects","Paws, barks and passing traffic",audio.enabled],
		["ambient","Ambient motion","Wags, scenery and menu animations",ambient_motion],
		["travel","Travel animations","Flights and rides between boards",travel_motion],
		["fold","Tabletop layout","In portrait, keep the board on top",tabletop]
	]
	plaque(area,CREAM)
	var height := (area.size.y-16)/rows.size()
	for i in rows.size():
		var row: Array=rows[i]
		var on: bool=row[3]
		var r := Rect2(24,area.position.y+8+i*height,384,height)
		if held_id==row[0]:
			cut(r.grow(-3),Color("eddbac"),5)
		if i>0:
			box(Rect2(41,r.position.y,350,2),SEAM)
		var y := r.get_center().y-clampf(height*0.16,14,22)
		left_text(row[1],43,y,34,230,DEEP,TITLE)
		left_text(row[2],43,r.get_center().y+clampf(height*0.21,21,31),19,351,PLUM)
		var control := centered(Vector2(341,y),Vector2(101,41))
		cut(control,EMERALD if on else Color("655052"),10)
		small("On" if on else "Off",324 if on else 358,y,18,49,WHITE)
		cut(centered(Vector2(370 if on else 312,y),Vector2(30,29)),PARCHMENT,6)
		touch(r,row[0],toggle_setting.bind(row[0]))
	if not compact():
		button(Rect2(76,size.y-78,280,54),"Done","done",goto.bind("title"),GOLD,"check",32)

func goto(view: String) -> void:
	super.goto(view)
	focus_id=""
	board.visible=view in ["walk","lost"]
	board.frozen=view=="lost"
	if board.visible:
		layout_board()
	if name_box and view!="profile":
		name_box.hide()
	if view=="flight":
		audio.play("travel")
	if view=="title":
		outfit=book.outfit(false)

func request(view: String) -> void:
	match view:
		"sound":
			audio.enabled=not audio.enabled
			profile.set_value("audio","effects",audio.enabled)
			save_profile()
			audio.play("tap")
		"dress": audio.play("dress")
		"daily": daily_walk()
		"guide": guide("title")
		_: goto(view)

func _process(delta: float) -> void:
	clock+=delta
	age+=delta
	if screen=="walk" and pickup_time>0:
		pickup_time=maxf(0,pickup_time-delta)
		if pickup_time==0:
			last_pickup=""
			queue_redraw()
	var showing_notice := notice_time>0
	notice_time=maxf(0,notice_time-delta)
	if screen=="flight" and age>=FLIGHT_SECONDS:
		finish_flight()
	if screen=="map" and not held and absf(velocity)>2:
		move_map(delta*velocity)
		velocity*=exp(-6.2*delta)
	# Give brief entrances a frame per tick, including their last resting
	# frame. Once settled, idle sprite frames need only the slower cadence.
	var duration := 0.29
	if screen=="won":
		duration=0.90
	elif screen=="title":
		duration=0.68
	var in_motion := (entering and ambient_motion and age-delta<duration) or screen=="flight"
	if in_motion or (showing_notice and notice_time==0) or ((ambient_motion or screen=="profile") and clock-last_redraw>=0.075):
		last_redraw=clock
		queue_redraw()

func _draw() -> void:
	if not is_node_ready() or chapters.is_empty():
		return
	hits.clear()
	match screen:
		"title": title_view()
		"settings": settings_view()
		"confirm": confirm_view()
		"map": trail_view()
		"jump": jump_view()
		"directory": directory_view()
		"closet": closet_view()
		"album": album_view()
		"profile": profile_view()
		"card": card_view()
		"guide": guide_view()
		"walk": walk_view()
		"lost","won": result_view()
		"flight":
			scenery("sky")
			var mexico := region(find_chapter(flight_to))
			var offset := extra_pane.get_center()-size*0.5 if spread() else Vector2.ZERO
			Flight.draw(self,age/FLIGHT_SECONDS,mexico,offset)
			var banner := size.y*0.45 if spread() else size.y*0.14
			signboard(Rect2(54,banner-39,324,110))
			lettering("Next stop",Vector2(216,banner-7),30,246,YELLOW)
			lettering("Mexico City" if mexico else "Washington",Vector2(216,banner+34),53,274,WHITE)
			note_sign("Tap to skip",Vector2(216,banner+122 if spread() else size.y-67),283)
			touch(view_rect(),"land",finish_flight)
	if spread() and not compact() and screen not in ["confirm","walk","lost","won","title","flight","profile","closet","map","jump","card"]:
		companion()
	if not focus_id.is_empty():
		for hit: Dictionary in hits:
			if hit.id==focus_id:
				draw_rect(hit.surface.grow(4),NIGHT,false,7)
				draw_rect(hit.surface.grow(4),YELLOW,false,3)
				break
	if notice_time>0:
		var y := size.y-133.0
		if screen=="title" and spread():
			y=size.y-275
		cut(Rect2(25,y-25,382,50),NIGHT)
		lettering(notice,Vector2(216,y),26,364)

func companion() -> void:
	# Let the painting fill the opposite page. A second portrait competes
	# with the photo and the illustrated lesson on the main page.
	var center := extra_pane.get_center()
	var label := ""
	match screen:
		"directory": label="Choose a destination"
		"album": label="%d / %d walks"%[complete.size(),book.levels.size()]
		"guide":
			if guide_from=="title":
				label="Take your time"
			else:
				label=Places.name_of(guide_place)
		"settings": label="Changes apply right away"
	if not label.is_empty():
		note_sign(label,center+Vector2(0,extra_pane.size.y*0.34),minf(398,extra_pane.size.x-28),32)

func pick(pos: Vector2) -> Dictionary:
	var nearest := {}
	var distance := INF
	for i in range(hits.size()-1,-1,-1):
		var hit := hits[i]
		if hit.surface.has_point(pos):
			return hit
		if hit.rect.has_point(pos):
			var d := pos.distance_squared_to(hit.surface.get_center())
			if d<distance:
				nearest=hit
				distance=d
	return nearest

func begin(pos: Vector2) -> void:
	focus_id=""
	held=true
	velocity=0
	pressed_at=pos
	last_pointer=pos
	dragging=false
	ticks=Time.get_ticks_msec()
	held_id=pick(pos).get("id","")
	queue_redraw()

func drag_to(pos: Vector2) -> void:
	if not held:
		return
	var now := Time.get_ticks_msec()
	if pressed_at.distance_to(pos)>10:
		dragging=true
		held_id=""
	if dragging and screen=="map" and absf(pos.y-pressed_at.y)>absf(pos.x-pressed_at.x):
		var dy := pos.y-last_pointer.y
		move_map(dy)
		velocity=clampf(dy*1000.0/maxi(16,now-ticks),-2200,2200)
	last_pointer=pos
	ticks=now

func swipe(direction: int) -> void:
	match screen:
		"map": neighbor(direction)
		"directory": turn_page(direction)
		"album":
			if not medals:
				album_turn(direction)
		"guide": turn_guide(direction)
		"closet": change_style(direction)

func release_at(pos: Vector2) -> void:
	if not held:
		return
	held=false
	if Time.get_ticks_msec()-ticks>95:
		velocity=0
	var hit := pick(pos)
	var displacement := pressed_at-pos
	var key := held_id
	held_id=""
	if absf(displacement.x)>61 and absf(displacement.x)>1.5*absf(displacement.y):
		swipe(signi(int(displacement.x)))
	elif not dragging and not key.is_empty() and hit.get("id","")==key:
		if screen!="walk" or not board.busy() or board.riding:
			audio.play("tap")
			hit.call.call()
	queue_redraw()

func _gui_input(event: InputEvent) -> void:
	if multitouch:
		return
	if event is InputEventMouseButton:
		if event.button_index==MOUSE_BUTTON_LEFT:
			if event.pressed:
				begin(event.position)
			else:
				release_at(event.position)
			accept_event()
		elif event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			var direction := 1 if event.button_index==MOUSE_BUTTON_WHEEL_DOWN else -1
			if screen=="map":
				if event.ctrl_pressed or event.meta_pressed:
					magnify(1.15 if direction<0 else 0.87,event.position.y)
				else:
					move_map(direction*65*event.factor)
			else:
				swipe(direction)
			accept_event()
	elif event is InputEventMouseMotion:
		drag_to(event.position)
		mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND if not pick(event.position).is_empty() else Control.CURSOR_ARROW
	elif event is InputEventMagnifyGesture and screen=="map":
		magnify(event.factor,event.position.y)
		accept_event()
	elif event is InputEventPanGesture and screen=="map":
		move_map(event.delta.y*13)
		accept_event()

func back() -> void:
	match screen:
		"title": return
		"directory": goto("map")
		"jump": goto(jump_from)
		"flight": finish_flight()
		"confirm": goto("walk")
		"walk":
			if board.riding:
				board.skip_ride()
			elif not board.busy():
				leave_attempt()
		"lost","won": exit_walk()
		"profile": goto("album")
		"card": goto("won")
		"guide": goto(guide_from)
		_: goto("title")

# Tab cycles through the same actions a finger can reach. Never leave
# focus on a disappearing map pin, and keep keyboard use out of name entry.
func menu_key(event: InputEventKey) -> bool:
	if screen in ["map","directory","title","jump"] and not (event.ctrl_pressed or event.meta_pressed or event.alt_pressed):
		var code := event.keycode
		var number := -1
		if code>=KEY_0 and code<=KEY_9:
			number=code-KEY_0
		elif code>=KEY_KP_0 and code<=KEY_KP_9:
			number=code-KEY_KP_0
		if screen!="jump" and (number>=0 or code==KEY_G):
			open_jump()
			if code==KEY_G:
				return true
		if screen=="jump":
			if number>=0 or code in [KEY_BACKSPACE,KEY_DELETE]:
				focus_id=""
				edit_jump(str(number) if number>=0 else ("erase" if code==KEY_BACKSPACE else "clear"))
				return true
			if code in [KEY_ENTER,KEY_KP_ENTER] and focus_id.is_empty():
				play_jump()
				return true
	if event.keycode==KEY_TAB:
		if hits.is_empty():
			return false
		var ids := hits.map(func(hit: Dictionary) -> String: return hit.id)
		var i := ids.find(focus_id)
		var step := -1 if event.shift_pressed else 1
		focus_id=ids[posmod(i+step,ids.size()) if i>=0 else (0 if step==1 else ids.size()-1)]
		queue_redraw()
		return true
	if event.keycode in [KEY_ENTER,KEY_KP_ENTER,KEY_SPACE]:
		for hit: Dictionary in hits:
			if hit.id==focus_id and (screen!="walk" or not board.busy() or board.riding):
				audio.play("tap")
				hit.call.call()
				queue_redraw()
				return true
	return false

func _input(event: InputEvent) -> void:
	# Use Godot’s single-touch mouse emulation for ordinary taps so the
	# board and menus share one input path. Handle two-finger zoom here.
	if event is InputEventScreenTouch:
		if event.pressed:
			fingers[event.index]=event.position
		else:
			fingers.erase(event.index)
		if fingers.size()>=2 and screen=="map":
			multitouch=true
			velocity=0
			held=false
			held_id=""
		elif fingers.is_empty():
			multitouch=false
	elif event is InputEventScreenDrag:
		var points := fingers.values()
		fingers[event.index]=event.position
		if multitouch and points.size()==2 and fingers.size()==2 and screen=="map":
			var new_points := fingers.values()
			var distance: float = points[0].distance_to(points[1])
			var center: Vector2 = (new_points[0]+new_points[1])*0.5
			magnify(new_points[0].distance_to(new_points[1])/maxf(1,distance),(get_global_transform_with_canvas().affine_inverse()*center).y)
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.keycode==KEY_ESCAPE:
			back()
			get_viewport().set_input_as_handled()
		elif screen!="profile":
			if menu_key(event):
				get_viewport().set_input_as_handled()
				return
			match event.keycode:
				KEY_LEFT: swipe(-1)
				KEY_RIGHT: swipe(1)
				KEY_UP, KEY_DOWN:
					if screen=="map":
						move_map(106*zoom*(1 if event.keycode==KEY_UP else -1))
