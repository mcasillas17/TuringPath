@tool
class_name PlaceData
extends Resource

@export var id: String = ""
@export var display_name: String = ""
@export var is_mexico: bool = false
@export var region_label: String = "Washington"
@export var surface_palette: PackedColorArray = PackedColorArray()
@export var trail_sheet_index: int = -1
@export var trail_panel_index: int = 0
@export var world_sheet_file: String = "park"
@export var world_sheet_half: int = 0
@export var journal_caption: String = ""
@export var atmosphere_lights: PackedVector2Array = PackedVector2Array()
@export var petal_color: Color = Color.TRANSPARENT
@export var has_petals: bool = false
@export var landmark_names: PackedStringArray = PackedStringArray()
@export var overview_pin: Vector2 = Vector2.ZERO
@export var area_pin: Vector2 = Vector2.ZERO
@export var bandana: BandanaData = null
