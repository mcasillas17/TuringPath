@tool
extends "res://game/pixel_art.gd"

## Family pickups share one small sprite atlas with the board props.
const NAMES := {"glasses":"glasses", "list":"list", "phone":"phone", "tomato":"tomato",
	"lime":"lime", "radio":"radio", "taco":"taco treat", "axolotl":"axolotl card",
	"bird":"bird card", "ball":"ball", "steak":"steak", "chicken":"chicken",
	"car1":"red car","car2":"blue car","car3":"gold car","garage1":"red garage",
	"garage2":"blue garage","arch1":"gate 1","arch2":"gate 2","arch3":"gate 3"}
static var _icons := {}

static func icon(key: String) -> Texture2D:
	if key not in _icons:
		var art := new()
		art.image = Image.create_empty(23,23,false,Image.FORMAT_RGBA8)
		art.paint(key)
		_icons[key] = pack(art.image)
	return _icons[key]

func race_piece(key: String) -> void:
	var n:=key.right(1).to_int()-1
	var color: String=["e83432","247be3","ffaf19"][n]
	var shine: String=["ff8465","75d9ff","fff083"][n]
	var shade: String=["8b2733","21457b","b56018"][n]
	var digits := [[" x ","xx "," x "," x ","xxx"],["xxx","  x","xxx","x  ","xxx"],["xxx","  x"," xx","  x","xxx"]]
	if key.begins_with("car"):
		# Open wheels, rear wing, driver's helmet and pointed nose.
		box(0,7,6,4,INK)
		box(1,8,4,1,shine)
		box(1,10,17,7,INK)
		oval(9,10,4,5,INK)
		oval(9,9,3,3,"ffdd50")
		box(9,8,4,2,INK)
		box(2,11,13,4,color)
		box(2,11,12,1,shine)
		box(10,12,12,5,INK)
		box(11,13,10,3,color)
		box(19,15,4,3,INK)
		box(19,15,3,1,shine)
		for x in [5,16]:
			oval(x,16,3,3,INK)
			oval(x,16,1,1,"91a6b2")
			box(x,15,1,1,CREAM)
		box(7,2,5,7,INK)
		stamp(8,3,digits[n],CREAM)
	else:
		var arch := key.begins_with("arch")
		box(1,5,21,16,INK)
		box(2,6,19,14,shade)
		box(2,6,19,9,color)
		box(2,6,19,2,shine)
		box(5,10,13,11,INK)
		if arch:
			image.fill_rect(Rect2i(6,11,11,11),Color.TRANSPARENT)
		else:
			for i in 3:
				box(6,11+i*3,11,2,"8699aa")
		for i in 5:
			for x in [2,18]:
				box(x+i%2*2,10+i*2,1 if i%2 else 2,2,CREAM)
		box(7,1,9,10,INK)
		box(8,2,7,8,shade)
		stamp(10,3,digits[n],CREAM)

func paint(key: String) -> void:
	if key.begins_with("car") or key.begins_with("garage") or key.begins_with("arch"):
		race_piece(key)
		return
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
		"steak","chicken":
			oval(11,15,10,6,INK)
			oval(11,15,9,5,"68bbba")
			oval(11,14,9,4,CREAM)
			if key=="steak":
				for p in [Vector2i(8,12),Vector2i(13,10)]:
					oval(p.x,p.y,6,5,INK)
				for p in [Vector2i(8,12),Vector2i(13,10)]:
					oval(p.x,p.y,5,4,"b94a28")
					oval(p.x,p.y-1,4,3,"eb7938")
				for x in [6,10,14]:
					stamp(x,9-int(x/4),["xx ","xx "," xx"," xx"],"7f3422")
			else:
				for x in [6,12]:
					oval(x,x/3+9,4,5,INK)
					oval(x,x/3+8,3,4,"ee9531")
					oval(x,x/3+7,3,3,"ffd777")
					stamp(x-2,x/3+5,["  xx"," xx ","xx  "],"a55222")
			# A tiny green plus distinguishes instant treats from errands.
			oval(18,5,4,4,INK)
			oval(18,5,3,3,"0c804b")
			box(16,5,5,1,CREAM)
			box(18,3,1,5,CREAM)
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
