@tool
class_name WardrobeDialog
extends "res://game/interface.gd"

signal picked(style: String)
signal dismissed

const Designs := preload("res://core/designs.gd")
const TINTS := {
	"home":Color("ffdfd5"),"park":Color("d3e6ff"),"snow":Color("cef1ea"),
	"redmond":Color("ceead8"),"kirkland":Color("c2e7ff"),"seattle":Color("e4dafa"),
	"alki":Color("c5efef"),"orchard":Color("ffe5a9"),"xochimilco":Color("e3ecff"),
	"san_angel":Color("ffcfde"),"museo":Color("c8e6d8"),"ajusco":Color("dadaff"),
	"coyoacan":Color("ffd3e5"),"marquesa":Color("ffe3bd"),
	"bainbridge":Color("cee4f6"),"orcas":Color("c7f5f2")
}
const PAGE_SIZE := 4

class Portrait extends "res://game/illustration.gd":
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	func _draw() -> void:
		sitting(size*Vector2(0.5,0.51),size.y*1.1,0)

class Badge extends Control:
	var symbol: String
	const PIXELS := {
		"open":["         ","         ","xx     xx"," xx   xx ","  xx xx  ","   xxx   ","    x    "],
		"lock":["   xxx   ","  x   x  ","  x   x  "," xxxxxxx "," xxx xxx "," xxx xxx "," xxxxxxx "],
		"check":["         ","       xx","      xx ","xx   xx  "," xx xx   ","  xxx    ","   x     "]
	}

	func _init(kind: String) -> void:
		symbol = kind
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var unit := floorf(size.x / 13.0)
		var center := size*0.5
		var origin := (center-Vector2(4.5,3.5)*unit).round()
		var color := Color("164941")
		var bg := Color("ffce68") if symbol != "lock" else Color("e4ecdd")
		draw_circle(center,center.x,bg)
		var icon: Array = PIXELS[symbol]
		for y in icon.size():
			for x in icon[y].length():
				if icon[y][x] == "x":
					draw_rect(Rect2(origin+Vector2(x,y)*unit,Vector2.ONE*unit),color)

var panel: Rect2
var page := 0

func _ready() -> void:
	setup_fonts()
	add_child(ui)
	ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func display(book: Designs, editing: bool, preview: String) -> void:
	begin_frame()
	surface(Rect2(Vector2.ZERO,size),Color(0.025,0.12,0.12,0.66),0)
	var w := minf(430,size.x-28)
	var h := 652.0
	panel = Rect2(((size-Vector2(w,h))*0.5).round(),Vector2(w,h))
	var x := panel.position.x+18
	var y := panel.position.y
	var width := w-36
	surface(panel,MILK,22)
	caption("Turing’s bandanas",Rect2(x+3,y+15,width,35),25,TEAL,true)
	var summary := "%d of %d collected" % [book.unlocked.size(),Designs.BANDANAS.size()]
	if editing:
		summary += "  ·  Try any style in Editor"
	if not book.wardrobe_error.is_empty():
		summary = "Couldn’t save. Choose a style to retry."
	caption(summary,Rect2(x+4,y+49,width,23),14,SUB,true)
	var choice := book.favorite if preview.is_empty() else preview
	y += 79
	var styles := Designs.BANDANAS.keys()
	var first := page*PAGE_SIZE
	var last := mini(first+PAGE_SIZE,styles.size())
	for style: String in styles.slice(first,last):
		var locked := style not in book.unlocked
		var active := style == choice
		var title: String = Designs.BANDANAS[style]
		var detail := "Tap to wear"
		if locked:
			detail = "Finish level %d" % Designs.MILESTONES.find_key(style)
			if editing:
				detail = "Preview only" if active else "Tap to preview"
		elif active:
			detail = "Wearing now"
		elif choice == "auto" and style == book.outfit(editing):
			detail = "Wearing on this walk"
		var r := Rect2(x,y,width,85)
		var b := action("",r,picked.emit.bind(style),GREEN if active else PAGE)
		b.accessibility_name = title + ". " + detail
		b.disabled = locked and not editing
		surface(Rect2(x+6,y+5,79,75),TINTS[style],10)
		var face := Portrait.new()
		face.outfit = style
		place(face,Rect2(x+8,y+6,75,73))
		caption(title,Rect2(x+97,y+15,width-148,29),18,MILK if active else TEAL,true)
		caption(detail,Rect2(x+97,y+43,width-147,23),14,MILK if active else SUB)
		if active or locked:
			place(Badge.new("check" if active else "lock"),Rect2(x+width-44,y+27,30,30))
		y += 94
	y = panel.position.y + 454
	var back := action("‹",Rect2(x,y,64,48),change_page.bind(-1,book,editing,preview),MUTED,TEAL,24)
	back.accessibility_name = "Previous bandanas"
	back.disabled = page == 0
	var next := action("›",Rect2(x+width-64,y,64,48),change_page.bind(1,book,editing,preview),MUTED,TEAL,24)
	next.accessibility_name = "More bandanas"
	next.disabled = last == styles.size()
	caption("%d–%d of %d" % [first+1,last,styles.size()],Rect2(x+64,y,width-128,48),16,TEAL,true,HORIZONTAL_ALIGNMENT_CENTER)
	y += 57
	var auto := choice == "auto"
	var matching := action("",Rect2(x,y,width,64),picked.emit.bind("auto"),GREEN if auto else MUTED)
	matching.accessibility_name = "Match the walk"
	caption("Match the walk",Rect2(x+16,y+7,width-65,25),17,MILK if auto else TEAL,true)
	var explanation := "Preview each location’s bandana." if editing else "Use unlocked styles by location."
	caption(explanation,Rect2(x+16,y+31,width-55,23),14,MILK if auto else SUB)
	if auto:
		place(Badge.new("check"),Rect2(x+width-44,y+17,30,30))
	action("Done",Rect2(x,y+77,width,46),dismissed.emit,GOLD,TEAL,17)
	end_frame()

func change_page(step: int, book: Designs, editing: bool, preview: String) -> void:
	page = clampi(page+step,0,floori((Designs.BANDANAS.size()-1)/float(PAGE_SIZE)))
	display(book,editing,preview)

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and not panel.has_point(event.position):
		accept_event()
		dismissed.emit()
