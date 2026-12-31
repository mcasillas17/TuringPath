extends SceneTree
const Catalog := preload("res://core/catalog.gd")
var failures := 0

func check(ok: bool, why: String) -> void:
	if not ok:
		printerr("FAIL ",why)
		failures+=1

func _initialize() -> void:
	if not ResourceLoader.exists("res://journey/landmarks.gd"):
		printerr("FAIL No map sections for the campaign")
		quit(1)
		return
	var maps: Script = load("res://journey/landmarks.gd")
	var chapters: Array[Dictionary] = []
	var levels := Catalog.campaign()
	for i in levels.size():
		var place: String = levels[i].place
		if chapters.is_empty() or chapters.back().place!=place:
			chapters.append({"place":place,"start":i,"last":i})
		chapters.back().last=i
	var seen := {}
	var count := 0
	for place: String in Catalog.PLACES:
		var data: Array = maps.sections(chapters,place)
		var names := []
		for entry: Dictionary in data:
			count+=1
			names.append(entry.name)
			check(entry.last>=entry.start and entry.last-entry.start<12,"Stamp capacity "+entry.name)
			check(Rect2(0,0,1,1).has_point(entry.at),"Invalid anchor "+entry.name)
			for i in range(entry.start,entry.last+1):
				check(i not in seen and levels[i].place==place and i>=chapters[entry.chapter].start and i<=chapters[entry.chapter].last,"Walk %d"%(i+1))
				seen[i]=true
		if place=="park":
			check(names==["Fetch Field","Ring Meadow","Agility","Riverside","Digging Grounds","Forest Trails","Dog Beach"],"Park itinerary")
			check([data[0].start,data[1].start,data[2].start,data[2].last,data[3].start,data[5].start]==[10,20,29,39,220,540],"Park boundaries")
	check(chapters.size()==48 and seen.size()==840 and Catalog.PLACES.size()==16,"Complete campaign")
	print("%d walks, %d landmarks, %d failures"%[seen.size(),count,failures])
	quit(int(failures>0))
