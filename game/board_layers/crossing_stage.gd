@tool
class_name BoardCrossingStage
extends "res://game/illustration.gd"

## Dedicated inter-board crossing stage (elevator, water boat, or land
## crossing) shown only while PuzzleBoard.riding is active.
const JourneyArt := preload("res://game/journey_art.gd")
const WATER_SHADER := preload("res://shaders/water_ripple.gdshader")
const WATER_PLACES := ["xochimilco", "alki", "kirkland", "bainbridge", "orcas"]

var board: PuzzleBoard = null
var water_overlay: ColorRect = null
var _water_mat: ShaderMaterial = null

var RIDE_SECONDS: float:
	get: return board.RIDE_SECONDS if board != null else 3.46

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	water_overlay = ColorRect.new()
	water_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	water_overlay.visible = false
	_water_mat = ShaderMaterial.new()
	_water_mat.shader = WATER_SHADER
	water_overlay.material = _water_mat
	add_child(water_overlay)

func _draw() -> void:
	if water_overlay:
		water_overlay.hide()
	if board == null or board.design.is_empty() or size.x < 4 or size.y < 4 or not board.riding:
		return
	outfit = board.outfit
	var t: float = board.elapsed / board.RIDE_SECONDS
	if board.design.place == "home":
		lift_scene(t)
	else:
		JourneyArt.draw(self, board.design.place, t)
		if board.design.place in WATER_PLACES and _water_mat != null:
			# The shimmer begins under the hull and never covers the passenger.
			var k := minf(size.x / 288.0, size.y / 204.0)
			var surface := size.y * .5 + 57.0 * k
			water_overlay.position = Vector2(0, surface)
			water_overlay.size = Vector2(size.x, size.y - surface)
			water_overlay.show()
			_water_mat.set_shader_parameter("flow_time", board.elapsed if board.ambient_motion else 0.0)
