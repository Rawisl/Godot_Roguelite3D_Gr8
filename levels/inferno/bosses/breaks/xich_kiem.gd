extends "res://levels/inferno/bosses/breaks/inferno_break.gd"
## Xích Kiếm: it tempers its blade. Down on one knee with the sabre in the ground, then up to draw the
## edge the length of its raised guard, sparks pouring off where they meet; the blade leaves it alight,
## the black plates burst off, and the burning sabre is whirled once round.

const STYLE := &"xich_kiem"
const BURST := 2.2
const SHOT := {"from": 34.0, "to": 12.0, "drift": -6.0, "pitch": [4.0, -5.0, -9.0], "shown": [6.8, 5.4, 8.4],
		"focus": 1.9, "rise": 0.4, "lean": 0.0, "build": 0.9, "crawl": 0.45, "snap": 1.4, "after": 0.75,
		"hitstop": 0.14, "hold": 1.6, "kicks": [0.27], "again": [1.2],
		"angles": [
			# Before it: the edge drawn right across the picture.
			{"face": 20.0},
			# Past its sword hand, so the blade comes toward the lens as it lights.
			{"from": -55.0, "to": -22.0, "drift": 9.0, "pitch": [8.0, -2.0, -8.0], "shown": [7.2, 5.6, 8.8], "face": -30.0},
			# Low past its guard arm, tipped, for the grind and the whirl.
			{"from": 64.0, "to": 40.0, "drift": -8.0, "pitch": [0.0, -8.0, -12.0], "shown": [7.0, 5.4, 9.0], "face": 45.0,
					"lean": 5.0},
		]}
## On the model at rest: where the fist holds the sabre, and its point.
const GRIP := Vector3(-0.81, 1.19, 0.18)
const POINT := Vector3(-1.77, 2.49, 2.11)
## Seconds into the clip the sabre goes into the ground, the grind begins and the whirl passes ahead.
const STAKED := 0.6
const GRIND := 1.66
const WHIRL := 2.9

var _ground: ShaderMaterial
var _sparks_off: CPUParticles3D
var _trail: CPUParticles3D
var _flames: Array[MeshInstance3D] = []


func _build() -> void:
	_ground = _floor(9.0)
	_ground.set_shader_parameter(&"strength", 0.0)
	_sparks_off = _spray(30, 0.08, Vector3.DOWN, 40.0, 2.0, 6.0, 12.0, 0.5)
	_trail = _spray(20, 0.1, Vector3.UP, 30.0, 0.2, 1.0, -1.0, 0.5)
	_flames = _tongues(9)


## Where the edge lies on the guard: the nearest of the blade to the raised forearm.
func _contact() -> Vector3:
	return Geometry3D.get_closest_point_to_segment(_bone("fore_L", Vector3(0.6, 2.0, 0.5)),
			_held("hand_R", GRIP), _held("hand_R", POINT))


func _tick_charge(_delta: float) -> void:
	if _passed(STAKED):
		var point := _held("hand_R", POINT)
		_jet(Vector3(point.x, 0.1, point.z), Vector3.UP, 16, 2.0, 5.0, 60.0)
		_split(point, 1.3)
	var grinding := _now >= GRIND and _now < BURST
	_sparks_off.emitting = grinding
	if grinding:
		var at := _contact()
		_sparks_off.position = at
		_sparks_off.direction = (_ahead() * 0.8 - _left() * 0.5 + Vector3.DOWN * 0.3).normalized()
		_light.position = at + _ahead() * 0.4 * _size
		_light.light_energy = 3.0 + 1.5 * sin(_time * 47.0)
	_ground.set_shader_parameter(&"reach", 0.28 * _charge)
	_ground.set_shader_parameter(&"strength", 0.45 * _charge)


func _burst() -> void:
	var at := _contact()
	_sparks_off.emitting = false
	_trail.emitting = true
	Fx.flash(self, global_position + at + _ahead() * 0.3, _color.lerp(Color.WHITE, 0.55), 3.4 * _size, 0.24)
	Fx.ring(self, global_position, 4.6 * _size, _color, 0.45)
	_jet(at, (_left() * -1.0 + Vector3.UP * 0.6).normalized(), 34, 6.0, 13.0, 24.0)
	_scatter(12, _chest(), Vector3(0.26, 0.3, 0.07), Color("26222a"), 6.5, 6.0)
	_dust(24, 8.0)


func _tick_burst(_delta: float) -> void:
	var grip := _held("hand_R", GRIP)
	var point := _held("hand_R", POINT)
	var lit := clampf(_since / 0.12, 0.0, 1.0) * clampf((2.4 - _since) / 0.6, 0.0, 1.0)
	for i in _flames.size():
		var along := 0.24 + 0.76 * float(i) / maxf(1.0, _flames.size() - 1.0)
		var sway := _left() * sin(_time * 14.0 + i * 1.7) * 0.25
		_burn(_flames[i], grip.lerp(point, along), Vector3.UP + sway, lit * 0.45, lit * (0.85 - 0.3 * along))
	_trail.position = point
	_trail.emitting = _since < 1.9
	_light.position = grip.lerp(point, 0.6) + Vector3.UP * 0.3 * _size
	_light.light_energy = 6.0 * lit
	if _passed(WHIRL):
		var ahead := _ahead()
		InfernoFx.arc(self, global_position + Vector3.UP * 1.6 * _size, atan2(ahead.x, ahead.z), 3.2 * _size,
				_color, 200.0, 0.12)
	_ground.set_shader_parameter(&"reach", 0.28 + 0.5 * _out(0.5))
	_ground.set_shader_parameter(&"wave", _out(0.5) if _since < 0.5 else -1.0)
	_ground.set_shader_parameter(&"strength", clampf(1.4 - _since * 0.8, 0.0, 1.0))
