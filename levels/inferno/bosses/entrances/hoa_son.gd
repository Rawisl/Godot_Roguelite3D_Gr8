extends "res://levels/inferno/bosses/entrances/inferno_entrance.gd"
## Hỏa Sơn was the ground: the field heaves and splits, a smoking crater pushes up out of it, and the mountain
## stands to its full height as it erupts, throwing burning rock all round.

const STYLE := &"hoa_son"
const TITLE := "res://ui/screens/bulwark_intro/inferno/hoa_son_title.png"
const SHOT := {"from": -46.0, "to": -18.0, "drift": 8.0, "pitch": [12.0, -2.0, -9.0], "shown": [9.0, 11.0, 10.6],
		"focus": [0.9, 2.6, 2.9], "kicks": [0.12, 0.3, 0.48, 0.66, 0.84], "again": [0.7], "clear": 4.0, "shade": 0.6}
const ACTS := [[0.58, &"gia_dat", 1.64, 1.9], [LAND, &"break", 2.02, 2.3], [1.4, &"break", 2.3, 2.8],
		[2.05, &"break", 2.8, 3.5], [TOTAL, &"break", 3.5, 3.95]]
## The mouth of the crater, on the model at rest.
const CRATER := Vector3(0.23, 4.7, -0.05)
const DEPTH := 5.6
## How far out the crater is by the time it shoots up.
const PEEKS := 2.0
const SHOOTS_AT := 0.52
## Slabs the ground breaks into round it.
const SLABS := 11
const BOMBS := 9

var _ground: ShaderMaterial
var _spit: CPUParticles3D
var _column: Array[MeshInstance3D] = []
var _slabs: Array[Dictionary] = []
var _bombs: Array[Dictionary] = []


func _build() -> void:
	_ground = _floor(15.0)
	_ground.set_shader_parameter(&"strength", 0.0)
	_spit = _spray(30, 0.16, Vector3.UP, 30.0, 3.0, 8.0, 9.0, 0.8)
	_column = _tongues(9)
	var stone := {"mesh": InfernoFx.rock_mesh(), "material": InfernoFx.stone_material(), "basis": Basis(), "longest": 1.0}
	for i in SLABS:
		var slab := _piece(stone)
		var turn := TAU * (i + randf() * 0.5) / SLABS
		slab.way = Vector3(cos(turn), 0.0, sin(turn))
		slab.tall = randf_range(0.8, 1.7)
		_slabs.append(slab)
	for i in some(BOMBS):
		var bomb := _piece(stone, randf_range(0.35, 0.75))
		(bomb.node as Node3D).visible = false
		_bombs.append(bomb)
	_sound(&"inf_fissure")
	_split(Vector3.ZERO, 3.4, 2.6)
	cue(0.3, func() -> void:
		_sound(&"inf_crack")
		_split(Vector3.ZERO, 5.0, 2.4)
		_dust(18, 6.0))


func place(t: float) -> Transform3D:
	var peek := PEEKS * smoothstep(0.02, SHOOTS_AT, t)
	var up := 1.0 - pow(1.0 - between(SHOOTS_AT, LAND + 0.08, t), 2.4)
	var shiver := 0.07 * sin(t * 61.0) * (1.0 - up)
	return Transform3D(Basis(), Vector3(shiver, -DEPTH + peek + (DEPTH - PEEKS) * up, 0.0))


func _each(t: float) -> void:
	var mouth := _held("crater", CRATER)
	_spit.position = mouth
	_spit.emitting = t > 0.08 and t < LAND + 1.0
	_light.position = mouth + Vector3.UP * 0.6 * _size
	# The ground tilts up round it, and stays broken as it stands.
	var heave := smoothstep(0.05, LAND, t) * (1.0 - smoothstep(OUT_AT, TOTAL, t))
	for slab in _slabs:
		var node := slab.node as Node3D
		var way: Vector3 = slab.way
		var tall: float = slab.tall
		node.position = way * lerpf(1.5, 2.7, heave) * _size + Vector3.UP * (heave - 0.75) * tall * 0.7 * _size
		node.basis = Basis(way.cross(Vector3.UP), -0.9 * heave) * Basis(Vector3.UP, tall * 9.0) \
				* Basis.from_scale(Vector3(1.0, 0.7, 1.0) * tall * _size)
		node.visible = heave > 0.03
	var blow := between(LAND - 0.02, LAND + 0.05, t) * (1.0 - between(LAND + 0.7, LAND + 1.25, t))
	for i in _column.size():
		var u := fposmod(t * 2.1 + float(i) / _column.size(), 1.0)
		var lean_to := Vector3(sin(i * 2.4), 0.0, cos(i * 2.4)) * 0.2
		var lit := maxf(blow, 0.35 * between(0.1, 0.5, t) * (1.0 - between(LAND, LAND + 0.1, t)))
		_burn(_column[i], mouth + (Vector3.UP * u * 3.6 * lit + lean_to * u * 2.0) * _size, Vector3.UP + lean_to,
				lit * (1.5 - 0.6 * u), lit * 2.4)
	_heat = 3.0 * between(0.0, LAND, t) + 9.0 * blow
	_ground.set_shader_parameter(&"reach", 0.45 * between(0.0, LAND, t) if _since < 0.0 else 0.45 + 0.55 * _out(0.5))
	_ground.set_shader_parameter(&"wave", _out(0.6) if _since >= 0.0 and _since < 0.6 else -1.0)
	_ground.set_shader_parameter(&"strength", between(0.0, 0.3, t) * clampf(1.9 - maxf(_since, 0.0) * 0.9, 0.0, 1.0))


func _burst() -> void:
	var mouth := _held("crater", CRATER)
	_boom(STYLE)
	_sound(&"inf_golem_land")
	Fx.flash(self, global_position + mouth + Vector3.UP * 0.6, _color.lerp(Color.WHITE, 0.55), 5.4 * _size, 0.28)
	Fx.ring(self, global_position, 7.5 * _size, _color, 0.55)
	_jet(mouth, Vector3.UP, 60, 9.0, 19.0, 18.0)
	for i in _bombs.size():
		var bomb := _bombs[i]
		(bomb.node as Node3D).position = mouth
		var turn := TAU * (i + randf() * 0.4) / _bombs.size()
		_throw(bomb, Vector3(cos(turn), 0.0, sin(turn)) * randf_range(2.6, 5.0) + Vector3.UP * randf_range(6.0, 10.0))
	_dust(46, 12.0)
	_smoke(mouth + Vector3.UP * 1.2 * _size, 1.4, 14)


## When the stage starts back: OUT in boss_entrance.gd.
const OUT_AT := 1.98
