class_name PassiveOrbs
extends PassivePart
## The two orbs of the Elemental Resonance and the halo they turn into. Each runs its own tilted round about the commander, the two
## crossing, drawn out like a comet by its speed, and swells for a moment with every blow that fills it. Both full, they swing wide, race
## in on each other and meet behind the commander's back, where the halo springs open; it leans with the run and jolts with every burst.
## When it is over it snaps shut and throws the two orbs back out.

const PHYSICAL := preload("res://art/materials/passive_orb_physical.tres")
const MAGIC := preload("res://art/materials/passive_orb_magic.tres")
const HALO := preload("res://art/materials/passive_halo.tres")
const HALO_INNER := 0.5
## How far the two rounds are tipped, one to each side, in radians.
const TILT := 0.5

@export var radius := 1.05
@export var height := 1.2
@export var turn_speed := 2.2
@export var size := 0.24
@export var halo_radius := 0.95
## Seconds from both full to the halo.
@export var join_time := 0.26

var _orbs: Array[MeshInstance3D] = []
var _halo: MeshInstance3D
var _state := {"filled": [0.0, 0.0], "joined": false, "resting": false}
## What the orbs show, running after _state.
var _filled := [0.0, 0.0]
var _places: Array[PassiveSpring] = [PassiveSpring.new(), PassiveSpring.new()]
## x: the size of an orb, or of the halo, over what it is at rest.
var _sizes: Array[PassiveSpring] = [PassiveSpring.new(Vector3.RIGHT), PassiveSpring.new(Vector3.RIGHT)]
var _open := PassiveSpring.new()
var _halo_place := PassiveSpring.new()
var _halo_axis := PassiveSpring.new(Vector3.UP)
var _turn := 0.0
## Seconds since both were full, -1 while they are apart.
var _joining := -1.0
var _dim := 1.0


## How full each orb is (0 to 1), whether they are joined and whether they rest.
func hold(physical: float, magic: float, joined: bool, resting: bool) -> void:
	if _orbs.is_empty():
		for material: Material in [PHYSICAL, MAGIC]:
			_orbs.append(props.piece(PassiveShapes.ball(), material.duplicate(), self))
		_halo = props.piece(PassiveShapes.standing_ring(HALO_INNER), HALO.duplicate(), self)
		_halo.visible = false
		for i in 2:
			_places[i].at = props.at + Vector3.UP * height
	for i in 2:
		if float([physical, magic][i]) > float(_state.filled[i]) and not joined:
			_sizes[i].speed.x += 9.0
	if joined and not bool(_state.joined):
		_joining = 0.0
	elif not joined and bool(_state.joined):
		_part()
	_state = {"filled": [physical, magic], "joined": joined, "resting": resting}


## The halo jolts: a burst went off.
func jolt() -> void:
	_open.speed.x += 5.0
	_halo_axis.speed += Vector3(randf_range(-2.0, 2.0), 0.0, randf_range(-2.0, 2.0))


## The halo is gone and the orbs fly out of where it was.
func _part() -> void:
	_joining = -1.0
	var side := props.facing.cross(Vector3.UP)
	for i in 2:
		_places[i].at = _halo_place.at
		_places[i].speed = (side * (1.0 if i == 0 else -1.0) + Vector3.UP * 0.5) * 7.0
		_sizes[i].at.x = 0.3
		_filled[i] = 1.0


func clear() -> void:
	super()
	for orb in _orbs:
		orb.queue_free()
	if _halo != null:
		_halo.queue_free()
	_orbs.clear()
	_halo = null
	_joining = -1.0
	_state = {"filled": [0.0, 0.0], "joined": false, "resting": false}
	_filled = [0.0, 0.0]
	_open = PassiveSpring.new()


func tick(delta: float) -> void:
	if _orbs.is_empty():
		return
	var racing := 0.0
	if _joining >= 0.0:
		_joining += delta
		racing = clampf(_joining / join_time, 0.0, 1.0)
	var behind := props.at - props.facing * 0.5 + Vector3.UP * 1.45
	_dim = move_toward(_dim, 0.6 if _state.resting else 1.0, delta * 2.0)
	_turn += delta * (turn_speed * (0.6 if _state.resting else 1.0) + 24.0 * racing)
	for i in 2:
		_move_orb(i, racing, behind, delta)
	_move_halo(racing >= 1.0, behind, delta)


func _move_orb(i: int, racing: float, behind: Vector3, delta: float) -> void:
	var orb := _orbs[i]
	orb.visible = racing < 1.0
	if not orb.visible:
		return
	var turn := _turn + PI * i
	# Out wide first, then in, ever faster.
	var reach := radius * (1.0 + 0.4 * sin(minf(racing / 0.45, 1.0) * PI * 0.5)) * (1.0 - pow(clampf((racing - 0.35) / 0.65, 0.0, 1.0), 2.0))
	var round_way := Basis(props.facing, TILT * (1.0 if i == 0 else -1.0)) * Vector3(cos(turn), 0.0, sin(turn)) * reach
	var goal := (props.at + Vector3.UP * height).lerp(behind, racing * racing) + round_way
	var place := _places[i]
	place.pull(goal, lerpf(13.0, 34.0, racing), 0.75, delta, props.velocity * 0.8)
	_filled[i] = move_toward(_filled[i], 1.0 if _state.joined else float(_state.filled[i]), delta * (12.0 if _state.joined else 4.0))
	var swell := _sizes[i].pull(Vector3.RIGHT, 16.0, 0.3, delta).x
	var big := maxf(size * (0.8 + 0.35 * float(_filled[i])) * swell * _dim, 0.02)
	orb.global_transform = Transform3D(Basis(Vector3.UP, props.clock * 0.8).scaled(Vector3.ONE * big), place.at)
	# Its tail in its own space: what its speed leaves behind.
	var tail := (props.velocity * 0.6 - place.speed) * (0.055 + 0.02 * racing)
	# Its own copy of the material (hold).
	var look := orb.material_override as ShaderMaterial
	look.set_shader_parameter(&"tail", orb.global_basis.inverse() * tail.limit_length(0.75))
	look.set_shader_parameter(&"filled", _filled[i])
	look.set_shader_parameter(&"game_time", props.clock)


func _move_halo(open: bool, behind: Vector3, delta: float) -> void:
	if not _halo.visible:
		_halo_place.at = behind
		_halo_place.speed = props.velocity
	var now := _open.pull(Vector3.RIGHT if open else Vector3.ZERO, 15.0 if open else 26.0, 0.32 if open else 1.0, delta).x
	_halo.visible = now > 0.02
	if not _halo.visible:
		return
	_halo_place.pull(behind, 12.0, 0.65, delta, props.velocity * 0.8)
	_halo_place.at = props.off_the_body(_halo_place.at, 0.35)
	_halo_axis.pull((Vector3.UP - props.velocity * 0.05).normalized(), 10.0, 0.35, delta)
	var y := _halo_axis.at.normalized()
	var x := y.cross(-props.facing).normalized()
	_halo.global_transform = Transform3D(Basis(x, y, x.cross(y)).scaled_local(Vector3.ONE * halo_radius * now), _halo_place.at)
	var look := _halo.material_override as ShaderMaterial
	look.set_shader_parameter(&"show", clampf(now, 0.0, 1.0))
	look.set_shader_parameter(&"game_time", props.clock)
