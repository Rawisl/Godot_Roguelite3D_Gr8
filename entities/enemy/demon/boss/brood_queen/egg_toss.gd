extends Node3D
## An egg on its way from the nest on the Brood Queen's back to the ground marked for it. Only a picture: the egg itself
## is laid as the blow lands. Runs on arena time. Add it to the tree first, then fly().

const EGG := preload("res://entities/enemy/demon/boss/models/dragon_egg_model.tscn")
## Metres it rises over the straight way, and radians a second it tumbles.
const RISE := 2.5
const TUMBLE := 5.0

var _from := Vector3.ZERO
var _to := Vector3.ZERO
var _seconds := 0.5
var _age := 0.0


func fly(from: Vector3, to: Vector3, seconds: float) -> void:
	_from = from
	_to = to
	_seconds = maxf(seconds, 0.05)
	var egg := EGG.instantiate() as Node3D
	for mesh: GeometryInstance3D in egg.find_children("*", "GeometryInstance3D", true, false):
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(egg)
	_show()


func _process(delta: float) -> void:
	_age += delta * TimeManager.arena_scale_for(self)
	if _age >= _seconds:
		queue_free()
		return
	_show()


func _show() -> void:
	var share := minf(_age / _seconds, 1.0)
	global_position = _from.lerp(_to, share) + Vector3.UP * RISE * sin(share * PI)
	rotation.x = TUMBLE * (_seconds - _age)
	scale = Vector3.ONE * lerpf(0.5, 1.0, share)
