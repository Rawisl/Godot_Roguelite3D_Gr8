class_name VoidHand
extends BloodMover
## The hand that comes up out of a black spot: a fist first, then its fingers part one after another, it leans back, comes
## down flat, grips the ground and is drawn under again. go() gives its way up; the blow falls as it gets there.

const LOOK := preload("res://art/materials/blood_void.tres")
## The shares of its way up it opens at, and draws back at.
const OPENS := 0.35
const DRAWS_BACK := 0.62
const SLAM_TIME := 0.09
const GRIP_TIME := 0.22

var _parts: Dictionary[String, Node3D] = {}
var _rest: Dictionary[String, Transform3D] = {}


func _ready() -> void:
	for body: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		_parts[String(body.name)] = body
		_rest[String(body.name)] = body.transform
		body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		body.set_surface_override_material(0, LOOK)
	_bend(0.0, 0.0, 80.0, 0.0)


func _physics_process(delta: float) -> void:
	if _seconds <= 0.0:
		return
	_age += delta * TimeManager.arena_scale_for(self)
	var share := clampf((_age - _wait) / _seconds, 0.0, 1.0)
	var there := _age - _wait - _seconds
	visible = _age > _wait
	if there >= linger + sink_time:
		queue_free()
		return
	for part: String in _parts:
		ShaderParams.set_param(_parts[part] as MeshInstance3D, &"clock", _age)
	if there <= -SLAM_TIME:
		# Up with a rush, and slower the higher it is.
		global_position = _from.lerp(_to, 1.0 - pow(1.0 - minf(share * 1.25, 1.0), 2.6))
		var opened := smoothstep(OPENS, 0.75, share)
		var back := smoothstep(DRAWS_BACK, 0.92, share)
		_bend(lerpf(0.0, -12.0, back), lerpf(8.0, -34.0, back), lerpf(82.0, -14.0, opened), opened)
		return
	if there <= linger:
		var down := clampf((there + SLAM_TIME) / SLAM_TIME, 0.0, 1.0)
		var grip := smoothstep(0.08, 0.08 + GRIP_TIME, there)
		global_position = _to
		_bend(lerpf(-12.0, 30.0, down), lerpf(-34.0, 74.0, down), lerpf(-14.0, lerpf(4.0, 52.0, grip), down), 1.0 - grip * 0.7)
		return
	var gone := (there - linger) / maxf(sink_time, 0.01)
	global_position = _to.lerp(_from, gone * gone)
	_bend(lerpf(30.0, 6.0, gone), lerpf(74.0, 40.0, gone), lerpf(52.0, 84.0, gone), 0.2)


## Degrees the arm leans over, the wrist bends and the fingers curl; spread 0 to 1.
func _bend(arm: float, wrist: float, curl: float, spread_share: float) -> void:
	_set_turn("Body", Vector3(arm, 0.0, 0.0))
	_set_turn("Palm", Vector3(wrist, 0.0, 0.0))
	for i in 4:
		# The little finger is the first to move.
		var own := curl + (i - 1.5) * 7.0 * (1.0 - spread_share)
		_set_turn("Finger%d" % (i + 1), Vector3(own, 0.0, -(i - 1.5) * 11.0 * spread_share))
		_set_turn("Tip%d" % (i + 1), Vector3(maxf(own, 0.0) * 1.15, 0.0, 0.0))
	_set_turn("Thumb", Vector3(maxf(curl, 0.0) * 0.6, 0.0, 26.0 * (0.4 - spread_share)))


func _set_turn(part: String, degrees: Vector3) -> void:
	var rest := _rest[part]
	_parts[part].transform = Transform3D(rest.basis * Basis.from_euler(degrees * (PI / 180.0)), rest.origin)
