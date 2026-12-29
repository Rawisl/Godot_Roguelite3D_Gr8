extends "res://levels/inferno/bosses/entrances/inferno_entrance.gd"
## Thiết Quyền: two burning iron fists punch up through the field. The rest of it tears out after them, leaps,
## comes down on both, and claps them together.

const STYLE := &"thiet_quyen"
const TITLE := "res://ui/screens/bulwark_intro/inferno/thiet_quyen_title.png"
const SHOT := {"from": -24.0, "to": -44.0, "drift": -8.0, "pitch": [8.0, -3.0, -6.0], "shown": [6.4, 9.0, 7.2],
		"focus": [1.3, 2.3, 1.9], "kicks": [0.14, 0.62], "again": [0.61], "clear": 3.4, "shade": 0.6}
const ACTS := [[0.46, &"attack", 0.4, 0.6], [0.6, &"attack", 0.6, 0.86], [LAND, &"attack", 0.86, 1.04],
		[1.02, &"attack", 1.04, 1.15], [1.24, &"break", 1.84, 2.1], [CLAPS, &"break", 2.1, 2.26],
		[1.75, &"break", 2.26, 2.6], [2.05, &"break", 2.6, 2.95], [TOTAL, &"break", 2.95, 3.5]]
## Metres under the floor: out of sight, with the fists out, and the moments between.
const BURIED := 6.0
const ARM_OUT := 2.9
const PUNCHES := 0.08
const OUT_BY := 0.17
const LEAPS := 0.44
const LEAP := 2.2
const CLAPS := 1.36

var _ground: ShaderMaterial
var _hole: Array[MeshInstance3D] = []
var _fists: Array[MeshInstance3D] = []


func _build() -> void:
	_ground = _floor(12.0)
	_ground.set_shader_parameter(&"strength", 0.0)
	_hole = _tongues(8)
	_fists = _tongues(6)
	cue(PUNCHES, _punch)
	cue(LEAPS, _tear_out)
	cue(CLAPS, _clap)


func place(t: float) -> Transform3D:
	var y := 0.0
	if t < LEAPS:
		var up := 1.0 - pow(1.0 - between(PUNCHES, OUT_BY, t), 3.0)
		# The arm strains as it takes hold.
		y = lerpf(-BURIED, -ARM_OUT, up) + 0.05 * sin(t * 70.0) * between(OUT_BY, LEAPS, t)
	elif t < LAND:
		var u := between(LEAPS, LAND, t)
		y = -ARM_OUT * pow(1.0 - minf(u * 2.0, 1.0), 2.0) + LEAP * sin(PI * pow(u, 0.8))
	return Transform3D(Basis(), Vector3(0.0, y, 0.0))


func _meeting() -> Vector3:
	return (_bone("hand_L", Vector3(0.5, 2.1, 1.6)) + _bone("hand_R", Vector3(-0.5, 2.1, 1.6))) * 0.5


func _each(t: float) -> void:
	var burning := between(PUNCHES, OUT_BY, t) * (1.0 - between(LAND, LAND + 0.5, t))
	for i in _hole.size():
		var round_it := Vector3(cos(i * TAU / _hole.size()), 0.0, sin(i * TAU / _hole.size()))
		_burn(_hole[i], round_it * 1.5 * _size, Vector3.UP + round_it * 0.5, 0.7 * burning, (0.9 + 0.3 * (i % 3)) * burning)
	for i in _fists.size():
		var fist := _bone("hand_L" if i % 2 == 0 else "hand_R", Vector3(0.0, 1.0, 0.8))
		_burn(_fists[i], fist + _left() * 0.3 * (i / 2 - 1), Vector3.UP + _left() * 0.25 * (i / 2 - 1), 0.9 * burning, 1.8 * burning)
	_light.position = _meeting() + _ahead() * 0.7 * _size
	_heat = 6.0 * burning + 8.0 * between(CLAPS - 0.02, CLAPS + 0.02, t) * (1.0 - between(CLAPS + 0.05, CLAPS + 0.5, t))
	_ground.set_shader_parameter(&"reach", 0.4 * between(PUNCHES, 0.3, t) if _since < 0.0 else 0.4 + 0.6 * _out(0.45))
	_ground.set_shader_parameter(&"wave", _out(0.5) if _since >= 0.0 and _since < 0.5 else -1.0)
	_ground.set_shader_parameter(&"strength", between(PUNCHES, 0.2, t) * clampf(1.7 - maxf(_since, 0.0) * 0.8, 0.0, 1.0))


func _punch() -> void:
	_sound(&"inf_fist_launch")
	_sound(&"inf_slam")
	_split(Vector3.ZERO, 2.8, 2.0)
	_jet(Vector3.UP * 0.2, Vector3.UP, 34, 5.0, 12.0, 34.0)
	InfernoFx.rocks(self, _at(0.0, 0.0, 0.2), some(14), 2.8 * _size, 0.32 * _size, global_position.y, 0.55)
	_dust(18, 6.0)


func _tear_out() -> void:
	_sound(&"inf_golem_fling")
	Fx.ring(self, global_position, 3.6 * _size, _color, 0.35)
	_jet(Vector3.UP * 0.2, Vector3.UP, 30, 6.0, 12.0, 50.0)
	InfernoFx.rocks(self, _at(-0.4, 0.0, 0.3), some(18), 4.4 * _size, 0.42 * _size, global_position.y, 0.8)
	_dust(26, 8.0)


func _burst() -> void:
	_sound(&"inf_golem_land")
	_sound(&"inf_blast")
	Fx.flash(self, _at(1.0, 0.0, 0.5), _color.lerp(Color.WHITE, 0.55), 4.0 * _size, 0.22)
	Fx.ring(self, global_position, 6.4 * _size, _color, 0.5)
	for hand: String in ["hand_L", "hand_R"]:
		_split(_bone(hand, Vector3.ZERO), 2.8, 2.0)
		_jet(_bone(hand, Vector3.ZERO) * Vector3(1.0, 0.0, 1.0) + Vector3.UP * 0.2, Vector3.UP, 20, 4.0, 10.0, 55.0)
	_dust(44, 12.0)


func _clap() -> void:
	var meet := _meeting()
	_boom(STYLE)
	Fx.flash(self, global_position + meet + _ahead() * 0.3, _color.lerp(Color.WHITE, 0.6), 3.2 * _size, 0.18)
	Fx.ring(self, global_position, 5.0 * _size, _color, 0.4)
	for way: Vector3 in [_left(), -_left(), Vector3.UP]:
		_jet(meet, (way + _ahead() * 0.4).normalized(), 24, 5.0, 12.0, 28.0)
