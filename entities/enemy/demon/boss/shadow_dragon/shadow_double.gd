class_name ShadowDouble
extends DemonProp
## A false Shadow Dragon: it walks and bites like the true one, weaker, and breaks after a few hits. It has no red
## eyes, and in the dark nothing of it shows but the mark of its bite. It does not run after the commander: it goes to the
## side of the commander the pack gives it (ShadowPack), ahead of one that runs. Left behind, it slips through the ground and
## comes up ahead, as the true one may.

const SPIKES := preload("res://art/materials/shadow_dragon_double_spike.tres")
## Metres from its place it stops at, and further than which it sets off again.
const THERE := 0.5
const AWAY := 1.3
## How fast it turns to the commander while it stands.
const TURN_PACE := 5.0
## Share of its reach it has to be inside before the others may push it back.
const CLOSE_ENOUGH := 0.95
const STAIN := preload("res://entities/enemy/demon/boss/shadow_dragon/shadow_stain.tscn")
## Game seconds it takes to come up, and stands after that before it goes on or bites.
const RISE_TIME := 0.32
const RISEN_REST := 0.5

var layer: ShadowDragon
## Game seconds until its next bite.
var wait := 1.0
## Game seconds it stands where it appeared before it moves, so the three of them are seen apart.
var settle := 0.0
## What its model shows, as on a DemonBoss.
var pose_wind := 0.0
var pose_blow := 0.0

var _wind := 0.0
var _stands := false
## Game seconds into a slip, below 0 for none, and whether it is under the ground.
var _slipping := -1.0
var _under := false
var _slip_wait := 0.0
var _layers := Vector2i.ZERO
var _area: DemonArea
var _model: ShadowDragonModel


## Whom it watches, null for nobody.
func prey() -> Node3D:
	return layer.hero() if is_instance_valid(layer) and not layer.is_dead else null


## Unlike other props it goes under in the dark like any unit.
func _enter_tree() -> void:
	pass


func _ready() -> void:
	super()
	broken.connect(_drop_mark)
	broken.connect(puff_away)
	expired.connect(puff_away)
	_model = find_child("ShadowDragonModel", true, false) as ShadowDragonModel
	var veil := get_node_or_null(^"DarkVeil")
	if veil != null:
		# The dark shows a pair of eyes for every unit; a copy has none.
		(veil.get_node(^"Eyes") as MeshInstance3D).mesh = null


func _exit_tree() -> void:
	_drop_mark()
	if is_instance_valid(layer):
		layer.pack.forget(self)


func _tick_prop(delta: float) -> void:
	velocity = Vector3.ZERO
	pose_blow = move_toward(pose_blow, 0.0, delta * 3.0)
	if not is_instance_valid(layer) or layer.is_dead or layer.own().double_bite == null:
		return
	_slip_wait -= delta
	if _slipping >= 0.0:
		_tick_slip(delta)
		return
	if _area != null:
		_tick_bite(delta)
		return
	wait -= delta
	settle -= delta
	if settle > 0.0:
		return
	var who := layer.hero()
	if who == null:
		return
	layer.pack.tick(delta)
	var is_near := _flat_distance_to(who) <= layer.own().attack_range
	if is_near and wait <= 0.0:
		_wind_up(who)
	elif is_near and not layer.pack.is_crowded(self):
		_turn_to(who, delta)
	else:
		_walk(who, delta)


## Metres a second it walks at now.
func pace() -> float:
	return _move_speed()


## The pace of the true one, whatever the wave makes of it, but what slows a copy slows it alone.
func _move_speed() -> float:
	if not is_instance_valid(layer):
		return super()
	return layer._move_speed() / maxf(layer.get_slow_factor(), 0.01) * get_slow_factor()


## To its place, parting from whoever comes too near on the way.
func _walk(who: Node3D, delta: float) -> void:
	var goal := layer.pack.goal_of(self)
	var push := _push_past(who) * layer.own().pack_push
	var left := Vector2(goal.x - global_position.x, goal.z - global_position.z).length()
	_stands = left < (AWAY if _stands else THERE) and push.length() < 0.35
	if _stands:
		_turn_to(who, delta)
		return
	if nav.target_position.distance_to(goal) > 0.4:
		nav.target_position = goal
	var way := (nav.get_next_path_position() - global_position) * Vector3(1.0, 0.0, 1.0)
	way = way.normalized() * minf(left, 1.0) + push
	if way.length() < 0.15:
		_turn_to(who, delta)
		return
	_move_towards_direction(way)
	velocity *= TimeManager.arena_scale_for(self)
	move_and_slide()


## How the others push it. Out of reach of the commander they may only push it aside, never back: where the way in is
## narrow it would come to rest between them, too far off to bite.
func _push_past(who: Node3D) -> Vector3:
	var push := layer.pack.push_on(self)
	var off := (global_position - who.global_position) * Vector3(1.0, 0.0, 1.0)
	if off.length() <= layer.own().attack_range * CLOSE_ENOUGH:
		return push
	return push - off.normalized() * maxf(push.dot(off.normalized()), 0.0)


func _turn_to(who: Node3D, delta: float) -> void:
	var way := who.global_position - global_position
	if Vector2(way.x, way.z).length() > 0.1:
		rotation.y = lerp_angle(rotation.y, atan2(way.x, way.z), minf(1.0, delta * TURN_PACE))


func _wind_up(who: Node3D) -> void:
	var m := layer.own().double_bite
	var way := (who.global_position - global_position) * Vector3(1.0, 0.0, 1.0)
	way = way.normalized() if way.length_squared() > 0.01 else _facing()
	rotation.y = atan2(way.x, way.z)
	_area = DemonArea.cone(global_position * Vector3(1.0, 0.0, 1.0), way, m.size, m.arc_deg)
	_wind = m.windup
	_area.mark(m.windup)
	charge_on("Mouth", m.windup, 0.8)
	_model.act(&"bite", m.windup)


func _tick_bite(delta: float) -> void:
	var m := layer.own().double_bite
	_wind -= delta
	pose_wind = clampf(1.0 - _wind / maxf(m.windup, 0.01), 0.01, 1.0)
	if _wind > 0.0:
		return
	layer.strike_of(m.power).land_in(get_tree(), _area)
	_model.strike()
	_show_bite()
	_area = null
	pose_wind = 0.0
	pose_blow = 1.0
	wait = m.cooldown


## Everything it does is dimmer than what the true one does.
func _show_bite() -> void:
	DemonImpact.play(get_parent(), _area, look_of_fx(), blow_strength)
	UmbraSpikes.rise(get_parent(), _area, 0.9, 0.22, 0.12, 0.5).paint(SPIKES)


#region Slipping through the ground
func is_under() -> bool:
	return _slipping >= 0.0


func may_slip() -> bool:
	return layer.own().slip_cooldown > 0.0 and _slip_wait <= 0.0 and _slipping < 0.0 and _area == null and settle <= 0.0 \
			and not layer.is_swapping()


## Goes into the ground where it stands and comes up ahead of the commander, where a stain shows first.
func slip() -> void:
	_slipping = 0.0
	_slip_wait = layer.own().slip_cooldown
	_model.dive(layer.own().melt_time)
	_model.act(&"dive", layer.own().melt_time)
	layer.voice_of(self, &"dive")
	_stain(global_position, layer.own().melt_time)


func _tick_slip(delta: float) -> void:
	var numbers := layer.own()
	var before := _slipping
	_slipping += delta
	var up_at := numbers.melt_time + numbers.slip_warning
	if before < numbers.melt_time and _slipping >= numbers.melt_time:
		_hide_under(true)
		var spot := layer.pack.ahead_for(self)
		global_position = Vector3(spot.x, global_position.y, spot.z)
		_model.stand_here()
		_stain(spot, numbers.slip_warning)
	if before < up_at and _slipping >= up_at:
		_hide_under(false)
		var who := layer.hero()
		if who != null:
			rotation.y = atan2(who.global_position.x - global_position.x, who.global_position.z - global_position.z)
			_model.stand_here()
		_model.emerge(RISE_TIME)
		layer.voice_of(self, &"emerge")
		UmbraSmoke.puff(get_parent(), global_position, 8, 1.4, 1.8, look_of_fx(), Vector3.UP * 3.5, 0.9, 1.6)
	if _slipping >= up_at + RISE_TIME:
		_slipping = -1.0
		settle = RISEN_REST
		wait = maxf(wait, RISEN_REST)


func _stain(at: Vector3, seconds: float) -> void:
	var patch := STAIN.instantiate() as ShadowStain
	get_parent().add_child(patch)
	patch.global_position = at
	patch.spread(layer.own().stain_radius, seconds + ShadowStain.SPREAD_TIME)


## Under the ground nothing sees, targets or hurts it.
func _hide_under(under: bool) -> void:
	if under == _under:
		return
	_under = under
	visible = not under
	if under:
		_layers = Vector2i(collision_layer, collision_mask)
	collision_layer = 0 if under else _layers.x
	collision_mask = 0 if under else _layers.y
	for shape in _hurt_shapes:
		shape.set_deferred(&"disabled", under)


func _end_slip() -> void:
	if _slipping < 0.0:
		return
	_slipping = -1.0
	_hide_under(false)
	_model.stand_whole()


func can_be_targeted() -> bool:
	return not _under and super()


func is_hidden_from_towers() -> bool:
	return _under or super()


func take_damage(damage_input: Variant, p_damage_type: Enums.DamageType = Enums.DamageType.PHYSICAL) -> int:
	return 0 if _under else super(damage_input, p_damage_type)
#endregion


func puff_away() -> void:
	if _under:
		return
	DemonDust.puff_at(get_parent(), global_position + Vector3.UP * 1.5, look_of_fx(), 10, 1.4)
	UmbraScraps.scatter(get_parent(), _model.spots(10), 2.5, 0.5, 0.5, 0.5)


## Comes together out of splinters where it stands.
func appear(seconds: float) -> void:
	_model.gather(seconds)


## Stands somewhere else from now on; a bite it was winding up is off.
func carry_to(point: Vector3) -> void:
	_drop_mark()
	_end_slip()
	global_position = Vector3(point.x, global_position.y, point.z)
	appear(0.25)


func _drop_mark() -> void:
	pose_wind = 0.0
	_drop_charges()
	if _area == null:
		return
	_area.unmark()
	_area = null
	if is_instance_valid(_model):
		_model.let_go()
