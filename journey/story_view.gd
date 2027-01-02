extends "res://journey/stories.gd"

## The family sheets load lazily. Landmark scenes share the walk atlas cache.
const SCENES := {"market":0,"suitcase":1,"canal":2}
const PORTRAITS := {"grill":0,"camera":2,"welcome":3,"photo":3}
var story_sheet: Texture2D

func story_picture(rect: Rect2, page: Dictionary) -> void:
	var scene: String=page.art
	var t := minf(age,4.0) if ambient_motion else 4.0
	var d := rect.size.y
	cut(rect.grow(5),PLUM,4)
	box(rect.grow(3),WHITE)
	if scene in SCENES or scene in PORTRAITS:
		var sheet := "portraits" if scene in PORTRAITS else "stories"
		var path := "res://art/worlds/family-%s.png"%sheet
		if story_sheet==null or story_sheet.resource_path!=path:
			story_sheet=load(path)
		var quadrant: int=PORTRAITS.get(scene,SCENES.get(scene,0))
		var span := story_sheet.get_size()*0.5
		var origin := span*Vector2(quadrant%2,quadrant>>1)
		var available := span-Vector2(12,12)
		var crop := rect.size/maxf(rect.size.x/available.x,rect.size.y/available.y)
		draw_texture_rect_region(story_sheet,rect,Rect2(origin+(span-crop)*0.5,crop))
	else:
		var key: String=scene if scene in Places.CITY else page.get("scenery",page.place)
		Places.backdrop(self,rect,key,0.0 if key in Places.CITY else 0.18)
	# A few loose petals fall past the edges of the courtyard photograph.
	if scene in ["welcome","photo"] or page.place=="san_angel":
		for i in 5:
			var u := clampf((t-0.25*i)/2.9,0,1)
			if u>0 and u<1:
				var pos := rect.position+rect.size*Vector2((0.12 if i%2 else 0.86)+0.06*sin(u*7+i),0.04+0.90*u)
				box(centered(pos.round(),Vector2(4,3)),Color("f170ac"))
				box(centered(pos.round()+Vector2(2,-2),Vector2(3,2)),Color("ffcfda"))
	var x := 0.25 if page.has("rules") else 0.5
	if scene=="grill":
		x=0.59
	if scene in ["camera","suitcase","canal"]:
		x=0.82
	if scene=="palace_photo":
		x=0.61
	if scene in ["race","market"]:
		x=0.15
	var scale_dog := 0.73 if scene=="" else (0.34 if scene in ["welcome","photo"] else 0.45)
	var dog := rect.position+rect.size*Vector2(x,0.976-scale_dog*0.445)
	var pose := 0
	if t<1.1:
		pose=WAG_SWEEP[mini(int(t*12),WAG_SWEEP.size()-1)]
	elif t<2.5 or scene=="photo":
		pose=3
	elif t<2.75:
		pose=1
	var original := outfit
	outfit=book.outfit_for(page.place)
	shadow(dog+Vector2.DOWN*d*scale_dog*0.445,d*scale_dog*0.36)
	sitting(dog,d*scale_dog,pose)
	outfit=original
	if scene=="suitcase":
		var u := smoothstep(0.5,1.62,t)
		var p := rect.position+rect.size*Vector2(0.69-0.50*u,0.74+0.04*u-1.3*u*(1-u))
		mounted(FetchArt.ball(0,0),p,d*0.11)
	elif scene=="canal":
		var u := smoothstep(0.24,3.75,t)
		var duck := rect.position+rect.size*Vector2(0.17+u*0.49,0.716+sin(u*TAU*2)*0.012)
		for i in 2:
			box(centered(duck+Vector2(-d*0.06,d*0.047+5*i),Vector2(25-i*10,2)),WHITE)
		mounted(ErrandArt.icon("duck"),duck,d*0.19)
	elif scene=="grill" and music_enabled and ambient_motion:
		for i in 3:
			var u := (t-i*0.78-0.25)/1.65
			if u>0 and u<1:
				var p := (rect.position+rect.size*Vector2(0.83+0.04*sin(5*u),0.62-0.42*u)).round()
				var ink := Color("ffe395")
				ink.a=sin(PI*u)
				box(Rect2(p,Vector2(3,12)),ink)
				box(Rect2(p,Vector2(7,3)),ink)
				box(Rect2(p+Vector2(-4,10),Vector2(7,5)),ink)
	elif scene=="palace_photo" and ambient_motion and t>0.72 and t<1.12:
		glint(rect.position+rect.size*Vector2(0.455,0.425),d*0.050*sin((t-0.72)*PI/0.4),WHITE)
	elif scene=="photo" and ambient_motion and t<1.25:
		var u := smoothstep(0.20,1.25,t)
		var ball := rect.position+rect.size*Vector2(0.16+u*0.35,0.88+u*0.16-u*(1-u)*0.86)
		mounted(FetchArt.ball(0,0),ball,d*0.10)
	elif scene=="photo" and ambient_motion and t>1.25 and t<1.61:
		box(rect,Color(1,0.98,0.83,0.55*(1.0-smoothstep(1.25,1.61,t))))
	elif scene=="" and page.has("rules"):
		demonstration(page,rect.position+rect.size*Vector2(0.72,0.53),d*0.62,t)
	if scene=="" and t>0.4 and (not page.id.is_empty() or page.icon=="ball"):
		var center := dog+Vector2(d*0.29,-d*0.37)
		var r := d*0.132*smoothstep(0.4,0.68,t)
		for i in 2:
			draw_circle(dog+Vector2(0.19+i*0.04,-0.20-i*0.036)*d,2.0+i,WHITE)
		draw_circle(center,r+2,PLUM)
		draw_circle(center,r,WHITE)
		if page.place in ["home","park","kirkland"]:
			mounted(FetchArt.ball(0,0),center-Vector2.DOWN*absf(sin(PI*smoothstep(0.72,1.24,t)))*r*0.23,r*1.35)
		elif page.place in ["orchard","ajusco","marquesa"]:
			mounted(FieldArt.icon("sheep"),center,r*1.5)
		else:
			glyph("heart",center,r*0.12,ROSE[0])
	# A strip of paper tape over the photo border.
	var tape := Rect2(rect.get_center().x-39,rect.position.y-11,78,17)
	box(tape,Color("f9d695e8"))
	for i in 6:
		box(Rect2(tape.position+Vector2(7+i*12,3),Vector2(4,11)),Color("dfaa7280"))

func demonstration(page: Dictionary, center: Vector2, d: float, t: float) -> void:
	var icon: String=page.icon
	var pad := centered(center,Vector2.ONE*d*1.24)
	cut(pad.grow(3),PLUM)
	cut(pad,PARCHMENT)
	if "blocked" in page.rules:
		var prop := "block" if page.place in GardenArt.POTTED else "bush"
		mounted(GardenArt.sprite(prop,GardenArt.style_for(page.place,0),0),center,d)
	elif icon=="jump":
		jump_diagram(center,d*1.06,clampf((t-0.35)/1.15,0.0,1.0))
	elif icon=="pen":
		var u := smoothstep(0.6,1.4,t)
		lesson_icon("pen",center+Vector2(0.20*d,0),d*0.76)
		lesson_icon("sheep",center+Vector2((-0.32+u*0.52)*d,0),d*0.58)
	elif icon=="ice1":
		for i in 3:
			var pos := center+Vector2((i-1)*d*0.4,-d*0.10)
			lesson_icon("ice%d"%(3-i),pos,d*0.42)
			lettering(str(3-i),pos+Vector2(0,d*0.37),28,d*0.36,DEEP)
	elif icon=="ball" and finish_kind()=="basket":
		var u := smoothstep(0.55,1.65,t)
		var basket := centered(center+Vector2(0,d*0.11),Vector2.ONE*d*0.91)
		FetchArt.draw_basket(self,basket,int(u>=1.0),1,int(t*10))
		if u<1.0:
			mounted(FetchArt.ball(0,0),center+Vector2(-0.46+u*0.46,-0.04-1.2*u*(1-u))*d,d*0.24)
	elif icon in Items.TRAFFIC:
		lesson_icon(icon,center+Vector2(-0.2*d,0),d*0.68)
		var mark := centered(center+Vector2(0.34*d,-0.15*d if icon=="scooter" else 0.0),Vector2.ONE*d*0.38)
		box(mark,Color("ffd980"))
		for i in 3:
			var start := mark.position+Vector2(mark.size.x*(0.1+i*0.22),mark.size.y*0.84)
			draw_line(start,start+mark.size*Vector2(0.32,-0.68),CARAMEL,3)
	else:
		lesson_icon(icon,center,d*0.93)

func wrap_story(text: String, pts: int, width: float) -> PackedStringArray:
	var lines: PackedStringArray=[]
	var line := ""
	for word in text.split(" ",false):
		var next := word if line.is_empty() else line+" "+word
		if not line.is_empty() and SANS_BOLD.get_string_size(next,HORIZONTAL_ALIGNMENT_LEFT,-1,pts).x>width:
			lines.append(line)
			line=word
		else:
			line=next
	if not line.is_empty():
		lines.append(line)
	return lines

func story_view() -> void:
	var win := screen=="family_win"
	var last := win and family_index==Family.PAGES.size()-1
	var page: Dictionary
	if win:
		var row: Array=Family.PAGES[family_index]
		page={"id":"","title":"La foto familiar" if last else row[0],"art":"photo" if last else row[10],
			"text":PHOTO_LINE if last else Family.AFTER[family_index],"place":"coyoacan","scenery":"coyoacan" if last else walk_backdrop}
	else:
		page=story_pages[story_step]
	var lesson := page.has("rules")
	var pts := 19
	var lines := wrap_story(page.text,pts,346)
	var step := pts+5
	var body_h := 153.0+step*lines.size()
	var hero_h := 0 if spread() else 207
	body_h=minf(body_h,size.y-hero_h-18)
	var top := roundf((size.y-body_h-hero_h)*0.5)
	if ambient_motion:
		top+=roundf(minf(32.0,top-7.0)*pow(1.0-minf(1,age/0.32),3))
	scenery(page.get("scenery",page.place))
	box(view_rect(),Color("16152c99"))
	paper_card(Rect2(17,top,398,body_h+hero_h),5)
	var pic := Rect2(36,top+19,360,198)
	if spread():
		var w := minf(extra_pane.size.x-46,(extra_pane.size.y-68)*1.81)
		pic=centered(extra_pane.get_center(),Vector2(w,w/1.81))
		paper_card(pic.grow(15))
	story_picture(pic,page)
	var y := top+hero_h+42
	lettering(page.title,Vector2(216,y),42,350,DEEP)
	y+=36
	for line in lines:
		small(line,216,y,pts,350,PLUM)
		y+=step
	var bottom := top+body_h+hero_h-77
	if win:
		button(Rect2(40,bottom,138,54),"Stories","stories",exit_walk,CREAM,"book",26)
		hits.back().description=page.title+". "+page.text
		if last:
			button(Rect2(190,bottom,201,54),"Back to journal","journal",close_photo,GOLD,"",27)
		else:
			button(Rect2(190,bottom,201,54),"Next walk","family_next",start_family.bind(family_index+1),GOLD,"next",30)
		return
	var more := story_step+1<story_pages.size()
	var label := "Next" if more else ("Got it" if lesson and page.icon!="jump" else "Let’s go!")
	if story_replay and not more:
		label="Done"
	var can_skip: bool = more or (story_replay and story_pages.size()>1) or page.id=="departure"
	if can_skip:
		button(Rect2(39,bottom,151,54),"Skip tips" if lesson else "Skip story","story_skip",turn_story.bind(true),CREAM,"",26)
		hits.back().description="Skip these tips for this attempt" if lesson else "Skip this story"
	button(Rect2(203 if can_skip else 42,bottom,188 if can_skip else 348,54),label,"story_next",turn_story,GOLD,"next" if more else "check",31)

	if lesson:
		hits.back().description=page.title+". "+page.text+" "+finish_text()+". "+move_count(limit-board.run.turns)+" left."
	else:
		hits.back().description=page.title+". "+page.text

func close_photo() -> void:
	family_index=-1
	album()

func stories_view() -> void:
	scenery("coyoacan")
	box(view_rect(),Color("32203288"))
	var solved := family_next()
	var done := solved==Family.PAGES.size()
	var height := 386 if spread() else 605
	var top := roundf((size.y-height)*0.5)
	paper_card(Rect2(16,top,400,height))
	square(55,top+40,"back",goto.bind("album"))
	lettering("Family walks",Vector2(240,top+40),40,289,DEEP)
	var pic := Rect2(36,top+86,360,198)
	if spread():
		var w := minf(extra_pane.size.x-46,(extra_pane.size.y-68)*1.81)
		pic=centered(extra_pane.get_center(),Vector2(w,w/1.81))
		paper_card(pic.grow(15))
	story_picture(pic,{"id":"","place":"coyoacan","art":"welcome" if done else "market"})
	var y := top+height-280
	small("Ciudad de México   •   %d of 10"%solved,216,y,18,340,CARAMEL)
	for i in Family.PAGES.size():
		var r := Rect2(44+(i%5)*70,y+24+(i/5)*62,62,52)
		if i<=solved:
			button(r,str(i+1),"family_%d"%i,start_family.bind(i),JADE if i<solved else GOLD,"",32)
			hits.back().description=Family.PAGES[i][0]
		else:
			plaque(r,SLATE)
			glyph("lock",r.get_center(),1.7,PLUM)
	if done:
		button(Rect2(42,y+154,348,52),"La foto familiar","family_photo",family_photo,GOLD,"heart",30)
	else:
		button(Rect2(42,y+154,348,52),"Play  •  "+Family.PAGES[solved][0],"family_play",start_family.bind(solved),GOLD,"play",28)
	if profile.has_section("stories"):
		button(Rect2(42,y+216,348,48),"Travel stories","travel_stories",replay_stories,CREAM,"book",27)
	else:
		small("Start a campaign walk to collect stories.",216,y+242,16,350,MUTED)
