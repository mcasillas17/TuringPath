class_name TravelJournalView
extends "res://journey/trail.gd"

const CAPTIONS := {
	"home":"One paw on the door. Both eyes on me.",
	"park":"One more throw. Then one more after that.",
	"redmond":"He checked every corner for the truck.",
	"kirkland":"All those sails, and he spotted one ball.",
	"seattle":"A little dog under a very tall needle.",
	"alki":"We left paw prints all the way down Alki.",
	"bainbridge":"First off the ferry, nose in the wind.",
	"orcas":"We shared a view from the top of the island.",
	"orchard":"He tried to play fetch with an apple.",
	"snow":"His white paws disappeared in the snow.",
	"xochimilco":"A whole island for every round of fetch!",
	"coyoacan":"Turing met two coyotes made of bronze.",
	"san_angel":"Purple petals followed us all the way home.",
	"museo":"He listened to the rain under El Paraguas.",
	"ajusco":"Turing counted sheep. I counted pinecones.",
	"marquesa":"Every sheep home before sunset."
}
const FieldArt := preload("res://game/field_art.gd")
var wardrobe_index := 0
var wardrobe_grid := false
var album_page := 0
var medals := false
var name_box: LineEdit
var selected_avatar := 0
var exit_panel := Rect2()
static var _bandana_badges := {}
signal exit_requested

# The two parts of the park sign land separately. Letters have independent
# spacing so the dark keylines never close the counters on a narrow cover.
const SPRIG := [
	"       dd      ",
	"      dhgd     ",
	"      dhggd    ",
	"   dd dgggd    ",
	"  dhgd dgdd    ",
	"  dhggd d      ",
	"   dgggdd  ddd ",
	"    dddd ddhhgd",
	"  ddd   ddgggdd",
	" dhgggdd dddd  ",
	"  dddggdd      ",
	"     ddd d     ",
	"          dd   "
]

static var _sprig_tex := {}

func sprig(p: Vector2, mirror: int) -> void:
	if not _sprig_tex.has(mirror):
		var leaves := {"d":Color("153c34"),"g":Color("5fa844"),"h":Color("c4db58")}
		var h := SPRIG.size()
		var w: int = SPRIG[0].length()
		var img := Image.create_empty(w,h,false,Image.FORMAT_RGBA8)
		for j in h:
			for i in w:
				var letter: String = SPRIG[j][i]
				if letter!=" ":
					var x := i if mirror>0 else (w-1-i)
					img.set_pixel(x,j,leaves[letter])
		_sprig_tex[mirror] = PixelArt.pack(img)
	var span := Vector2(SPRIG[0].length(),SPRIG.size())*3.0
	var ox := -7*3.0 if mirror>0 else -(SPRIG[0].length()-1-7)*3.0
	draw_texture_rect(_sprig_tex[mirror],Rect2((p+Vector2(ox,-6*3.0)).round(),span),false)

func raised_letters(word: String, at: Vector2, pts: int, spacing: float, face: Color, trim: Color) -> void:
	var widths: Array[float]=[]
	var span := (word.length()-1)*spacing
	for letter in word:
		var w := TITLE.get_string_size(letter,HORIZONTAL_ALIGNMENT_LEFT,-1,pts).x
		span+=w
		widths.append(w)
	var x := at.x-span*0.5
	for i in word.length():
		var p := Vector2(x+widths[i]*0.5,at.y).round()
		var max_width := widths[i]+4
		lettering(word[i],p+Vector2(0,5),pts,max_width,trim,6,TITLE,NIGHT)
		lettering(word[i],p+Vector2(0,3),pts,max_width,trim,3,TITLE,trim)
		lettering(word[i],p,pts,max_width,face)
		x+=widths[i]+spacing

# Draw the two folded tails before the ribbon face. The dark keyline
# surrounds the entire silhouette, including the swallowtail notch.
func ribbon(at: Vector2, w: float, h: float) -> void:
	for side in [-1,1]:
		var end := at.x+int(side)*(w*0.5-8)
		for border in [3,0]:
			for i in 8:
				var inset := maxi(0,i-2)*3
				var edge: float=end+side*i*4
				var color := NIGHT if border else (Color("ed644b") if i==7 else Color("942638"))
				var span := h*0.78
				for half in [-1,1]:
					var y: float=at.y+11+half*(span+inset)*0.25
					box(centered(Vector2(edge,y),Vector2(4+border*2,(span-inset)*0.5+border*2)),color)
		box(centered(Vector2(end,at.y+h*0.5+4),Vector2(12,8)),Color("702639"))
	var panel := centered(at,Vector2(w,h))
	cut(panel.grow(4),NIGHT,12)
	cut(panel,Color("ff9861"),9)
	cut(Rect2(panel.position+Vector2(0,4),panel.size-Vector2(0,4)),Color("8a2935"),9)
	cut(panel.grow(-5),Color("ba393a"),6)

func trail_logo(logo_y: float) -> void:
	var upper_y := logo_y-roundf((1-settle(0.20))*39)
	var lower_y := logo_y+75-roundf((1-settle(0.22,0.06))*17)
	var upper := centered(Vector2(216,upper_y),Vector2(350,99))
	for side in [-1,1]:
		sprig(Vector2(216+side*167,upper_y-43),-side)
	trail_sign(upper)
	raised_letters("TURING",Vector2(216,upper_y-4),99,5,Color("fff4cb"),Color("bd633b"))
	ribbon(Vector2(216,lower_y),286,75)
	for side in [-1,1]:
		var p := Vector2(216+side*111,lower_y-1)
		paw(p+Vector2(0,3),30,Color("7f2838"))
		paw(p,30,PARCHMENT)
		glint(Vector2(216+side*171,upper_y+7*side),6+3*sin(entry_time()*PI/0.6)*side if entry_time()<0.6 else 6,YELLOW)
	raised_letters("PATH",Vector2(216,lower_y-5),80,6,Color("ffdb63"),Color("cf622a"))

func title_portrait(center: Vector2, d: float) -> void:
	var base := center+Vector2(-d*0.08,d*0.445)
	# Subtle sunlit path glow lifts Turing's ears and coat cleanly off the park fence.
	draw_circle(center-Vector2(0,d*0.06),d*0.56,Color(1.0,0.97,0.82,0.16))
	draw_circle(center-Vector2(0,d*0.06),d*0.42,Color(1.0,0.98,0.88,0.14))
	shadow(base+Vector2(0,2),d*0.49,0.23)
	sitting(center,d,idle_pose())
	# Two diminishing bounces, with a fixed contact shadow. The ball leaves
	# Turing's face clear and never crosses into the navigation controls.
	var t := entry_time()
	var lift := 0.0
	if t<0.35:
		lift=0.27*(1.0-pow(t/0.35,2))
	elif t<0.56:
		var arc := (t-0.35)/0.21
		lift=0.36*arc*(1.0-arc)
	elif t<0.68:
		var arc := (t-0.56)/0.12
		lift=0.10*arc*(1.0-arc)
	var side := 1 if not spread() and size.y<810 else -1
	var foot := Vector2(center.x+side*d*0.40,base.y)
	shadow(foot,d*(0.09-lift*0.12),0.24)
	mounted(FetchArt.ball(0,0),foot-Vector2(0,d*(0.095+lift)),d*0.216)
	touch(centered(center,Vector2.ONE*d),"turing",closet)

func title_action(r: Rect2, label: String, subtitle: String, id: String, action: Callable, colors: Array, icon: String) -> void:
	var primary := colors==GOLD
	var down := held_id==id
	var center := r.get_center()+Vector2(0,3 if down else 0)
	var face := centered(center,r.size)
	plaque(face,colors,1 if down else 4)
	var ink := PLUM if primary else WHITE
	if primary:
		var arrow := center+Vector2(r.size.x*0.5-42,-1)
		cut(centered(arrow,Vector2(51,48)),Color("e49437"),12)
		cut(centered(arrow-Vector2(0,2),Vector2(47,44)),PARCHMENT,12)
		glyph(icon,arrow+Vector2(2,-2),2.3,PLUM)
		lettering(label,center+Vector2(-25,-14),39,r.size.x-89,ink)
		small(subtitle,center.x-25,center.y+15,18,r.size.x-84,ink)
	else:
		glyph(icon,center-Vector2(r.size.x/2-37,1),2.6,YELLOW)
		lettering(label,center+Vector2(12,-14),32,r.size.x-72,ink)
		small(subtitle,center.x+12,center.y+12,17,r.size.x-64,ink)
	touch(r,id,action)

func title_tabs(top: float) -> void:
	var dock := Rect2(22,top,388,75)
	plaque(dock,CREAM,2)
	var tabs := [
		["Map","map",goto.bind("world")],
		["Bandanas","scarf",closet],
		["Journal","book",album]
	]
	for i in tabs.size():
		var r := Rect2(27+126*i,top+4,126,67)
		var tab: Array=tabs[i]
		if i>0:
			box(Rect2(r.position.x-1,top+13,2,49),SEAM)
		if held_id==tab[1]:
			cut(r.grow(-3),Color("f6db98"),6)
		var c := r.get_center()
		glyph(tab[1],c-Vector2(0,13),2.55,NIGHT)
		lettering(tab[0],c+Vector2(0,16),28,119,DEEP)
		touch(r,tab[1],tab[2])

func title_view() -> void:
	var h := size.y
	if spread() and extra_pane.end.x<0:
		# Crop below the agility equipment to keep the ground clear.
		Places.backdrop(self,view_rect(),"park",0.78)
	elif spread():
		scenery("park")
	else:
		# As the available portrait gets shorter, crop more sky to keep
		# the ball and both paws clear of the fence in the painting.
		var aspect := view_rect().size.y/view_rect().size.x
		var crop := lerpf(0.84,1.0,smoothstep(1.40,1.77,aspect))
		scenery("park",lerpf(crop,0.44,smoothstep(1.80,2.08,aspect)))
	warm_vignette(view_rect(), 0.20)
	flecks()
	var start := h-266
	var foot := start-21
	var middle: Vector2
	var diameter: float
	if compact():
		# The logo and dog share the other pane, leaving the full height for controls.
		var head := extra_pane.get_center()
		var top := extra_pane.position.y
		var factor := minf(1.0,minf(extra_pane.size.x/398.0,extra_pane.size.y/500.0))
		draw_set_transform(Vector2(head.x-216*factor,top+22),0,Vector2.ONE*factor)
		trail_logo(58)
		draw_set_transform(Vector2.ZERO)
		foot=extra_pane.end.y-42
		diameter=minf(extra_pane.size.x*0.69,(extra_pane.size.y-65-186*factor)*1.07)
		middle=Vector2(head.x,foot-diameter*0.445)
		start=(h-266)*0.62+55
		note_sign("%d / %d walks"%[complete.size(),book.levels.size()],Vector2(216,(start+65)/2),284,31)
	else:
		var logo_y := h*0.28 if spread() else maxf(136,h*0.174)
		trail_logo(logo_y)
		diameter=minf((foot-logo_y-127)*1.05,263)
		middle=Vector2(216,foot-diameter*0.445)
		if spread():
			diameter=minf(extra_pane.size.x*0.70,extra_pane.size.y*0.64)
			middle=extra_pane.get_center()+Vector2(0,extra_pane.size.y*0.09)
			note_sign("%d / %d walks"%[complete.size(),book.levels.size()],Vector2(216,(logo_y+120+start)/2),284,31)
	title_portrait(middle,diameter)
	if screen=="quit":
		# Keep the controls in the same thumb area, clear of the fold.
		hits.clear()
		box(view_rect(),Color("17132e60"))
		exit_panel=Rect2(26,start+5,380,235)
		plaque(exit_panel)
		var center := exit_panel.get_center()
		lettering("Exit Turing Path?",center-Vector2(0,67),42,331,DEEP)
		small("Tap Exit or use Back again.",216,center.y-25,19,330,PLUM)
		for side in [-1,1]:
			box(Rect2(216+side*86-64,center.y+10,128,2),SEAM)
		glyph("heart",center+Vector2(0,11),2.0,PLUM)
		button(centered(center+Vector2(-86,63),Vector2(158,60)),"Stay","stay",goto.bind("title"),GOLD,"play",34)
		button(centered(center+Vector2(86,63),Vector2(158,60)),"Exit","exit",exit_requested.emit,JADE,"",34)
		return
	var first := complete.is_empty() and not profile.has_section_key("walk","next")
	var label := "Start walking" if first else "Continue · Walk %d" % (route_index+1)
	if route_index in complete:
		label="Replay · Walk %d"%(route_index+1)
	var place := Places.name_of(book.levels[route_index].place)
	title_action(Rect2(34,start,364,80),label,place,"play",travel.bind(route_index,true),GOLD,"play")
	var best := int(profile.get_value("daily",Time.get_date_string_from_system(true),0))
	var daily_hint := "A new puzzle every day"
	if best>0:
		daily_hint="Best today · %d moves" % best
	title_action(Rect2(51,start+94,330,66),"Daily Walk",daily_hint,"daily",view_requested.emit.bind("daily"),JADE,"sun")
	title_tabs(start+174)
	square(391,41,"settings",view_requested.emit.bind("settings"))
	# Anchor '?' at the top-left of the viewport on left-right landscape splits
	# instead of stranding it in the center seam.
	if spread() and extra_pane.end.x<0:
		square(extra_pane.position.x+41,41,"help",view_requested.emit.bind("guide"))
	else:
		square(41,41,"help",view_requested.emit.bind("guide"))

func closet() -> void:
	wardrobe_index=Designs.BANDANAS.size() if racing_set else Designs.BANDANAS.keys().find(book.outfit(false))
	wardrobe_grid=false
	goto("closet")

func toggle_wardrobe_grid() -> void:
	wardrobe_grid=not wardrobe_grid
	queue_redraw()

func pick_wardrobe_style(idx: int) -> void:
	wardrobe_index=clampi(idx,0,Designs.BANDANAS.size()-1)
	wardrobe_grid=false
	queue_redraw()

func change_style(direction: int) -> void:
	wardrobe_index=posmod(wardrobe_index+direction,Designs.BANDANAS.size()+int(race_unlocked()))
	queue_redraw()

func wear(style: String) -> void:
	if style!="auto" and style not in book.unlocked:
		return
	book.choose_bandana(style)
	if racing_set and book.wardrobe_error.is_empty():
		racing_set=false
		profile.set_value("family","racing_set",false)
		save_profile()
	outfit=current_outfit()
	view_requested.emit("dress")
	if style=="auto" and not racing_set:
		wardrobe_index=Designs.BANDANAS.keys().find(outfit)
	if not book.wardrobe_error.is_empty():
		say(book.wardrobe_error)

func preview_race_set() -> void:
	if race_unlocked():
		wardrobe_index=Designs.BANDANAS.size()
		wardrobe_grid=false
		queue_redraw()

func toggle_race_set() -> void:
	if not race_unlocked():
		return
	racing_set=not racing_set
	profile.set_value("family","racing_set",racing_set)
	save_profile()
	outfit=current_outfit()
	wardrobe_index=Designs.BANDANAS.size() if racing_set else Designs.BANDANAS.keys().find(outfit)
	view_requested.emit("dress")
	queue_redraw()

func race_podium(foot: Vector2, width: float, height: float, caption := "1") -> void:
	var base := centered(foot+Vector2.DOWN*height*0.44,Vector2(width,height))
	cut(base,PLUM,3)
	cut(base.grow(-2),GOLD[0],2)
	box(Rect2(base.position+Vector2(3,3),Vector2(width-6,2)),YELLOW)
	var tile := floorf(minf(height*0.32,width*0.075))
	var badge := caption!="1"
	if badge:
		cut(base.grow(-4),DEEP,2)
	for side in [-1,1]:
		for i in 8:
			var offset := Vector2(side*(width*0.5-(8 if badge else 4)-tile*(i%4+0.5)),tile*(floori(i/4.0)-0.5))
			box(centered(base.get_center()+offset,Vector2.ONE*tile),PLUM if (i+floori(i/4.0))%2==0 else WHITE)
	lettering(caption,base.get_center(),clampi(int(height),16,33),width-8*tile-24 if badge else width*0.43,WHITE if badge else PLUM)

func preview_dog(style: String, center: Vector2, diameter: float, podium := "") -> void:
	var old := outfit
	outfit=style
	if not podium.is_empty():
		race_podium(center+Vector2.DOWN*(diameter*0.445-3),clampf(diameter*0.85,226,304),46,podium)
	sitting(center,diameter,idle_pose())
	outfit=old

func portrait_pane(style: String, caption: String) -> void:
	var d := minf(extra_pane.size.x*0.72,extra_pane.size.y*0.63)
	var center := extra_pane.get_center()-Vector2(0,39)
	if style==Bandana.RACING:
		preview_dog(style,center,d,caption)
		return
	var previous := outfit
	outfit=style
	perched(center,d)
	outfit=previous
	note_sign(caption,center+Vector2(0,d*0.49+52),extra_pane.size.x-36,33)

## Crisp 32x32 illustrated bandana cloth sprite for medallions, rewards, and grid swatches.
static func _bandana_texture(style: String) -> Texture2D:
	if _bandana_badges.has(style):
		return _bandana_badges[style]
	var img := Image.create_empty(32, 32, false, Image.FORMAT_RGBA8)
	var colors: Array = Bandana.FABRIC.get(style, [Color("2597b1"), Color("1d6688"), Color("69d4e0")])
	var pattern: Array = Bandana.PRINTS.get(style, ["  RRR  ","  WWW  ","  K K  ","   C   ","  RRR  "," WWKWW ","  WWW  "])
	# Smooth folded bandana triangle with tied knots at top corners.
	for row in 21:
		var y := 6 + row
		var half := 13.0 - maxf(0.0, float(row - 4) * 0.78)
		var x0 := clampi(roundi(16.0 - half), 1, 30)
		var x1 := clampi(roundi(16.0 + half), 1, 30)
		for x in range(x0 - 1, x1 + 2):
			if x >= 0 and x < 32:
				if x == x0 - 1 or x == x1 + 1 or row == 0 or row == 20 or half < 1.2:
					img.set_pixel(x, y, INK)
				else:
					var shade: Color = colors[2] if row < 3 else (colors[1] if row > 14 or x > x1 - 2 else colors[0])
					img.set_pixel(x, y, shade)
	# Subtle stitched top fold highlight.
	for x in range(5, 27, 3):
		img.set_pixel(x, 8, colors[2].lightened(0.25))
	# Crisp 2x2-scaled centered embroidered motif.
	var ox := 9
	var oy := 10
	for j: int in pattern.size():
		for i: int in pattern[j].length():
			var key: String = pattern[j][i]
			if Bandana.INK.has(key):
				var ink_c: Color = Bandana.INK[key]
				for dy: int in 2:
					for dx: int in 2:
						var px: int = ox + i * 2 + dx
						var py: int = oy + j * 2 + dy
						if px >= 2 and px < 30 and py >= 7 and py < 26 and img.get_pixel(px, py).a > 0.5:
							img.set_pixel(px, py, ink_c)
	var tex := PixelArt.pack(img)
	_bandana_badges[style] = tex
	return tex

func bandana_badge(center: Vector2, diameter: float, style: String) -> void:
	draw_texture_rect(_bandana_texture(style), centered(center.round(), Vector2.ONE * roundf(diameter)), false)

const GRID_FONT_SIZE := 13

func wardrobe_cell_layout(cell: Rect2, label: String) -> Dictionary:
	var icon := centered(Vector2(cell.end.x-13,cell.position.y+12).round(),Vector2.ONE*16)
	var width := cell.size.x-8
	var lines := PackedStringArray([label])
	if SANS_BOLD.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,GRID_FONT_SIZE).x>width:
		lines=label.split(" ",false,1)
	# Reserve two full rows under every swatch so long names never share
	# space with the status mark, even on a short landscape screen.
	var line_height := ceilf(SANS_BOLD.get_height(GRID_FONT_SIZE))
	var center := Vector2(cell.get_center().x,cell.end.y-4-line_height)
	var labels: Array[Rect2]=[]
	for i in lines.size():
		var offset := (i-(lines.size()-1)*.5)*line_height
		labels.append(centered(center+Vector2(0,offset),Vector2(width,line_height)))
	var room := center.y-line_height-cell.position.y
	var d := floorf(minf(room-2,cell.size.x-28))
	var badge := centered(Vector2(center.x,cell.position.y+room*.5).round(),Vector2.ONE*d)
	if badge.intersects(icon.grow(2)):
		badge.position.x=icon.position.x-2-d
	return {"icon":icon,"badge":badge,"lines":lines,"labels":labels}

func scarf_patch(center: Vector2, style: String) -> void:
	bandana_badge(center, 66.0, style)

# Display the collectible itself until it is earned, at matching crisp pixel fidelity.
func locked_print(style: String, center: Vector2, diameter: float) -> void:
	var d := minf(diameter,244)
	var pos := center.round()
	var radius := d*.46
	draw_circle(pos+Vector2(0,6),radius+4,Color("1a14284d"))
	draw_circle(pos,radius+3,NIGHT)
	draw_circle(pos,radius,Color("cf8547"))
	draw_circle(pos,radius-5,PARCHMENT)
	for i in 40:
		var a := Vector2.from_angle(i*TAU/40)
		var b := Vector2.from_angle((i+.52)*TAU/40)
		draw_line(pos+a*(radius-12),pos+b*(radius-12),Color("bd865c"),2)
	bandana_badge(pos+Vector2(0,4), d * 0.62, style)
	var lock := pos+Vector2(.66,.66)*radius
	cut(centered(lock,Vector2(56,56)),NIGHT,11)
	cut(centered(lock,Vector2(50,50)),GOLD[2],9)
	cut(centered(lock-Vector2(0,2),Vector2(48,44)),GOLD[0],8)
	glyph("lock",lock-Vector2(0,2),2.4,PLUM)

func closet_view() -> void:
	var h := size.y
	var keys := Designs.BANDANAS.keys()
	var earned := race_unlocked()
	var race := wardrobe_index==keys.size() and earned
	var style: String = Bandana.RACING if race else keys[wardrobe_index]
	var unlocked := race or style in book.unlocked
	var wearing := style==current_outfit()
	var status := "Wearing" if wearing else ("Preview" if unlocked else "Locked")
	if race:
		var frame := view_rect()
		Places.backdrop(self,frame,"reforma",0.22,Rect2(),0.0 if spread() else frame.size.x*0.34)
	else:
		scenery(style)
	flecks(style=="snow")
	if wardrobe_grid:
		box(view_rect(),Color("15192e86"))
		square(41,45,"back",toggle_wardrobe_grid)
		if earned:
			title_sign("Bandanas",Vector2(201,45),212,38)
			labeled_button(Rect2(335,17,78,54),"Racing set","racing",preview_race_set,"racing",JADE if racing_set else CREAM)
		else:
			title_sign("All 16 bandanas",Vector2(236,45),304,40)
		var grid_rect := Rect2(14,96,404,h-114)
		paper_card(grid_rect)
		var cols := 4
		var rows := 4
		var cw := (grid_rect.size.x-24)/cols
		var ch := (grid_rect.size.y-24)/rows
		for i in keys.size():
			var k: String = keys[i]
			var cell := Rect2(grid_rect.position.x+12+(i%cols)*cw, grid_rect.position.y+12+floori(i/4.0)*ch, cw-6, ch-6)
			var is_sel := i==wardrobe_index
			var is_open := k in book.unlocked
			cut(cell.grow(1), GOLD[2] if is_sel else (EMERALD if is_open else Color("c9b08e")), 8)
			cut(cell, GOLD[0] if is_sel else (PARCHMENT if is_open else Color("ebe1cb")), 7)
			var layout := wardrobe_cell_layout(cell,Designs.BANDANAS[k])
			bandana_badge(layout.badge.get_center(),layout.badge.size.x,k)
			if not is_open:
				glyph("lock",layout.icon.get_center(),1.4,PLUM)
			elif k==current_outfit():
				glyph("check",layout.icon.get_center(),1.4,EMERALD)
			for row in layout.lines.size():
				var text_rect: Rect2=layout.labels[row]
				lettering(layout.lines[row],text_rect.get_center(),GRID_FONT_SIZE,text_rect.size.x,PLUM,0,SANS_BOLD)
			touch(cell, "grid_%d"%i, pick_wardrobe_style.bind(i))
		return
	var y := h-305
	var top := 11.0
	if spread():
		var gap := minf(57,(h-375)/3)
		top=(h-375-gap)/2
		y=top+95+gap
		if unlocked:
			portrait_pane(style,status)
		else:
			var d := minf(extra_pane.size.x*.74,extra_pane.size.y*.62)
			var center := extra_pane.get_center()-Vector2(0,34)
			locked_print(style,center,d)
			note_sign(status,center+Vector2(0,minf(d,244)*.5+43),225,32)
	else:
		var diameter := minf(y-188,351)
		if unlocked:
			preview_dog(style,Vector2(216,y-75-diameter*0.445),diameter,status if race else "")
		else:
			locked_print(style,Vector2(216,(top+110+y-66)*.5),diameter)
		if not race:
			note_sign(status,Vector2(216,y-36),225,32)
	square(41,top+45,"back",view_requested.emit.bind("title"))
	labeled_button(centered(Vector2(389,top+45),Vector2(54,52)),"Grid","grid_open",toggle_wardrobe_grid,"list",CREAM)
	var sign_top := top-roundf(13.0*(1.0-settle(0.19)))
	trail_sign(Rect2(75,sign_top,276,95))
	lettering("Wardrobe" if earned else "Bandanas",Vector2(213,sign_top+32),44,221)
	lettering("Reforma  •  México" if race else "%d / %d collected"%[book.unlocked.size(),Designs.BANDANAS.size()],Vector2(213,sign_top+68),27,225,YELLOW)
	paper_card(Rect2(20,y,392,276))
	square(67,y+45,"prev",change_style.bind(-1))
	square(365,y+45,"next",change_style.bind(1))
	lettering("Grand Prix" if race else Designs.BANDANAS[style],Vector2(216,y+40),42,229,PLUM)
	var choices := keys.size()+int(earned)
	for i in choices:
		var p := Vector2(216+(i-(choices-1)*0.5)*14,y+75)
		var picked := i==wardrobe_index
		draw_circle(p,7 if picked else 4.5,PLUM if picked else (EMERALD if i==keys.size() or keys[i] in book.unlocked else Color("ab704a")))
		if picked:
			draw_circle(p,4.5,YELLOW)
	var target := Rect2(49,y+129,334,56)
	if race:
		small("Helmet + checkered bandana",216,y+104,18,341)
		button(target,"Take off set" if wearing else "Wear racing set","race_toggle",toggle_race_set,JADE if wearing else GOLD,"" if wearing else "racing")
		button(Rect2(49,y+199,334,56),"Bandanas","bandanas",pick_wardrobe_style.bind(keys.find(book.outfit(false))),CREAM,"scarf",28)
		return
	if unlocked:
		var equipped := not racing_set and book.favorite==style
		var detail: String = "Wearing Grand Prix" if racing_set else "Wearing "+Designs.BANDANAS[book.outfit(false)]
		if wearing:
			detail="Your favorite" if equipped else "Matched to the location"
		small(detail,216,y+104,18,341)
		button(target,"Always worn" if equipped else "Always wear this","equip",wear.bind(style),JADE if equipped else GOLD,"check" if equipped else "scarf")
	else:
		var walk: int = Designs.MILESTONES.find_key(style)
		small("Complete walks 1–%d to unlock" % walk,216,y+104,18,341)
		var bar := Rect2(53,y+145,208,20)
		cut(bar,PLUM,5)
		cut(bar.grow(-2),Color("e5caa3"),4)
		var fill := bar.grow(-3)
		fill.size.x=roundf(fill.size.x*book.bandana_progress/walk)
		if fill.size.x>0:
			box(fill,EMERALD)
		lettering("%d / %d"%[book.bandana_progress,walk],Vector2(323,y+155),28,111,DEEP)
		button(Rect2(49,y+199,160,56),"View trail","unlock",travel.bind(route_index,false),GOLD,"map",26)
		var auto_locked := not racing_set and book.favorite=="auto"
		button(Rect2(223,y+199,160,56),"Match place","auto",wear.bind("auto"),JADE if auto_locked else CREAM,"check" if auto_locked else "",25)
		return
	var auto := not racing_set and book.favorite=="auto"
	if earned:
		button(Rect2(49,y+199,160,56),"Match place","auto",wear.bind("auto"),JADE if auto else CREAM,"check" if auto else "",25)
		button(Rect2(221,y+199,162,56),"Racing set","racing",preview_race_set,JADE if racing_set else CREAM,"check" if racing_set else "racing",25)
	else:
		button(Rect2(49,y+199,334,56),"Match the location","auto",wear.bind("auto"),JADE if auto else CREAM,"check" if auto else "",30)

func album() -> void:
	for i in Catalog.PLACES.size():
		if chapters[i].place==chapters[chapter].place:
			album_page=i
			break
	medals=false
	goto("album")

func album_turn(direction: int) -> void:
	album_page=posmod(album_page+direction,Catalog.PLACES.size())
	queue_redraw()

func memories() -> Array:
	var traveled := {}
	for index: int in complete:
		traveled[book.originals[index].place]=true
	var days := profile.get_section_keys("daily").size() if profile.has_section("daily") else 0
	return [
		["Hello, Turing",complete.size(),1,"Take your first walk"],
		["Fetch fanatic",int(profile.get_value("stats","balls",0)),25,"Fetch 25 balls"],
		["Treasure nose",int(profile.get_value("stats","dig",0)),10,"Dig up 10 bones"],
		["Shepherd at heart",int(profile.get_value("stats","pen",0)),10,"Guide 10 sheep home"],
		["World traveler",traveled.size(),Catalog.PLACES.size(),"Visit every location"],
		["Walking buddies",days,7,"Solve 7 Daily Walks"],
		["Best in show",book.unlocked.size(),Designs.BANDANAS.size(),"Collect all the bandanas"],
		["Long way home",complete.size(),book.levels.size(),"Walk the whole trail"]
	]

func switch_album() -> void:
	medals=not medals
	queue_redraw()

func next_bandana() -> String:
	for number: int in Designs.MILESTONES:
		var style: String = Designs.MILESTONES[number]
		if style not in book.unlocked:
			return "%s bandana · Walks 1–%d" % [Designs.BANDANAS[style],number]
	return "All bandanas collected!"

func portrait_index() -> int:
	# Keep the saved print ID so its portrait returns when earned.
	if profile.has_section_key("player","portrait"):
		return maxi(0,book.unlocked.find(profile.get_value("player","portrait")))
	var index := int(profile.get_value("player","avatar",0))
	return index if index>=0 and index<book.unlocked.size() else 0

func album_header() -> void:
	square(41,45,"back",view_requested.emit.bind("title"))
	title_sign("Journal",Vector2(162,45),171,40)
	var avatar := portrait_index()
	var card := Rect2(258,16,161,58)
	# Keep Profile in quiet Cream so it never competes with primary gold CTAs.
	plaque(card,CREAM)
	preview_dog(book.unlocked[avatar],Vector2(287,45),48)
	var name_text := author()
	lettering("Profile",Vector2(361,45 if name_text.is_empty() else 34),28,95,DEEP)
	if not name_text.is_empty():
		small(name_text.left(8)+("…" if name_text.length()>8 else ""),361,56,15,96,PLUM)
	touch(card,"heart",edit_name)

func keepsakes_list(r: Rect2, progress: Array, first: int, count: int) -> void:
	paper_card(r)
	var step := (r.size.y-22)/count
	for i in count:
		var badge: Array = progress[i+first]
		var earned: bool = badge[1]>=badge[2]
		var anchor := r.position + Vector2(0,10+(i+0.5)*step)
		var coin := anchor+Vector2(36,0)
		draw_circle(coin,17,NIGHT)
		draw_circle(coin,14,YELLOW if earned else Color("d6ab78"))
		if earned:
			paw(coin,18,PLUM)
		else:
			glyph("lock",coin,1.25,PLUM)
		var text_x := anchor.x + 62.0
		var text_w := r.size.x - 150.0
		left_text(badge[0],text_x,anchor.y-12,26,text_w,DEEP,TITLE)
		left_text(badge[3],text_x,anchor.y+7,14,text_w,PLUM,SANS)
		# Mini progress bar per keepsake row for immediate visual scanning.
		if step >= 46:
			var bar := Rect2(text_x, anchor.y+19, text_w, 4)
			cut(bar, Color("dac096"), 2)
			var fill := bar
			fill.size.x *= clampf(float(badge[1]) / maxf(1.0, float(badge[2])), 0.0, 1.0)
			if fill.size.x > 0:
				cut(fill, EMERALD if earned else GOLD[2], 2)
		lettering("%d/%d"%[mini(badge[1],badge[2]),badge[2]],anchor+Vector2(r.size.x-48,0),24,78,EMERALD if earned else Color("115d54"))
		if i+1<count and step>43:
			box(Rect2(anchor+Vector2(20,step*0.5),Vector2(r.size.x-40,1)),Color("e2c99e"))

func record_memory(place: String, walk_number: int, style: String) -> void:
	# Store the actual first visit. Replays and later bandana changes
	# shouldn't rewrite it, and older saves have no visit order to infer.
	if not profile.has_section_key("memories",place):
		var stamp := int(Time.get_unix_time_from_system())
		# Keep the bonus outfit local. A cloud memory from another device
		# must still have a valid standard bandana and its own visit time.
		if style==Bandana.RACING:
			profile.set_value("family","photo_"+place,stamp)
			style=book.outfit_for(place)
		profile.set_value("memories",place,{"walk":walk_number,"style":style})
		profile.set_value("memory_times",place,stamp)

func memory_outfit(place: String, fallback: String) -> String:
	if profile.get_value("family","photo_"+place,-1)==profile.get_value("memory_times",place,0):
		return Bandana.RACING
	var memory: Dictionary=profile.get_value("memories",place,{})
	return memory.get("style",fallback)

func memory_caption(place: String, center: Vector2, width: float, collected := true) -> void:
	var caption: String = CAPTIONS[place] if collected else "Finish a walk here to add a memory."
	if SANS.get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,17).x<=width:
		small(caption,center.x,center.y,17,width)
		return
	# Balance the two lines so the last word doesn't sit on a line alone.
	var middle := floori(caption.length()*0.5)
	var split := caption.find(" ",middle)
	var before := caption.rfind(" ",middle)
	if middle-before<split-middle:
		split=before
	small(caption.left(split),center.x,center.y-11,17,width)
	small(caption.substr(split+1),center.x,center.y+11,17,width)

func album_photo(photo: Rect2, place: String, collected: bool) -> void:
	box(photo.grow(9),Color("bd8153"))
	box(photo.grow(7),WHITE)
	Places.backdrop(self,photo,place,0.18)
	if collected:
		var memory: Dictionary = profile.get_value("memories",place,{})
		var style := memory_outfit(place,outfit)
		preview_dog(style,photo.get_center()+Vector2(0,photo.size.y*0.18),minf(photo.size.x*0.55,photo.size.y*0.56))
		if memory.has("walk"):
			var tag := Rect2(photo.position+Vector2(11,19),Vector2(124,35))
			cut(tag,DEEP)
			lettering("Walk %d"%memory.walk,tag.get_center(),27,113,WHITE)
	else:
		box(photo,Color("2e243876"))
		glyph("lock",photo.get_center(),4,WHITE)
	for side in [-1,1]:
		var tape := photo.position+Vector2(photo.size.x*0.5+side*(photo.size.x*0.5-29),-4)
		draw_set_transform(tape,side*0.19)
		box(Rect2(-32,-10,64,20),Color("efbb56cf"))
		draw_set_transform(Vector2.ZERO)

func album_view() -> void:
	var h := size.y
	var place: String = chapters[album_page].place
	var total := 0
	var done := 0
	var destination := -1
	for id in chapters.size():
		var c := chapters[id]
		if c.place==place:
			var count: int = c.last-c.start+1
			total+=count
			done+=c.count
			var available := playable_in(c)
			if destination<0 or available==route_index:
				destination=available
	scenery(place)
	box(view_rect(),Color("2019366d"))
	album_header()
	var r := Rect2(20,98,392,h-201)
	if medals:
		var progress := memories()
		if compact():
			var first := centered(extra_pane.get_center()-Vector2(0,2.5),r.size.min(extra_pane.size-Vector2(28,175)))
			keepsakes_list(first,progress,0,4)
			keepsakes_list(r,progress,4,4)
			title_sign("Keepsakes",extra_pane.get_center()-Vector2(0,h*0.5-45),272,42)
			note_sign(next_bandana(),extra_pane.get_center()+Vector2(0,h*0.5-53),extra_pane.size.x-20,26)
		else:
			signboard(Rect2(20,90,392,77))
			lettering("Keepsakes",Vector2(216,114),33,305)
			small(next_bandana(),216,142,18,347,YELLOW)
			keepsakes_list(Rect2(20,178,392,h-281),progress,0,8)
	else:
		if compact():
			r=centered(r.get_center(),Vector2(392,minf(325,r.size.y)))
			album_photo(extra_pane.grow(-34),place,done>0)
		paper_card(r)
		var short := compact() and r.size.y<260
		lettering(Places.name_of(place),Vector2(200,r.position.y+(30 if short else 36)),38,296,DEEP)
		small("%d/%d"%[album_page+1,Catalog.PLACES.size()],372,r.position.y+(30 if short else 36),14,66,MUTED)
		if not compact():
			album_photo(Rect2(48,r.position.y+78,336,r.size.y-284),place,done>0)
		var bottom := r.end.y
		var cy := bottom-162 if not compact() else r.position.y+r.size.y*0.345
		memory_caption(place,Vector2(216,cy),353,done>0)
		lettering("All visits · %d / %d walks"%[done,total],Vector2(216,bottom-(98 if short else 113)),28,333,EMERALD)
		var nav := bottom-(47 if short else 56)
		square(69,nav,"prev",album_turn.bind(-1))
		if destination>=0:
			button(Rect2(107,nav-28,218,56),"View walk %d"%(destination+1),"visit",travel.bind(destination),GOLD,"map",30)
		else:
			glyph("lock",Vector2(129,nav),1.6,PLUM)
			lettering("Opens at walk %d"%(chapters[album_page].start+1),Vector2(230,nav),26,169,PLUM)
		square(363,nav,"next",album_turn.bind(1))
	if medals and connected != null and connected.has_method("has_platform_games") and bool(connected.call("has_platform_games")):
		button(Rect2(20,h-82,188,57),"Scrapbook","switch",switch_album,JADE,"book",28)
		button(Rect2(224,h-82,188,57),str(connected.call("platform_games_name")),"play_games",func() -> void: connected.call("show_platform_achievements"),GOLD,"heart",28)
	elif not medals:
		button(Rect2(20,h-82,188,57),"Stories","stories",view_requested.emit.bind("stories"),GOLD,"book",30)
		button(Rect2(224,h-82,188,57),"Keepsakes","switch",switch_album,JADE,"heart",28)
	else:
		button(Rect2(61,h-82,310,57),"Scrapbook","switch",switch_album,JADE,"book",32)

func author() -> String:
	return str(profile.get_value("player","name",""))

func edit_name() -> void:
	goto("profile")
	selected_avatar=portrait_index()
	if name_box==null:
		name_box=LineEdit.new()
		name_box.max_length=18
		name_box.alignment=HORIZONTAL_ALIGNMENT_CENTER
		name_box.add_theme_font_override("font",SANS_BOLD)
		name_box.add_theme_color_override("font_color",PLUM)
		name_box.add_theme_color_override("font_placeholder_color",Color("765146"))
		name_box.add_theme_color_override("caret_color",DEEP)
		name_box.add_theme_color_override("selection_color",DEEP)
		name_box.add_theme_color_override("font_selected_color",WHITE)
		for mode in ["normal","focus"]:
			name_box.add_theme_stylebox_override(mode,StyleBoxEmpty.new())
		name_box.placeholder_text="Your trail name"
		add_child(name_box)
		name_box.text_submitted.connect(func(_new: String) -> void: save_name())
		name_box.text_changed.connect(fit_name)
		name_box.focus_entered.connect(queue_redraw)
		name_box.focus_exited.connect(queue_redraw)
	name_box.text=author()
	fit_name(name_box.text)
	name_box.show()

func fit_name(value: String) -> void:
	var points := 22
	while points>14 and SANS_BOLD.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,points).x>318:
		points-=1
	name_box.add_theme_font_size_override("font_size",points)

func close_profile() -> void:
	name_box.release_focus()
	name_box.hide()
	goto("album")

func save_name() -> void:
	profile.set_value("player","name",name_box.text.strip_edges())
	profile.set_value("player","avatar",selected_avatar)
	profile.set_value("player","portrait",book.unlocked[selected_avatar])
	profile.set_value("player","updated_at",int(Time.get_unix_time_from_system()))
	save_profile()
	if connected != null and connected.has_method("mark_dirty"):
		connected.call("mark_dirty")
	close_profile()

func change_avatar(step: int) -> void:
	selected_avatar=posmod(selected_avatar+step,book.unlocked.size())
	queue_redraw()

func name_field(center: Vector2) -> void:
	var field := centered(center,Vector2(348,58))
	cut(field,EMERALD if name_box.has_focus() else PLUM)
	cut(field.grow(-3),WHITE)
	name_box.position=field.position+Vector2(10,3)
	name_box.size=field.size-Vector2(20,6)

func keyboard_open() -> bool:
	return name_box.has_focus() and DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD)

func profile_view() -> void:
	scenery("kirkland")
	var style := book.unlocked[selected_avatar]
	# Leave the lower half free for the keyboard. In tabletop mode move
	# the field and both actions above the fold while the name has focus.
	if keyboard_open():
		var target := extra_pane if spread() and extra_pane.end.y<=0 else Rect2(Vector2.ZERO,size)
		var anchor := Vector2(target.get_center().x,target.position.y+8)
		plaque(Rect2(anchor-Vector2(195,0),Vector2(390,154)),CREAM)
		name_field(anchor+Vector2(0,39))
		button(Rect2(anchor+Vector2(-174,79),Vector2(157,56)),"Cancel","back",close_profile,CREAM)
		button(Rect2(anchor+Vector2(-2,79),Vector2(176,56)),"Save","save",save_name,GOLD,"check")
		return
	var h := minf(size.y-32,434 if spread() else 602)
	var top := (size.y-h)*0.5
	plaque(Rect2(20,top,392,h),CREAM)
	square(69,top+50,"back",close_profile)
	lettering("My trail card",Vector2(230,top+50),42,267,PLUM)
	name_field(Vector2(216,top+124))
	var mid := top+(h-158)*0.5+93
	if spread():
		portrait_pane(style,"My portrait")
		lettering(Designs.BANDANAS[style],Vector2(216,mid),35,212,PLUM)
	else:
		preview_dog(style,Vector2(216,mid-32),200)
		lettering(Designs.BANDANAS[style],Vector2(216,mid+92),32,280,PLUM)
	if book.unlocked.size()>1:
		square(76,mid,"prev",change_avatar.bind(-1))
		square(356,mid,"next",change_avatar.bind(1))
	var hint := "Finish walks 1–10 for a new portrait." if book.unlocked.size()==1 else "Portrait %d of %d"%[selected_avatar+1,book.unlocked.size()]
	if connected != null and connected.has_method("status_summary"):
		hint = "%s  ·  %s" % [hint, str(connected.call("status_summary"))]
	small(hint,216,top+h-123,17,337)
	button(Rect2(57,top+h-91,318,60),"Save","save",save_name,GOLD,"check")
