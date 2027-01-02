@tool
extends "res://game/pixel_art.gd"

## Family pickups share one small sprite atlas with the board props.
const NAMES := {"glasses":"glasses", "list":"list", "phone":"phone", "tomato":"tomato",
	"lime":"lime", "radio":"radio", "taco":"taco treat", "axolotl":"axolotl card",
	"bird":"bird card", "ball":"ball"}
static var _icons := {}

static func icon(key: String) -> Texture2D:
	if key not in _icons:
		var art := new()
		art.image = Image.create_empty(23,23,false,Image.FORMAT_RGBA8)
		art.paint(key)
		_icons[key] = pack(art.image)
	return _icons[key]

func paint(key: String) -> void:
	match key:
		"glasses":
			box(1,8,21,3,INK)
			for x: int in [6,16]:
				oval(x,12,4,5,INK)
				oval(x,12,3,3,"77bed1")
				oval(x,11,3,2,"b3f7f1")
				box(x-2,10,2,2,CREAM)
			box(7,8,10,1,"ad5b3c")
			box(3,6,2,3,INK)
			box(18,6,2,3,INK)
		"phone","list","axolotl","bird":
			box(4,1,15,21,INK)
			box(5,2,13,19,"dd8b50" if key=="list" else "19737e")
			box(6,3,11,16,CREAM)
			match key:
				"list":
					box(8,1,7,3,INK)
					box(9,1,5,2,"eb4a4f")
					for y: int in [6,10,14]:
						box(7,y,2,2,"eb6559")
						box(10,y,6,1,"6d4851")
				"phone":
					box(6,3,11,16,"48c0bb")
					box(6,3,3,6,INK)
					box(7,4,1,1,CREAM)
					stamp(8,11,["xx  xx","xxxxxx"," xxxx ","  xx  "],"fff4b8")
				_:
					box(7,4,9,9,"72c2bf")
					oval(11,9,4,3,"ff8c9a" if key=="axolotl" else "2666b8")
					box(9,8,1,2,INK)
					box(13,8,1,2,INK)
					if key=="axolotl":
						for x: int in [6,15]:
							box(x,6,2,3,"dc3267")
					else:
						box(10,10,3,2,"ffc239")
					box(8,15,7,2,"b35450")
		"tomato","lime","ball":
			var colors: Array = {"tomato":["b42b48","ff654a"],"lime":["438f44","b4e652"],"ball":["a79e1d","edf440"]}[key]
			oval(11,12,9,8,INK)
			oval(11,12,8,7,colors[0])
			oval(10,11,7,5,colors[1])
			box(6,9,3,2,CREAM)
			if key=="ball":
				stamp(9,6,["   x","   x","  x ","xx  "],CREAM)
				stamp(10,13,["    xxx","  xx   "," x     "," x     ","x      "],CREAM)
			else:
				stamp(6,2,["    xx    ","    xx  xx","xxxxxxxxx ","  xxxxxx  "," xx   xxx "],"266949")
		"taco":
			oval(11,12,10,7,INK)
			oval(11,12,9,6,"ffb43f")
			oval(10,12,8,5,"a84133")
			for x: int in [4,9,14]:
				oval(x,10,2,2,"69bd42")
				box(x+1,10,2,2,"f83d32")
			oval(11,15,10,4,INK)
			oval(11,15,9,3,"ffcf56")
			box(5,13,6,1,CREAM)
			box(12,16,2,1,"e67d31")
		"radio":
			box(6,3,11,6,INK)
			box(8,5,7,4,CREAM)
			box(1,7,21,13,INK)
			box(2,8,19,11,"dd4939")
			box(3,8,17,1,"ff9763")
			oval(7,13,4,4,INK)
			oval(7,13,3,3,"664657")
			box(12,10,7,3,INK)
			box(13,11,5,1,"ffc359")
			for x: int in [13,18]:
				oval(x,16,1,1,CREAM)
		"duck":
			oval(10,15,8,4,INK)
			oval(10,14,7,4,CREAM)
			oval(8,14,4,2,"e29956")
			oval(15,9,4,5,INK)
			oval(15,9,3,4,"33866a")
			box(16,7,1,2,CREAM)
			box(18,10,4,2,"ffac38")
