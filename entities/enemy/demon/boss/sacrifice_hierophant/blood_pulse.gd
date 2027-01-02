class_name BloodPulse
extends Node3D
## One pulse of the last rite: a ring of blood that grows out of the priest band by band. The band that comes next
## shows on the ground while a bright front runs across it, and strikes as the front reaches its far edge; every other
## band is safe ground at that moment. Bands are bright at their edges and dark between, so pulses never run together.
## No two pulses of a rite look the same: the first is thin, the second carries signs, the third stands up as a low wall,
## and the last has a burning core and throws splinters.

const FLASH_TIME := 0.34
const KINDS := 4
## For each kind: how high a struck band stands up, of the depth of the band, and how thick its rim is in metres.
const HEIGHTS: Array[float] = [0.16, 0.3, 0.85, 1.0]
const RIMS: Array[float] = [0.1, 0.17, 0.2, 0.26]
const SPLINTERS := 14
const MOST_SPLASHES := 9

var _priest: SacrificeHierophant
var _move: DemonBossMove
var _step := 0
var _step_time := 1.0
var _age := 0.0
var _flash := 0.0
var _kind := 0

@onready var _next := %Next as MeshInstance3D
@onready var _struck := %Struck as MeshInstance3D


## The first band takes first_time to fill, the others what the priest's numbers say.
func start(priest: SacrificeHierophant, m: DemonBossMove, first_time: float, kind: int = 0) -> void:
	CoopMode.repeat(self, &"start", [priest, m, first_time, kind])
	_kind = clampi(kind, 0, KINDS - 1)
	_priest = priest
	_move = m
	_step_time = maxf(first_time, 0.05)
	global_position.y = 0.08
	_struck.visible = false
	for band: MeshInstance3D in [_next, _struck]:
		band.add_to_group(HitReactionManager.NO_FLASH_GROUP)
		ShaderParams.set_param(band, &"kind", float(_kind))
		ShaderParams.set_param(band, &"rim_width", RIMS[_kind])
	_lay_band(_next, 0)
	_run_front()


## Metres from the middle a band starts at.
func inner(step: int) -> float:
	return _priest.own().rite_from + _priest.own().rite_band * step


## The band that shows now.
func step() -> int:
	return _step


func _physics_process(delta: float) -> void:
	if _move == null:
		return
	if not is_instance_valid(_priest):
		queue_free()
		return
	delta *= TimeManager.arena_scale_for(self)
	_flash -= delta
	_show_struck()
	if _step >= _priest.own().rite_steps:
		if _flash <= 0.0:
			queue_free()
		return
	_age += delta
	if _age >= _step_time:
		_strike()
		_age -= _step_time
		_step_time = maxf(_priest.own().rite_step_time, 0.05)
		_step += 1
		if _step >= _priest.own().rite_steps:
			_next.visible = false
			return
		_lay_band(_next, _step)
	_run_front()


func _strike() -> void:
	_lay_band(_struck, _step)
	_flash = FLASH_TIME
	_show_struck()
	_splash_up()
	_priest.sound(&"band_hit", global_position, 1.0 - 0.06 * _step, 1.2 * _kind - 1.0 * _step)
	if _kind == KINDS - 1:
		_throw_splinters()
	var who := _priest.hero()
	if who == null:
		return
	var gap := DemonBoss._flat_length(who.global_position - global_position)
	if gap >= inner(_step) and gap <= inner(_step + 1):
		if _priest.blast_hero(who, _move, _priest.sacrifice_factor()):
			_priest.feel(_move.id, true, who.global_position)


func _run_front() -> void:
	ShaderParams.set_param(_next, &"front", lerpf(inner(_step), inner(_step + 1), clampf(_age / _step_time, 0.0, 1.0)))


## The band that was struck stands up and falls back.
func _show_struck() -> void:
	_struck.visible = _flash > 0.0
	var share := clampf(_flash / FLASH_TIME, 0.0, 1.0)
	# Up at once, and down again under its own weight.
	_struck.scale.y = HEIGHTS[_kind] * maxf(1.0 - pow(1.0 - share, 2.0), 0.05)
	ShaderParams.set_param(_struck, &"fade", share)


func _lay_band(band: MeshInstance3D, step_index: int) -> void:
	var ring := band.mesh as TorusMesh
	# The outer edge first: the two may never be the same.
	ring.outer_radius = inner(step_index + 1)
	ring.inner_radius = inner(step_index)
	ShaderParams.set_param(band, &"inner", ring.inner_radius)
	ShaderParams.set_param(band, &"outer", ring.outer_radius)


func _throw_splinters() -> void:
	var points := PackedVector3Array()
	var ways := PackedVector3Array()
	for i in SPLINTERS:
		var out := Vector3.BACK.rotated(Vector3.UP, TAU * i / SPLINTERS)
		points.append(global_position + out * inner(_step + 1) + Vector3.UP * 0.3)
		ways.append((out + Vector3.UP * 0.8).normalized())
	BloodSpray.throw_from(get_parent(), BloodSpray.Kind.CLOT, points, ways, SPLINTERS, _priest.look_of_fx(), 6.0, 20.0)


## Splashes stand up all along the band, fewer the farther out it is than there would be room for.
func _splash_up() -> void:
	var look := _priest.look_of_fx()
	var middle := inner(_step) + _priest.own().rite_band * 0.5
	var count := clampi(roundi(middle * 1.1), 3, MOST_SPLASHES) if _step < _priest.own().rite_steps - 1 else MOST_SPLASHES
	var turn := randf() * TAU
	for i in count:
		var at := global_position + Vector3.BACK.rotated(Vector3.UP, turn + TAU * i / count) * (middle + randf_range(-0.6, 0.6))
		BloodSplash.crown(get_parent(), at, randf_range(0.8, 1.3) * (1.0 + 0.25 * _kind), look, 0.5)
	if _kind >= 2:
		AbyssFlash.light(get_parent(), global_position + Vector3.UP * 2.0, look, inner(_step + 1) + 4.0, 1.5 + _kind * 0.7, 0.3)
