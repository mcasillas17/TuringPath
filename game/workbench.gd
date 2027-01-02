@tool
class_name PuzzleWorkbench
extends "res://game/interface.gd"

const Designs := preload("res://core/designs.gd")
const Board := preload("res://game/board.gd")
const Rules := preload("res://core/rules.gd")
const RingArt := preload("res://game/ring_art.gd")
const Items := preload("res://core/items.gd")
const RING_NAMES := ["large red", "medium yellow", "small blue"]
const Wardrobe := preload("res://game/wardrobe.gd")

const TOOLS := {"Start":"Turing", "Goal":"Finish", "Ball":"Ball", "Block":"Block", "Swap":"Swap", "Erase":"Erase"}

const FieldArt := preload("res://game/field_art.gd")
const HudPresenter := preload("res://ui/walk_hud_presenter.gd")
const PALETTES := {
	"Tiles": TOOLS,
	"Tower": {"peg":"Peg","large":"Large","medium":"Medium","small":"Small"},
	"Terrain": {"ice1":"Ice 1","ice2":"Ice 2","ice3":"Ice 3","mud_e":"Mud","rock":"Rock"},
	"Actors": {"sheep":"Sheep","roam_e":"Roam","pen":"Pen","blue_e":"Blue 1","green_e":"Green 2"},
	"Trail": {"dig":"Dig","hoop":"Hoop","scooter_e":"Scooter","bike_e":"Bike","dog_e":"Dog"},
	"Powers": {"dash":"Dash","diagonal":"Diagonal","bark":"Bark","steak":"Steak","chicken":"Chicken"},
	"Links": {"gate":"Gate","plate":"Plate","tunnel_a":"Tunnel A","tunnel_b":"Tunnel B"}
}
var palette := "Tiles"
var examples := Designs.Catalog.read_levels("res://levels/examples.json")
var book: Designs
var board := Board.new()
var brush := "Block"
var editing := false
var floor_id := 0
var message := ""
var frame := Control.new()
var paper := ColorRect.new()
var label_state: Label
var side := Rect2()
var mobile := false
var done := {}
var wardrobe := Wardrobe.new()
var levels_menu := LevelMenu.new()
var sheet := EditorSheet.new()
var preview := ""
var reward := ""
var recorded_win := false
var confirmation := ""
var margin := 24.0
var _title_field: LineEdit = null
var _bar_portrait: Control = null
var _bar_badge: Control = null

func _ready() -> void:
	if book == null:
		book = Designs.new()
	setup_fonts()
	paper.color = PAGE
	paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(paper)
	paper.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(frame)
	frame.add_child(board)
	frame.add_child(ui)
	frame.add_child(wardrobe)
	wardrobe.hide()
	wardrobe.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	wardrobe.picked.connect(wear)
	wardrobe.dismissed.connect(toggle_wardrobe)
	frame.add_child(levels_menu)
	levels_menu.hide()
	levels_menu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	levels_menu.chosen.connect(choose)
	levels_menu.dismissed.connect(toggle_levels)
	frame.add_child(sheet)
	sheet.hide()
	sheet.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sheet.dismissed.connect(dismiss_sheet)
	ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	board.painted.connect(paint)
	board.changed.connect(update_view)
	resized.connect(update_view)
	for index in book.levels.size():
		if book.completed(index):
			done[index] = true
	var view := book.last_view()
	if not view.is_empty():
		book.select(view.index)
		editing = view.editing
	elif book.latest_draft >= 0:
		editing = true
	refresh("Restored your autosaved draft." if book.dirty() else "")
	# A recovered draft can become a checkpoint before the next navigation.
	if book.dirty() and (view.is_empty() or view.editing != editing):
		book.remember_view(editing)

func toggle_wardrobe() -> void:
	if board.busy() or board.replaying:
		return
	wardrobe.visible = not wardrobe.visible
	if wardrobe.visible:
		var style := preview if not preview.is_empty() else book.outfit(editing)
		wardrobe.page = floori(Designs.BANDANAS.keys().find(style)/float(Wardrobe.PAGE_SIZE))
	ui.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED if wardrobe.visible else Control.FOCUS_BEHAVIOR_INHERITED
	update_view()

func wear(style: String) -> void:
	if editing and style in Designs.BANDANAS and style not in book.unlocked:
		preview = style
	elif style == "auto" or style in book.unlocked:
		preview = ""
		book.choose_bandana(style)
	update_view()

func toggle_levels() -> void:
	if levels_menu.visible:
		levels_menu.hide()
		ui.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED
	else:
		ui.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
		levels_menu.open(book,done,examples if editing else [])

func choose(index: int) -> void:
	if levels_menu.visible:
		toggle_levels()
	preview = ""
	if index >= book.levels.size():
		if book.levels.size() >= Designs.MAX_LEVELS:
			refresh("No more puzzle slots available.")
			return
		var sample := index - book.levels.size() - 1
		var template: Dictionary = {} if sample < 0 else examples[sample]
		book.create(template)
		palette = "Tiles"
		brush = "Block"
		if not template.is_empty():
			var kinds: Array = template.boards[0].items.values()
			for group: String in ["Links","Terrain","Actors","Powers","Trail"]:
				for item: String in PALETTES[group]:
					if item in kinds:
						palette = group
						brush = item
						break
				if palette != "Tiles":
					break
		editing = true
	else:
		book.select(index)
	floor_id = 0
	show_level(editing)

func example(index: int) -> void:
	choose(book.levels.size()+index+1)

func show_level(in_editor: bool) -> void:
	editing = in_editor
	refresh()
	book.remember_view(editing)

func refresh(text: String = "") -> void:
	message = text
	confirmation = ""
	editing = editing or book.answer.minimum < 0
	reward = ""
	recorded_win = false
	if book.completed(book.current):
		done[book.current] = true
	else:
		done.erase(book.current)
	if not editing:
		preview = ""
	board.setup(book.active(),book.answer.limit,floor_id if editing else -1)
	update_view()

func edit() -> void:
	show_level(true)

func restart() -> void:
	show_level(false)

func replay() -> void:
	if book.answer.minimum < 0:
		return
	editing = false
	message = ""
	reward = ""
	preview = ""
	board.setup(book.active(),book.answer.limit,-1,book.answer.route)
	book.remember_view(editing)
	update_view()

func paint(cell: int) -> void:
	if brush == "Swap":
		if board.swap_from < 0 or board.swap_from == cell:
			board.swap_from = cell if board.swap_from < 0 else -1
			message = ""
			update_view()
			return
		book.swap_tiles(floor_id,board.swap_from,cell)
	else:
		var tool := brush
		var placed: Dictionary = book.active().boards[floor_id].get("items",{})
		if tool in Items.TUNNELS and placed.values().count(tool)==2 and placed.get(cell)!=tool:
			message = "Both ends placed. Use Swap to move one."
			update_status()
			return
		if Items.truck(brush) or brush in ["mud_e","roam_e"]:
			var current: String = book.active().boards[floor_id].get("items",{}).get(cell,"")
			if current.begins_with(brush.left(-1)):
				var turn := (Items.DIRECTIONS.find(current.right(1))+1)%4
				tool = brush.left(-1)+Items.DIRECTIONS[turn]
		book.paint(floor_id,cell,tool)
	refresh()

func show_tools(category: String) -> void:
	palette = category
	set_brush("Block" if category=="Tiles" else PALETTES[category].keys()[0])

func set_brush(tool: String) -> void:
	board.swap_from = -1
	brush = tool
	message = ""
	confirmation = ""
	update_view()

func change_floor(next: int) -> void:
	floor_id = next
	refresh()

func toggle_room() -> void:
	book.toggle_place()
	refresh()

func change_size(index: int) -> void:
	var n := index+4
	if n < Rules.side(book.active(),floor_id):
		confirm_edit("shrink", "Shrink board %d to %d × %d? Tiles outside the new grid will be removed." % [floor_id+1,n,n], commit_size.bind(n))
	else:
		commit_size(n)

func commit_size(n: int) -> void:
	book.resize(n,floor_id)
	refresh()

func adjust(delta: int) -> void:
	book.adjust_extra(delta)
	refresh()

func toggle_floor() -> void:
	if book.active().boards.size() == 1:
		book.add_floor()
		floor_id = 1
		refresh()
	else:
		confirm_edit("floor","Board 2 and everything on it will be removed from this draft.", remove_floor)

func remove_floor() -> void:
	book.remove_floor()
	floor_id = 0
	refresh()

func save() -> void:
	var error := book.save()
	refresh("Saved level %02d" % (book.current+1) if error.is_empty() else error)

func restore() -> void:
	book.restore_original()
	floor_id = 0
	refresh()

func previous_save() -> void:
	var issue := book.restore_previous()
	floor_id = 0
	refresh("Previous save opened as a draft." if issue.is_empty() else issue)

func revert() -> void:
	book.revert()
	floor_id = 0
	refresh()

func rename_puzzle(text: String) -> void:
	book.rename_level(text)
	message = ""
	update_status()

func update_status() -> void:
	var warning := book.draft_error()
	var text := "Draft autosaved" if book.dirty() else "All changes saved"
	if not message.is_empty():
		text = message
	if not warning.is_empty():
		text = warning
	label_state.text = text
	label_state.add_theme_color_override("font_color",GREEN if warning.is_empty() else RUST)

func update_view() -> void:
	if not is_inside_tree() or size.x < 10 or size.y < 10 or book.answer.is_empty():
		return
	begin_frame()
	if _title_field != null:
		_title_field.hide()
	mobile = size.x < size.y * 0.99
	var zoom: float
	if mobile:
		zoom = minf(size.x/400.0, size.y/770.0)
	else:
		zoom = minf(size.x/905.0, size.y/685.0)
	zoom = clampf(zoom,0.25,2.8)
	frame.scale = Vector2.ONE*zoom
	frame.size = size/zoom
	ui.size = frame.size
	var w := frame.size.x
	var h := frame.size.y
	var bar := 57.0 if mobile else 68.0
	if mobile:
		var panel_h := 429.0 if editing else 304.0
		if editing and book.active().boards.size() == 2:
			panel_h += 35.0
		side = Rect2(0,h-panel_h,w,panel_h)
		board.position = Vector2(0,bar)
		board.size = Vector2(w,h-bar-panel_h)
		margin = 16
	else:
		var column := clampf(w*0.39,375,490)
		side = Rect2(w-column,bar,column,h-bar)
		board.position = Vector2(0,bar)
		board.size = Vector2(w-column,h-bar)
		margin = 26
	if not editing and board.run != null and board.run.won() and not board.replaying and not recorded_win:
		recorded_win = true
		book.record_completion(board.run.turns)
		done[book.current] = true
		reward = book.award_bandana()
	var outfit := preview if not preview.is_empty() else book.outfit(editing)
	if board.outfit != outfit:
		board.outfit = outfit
		board.redraw_layers(false, false)
	draw_bar(w,bar)
	if editing:
		draw_editor()
	else:
		draw_game()
	end_frame()
	if wardrobe.visible:
		wardrobe.display(book,editing,preview)
	if sheet.visible:
		sheet.display()

func draw_bar(w: float, h: float) -> void:
	surface(Rect2(0,0,w,h),TEAL,0)
	var x := 10.0 if mobile else 20.0
	var width := h-6 if mobile else 221.0
	var collection := action("",Rect2(x-2,3,width,h-6),toggle_wardrobe,GREEN)
	collection.accessibility_name = "Bandanas"
	collection.tooltip_text = "Turing’s bandanas"
	collection.disabled = board.busy() or board.replaying
	collection.add_theme_stylebox_override("disabled",skin(GREEN,9))
	if _bar_portrait == null:
		_bar_portrait = Wardrobe.Portrait.new()
		_bar_portrait.set_meta(&"persistent_control", true)
	_bar_portrait.outfit = board.outfit
	_bar_portrait.queue_redraw()
	place(_bar_portrait,Rect2(x,5,h-10,h-10))
	if _bar_badge == null:
		_bar_badge = Wardrobe.Badge.new("open")
		_bar_badge.set_meta(&"persistent_control", true)
	place(_bar_badge,Rect2(x+h-25,h-21,17,17))
	if not mobile:
		caption("Turing Path",Rect2(x+h,6,150,34),23,MILK,true)
		caption("Bandanas",Rect2(x+h,36,150,25),14,GOLD,true)
	var tab_w := 66.0 if mobile else 96.0
	var tabs_x := w-2*tab_w-(12 if mobile else 23)
	action("Play", Rect2(tabs_x, (h-44)*0.5,tab_w,44),restart,
		GOLD if not editing else GREEN, TEAL if not editing else MILK).disabled = book.answer.minimum < 0
	action("Editor", Rect2(tabs_x+tab_w+4, (h-44)*0.5,tab_w,44),edit,
		GOLD if editing else GREEN,TEAL if editing else MILK)
	var b := 42.0
	var y := (h-44)*0.5
	var picker_w := minf(270,tabs_x-160) if mobile else minf(310,w*0.31)
	var start := 62.0 if mobile else (w-picker_w)*0.5-b-4
	var back := action("‹",Rect2(start,y,b,44),choose.bind(book.current-1),GREEN,MILK,23)
	back.disabled = book.current==0
	back.accessibility_name = "Previous level"
	var title := "Level %02d" % (book.current+1) if mobile else "%02d   %s" % [book.current+1,book.active().title]
	var prefix := ("✓ " if done.has(book.current) else "") + ("• " if book.dirty() else "")
	if mobile and bold.get_string_size(prefix+title,HORIZONTAL_ALIGNMENT_LEFT,-1,14).x > picker_w-24:
		title = str(book.current+1)
	var menu := action(prefix+title,Rect2(start+b+4,y,picker_w,44),toggle_levels,MILK,TEAL,14)
	menu.icon = preload("res://art/arrow.svg")
	menu.icon_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	menu.accessibility_name = "Choose a level"
	menu.tooltip_text = "Find a level by number, name or location"
	var next := action("›",Rect2(start+picker_w+b+8,y,b,44),choose.bind(book.current+1),GREEN,MILK,23)
	next.disabled = book.current==book.levels.size()-1
	next.accessibility_name = "Next level"

func row(y: float,h: float) -> Rect2:
	return Rect2(side.position+Vector2(margin,y),Vector2(side.size.x-2*margin,h))

func part(y: float,h: float,idx: int,n: int,gap := 7.0) -> Rect2:
	var r := row(y,h)
	r.size.x = (r.size.x-gap*(n-1))/n
	r.position.x += idx*(r.size.x+gap)
	return r

func draw_game() -> void:
	var level := book.active()
	var run := board.run
	var park: bool = level.place!="home"
	var location: String = Designs.Catalog.PLACES[level.place]
	var lift: bool = level.boards.size()==2
	if lift:
		location += "  /  Board %d" % (board.floor_id+1)
	var over := run.won() or run.lost()
	var remaining := run.limit-run.turns
	var floor_data: Dictionary = level.boards[run.state.x]
	var fetch: bool = not floor_data.balls.is_empty()
	var stacking := floor_data.has("tower")
	var goal := "Reach the checkered flag." if park else "Find the door."
	if fetch:
		goal = "Fetch every ball, then return to the basket." if run.remaining()>0 else "Head back to the basket."
		if floor_data.balls.size() == 1 and run.remaining() > 0:
			goal = "Land on the ball, then reach the basket."
	if lift and board.floor_id==0:
		goal = "Take the elevator to the next board." if not fetch else "Fetch the balls before taking the lift."
	if stacking and run.rings_left() > 0:
		goal = "Stack the %s ring next." % RING_NAMES[run.stacked()]
	var note := "Tap Turing, then tap a blue square to move."
	if book.current==0 and level==book.originals[0]:
		goal = "Move two squares in one direction and one across to reach the door."
	if book.current==2 and level==book.originals[2]:
		goal = "Cross over the plants. Only the landing square needs to be clear."
	if board.selected:
		note = "Tap a blue square to move, or tap Turing again to cancel."
	if stacking and run.rings_left() > 0 and not board.selected:
		note = "Stack the rings from largest to smallest before finishing."
		if run.remaining()>0:
			var toys := "the ball" if run.remaining()==1 else "balls"
			note = "Fetch %s anytime. Stack red, yellow, then blue." % toys
		var piece: Variant = floor_data.tower.find_key(run.state.y)
		if piece != null and Rules.RINGS.find(piece) > run.stacked():
			note = "That ring comes later. Come back for it after the bigger ones."
	if run.state.y==floor_data.goal and run.state.z != 0:
		note = "Finish the tower before coming back." if run.rings_left() > 0 else "Fetch the remaining balls, then come back."
		if run.rings_left()>0 and run.remaining()>0:
			note = "Finish the tower and fetch every ball, then come back."
	var kinds := run.items.values()
	var initial: Array = floor_data.get("items",{}).values()
	var pens := kinds.count("pen")
	var digs := kinds.count("dig")
	var hoops := kinds.count("hoop")
	if pens > 0:
		goal = "Herd the sheep into the pen." if pens == 1 else "Fill all %d empty pens." % pens
		note = "Land beside a sheep to guide it away from Turing."
	elif not board.selected and not board.busy() and not stacking:
		for kind: String in kinds:
			if Items.truck(kind):
				match kind.get_slice("_",0):
					"scooter": note = "Scooters move two squares diagonally. Avoid the stripes."
					"bike": note = "The tamalero cycles one square, turning right at obstacles."
					"dog": note = "Other dogs turn right after every step. Avoid the stripes."
					_: note = "Trucks move after each turn. Avoid the striped squares."
				break
			if kind.begins_with("mud_"):
				note = "Mud slides Turing one square along the arrow."
			elif kind.begins_with("ice"):
				note = "Clear ice holds three landings, a small crack two, a web of cracks one."
		if "gate" in kinds:
			note = "Gate open while the sheep stays on the plate." if Items.gate_open(floor_data,run.items) else "Herd a sheep onto the plate to open the gate."
		elif "tunnel_a" in kinds or "tunnel_b" in kinds:
			note = "Land on a tunnel to emerge at its matching letter in one move."
		elif digs > 0:
			note = "Digging leaves a pit. You can jump out, but can’t land there again."
		elif run.turns == 0:
			if "dash" in kinds:
				note = "Pick up Dash to travel along a row or column once."
			elif "diagonal" in kinds:
				note = "Pick up Diagonal to move along a diagonal once."
			elif "bark" in kinds:
				note = "Pick up Bark to break a rock or scatter sheep."
	if digs > 0 or hoops > 0:
		var tasks := PackedStringArray()
		if digs > 0:
			tasks.append("dig every mound")
		if hoops > 0:
			tasks.append("jump through every hoop")
		if pens > 0:
			tasks.append("fill the pens")
		if run.remaining() > 0:
			tasks.append("fetch the balls")
		if run.rings_left() > 0:
			tasks.append("stack the rings")
		goal = ", ".join(tasks) + "."
		goal = goal.left(1).to_upper() + goal.substr(1)
		if run.state.y == floor_data.goal:
			note = "Finish these tasks, then return to this square."
	if run.turns == 0 and not board.selected:
		var intro: Variant = floor_data.get("note",level.get("note"))
		if intro is String and not intro.is_empty():
			note = intro
	if not run.powers().is_empty():
		if not board.selected:
			note = "Tap Turing to move or choose a power."
		elif board.powered:
			match board.active_power:
				"bark": note = "Tap a rock to break it, or Turing to scatter sheep."
				"dash": note = "Choose a square in this row or column."
				"diagonal": note = "Choose a square on either diagonal."
		elif run.targets().is_empty():
			note = "Use your power to keep going."
	if board.replaying:
		note = "Solver replay   ·   %d of %d moves" % [run.turns,book.answer.minimum]
	if board.riding:
		goal = "Next stop, board 2."
		note = "Tap anywhere to skip the ride."
	if run.won():
		goal = "Good boy, Turing!"
		note = "Finished in %d %s. Nicely done!" % [run.turns,"move" if run.turns==1 else "moves"]
		if not reward.is_empty():
			note = "%s bandana unlocked! Tap Turing’s portrait." % Designs.BANDANAS[reward]
			if not book.wardrobe_error.is_empty():
				note = "Bandana unlocked. Open Bandanas to retry saving."
		if not book.progress_error.is_empty():
			note = "Level complete. Couldn’t save this win on your device."
		if board.replaying:
			note = "Shortest route complete in %d moves." % run.turns
	elif run.lost():
		goal = "Let’s try another path!"
		note = "Out of moves. Give it another go." if remaining==0 else "No open landings. Give it another go."
	var top := 10.0 if mobile else clampf((side.size.y-496)*0.46,26,115)
	var context := "LEVEL %02d    /    %s" % [book.current+1,location.to_upper()]
	caption(context,row(top,22),fit_bold(context,12,10),GREEN,true)
	caption(level.title,row(top+22,38 if mobile else 54),fit_bold(level.title,26 if mobile else 30,16),TEAL,true)
	caption(goal,row(top+(58 if mobile else 84),46 if mobile else 74),16 if mobile else 19,TEAL,false,HORIZONTAL_ALIGNMENT_LEFT,true)
	var stats := top+(110 if mobile else 182)
	var stat_height := 52.0 if mobile else 93.0
	var counters := HudPresenter.metric_counters(level, run)
	for i in counters.size():
		var field := part(stats,stat_height,i,counters.size())
		surface(field,[MUTED,SAND,MOSS][i%3],12)
		metric(field,counters[i][0],counters[i][1])
	var cue_y := stats+stat_height+(4 if mobile else 18)
	caption(note,row(cue_y,48 if mobile else 70),14 if mobile else 16,SUB,true,HORIZONTAL_ALIGNMENT_LEFT,true)
	var y := cue_y+(53 if mobile else 97)
	var h := 46.0 if mobile else 52.0
	if board.riding:
		action("Skip ride",row(y,h),board.skip_ride,GREEN,MILK)
	elif board.replaying:
		action("Back to editor",part(y,h,0,2),edit,GREEN,MILK)
		action("Replay",part(y,h,1,2),replay)
	elif run.won():
		action("Play again",part(y,h,0,2),restart)
		var last := book.current == book.levels.size()-1
		action("First level" if last else "Next level  →",part(y,h,1,2),choose.bind(0 if last else book.current+1),GREEN,MILK)
	elif over:
		action("Retry",row(y,h),restart,GREEN,MILK)
	elif not run.powers().is_empty():
		var inventory := run.powers()
		var powers := Items.POWERS.filter(func(kind: String) -> bool: return kind in inventory)
		action("Restart",part(y,h,0,1+powers.size()),restart,MILK,TEAL).disabled = board.busy()
		for i in powers.size():
			var kind: String=powers[i]
			var active := board.active_power==kind
			var label := ("Cancel " if active else "Use ") + kind.capitalize()
			if powers.size()>1:
				label = ("✓ " if active else "")+kind.capitalize()
			if inventory.count(kind)>1:
				label+=" ×%d"%inventory.count(kind)
			var chip := action(label,part(y,h,i+1,1+powers.size()),board.toggle_power.bind(kind),GREEN,MILK,13 if powers.size()>1 else 15)
			chip.disabled = not board.selected or run.targets(kind).is_empty()
	else:
		action("Restart",row(y,h),restart,MILK,TEAL).disabled = board.busy()
	if not mobile:
		var objectives := HudPresenter.objective_tags(floor_data)
		caption(" + ".join(objectives),row(side.size.y-49,24),14,SUB,true)

func fit_bold(text: String, preferred: int, minimum: int) -> int:
	var points := preferred
	while points>minimum and bold.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,points).x > side.size.x-2*margin-2:
		points -= 1
	return points

func metric(r: Rect2, amount: String, legend: String) -> void:
	if mobile and r.size.x<140:
		caption(amount,Rect2(r.position+Vector2(0,2),Vector2(r.size.x,26)),18,TEAL,true,HORIZONTAL_ALIGNMENT_CENTER)
		caption(legend,Rect2(r.position+Vector2(0,27),Vector2(r.size.x,21)),13,SUB,true,HORIZONTAL_ALIGNMENT_CENTER)
	elif mobile:
		caption(amount,Rect2(r.position,Vector2(r.size.x*0.43,r.size.y)),19,TEAL,true,HORIZONTAL_ALIGNMENT_CENTER)
		caption(legend,Rect2(r.position+Vector2(r.size.x*0.43,0),Vector2(r.size.x*0.57,r.size.y)),13,TEAL,true)
	else:
		caption(amount,Rect2(r.position+Vector2(0,9),Vector2(r.size.x,45)),29,TEAL,true,HORIZONTAL_ALIGNMENT_CENTER)
		caption(legend,Rect2(r.position+Vector2(0,52),Vector2(r.size.x,27)),14,SUB,true,HORIZONTAL_ALIGNMENT_CENTER)

func draw_editor() -> void:
	var level := book.active()
	var answer := book.answer
	var solvable: bool = answer.minimum >= 0
	var y := 8.0 if mobile else 20.0
	var gap := 5.0 if mobile else 9.0
	var tall := 35.0 if mobile else 39.0
	if not mobile:
		caption("Editor",part(y,34,0,3),23,TEAL,true)
		var titles := PackedStringArray()
		for sample: Dictionary in examples:
			titles.append(sample.title)
		picker(titles,-1,part(y,33,1,3),example,MUTED,TEAL,"Examples")
		action("+  New",part(y,33,2,3),choose.bind(book.levels.size()),MUTED,TEAL,14)
		y += 46
	if _title_field == null:
		_title_field = LineEdit.new()
		_title_field.set_meta(&"persistent_control", true)
		_title_field.max_length = 32
		_title_field.placeholder_text = "Puzzle name"
		var field_skin := skin(MILK,8,LINE).duplicate() as StyleBoxFlat
		field_skin.content_margin_left = 11
		field_skin.content_margin_right = 8
		_title_field.add_theme_stylebox_override("normal",field_skin)
		_title_field.add_theme_stylebox_override("focus",skin(Color.TRANSPARENT,8,GREEN))
		_title_field.add_theme_color_override("font_color",TEAL)
		_title_field.add_theme_color_override("caret_color",GREEN)
		_title_field.add_theme_font_size_override("font_size",16)
		_title_field.add_theme_font_override("font",bold)
		_title_field.text_changed.connect(rename_puzzle)
		_title_field.text_submitted.connect(func(_value: String) -> void: _title_field.release_focus())
	if _title_field.text != level.title:
		_title_field.text = level.title
	place(_title_field,row(y,tall))
	y += tall+gap
	picker(["4 × 4","5 × 5","6 × 6","7 × 7","8 × 8"],Rules.side(level,floor_id)-4,part(y,tall,0,3),change_size)
	var name_tag: String = {"san_angel":"San Ángel","coyoacan":"Coyoacán"}.get(level.place,str(level.place).capitalize())
	var location := action(name_tag,part(y,tall,1,3),toggle_room,MILK,TEAL,14)
	location.tooltip_text = Designs.Catalog.PLACES[level.place] + " · Tap to change location"
	action("− Board" if level.boards.size()==2 else "+ Board",part(y,tall,2,3),toggle_floor,MILK,TEAL,14)
	y += tall+gap
	if level.boards.size() == 2:
		for j in 2:
			action("Board %d" % (j+1),part(y,tall-3,j,2),change_floor.bind(j),MUTED if j!=floor_id else GOLD,TEAL,14)
		y += tall-3+gap
	var hint := "Choose a tool, then tap a square."
	if brush == "Ball":
		hint = "Fetch every color before taking the lift." if floor_id+1<level.boards.size() else "Add a ball to make the finish a toy basket."
	elif brush=="dig":
		hint = "Dig once. You can’t land in the pit again."
	elif brush=="hoop":
		hint = "Land on every hoop before the finish."
	elif brush=="scooter_e":
		hint = "Moves 2 diagonally. Tap again to rotate."
	elif brush=="bike_e":
		hint = "Bike turns right if blocked. Tap to rotate."
	elif brush=="dog_e":
		hint = "Turns right each step. Tap again to rotate."
	elif Items.truck(brush):
		hint = "Blue moves 1, green 2. Tap again to turn."
	elif brush=="mud_e":
		hint = "Slide one square. Tap again to turn the arrow."
	elif brush=="roam_e":
		hint = "Walks each turn. Tap again to rotate."
	elif brush.begins_with("ice"):
		hint = "Ice holds 1, 2 or 3 landings before it breaks."
	elif brush in ["plate","gate"]:
		hint = "Keep a sheep on the plate to open the gate."
	elif brush in Items.TUNNELS:
		hint = "Place two matching letters to link squares."
	elif brush in Items.TREATS:
		hint = "Land on a treat for +1 move. Each works once."
	elif brush in Items.POWERS:
		hint = {"dash":"Move along a row or column once.","diagonal":"Move along a diagonal once.","bark":"Break a rock and scatter sheep."}[brush]
	elif palette=="Tower":
		hint = "Place a peg and all three rings."
	elif palette=="Actors":
		hint = "Land beside a sheep to guide it into a pen."
	if brush == "Swap":
		hint = "Tap two squares to swap them."
		if board.swap_from >= 0:
			hint = "Pick a second square or tap %s to cancel." % coordinate_of(board.swap_from)
	caption(hint,row(y,18),fit_bold(hint,14,12),GREEN if brush == "Swap" else SUB,true)
	y += 23
	var index := 0
	for group: String in PALETTES:
		action(group,part(y,tall,index,PALETTES.size(),3),show_tools.bind(group),GOLD if group==palette else MUTED,TEAL,11 if side.size.x<400 else 12)
		index += 1
	y += tall+3+gap
	var tools: Dictionary = PALETTES[palette]
	index = 0
	for tool: String in tools:
		var active := tool == brush
		var rect := part(y,tall,index,tools.size(),4)
		if palette=="Actors":
			# Leave room for both truck speeds on a narrow panel.
			var edges := [0.0,0.2,0.4,0.54,0.755,1.0]
			var width := row(y,tall).size.x-16
			rect.position.x = row(y,tall).position.x+edges[index]*width+4*index
			rect.size.x = (edges[index+1]-edges[index])*width
		var points := 13 if palette in ["Tiles","Tower","Links"] else 12
		var button := action(tools[tool],rect,set_brush.bind(tool),GREEN if active else MILK,MILK if active else TEAL,11 if tool=="scooter_e" else points)
		if palette=="Tower":
			button.icon = RingArt.tower(0) if index == 0 else RingArt.ring(index-1)
		elif palette!="Tiles":
			button.icon = FieldArt.icon(tool)
		button.expand_icon = true
		button.add_theme_constant_override("icon_max_width",14 if tool=="scooter_e" or palette=="Powers" else 18)
		button.add_theme_constant_override("h_separation",2)
		button.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		index += 1
	y += tall+gap
	var card_h := 57.0 if mobile else 73.0
	var card := row(y,card_h)
	surface(card,MUTED)
	for j in 3:
		var label: String = ["Shortest","Extra","Start moves"][j]
		var number: String = [str(answer.minimum) if solvable else "–",str(level.extra),str(answer.limit) if solvable else "–"][j]
		caption(label,part(y+3,21,j,3),12,SUB,true,HORIZONTAL_ALIGNMENT_CENTER)
		caption(number,part(y+20,card_h-22,j,3),20,TEAL,true,HORIZONTAL_ALIGNMENT_CENTER)
	var middle := card.get_center()
	var reduce := action("−",Rect2(middle+Vector2(-65,-10),Vector2(42,36)),adjust.bind(-1),MILK,TEAL,20)
	reduce.disabled = level.extra<=1
	reduce.accessibility_name = "Decrease extra moves"
	var increase := action("+",Rect2(middle+Vector2(23,-10),Vector2(42,36)),adjust.bind(1),MILK,TEAL,20)
	increase.disabled = level.extra>=20
	increase.accessibility_name = "Increase extra moves"
	y += card_h+gap
	if solvable:
		var values := PackedStringArray()
		for steps: int in answer.lengths:
			values.append(str(steps))
		var lengths := "Winning lengths  " + " · ".join(values)
		var path := describe_route()
		var full := row(y,57 if mobile else 71)
		var width := full.size.x-112
		caption(lengths,Rect2(full.position,Vector2(width,22)),13,SUB,true)
		caption(path,Rect2(full.position+Vector2(0,22),Vector2(width,full.size.y-22)),13 if mobile else 14,TEAL,true,HORIZONTAL_ALIGNMENT_LEFT,true)
		action("Full route",Rect2(full.end.x-103,full.get_center().y-22,103,44),show_route.bind(lengths,path),MUTED,TEAL,14)
		y += full.size.y
	else:
		caption(answer.reason,row(y,57 if mobile else 71),15,RUST,true,HORIZONTAL_ALIGNMENT_LEFT,true)
		y += 57 if mobile else 71
	y += gap
	action("Replay solution",part(y,tall+4,0,2),replay,MILK,TEAL,15).disabled = not solvable
	action("Save level",part(y,tall+4,1,2),save,GREEN,MILK,15).disabled = not solvable
	y += tall+4+gap
	action("Revert edits",part(y,tall,0,3),confirm_edit.bind("revert","Discard this draft and return to the last save?",revert),MUTED,TEAL,12).disabled = not book.dirty()
	action("Previous save",part(y,tall,1,3),confirm_edit.bind("previous","Replace the draft with the previous save?",previous_save),MUTED,TEAL,12).disabled = not book.has_previous()
	action("Restore original",part(y,tall,2,3),confirm_edit.bind("restore","Replace the draft with the original layout?",restore),MUTED,TEAL,12)
	y += tall+gap
	label_state = caption("",row(y,25),13,GREEN,true)
	update_status()

func describe_route() -> String:
	var level := book.active()
	var coords := PackedStringArray([coordinate_of(level.boards[0].start,0)])
	var example := Rules.new(level,book.answer.limit)
	for move: int in book.answer.route:
		var prev_floor := example.state.x
		var cell := move % Rules.USE
		var prefix := Rules.action_power(move).capitalize()+" " if move>=Rules.USE else ""
		example.play_action(move)
		coords.append(prefix+coordinate_of(cell,prev_floor))
		if prev_floor != example.state.x:
			if cell != level.boards[prev_floor].goal:
				coords.append("Slide "+coordinate_of(level.boards[prev_floor].goal,prev_floor))
			coords.append("Lift")
			coords.append(coordinate_of(example.state.y,example.state.x))
		elif example.state.y != cell and prefix != "Bark ":
			var end_kind: String = example.items.get(example.state.y,"")
			if end_kind in Items.TUNNELS:
				var entrance := Items.partner(example.items,example.state.y)
				if entrance != cell:
					coords.append("Slide "+coordinate_of(entrance,prev_floor))
				coords.append("Tunnel "+end_kind.right(1).to_upper()+" "+coordinate_of(example.state.y,prev_floor))
			else:
				coords.append("Slide "+coordinate_of(example.state.y,prev_floor))
	return " → ".join(coords)

func coordinate_of(cell: int, index := -1) -> String:
	var n := Rules.side(book.active(),floor_id if index < 0 else index)
	return String.chr(65+cell%n)+str(1+floori(float(cell)/n))

func confirm_edit(key: String, question: String, callback: Callable) -> void:
	confirmation = key
	ui.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
	sheet.open(key,question,callback)

func show_route(lengths: String, path: String) -> void:
	ui.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
	sheet.open("route",lengths+"\n\n"+path.replace(" → Lift → ","\n\nLift to board 2\n"),Callable())

func dismiss_sheet() -> void:
	sheet.hide()
	confirmation = ""
	ui.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED
	update_view()

func _unhandled_input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	var back_pressed := event.is_action_pressed("ui_back") or event.is_action_pressed("ui_cancel")
	if sheet.visible:
		if back_pressed:
			get_viewport().set_input_as_handled()
			dismiss_sheet()
		return
	if levels_menu.visible:
		if back_pressed:
			get_viewport().set_input_as_handled()
			toggle_levels()
		return
	if wardrobe.visible:
		if back_pressed:
			get_viewport().set_input_as_handled()
			toggle_wardrobe()
		return
	if editing and (event.is_action_pressed("editor_save") or (event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_S and event.is_command_or_control_pressed())):
		get_viewport().set_input_as_handled()
		save()
		return

func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or sheet.visible or levels_menu.visible or wardrobe.visible:
		return
	if not board.riding:
		return
	if (event is InputEventMouseButton and event.pressed) or (event is InputEventScreenTouch and event.pressed):
		if get_global_rect().has_point(event.position):
			get_viewport().set_input_as_handled()
			board.skip_ride()

## Keep the picker independent of animation redraws. Only the visible page
## creates controls, and the catalog is searched only when the query changes.
class LevelMenu extends "res://game/interface.gd":
	signal chosen(index: int)
	signal dismissed

	const PAGE_SIZE := 10
	var book: Designs
	var done: Dictionary
	var examples: Array
	var panel: Rect2
	var query: LineEdit
	var matches: Array
	var rows: Array[Button] = []
	var offset := 0
	var previous: Button
	var next: Button
	var summary: Label
	var empty_title: Label
	var empty_hint: Label
	var clear_search: Button

	func _ready() -> void:
		setup_fonts()
		add_child(ui)
		ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		resized.connect(func() -> void:
			if visible and book != null:
				build(query.text))

	func open(designs: Designs, completed: Dictionary, samples: Array) -> void:
		book = designs
		done = completed
		examples = samples
		show()
		build("")

	func build(text: String) -> void:
		begin_frame()
		rows.clear()
		surface(Rect2(Vector2.ZERO,size),Color(0.025,0.12,0.12,0.66),0)
		var fixed := 244 if examples else 190
		var pitch := clampf(floorf((size.y-30-fixed)/PAGE_SIZE),41,52)
		var span := Vector2(minf(456,size.x-28),fixed+pitch*PAGE_SIZE)
		panel = Rect2(((size-span)*0.5).round(),span)
		surface(panel,MILK,22)
		var x := panel.position.x+16
		var y := panel.position.y+12
		var w := span.x-32
		caption("Choose a level",Rect2(x+4,y,w-76,44),22,TEAL,true)
		action("Close",Rect2(x+w-72,y,72,44),dismissed.emit,MUTED,TEAL,15)
		y += 52
		if query == null:
			query = LineEdit.new()
			query.set_meta(&"persistent_control", true)
			query.placeholder_text = "Number, title or location"
			query.accessibility_name = "Search by level number, title or location"
			query.clear_button_enabled = true
			query.add_theme_color_override("font_color",TEAL)
			query.add_theme_color_override("font_placeholder_color",SUB)
			query.add_theme_color_override("caret_color",GREEN)
			query.add_theme_color_override("clear_button_color",TEAL)
			query.add_theme_color_override("clear_button_color_pressed",GREEN)
			query.add_theme_font_override("font",bold)
			query.add_theme_font_size_override("font_size",16)
			var field := skin(PAGE,8,LINE).duplicate() as StyleBoxFlat
			field.content_margin_left = 10
			field.content_margin_right = 12
			query.add_theme_stylebox_override("normal",field)
			query.add_theme_stylebox_override("focus",skin(Color.TRANSPARENT,8,GREEN))
			query.text_changed.connect(search)
			query.text_submitted.connect(func(_value: String) -> void: select_row(0))
		if query.text != text:
			query.text = text
		place(query,Rect2(x,y,w,46))
		y += 54
		empty_title = caption("No matching levels",Rect2(x,y+52,w,34),20,TEAL,true,HORIZONTAL_ALIGNMENT_CENTER)
		empty_hint = caption("Try another name or a number from 1 to %d." % book.levels.size(),Rect2(x,y+90,w,50),16,SUB,false,HORIZONTAL_ALIGNMENT_CENTER,true)
		clear_search = action("Clear search",Rect2(x+w*0.5-82,y+158,164,48),reset_search,GREEN,MILK,16)
		for i in PAGE_SIZE:
			var item := action("",Rect2(x,y,w,pitch-4),select_row.bind(i),PAGE,TEAL,15)
			rows.append(item)
			y += pitch
		y += 4
		previous = action("‹",Rect2(x,y,62,46),turn.bind(-1),MUTED,TEAL,25)
		previous.accessibility_name = "Previous levels"
		next = action("›",Rect2(x+w-62,y,62,46),turn.bind(1),MUTED,TEAL,25)
		next.accessibility_name = "More levels"
		summary = caption("",Rect2(x+62,y,w-124,46),15,TEAL,true,HORIZONTAL_ALIGNMENT_CENTER)
		if examples:
			y += 54
			var titles := PackedStringArray()
			for sample: Dictionary in examples:
				titles.append(sample.title)
			picker(titles,-1,Rect2(x,y,w*0.5-4,46),pick_sample,MUTED,TEAL,"Examples")
			action("+  New puzzle",Rect2(x+w*0.5+4,y,w*0.5-4,46),chosen.emit.bind(book.levels.size()),GOLD)
		end_frame()
		search(text)

	func pick_sample(index: int) -> void:
		chosen.emit(book.levels.size()+index+1)

	func reset_search() -> void:
		query.text = ""
		search("")
		query.grab_focus()

	func searchable(text: String) -> String:
		return text.to_lower().replace("á","a").replace("é","e").replace("í","i").replace("ó","o").replace("ú","u")

	func search(text: String) -> void:
		var needle := searchable(text.strip_edges())
		offset = 0
		matches = []
		if needle.is_empty():
			matches = range(book.levels.size())
			offset = book.current - book.current%PAGE_SIZE
		elif needle.is_valid_int():
			var index := needle.to_int()-1
			if index >= 0 and index < book.levels.size():
				matches.append(index)
		else:
			for i in book.levels.size():
				var level: Dictionary = book.levels[i]
				if needle in searchable(level.title) or needle in searchable(Designs.Catalog.PLACES[level.place]):
					matches.append(i)
		turn(0)

	func turn(step: int) -> void:
		offset = maxi(0,offset+step*PAGE_SIZE)
		var end := mini(offset+PAGE_SIZE,matches.size())
		previous.disabled = offset == 0
		next.disabled = end == matches.size()
		for control: Control in [empty_title,empty_hint,clear_search]:
			control.visible = matches.is_empty()
		for control: Control in [previous,next,summary]:
			control.visible = not matches.is_empty()
		summary.text = "%d–%d of %d" % [offset+1,end,matches.size()]
		for i in rows.size():
			var item := rows[i]
			item.visible = offset+i < end
			if not item.visible:
				continue
			var index: int = matches[offset+i]
			var prefix := "✓ " if done.has(index) else ""
			if book.levels[index] != book.saved[index]:
				prefix += "• "
			item.text = "%s%02d   %s" % [prefix,index+1,book.levels[index].title]
			item.alignment = HORIZONTAL_ALIGNMENT_LEFT
			item.tooltip_text = Designs.Catalog.PLACES[book.levels[index].place]
			dress(item,GOLD if index==book.current else PAGE,TEAL,15)
			for state: String in ["normal","hover","pressed"]:
				var row_box := item.get_theme_stylebox(state).duplicate() as StyleBoxFlat
				row_box.content_margin_left = 13
				item.add_theme_stylebox_override(state, row_box)

	func select_row(i: int) -> void:
		if offset+i < matches.size():
			chosen.emit(matches[offset+i])

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and not panel.has_point(event.position):
			accept_event()
			dismissed.emit()

## An in-frame prompt keeps the decision and its consequences readable in
## narrow windows, including when this workbench runs inside Godot itself.
class EditorSheet extends "res://game/interface.gd":
	signal dismissed
	const OPTIONS := {
		"shrink":["Shrink the grid?", "Shrink"],
		"floor":["Remove board 2?", "Remove"],
		"revert":["Discard edits?", "Discard edits"],
		"previous":["Open previous save?", "Open save"],
		"restore":["Restore original?", "Restore"],
		"route":["Shortest route", "Done"]
	}
	var panel: Rect2
	var kind: String
	var description: String
	var commit: Callable

	func _ready() -> void:
		setup_fonts()
		add_child(ui)
		ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	func open(key: String, text: String, callback: Callable) -> void:
		kind = key
		description = text
		commit = callback
		show()
		display()

	func display() -> void:
		begin_frame()
		surface(Rect2(Vector2.ZERO,size),Color(0.025,0.12,0.12,0.66),0)
		var route := kind=="route"
		var height := clampf(210+description.length()*1.35,290,560) if route else 212.0
		var span := Vector2(minf(484,size.x-28),height)
		panel = Rect2(((size-span)*0.5).round(),span)
		surface(panel,MILK,20)
		var inside := panel.grow(-22)
		var x := inside.position.x
		var y := inside.position.y
		var w := inside.size.x
		caption(OPTIONS[kind][0],Rect2(x,y,w,34),22,TEAL,true)
		var text_area := Rect2(x,y+40,w,inside.size.y-100)
		if route:
			var text := RichTextLabel.new()
			text.add_theme_font_override("normal_font",bold)
			text.add_theme_font_size_override("normal_font_size",17)
			text.add_theme_color_override("default_color",TEAL)
			text.add_theme_constant_override("line_separation",4)
			text.selection_enabled = true
			text.text = description
			place(text,text_area)
			action("Done",Rect2(x,inside.end.y-48,w,48),dismissed.emit,GREEN,MILK,17)
		else:
			caption(description,text_area,16,SUB,false,HORIZONTAL_ALIGNMENT_LEFT,true)
			var half := (w-10)*0.5
			var cancel := action("Cancel",Rect2(x,inside.end.y-48,half,48),dismissed.emit,MUTED,TEAL,16)
			action(OPTIONS[kind][1],Rect2(x+half+10,inside.end.y-48,half,48),confirm,RUST,MILK,16)
			cancel.grab_focus()
		end_frame()

	func confirm() -> void:
		var callback := commit
		dismissed.emit()
		callback.call()

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT and not panel.has_point(event.position):
			accept_event()
			dismissed.emit()
