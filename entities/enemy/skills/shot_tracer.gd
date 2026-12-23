extends Node3D
## The light of a shot: it flashes along the line the shot went and frees itself.

const TRACER_MATERIAL := preload("res://art/materials/enemy_shot_tracer.tres")
const THICKNESS := 0.14
## Share of the line the light is long.
const SHARE := 0.4

var _line: MeshInstance3D
var _from := Vector3.ZERO
var _to := Vector3.ZERO
var _seconds := 0.0
var _left := 0.0


func _ready() -> void:
	add_to_group(&"enemy_skill_object")


func trace(from: Vector3, to: Vector3, seconds: float) -> void:
	_from = from
	_to = to
	_seconds = seconds
	_left = seconds
	tick(0.0)


func _physics_process(delta: float) -> void:
	tick(delta * TimeManager.arena_scale_for(self))


func tick(delta: float) -> void:
	_left -= delta
	if _left <= 0.0:
		queue_free()
		return
	var tail := (1.0 - _left / _seconds) * (1.0 - SHARE)
	_lay(_from.lerp(_to, tail), _from.lerp(_to, tail + SHARE))


func _lay(from: Vector3, to: Vector3) -> void:
	if _line == null:
		_line = MeshInstance3D.new()
		_line.mesh = BoxMesh.new()
		_line.material_override = TRACER_MATERIAL
		_line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_line)
	var way := to - from
	(_line.mesh as BoxMesh).size = Vector3(THICKNESS, THICKNESS, way.length())
	if way.length_squared() < 0.0001:
		return
	_line.global_transform = Transform3D(Basis.looking_at(way, Vector3.UP), (from + to) * 0.5)
