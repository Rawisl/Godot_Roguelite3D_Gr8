class_name LordGhost
extends Node3D
## Something that flies from one point to another and is gone: the dragon's shade, a falling egg, a soul on its way to
## the lord. Only a picture; what it does on the ground is a beat of the lord's move.

## Laid over every mesh under it but its eyes, null for its own.
@export var look: Material
## Metres its way bows out to a side, at the most.
@export var bow: float = 0.0
## Share of its flight it hangs trembling in its place before it is torn off.
@export_range(0.0, 0.9) var clings: float = 0.0
## Seconds before its flight it is seen gathering in its place.
@export var gathers: float = 0.0

const EYE := preload("res://art/materials/demon_eye.tres")
const TREMBLE := 0.07

var _from := Vector3.ZERO
var _to := Vector3.ZERO
var _wait := 0.0
var _seconds := 0.0
var _age := 0.0
var _side := Vector3.ZERO
var _dressed: Array[MeshInstance3D] = []
var _last := Vector3.ZERO
var _way := Vector3.BACK
## What it breaks into as it arrives; nothing when null.
var _breaks_as: DemonFxLook


## Unseen for wait seconds, or gathering for the last of them, then on its way for seconds.
func fly(from: Vector3, to: Vector3, wait: float, seconds: float) -> void:
	_from = from
	_to = to
	_wait = maxf(wait, 0.0)
	_seconds = maxf(seconds, 0.05)
	_last = from
	global_position = from
	var way := (to - from) * Vector3(1.0, 0.0, 1.0)
	if way.length_squared() > 0.01:
		rotation.y = atan2(way.x, way.z)
		_way = way.normalized()
	elif from.distance_squared_to(to) > 0.01:
		_way = (to - from).normalized()
	_side = _way.cross(Vector3.UP) * bow * (1.0 if randf() < 0.5 else -1.0) + Vector3.UP * absf(bow) * 0.6
	if look != null:
		_dress()
	_show()


## Flies to pieces of these colours where it ends.
func breaking(as_look: DemonFxLook) -> LordGhost:
	_breaks_as = as_look
	return self


func _dress() -> void:
	for mesh: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		_dressed.append(mesh)
		if mesh.mesh == null:
			continue
		for i in mesh.mesh.get_surface_count():
			if mesh.mesh.surface_get_material(i) != EYE:
				mesh.set_surface_override_material(i, look)


func _physics_process(delta: float) -> void:
	if _seconds <= 0.0:
		return
	_age += delta * TimeManager.arena_scale_for(self)
	_show()
	if _age - _wait >= _seconds:
		_arrive()


func _show() -> void:
	var share := clampf((_age - _wait) / _seconds, 0.0, 1.0)
	visible = _age >= _wait - gathers
	var at := _from
	if share < clings:
		at += Vector3(sin(_age * 71.0), sin(_age * 53.0) + 1.0, sin(_age * 63.0)) * TREMBLE
	else:
		# Torn off slowly, faster and faster.
		var gone := (share - clings) / (1.0 - clings)
		gone = gone * gone if clings > 0.0 else gone
		at = _from.lerp(_to, gone) + _side * sin(PI * gone)
	global_position = at
	if at.distance_squared_to(_last) > 0.0004 and share >= clings:
		_way = (at - _last).normalized()
	_last = at
	for mesh in _dressed:
		ShaderParams.set_param(mesh, &"middle", at)
		ShaderParams.set_param(mesh, &"way", _way)
		ShaderParams.set_param(mesh, &"clock", _age)
		ShaderParams.set_param(mesh, &"fade", clampf((_age - _wait + gathers) / maxf(gathers, 0.01), 0.0, 1.0) if gathers > 0.0 else 1.0)
		ShaderParams.set_param(mesh, &"pressed", smoothstep(0.82, 1.0, share))


func _arrive() -> void:
	if _breaks_as != null:
		AbyssSparks.throw(get_parent(), AbyssSparks.Kind.CHIP, global_position + Vector3.UP, _way + Vector3.UP * 0.5, 22, _breaks_as, 10.0, 55.0, 2.2)
		AbyssSparks.throw(get_parent(), AbyssSparks.Kind.SMOKE, global_position + Vector3.UP, _way, 12, _breaks_as, 5.0, 60.0, 2.0)
	queue_free()
