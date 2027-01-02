extends "res://journey/results.gd"

const Discoveries := preload("res://journey/discoveries.gd")
const Family := preload("res://core/family_walks.gd")
const PHOTO_LINE := "Mamá set the timer. My brother held up the ball. Click!"
const CANAL_LINES := [Discoveries.LINES.xochimilco, "He remembered exactly where we’d seen the duck.", "This time, I was the one who spotted it first."]
var introductions := true
var story_pages: Array[Dictionary] = []
var story_step := 0
var story_done: Callable
var story_replay := false
var skip_arrival := false
var taught_this_walk: Array[String] = []

func tour_story(place: String, index: int) -> String:
	if place != "xochimilco":
		return place
	return "xochimilco_%d" % (0 if index < 200 else (1 if index < 520 else 2))

func archive_story(key: String) -> void:
	if profile.has_section_key("stories",key):
		return
	var order := 0
	if key.begins_with("xochimilco_"):
		for i in 3:
			order += int(profile.has_section_key("stories","xochimilco_%d"%i))
	profile.set_value("stories",key,order)

func migrate_discoveries() -> void:
	if not introductions or profile.has_section_key("discovery","v1") or not book.save_repo.last_error.is_empty():
		return
	# Credit individual wins only. A playtester may have skipped entire chapters.
	for i: int in complete:
		var level: Dictionary = book.levels[i]
		if level.place in Catalog.MEXICO:
			archive_story("departure")
		archive_story(tour_story(level.place,i))
		for floor_id in level.boards.size():
			for key in Discoveries.keys(level,floor_id):
				profile.set_value("lessons",key,true)
	if complete.size()==book.originals.size():
		archive_story("homecoming")
	profile.set_value("discovery","v1",true)
	save_profile()

func memory_page(key: String) -> Dictionary:
	var place := key
	var line: String = Discoveries.LINES.get(key,"")
	var art := ""
	if key.begins_with("xochimilco_"):
		place="xochimilco"
		art="canal"
		var order := 0
		for i in 3:
			order += int(profile.has_section_key("stories","xochimilco_%d"%i))
		line=CANAL_LINES[clampi(int(profile.get_value("stories",key,order)),0,2)]
	elif key=="departure":
		place="home"
		art="suitcase"
	elif key=="homecoming":
		place="home"
	var heading := Places.name_of(place)
	match key:
		"departure": heading="¡Vámonos!"
		"home": heading="Meet Turing"
		"homecoming": heading="One more throw"
	return {"id":key,"title":heading,"text":line,"place":place,"art":art,
		"scenery":"kerry_park" if place=="seattle" else place}

func pending_story(key: String) -> bool:
	return introductions and not profile.has_section_key("stories",key)

func travel(index: int, play := false) -> void:
	if journey or not walk_unlocked(index):
		return
	if region(find_chapter(index)) and pending_story("departure"):
		present_pages([memory_page("departure")],continue_trip.bind(index,play))
		return
	super.travel(index,play)

func continue_trip(index: int, play: bool) -> void:
	if skip_arrival:
		archive_story(tour_story(chapters[find_chapter(index)].place,index))
		skip_arrival=false
		save_profile()
	super.travel(index,play)

func arrive(index: int, play: bool) -> void:
	super.arrive(index,play)
	if not play and screen=="map" and walk_unlocked(index) and region(chapter):
		var key := tour_story(chapters[chapter].place,index)
		if pending_story(key):
			present_pages([memory_page(key)],goto.bind("map"))

func start_level(index: int) -> void:
	if not walk_unlocked(index):
		return
	family_index=-1
	super.start_level(index)
	var pages: Array[Dictionary] = []
	if course.place in Catalog.MEXICO and pending_story("departure"):
		pages.append(memory_page("departure"))
	var key := tour_story(course.place,index)
	if pending_story(key):
		pages.append(memory_page(key))
	teach_board(pages)

func daily_walk() -> void:
	family_index=-1
	super.daily_walk()
	teach_board([])

func board_event() -> void:
	var crossed := screen=="walk" and board.floor_id>previous_board and not board.busy()
	super.board_event()
	if crossed and screen=="walk":
		teach_board([])

func lesson_page(key: String) -> Dictionary:
	var detail: Array = Discoveries.DETAILS[key]
	var body: String = detail[2]
	var icon: String = detail[0]
	match key:
		"ball":
			if finish_kind()=="basket":
				body="Fetch every ball, then reach the basket."
		"resize":
			var side := Rules.side(course,board.floor_id+1)
			body="Board two is %d × %d. Peek ahead!"%[side,side]
		"errands":
			icon=pickups()[0]
		"crossing":
			icon=finish_kind()
		"bark":
			if "rock" not in board.run.items.values():
				body="Collect Bark, then tap Bark and Turing."
	return {"id":"","place":course.place,"scenery":walk_backdrop,"title":detail[1],"text":body,"icon":icon,"rules":[key],"art":""}

func teach_board(pages: Array[Dictionary]) -> void:
	if not introductions:
		return
	if board.floor_id==0:
		taught_this_walk.clear()
	var unseen: Array[String] = []
	for key in Discoveries.keys(course,board.floor_id,board.run.powers()):
		if key not in taught_this_walk and not profile.has_section_key("lessons",key):
			unseen.append(key)
	taught_this_walk.append_array(unseen)
	# A single illustration and acknowledgement can teach closely related rules.
	for key in unseen.duplicate():
		if key not in unseen:
			continue
		var page := lesson_page(key)
		var related: Array = {"jump":["exit","flag"],"ball":["basket","several"],"sheep":["pen"],"ring":["flag"],
			"errands":["basket"],"crossing":["sign","lift"]}.get(key,[])
		for other: String in related:
			if other not in unseen:
				continue
			if other=="pen":
				page=lesson_page("pen")
				page.rules.append("sheep")
			else:
				page.rules.append(other)
			unseen.erase(other)
		# Archive the place caption for the Journal. A first encounter gets
		# one illustration, one instruction and a single acknowledgement.
		if not pages.is_empty() and not pages.back().has("rules") and pages.back().art=="":
			var previous: Dictionary = pages.pop_back()
			page.id=previous.id
		pages.append(page)
	if not pages.is_empty():
		present_pages(pages,goto.bind("walk"))

func present_pages(pages: Array[Dictionary], done: Callable, replay := false) -> void:
	story_pages=pages
	story_step=0
	story_replay=replay
	story_done=done
	goto("story")

func turn_story(skip := false) -> void:
	if screen!="story":
		return
	var page := story_pages[story_step]
	if not story_replay:
		if not page.id.is_empty():
			archive_story(page.id)
		if not skip:
			for key: String in page.get("rules",[]):
				profile.set_value("lessons",key,true)
	story_step+=1
	if skip:
		if page.has("rules") or story_replay:
			story_step=story_pages.size()
		else:
			# Skip story pages only. The next rule is still shown before input.
			if page.id=="departure" and story_step==story_pages.size():
				skip_arrival=true
			while story_step<story_pages.size() and not story_pages[story_step].has("rules"):
				archive_story(story_pages[story_step].id)
				story_step+=1
	if not story_replay and (page.has("rules") or not page.id.is_empty()):
		save_profile()
	if story_step<story_pages.size():
		goto("story")
		return
	var done := story_done
	story_done=Callable()
	story_pages=[]
	done.call()

func replay_stories() -> void:
	var pages: Array[Dictionary] = []
	if profile.has_section("stories"):
		for key: String in profile.get_section_keys("stories"):
			if key in Discoveries.LINES or key.begins_with("xochimilco_"):
				pages.append(memory_page(key))
	if not pages.is_empty():
		present_pages(pages,goto.bind("stories"),true)

func family_next() -> int:
	for i in Family.PAGES.size():
		if not profile.has_section_key("family",str(i)):
			return i
	return Family.PAGES.size()

func start_family(index: int) -> void:
	if index<0 or index>=Family.PAGES.size() or index>family_next():
		return
	family_index=index
	day=""
	course=Family.level(index)
	var answer := Solver.solve(course)
	limit=answer.limit
	optimal_moves=answer.minimum
	begin_attempt(true)
	var p: Array=Family.PAGES[index]
	var page := {"id":"","title":p[0],"text":p[1],"place":course.place,"scenery":walk_backdrop,"art":p[10]}
	if index==0 and not profile.has_section_key("stories","departure"):
		page.text="I brought Turing to México to meet my family. He brought a ball."
	teach_board([page])

func exit_walk() -> void:
	if family_index>=0:
		family_index=-1
		goto("stories")
	else:
		super.exit_walk()

func finish_walk() -> void:
	if family_index<0:
		super.finish_walk()
		if complete.size()==book.originals.size() and pending_story("homecoming"):
			present_pages([memory_page("homecoming")],goto.bind("won"))
		return
	var key := str(family_index)
	var best := int(profile.get_value("family",key,limit+1))
	profile.set_value("family",key,mini(best,board.run.turns))
	save_profile()
	audio.play("win")
	goto("family_win")

func family_photo() -> void:
	if family_next()==Family.PAGES.size():
		family_index=Family.PAGES.size()-1
		goto("family_win")
