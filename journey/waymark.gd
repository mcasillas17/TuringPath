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
