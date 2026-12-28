extends "res://levels/inferno/bosses/breaks/inferno_break.gd"
## Vạc Lửa: its furnace overheats. It claps both hands over the door; three times the belly swells and
## fire coughs out between the bars, and the fourth blows the door open: a jet of flame out of the
## kiln and shards of its fired clay off its shoulders.

const STYLE := &"vac_lua"
const BURST := 2.1
const SHOT := {"from": 38.0, "to": 14.0, "drift": -6.0, "pitch": [4.0, -6.0, -8.0], "shown": [6.8, 5.4, 7.6],
		"focus": 1.7, "rise": 0.4, "lean": 0.0, "build": 0.95, "crawl": 0.45, "snap": 1.5, "after": 0.75,
		"hitstop": 0.14, "hold": 1.5, "kicks": [0.38, 0.59, 0.91], "again": [],
		"angles": [
			# Three-quarters, low: the door full on.
			{"face": 18.0},
			# Off its other shoulder, a little over it: a hand on the near side of the door, the other past it.
			{"from": -36.0, "to": -24.0, "drift": -6.0, "pitch": [10.0, -2.0, -6.0], "shown": [7.2, 5.6, 7.8], "face": -15.0},
			# Off the first, from higher and tipped, down into the door as it is torn open.
			{"from": 42.0, "to": 24.0, "drift": 6.0, "pitch": [14.0, 6.0, 0.0], "shown": [7.2, 5.8, 8.2], "face": 28.0,
					"lean": 4.0},
		]}
## The middle of the furnace door, on the model at rest.
const DOOR := Vector3(0.26, 1.52, 0.38)
## Seconds into the clip the belly is full: tools/art/boss_breaks.py.
const BREATHS: Array[float] = [0.8, 1.25, 1.92]

var _ground: ShaderMaterial
var _leak: CPUParticles3D
var _flames: Array[MeshInstance3D] = []


func _build() -> void:
	_ground = _floor(9.0)
	_ground.set_shader_parameter(&"strength", 0.0)
	_leak = _spray(22, 0.09, Vector3.UP, 55.0, 0.8, 2.6, 5.0)
	_flames = _tongues(7)


func _tick_charge(_delta: float) -> void:
	var door := _held("grate", DOOR)
	var out := _ahead()
	_leak.position = door + out * 0.1
	_leak.direction = (out * 0.6 + Vector3.UP).normalized()
	_leak.emitting = _charge > 0.3
	_light.position = door + out * 0.7 * _size
	_light.light_energy = 4.5 * _charge * _charge
	for breath in BREATHS:
		if _passed(breath):
			_jet(door, (out + Vector3.UP * 0.6).normalized(), 14, 2.0, 5.5, 38.0)
			_smoke(door + Vector3.UP * 0.9 * _size, 0.5, 6)
	# Little tongues licking out between the bars as it strains to hold them.
	var strain := smoothstep(0.55, 1.0, _charge)
	for i in _flames.size():
		var across := _left() * (float(i) / maxf(1.0, _flames.size() - 1.0) - 0.5) * 0.6 * _size
		var lick := maxf(0.0, sin(_time * 17.0 + i * 2.1))
		_burn(_flames[i], door + across, out + Vector3.UP * 1.4, 0.35 * strain, 0.75 * strain * lick)
	_ground.set_shader_parameter(&"reach", 0.3 * _charge)
	_ground.set_shader_parameter(&"strength", 0.5 * _charge)


func _burst() -> void:
	var door := _held("grate", DOOR)
	var out := _ahead()
	Fx.flash(self, global_position + door + out * 0.6, _color.lerp(Color.WHITE, 0.6), 3.4 * _size, 0.24)
	Fx.ring(self, global_position, 4.4 * _size, _color, 0.45)
	_jet(door, (out + Vector3.UP * 0.22).normalized(), 44, 6.0, 14.0, 20.0)
	_scatter(12, _chest(), Vector3(0.3, 0.16, 0.26), Color("8a4a2a"), 6.0, 6.5, 0.1)
	_dust(28, 9.0)
	_split(out * 1.3 * _size, 2.6)
	_smoke(door + out * 1.6 * _size, 1.1, 10)


func _tick_burst(_delta: float) -> void:
	var door := _held("grate", DOOR)
	var out := _ahead()
	var blow := clampf(1.0 - _since / 1.0, 0.0, 1.0)
	for i in _flames.size():
		var u := fposmod(_since * 2.4 + float(i) / _flames.size(), 1.0)
		var way := (out + Vector3.UP * (0.15 + 0.55 * u) + _left() * sin(i * 2.4) * 0.3).normalized()
		_burn(_flames[i], door + way * u * 1.7 * _size, way, blow * (0.55 + u), blow * 1.9)
	_leak.position = door
	_leak.emitting = _since < 1.7
	_light.position = door + out * 0.9 * _size
	_ground.set_shader_parameter(&"reach", 0.3 + 0.6 * _out(0.5))
	_ground.set_shader_parameter(&"wave", _out(0.5) if _since < 0.5 else -1.0)
	_ground.set_shader_parameter(&"strength", clampf(1.6 - _since * 0.8, 0.0, 1.0))
