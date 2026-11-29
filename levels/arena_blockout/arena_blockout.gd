extends Node3D

@onready var _floor_material: ShaderMaterial = %Ground.material_override
@onready var _river_banks: StaticBody3D = %RiverBanks
@onready var _player: CharacterBody3D = $PreviewPlayer
@onready var _warning: PanelContainer = %ReturnWarning

var _center_origin: Vector2
var _center_radii: Vector2


func _ready() -> void:
	_center_origin = _floor_material.get_shader_parameter(&"center_origin")
	_center_radii = _floor_material.get_shader_parameter(&"center_radii")
	var river_half_width: float = _floor_material.get_shader_parameter(&"river_half_width")
	_add_river_bank(_floor_material.get_shader_parameter(&"north_river"), river_half_width)
	_add_river_bank(_floor_material.get_shader_parameter(&"south_river"), -river_half_width)


func _add_river_bank(course: PackedVector2Array, offset: float) -> void:
	# Use the same course as the ground shader so the preview stops at the inner bank.
	for index in range(course.size() - 1):
		var start := course[index]
		var end := course[index + 1]
		var midpoint := (start + end) * 0.5
		var delta := end - start
		var shape := BoxShape3D.new()
		shape.size = Vector3(delta.length() + 0.9, 4.0, 0.7)
		var barrier := CollisionShape3D.new()
		barrier.position = Vector3(midpoint.x, 2.0, midpoint.y + offset)
		barrier.rotation.y = -delta.angle()
		barrier.shape = shape
		_river_banks.add_child(barrier)


func _process(_delta: float) -> void:
	var position_xz := Vector2(_player.position.x, _player.position.z)
	_warning.visible = ((position_xz - _center_origin) / _center_radii).length_squared() > 1.0
