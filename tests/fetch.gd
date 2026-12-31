extends RefCounted

## Small, fixed layouts keep tap and editor tests independent of campaign edits.
static func layout() -> Dictionary:
	return {"title":"One throw","place":"home","size":4,"extra":2,
		"boards":[{"start":12,"goal":3,"blocked":[4,11],"balls":[10]}]}

static func early_finish() -> Dictionary:
	return {"title":"Almost home","place":"home","size":4,"extra":2,
		"boards":[{"start":15,"goal":9,"blocked":[7],"balls":[0]}]}
