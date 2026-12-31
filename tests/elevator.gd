extends RefCounted

## The original apartment elevator puzzle stays available to the transition
## and editor tests without occupying a slot in the opening campaign.
static func layout() -> Dictionary:
	return {"title":"Going down!", "place":"home", "size":4, "extra":2, "boards":[
		{"start":12,"goal":3,"blocked":[10],"balls":[]},
		{"start":0,"goal":15,"blocked":[9],"balls":[]}
	]}

static func add_to(book: RefCounted) -> int:
	book.levels.append(layout())
	book.saved.append(layout())
	return book.levels.size()-1
