class_name BloodChain
extends Node3D
## The blood thread that ties the commander to the Sacrifice Hierophant. It runs out over the wind-up and holds for the
## length of the move: beyond the ring that shows how long it is the commander is hurt and dragged back, again and
## again. Its light runs back to the boss, faster and wider the tauter it is, and once tied it winds round the commander.

const SLACK_WIDTH := 0.24
const TAUT_WIDTH := 0.5
## Metres a second the light on it runs.
const SLACK_FLOW := 4.0
const TAUT_FLOW := 14.0
## Metres before its end the thread starts to glow.
const WARNING := 2.5
## Game seconds until it tries again on a commander it could not hurt.
const RETRY := 0.1
## Game seconds the turns round the commander flare at a pull.
const FLASH_TIME := 0.35
const COIL_HEIGHT := 0.95

var tied := false

var _priest: SacrificeHierophant
var _prey: Node3D
var _move: DemonBossMove
var _age := 0.0
var _next := 0.0
var _beam: DemonBeam
var _flow := 0.0
var _flash := 0.0

@onready var _ring := %Ring as Node3D
## Its far end, on its way to the commander.
@onready var _tip := %Tip as Node3D
@onready var _coil := %Coil as MeshInstance3D


func cast(priest: SacrificeHierophant, prey: Node3D, m: DemonBossMove) -> void:
	_priest = priest
	_prey = prey
	_move = m
	_ring.scale = Vector3(m.size * 2.0, 1.0, m.size * 2.0)
	_tip.global_position = _hand()
	# Beside this node, not under it: it fades after the chain is gone.
	_beam = DemonBeam.link(get_parent(), _tip, priest, priest.look_of_fx(), INF, SLACK_WIDTH)
	_beam.set_lifts(Vector3.ZERO, Vector3.UP * BloodThread.PRIEST_HEIGHT)
	_draw(0.0, 0.0)


func _physics_process(delta: float) -> void:
	if _move == null or is_queued_for_deletion():
		return
	delta *= TimeManager.arena_scale_for(self)
	_age += delta
	if not is_instance_valid(_priest) or not is_instance_valid(_prey) or _priest.hero() != _prey or _age >= _move.windup + _move.duration:
		_let_go()
		return
	_draw(minf(_age / _move.windup, 1.0), delta)
	if not tied:
		if _age >= _move.windup:
			_tie()
		return
	_next = maxf(0.0, _next - delta)
	if _gap() > _move.size and _next <= 0.0:
		_next = _pull()


## Drags the commander back. Returns the game seconds until the next try.
func _pull() -> float:
	var way := (_priest.global_position - _prey.global_position) * Vector3(1.0, 0.0, 1.0)
	if not _priest.yank(_prey, _move):
		return RETRY
	_flash = 0.4 if GameState.get_setting(&"reduce_flash", false) == true else 1.0
	DemonSweep.cut(get_parent(), _prey.global_position + Vector3.UP * COIL_HEIGHT, way.normalized(), minf(way.length() * 0.5, 4.0),
			0.7, _priest.look_of_fx())
	return _priest.own().chain_interval


## Its time is up: it falls to drops.
func _let_go() -> void:
	if tied and is_instance_valid(_priest):
		DemonDust.puff_at(get_parent(), _tip.global_position, _priest.look_of_fx())
		DemonDust.puff_at(get_parent(), _tip.global_position.lerp(_hand(), 0.5), _priest.look_of_fx())
	queue_free()


func _exit_tree() -> void:
	if is_instance_valid(_beam):
		_beam.snap_off()


func _tie() -> void:
	if _gap() > _move.size + _priest.own().chain_slack:
		queue_free()
		return
	tied = true


func _hand() -> Vector3:
	return _priest.global_position + Vector3.UP * BloodThread.PRIEST_HEIGHT


func _gap() -> float:
	return _priest._flat_distance_to(_prey)


func _draw(share: float, delta: float) -> void:
	_ring.global_position = _priest.feet() + Vector3.UP * 0.05
	_tip.global_position = _hand().lerp(_prey.global_position + Vector3.UP * COIL_HEIGHT, maxf(share, 0.02))
	var taut := clampf((_gap() - _move.size + WARNING) / WARNING, 0.0, 1.0) if tied else 0.0
	_flow += delta * lerpf(0.6, 2.0, taut)
	_flash = maxf(0.0, _flash - delta / FLASH_TIME)
	if is_instance_valid(_beam):
		_beam.width = lerpf(SLACK_WIDTH, TAUT_WIDTH, maxf(taut, _flash))
		_beam.flow_speed = lerpf(SLACK_FLOW, TAUT_FLOW, taut)
	_coil.visible = tied
	_coil.global_position = _prey.global_position + Vector3.UP * COIL_HEIGHT
	_coil.scale = Vector3.ONE * (1.0 + 0.25 * _flash)
	ShaderParams.set_param(_coil, &"flow", _flow)
	ShaderParams.set_param(_coil, &"flash", _flash)
