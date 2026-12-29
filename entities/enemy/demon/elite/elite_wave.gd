class_name EliteWave
extends MeshInstance3D
## A ring of force that runs out along the ground from a middle, with a gap in it. The commander it runs over is hurt once;
## whoever stands in the gap, or dodges through, is not. One flat mesh.

const LOOK := preload("res://art/materials/demon_elite_wave.tres")
const LIFT := 0.1
## Half the gap, in degrees.
const HALF_GAP := 32.0
const MARGIN := 0.8

var _reach := 6.0
var _speed := 4.0
var _front := 0.0
var _gap_at := 0.0
var _strike: DemonStrike
var _spent := false


## Out to reach metres in seconds. gap_at: the way to the middle of the gap, radians round from +Z.
func send(at: Vector3, reach: float, seconds: float, gap_at: float, strike: DemonStrike, look: DemonFxLook) -> void:
	CoopMode.repeat(self, &"send", [at, reach, seconds, gap_at, strike, look])
	name = "EliteWave"
	_reach = reach
	_speed = reach / maxf(seconds, 0.1)
	_gap_at = wrapf(gap_at, -PI, PI)
	_strike = strike
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * 2.0 * (reach + MARGIN)
	mesh = plane
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	material_override = LOOK
	global_position = Vector3(at.x, LIFT, at.z)
	look.paint(self)
	ShaderParams.set_param(self, &"reach", reach)
	ShaderParams.set_param(self, &"size", reach + MARGIN)
	ShaderParams.set_param(self, &"gap_at", _gap_at)
	ShaderParams.set_param(self, &"half_gap", deg_to_rad(HALF_GAP))
	_show()


func _physics_process(delta: float) -> void:
	if _strike == null:
		return
	delta *= TimeManager.arena_scale_for(self)
	var before := _front
	_front += _speed * delta
	if not _spent:
		_run_over(before)
	if _front >= _reach:
		queue_free()
		return
	_show()


func _run_over(before: float) -> void:
	for node in get_tree().get_nodes_in_group(&"commander"):
		var who := node as Node3D
		if who == null:
			continue
		var to := (who.global_position - global_position) * Vector3(1.0, 0.0, 1.0)
		var gap := to.length()
		if gap < before or gap > _front or is_open_way(to):
			continue
		_spent = true
		who.call(&"take_damage", _strike._hit(1.0, null, to.normalized(), 0.6))


## Whether a point that way from the middle lies in the gap.
func is_open_way(to: Vector3) -> bool:
	return absf(angle_difference(atan2(to.x, to.z), _gap_at)) <= deg_to_rad(HALF_GAP)


func _show() -> void:
	ShaderParams.set_param(self, &"front", _front)
