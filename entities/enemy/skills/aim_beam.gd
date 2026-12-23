extends Node3D
## A thin line of light in the world. As an aim it stays where it was last laid until its owner frees
## it; as a tracer it flashes along the line of a shot and frees itself.

const AIM_MATERIAL := preload("res://art/materials/enemy_aim_beam.tres")
const TRACER_MATERIAL := preload("res://art/materials/enemy_aim_beam_tracer.tres")
const AIM_THICKNESS := 0.04
const TRACER_THICKNESS := 0.14
## Share of the line a tracer is long.
const TRACER_SHARE := 0.4

var _line: MeshInstance3D
var _from := Vector3.ZERO
var _to := Vector3.ZERO
var _seconds := 0.0
var _left := 0.0


func _ready() -> void:
	add_to_group(&"enemy_skill_object")


func aim(from: Vector3, to: Vector3) -> void:
	_from = from
	_to = to
	_lay(from, to, AIM_THICKNESS, AIM_MATERIAL)


func trace(from: Vector3, to: Vector3, seconds: float) -> void:
	_from = from
	_to = to
	_seconds = seconds
	_left = seconds
	tick(0.0)


func _physics_process(delta: float) -> void:
	tick(delta * TimeManager.arena_scale_for(self))


## Runs a tracer along its line; an aim stands still.
func tick(delta: float) -> void:
	if _seconds <= 0.0:
		return
	_left -= delta
	if _left <= 0.0:
		queue_free()
		return
	var head := 1.0 - _left / _seconds
	var tail := _from.lerp(_to, head * (1.0 - TRACER_SHARE))
	_lay(tail, _from.lerp(_to, head * (1.0 - TRACER_SHARE) + TRACER_SHARE), TRACER_THICKNESS, TRACER_MATERIAL)


func _lay(from: Vector3, to: Vector3, thickness: float, material: Material) -> void:
	if _line == null:
		_line = MeshInstance3D.new()
		_line.mesh = BoxMesh.new()
		_line.material_override = material
		_line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_line)
	var way := to - from
	(_line.mesh as BoxMesh).size = Vector3(thickness, thickness, way.length())
	if way.length_squared() < 0.0001:
		return
	_line.global_transform = Transform3D(Basis.looking_at(way, Vector3.UP), (from + to) * 0.5)
