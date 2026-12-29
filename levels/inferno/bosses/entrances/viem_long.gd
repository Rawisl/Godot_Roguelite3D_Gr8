extends "res://levels/inferno/bosses/entrances/inferno_entrance.gd"
## Viêm Long stoops out of the sky trailing fire, throws its wings open over the field so that the ground is
## blown bare under it, and roars. The fight takes it on from there, on the wing (dragon_fight_moves.gd _arrive).

const STYLE := &"viem_long_rise"
const TITLE := "res://ui/screens/bulwark_intro/inferno/viem_long_title.png"
## Metres over the ground that its fight has it as it comes: HOVER in dragon_fight_moves.gd.
const ALOFT := 3.6
const SHOT := {"from": 42.0, "to": 20.0, "drift": -10.0, "pitch": [-14.0, -10.0, -8.0], "shown": [18.0, 13.0, 9.4],
		"focus": [4.6, 0.2, 1.7], "kicks": [], "again": [0.62], "clear": 5.0, "shade": 0.5, "aloft": ALOFT}
const ACTS := [[0.52, &"fly", 0.55, 1.05], [LAND, &"land", 0.0, 0.2], [1.1, &"land", 0.2, 0.6],
		[ROARS, &"sky_roar", 0.8, 1.3], [2.05, &"sky_roar", 1.3, 2.1], [TOTAL, &"fly", 0.0, 0.35]]
## Where it stoops from, to its left, up and behind it.
const FROM := Vector3(-9.0, 15.0, -24.0)
const ROARS := LAND + 0.6

var _trail: CPUParticles3D
var _flames: Array[MeshInstance3D] = []
var _ground: ShaderMaterial


func _build() -> void:
	_ground = _floor(16.0)
	_ground.set_shader_parameter(&"strength", 0.0)
	(get_child(-1) as Node3D).position.y -= ALOFT
	_trail = _spray(130, 0.55, Vector3.UP, 180.0, 0.4, 2.6, -1.0, 0.8)
	_trail.emitting = true
	_flames = _tongues(9)
	_sound(&"inf_wasp_dive")
	_sound(&"inf_flame_cast")
	cue(ROARS, _roar)
	for i in 4:
		cue(ROARS + 0.1 + 0.13 * i, _ripple.bind(i))


func place(t: float) -> Transform3D:
	var u := between(0.0, LAND, t)
	var left := pow(1.0 - u, 1.7)
	# It goes a little under its place and is lifted back by its wings.
	var sag := -1.1 * sin(PI * between(0.5, 1.15, t))
	var pitch := lerpf(0.65, 0.0, smoothstep(0.45, 1.0, u)) - 0.22 * sin(PI * between(0.6, 1.2, t))
	var roll := 0.5 * (1.0 - smoothstep(0.3, 1.0, u))
	return Transform3D(Basis(Vector3.RIGHT, pitch) * Basis(Vector3.BACK, roll), FROM * left + Vector3.UP * sag)


func _each(t: float) -> void:
	var chest := _bone("chest", Vector3(0.0, 1.5, 0.0))
	_trail.position = chest
	_trail.emitting = t < LAND + 0.1
	_light.position = chest + _ahead() * 2.0
	var stoop := 1.0 - between(LAND - 0.12, LAND + 0.05, t)
	var roar := between(ROARS, ROARS + 0.08, t) * (1.0 - between(ROARS + 0.5, ROARS + 0.8, t))
	_heat = 5.0 + 5.0 * roar
	var head := _bone("head", Vector3(0.0, 2.5, 1.0))
	var way := (head - _bone("neck", _bone("chest", Vector3.UP))).normalized()
	for i in _flames.size():
		if stoop > 0.0:
			# Fire streaming off its back as it comes down.
			var off := (_boss.global_basis * FROM).normalized()
			var side := Vector3(cos(i * 2.4), sin(i * 2.4), 0.0) * 0.6
			_burn(_flames[i], chest + side, off + side * 0.15, 1.7 * stoop, (3.6 + 0.8 * (i % 3)) * stoop)
		else:
			var u := fposmod(t * 2.6 + float(i) / _flames.size(), 1.0)
			var out := (way + Vector3.UP * 0.5 + Vector3(sin(i * 2.4), 0.0, cos(i * 2.4)) * 0.2).normalized()
			_burn(_flames[i], head + out * (0.4 + u * 2.2), out, roar * (0.4 + 0.8 * u), roar * 1.9)
	if _since >= 0.0:
		_ground.set_shader_parameter(&"reach", 0.3 + 0.7 * _out(0.6))
		_ground.set_shader_parameter(&"wave", _out(0.7) if _since < 0.7 else -1.0)
		_ground.set_shader_parameter(&"strength", clampf(1.6 - _since * 0.8, 0.0, 1.0))


## The ground under it.
func _under() -> Vector3:
	return global_position + Vector3.DOWN * ALOFT


func _burst() -> void:
	_sound(&"inf_blast")
	_sound(&"inf_swing_heavy")
	Fx.flash(self, global_position + _bone("chest", Vector3.UP), _color.lerp(Color.WHITE, 0.4), 4.0, 0.22)
	Fx.ring(self, _under(), 9.0, _color, 0.55)
	Fx.ring(self, _under(), 6.0, _color.darkened(0.2), 0.45)
	InfernoFx.dust(self, _under(), 4.6, some(40))
	InfernoFx.embers(self, _under() + Vector3.UP * 0.4, some(46), 11.0)
	InfernoFx.rocks(self, _under() + Vector3.UP * 0.3, some(14), 6.0, 0.24, _under().y, 0.8)


func _roar() -> void:
	var head := _bone("head", Vector3(0.0, 2.5, 1.0))
	_boom(STYLE)
	Fx.flash(self, global_position + head, InfernoFx.GOLD, 3.6, 0.26)
	_jet(head, Vector3.UP, 44, 6.0, 14.0, 24.0)
	InfernoFx.cracks(self, _under(), 6.5, 2.0)


func _ripple(i: int) -> void:
	Fx.ring(self, global_position + _bone("head", Vector3(0.0, 2.5, 1.0)), 2.4 + 1.1 * i, InfernoFx.GOLD, 0.45, 0.25)
