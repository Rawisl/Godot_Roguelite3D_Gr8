extends "res://levels/inferno/bosses/entrances/inferno_entrance.gd"
## Xích Kiếm comes at a run too quick to see, its sabre drawing a line of fire over the field, cuts once across
## the picture as it stops, and lifts the blade alight.

const STYLE := &"xich_kiem"
const TITLE := "res://ui/screens/bulwark_intro/inferno/xich_kiem_title.png"
const SHOT := {"from": -52.0, "to": -28.0, "drift": 8.0, "pitch": [10.0, 0.0, -6.0], "shown": [11.0, 8.6, 6.6],
		"focus": [1.4, 1.9, 1.9], "kicks": [], "again": [0.52], "clear": 3.0, "shade": 0.6}
const ACTS := [[0.58, &"chem_kiem", 0.3, 0.62], [LAND, &"chem_kiem", 0.62, 0.8], [1.1, &"chem_kiem", 0.8, 1.05],
		[1.3, &"break", 2.36, 2.5], [1.8, &"break", 2.5, 2.6], [2.05, &"break", 3.3, 3.6], [TOTAL, &"break", 3.6, 3.95]]
## On the model at rest: where the fist holds the sabre, and its point.
const GRIP := Vector3(-0.81, 1.19, 0.18)
const POINT := Vector3(-1.77, 2.49, 2.11)
## Where it comes from, to its left and behind it, and when it is first seen.
const RUN_FROM := Vector3(11.0, 0.0, -13.0)
const SEEN := 0.16
const STEPS := 9
const RUN_EASE := 1.25
## The blade catches.
const LIGHTS := LAND + 0.5
## Metres the cut hangs in the air to either side, and seconds it does.
const CUT := 6.0
const CUT_LASTS := 0.34

var _ground: ShaderMaterial
var _wake: CPUParticles3D
var _streaks: Array[MeshInstance3D] = []
var _cut: Array[MeshInstance3D] = []
var _flames: Array[MeshInstance3D] = []
var _path: Array[MeshInstance3D] = []


func _build() -> void:
	_ground = _floor(10.0)
	_ground.set_shader_parameter(&"strength", 0.0)
	_wake = _spray(60, 0.15, Vector3.UP, 50.0, 0.6, 3.0, 5.0, 0.6)
	_flames = _tongues(10)
	_path = _tongues(STEPS * 2)
	var glow := _glow(Color(_color.lerp(Color.WHITE, 0.25), 0.9))
	for i in 3:
		var streak := _add(_beam_mesh(), glow)
		streak.visible = false
		_streaks.append(streak)
	for tint: Color in [_color, _color.lerp(Color.WHITE, 0.7)]:
		var cut := _add(_beam_mesh(), _glow(Color(tint, 1.0)))
		cut.visible = false
		_cut.append(cut)
	(_boss.get_node(^"Model") as Node3D).visible = false
	_sound(&"inf_flame_throw")
	cue(SEEN, _sound.bind(&"inf_wasp_dive"))
	cue(LIGHTS, _light_up)


## How much of the run is behind it.
func _run_share(t: float) -> float:
	return 1.0 - pow(1.0 - between(SEEN, LAND, t), RUN_EASE)


func place(t: float) -> Transform3D:
	var share := _run_share(t)
	# Leaning into the run, upright as it stops.
	return Transform3D(Basis(Vector3.RIGHT, 0.3 * (1.0 - share)), RUN_FROM * (1.0 - share))


## A spot of its run in the field, from this node.
func _spot(share: float) -> Vector3:
	return (_boss.global_basis * (RUN_FROM * (1.0 - share))) * Vector3(1.0, 0.0, 1.0)


func _each(t: float) -> void:
	(_boss.get_node(^"Model") as Node3D).visible = t > SEEN
	var share := _run_share(t)
	var here := _spot(share)
	_wake.position = here + Vector3.UP * 0.7
	_wake.emitting = t > SEEN and t < LAND
	# The lines the run leaves in the air, closing up after it.
	var tail := _spot(1.0 - pow(1.0 - between(SEEN, LAND + 0.1, t - 0.1), RUN_EASE))
	for i in _streaks.size():
		var up := Vector3.UP * (0.35 + 0.75 * i) * _size
		_lay(_streaks[i], tail + up, here + up, (0.5 - 0.1 * i) * _size * float(t > SEEN and t < LAND + 0.16))
	# Fire standing where it ran, dying from the far end.
	for i in _path.size():
		var along := (i / 2 + 0.5) / STEPS
		var side := _boss.global_basis.x * (0.35 if i % 2 == 0 else -0.35)
		var lit := between(along - 0.02, along + 0.05, share) * (1.0 - between(LAND + 0.35 + along * 0.6, LAND + 0.8 + along * 0.7, t))
		_burn(_path[i], _spot(along) + side, Vector3.UP + _left() * 0.2 * sin(i * 1.7), 0.8 * lit, (1.1 + 0.4 * (i % 3)) * lit)
	var grip := _held("hand_R", GRIP)
	var point := _held("hand_R", POINT)
	var alight := maxf(0.55 * between(SEEN, SEEN + 0.1, t) * (1.0 - between(LAND, LAND + 0.3, t)),
			between(LIGHTS, LIGHTS + 0.1, t) * (1.0 - between(1.95, TOTAL, t)))
	for i in _flames.size():
		var along := 0.24 + 0.76 * float(i) / maxf(1.0, _flames.size() - 1.0)
		_burn(_flames[i], grip.lerp(point, along), Vector3.UP + _left() * sin(_time * 14.0 + i * 1.7) * 0.25, alight * 0.5, alight * (1.0 - 0.3 * along))
	# The cut itself: a line of light drawn right across the picture, thinning where it hangs.
	var hung := between(LAND - 0.05, LAND - 0.05 + CUT_LASTS, t)
	var drawn := between(LAND - 0.05, LAND, t)
	var from := _place(1.5, -CUT * 0.7, 2.5)
	for i in _cut.size():
		_lay(_cut[i], from, from.lerp(_place(1.5, CUT, 0.9), drawn), (0.9 - 0.6 * i) * _size * (1.0 - hung) * float(hung > 0.0))
	_light.position = grip.lerp(point, 0.6) + Vector3.UP * 0.3 * _size
	_heat = 2.0 + 6.0 * alight
	if _since >= 0.0:
		_ground.set_shader_parameter(&"reach", 0.3 + 0.5 * _out(0.4))
		_ground.set_shader_parameter(&"wave", _out(0.45) if _since < 0.45 else -1.0)
		_ground.set_shader_parameter(&"strength", clampf(1.4 - _since * 0.8, 0.0, 1.0))


func _burst() -> void:
	var ahead := _ahead()
	_sound(&"inf_swing_heavy")
	_sound(&"inf_blast")
	for up: float in [1.2, 1.7]:
		InfernoFx.arc(self, _at(0.2, 0.0, up), atan2(ahead.x, ahead.z), (4.6 - up) * _size, _color, 230.0, 0.16)
	Fx.flash(self, _at(1.2, 0.0, 1.6), _color.lerp(Color.WHITE, 0.55), 3.6 * _size, 0.2)
	Fx.ring(self, global_position, 5.0 * _size, _color, 0.4)
	_jet(_place(1.0, 0.0, 1.5), (-_left() + Vector3.UP * 0.3).normalized(), 46, 7.0, 15.0, 26.0)
	_split(_place(1.4, 0.0, 0.0), 2.6, 1.8)
	_dust(26, 9.0)


func _light_up() -> void:
	var point := _held("hand_R", POINT)
	_boom(STYLE)
	Fx.flash(self, global_position + point, _color.lerp(Color.WHITE, 0.55), 2.8 * _size, 0.22)
	Fx.ring(self, global_position, 4.2 * _size, _color, 0.4)
	_jet(point, Vector3.UP, 26, 3.0, 8.0, 50.0)
