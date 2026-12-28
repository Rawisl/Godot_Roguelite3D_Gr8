extends "res://levels/inferno/bosses/breaks/inferno_break.gd"
## Tàn Kỳ: the standard will not fall. The bearer catches it, sinks on it to one knee, climbs it and
## drives its butt into the ground: rings of ash go out along the floor, the floor splits, its plates
## are shaken off and the banner catches light.

const STYLE := &"tan_ky"
const BURST := 2.5
const SHOT := {"from": 32.0, "to": 12.0, "drift": -6.0, "pitch": [2.0, -6.0, -12.0], "shown": [8.2, 7.4, 10.8],
		"focus": 2.3, "rise": 0.7, "lean": 0.0, "build": 0.95, "crawl": 0.45, "snap": 1.6, "after": 0.75,
		"hitstop": 0.2, "hold": 1.5, "kicks": [0.34], "again": [0.35],
		"angles": [
			# Low before it, the standard standing up out of the picture's middle.
			{"face": 18.0},
			# The other side, so the knee and the climb are seen in profile.
			{"from": -50.0, "to": -24.0, "drift": 8.0, "pitch": [6.0, -4.0, -10.0], "shown": [8.6, 7.6, 11.2], "face": -36.0},
			# Lower still, looking up the pole as it is raised.
			{"from": 60.0, "to": 44.0, "drift": 6.0, "pitch": [-2.0, -9.0, -15.0], "shown": [8.2, 7.2, 11.4], "face": 46.0,
					"rise": 1.0},
		]}
## On the model at rest: the butt of the pole, and the middle of the banner.
const BUTT := Vector3(0.93, 0.02, 0.26)
const CLOTH := Vector3(1.6, 3.9, 0.4)
## Seconds into the clip its knee comes down.
const KNEELS := 0.86
## Seconds after the blow that the second and third rings leave.
const RINGS: Array[float] = [0.16, 0.34]

var _ground: ShaderMaterial
var _drip: CPUParticles3D
var _flames: Array[MeshInstance3D] = []
var _blow := Vector3.ZERO
var _rung := 0


func _build() -> void:
	_ground = _floor(15.0)
	_ground.set_shader_parameter(&"strength", 0.0)
	_drip = _spray(16, 0.08, Vector3.DOWN, 35.0, 0.2, 1.2, 3.0, 0.9)
	_flames = _tongues(8)


func _tick_charge(_delta: float) -> void:
	var cloth := _held("banner1", CLOTH)
	_drip.position = cloth
	_drip.emitting = _charge > 0.35
	_light.position = cloth
	if _passed(KNEELS):
		_dust(18, 4.5)
	_ground.set_shader_parameter(&"reach", 0.25 * _charge)
	_ground.set_shader_parameter(&"strength", 0.45 * _charge)


func _burst() -> void:
	_blow = _held("standard", BUTT)
	_blow.y = 0.0
	_drip.emitting = false
	Fx.flash(self, global_position + _blow + Vector3.UP * 0.5, _color.lerp(Color.WHITE, 0.55), 4.2 * _size, 0.26)
	Fx.ring(self, global_position + _blow, 5.0 * _size, _color, 0.45)
	_jet(_blow + Vector3.UP * 0.2, Vector3.UP, 30, 4.0, 10.0, 55.0)
	_scatter(12, _chest(), Vector3(0.28, 0.26, 0.08), Color("6e5424"), 6.0, 6.5)
	_dust(56, 15.0)
	_split(_blow, 3.8, 2.4)


func _tick_burst(_delta: float) -> void:
	# The ash goes out from the butt in one wave after another.
	if _rung < RINGS.size() and _since >= RINGS[_rung]:
		Fx.ring(self, global_position + _blow, (7.0 + 2.0 * _rung) * _size, _color.darkened(0.2 * _rung), 0.6)
		_rung += 1
	var cloth := _held("banner1", CLOTH)
	var lit := clampf(_since / 0.25, 0.0, 1.0) * clampf((2.4 - _since) / 0.7, 0.0, 1.0)
	for i in _flames.size():
		var across := _left() * (float(i % 4) / 3.0 - 0.5) * 0.9 * _size
		var down := Vector3.DOWN * float(i / 4) * 0.55 * _size
		_burn(_flames[i], cloth + across + down, Vector3.UP, lit * 0.45, lit * 0.95)
	_light.position = cloth
	_light.light_energy = 6.0 * lit
	_ground.set_shader_parameter(&"reach", 0.25 + 0.75 * _out(0.7))
	_ground.set_shader_parameter(&"wave", _out(0.7) if _since < 0.7 else -1.0)
	_ground.set_shader_parameter(&"strength", clampf(1.9 - _since * 0.85, 0.0, 1.0))
