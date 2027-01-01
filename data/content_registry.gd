@tool
class_name ContentRegistry
extends Resource

const Catalog := preload("res://core/catalog.gd")
const Designs := preload("res://core/designs.gd")
const Places := preload("res://game/places.gd")
const Board := preload("res://game/board.gd")
const Bandana := preload("res://game/bandana.gd")
const Landmarks := preload("res://journey/landmarks.gd")
const Atmosphere := preload("res://journey/atmosphere.gd")
const Journal := preload("res://journey/journal.gd")
const Guide := preload("res://journey/guide.gd")
const World := preload("res://journey/world.gd")
const Subworlds := preload("res://journey/subworlds.gd")

const BANDANA_TINTS := {
	"home":Color("ffdfd5"),"park":Color("d3e6ff"),"snow":Color("cef1ea"),
	"redmond":Color("ceead8"),"kirkland":Color("c2e7ff"),"seattle":Color("e4dafa"),
	"alki":Color("c5efef"),"orchard":Color("ffe5a9"),"xochimilco":Color("e3ecff"),
	"san_angel":Color("ffcfde"),"museo":Color("c8e6d8"),"ajusco":Color("dadaff"),
	"coyoacan":Color("ffd3e5"),"marquesa":Color("ffe3bd"),
	"bainbridge":Color("cee4f6"),"orcas":Color("c7f5f2")
}

@export var places: Array[PlaceData] = []
@export var bandanas: Array[BandanaData] = []
@export var landmarks: Array[LandmarkData] = []
@export var lessons: Array[LessonData] = []
@export var areas: Array[AreaMapData] = []

var _places_by_id: Dictionary[String, PlaceData] = {}
var _bandanas_by_id: Dictionary[String, BandanaData] = {}
var _lessons_by_key: Dictionary[String, LessonData] = {}
var _indexed := false

func _ensure_index() -> void:
	if _indexed and _places_by_id.size() == places.size() and _bandanas_by_id.size() == bandanas.size() and _lessons_by_key.size() == lessons.size():
		return
	_places_by_id.clear()
	_bandanas_by_id.clear()
	_lessons_by_key.clear()
	for p: PlaceData in places:
		if p != null and not p.id.is_empty():
			_places_by_id[p.id] = p
	for b: BandanaData in bandanas:
		if b != null and not b.id.is_empty():
			_bandanas_by_id[b.id] = b
	for l: LessonData in lessons:
		if l != null and not l.key.is_empty():
			_lessons_by_key[l.key] = l
	_indexed = true

func place(id: String) -> PlaceData:
	_ensure_index()
	return _places_by_id.get(id)

func bandana(id: String) -> BandanaData:
	_ensure_index()
	return _bandanas_by_id.get(id)

func lesson(key: String) -> LessonData:
	_ensure_index()
	return _lessons_by_key.get(key)

func area(index: int) -> AreaMapData:
	if index < 0 or index >= areas.size():
		return null
	return areas[index]

func area_for_slot(slot: int) -> AreaMapData:
	for a: AreaMapData in areas:
		if slot >= a.start_slot and slot < a.end_slot:
			return a
	return areas[-1] if not areas.is_empty() else null

func validate() -> PackedStringArray:
	var errors := PackedStringArray()
	_ensure_index()
	if places.size() != Catalog.PLACES.size():
		errors.append("Expected %d places, got %d" % [Catalog.PLACES.size(), places.size()])
	if bandanas.size() != Designs.BANDANAS.size():
		errors.append("Expected %d bandanas, got %d" % [Designs.BANDANAS.size(), bandanas.size()])
	if areas.size() != Subworlds.FILES.size():
		errors.append("Expected %d subworld areas, got %d" % [Subworlds.FILES.size(), areas.size()])
	if lessons.size() != Guide.LESSONS.size():
		errors.append("Expected %d guide lessons, got %d" % [Guide.LESSONS.size(), lessons.size()])
	for place_id: String in Catalog.PLACES:
		var p := place(place_id)
		if p == null:
			errors.append("Missing PlaceData for " + place_id)
			continue
		if p.display_name.is_empty():
			errors.append("Empty display_name for " + place_id)
		if p.surface_palette.size() != 4:
			errors.append("Expected 4 surface palette colors for " + place_id)
		if p.journal_caption.is_empty():
			errors.append("Missing journal_caption for " + place_id)
		if p.bandana == null:
			errors.append("Missing BandanaData reference on PlaceData " + place_id)
		if p.landmark_names.size() < 5:
			errors.append("Too few landmark names for " + place_id)
		if p.overview_pin == Vector2.ZERO:
			errors.append("Missing overview_pin for " + place_id)
		if p.area_pin == Vector2.ZERO:
			errors.append("Missing area_pin for " + place_id)
		if not ResourceLoader.exists("res://art/worlds/" + p.world_sheet_file + ".png"):
			errors.append("Missing world sheet texture for " + place_id)
	for style_id: String in Designs.BANDANAS:
		var b := bandana(style_id)
		if b == null:
			errors.append("Missing BandanaData for " + style_id)
			continue
		if b.display_name.is_empty():
			errors.append("Empty bandana display_name for " + style_id)
		if style_id != "snow" and (b.fabric_colors.size() != 3 or b.motif_pattern.is_empty()):
			errors.append("Incomplete fabric/motif data for bandana " + style_id)
	var total_landmarks := 0
	for p: PlaceData in places:
		total_landmarks += p.landmark_names.size()
	if landmarks.size() != total_landmarks or total_landmarks != 87:
		errors.append("Expected 87 landmarks, got %d (data=%d)" % [total_landmarks, landmarks.size()])
	for a: AreaMapData in areas:
		if not ResourceLoader.exists(a.texture_path()):
			errors.append("Missing area texture " + a.texture_path())
		if a.glints.is_empty():
			errors.append("Missing glints on area " + a.id)
		if a.road_curves.is_empty():
			errors.append("Missing road Curve2D entries on area " + a.id)
		for key: String in a.road_curves:
			var curve: Curve2D = a.road_curves[key]
			if curve == null or curve.point_count < 2:
				errors.append("Invalid Curve2D for road " + key)
	return errors

static func build_default() -> ContentRegistry:
	var reg := ContentRegistry.new()
	var bandana_map: Dictionary[String, BandanaData] = {}
	for style_id: String in Designs.BANDANAS:
		var b := BandanaData.new()
		b.id = style_id
		b.display_name = Designs.BANDANAS[style_id]
		var milestone: Variant = Designs.MILESTONES.find_key(style_id)
		b.milestone_walk = int(milestone) if milestone != null else 0
		b.tint = BANDANA_TINTS.get(style_id, Color.WHITE)
		var fabric: Array = Bandana.FABRIC.get(style_id, [Color("2597b1"), Color("1d6688"), Color("69d4e0")])
		for c: Color in fabric:
			b.fabric_colors.append(c)
		var motif: Array = Bandana.PRINTS.get(style_id, [])
		for row: String in motif:
			b.motif_pattern.append(row)
		reg.bandanas.append(b)
		bandana_map[style_id] = b

	for place_id: String in Catalog.PLACES:
		var p := PlaceData.new()
		p.id = place_id
		p.display_name = Catalog.PLACES[place_id]
		p.is_mexico = place_id in Catalog.MEXICO
		p.region_label = "Estado de México" if place_id == "marquesa" else ("Mexico City" if p.is_mexico else "Washington")
		var palette: Array = Board.SURFACES.get(place_id, Board.SURFACES.park)
		for c: Color in palette:
			p.surface_palette.append(c)
		var order_idx := Places.ORDER.find(place_id)
		p.trail_sheet_index = (order_idx >> 2) if order_idx >= 0 else -1
		p.trail_panel_index = (order_idx % 4) if order_idx >= 0 else 0
		p.world_sheet_file = "park"
		p.world_sheet_half = 0
		for pair: Array in Landmarks.PAIRS:
			if place_id in pair:
				p.world_sheet_file = "-".join(pair)
				p.world_sheet_half = pair.find(place_id)
				break
		p.journal_caption = Journal.CAPTIONS.get(place_id, "")
		for pt: Array in Atmosphere.LIGHTS.get(place_id, []):
			p.atmosphere_lights.append(Vector2(pt[0], pt[1]))
		if Atmosphere.PETALS.has(place_id):
			p.has_petals = true
			p.petal_color = Color(Atmosphere.PETALS[place_id])
		var names: Array = Landmarks.NAMES.get(place_id, [])
		for n_idx in names.size():
			var lname: String = names[n_idx]
			p.landmark_names.append(lname)
			var lm := LandmarkData.new()
			lm.place_id = place_id
			lm.name = lname
			lm.order_index = n_idx
			var first_count := names.size() - 4
			if n_idx < first_count:
				lm.visit = 0
				if place_id == "park":
					lm.anchor = Landmarks.PARK[n_idx]
				elif first_count == 2:
					lm.anchor = Vector2(0.245 if n_idx == 0 else 0.755, 0.84)
				else:
					lm.anchor = Vector2(0.5, 0.884)
			else:
				var upper_idx := n_idx - first_count
				lm.visit = 1 + (upper_idx >> 1)
				lm.anchor = Landmarks.PARK[n_idx] if place_id == "park" else Landmarks.UPPER[upper_idx]
			reg.landmarks.append(lm)
		p.overview_pin = World.PINS.get(place_id, Vector2.ZERO)
		p.area_pin = Subworlds.PINS.get(place_id, Vector2.ZERO)
		p.bandana = bandana_map.get(place_id)
		reg.places.append(p)

	for lesson_key: String in Guide.LESSONS:
		var entry: Array = Guide.LESSONS[lesson_key]
		var ld := LessonData.new()
		ld.key = lesson_key
		ld.heading = entry[0]
		for row: String in entry.slice(1):
			ld.lines.append(row)
		reg.lessons.append(ld)

	var area_places := [
		["home", "park"],
		["redmond", "kirkland"],
		["bainbridge", "seattle", "alki", "orcas"],
		["orchard", "snow"],
		["xochimilco", "coyoacan"],
		["san_angel", "museo"],
		["ajusco", "marquesa"],
	]
	for idx in Subworlds.FILES.size():
		var a := AreaMapData.new()
		a.id = Subworlds.FILES[idx]
		a.file_key = Subworlds.FILES[idx]
		a.display_name = Subworlds.NAMES[idx]
		a.start_slot = Subworlds.START[idx]
		a.end_slot = Subworlds.START[idx + 1]
		for pid: String in area_places[idx]:
			a.place_ids.append(pid)
		for g: Vector2 in Subworlds.GLINTS[idx]:
			a.glints.append(g)
		for road_key: String in Subworlds.ROADS:
			var parts := road_key.split("_")
			var origin_id := parts[0]
			var dest_id := parts[1]
			if road_key == "san_angel_museo":
				origin_id = "san_angel"
				dest_id = "museo"
			if origin_id in area_places[idx] and dest_id in area_places[idx]:
				var curve := Curve2D.new()
				curve.add_point(Subworlds.PINS[origin_id])
				for bend: Vector2 in Subworlds.ROADS[road_key]:
					curve.add_point(bend)
				curve.add_point(Subworlds.PINS[dest_id])
				a.road_curves[road_key] = curve
				if Subworlds.PIERS.has(road_key):
					a.piers[road_key] = Subworlds.PIERS[road_key]
		reg.areas.append(a)
	reg._ensure_index()
	return reg
