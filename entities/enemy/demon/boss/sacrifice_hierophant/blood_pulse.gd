class_name BloodPulse
extends Node3D
## One pulse of the last rite: a ring of blood that grows out of the priest band by band. The band that comes next
## shows on the ground while a bright front runs across it, and strikes as the front reaches its far edge; every other
## band is safe ground at that moment. Bands are bright at their edges and dark between, so pulses never run together.

const FLASH_TIME := 0.3
## How high a struck band stands up, of the depth of the band.
const STRUCK_HEIGHT := 0.35

var _priest: SacrificeHierophant
var _move: DemonBossMove
var _step := 0
var _step_time := 1.0
var _age := 0.0
var _flash := 0.0

@onready var _next := %Next as MeshInstance3D
@onready var _struck := %Struck as MeshInstance3D


## The first band takes first_time to fill, the others what the priest's numbers say.
func start(priest: SacrificeHierophant, m: DemonBossMove, first_time: float) -> void:
	_priest = priest
	_move = m
	_step_time = maxf(first_time, 0.05)
	global_position.y = 0.08
	_struck.visible = false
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
	EventBus.sfx_requested.emit(&"enemy_siege", global_position, -1)
	var who := _priest.hero()
	if who == null:
		return
	var gap := DemonBoss._flat_length(who.global_position - global_position)
	if gap >= inner(_step) and gap <= inner(_step + 1):
		_priest.blast_hero(who, _move, _priest.sacrifice_factor())


func _run_front() -> void:
	ShaderParams.set_param(_next, &"front", lerpf(inner(_step), inner(_step + 1), clampf(_age / _step_time, 0.0, 1.0)))


## The band that was struck stands up and falls back.
func _show_struck() -> void:
	_struck.visible = _flash > 0.0
	var share := clampf(_flash / FLASH_TIME, 0.0, 1.0)
	_struck.scale.y = STRUCK_HEIGHT * maxf(share, 0.05)
	ShaderParams.set_param(_struck, &"fade", share)


func _lay_band(band: MeshInstance3D, step_index: int) -> void:
	var ring := band.mesh as TorusMesh
	# The outer edge first: the two may never be the same.
	ring.outer_radius = inner(step_index + 1)
	ring.inner_radius = inner(step_index)
	ShaderParams.set_param(band, &"inner", ring.inner_radius)
	ShaderParams.set_param(band, &"outer", ring.outer_radius)
