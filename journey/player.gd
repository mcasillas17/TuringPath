class_name JourneyPlayer
extends "res://journey/results.gd"

const A11yOverlay := preload("res://ui/accessibility_overlay.gd")

var pressed_at := Vector2.ZERO
var dragging := false
var held := false
var last_pointer := Vector2.ZERO
var fingers := {}
var multitouch := false
var ticks := 0
var last_redraw := 0.0
var _last_idle_pose := -1
var _last_finish_tick := -1
var focus_id := ""
var snappy_pace := false
var a11y_overlay: AccessibilityOverlay = null

func _ready() -> void:
	texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	clip_contents=false
	load_campaign()
	load_route()
	ambient_motion=bool(profile.get_value("motion","ambient",true))
	travel_motion=bool(profile.get_value("motion","travel",true))
	music_enabled=bool(profile.get_value("audio","music",true))
	haptics_enabled=bool(profile.get_value("audio","haptics",true))
	snappy_pace=bool(profile.get_value("motion","snappy",false))
	board.ambient_motion=ambient_motion
	board.travel_motion=travel_motion
	board.snappy=snappy_pace
	add_child(board)
	board.immersive=true
	board.hide()
	board.changed.connect(board_event)
	add_child(audio)
	audio.enabled=bool(profile.get_value("audio","effects",true))
	if get_tree() and get_tree().current_scene != null:
		audio.music_enabled=music_enabled
		audio.set_place("park")
	a11y_overlay=A11yOverlay.new()
	a11y_overlay.name="AccessibilityOverlay"
	add_child(a11y_overlay)
	level_chosen.connect(start_level)
	view_requested.connect(request)
	resized.connect(layout_board)
	set_process_input(true)
	set_process_unhandled_input(true)

func refresh_layout() -> void:
	held=false
	held_id=""
	fingers.clear()
	multitouch=false
	velocity=Vector2.ZERO
	hits.clear()
	if spread() and page_open:
		page_open=false
		page_slide=0.0
		slide_time=1
		camera_time=1
		steps=null
		zoom=overview_zoom()
		camera_at=framed(walk_point(focus_index),zoom)
	layout_board()
	queue_redraw()

func toggle_setting(key: String) -> void:
	match key:
		"sound":
			request("sound")
		"music":
			music_enabled=not music_enabled
			profile.set_value("audio","music",music_enabled)
			save_profile()
			if get_tree() and get_tree().current_scene != null:
				audio.music_enabled=music_enabled
				if music_enabled:
					audio.set_place(course.get("place","park") if not course.is_empty() else "park")
		"haptics":
			haptics_enabled=not haptics_enabled
			profile.set_value("audio","haptics",haptics_enabled)
			save_profile()
			haptic(14, 0.4)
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
		"snappy":
			snappy_pace=not snappy_pace
			board.snappy=snappy_pace
			profile.set_value("motion","snappy",snappy_pace)
			save_profile()
		"fold":
			toggle_tabletop()
	queue_redraw()

func toggle_tabletop() -> void:
	tabletop=not tabletop
	layout_requested.emit()
	queue_redraw()

func _account_signed_in() -> bool:
	return connected != null and connected.has_method("is_signed_in") and bool(connected.call("is_signed_in"))

func _account_subtitle() -> String:
	if connected != null and connected.has_method("status_summary"):
		return str(connected.call("status_summary"))
	return "Offline on this device"

func _open_privacy() -> void:
	var url := "https://turingpath.org/privacy"
	if connected != null and connected.get("privacy_url") is String:
		url = str(connected.get("privacy_url"))
	if OS.shell_open(url) != OK:
		say("Visit " + url)

func settings_view() -> void:
	# Compact, cleanly grouped settings journal with audio, haptics, motion,
	# session-only tabletop note, cloud account sync, and open-source licenses.
	scenery("home")
	box(view_rect(),Color("102a3085"))
	var rows := [
		["sound","Sound effects","Paws, barks and passing traffic",audio.enabled,"toggle"],
		["music","Cozy music","Soft regional guitar and marimba",music_enabled,"toggle"],
		["haptics","Haptics","Gentle mobile tap and landing feedback",haptics_enabled,"toggle"],
		["ambient","Ambient motion","Wags, scenery and menu animations",ambient_motion,"toggle"],
		["travel","Travel animations","Map walks, flights and crossings",travel_motion,"toggle"],
		["snappy","Snappy pace","Faster hops and stay selected",snappy_pace,"toggle"],
		["fold","Tabletop layout","Portrait board on top (this session)",tabletop,"toggle"],
		["account","Account & sync",_account_subtitle(),_account_signed_in(),"nav"]
	]
	var head := Vector2(216,46)
	var row_h := clampf((size.y - (20.0 if compact() else 184.0) - 12.0) / rows.size(), 46.0, 68.0)
	var card_h := rows.size() * row_h + 12.0
	var area := Rect2(16, 86 + maxf(0.0, (size.y - 176.0 - card_h) * 0.35), 400, card_h)
	if compact():
		head=extra_pane.get_center()-Vector2(0,126)
		area=Rect2(16, maxf(4.0, (size.y - card_h) * 0.5), 400, card_h)
		button(centered(head+Vector2(0,224),Vector2(minf(260,extra_pane.size.x-36),52)),"Licenses","licenses",goto.bind("licenses"),CREAM,"book",28)
	var span := minf(extra_pane.size.x,410) if compact() else 410.0
	square(head.x-span/2+32,head.y,"back",goto.bind("title"))
	title_sign("Settings",head+Vector2(15,0),minf(span-114,264))
	paper_card(area)
	for i in rows.size():
		var row: Array=rows[i]
		var on: bool=row[3]
		var r := Rect2(24,area.position.y+6+i*row_h,384,row_h)
		if held_id==row[0]:
			cut(r.grow(-3),Color("eddbac"),5)
		if i>0:
			box(Rect2(40,r.position.y,352,1),SEAM)
		var y := r.get_center().y-clampf(row_h*0.18,9,14)
		left_text(row[1],40,y,24 if row_h<56 else (26 if row_h<64 else 30),232,DEEP,TITLE)
		left_text(row[2],40,r.get_center().y+clampf(row_h*0.21,11,17),13 if row_h<56 else (14 if row_h<64 else 15),352,PLUM,SANS)
		if row[4]=="nav":
			var badge := centered(Vector2(342,y+2),Vector2(96,minf(35,row_h-10)))
			cut(badge,EMERALD if on else DEEP,9)
			small("Synced" if on else "Open",334,y+2,15,72,WHITE)
			glyph("next",Vector2(376,y+2),1.3,YELLOW)
			touch(r,row[0],goto.bind("account"))
		else:
			var control := centered(Vector2(342,y+2),Vector2(96,minf(35,row_h-10)))
			cut(control,EMERALD if on else Color("655052"),9)
			small("On" if on else "Off",325 if on else 358,y+2,15,46,WHITE)
			cut(centered(Vector2(369 if on else 315,y+2),Vector2(28,minf(25,control.size.y-8))),PARCHMENT,6)
			touch(r,row[0],toggle_setting.bind(row[0]))
	if not compact():
		var foot_y := size.y - 54.0
		button(Rect2(20,foot_y-27,168,54),"Licenses","licenses",goto.bind("licenses"),CREAM,"book",28)
		button(Rect2(202,foot_y-27,210,54),"Done","done",goto.bind("title"),GOLD,"check",32)

func licenses_view() -> void:
	scenery("home")
	box(view_rect(),Color("102a3095"))
	square(41,46,"back",goto.bind("settings"))
	title_sign("Licenses",Vector2(226,46),276,40)
	var area := Rect2(16,100,400,size.y-188)
	paper_card(area)
	var lines := [
		["Typography (SIL OFL 1.1)", true],
		["Jersey 10 · The Soft Type Project Authors", false],
		["Pixelify Sans · Stefie Justprince", false],
		["Nunito · Vernon Adams & Jacques Le Bailly", false],
		["", false],
		["Game Engine (MIT License)", true],
		["Built with Godot Engine 4.7.2", false],
		["Full license notices ship in art/type/.", false],
		["", false],
		["Turing Path", true],
		["Offline puzzle journey · 840 walks", false],
		["All saves stay locally on this device.", false]
	]
	var y := area.position.y + 32.0
	var step := minf(34.0, (area.size.y - 44.0) / lines.size())
	for item: Array in lines:
		var text: String = item[0]
		if not text.is_empty():
			if item[1]:
				left_text(text, 38, y, 28, 356, DEEP, TITLE)
			else:
				left_text(text, 38, y, 16, 356, PLUM, SANS)
		y += step
	button(Rect2(96,size.y-72,240,52),"Back","done",goto.bind("settings"),GOLD,"back",30)

func account_view() -> void:
	scenery("kirkland")
	box(view_rect(),Color("102a3085"))
	var head := Vector2(216,51)
	var area := Rect2(16,105,400,size.y-196)
	if compact():
		head=extra_pane.get_center()-Vector2(0,126)
		area=Rect2(16,9,400,size.y-18)
		note_sign("Offline play always works",head+Vector2(0,249),extra_pane.size.x-28,28)
	var span := minf(extra_pane.size.x,410) if compact() else 410.0
	square(head.x-span/2+32,head.y,"back",goto.bind("settings"))
	title_sign("Account",head+Vector2(15,0),minf(span-114,264))
	plaque(area,CREAM)
	var signed_in := _account_signed_in()
	var busy := connected != null and (bool(connected.get("auth_in_flight")) or bool(connected.get("sync_in_flight")) or bool(connected.get("delete_in_flight")))
	var has_pgs := connected != null and connected.has_method("has_platform_games") and bool(connected.call("has_platform_games"))
	var err_msg := str(connected.get("last_error")) if connected != null else ""
	var email := str(connected.get("user_email")) if connected != null else ""
	var header_y := area.position.y+28
	lettering(_account_subtitle(),Vector2(216,header_y),33,360,DEEP)
	var sub := email if (signed_in and not email.is_empty()) else "Optional cloud sync across devices."
	if not err_msg.is_empty():
		sub=err_msg
	small(sub,216,header_y+30,17,360,ROSE[0] if not err_msg.is_empty() else PLUM)
	var actions: Array[Array] = []
	if signed_in:
		actions.append(["Sync now","sync_now",func() -> void:
			if not busy and connected != null:
				connected.call("sync_now")
		,GOLD,"again"])
		if has_pgs:
			actions.append(["Play Games","account_pgs",func() -> void:
				if connected != null:
					connected.call("show_platform_achievements")
			,JADE,"heart"])
		actions.append(["Sign out","sign_out",func() -> void:
			if not busy and connected != null:
				connected.call("sign_out")
		,CREAM,"back"])
		actions.append(["Delete account","delete_account",goto.bind("delete_confirm"),ROSE,"close"])
	else:
		actions.append(["Sign in with Google","signin_google",func() -> void:
			if not busy and connected != null:
				connected.call("sign_in_with_google")
			elif connected == null:
				say("Cloud sync unavailable.")
		,GOLD,"play"])
		if has_pgs:
			var pgs_in := bool(connected.call("is_platform_games_signed_in"))
			actions.append(["Play Games" if pgs_in else "Sign in · Play Games","account_pgs",func() -> void:
				if connected != null:
					if pgs_in:
						connected.call("show_platform_achievements")
					else:
						connected.call("sign_in_platform_games")
			,JADE,"heart"])
		actions.append(["Privacy policy","privacy_policy",_open_privacy,CREAM,"book"])
	var btn_h := 54.0
	var gap := 14.0
	var total_h := actions.size()*btn_h + maxi(0,actions.size()-1)*gap
	var start_y := area.position.y+96+maxf(0.0,(area.size.y-112-total_h)*0.5)
	for i in actions.size():
		var item: Array=actions[i]
		button(Rect2(36,start_y+i*(btn_h+gap),360,btn_h),item[0],item[1],item[2],item[3],item[4],30)
	if not compact():
		button(Rect2(76,size.y-74,280,54),"Done","done",goto.bind("settings"),GOLD,"check",32)

func delete_confirm_view() -> void:
	scenery("kirkland")
	box(view_rect(),Color("1d172c94"))
	var center := Vector2(216,size.y*0.5)
	if spread():
		perched(extra_pane.get_center(),minf(203,extra_pane.size.x*0.6))
	var r := centered(center,Vector2(396,356)*(0.96+0.04*settle(0.18)))
	plaque(r)
	lettering("Delete cloud account?",center-Vector2(0,122),37,361,DEEP)
	small("Deletes your cloud account and synced data.",216,center.y-72,18,350,PLUM)
	small("Progress saved on this device stays intact.",216,center.y-46,17,350,MUTED)
	button(centered(center+Vector2(0,22),Vector2(328,58)),"Keep account","keep_account",goto.bind("account"),GOLD,"play",31)
	button(centered(center+Vector2(0,104),Vector2(328,56)),"Delete cloud account","confirm_delete",func() -> void:
		if connected != null and connected.has_method("delete_account"):
			connected.call("delete_account",false)
			goto("account")
	,ROSE,"close",29)

func goto(view: String) -> void:
	var exit_overlay := view=="quit" or screen=="quit"
	super.goto(view)
	if exit_overlay:
		# The title stays in place behind the question.
		entering=false
	focus_id=""
	board.visible=view in ["walk","lost","confirm"]
	board.frozen=view in ["lost","confirm"]
	board.mouse_filter=Control.MOUSE_FILTER_IGNORE if view=="confirm" else Control.MOUSE_FILTER_STOP
	if board.visible:
		layout_board()
	if name_box and view!="profile":
		name_box.hide()
	if view in ["flight","ride"]:
		audio.play("travel")
	if view=="title":
		outfit=book.outfit(false)
	if get_tree() and get_tree().current_scene != null and audio.music_enabled:
		if view in ["walk","lost","won"] and not course.is_empty():
			audio.set_place(course.place)
		elif view=="map" and not map_key.is_empty():
			audio.set_place(map_key)
		elif view=="world" and world_stop<chapters.size():
			audio.set_place(chapters[world_stop].place)
		elif view=="title":
			audio.set_place("park")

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

func _needs_idle_redraw() -> bool:
	# Keep 100% static screens at 0 Hz (battery/low-processor friendly), while
	# letting active ambient petals, glints, and butterflies run smoothly at ~55 fps.
	match screen:
		"settings","licenses","account","delete_confirm","directory","confirm","card","lost":
			return false
		"walk":
			if not ambient_motion or board.riding:
				return false
			# HUD is completely static while tasks remain; only an empty goal strip draws an animated finish icon.
			if not goal_items().is_empty():
				return false
			var tick := int(clock*10)
			if tick==_last_finish_tick:
				return false
			_last_finish_tick=tick
			return true
		"album":
			if medals or not ambient_motion:
				return false
			return idle_pose()!=_last_idle_pose
		"profile":
			return idle_pose()!=_last_idle_pose
		"guide":
			if not ambient_motion:
				return false
			var first := guide_page*3
			for i in range(first,mini(first+3,tips.size())):
				if tips[i][0] in ["flag","exit","lift"]:
					return clock-last_redraw>=0.018
			return false
		"won":
			if not ambient_motion:
				return false
			if age<1.65:
				return clock-last_redraw>=0.018
			return idle_pose()!=_last_idle_pose
		"closet":
			if wardrobe_grid or not ambient_motion:
				return false
			var style: String=Designs.BANDANAS.keys()[wardrobe_index]
			if style not in book.unlocked and style!="snow":
				return false
			return clock-last_redraw>=0.018
		_:
			return ambient_motion and clock-last_redraw>=0.018

func _process(delta: float) -> void:
	clock+=delta
	age+=delta
	if screen=="walk" and pickup_time>0:
		pickup_time=maxf(0,pickup_time-delta)
		if pickup_time==0:
			last_pickup=""
			last_redraw=clock
			queue_redraw()
	var showing_notice := notice_time>0
	notice_time=maxf(0,notice_time-delta)
	if screen in ["flight","ride"] and age>=Transit.length(vehicle):
		finish_trip()
	if screen=="world":
		advance_world(delta)
	if screen=="map":
		advance_trail(delta,held or multitouch)
	# Give brief entrances a frame per tick, including their last resting
	# frame. Once settled, static screens stop redrawing and idle sprites
	# wake only when their pose or ambient element changes.
	var duration := 0.29
	if screen=="won":
		duration=0.90
	elif screen=="title":
		duration=0.68
	elif screen=="map":
		duration=0.46
	var in_motion := (entering and ambient_motion and age-delta<duration) or screen in ["flight","ride"]
	if in_motion or (showing_notice and notice_time==0) or _needs_idle_redraw():
		last_redraw=clock
		_last_idle_pose=idle_pose()
		queue_redraw()

func _draw() -> void:
	if not is_node_ready() or chapters.is_empty():
		return
	hits.clear()
	match screen:
		"title","quit": title_view()
		"settings": settings_view()
		"licenses": licenses_view()
		"account": account_view()
		"delete_confirm": delete_confirm_view()
		"confirm": confirm_view()
		"world": world_view()
		"map": trail_view()
		"directory": directory_view()
		"closet": closet_view()
		"album": album_view()
		"profile": profile_view()
		"card": card_view()
		"guide": guide_view()
		"walk": walk_view()
		"lost","won": result_view()
		"flight","ride": travel_view()
	if spread() and not compact() and screen not in ["confirm","delete_confirm","walk","lost","won","title","quit","flight","ride","profile","closet","map","world","card","licenses"]:
		companion()
	if not focus_id.is_empty():
		for hit: Dictionary in hits:
			if hit.id==focus_id:
				draw_rect(hit.surface.grow(4),NIGHT,false,7)
				draw_rect(hit.surface.grow(4),YELLOW,false,3)
				break
	if notice_time>0 and screen not in ["walk","quit"]:
		var y := size.y-133.0
		if screen=="title" and spread():
			y=size.y-275
		cut(Rect2(25,y-25,382,50),NIGHT)
		lettering(notice,Vector2(216,y),26,364)
	if a11y_overlay != null:
		a11y_overlay.sync_hits.call_deferred(hits.duplicate())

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
		"account": label="Offline play always works"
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
	velocity=Vector2.ZERO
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
	if dragging and (screen=="world" or (screen=="map" and not page_open)) and map_area().has_point(pressed_at):
		var change := pos-last_pointer
		pan_map(change)
		velocity=(change*1000/maxi(16,now-ticks)).limit_length(2100) if ambient_motion else Vector2.ZERO
	last_pointer=pos
	ticks=now

func swipe(direction: int) -> void:
	match screen:
		"world": turn_chart(direction)
		"map": open_section(section_id+direction)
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
		velocity=Vector2.ZERO
	var hit := pick(pos)
	var displacement := pressed_at-pos
	var key := held_id
	held_id=""
	if screen=="quit" and not dragging and key.is_empty() and not exit_panel.has_point(pressed_at) and not exit_panel.has_point(pos):
		goto("title")
	elif screen=="world" and dragging:
		if world_zoom==1.0 and absf(displacement.x)>65 and absf(displacement.x)>1.5*absf(displacement.y) and map_area().has_point(pressed_at):
			turn_chart(signi(int(displacement.x)))
	elif screen=="map" and dragging:
		if page_open and -displacement.y>46 and absf(displacement.x)<absf(displacement.y):
			close_page()
		elif (page_open or (spread() and not map_area().has_point(pressed_at))) and absf(displacement.x)>61 and absf(displacement.x)>absf(displacement.y):
			swipe(signi(int(displacement.x)))
	elif screen=="map" and page_open and key.is_empty() and pressed_at.y<size.y-100-book_height():
		close_page()
	elif absf(displacement.x)>61 and absf(displacement.x)>1.5*absf(displacement.y):
		swipe(signi(int(displacement.x)))
	elif not dragging and not key.is_empty() and hit.get("id","")==key:
		if screen!="walk" or not board.busy() or board.riding:
			audio.play("tap")
			hit.call.call()
	elif screen=="map" and not dragging and key.is_empty() and not page_open:
		var locked_idx := locked_dot_at(pos)
		if locked_idx>=0:
			say("Finish earlier walks to unlock Walk %d"%(locked_idx+1))
	queue_redraw()

func _gui_input(event: InputEvent) -> void:
	if multitouch:
		return
	if event is InputEventMouseButton:
		if event.button_index==MOUSE_BUTTON_LEFT:
			# Android takes the pointer away when an edge swipe becomes
			# a Back gesture. A cancelled press must never activate a tap.
			if event.canceled:
				held=false
				held_id=""
				velocity=Vector2.ZERO
				queue_redraw()
			elif event.pressed:
				begin(event.position)
			else:
				release_at(event.position)
			accept_event()
		elif event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			var direction := 1 if event.button_index==MOUSE_BUTTON_WHEEL_DOWN else -1
			if screen in ["map","world"]:
				if event.ctrl_pressed or event.meta_pressed:
					magnify(1.15 if direction<0 else 0.87,event.position)
				else:
					pan_map(Vector2(0,direction*65*event.factor))
			else:
				swipe(direction)
			accept_event()
	elif event is InputEventMouseMotion:
		drag_to(event.position)
		mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND if not pick(event.position).is_empty() else Control.CURSOR_ARROW
	elif event is InputEventMagnifyGesture and screen in ["map","world"]:
		magnify(event.factor,event.position)
		accept_event()
	elif event is InputEventPanGesture and screen in ["map","world"]:
		pan_map(-event.delta*13)
		accept_event()

# Android's Back button and completed edge gestures share one notification.
# Escape still dismisses the question without closing the desktop game.
func system_back() -> void:
	match screen:
		"title": goto("quit")
		"quit": exit_requested.emit()
		_: back()

func back() -> void:
	match screen:
		"title": return
		"licenses": goto("settings")
		"closet":
			if wardrobe_grid:
				toggle_wardrobe_grid()
			else:
				goto("title")
		"world": world_back()
		"map":
			if page_open:
				close_page()
			else:
				goto("world")
		"directory": goto(directory_from)
		"flight","ride": finish_trip()
		"confirm": goto("walk")
		"walk":
			if board.riding:
				board.skip_ride()
			elif board.peeking:
				toggle_peek()
			elif board.powered:
				board.active_power=""
				board.key_focus=-1
				board.redraw_layers(true, true)
			elif board.selected:
				board.selected=false
				board.key_focus=-1
				board.redraw_layers(true, true)
			elif not board.busy():
				leave_attempt()
		"lost","won": exit_walk()
		"profile": goto("album")
		"account": goto("settings")
		"delete_confirm": goto("account")
		"card": goto("won")
		"guide": goto(guide_from)
		_: goto("title")

# Tab cycles through the same actions a finger can reach. Never leave
# focus on a disappearing map pin, and keep keyboard use out of name entry.
func menu_key(event: InputEventKey) -> bool:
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
		if fingers.size()>=2 and screen in ["map","world"]:
			multitouch=true
			velocity=Vector2.ZERO
			held=false
			held_id=""
		elif fingers.is_empty():
			multitouch=false
	elif event is InputEventScreenDrag:
		var points := fingers.values()
		fingers[event.index]=event.position
		if multitouch and points.size()==2 and fingers.size()==2 and screen in ["map","world"]:
			var new_points := fingers.values()
			var distance: float = points[0].distance_to(points[1])
			var center: Vector2 = (new_points[0]+new_points[1])*0.5
			var inverse := get_global_transform_with_canvas().affine_inverse()
			var anchor := inverse*center
			if map_area().has_point(anchor):
				magnify(new_points[0].distance_to(new_points[1])/maxf(1,distance),anchor)
				pan_map(anchor-inverse*((points[0]+points[1])*.5))

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_back") or (event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_ESCAPE):
		back()
		get_viewport().set_input_as_handled()
		return
	if screen=="profile":
		return
	if event is InputEventKey and event.pressed and not event.echo:
		# Desktop keyboard board play: Arrows/WASD/Space/Enter control Turing,
		# 1-3 trigger collected powers, P toggles Board 2 peek, R restarts, H/? opens Field Guide.
		if screen=="walk" and focus_id.is_empty():
			if event.keycode==KEY_R and not board.busy():
				leave_attempt(true)
				get_viewport().set_input_as_handled()
				return
			if event.keycode==KEY_P and not board.busy() and course.boards.size()>1 and board.floor_id==0:
				toggle_peek()
				get_viewport().set_input_as_handled()
				return
			if event.keycode in [KEY_H, KEY_QUESTION] and not board.busy():
				guide("walk",course,board.floor_id,board.run)
				get_viewport().set_input_as_handled()
				return
			if event.keycode in [KEY_1, KEY_2, KEY_3]:
				var types := walk_powers()
				var idx: int = int(event.keycode) - int(KEY_1)
				if idx >= 0 and idx < types.size():
					power_pressed(types[idx])
					get_viewport().set_input_as_handled()
					return
			if board.peeking and event.keycode in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER]:
				toggle_peek()
				get_viewport().set_input_as_handled()
				return
			if board.handle_key(event):
				get_viewport().set_input_as_handled()
				return
		if menu_key(event):
			get_viewport().set_input_as_handled()
			return
	if event.is_action_pressed("nav_prev"):
		swipe(-1)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("nav_next"):
		swipe(1)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("nav_up"):
		if screen in ["map","world"]:
			pan_map(Vector2(0,70))
			get_viewport().set_input_as_handled()
	elif event.is_action_pressed("nav_down"):
		if screen in ["map","world"]:
			pan_map(Vector2(0,-70))
			get_viewport().set_input_as_handled()
