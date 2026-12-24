class_name CentipedeNight
extends CanvasLayer
## Darkens the whole view but for a few spots that follow points in the world. Sits under the HUD
## and the boss meters. close() lets the light back and frees it.

const SHADER := preload("res://art/shaders/centipede_night.gdshader")
const HOLES := 5
const DARKNESS := 0.93
## Seconds for the dark to fall or lift.
const FADE := 0.45

var _rect := ColorRect.new()
var _material := ShaderMaterial.new()
var _level := 0.0
var _closing := false
## Per spot: world position, radius in metres, redness.
var _spots: Array[Array] = []


static func open(world: Node) -> CentipedeNight:
	var night := CentipedeNight.new()
	world.add_child(night)
	return night


func _ready() -> void:
	layer = 0
	_material.shader = SHADER
	_rect.material = _material
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_rect)
	_apply()


## At most HOLES of [world position, radius in metres, redness 0..1].
func light(spots: Array[Array]) -> void:
	_spots = spots


func close() -> void:
	_closing = true


func is_closing() -> bool:
	return _closing


func _process(delta: float) -> void:
	_level = move_toward(_level, 0.0 if _closing else 1.0, delta / FADE)
	if _closing and _level <= 0.0:
		queue_free()
		return
	_apply()


func _apply() -> void:
	var holes: Array[Vector4] = []
	var camera := get_viewport().get_camera_3d()
	for spot in _spots:
		var at: Vector3 = spot[0]
		var radius: float = spot[1]
		if camera == null or radius <= 0.0 or camera.is_position_behind(at) or holes.size() >= HOLES:
			continue
		var centre := camera.unproject_position(at)
		var edge := camera.unproject_position(at + camera.global_basis.x * radius)
		holes.append(Vector4(centre.x, centre.y, centre.distance_to(edge), spot[2]))
	while holes.size() < HOLES:
		holes.append(Vector4.ZERO)
	_material.set_shader_parameter(&"holes", holes)
	_material.set_shader_parameter(&"area", _rect.size)
	_material.set_shader_parameter(&"darkness", DARKNESS * _level)
