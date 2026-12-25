class_name FallenScythe
extends Node3D
## The scythe after the priest has let go of it: it tips over, strikes the ground, jumps once and lies there, until the blood
## takes it under too. Only a picture.

const FALL_TIME := 0.5
const JUMP_TIME := 0.28
const JUMP_HEIGHT := 0.35
const SINK_TIME := 0.9
const LYING := 0.12

signal struck(at: Vector3)

var _from := Transform3D.IDENTITY
var _to := Transform3D.IDENTITY
var _stays := 1.0
var _age := 0.0
var _landed := false


## Takes the shape of the scythe the priest held and lets it fall toward way; it sinks after so many seconds.
func drop(held: MeshInstance3D, way: Vector3, stays: float) -> void:
	var body := MeshInstance3D.new()
	body.mesh = held.mesh
	for i in held.get_surface_override_material_count():
		body.set_surface_override_material(i, held.get_surface_override_material(i))
	add_child(body)
	_stays = stays
	_from = held.global_transform
	var out := (way * Vector3(1.0, 0.0, 1.0)).normalized()
	# Its shaft lies along way, the flat of its blade on the ground.
	var flat := Basis(Vector3.UP, atan2(out.x, out.z)) * Basis(Vector3.RIGHT, PI * 0.5) * Basis(Vector3.UP, PI * 0.28)
	_to = Transform3D(flat, Vector3(_from.origin.x, LYING, _from.origin.z) + out * 0.8)
	global_transform = _from


func _process(delta: float) -> void:
	_age += delta * TimeManager.arena_scale_for(self)
	var fall := minf(_age / FALL_TIME, 1.0)
	var here := _from.interpolate_with(_to, fall * fall)
	if _age >= FALL_TIME:
		if not _landed:
			_landed = true
			struck.emit(_to.origin)
		var jump := clampf((_age - FALL_TIME) / JUMP_TIME, 0.0, 1.0)
		here = _to
		here.origin.y += sin(jump * PI) * JUMP_HEIGHT
		here.basis = Basis(Vector3.RIGHT, sin(jump * PI) * 0.12) * here.basis
	var sunk := clampf((_age - _stays) / SINK_TIME, 0.0, 1.0)
	here.origin.y -= sunk * sunk * 0.8
	global_transform = here
	if sunk >= 1.0:
		queue_free()
