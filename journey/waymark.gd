extends "res://game/pixel_art.gd"
static var _cache := {}

static func butterfly(frame: int, blue: bool) -> Texture2D:
	var key := [frame,blue]
	if not _cache.has(key):
		var art := new()
		art.image=Image.create_empty(21,17,false,Image.FORMAT_RGBA8)
		for side in [-1,1]:
			var wide: int=[7,5,2,5][frame]
			for x in wide:
				var u := float(x)/wide
				var y := 6-roundi((4+frame%2)*u)
				var p: int=10+(x+1)*side
				art.box(p,y-1,1,8,INK)
				if x<wide-1:
					art.box(p,y+1,1,5,"32bbef" if blue else "ff9438")
					art.box(p,y+2,1,2,"abf4ff" if blue else "ffed71")
				elif x>=4:
					art.box(p,y+1,1,1,CREAM)
			art.oval(10+side*floori(wide/2.0),10,ceili(wide/3.0),3,INK)
			art.oval(10+side*floori(wide/2.0),10,ceili(wide/3.0)-1,2,"628cfc" if blue else "ff6141")
		art.box(9,5,3,9,INK)
		_cache[key]=ImageTexture.create_from_image(art.image)
	return _cache[key]

# Enamel trail buttons share the same stepped edge at every zoom level.
static func button(state: String) -> Texture2D:
	if not _cache.has(state):
		var art := new()
		art.image=Image.create_empty(29,29,false,Image.FORMAT_RGBA8)
		var palette: Array={
			"here":["cd6927","fff8bd","ffce4a","f19a29"],
			"done":["103d3e","83e5bb","136052","0d5149"],
			"later":["795441","fff2cc","e7d7b6","ceb996"]
		}[state]
		art.oval(14,15,14,13,INK)
		art.oval(14,14,14,13,INK)
		art.oval(14,15,12,12,palette[0])
		art.oval(14,13,12,11,palette[1])
		art.oval(14,14,11,10,palette[3])
		art.oval(14,13,11,10,palette[2])
		art.box(8,5,3,1,palette[1])
		art.box(7,6,2,1,palette[1])
		_cache[state]=ImageTexture.create_from_image(art.image)
	return _cache[state]
