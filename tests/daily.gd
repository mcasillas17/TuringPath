extends SceneTree

const Daily := preload("res://core/daily.gd")
const Rules := preload("res://core/rules.gd")
const Catalog := preload("res://core/catalog.gd")
const Solver := preload("res://core/solver.gd")
var failures := 0

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL  ",label)

func _initialize() -> void:
	var first := Time.get_unix_time_from_datetime_string("2028-02-10T00:00:00")
	var layouts := {}
	var walks := {}
	var locations := {}
	var elapsed := 0
	var slowest := 0
	for i in 72:
		var day := Time.get_date_string_from_unix_time(first+i*86400)
		var before := Time.get_ticks_usec()
		var level := Daily.generate(day)
		var duration := Time.get_ticks_usec()-before
		elapsed += duration
		slowest = maxi(slowest,duration)
		check(level.boards.size()==1 and level["size"] in [5,6],"Single daily grid "+day)
		check(Catalog.decode(JSON.parse_string(JSON.stringify(level)))==level,"Catalog round trip "+day)
		var key := JSON.stringify([level["size"],level.boards])
		check(not layouts.has(key),"Unique daily layout "+day)
		layouts[key] = true
		walks[level.title] = true
		locations[level.place] = true
		var answer := Solver.solve(level)
		check(answer.minimum>=6 and answer.minimum<=12,"Moderate difficulty "+day)
		var ordinal := floori(Time.get_unix_time_from_datetime_string(day+"T00:00:00")/86400.0)
		var expected_variant := posmod(ordinal,Daily.WALKS.size())
		check(level.title==Daily.WALKS[expected_variant],"Expected activity without fallback "+day)
		check(Daily._featured(level,answer,expected_variant),"Headline mechanic actually used "+day)
		var run := Rules.new(level,answer.limit)
		for move: int in answer.route:
			check(run.play_action(move),"Legal replay "+day)
		check(run.won() and run.turns==answer.minimum,"Complete the daily "+day)
		if i%7==0 or day=="2028-02-29":
			check(Daily.generate(day)==level,"Same UTC date, same walk "+day)
	check(walks.size()==Daily.WALKS.size(),"Rotate through every activity")
	check(locations.size()==Catalog.PLACES.size(),"Visit every location")
	print("Daily checks, %d dates, %.1f ms mean, %.1f ms peak, %d failures" % [layouts.size(),elapsed/72000.0,slowest/1000.0,failures])
	quit(int(failures>0))
