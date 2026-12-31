extends "res://game/pixel_art.gd"
## The same legible number face sits on different terrain in each region.
## Cache at native pixel resolution. Never build per-walk or per-frame art.
const STONE := ["494159","776676","c0a390","f5ddab"]
const OAK := ["633345","9d4d2c","da8740","ffd780"]
const ICE := ["2a4f81","467caa","9adedf","ffffff"]
const TURF := ["204947","39794b","79b840","c6e660"]
const POND := ["18495d","158084","51c7bd","bafff0"]
const PAPER := ["cd7740","f3bb6b","fff2c6","fffde7"]
const MOSS := ["064047","14715f","168367","76d8a7"]
const HONEY := ["b7522b","ed9321","ffcb48","fff69c"]
const FLOWERS := {
	"park":"ff6954","home":"f67e59","seattle":"868ef5","redmond":"fd806e",
	"kirkland":"ff81a7","bainbridge":"ff6351","orcas":"ffe783","alki":"ffc295",
	"orchard":"ff6048","snow":"d2ffff","xochimilco":"ff73a2","coyoacan":"f2689e",
	"san_angel":"b791ff","museo":"ffc356","ajusco":"bc90f8","marquesa":"fff0ba"
}
const WATER := ["xochimilco","bainbridge"]
const LAWN := ["park","orchard","ajusco","orcas","marquesa"]
const STREET := ["redmond","seattle","coyoacan","san_angel","museo"]
static var _cache := {}

static func pin(place: String, active: bool, done: bool) -> Texture2D:
	var key := [place,active,done]
	if not _cache.has(key):
		var art := new()
		art.image=Image.create_empty(53,41,false,Image.FORMAT_RGBA8)
		art.platform(place)
		art.medallion(HONEY if active else (MOSS if done else PAPER))
		_cache[key]=ImageTexture.create_from_image(art.image)
	return _cache[key]

func platform(place: String) -> void:
	var pal := OAK
	if place in LAWN:
		pal=TURF
	elif place in STREET:
		pal=STONE
	elif place in WATER:
		pal=POND
	elif place=="snow":
		pal=ICE
	# A little ledge, in three planes, with an irregular lower lip.
	oval(26,26,23,12,INK)
	oval(26,26,22,11,pal[0])
	oval(26,25,22,10,pal[1])
	for x in range(7,48,5):
		var y := 33-roundi(pow((x-26)/20.0,2)*5)
		box(x,y-4,2,5,pal[0])
		box(x+2,y-3,1,3,pal[2])
	oval(26,22,23,11,INK)
	oval(26,22,22,10,pal[2])
	oval(26,21,22,9,pal[3])
	oval(26,22,20,7,pal[1])
	for side in [-1,1]:
		var x: int=26+side*21
		if place in WATER:
			oval(x,26,4,3,"095351")
			oval(x,25,4,2,"69b645")
			box(x-2,24,4,1,"d2ef57")
			box(x-1,31,4,1,"e4fffb")
			box(x-4,33,4,1,"75f8eb")
		elif place in LAWN or place in STREET:
			for i in 3:
				var p: int=x+side*(i*2-2)
				var y := 21+i*2
				oval(p,y,3,4,"193642")
				oval(p,y-1,2,3,"29925a")
				box(p-1,y-3,2,2,"b1da55")
		elif place=="snow":
			oval(x,21,4,3,INK)
			oval(x,21,4,2,"78bede")
			oval(x,20,4,2,CREAM)
			box(x,22,1,5,"e1fcff")
		else:
			box(x-2,16,5,12,INK)
			box(x-1,17,3,10,pal[2])
			box(x-1,18,1,7,pal[1])
			box(x-1,17,3,2,pal[3])
		if place in LAWN or place in WATER or place in STREET:
			var y := 18 if side==1 else 23
			oval(x,y,3,3,INK)
			oval(x,y-1,2,2,FLOWERS[place])
			box(x-1,y-2,2,2,CREAM)

func medallion(pal: Array) -> void:
	oval(26,17,19,15,INK)
	oval(26,19,19,15,INK)
	oval(26,19,18,14,pal[0])
	oval(26,17,18,14,pal[1])
	oval(26,16,18,13,pal[3])
	oval(26,17,17,13,pal[2])
	# Split highlights follow the stepped edge of the enamel.
	box(17,6,6,1,pal[3])
	box(14,8,4,1,pal[3])
	box(12,10,2,2,pal[3])
	box(35,27,3,1,pal[1])
	box(29,29,6,1,pal[1])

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
