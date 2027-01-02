extends SceneTree
## Drive the real shell with a temporary profile, including the controls and
## moving pickups on the family boards. Campaign replay lives in campaign_input.
const Main := preload("res://game/main.gd")
const Player := Main.Player
const Family := Player.Family
const Rules := Player.Rules
const Discoveries := Player.Discoveries
var folder := "user://stories-%d"%Time.get_ticks_usec()
var app: Player
var shell: Main
var errors := 0
var checks := 0

func _initialize() -> void:
	call_deferred("exercise")

func check(ok: bool, message: String) -> void:
	checks+=1
	if not ok:
		errors+=1
		printerr("FAIL ",message)

func boot() -> void:
	shell=Main.new()
	app=Player.new()
	app.book=Player.Designs.new(folder)
	app.profile_path=folder+"/trail.cfg"
	shell.player=app
	root.add_child(shell)
	root.size=Vector2i(390,844)
	shell.size=root.size
	shell.fit_screen()
	app.set_process(false)
	app.board.set_process(false)
	app.audio.enabled=false
	app.age=2.0
	await process_frame

func render() -> void:
	app.age=2.0
	app.queue_redraw()
	await process_frame
	await process_frame
	for hit: Dictionary in app.hits:
		check(app.pick(hit.surface.get_center()).get("id","")==hit.id,app.screen+" tap "+hit.id)
		check(Rect2(Vector2.ZERO,app.size).grow(2).encloses(hit.surface),app.screen+" bounds "+hit.id)

func press(id: String) -> void:
	await render()
	for hit: Dictionary in app.hits:
		if hit.id==id:
			app.begin(hit.surface.get_center())
			app.release_at(hit.surface.get_center())
			return
	check(false,"Missing "+id+" on "+app.screen)

func dismiss() -> void:
	for i in 32:
		if app.screen!="story":
			return
		await press("story_next")
	check(false,"Story did not close")

func teaching() -> void:
	app.travel(120)
	check(app.screen=="title" and not app.profile.has_section("stories"),"No narration for locked previews")
	app.start_level(0)
	check(app.screen=="story" and app.story_pages.size()==1 and "jump" in app.story_pages[0].rules,"One opening card")
	check(app.wrap_story(app.story_pages.front().text,19,346).size()==1,"Only one line to read on the opening card")
	app.board.tap(app.board.run.state.y)
	check(app.board.frozen and not app.board.selected and app.board.run.turns==0,"A lesson cannot play a move")
	for dim in [Vector2i(320,500),Vector2i(844,390),Vector2i(740,770),Vector2i(1024,768),Vector2i(390,844)]:
		shell.size=dim
		shell.fit_screen()
		await render()
	await dismiss()
	check(app.screen=="walk" and not app.board.frozen and app.profile.has_section_key("lessons","jump"),"Dismiss into a live walk")
	app.retry()
	check(app.screen=="walk" and app.board.run.turns==0,"Retry is quiet")
	app.route_index=40
	app.start_level(40)
	check(app.screen=="story","An out-of-order encounter teaches the truck")
	app.turn_story(true)
	check(not app.profile.has_section_key("lessons","blue") and app.screen=="walk","Skip leaves tips unread")
	app.start_level(40)
	await dismiss()
	check(app.profile.has_section_key("lessons","blue"),"Next visit teaches skipped rules")
	app.daily_walk()
	var stories := app.profile.get_section_keys("stories")
	await dismiss()
	check(app.profile.get_section_keys("stories")==stories and app.day!="","Daily only teaches rules")
	app.goto("title")
	shell.queue_free()
	await process_frame
	await boot()
	app.start_level(0)
	check(app.screen=="walk","Acknowledgements persist")
	app.goto("title")
	app.route_index=120
	app.last_chapter=0
	app.travel(120)
	check(app.screen=="story" and app.story_pages.front().id=="departure","Pack before travel")
	await dismiss()
	check(app.screen=="flight","Plane follows packing")
	app.finish_trip()
	check(app.screen=="story" and app.story_pages.front().art=="canal","Skipping flight still shows arrival")
	await dismiss()
	check(app.screen=="map" and app.selected==120,"Restore destination map")
	var tours := [720,400,120]
	for i in tours.size():
		app.route_index=tours[i]
		app.start_level(tours[i])
		if i<2:
			check(app.story_pages.front().text==app.CANAL_LINES[i+1],"Duck story follows visit order")
		else:
			check(app.screen!="story" or app.story_pages.front().art!="canal","No duplicate arrival")
		await dismiss()
	app.goto("stories")
	var count := app.profile.get_section_keys("stories").size()
	await press("travel_stories")
	await dismiss()
	check(app.screen=="stories" and app.profile.get_section_keys("stories").size()==count,"Read-only travel replay")

func family() -> void:
	var saved: Variant = app.profile.get_value("walk","last")
	var route := app.route_index
	var progress := app.complete.duplicate()
	var stamp_count := int(app.profile.get_value("stats","balls",0))
	app.album()
	await press("stories")
	app.profile.set_value("family",str(Family.PODIUM),1)
	app.toggle_race_set()
	check(not app.racing_set,"A stray podium win cannot unlock the set")
	app.profile.erase_section_key("family",str(Family.PODIUM))
	app.start_family(1)
	check(app.screen=="stories","Later family puzzles are locked")
	for i in Family.PAGES.size():
		if i==Family.PHOTO+1:
			app.back()
			await press("prev")
			await press("family_photo")
			check(app.family_index==Family.PHOTO,"The first ten wins still earn the photo")
			app.back()
			await press("next")
			await press("family_play")
		elif i==0:
			await press("family_play")
		else:
			await press("family_next")
		check(app.screen=="story" and app.family_index==i,"Open family walk %d"%i)
		var backdrop: String={5:"reforma",6:"reforma",7:"bellas_artes",9:"bellas_artes",16:"reforma",17:"reforma",18:"reforma"}.get(i+1,"coyoacan")
		check(app.course.place=="coyoacan" and app.walk_backdrop==backdrop,"Family scenery keeps its chapter %d"%i)
		var page: Dictionary=app.story_pages.front()
		check(page.scenery==backdrop and Family.BACKDROPS.get(page.art,"coyoacan")==backdrop,"Portrait matches the walk %d"%i)
		if i in [4,6]:
			app.age=0.94
			await process_frame
		await dismiss()
		if i in [4,6]:
			for dim in [Vector2i(320,500),Vector2i(844,390),Vector2i(768,1024),Vector2i(390,844)]:
				shell.size=dim
				shell.fit_screen()
				await render()
		var plan := app.Solver.solve(app.course)
		var run := app.board.run
		check(plan.minimum>0 and plan.limit==app.limit,"Valid family route %d"%i)
		if not app.pickups().is_empty():
			check(app.pickups().size()==app.course.boards[0].balls.size(),"Every pickup has an icon")
			app.guide("walk",app.course,0,run)
			check(app.guide_place==backdrop,"Guide keeps walk scenery")
			var heading: String={16:"Pit stop",17:"Final lap"}.get(i,"Family errands")
			check(app.tips.any(func(tip: Array)->bool: return tip[1]==heading),"Guide explains "+heading)
			app.back()
		if i==10:
			check(app.profile.has_section_key("lessons","treat"),"Treat pop-up acknowledged")
			app.board.tap(run.state.y)
			app.board.tap(11)
			app.board.advance_time(2.0)
			check(run.turns==1 and run.limit==app.limit+1 and app.last_pickup=="+1 move!","Treat feedback and refund")
			app.retry()
			run=app.board.run
			check(run.limit==app.limit and run.items.get(11)=="steak","Retry replenishes the treat only")
		for action: int in plan.route:
			var power := Rules.action_power(action)
			app.board.tap(run.state.y)
			if not power.is_empty():
				await press("power_"+power)
			var target := action%Rules.USE
			check(target in app.board.highlights(),"Legal highlight for family %d"%i)
			app.board.tap(target)
			app.board.advance_time(2.0)
			await render()
		check(app.screen=="family_win" and run.won() and run.turns==plan.minimum,"Family win %d"%i)
		check(app.family_next()==i+1,"One new walk unlocks")
		check(app.race_unlocked()==(i>=Family.PODIUM),"Finish all three races before the prize")
	check(app.complete==progress and app.route_index==route and app.profile.get_value("walk","last")==saved,"Preserve campaign and bookmark")
	check(app.profile.get_value("stats","balls",0)==stamp_count,"No false ball achievements")
	check(app.race_unlocked() and not app.racing_set,"Finishing the series unlocks without auto-equipping")
	await press("prize")
	var favorite := app.book.favorite
	check(app.wardrobe_index==Player.Designs.BANDANAS.size() and not app.racing_set,"Prize shows a preview")
	for dim in [Vector2i(320,500),Vector2i(844,390),Vector2i(768,1024),Vector2i(390,844)]:
		shell.size=dim
		shell.fit_screen()
		await press("grid_open")
		await press("racing")
	var normal := app.current_outfit()
	await press("race_toggle")
	check(app.current_outfit("snow")==app.Bandana.RACING and favorite==app.book.favorite,"Checkered set overrides the place without changing the favorite")
	await press("race_toggle")
	check(not app.racing_set and app.outfit==normal and app.book.favorite==favorite,"Take off restores the previous bandana")
	await press("racing")
	await press("race_toggle")
	await press("next")
	check(app.racing_set and app.wardrobe_index==0,"Browse Red Heart without equipping")
	await press("equip")
	check(not app.racing_set and app.outfit=="home","Equipping a bandana removes both parts")
	await press("racing")
	await press("race_toggle")
	app.record_memory("home",1,app.outfit)
	check(app.memory_outfit("home","home")==app.Bandana.RACING,"A first-visit photo keeps the complete look")
	check(app.profile.get_value("memories","home").style=="home","Cloud-compatible photo style")
	shell.queue_free()
	await process_frame
	await boot()
	check(app.family_next()==18 and app.racing_set and app.current_outfit()==app.Bandana.RACING,"Wins and racing set survive restart")
	app.album()
	await press("stories")
	await press("prev")
	await press("family_photo")
	check(app.screen=="family_win" and app.family_index==9,"Reopen the family photograph")
	await press("journal")
	check(app.screen=="album" and app.family_index==-1,"Return to journal")
	app.start_level(0)
	check(app.board.outfit==app.Bandana.RACING,"Campaign board wears the racing set")
	check(app.family_index==-1 and app.course.place=="home","Family state cannot leak into campaign")

func check_scenery() -> void:
	var seen := {}
	for key: String in Player.Places.SEATTLE_STOPS:
		for number: int in Player.Places.SEATTLE_STOPS[key]:
			var level: Dictionary=app.book.originals[number-1]
			check(level.place=="seattle" and not seen.has(number),"One Seattle view for walk %d"%number)
			seen[number]=true
			check(Player.Places.walk_scenery(level,number)==key,"Walk %d matches %s"%[number,key])
			check(Player.Places.walk_scenery(level,0)=="seattle","Daily keeps its own background")
	check(Player.Places.walk_scenery({"place":"home"},69)=="home","Respect an edited place")
	check(app.memory_page("seattle").scenery=="kerry_park","Story looks at the Space Needle")
	for key: String in Player.Places.CITY:
		check(ResourceLoader.exists(Player.Places.atlas_path_for(key)),"Imported "+key)
	for style in 4:
		for place: String in ["seattle","redmond","museo","reforma","bellas_artes"]:
			var pot := Player.GardenArt.style_for(place,style)
			check(pot in [0,1,4,5],"Leafy pots in "+place)
			check(Player.GardenArt.sprite("block",pot,3)!=null,"Breezy planter "+place)
		check(Player.GardenArt.style_for("kirkland",style) in [1,3],"Waterfront palette")
		check(Player.GardenArt.style_for("park",style)==style,"Keep the garden palette")

func check_rules() -> void:
	var first := {}
	for i in app.book.originals.size():
		var level: Dictionary=app.book.originals[i]
		for floor_id in level.boards.size():
			for key in Discoveries.keys(level,floor_id):
				if not first.has(key):
					first[key]=i+1
				check(key in Discoveries.DETAILS,"Has rule "+key)
	for key: String in ["jump","blocked","ball","several","ring","mixed","hoop","tunnel_a","pairs","mud","ice1","blue","green","bike","dog","scooter","dig","sheep","pen","gate","roam","dash","diagonal","bark","inventory","scatter","crossing","lift","sign","carry","resize"]:
		check(first.has(key),"Introduces "+key)
	for key: String in Discoveries.DETAILS:
		var copy: String=Discoveries.DETAILS[key][2]
		check(app.wrap_story(copy,19,346).size()<=2,"Short instruction for "+key)
	var sample := Family.level(2)
	check("pause" in Discoveries.keys(sample,0,["bark"]),"A carried Bark can pause new traffic")
	print("First rules ",first)

func legacy_profile() -> void:
	app.profile.clear()
	app.complete={20:true,720:true}
	app.migrate_discoveries()
	check(app.profile.has_section_key("stories","departure"),"Credit a previous trip")
	check(app.profile.has_section_key("lessons","ring") and not app.profile.has_section_key("lessons","green"),"No credit for gaps")
	check(not app.profile.has_section_key("stories","home"),"No catch-up story for an unplayed place")
	app.complete[0]=true
	app.migrate_discoveries()
	check(not app.profile.has_section_key("stories","home"),"Only migrate once")
	app.profile.clear()
	app.route_index=120
	app.last_chapter=0
	app.travel_motion=false
	app.travel(120,true)
	check(app.screen=="story" and app.story_pages[0].id=="departure","Reduced travel still introduces México")
	app.turn_story(true)
	check(app.screen=="story" and app.story_pages[0].has("rules") and app.selected==120,"Skip story preserves rules and destination")
	await dismiss()
	check(app.screen=="walk" and app.profile.has_section_key("stories","xochimilco_0"),"Skipped arrival remains in journal")

func exercise() -> void:
	await boot()
	check_scenery()
	check_rules()
	await teaching()
	await family()
	await legacy_profile()
	shell.queue_free()
	await process_frame
	print("Story and family checks ",checks,", failures ",errors)
	quit(int(errors>0))
