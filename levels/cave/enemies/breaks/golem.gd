extends "res://levels/cave/enemies/break_fx.gd"
## Băng Thạch: the earth answers it. The floor splits, teeth of stone push up round it one after
## another and pebbles jump; the burst throws them and sends two more rings of teeth running out.

const TEETH := 13
const PEBBLES := 18
## The later rings: metres out, how many teeth, seconds after the burst.
const WAVES := [[4.7, 17, 0.08], [6.3, 22, 0.24]]

var _ground: ShaderMaterial
var _kit: Array[Dictionary]
var _teeth: Array[Dictionary] = []
var _pebbles: Array[Dictionary] = []
var _rings: Array[Dictionary] = []


func _build() -> void:
	_kit = Pieces.kit(&"golem", _boss, _color)
	_ground = _floor(13.0)
	for i in TEETH:
		var tooth := _tooth(i, TAU * i / TEETH + randf_range(-0.1, 0.1), 3.1 + randf_range(-0.25, 0.25),
				randf_range(0.8, 1.7))
		tooth.late = 0.05 + 0.72 * i / TEETH
		_teeth.append(tooth)
	for i in PEBBLES:
		var pebble := _piece(_kit[_kit.size() - 1 - i % 2], randf_range(0.3, 0.65))
		var turn := randf() * TAU
		pebble.at = Vector3(cos(turn), 0.0, sin(turn)) * randf_range(1.1, 4.6) * _size
		(pebble.node as Node3D).scale = Vector3.ZERO
		_pebbles.append(pebble)


## A stone stood on end and leaning out, hidden under the floor until raised.
func _tooth(i: int, turn: float, radius: float, height: float) -> Dictionary:
	var tooth := _piece(_kit[i % mini(4, _kit.size())], 1.0, Vector3(1.15, height * 2.6, 1.15))
	var out := Vector3(cos(turn), 0.0, sin(turn))
	var node := tooth.node as Node3D
	node.basis = Basis(out.cross(Vector3.DOWN).normalized(), randf_range(0.2, 0.42)) * Basis(Vector3.UP, randf() * TAU)
	node.visible = false
	tooth.out = out
	tooth.at = out * radius * _size
	tooth.height = height
	return tooth


## Stands a tooth up out of the floor; up may run past 1 as it overshoots.
func _raise(tooth: Dictionary, up: float) -> void:
	var node := tooth.node as Node3D
	node.visible = up > 0.01
	node.scale = (tooth.shape as Vector3) * _size
	node.position = (tooth.at as Vector3) + Vector3.UP * (up - 1.0) * tooth.height * 1.1 * _size


func _tick_charge(_delta: float) -> void:
	_ground.set_shader_parameter(&"reach", smoothstep(0.0, 1.0, _charge) * 0.85)
	_ground.set_shader_parameter(&"strength", 0.4 + 0.6 * _charge + 0.1 * sin(_time * (8.0 + 18.0 * _charge)))
	for tooth in _teeth:
		var up: float = (_charge - tooth.late) / 0.16
		if up > 0.0:
			_raise(tooth, _pop(up))
	for i in _pebbles.size():
		var pebble := _pebbles[i]
		var node := pebble.node as Node3D
		var hop := absf(sin(_time * (7.0 + i % 4) + i)) * 0.7 * _charge * _charge
		node.position = (pebble.at as Vector3) + Vector3.UP * (0.12 + hop) * _size
		node.rotation = (pebble.spin as Vector3) * hop * 4.0
		node.scale = Vector3.ONE * pebble.size * _size * clampf(_charge * 3.0, 0.0, 1.0)


func _burst() -> void:
	for tooth in _teeth:
		(tooth.node as Node3D).position.y += 0.4 * _size
		_throw(tooth, (tooth.out as Vector3) * randf_range(6.0, 9.0) + Vector3.UP * randf_range(3.0, 7.0))
	for pebble in _pebbles:
		_throw(pebble, (pebble.at as Vector3).normalized() * randf_range(4.0, 8.0) + Vector3.UP * randf_range(5.0, 10.0))
	for wave: Array in WAVES:
		for i in int(wave[1]):
			var tooth := _tooth(i, TAU * i / wave[1] + randf_range(-0.07, 0.07), wave[0], randf_range(0.6, 1.2))
			tooth.when = wave[2]
			_rings.append(tooth)
	_dust(52, 12.0)


func _tick_burst(_delta: float) -> void:
	var wave := _out(0.55)
	_ground.set_shader_parameter(&"reach", 0.85 + 0.15 * wave)
	_ground.set_shader_parameter(&"wave", wave if _since < 0.55 else -1.0)
	_ground.set_shader_parameter(&"strength", clampf(1.6 - _since * 0.8, 0.0, 1.0))
	for tooth in _rings:
		var since: float = _since - tooth.when
		if since < 0.0:
			continue
		# Up with a jolt, stands, and sinks.
		_raise(tooth, _pop(since / 0.14) - smoothstep(0.55, 1.3, since))
