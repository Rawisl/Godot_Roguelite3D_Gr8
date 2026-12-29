class_name BloodChain
extends Node3D
## The blood thread that ties the commander to the Sacrifice Hierophant. It runs out over the wind-up and holds for the
## length of the move: beyond the ring that shows how long it is the commander is hurt and dragged back, again and
## again. Its light runs back to the boss, faster and wider the tauter it is, and once tied it winds round the commander.

const SLACK_WIDTH := 0.26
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
## Game seconds from one knock of blood drawn out of the commander to the next, loose and taut.
const KNOCK_SLACK := 1.0
const KNOCK_TAUT := 0.42

var tied := false

var _priest: SacrificeHierophant
var _prey: Node3D
var _move: DemonBossMove
var _age := 0.0
var _next := 0.0
var _beam: DemonBeam
var _flow := 0.0
var _flash := 0.0
var _knock_in := 0.0
var _drop: MeshInstance3D

@onready var _ring := %Ring as Node3D
## Its far end, on its way to the commander.
@onready var _tip := %Tip as Node3D
@onready var _coil := %Coil as MeshInstance3D


func cast(priest: SacrificeHierophant, prey: Node3D, m: DemonBossMove) -> void:
	CoopMode.repeat(self, &"cast", [priest, prey, m])
	_priest = priest
	_prey = prey
	_move = m
	_ring.scale = Vector3(m.size * 2.0, 1.0, m.size * 2.0)
	_tip.global_position = _hand()
	# Beside this node, not under it: it fades after the chain is gone.
	_beam = BloodThread.spin(get_parent(), _tip, priest.heart(), priest.look_of_fx(), INF, SLACK_WIDTH)
	_beam.set_lifts(Vector3.ZERO, Vector3.UP * BloodThread.HEART_LIFT)
	# The drop that draws it out.
	_drop = MeshInstance3D.new()
	_drop.mesh = BloodShapes.drop()
	_drop.material_override = SacrificeHierophantModel.LIQUID
	_drop.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_tip.add_child(_drop)
	_draw(0.0, 0.0)


func _physics_process(delta: float) -> void:
	if _move == null or is_queued_for_deletion():
		return
	delta *= TimeManager.arena_scale_for(self)
	_age += delta
	if not is_instance_valid(_priest) or not is_instance_valid(_prey) or (not CoopMode.is_client() and _priest.hero() != _prey) or _age >= _move.windup + _move.duration:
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
	show_pull(way)
	return _priest.own().chain_interval


func show_pull(way: Vector3) -> void:
	CoopMode.repeat(self, &"show_pull", [way])
	_flash = 0.4 if GameState.get_setting(&"reduce_flash", false) == true else 1.0
	var at := _prey.global_position + Vector3.UP * COIL_HEIGHT
	BloodSpray.throw(get_parent(), BloodSpray.Kind.DROP, at, way.normalized() + Vector3.UP * 0.4, 14, _priest.look_of_fx(), 8.5, 26.0, 0.3)
	BloodPuddle.lay(get_parent(), at * Vector3(1.0, 0.0, 1.0), 0.8, _priest.look_of_fx(), 1.4)
	_priest.sound(&"chain_yank", at)


## Its time is up: it breaks into drops all along, and what hangs in the air goes back to the one it came from.
func _let_go() -> void:
	if tied and is_instance_valid(_priest):
		var look := _priest.look_of_fx()
		var points := PackedVector3Array()
		var ways := PackedVector3Array()
		for i in 9:
			points.append(_tip.global_position.lerp(_hand(), i / 9.0))
			ways.append((_hand() - _tip.global_position).normalized())
		BloodSpray.throw_from(get_parent(), BloodSpray.Kind.DROP, points, ways, 18, look, 5.0, 45.0)
		BloodSpray.gather(get_parent(), BloodSpray.Kind.DROP, _hand(), 2.6, 0.5, 10, look)
		_priest.sound(&"chain_snap", _tip.global_position)
	queue_free()


func _exit_tree() -> void:
	if is_instance_valid(_beam):
		_beam.snap_off()


func _tie() -> void:
	if _gap() > _move.size + _priest.own().chain_slack:
		queue_free()
		return
	tied = true
	_priest.feel(_move.id, true, _prey.global_position)


func _hand() -> Vector3:
	return _priest.heart().global_position + Vector3.UP * BloodThread.HEART_LIFT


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
		ShaderParams.set_param(_beam, &"tension", maxf(taut, _flash) if tied else 0.35)
	_drop.visible = not tied
	if _drop.visible:
		var way := (_prey.global_position + Vector3.UP * COIL_HEIGHT - _hand()).normalized()
		var side := way.cross(Vector3.UP).normalized()
		_drop.global_basis = Basis(side, way, side.cross(way)).scaled_local(Vector3(0.8, 1.25, 0.8))
	elif tied:
		_knock_in -= delta
		if _knock_in <= 0.0:
			_knock_in = lerpf(KNOCK_SLACK, KNOCK_TAUT, taut)
			_priest.sound(&"chain_taut" if taut > 0.6 else &"chain_pulse", _tip.global_position)
	_coil.visible = tied
	_coil.global_position = _prey.global_position + Vector3.UP * COIL_HEIGHT
	_coil.scale = Vector3.ONE * (1.0 + 0.25 * _flash)
	ShaderParams.set_param(_coil, &"flow", _flow)
	ShaderParams.set_param(_coil, &"flash", _flash)
