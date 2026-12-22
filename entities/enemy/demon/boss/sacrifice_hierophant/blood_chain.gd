class_name BloodChain
extends Node3D
## The blood thread that ties the commander to the Sacrifice Hierophant. It runs out over the wind-up and holds for the
## length of the move: beyond the ring that shows how long it is the commander is hurt and dragged back, again and
## again. It glows wider the tauter it is.

const SLACK_WIDTH := 0.08
const TAUT_WIDTH := 0.24
## Metres before its end the thread starts to glow.
const WARNING := 2.5
## Game seconds until it tries again on a commander it could not hurt.
const RETRY := 0.1

var tied := false

var _priest: SacrificeHierophant
var _prey: Node3D
var _move: DemonBossMove
var _age := 0.0
var _next := 0.0

@onready var _thread := %Thread as BloodThread
@onready var _ring := %Ring as Node3D


func cast(priest: SacrificeHierophant, prey: Node3D, m: DemonBossMove) -> void:
	_priest = priest
	_prey = prey
	_move = m
	_ring.scale = Vector3(m.size * 2.0, 1.0, m.size * 2.0)
	_draw(0.0)


func _physics_process(delta: float) -> void:
	if _move == null or is_queued_for_deletion():
		return
	delta *= TimeManager.arena_scale_for(self)
	_age += delta
	if not is_instance_valid(_priest) or not is_instance_valid(_prey) or _priest.hero() != _prey or _age >= _move.windup + _move.duration:
		queue_free()
		return
	_draw(minf(_age / _move.windup, 1.0))
	if not tied:
		if _age >= _move.windup:
			_tie()
		return
	_next = maxf(0.0, _next - delta)
	if _gap() > _move.size and _next <= 0.0:
		_next = _priest.own().chain_interval if _priest.yank(_prey, _move) else RETRY


func _tie() -> void:
	if _gap() > _move.size + _priest.own().chain_slack:
		queue_free()
		return
	tied = true


func _gap() -> float:
	return _priest._flat_distance_to(_prey)


func _draw(share: float) -> void:
	_ring.global_position = _priest.feet() + Vector3.UP * 0.05
	var from := _priest.global_position + Vector3.UP * 1.7
	var to := _prey.global_position + Vector3.UP
	var taut := clampf((_gap() - _move.size + WARNING) / WARNING, 0.0, 1.0) if tied else 0.0
	_thread.span(from, from.lerp(to, maxf(share, 0.02)), lerpf(SLACK_WIDTH, TAUT_WIDTH, taut))
