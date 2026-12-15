extends Node3D

@onready var _floor_material: ShaderMaterial = %Ground.material_override
@onready var _river_banks: StaticBody3D = %RiverBanks
@onready var _player: CharacterBody3D = $PreviewPlayer
@onready var _warning: PanelContainer = %ReturnWarning

## Metres of the causeway wall at the arena end that lean outward, and how far outward they end up.
const CAUSEWAY_FLARE := 1.2
const CAUSEWAY_FLARE_SPREAD := 1.0

var _center_origin: Vector2
var _center_radii: Vector2


func _ready() -> void:
	_center_origin = _floor_material.get_shader_parameter(&"center_origin")
	_center_radii = _floor_material.get_shader_parameter(&"center_radii")
	var river_half_width: float = _floor_material.get_shader_parameter(&"river_half_width")
	var crossing_x: float = _floor_material.get_shader_parameter(&"crossing_x")
	var crossing_half: float = _floor_material.get_shader_parameter(&"crossing_half_width")
	_add_river_bank(_floor_material.get_shader_parameter(&"north_river"), river_half_width, crossing_x, crossing_half)
	_add_river_bank(_floor_material.get_shader_parameter(&"south_river"), -river_half_width, crossing_x, crossing_half)


## Walls along the inner bank, with a gap where the causeway crosses at crossing_x, and walls down
## both sides of the causeway so nothing steps off it into the river.
func _add_river_bank(course: PackedVector2Array, offset: float, crossing_x: float, crossing_half: float) -> void:
	# Use the same course as the ground shader so the preview stops at the inner bank.
	var gap_start := crossing_x - crossing_half
	var gap_end := crossing_x + crossing_half
	for index in range(course.size() - 1):
		var start := course[index]
		var end := course[index + 1]
		if start.x < gap_start and end.x > gap_end:
			_add_barrier(start, _course_point(start, end, gap_start - 0.35), offset)
			_add_barrier(_course_point(start, end, gap_end + 0.35), end, offset)
			var centre := _course_point(start, end, crossing_x)
			_add_causeway_wall(gap_start - 0.35, -1.0, centre.y, offset)
			_add_causeway_wall(gap_end + 0.35, 1.0, centre.y, offset)
		else:
			_add_barrier(start, end, offset)


## One wall down a side of the causeway, from the far end of the river to the arena end, where its
## last CAUSEWAY_FLARE metres lean away from the causeway so the mouth opens out into the arena. A
## wall that ends square at the mouth catches a unit that cuts the corner toward a hero beside it.
## outward is -1 for the wall on the low-x side and 1 for the other.
func _add_causeway_wall(x: float, outward: float, centre_z: float, offset: float) -> void:
	var half := absf(offset) + 0.2
	var toward_arena := signf(offset)
	var flare_start := centre_z + toward_arena * (half - CAUSEWAY_FLARE)
	_add_barrier(Vector2(x, centre_z - toward_arena * half), Vector2(x, flare_start), 0.0)
	_add_barrier(Vector2(x, flare_start), Vector2(x + outward * CAUSEWAY_FLARE_SPREAD, centre_z + toward_arena * half), 0.0)


func _course_point(start: Vector2, end: Vector2, x: float) -> Vector2:
	return start.lerp(end, (x - start.x) / (end.x - start.x))


func _add_barrier(start: Vector2, end: Vector2, offset: float) -> void:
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
