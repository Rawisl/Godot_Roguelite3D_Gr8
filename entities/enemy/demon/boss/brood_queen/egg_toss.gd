extends Node3D
## An egg on its way from the nest on the Brood Queen's back to the ground marked for it, light round it and a ribbon of
## fire behind it. Only a picture: the egg itself is laid as the blow lands. Runs on arena time. Add it to the tree first,
## then fly().

const EGG := preload("res://entities/enemy/demon/boss/models/dragon_egg_model.tscn")
const LOOK := preload("res://art/vfx/demon/looks/brood.tres")
## Metres it rises over the straight way, and radians a second it tumbles.
const RISE := 3.0
const TUMBLE := 7.0
const TRAIL_POINTS := 12

var _from := Vector3.ZERO
var _to := Vector3.ZERO
var _seconds := 0.5
var _rise := RISE
var _age := 0.0


## rise makes the arcs of eggs thrown one after another differ.
func fly(from: Vector3, to: Vector3, seconds: float, rise: float = RISE) -> void:
	CoopMode.repeat(self, &"fly", [from, to, seconds, rise])
	_from = from
	_to = to
	_seconds = maxf(seconds, 0.05)
	_rise = rise
	var egg := EGG.instantiate() as Node3D
	for mesh: GeometryInstance3D in egg.find_children("*", "GeometryInstance3D", true, false):
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(egg)
	ShaderParams.set_param(egg.find_child("Shell", true, false) as GeometryInstance3D, &"heat", 0.8)
	var points := PackedVector3Array()
	for i in TRAIL_POINTS + 1:
		points.append(_place(float(i) / TRAIL_POINTS))
	BroodRibbon.along(get_parent(), points, LOOK, 0.7, 0.12).as_line().timed(_seconds, 0.0, 0.35)
	_show()


func _process(delta: float) -> void:
	_age += delta * TimeManager.arena_scale_for(self)
	if _age >= _seconds:
		queue_free()
		return
	_show()


func _place(share: float) -> Vector3:
	return _from.lerp(_to, share) + Vector3.UP * _rise * sin(share * PI)


func _show() -> void:
	var share := minf(_age / _seconds, 1.0)
	global_position = _place(share)
	rotation.x = TUMBLE * (_seconds - _age)
	scale = Vector3.ONE * lerpf(0.55, 1.0, share)
