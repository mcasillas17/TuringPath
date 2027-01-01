@tool
class_name AreaMapData
extends Resource

@export var id: String = ""
@export var display_name: String = ""
@export var file_key: String = ""
@export var start_slot: int = 0
@export var end_slot: int = 0
@export var place_ids: PackedStringArray = PackedStringArray()
@export var glints: PackedVector2Array = PackedVector2Array()
@export var road_curves: Dictionary = {}
@export var piers: Dictionary = {}

func texture_path() -> String:
	return "res://art/worlds/area-" + file_key + ".png"

func curve_for(origin: String, destination: String) -> Curve2D:
	return road_curves.get(origin + "_" + destination) as Curve2D
