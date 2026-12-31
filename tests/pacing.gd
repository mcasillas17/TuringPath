extends SceneTree

## Guard the campaign's introductions and pacing independently of saved edits.
const Catalog := preload("res://core/catalog.gd")
const Solver := preload("res://core/solver.gd")
const Rules := Solver.Rules
const Worksheet := preload("res://tools/worksheet.gd")
var errors := 0

func check(ok: bool, label: String) -> void:
	if not ok:
		printerr("FAIL ",label)
		errors+=1

func _initialize() -> void:
	var book := Catalog.campaign()
	var first := {}
	var prev := {}
	var fetch_run := 0
	var longest := 0
	var previous_min := 0
	var rise := 0
	var seeds := {}
	for i in book.size():
		var level: Dictionary = book[i]
		var number := i+1
		var features := {}
		if level.boards.size()>1:
			features["find"]=true
		for board: Dictionary in level.boards:
			if not board.balls.is_empty():
				features["fetch"]=true
			if board.has("tower"):
				features["tower"]=true
			for item: String in board.get("items",{}).values():
				var key := item if item in Rules.Items.TUNNELS else item.get_slice("_",0)
				features["ice" if key.begins_with("ice") else key]=true
		for key: String in features:
			if key not in first:
				first[key]=number
		if number>=201:
			fetch_run=fetch_run+1 if "fetch" in features else 0
			longest=maxi(longest,fetch_run)
		if number>205:
			check(prev!=features,"Repeated combination at %d"%number)
		prev=features
		var answer := Solver.campaign_answer(i,level)
		rise=maxi(rise,answer.minimum-previous_min)
		previous_min=answer.minimum
		if number==69:
			check(answer.limit==10 and no_trade(level)==11,"Power swap must matter within the move limit")
	for n: int in Worksheet.DEBUTS:
		var feature: String = Worksheet.DEBUTS[n]
		check(first.get(feature)==n,"%s should first appear at %d, found %s"%[feature,n,first.get(feature)])
	check(first.fetch==11 and first.tower==21,"Opening lessons")
	check(rise<=6 and longest<=4,"Check difficulty jumps and Fetch streaks")
	var count := 29
	for line: String in FileAccess.get_file_as_string("res://tools/tour.txt").split("\n",false):
		if line[0] in ["#","["]:
			continue
		count+=1
		var spec := line.get_slice(" ",0)
		var seed := spec.get_slice("@",1).to_int() if "@" in spec else count
		check(seed>=30 and seed<=book.size() and not seeds.has(seed),"Invalid course seed at %d"%count)
		seeds[seed]=true
		check(line.substr(spec.length()+1)==book[count-1].title,"Stale tour at %d"%count)
	check(count==book.size(),"Plan length")
	print("Largest increase ",rise,", longest two-board Fetch streak ",longest,", ",errors," failures")
	quit(int(errors>0))

# Search walk 69 again, forbidding trades but permitting spending a power
# on the way to another. A longer budget would let players skip the lesson.
func no_trade(level: Dictionary) -> int:
	var start := [Rules.enter(level,0),Rules.starting_items(level,0)]
	var frontier := [start]
	var seen := {start:true}
	for turn in range(1,12):
		var pending := []
		for here: Array in frontier:
			var options := Rules.options(level,here[0],here[1])
			for action: int in options:
				if action<Rules.USE and here[1].has(Rules.Items.POCKET) and here[1].get(action,"") in Rules.Items.POWERS:
					continue
				var after: Array = options[action]
				if Rules.complete(level,after[0],after[1]):
					return turn
				if not seen.has(after):
					pending.append(after)
					seen[after]=true
		frontier=pending
	return -1
