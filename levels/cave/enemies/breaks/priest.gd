extends "res://levels/cave/enemies/break_fx.gd"
## Chủ Tế: a rite. A circle of soul fire lights about it and skulls climb out of the floor, winding
## up round it; at the burst a column of fire stands on it, the fire runs out along the floor and the
## skulls scatter.

const SKULLS := 12
const CANDLES := 14
const RING_FLAMES := 28
const PILLAR_HEIGHT := 16.0

var _skulls: Array[Dictionary] = []
var _candles: Array[MeshInstance3D] = []
var _circles: Array[MeshInstance3D] = []
var _ring: Array[MeshInstance3D] = []
var _pillars: Array[MeshInstance3D] = []


func _build() -> void:
	var kit := Pieces.kit(&"priest", _boss, _color)
	var flame := _flame_mesh()
	for i in SKULLS:
		var entry := kit[i % kit.size()]
		var skull := _piece(entry, randf_range(0.75, 1.15))
		skull.turn = TAU * i / SKULLS
		skull.late = 0.55 * i / SKULLS
		(skull.node as Node3D).scale = Vector3.ZERO
		if entry.get("wisp", false):
			skull.wisp = _add(flame, _glow(_color))
			(skull.wisp as Node3D).scale = Vector3.ZERO
		_skulls.append(skull)
	for radius: float in [2.3, 3.6]:
		var line := TorusMesh.new()
		line.inner_radius = radius - 0.07
		line.outer_radius = radius + 0.02
		line.rings = 7 if radius < 3.0 else 64
		line.ring_segments = 3
		var circle := _add(line, _glow(_color, false))
		circle.position.y = 0.07
		circle.scale = Vector3.ZERO
		_circles.append(circle)
	for i in CANDLES:
		var candle := _add(flame, _glow(_color))
		var turn := TAU * i / CANDLES
		candle.position = Vector3(cos(turn), 0.0, sin(turn)) * 3.6 * _size
		candle.scale = Vector3.ZERO
		_candles.append(candle)


func _tick_charge(_delta: float) -> void:
	var lit := smoothstep(0.0, 0.3, _charge)
	for i in _circles.size():
		_circles[i].scale = Vector3.ONE * _size * _pop(_charge / 0.25)
		_circles[i].rotation.y = _time * (0.9 if i == 0 else -0.5)
	for i in _candles.size():
		var flicker := 0.8 + 0.3 * sin(_time * 17.0 + i * 2.1)
		_candles[i].scale = Vector3(1.0, (0.5 + 1.1 * _charge) * flicker, 1.0) * _size * lit
	for skull in _skulls:
		var node := skull.node as Node3D
		var up: float = clampf((_charge - skull.late) / 0.45, 0.0, 1.0)
		var turn: float = skull.turn + _time * (0.8 + 2.4 * _charge)
		var radius := lerpf(3.3, 1.9, up) * _size
		node.position = Vector3(cos(turn) * radius, (up * 4.2 - 0.3) * _size, sin(turn) * radius)
		node.rotation = Vector3(sin(_time * 4.0 + skull.turn) * 0.2, atan2(cos(turn), sin(turn)), 0.0)
		node.scale = Vector3.ONE * skull.size * _size * clampf(up * 5.0, 0.0, 1.0)
		if skull.wisp != null:
			# Trailing back along the way round, and down the way up.
			_stream(skull, Vector3(sin(turn), -0.35, -cos(turn)).normalized())


func _burst() -> void:
	for skull in _skulls:
		var node := skull.node as Node3D
		var out := Vector3(node.position.x, 0.0, node.position.z).normalized()
		skull.gravity = 3.0
		skull.spin = Vector3.ZERO
		_throw(skull, out * randf_range(8.0, 12.0) + Vector3.UP * randf_range(0.0, 4.0))
	var tube := CylinderMesh.new()
	tube.top_radius = 1.0
	tube.bottom_radius = 1.0
	tube.height = PILLAR_HEIGHT
	tube.radial_segments = 24
	tube.rings = 1
	tube.cap_top = false
	tube.cap_bottom = false
	for i in 2:
		var material := _shader(PILLAR)
		material.set_shader_parameter(&"core", 1.0 if i == 0 else 0.0)
		var pillar := _add(tube, material)
		pillar.position.y = PILLAR_HEIGHT * 0.5
		pillar.scale = Vector3.ZERO
		_pillars.append(pillar)
	var flame := _flame_mesh()
	var fire := _glow(_color)
	for i in RING_FLAMES:
		_ring.append(_add(flame, fire))
	_sparks(Vector3.UP * _size, 80, 2.4, 1.0, 4.0)


func _tick_burst(_delta: float) -> void:
	var width := (0.35 + 0.65 * clampf(_since / 0.08, 0.0, 1.0)) * (1.0 - smoothstep(0.4, 1.5, _since))
	for i in _pillars.size():
		var thick: float = [0.6, 1.6][i]
		var throb := 1.0 + 0.08 * sin(_time * 38.0 + i)
		_pillars[i].scale = Vector3(width * thick * throb, 1.0, width * thick * throb) * _size
		(_pillars[i].material_override as ShaderMaterial).set_shader_parameter(&"strength",
				clampf(width * 1.3, 0.0, 1.0))
	var run := _out(0.8)
	var tall := (1.0 - smoothstep(0.3, 1.1, _since)) * 2.4
	for i in _ring.size():
		var turn := TAU * i / _ring.size()
		_ring[i].position = Vector3(cos(turn), 0.0, sin(turn)) * lerpf(1.0, 8.0, run) * _size
		_ring[i].scale = Vector3(1.6, tall * (0.8 + 0.3 * sin(_time * 21.0 + i * 1.9)), 1.6) * _size
	var gone := clampf(1.0 - _since / 0.5, 0.0, 1.0)
	for circle in _circles:
		circle.scale = Vector3.ONE * (1.0 + 0.6 * _out(0.5)) * _size
		(circle.material_override as StandardMaterial3D).albedo_color.a = gone
	for candle in _candles:
		candle.scale = Vector3(1.0, 3.0 * gone, 1.0) * _size
