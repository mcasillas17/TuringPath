extends SceneTree
## Draw the real trail on an isolated account. No update to the player's
## Continue point, wardrobe, journey log or workbench is needed.
const Main := preload("res://game/main.gd")
const PHONES := {
	"phone":Vector2i(390,844),"narrow":Vector2i(320,568),"landscape":Vector2i(844,390),
	"tablet":Vector2i(768,1024),"wide":Vector2i(1024,768),"book":Vector2i(713,817),"tabletop":Vector2i(400,840),
	"square":Vector2i(600,560)
}
const RIDES := [[39,40,"bus"],[54,55,"ferry"],[119,120,"plane"],[134,135,"trajinera"]]
var app := Main.Player.new()
var shell := Main.new()
var surface := SubViewport.new()
var folder := "user://trail-%d"%Time.get_ticks_usec()
var output := ""
var form := ""
var failures := 0
var samples := 0
var taps := 0

func _initialize() -> void:
	app.introductions=false # Returning player. See stories and campaign_input for first visits.
	call_deferred("tour")

func check(ok: bool, message: String) -> void:
	if not ok:
		if failures<12:
			printerr("FAIL ",form," ",app.screen," ",app.focus_index+1," ",message)
		failures+=1

func frame(name: String) -> void:
	await process_frame
	app.queue_redraw()
	await RenderingServer.frame_post_draw
	samples+=1
	if not output.is_empty() and not name.is_empty():
		check(surface.get_texture().get_image().save_png(output.path_join(form+"-"+name+".png"))==OK,"Save image")
	var bounds := Rect2(Vector2.ZERO,surface.size).grow(1.0)
	var seen: Array[Rect2]=[]
	for hit: Dictionary in app.hits:
		taps+=1
		var rect: Rect2=app.get_global_transform()*hit.surface
		check(bounds.encloses(rect),"Outside visible area "+hit.id)
		check(app.pick(hit.rect.get_center()).get("id","")==hit.id,"Hit target "+hit.id)
		for prev in seen:
			var conflict := prev.intersection(rect)
			check(minf(conflict.size.x,conflict.size.y)<3,"Overlap "+hit.id+" "+str(conflict))
		seen.append(rect)
	if app.screen=="map":
		check(has("playpin") and has("locate") and not has("jump") and has("show"),"Missing map controls")
		if app.spread() or app.page_slide==1:
			check(has("level%d"%app.focus_index),"Missing stamp")
		elif app.page_slide==0:
			check(has("stamps"),"Stamp book shortcut")

func has(key: String) -> bool:
	return app.hits.any(func(h: Dictionary) -> bool: return h.id==key)

func press(key: String) -> void:
	for hit: Dictionary in app.hits:
		if hit.id==key:
			var p: Vector2=hit.surface.get_center()
			app.begin(p)
			app.release_at(p)
			return
	check(false,"Missing "+key)

func fit(label: String) -> void:
	form=label
	var shape: Vector2i=PHONES[label]
	app.tabletop=label=="tabletop"
	surface.size=shape
	shell.size=shape
	shell.fit_screen()

func examine() -> void:
	app.profile=ConfigFile.new()
	app.complete.clear()
	app.route_index=0
	for visit in app.chapters:
		visit.count=0
	for i in app.chapters.size():
		var c := app.chapters[i]
		var pins := [c.start,c.last]
		if i<16:
			pins.insert(1,floori((c.start+c.last)*0.5))
		for index: int in pins:
			# Recreate a campaign that has reached this point in order.
			for prior in range(app.route_index,index):
				app.complete[prior]=true
				app.chapters[app.find_chapter(prior)].count+=1
			app.route_index=index
			app.arrive(index,false)
			app.age=1.5
			await frame("%03d-%s"%[index+1,c.place] if form=="phone" and index==c.start else "")
			check(app.map_sheet!=null,"Missing map")
			check(has("dot%d"%index),"The current walk is visible on arrival")
			var scene := app.painting()
			var dot := scene.position+scene.size*app.walk_point(index)
			check(app.field_rect().grow(-36).has_point(dot),"Selected dot clears map controls")
			if form=="landscape" and c.place=="kirkland" and i<16:
				check(not app.can_scroll_trail(),"Five Kirkland stops fit even on a short landscape pane")
			check(not has("dot%d"%(index+app.FRONTIER)),"Walks beyond the rolling frontier are locked")
			check(app.revealed==floori(i/16.0),"Discoveries stay in the visited place")
			if index==c.start and form=="phone" and i<16:
				var old_image := surface.get_texture().get_image().get_data()
				app._process(.83)
				await frame("")
				check(old_image!=surface.get_texture().get_image().get_data(),"Ambient details animate in "+c.place)
			if not app.spread():
				check(app.painting().position.x<=app.view_rect().position.x+1 and app.painting().end.x>=app.view_rect().end.x-1,"Artwork must fill the tablet")
			if i==1 and index==24:
				check(app.revealed==0,"Later visits must still be hidden")

			try_pinch(app.map_area().get_center())
			await frame("full-"+c.place if i>=32 and index==c.start and form=="phone" else "")
			if not app.spread():
				press("stamps")
				app._process(1.0)
				await frame("stamps" if index==24 else "")
	for row: Array in RIDES:
		app.arrive(row[0],false)
		app.travel(row[1])
		check(app.vehicle==row[2] and app.screen in ["flight","ride"],"Enter "+row[2])
		app.age=app.Transit.length(row[2])/2.0
		await frame(row[2])
		press("land")
		check(app.screen=="map" and app.selected==row[1],"Skip to destination")
		app.travel(row[0])
		app._process(4.0)
		check(app.screen=="map" and app.selected==row[0],"Automatic return")
	for direction in [-1,1]:
		app.pan_map(Vector2(0,direction*3000))
		for offset in [Vector2(-500,-400),Vector2(900,750),Vector2(-500,0)]:
			app.pan_map(offset)
			await frame("")

func world_coverage() -> void:
	var resume := app.route_index
	for shape: String in PHONES:
		fit(shape)
		for first in [0,16,32]:
			app.arrive(app.chapters[first].start,false)
			app.goto("world")
			await frame("area%d"%first)
			check(has("place%d"%first) and has("atlas"),"Open on the current detailed area")
			var paintings := {}
			for area in 7:
				if area>0:
					press("area_next")
					app._process(.55)
					await frame("detail%d"%area if first==0 and form=="phone" else "")
				check(app.area_id()==area and not app.overview,"Browse the seven subworlds")
				paintings[app.chart.resource_path]=true
				var starts := [0,2,4,8,10,12,14,16]
				for offset in 16:
					check(has("place%d"%(first+offset))==(offset>=starts[area] and offset<starts[area+1]),"Place membership %d"%offset)
				check(has("area_prev")==(area>0) and has("area_next")==(area<6),"Only reachable areas have arrows")
			check(paintings.size()==7,"Each subworld has a distinct painting")
			press("atlas")
			app._process(.55)
			await frame("")
			check(app.overview and app.region(app.world_stop),"Open the regional map from a subworld")
			app.back()
			await frame("")
			check(not app.overview and app.area_id()==6,"Back keeps the same subworld")
			press("atlas")
			app._process(.55)
			await frame("")
			press("washington")
			app._process(.55)
			await frame("world%d"%first)
			for id in range(first,first+16):
				check(has("place%d"%id)==(id<first+10),"Only Washington %d"%id)
			press("mexico")
			app._process(.5)
			await frame("mexico%d"%first)
			for id in range(first,first+16):
				check(has("place%d"%id)==(id>=first+10),"Only México %d"%id)
			check(app.selected==app.chapters[first].start and app.route_index==resume,"Browsing regions never travels")
			var center := app.world_field().get_center()
			try_pinch(center)
			var before := app.world_at
			app.pan_map(Vector2(-98,-112))
			await frame("")
			check(app.world_zoom==1 and app.world_at==before,"Regional map stays fixed")
			press("locate")
			await frame("")
			check(app.world_zoom==1 and app.world_stop==app.find_chapter(resume),"Find Turing")
			press("atlas")
			await frame("")
			press("show")
			await frame("")
			app.back()
			await frame("")
			check(app.screen=="world","Directory returns to the world")
	fit("phone")
	for id in app.chapters.size():
		app.arrive(app.chapters[id].start,false)
		app.goto("world")
		await frame("")
		press("atlas")
		app._process(.6)
		await frame("")
		press("place%d"%id)
		app._process(.6)
		await frame("")
		check(app.screen=="world" and not app.overview and app.world_stop==id,"Overview opens the chosen subworld")
		press("place%d"%id)
		app._process(.2)
		await frame("")
		check(has("land") and app.world_zoom>1,"Zoom to place")
		if id%2==0:
			press("land")
		else:
			app._process(.5)
		check(app.screen=="map" and app.chapter==id,"Enter place %d"%id)
		app.back()
		check(app.screen=="world" and app.world_stop==id,"Return to the same place")
	app.arrive(119,false)
	app.goto("world")
	await frame("")
	var middle := app.world_field().get_center()
	app.begin(middle)
	app.drag_to(middle-Vector2(110,0))
	app.release_at(middle-Vector2(110,0))
	app._process(.55)
	await frame("")
	check(app.region(app.world_stop) and app.screen=="world","Swipe to México")
	press("place10")
	app._process(.55)
	check(app.screen=="flight" and app.destination==120,"Fly to an unlocked place")
	app.back()
	check(app.screen=="map" and app.selected==120,"Skipping a flight arrives in Xochimilco")
	app.back()
	await frame("")
	press("area_prev")
	app._process(.55)
	await frame("")
	press("place9")
	app._process(.55)
	check(app.screen=="flight" and app.destination==100,"Return by plane to the start of the completed chapter")
	app._process(4)
	check(app.screen=="map" and app.selected==100 and app.route_index==resume,"Fly back without changing Continue")
	app.ambient_motion=false
	app.travel_motion=false
	app.goto("world")
	app.turn_chart(1)
	await frame("")
	check(app.cloud_time==1 and app.area_id()==4,"Instant subworld navigation")
	var quiet := surface.get_texture().get_image().get_data()
	app._process(.72)
	await frame("")
	check(quiet==surface.get_texture().get_image().get_data(),"Quiet maps stay still")
	try_pinch(middle)
	app.begin(middle)
	app.drag_to(middle-Vector2(120,0))
	app.release_at(middle-Vector2(120,0))
	check(app.area_id()==5 and app.world_zoom==1,"Swiping still changes areas after a pinch")
	app.turn_chart(-1)
	app.open_overview()
	app.enter_place(11)
	check(not app.overview and app.world_stop==11,"Inspect Coyoacán with motion off")
	app.enter_place(11)
	check(app.screen=="map" and app.map_key=="coyoacan","Instant trip reaches the local trail")
	app.travel_motion=true
	for c in app.chapters:
		app.arrive(c.start,false)
		check(app.route.points.size()==c.last-c.start+1,"One dot per walk")
		for index in range(c.start,c.last+1):
			app.preview_stamp(index)
			await frame("")
			press("dot%d"%index)
			check(app.focus_index==index and app.route_index==resume,"Reach walk %d"%(index+1))
	app.ambient_motion=true

func replay_coverage() -> void:
	fit("phone")
	# Find after a replay must move the departure point with the marker.
	for index in 10:
		app.complete[index]=true
	app.chapters[0].count=10
	app.route_index=10
	app.arrive(0,false)
	app.goto("world")
	await frame("")
	press("locate")
	await frame("find-after-replay")
	check(app.world_stop==1 and app.departure_pin(1)==1 and app.selected==0,"Find locates Marymoor and preserves the replay bookmark")
	press("place1")
	app._process(.18)
	await frame("open-after-replay")
	check(app.journey==null and app.dive_to==1,"Tapping Marymoor zooms in without walking from Home")
	app._process(.5)
	check(app.screen=="map" and app.selected==10,"The occupied stop opens its local trail")
	app.arrive(0,false)
	app.goto("title")
	app.goto("world")
	app.enter_place(0)
	check(app.journey!=null and app.journey.position.is_equal_approx(app.world_pin(1)),"Title Map also starts journeys from the campaign marker")
	app.back()
	app.goto("title")
	app.travel(10)
	check(app.journey!=null and app.last_chapter==0 and app.journey.position.is_equal_approx(app.world_pin(0)),"A trip from Continue keeps the actual departure until arrival")
	app.back()

func stroll_coverage() -> void:
	var resume := app.route_index
	var bookmark: Variant=app.profile.get_value("walk","last",-1)
	# The ferry itinerary changes after the first tour. Check both charts
	# and both directions, including all intermediate stops on long trips.
	for tour in [0,16,32]:
		for slot in 15:
			if slot==9:
				continue
			var id: int=tour+slot
			var same := app.Areas.index_for(slot)==app.Areas.index_for(slot+1)
			for whole in [true,false] if same else [true]:
				var a := app.path_between(id,id+1,whole)
				var b := app.path_between(id+1,id,whole)
				var pins: Dictionary=app.PINS if whole else app.Areas.PINS
				check(a.points[0]==pins[app.chapters[id].place] and a.points[-1]==pins[app.chapters[id+1].place],"Travel between the two painted pins")
				check(a.points.size()==app.road_bends(id,whole).size()+2,"Follow every bend")
				for n in 17:
					var at := n*a.length/16.0
					check(a.sample(at).distance_to(b.sample(b.length-at))<.01,"Reverse the same road")
				for span: Vector2 in a.crossings:
					check(span.x>0 and span.x<span.y and span.y<a.length,"Walk to and from the docks")
					a.distance=(span.x+span.y)*.5
					b.distance=b.length-a.distance
					check(a.afloat() and b.afloat(),"Ferry in either direction")

	fit("phone")
	app.arrive(9,false)
	app.goto("world")
	app._process(.6)
	await frame("")
	press("place1")
	check(app.journey!=null and app.destination==10 and not app.overview,"Walk from the apartment to Marymoor")
	if not app.journey:
		return
	var trip := app.journey
	check(app.map_stage.route_path.curve==trip.curve,"The stage and the walk share one Curve2D")
	app._process(trip.lead+trip.duration*.25)
	await frame("leave-home")
	var before := app.world_at
	check(has("land") and app.hits.size()==1 and app.world_zoom>1,"Travel takes over the chart")
	app.pan_map(Vector2(90,80))
	try_pinch(app.world_field().get_center())
	app.turn_chart(1)
	check(before==app.world_at and app.world_stop==1,"Panning and browsing cannot displace the camera")
	app._process(trip.duration*.25)
	await frame("bridge")
	check(app.world_at.distance_to(before)>.04 and trip.position.distance_to(app.world_at)<.09,"Follow Turing across the bridge")
	check(app.map_stage.follower.position.distance_to(trip.position*app.CHART_SIZE)<.1,"The map follower and Turing use the same distance")
	check(app.last_chapter==0 and app.selected==9,"A trip commits only on arrival")
	for shape: String in PHONES:
		fit(shape)
		await frame("stroll")
		var field := app.world_field()
		var paws := field.get_center()+(trip.position-app.world_at)*app.world_size()
		check(field.grow(-30).has_point(paws),"Resizing keeps the walker in frame")
	app._process(6)
	check(app.screen=="map" and app.selected==10 and app.journey==null,"Arrive at Marymoor")
	fit("phone")
	app.back()
	app.enter_place(0)
	app._process(1.1)
	await frame("return-home")
	press("land")
	check(app.screen=="map" and app.last_chapter==0,"Tap skips a return walk")
	app.goto("world")
	app.turn_chart(1)
	app.enter_place(3)
	app._process(.9)
	await frame("regional-walk")
	check(app.overview and app.journey.points.has(app.PINS.park) and app.journey.points.has(app.PINS.redmond),"Cross areas via their intermediate places")
	app.back()
	check(app.screen=="map" and app.chapter==3,"Back skips a regional walk")
	app.arrive(app.chapters[4].start,false)
	app.directory()
	app.travel(app.chapters[20].start)
	check(app.journey!=null and app.journey.points[0]==app.Areas.PINS.bainbridge and app.journey.points[-1]==app.Areas.PINS.seattle,"Use the destination tour’s ferry order")
	app.back()
	app.arrive(app.chapters[5].start,false)
	app.goto("world")
	app.enter_place(6)
	app._process(app.journey.lead+app.journey.duration*.5)
	await frame("pier")
	check(app.journey.afloat(),"Take the ferry between Seattle and Alki")
	check(app.map_stage.follower.position.distance_to(app.journey.position*app.CHART_SIZE)<.1,"The ferry follows the water crossing")
	app.back()
	app.arrive(10,false)
	app.preview_stamp(14)
	app._process(.6)
	await frame("walk-dots")
	check(app.steps!=null and app.steps.points.size()==49,"Four curved legs share their endpoints")
	app._process(5)
	check(app.steps==null and app.focus_index==14 and app.selected==10,"Previewing keeps the saved walk")
	app.preview_stamp(10)
	app.pan_map(Vector2(0,-40))
	check(app.steps==null,"A drag takes over a moving trail camera")
	app.open_section(app.section_id)
	app.preview_stamp(13)
	app._process(.22)
	fit("landscape")
	await frame("")
	check(not app.steps and not app.page_open and app.focus_index==13,"Unfolding finishes the stamp preview")
	fit("phone")
	check(app.route_index==resume and app.profile.get_value("walk","last",-1)==bookmark,"Travel and previews preserve Continue")
	app.arrive(9,false)
	app.travel(10,true)
	app._process(8)
	check(app.screen=="walk" and app.selected==10 and app.board.run.turns==0,"Next walk starts the intended puzzle after traveling")
	app.travel_motion=false
	app.travel(0)
	app.preview_stamp(1)
	check(app.screen=="map" and app.selected==0 and not app.journey and not app.steps,"Travel animations off")
	app.travel_motion=true

func stamp_coverage() -> void:
	fit("phone")
	var resume := app.route_index
	var total := 0
	for id in range(32,48):
		app.arrive(app.chapters[id].start,false)
		for n in app.sections.size():
			app.open_section(n)
			app._process(.6)
			await frame("")
			var site := app.sections[n]
			for k in range(site.start,site.last+1):
				press("level%d"%k)
				check(app.focus_index==k and app.route_index==resume,"Selectable stamp %d"%(k+1))
				total+=1
	check(total==840,"Every walk must have a selectable stamp")
	app.arrive(21,false)
	app.open_section(1)
	app._process(.14)
	await frame("sliding")
	check(not has("level21"),"Moving stamps cannot take input")
	app._process(.34)
	await frame("")
	var loaded := ConfigFile.new()
	check(loaded.load(app.profile_path)==OK and loaded.get_value("discoveries","park")==2,"Revealed park saved")
	check(not loaded.has_section_key("walk","next"),"Map exploration alone never advances Continue")
	fit("landscape")
	await frame("")
	check(has("level21") and not app.page_open,"Opening a fold keeps the selection")
	fit("phone")
	await frame("")
	check(not app.page_open,"Return to phone without an orphaned page")
	app.arrive(0,false)
	var original := app.focus_index
	var original_frame := app.painting()
	var a := Vector2(91,460)
	var b := Vector2(287,483)
	for finger in 2:
		var event := InputEventScreenTouch.new()
		event.index=finger
		event.position=a if finger==0 else b
		event.pressed=true
		app._input(event)
	var motion := InputEventScreenDrag.new()
	motion.index=1
	motion.position=b+Vector2(80,0)
	app._input(motion)
	for finger in 2:
		var event := InputEventScreenTouch.new()
		event.index=finger
		event.pressed=false
		app._input(event)
	check(app.painting()==original_frame and app.focus_index==original and not app.multitouch and not app.held,"Pinch without selection")

func interactions() -> void:
	fit("phone")
	app.arrive(21,false)
	var resume := app.route_index
	var here := app.map_area().get_center()
	var extent := app.map_extent()
	try_pinch(here)
	var before := app.camera_at
	app.begin(here)
	app.drag_to(here+Vector2(-112,64))
	app.release_at(here+Vector2(-112,64))
	check(app.map_extent()==extent and app.camera_at.x==before.x and app.camera_at.y!=before.y and app.chapter==1 and not app.page_open,"Only vertical scrolling in the park")
	check(app.selected==21 and app.route_index==resume,"Browsing leaves both saved positions intact")
	app.recenter()
	app._process(.5)
	await frame("park")
	press("stamps")
	app._process(1)
	await frame("page")
	press("level23")
	check(app.screen=="map" and app.focus_index==23 and app.selected==21,"Stamp previews a walk")
	await frame("")
	press("playpin")
	check(app.screen=="walk" and app.selected==23 and app.route_index==resume,"Play selected stamp")
	app.exit_walk()
	app.arrive(220,false)
	await frame("")
	check(app.revealed>=1,"Second visit")
	app.arrive(540,false)
	await frame("")
	check(app.revealed==2,"Third visit")
	app.arrive(21,false)
	try_pinch(app.map_area().get_center())
	await frame("")
	check(app.revealed==2 and app.sections[app.site_for(540)].start==540,"Old walks keep discoveries")
	app.open_section(app.site_for(540))
	app._process(1)
	await frame("")
	check(app.focus_index==540 and app.route_index==resume,"Browse visits without changing Continue")
	app.back()
	check(not app.page_open and app.screen=="map","Dismiss page")
	app.arrive(39,false)
	app.travel(40)
	check(app.vehicle=="bus" and app.screen=="ride","Trip from the park")
	fit("book")
	await frame("fold")
	app.back()
	check(app.selected==40 and app.screen=="map","Back skips after changing displays")
	app.arrive(54,false)
	app.travel(55,true)
	app._process(4.0)
	check(app.selected==55 and app.screen=="walk" and app.board.run.turns==0,"Automatic arrival starts intended puzzle")
	app.travel_motion=false
	for row: Array in RIDES:
		app.arrive(row[0],false)
		app.travel(row[1])
		check(app.selected==row[1] and app.screen=="map","Travel motion off "+row[2])
	app.ambient_motion=false
	app.arrive(119,false)
	await frame("")
	var quiet := surface.get_texture().get_image().get_data()
	app._process(0.71)
	await frame("")
	check(quiet==surface.get_texture().get_image().get_data(),"No incidental motion when disabled")

func park_return() -> void:
	fit("square")
	app.profile=ConfigFile.new()
	app.ambient_motion=true
	app.complete.clear()
	for visit in app.chapters:
		visit.count=0
	app.route_index=10
	app.arrive(10,false)
	await frame("fetch-field")
	check(has("dot10"),"Fetch Field and Turing visible at entry")
	try_pinch(app.map_area().get_center())
	await frame("overview")
	var edge := Vector2(-81,348)
	var view := app.painting()
	try_pinch(edge)
	check(app.painting()==view,"Tablet margins do not magnify the map")
	app.complete.erase(220)
	app.route_index=220
	app.start_level(220)
	app.finish_walk()
	check(app.screen=="won" and 220 in app.complete,"Next walk marked complete")
	app.goto("map")
	check(app.previous_visit==0 and app.revealed==1,"Win before opening the park still lifts the clouds")
	app.goto("title")
	app.goto("map")
	check(app.previous_visit==1 and app.revealed==1,"Riverside reveal happens only once")
	app.profile.erase_section("discoveries")
	app.save_profile()
	app.load_campaign()
	app.route_index=10
	app.arrive(10,false)
	check(app.previous_visit==1 and app.revealed==1,"Pre-map saves retain previously completed visits")

func try_pinch(center: Vector2) -> void:
	var event := InputEventMagnifyGesture.new()
	event.position=center
	event.factor=2.0
	app._gui_input(event)

func fixed_scale() -> void:
	fit("phone")
	app.arrive(0,false)
	var home := app.painting()
	try_pinch(app.field_rect().get_center())
	app.pan_map(Vector2(80,-120))
	check(app.painting()==home,"Short trail ignores magnification and dragging")
	app.route_index=0
	app.preview_stamp(1)
	app._process(.35)
	check(app.steps!=null and app.painting()==home,"Turing walks across the lobby while the camera stays still")
	app._process(5)
	app.open_section(0)
	app._process(1)
	check(app.painting().size==home.size,"Opening Stamps does not zoom")
	app.close_page()
	app._process(1)
	app.goto("title")

func chart_residency() -> void:
	fit("phone")
	app.goto("world")
	app.show_chart(0,true,false)
	var washington: WeakRef = weakref(app.chart)
	app.switch_region(true)
	var mexico: WeakRef = weakref(app.chart)
	check(mexico.get_ref()!=washington.get_ref(),"Switching regions changes paintings")
	app.switch_region(false)
	check(app.chart!=null and washington.get_ref()==app.chart,"A round trip between region tabs reuses the chart")
	app.browse_world()
	for page in ceili(app.chapters.size()/4.0):
		app.directory_page=page
		app.age=1
		await process_frame
		app.queue_redraw()
		await RenderingServer.frame_post_draw
		# Canvas draw commands keep RIDs, not a strong reference to each texture.
		for i in range(page*4,mini(page*4+4,app.chapters.size())):
			var path := PlaceBackdrop.atlas_path_for(app.chapters[i].place)
			if not path.is_empty():
				check(ResourceLoader.has_cached(path),"Visible thumbnail lost its sheet on page %d: %s"%[page+1,path])
	app.goto("title")
	await process_frame
	await RenderingServer.frame_post_draw
	check(washington.get_ref()==null and mexico.get_ref()==null,"Returning to the title releases both region charts")
	check(app._directory_art.is_empty(),"Closing the directory releases page references")

func tour() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		output=args[0]
		if not output.is_absolute_path() or DirAccess.make_dir_recursive_absolute(output)!=OK or not DirAccess.get_files_at(output).is_empty():
			printerr("Choose an empty output directory")
			quit(1)
			return
	app.book=app.Designs.new(folder)
	app.profile_path=folder+"/trail.cfg"
	shell.player=app
	root.add_child(surface)
	surface.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	surface.add_child(shell)
	app.audio.enabled=false
	app.set_process(false)
	app.board.set_process(false)
	fixed_scale()
	await chart_residency()
	await replay_coverage()
	app.clock=3.4
	for label: String in PHONES:
		fit(label)
		await examine()
	await world_coverage()
	await stamp_coverage()
	await stroll_coverage()
	await interactions()
	await park_return()
	surface.queue_free()
	await process_frame
	check(PlaceBackdrop.cached_sheet_count()==0,"Closing the atlas releases scenery sheets")
	for file in DirAccess.get_files_at(folder):
		DirAccess.remove_absolute(folder.path_join(file))
	DirAccess.remove_absolute(folder)
	print("Trail review: ",samples," frames, ",taps," actions, ",failures," failures")
	quit(int(failures>0))
