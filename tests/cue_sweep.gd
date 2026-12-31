extends SceneTree
## Exercise the animation events, including transfers, on every stored solution.
## The separate mixer test verifies these events actually make sound.
const CUES := ["jump","land","fetch","ring","hoop","tunnel","mud","truck","pickup",
	"power","dog","scooter","dig","bark","rock","pen","sheep","ice","bike","travel"]
const Board=preload("res://game/board.gd")
const Catalog=preload("res://core/catalog.gd")
const Solver=preload("res://core/solver.gd")
var active := 0
var times := {}
var first := {}
func record(s: String) -> void:
	times[s]=times.get(s,0)+1
	if s not in first:
		first[s]=active
func _initialize() -> void:
	var board:=Board.new()
	board.action_effect.connect(record)
	var levels:=Catalog.campaign()
	for i in levels.size():
		active=i+1
		var answer:=Solver.campaign_answer(i,levels[i])
		board.setup(levels[i],answer.limit)
		for input: int in answer.route:
			board.tap(board.run.state.y)
			if input>=64:
				board.toggle_power(Board.Rules.action_power(input))
			board.tap(input%64)
			board.advance_time(2.0)
			if board.riding:
				board.skip_ride()
		if not board.run.won():
			printerr("FAIL at ",i+1)
			quit(1)
			return
	board.free()
	for name: String in CUES:
		if name not in times:
			printerr("FAIL Missing board cue ",name)
			quit(1)
			return
	print("First cue by walk ",first)
	print("Replayed ",levels.size()," board solutions and checked ",times.size()," cues.")
	quit()
