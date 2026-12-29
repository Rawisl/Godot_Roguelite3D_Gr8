extends "res://levels/inferno/bosses/entrances/inferno_entrance.gd"
## Vạc Lửa is thrown down on the field: it falls out of the sky red hot, trailing fire, lands fist first in a
## splash of molten slag, and its furnace door coughs a jet of flame.

const STYLE := &"vac_lua"
const TITLE := "res://ui/screens/bulwark_intro/inferno/vac_lua_title.png"
const SHOT := {"from": -62.0, "to": -34.0, "drift": 9.0, "pitch": [-2.0, -5.0, -6.0], "shown": [15.0, 10.0, 6.6],
		"focus": [6.4, 2.4, 1.7], "kicks": [], "again": [0.55], "clear": 3.0, "shade": 0.6}
const ACTS := [[0.6, &"nen", 0.6, 0.91], [LAND, &"nen", 0.91, 1.09], [1.02, &"nen", 1.09, 1.35],
		[1.3, &"no_lo", 1.45, 1.9], [1.95, &"no_lo", 1.9, 2.25], [TOTAL, &"idle", 0.0, 0.4]]
## The middle of the furnace door, on the model at rest.
const DOOR := Vector3(0.26, 1.52, 0.38)
const DROP := 14.0
## The door gives.
const COUGHS := LAND + 0.55

var _ground: ShaderMaterial
var _trail: CPUParticles3D
var _flames: Array[MeshInstance3D] = []


func _build() -> void:
	_ground = _floor(11.0)
	_ground.set_shader_parameter(&"strength", 0.0)
	_trail = _spray(90, 0.42, Vector3.UP, 30.0, 1.0, 5.0, -3.0, 0.7)
	_trail.emitting = true
	_flames = _tongues(10)
	_sound(&"inf_flame_cast")
	cue(COUGHS, _cough)


func place(t: float) -> Transform3D:
	var u := between(0.0, LAND, t)
	# It tumbles forward as it falls and is square again as it lands.
	return Transform3D(Basis(Vector3.RIGHT, -0.5 * (1.0 - u)), Vector3(0.0, DROP * (1.0 - pow(u, 1.35)), 0.0))


func _each(t: float) -> void:
	var chest := _bone("chest", Vector3(0.0, 2.0, 0.0))
	if t < LAND:
		_heat = 7.0
		_light.position = chest
		_trail.position = chest
		# Fire torn off it upward by the fall.
		for i in _flames.size():
			var round_it := Vector3(cos(i * 2.4), 0.0, sin(i * 2.4)) * 0.75 * _size
			_burn(_flames[i], chest + round_it + Vector3.DOWN * 0.4, Vector3.UP + round_it * 0.12, 1.1, 2.2 + 0.6 * (i % 3))
		return
	_trail.emitting = false
	var door := _held("grate", DOOR)
	var out := _ahead()
	var blow := between(COUGHS - 0.04, COUGHS + 0.04, t) * (1.0 - between(COUGHS + 0.45, COUGHS + 0.9, t))
	for i in _flames.size():
		var u := fposmod(t * 2.6 + float(i) / _flames.size(), 1.0)
		var way := (out + Vector3.UP * (0.1 + 0.5 * u) + _left() * sin(i * 2.4) * 0.35).normalized()
		_burn(_flames[i], door + way * u * 1.6 * _size, way, blow * (0.6 + u), blow * 1.9)
	_light.position = door + out * 0.9 * _size
	_heat = 3.0 + 6.0 * blow + 5.0 * (1.0 - between(LAND, LAND + 0.4, t))
	_ground.set_shader_parameter(&"reach", 0.35 + 0.6 * _out(0.4))
	_ground.set_shader_parameter(&"wave", _out(0.5) if _since < 0.5 else -1.0)
	_ground.set_shader_parameter(&"strength", clampf(1.7 - _since * 0.8, 0.0, 1.0))


func _burst() -> void:
	_boom(STYLE)
	_sound(&"inf_slam")
	Fx.flash(self, _at(0.6, 0.0, 0.8), _color.lerp(Color.WHITE, 0.55), 4.6 * _size, 0.24)
	Fx.ring(self, global_position, 6.0 * _size, _color, 0.5)
	InfernoFx.fire_floor(self, global_position, 3.4 * _size, 1.8)
	_split(Vector3.ZERO, 4.2, 2.2)
	# Slag splashed out of the hole it makes.
	_jet(_place(0.5, 0.0, 0.3), Vector3.UP, 46, 6.0, 13.0, 62.0)
	InfernoFx.rocks(self, _at(0.0, 0.0, 0.3), some(16), 4.6 * _size, 0.3 * _size, global_position.y)
	_dust(34, 11.0)


func _cough() -> void:
	var door := _held("grate", DOOR)
	_sound(&"inf_blast")
	Fx.flash(self, global_position + door + _ahead() * 0.5, _color.lerp(Color.WHITE, 0.6), 3.0 * _size, 0.22)
	_jet(door, (_ahead() + Vector3.UP * 0.25).normalized(), 40, 6.0, 13.0, 22.0)
	_smoke(door + Vector3.UP * 1.0 * _size, 0.8, 10)
