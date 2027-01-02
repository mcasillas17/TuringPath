extends SceneTree
## Campaign access on a new device and after upgrading an old playtest.
const Player := preload("res://journey/player.gd")
var app: Player
var folder := "user://locks-%d"%Time.get_ticks_usec()
var failures := 0

func _initialize() -> void:
	call_deferred("check_progression")

func check(ok: bool, message: String) -> void:
	if not ok:
		failures+=1
		printerr("FAIL ",message)

func frame() -> void:
	app.queue_redraw()
	await process_frame
	await process_frame

func boot() -> void:
	if app:
		app.queue_free()
		await process_frame
	app=Player.new()
	app.introductions=false
	app.book=app.Designs.new(folder)
	app.profile_path=folder+"/trail.cfg"
	root.add_child(app)
	app.size=Vector2(432,844)
	app.audio.enabled=false
	app.board.set_process(false)
	app.travel_motion=false
	app.ambient_motion=false
	await frame()

func has(id: String) -> bool:
	return app.hits.any(func(h: Dictionary) -> bool: return h.id==id)

func win(index: int) -> void:
	app.start_level(index)
	check(app.screen=="walk" and app.selected==index,"Start walk %d"%(index+1))
	for action: int in app.book.answer.route:
		app.board.take_off(action)
		app.board.advance_time(2)
	check(app.screen=="won" and index in app.complete,"Record win %d"%(index+1))

func check_progression() -> void:
	await boot()
	app.goto("map")
	await frame()
	check(not has("jump") and has("playpin") and has("locate"),"No walk keypad in the footer")
	app.open_section(0)
	await frame()
	check(has("level0") and has("level2") and not has("level3"),"Rolling frontier opens the first three walks")
	app.preview_stamp(3)
	check(app.focus_index==0,"Locked stamp beyond frontier cannot replace selection")
	app.close_page()
	app.directory()
	await frame()
	check(has("dest0") and not has("dest1"),"Marymoor is locked")
	app.travel(10)
	check(app.screen=="directory" and app.selected==0,"No trip to a locked destination")
	app.goto("title")
	app.level_chosen.emit(839)
	check(app.screen=="title" and not app.profile.has_section_key("walk","last"),"No indirect start or save for a locked walk")
	app.start_level(0)
	app.retry()
	app.exit_walk()
	app.start_level(3)
	check(app.screen=="map" and app.route_index==0,"Retry and exit do not open walks beyond the frontier")
	win(0)
	check(app.route_index==1 and app.walk_unlocked(3),"A win advances the rolling frontier")
	await boot()
	check(app.selected==1 and app.focus_index==1,"Restart on the win screen points to the next walk")
	app.goto("map")
	check(app.focus_index==1,"The trail opens on the same walk as Continue")
	app.play_preview()
	check(app.selected==1 and app.screen=="walk","Next walk is playable")
	await boot()
	check(app.route_index==1 and app.selected==1 and 0 in app.complete,"Unlock and win survive restart")
	win(0)
	check(app.route_index==1,"A replay cannot skip a walk")
	# An old profile may have a win beyond the first gap, plus a saved
	# bookmark pointing even farther ahead. Neither can unlock a new walk.
	for legacy in [2,4,19]:
		app.book.select(legacy)
		app.book.record_completion()
	app.book.select(21)
	app.book.record_completion()
	app.profile.set_value("player","portrait","redmond")
	app.profile.set_value("player","avatar",2)
	var old := FileAccess.open(folder.path_join("wardrobe.json"),FileAccess.WRITE)
	old.store_string(JSON.stringify({"unlocked":["home","redmond"],"favorite":"redmond"}))
	old.close()
	app.profile.set_value("walk","last",720)
	app.profile.set_value("walk","next",720)
	app.profile.set_value("discoveries","park",2)
	app.save_profile()
	await boot()
	check(app.route_index==1 and app.selected==1,"Ignore stale bookmarks")
	check(app.book.unlocked==["home"] and app.book.favorite=="auto" and 19 in app.complete,"Keep an old win but lock the skipped reward")
	app.closet()
	app.wardrobe_index=3
	await frame()
	check(not has("equip") and has("auto") and has("unlock"),"Locked print shows campaign progress and Match place")
	app.wear("redmond")
	check(app.book.outfit(false)=="home","A locked favorite cannot be restored")
	app.goto("map")
	app.directory()
	await frame()
	check(has("dest1") and not has("dest17"),"Earlier wins allow replays, discoveries grant nothing")
	app.travel(21)
	check(app.selected==21 and app.screen=="map","Old win remains reachable")
	app.open_section(1)
	await frame()
	check(has("level21") and not has("level20") and not has("level22"),"Only the earned stamp opens")
	app.open_section(2)
	check(app.section_id==1 and app.focus_index==21,"Swiping cannot unlock Agility")
	win(21)
	check(app.book.unlocked==["home"] and app.board.outfit=="home","A future park win cannot unlock or wear a print")
	app.onward()
	check(app.screen=="walk" and app.selected==1,"Continue from a detached replay returns to the first gap")
	win(1)
	check(app.route_index==3,"An old win counts once the gap closes")
	app.goto("map")
	check(app.focus_index==3,"The map highlights the new walk past the old win")
	win(3)
	app.onward()
	check(app.selected==5,"Next skips a previously won walk")
	win(1)
	check(app.route_index==5,"Replay preserves the first open walk")
	for i in range(5,10):
		win(i)
	check(app.reward=="park" and app.book.unlocked==["home","park"],"Earn Tennis Ball at walk 10")
	check(app.route_index==10,"Finish the apartment to unlock Marymoor")
	app.exit_walk()
	check(app.screen=="map" and app.focus_index==10 and app.map_key=="park","Map crosses to the next location after a win")
	await boot()
	check(app.selected==10 and app.chapter==1,"A new chapter survives relaunch before starting its first walk")
	app.start_level(6)
	await boot()
	app.goto("world")
	check(app.world_stop==1 and app.route_index==10,"The world keeps the next campaign stop during a replay")
	app.enter_place(0)
	check(app.screen=="map" and app.focus_index==6,"Returning to the replay’s place remembers the last walk")
	# Winning a replay stores a per-chapter replay bookmark too.
	win(6)
	app.back()
	app.back()
	app.enter_place(0)
	check(app.screen=="map" and app.focus_index==6,"Per-chapter replay bookmark survives a completed replay")
	app.back()
	app.enter_place(1)
	app.play_preview()
	check(app.selected==10 and app.screen=="walk","Across a chapter boundary")
	app.exit_walk()
	app.open_section(1)
	check(app.focus_index==21,"A partially locked section selects a playable stamp")
	check(app.portrait_index()==0,"A locked portrait falls back to Red Heart")
	check(app.next_bandana().contains("1–40"),"Journal shows the full range for Evergreen")
	for i in range(10,38):
		app.book.select(i)
		app.book.record_completion()
		app.complete[i]=true
		app.chapters[app.find_chapter(i)].count+=1
	app.book.select(39)
	app.book.record_completion()
	app.complete[39]=true
	app.chapters[app.find_chapter(39)].count+=1
	app.route_index=38
	win(38)
	check(app.reward=="redmond" and app.book.unlocked==["home","park","redmond"],"Reach the previously won Evergreen milestone")
	app.put_on_reward()
	await boot()
	check(app.route_index==40 and app.book.favorite=="redmond" and app.portrait_index()==2,"Restored print persists and the old win counts")
	# World map bug fix: after replaying in Home (area 0), opening Map / find_turing keeps Turing visible on active frontier (area 1).
	app.start_level(0)
	app.exit_walk()
	app.goto("title")
	app.goto("world")
	await frame()
	check(app.world_stop==2 and app.area_id()==1,"Title Map opens active Eastside subworld after Home replay")
	app.turn_chart(-1)
	app.find_turing()
	check(app.world_stop==2 and app.area_id()==1,"Find Turing returns to active frontier subworld")
	# Overview Tour switcher works directly without leaving world view.
	app.open_overview()
	app.switch_tour(1)
	check(app.overview and floori(app.world_stop/16.0)==1,"Overview Tour switcher changes tours in one tap")
	app.queue_free()
	await process_frame
	for file in DirAccess.get_files_at(folder):
		DirAccess.remove_absolute(folder.path_join(file))
	DirAccess.remove_absolute(folder)
	print("Campaign progression: ",failures," failures")
	quit(int(failures>0))
