extends "res://levels/inferno/bosses/breaks/inferno_break.gd"
## Hỏa Sơn: the mountain erupts. It drives its fists into the ground to brace itself; the ground
## shivers and the crater smokes harder and harder, then blows a column of fire and throws up rock that
## comes down all round, the kick of it hammering the giant down.

const STYLE := &"hoa_son"
const BURST := 2.3
const SHOT := {"from": 30.0, "to": 10.0, "drift": -6.0, "pitch": [2.0, -8.0, -12.0], "shown": [9.2, 7.8, 11.4],
		"focus": 2.6, "rise": 0.9, "lean": 0.0, "build": 0.95, "crawl": 0.45, "snap": 1.4, "after": 0.7,
		"hitstop": 0.2, "hold": 1.7, "kicks": [0.46, 0.8, 0.93], "again": [0.75],
		"angles": [
			# From low before it: the fists in the ground, the crater over its head.
			{"face": 15.0},
			# Low before it, the mountain standing over the head: from its other side the shoulder hides the face.
			{"from": -14.0, "to": -4.0, "drift": -6.0, "pitch": [2.0, -5.0, -8.0], "shown": [8.6, 7.2, 10.2], "face": 0.0},
			# Lower, off its first side, looking up the column as it goes.
			{"from": 60.0, "to": 48.0, "drift": 6.0, "pitch": [0.0, -12.0, -17.0], "shown": [9.2, 7.6, 12.0],
					"face": 36.0, "rise": 1.3},
		]}
## The mouth of the crater, on the model at rest.
const CRATER := Vector3(0.23, 4.7, -0.05)
## Seconds into the clip the fists strike the ground.
const FISTS := 1.05
## Lumps of rock the eruption throws.
const BOMBS := 9

var _ground: ShaderMaterial
var _spit: CPUParticles3D
var _column: Array[MeshInstance3D] = []
var _bombs: Array[Dictionary] = []
var _pebbles: Array[Dictionary] = []
var _landed := false


func _build() -> void:
	_ground = _floor(14.0)
	_ground.set_shader_parameter(&"strength", 0.0)
	_spit = _spray(20, 0.13, Vector3.UP, 26.0, 2.0, 5.5, 9.0, 0.9)
	_column = _tongues(8)
	var stone := {"mesh": InfernoFx.rock_mesh(), "material": InfernoFx.stone_material(), "basis": Basis(),
			"longest": 1.0}
	for i in (BOMBS / 2 if lean else BOMBS):
		var bomb := _piece(stone, randf_range(0.35, 0.7))
		(bomb.node as Node3D).visible = false
		_bombs.append(bomb)
	for i in 12:
		var pebble := _piece(stone, randf_range(0.1, 0.22))
		var turn := randf() * TAU
		pebble.at = Vector3(cos(turn), 0.0, sin(turn)) * randf_range(1.8, 3.8) * _size
		(pebble.node as Node3D).visible = false
		_pebbles.append(pebble)


func _tick_charge(delta: float) -> void:
	var mouth := _held("crater", CRATER)
	_spit.position = mouth
	_spit.emitting = _charge > 0.45
	_light.position = mouth + Vector3.UP * 0.4 * _size
	_light.light_energy = 5.0 * _charge * _charge
	if _passed(FISTS):
		for hand: String in ["hand_L", "hand_R"]:
			var at := _bone(hand, Vector3.ZERO)
			_split(at, 1.8, 2.6)
			Fx.ring(self, global_position + Vector3(at.x, 0.0, at.z), 2.0 * _size, _color, 0.35)
		_dust(22, 6.0)
	if _charge > 0.2 and _due(delta, lerpf(0.4, 0.12, _charge)):
		_smoke(mouth + Vector3.UP * 0.5 * _size, 0.35 + 0.5 * _charge, 4)
	# The ground shivers: pebbles hop higher as the mountain fills.
	for i in _pebbles.size():
		var pebble := _pebbles[i]
		var node := pebble.node as Node3D
		node.visible = _charge > 0.4
		node.scale = Vector3.ONE * pebble.size * _size
		var hop := absf(sin(_time * (9.0 + i % 4) + i)) * 0.7 * smoothstep(0.4, 1.0, _charge)
		node.position = (pebble.at as Vector3) + Vector3.UP * (0.08 + hop) * _size
	_ground.set_shader_parameter(&"reach", 0.4 * _charge)
	_ground.set_shader_parameter(&"strength", 0.7 * _charge)


func _burst() -> void:
	var mouth := _held("crater", CRATER)
	_spit.emitting = false
	Fx.flash(self, global_position + mouth + Vector3.UP * 0.6, _color.lerp(Color.WHITE, 0.55), 5.0 * _size, 0.3)
	Fx.ring(self, global_position, 6.0 * _size, _color, 0.55)
	_jet(mouth, Vector3.UP, 60, 9.0, 19.0, 17.0)
	for i in _bombs.size():
		var bomb := _bombs[i]
		(bomb.node as Node3D).position = mouth
		var turn := TAU * (i + randf() * 0.4) / _bombs.size()
		_throw(bomb, Vector3(cos(turn), 0.0, sin(turn)) * randf_range(1.8, 4.2) + Vector3.UP * randf_range(7.0, 11.0))
	for pebble in _pebbles:
		_throw(pebble, (pebble.at as Vector3).normalized() * randf_range(1.5, 3.5) + Vector3.UP * randf_range(3.0, 6.0))
	_dust(46, 12.0)
	_split(Vector3.ZERO, 3.6, 2.4)
	_smoke(mouth + Vector3.UP * 1.2 * _size, 1.3, 14)


func _tick_burst(delta: float) -> void:
	var mouth := _held("crater", CRATER)
	var blow := clampf(1.0 - (_since - 0.35) / 0.9, 0.0, 1.0) * clampf(_since / 0.06, 0.0, 1.0)
	for i in _column.size():
		var u := fposmod(_since * 1.9 + float(i) / _column.size(), 1.0)
		var lean_to := Vector3(sin(i * 2.4), 0.0, cos(i * 2.4)) * 0.22
		_burn(_column[i], mouth + (Vector3.UP * u * 3.4 + lean_to * u * 2.0) * _size, Vector3.UP + lean_to,
				blow * (1.4 - 0.6 * u), blow * 2.2)
	_light.position = mouth + Vector3.UP * 1.0 * _size
	if _since < 1.6 and _due(delta, 0.2):
		_smoke(mouth + Vector3.UP * (1.0 + _since) * _size, 0.8, 5)
	if not _landed and _since >= 1.0:
		_landed = true
		for bomb in _bombs:
			var at := (bomb.node as Node3D).position
			InfernoFx.embers(self, global_position + Vector3(at.x, 0.15, at.z), 6, 3.0)
	_ground.set_shader_parameter(&"reach", 0.4 + 0.6 * _out(0.6))
	_ground.set_shader_parameter(&"wave", _out(0.6) if _since < 0.6 else -1.0)
	_ground.set_shader_parameter(&"strength", clampf(1.9 - _since * 0.85, 0.0, 1.0))
