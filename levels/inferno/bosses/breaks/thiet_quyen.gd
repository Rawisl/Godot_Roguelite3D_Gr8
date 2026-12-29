extends "res://levels/inferno/bosses/breaks/inferno_break.gd"
## Thiết Quyền: it cracks its own shell. It rears up and clashes its iron fists together, sparks flying
## off each shock; the third splits the slab of rock on its back and throws the pieces out behind it,
## and it comes down on its knuckles hard enough to break the ground.

const STYLE := &"thiet_quyen"
const BURST := 2.25
const SHOT := {"from": 24.0, "to": 8.0, "drift": -6.0, "pitch": [6.0, -2.0, -8.0], "shown": [7.6, 6.0, 8.6],
		"focus": 1.7, "rise": 0.3, "lean": 0.0, "build": 0.95, "crawl": 0.4, "snap": 1.6, "after": 0.75,
		"hitstop": 0.16, "hold": 1.5, "kicks": [0.44, 0.645], "again": [0.98],
		"angles": [
			# Nearly before it: the two fists closing on the middle of the picture.
			{"face": 14.0},
			# Off its other shoulder, where the gap between them is seen to shut.
			{"from": -34.0, "to": -22.0, "drift": -6.0, "pitch": [8.0, -4.0, -8.0], "shown": [7.8, 6.2, 8.8], "face": -2.0},
			# Down from above its right, coming round and lower as it winds up.
			{"from": -20.0, "to": 30.0, "drift": 10.0, "pitch": [18.0, 2.0, -6.0], "shown": [8.2, 6.4, 8.8], "face": 34.0},
		]}
## Seconds into the clip of the two clashes before the third, and of its landing.
const CLASHES: Array[float] = [0.98, 1.45]
const LANDS := 2.86

var _ground: ShaderMaterial


func _build() -> void:
	_ground = _floor(11.0)
	_ground.set_shader_parameter(&"strength", 0.0)


## Between the two fists.
func _meeting() -> Vector3:
	return (_bone("hand_L", Vector3(0.5, 2.1, 1.6)) + _bone("hand_R", Vector3(-0.5, 2.1, 1.6))) * 0.5


## Sparks out of a clash, up, down and to both sides of the fists.
func _clash(at: Vector3, count: int, hard: float) -> void:
	var side := _left()
	for way: Vector3 in [side, -side, Vector3.UP]:
		_jet(at, (way + _ahead() * 0.45).normalized(), count, 4.0 * hard, 9.0 * hard, 30.0)
	Fx.flash(self, global_position + at + _ahead() * 0.3, _color.lerp(Color.WHITE, 0.6), 2.4 * hard * _size, 0.16)


func _tick_charge(_delta: float) -> void:
	var meet := _meeting()
	_light.position = meet + _ahead() * 0.5 * _size
	for i in CLASHES.size():
		if _passed(CLASHES[i]):
			_clash(meet, 12 + 6 * i, 0.75 + 0.2 * i)
			Fx.ring(self, global_position, (2.6 + i) * _size, _color, 0.35)
			_dust(12 + 6 * i, 5.0 + 2.0 * i)
	_ground.set_shader_parameter(&"reach", 0.3 * _charge)
	_ground.set_shader_parameter(&"strength", 0.6 * _charge)


func _burst() -> void:
	var back := _chest() - _ahead() * 0.6 * _size
	_clash(_meeting(), 26, 1.35)
	Fx.ring(self, global_position, 6.0 * _size, _color, 0.5)
	# The slab goes off its back, away from the fists.
	var count := 6 if lean else 12
	for i in count:
		var slab := _chunk(Vector3(0.5, 0.2, 0.42) * randf_range(0.6, 1.2), Color("5c5863"), 0.1)
		(slab.node as Node3D).position = back + _left() * randf_range(-0.6, 0.6) * _size
		_throw(slab, -_ahead() * randf_range(2.0, 6.0) + _left() * randf_range(-3.5, 3.5) + Vector3.UP * randf_range(4.0, 9.0))
	_dust(30, 10.0)
	_split(Vector3.ZERO, 3.2)
	_smoke(back, 0.8, 8)


func _tick_burst(_delta: float) -> void:
	_light.position = _meeting() + _ahead() * 0.5 * _size
	if _passed(LANDS):
		for hand: String in ["hand_L", "hand_R"]:
			var at := _bone(hand, Vector3.ZERO)
			_split(at, 2.0)
			Fx.ring(self, global_position + Vector3(at.x, 0.0, at.z), 2.6 * _size, _color, 0.4)
		_dust(34, 9.0)
	_ground.set_shader_parameter(&"reach", 0.3 + 0.6 * _out(0.5))
	_ground.set_shader_parameter(&"wave", _out(0.5) if _since < 0.5 else -1.0)
	_ground.set_shader_parameter(&"strength", clampf(1.6 - _since * 0.8, 0.0, 1.0))
