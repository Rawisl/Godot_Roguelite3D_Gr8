class_name DemonEnemy
extends Enemy
## Base of the dark point's demons. On top of Enemy it has three things of its own:
## - an errand: a demon with business elsewhere (an altar, a black spot, a pillar) walks there instead
##   of marching on; a taunt calls it off
## - a channel with a bar over its head: it stands still for DemonData.cast_time, and a stagger, a stun
##   or death cuts it short
## - a blow of its kind between the plain swings (the Blow group of DemonData): it stands, the ground it will
##   hit shows in red, then the blow lands. What cuts a channel short cuts the blow too
## A melee swing that passes over a pedestal hurts the tower on it, whoever it was meant for. A demon
## that is killed leaves no body, only a black spot (DemonRules).

const CAST_BAR := preload("res://entities/enemy/demon/demon_cast_bar.tscn")
## Radius of a pedestal: a blow that reaches its foot reaches the tower.
const FOOTING := 1.5
## Channels, errands and the climb never stop a unit this close to where it is going.
const ARRIVE_DISTANCE := 0.6
const COLLAPSE_TIME := 0.35
## Metres the channel bar keeps above the head of a demon too tall for the bar's own height.
const CAST_BAR_GAP := 0.3
const BURST := preload("res://entities/enemy/demon/demon_burst.tscn")
## Share of the rest a blow that was cut short still costs.
const CUT_REST_SHARE := 0.5
## Game seconds a pull takes the commander.
const PULL_TIME := 0.5

## What its blow throws up, and the ground it leaves behind.
@export var blow_material: Material
@export var pool_material: Material
## Colours of its effects, drawn from blow_material when empty, and how heavy its blow looks (DemonImpact).
@export var fx_look: DemonFxLook
@export var blow_strength: float = 1.0
## Script of the move its elites have (DemonEliteMove). A path: loaded only once one of them is there.
@export_file("*.gd") var elite_move_path: String = ""

## Game seconds left of the channel, below 0 when none runs.
var cast_left: float = -1.0
var _cast_rest_left: float = 0.0
## Game seconds left of a blow's wind-up, below 0 when none runs, and until it may start another.
var blow_left: float = -1.0
var _blow_rest_left: float = 0.0
var _blow_area: DemonArea
## Wind-up and share of a hit of the blow that runs; an elite's own move may ask for others than DemonData says.
var _blow_time := 0.8
var _blow_power := 1.0
## Game seconds it still stands after its blow.
var _recover_left: float = 0.0
var _charges: Array[DemonCharge] = []
var _on_errand := false
var _cast_bar: DemonCastBar
var _elite: DemonEliteMove
## Stands in a red ward: game seconds left, and what its hit was before.
var _fury_left := 0.0
var _calm_damage := 0


func _ready() -> void:
	super()
	# A pack that came out together does not strike as one.
	_blow_rest_left = demon().blow_rest * hero_rng.randf_range(0.1, 0.6)
	var ring := get_node_or_null(^"AuraRing") as Node3D
	if ring != null:
		# In metres whatever the size of the unit: an elite is bigger, its aura is not.
		var width := demon().aura_radius * 2.0 / maxf(scale.x, 0.01)
		ring.scale = Vector3(width, 1.0, width)


## The numbers of this kind; plain defaults for a unit built without DemonData, as in a test.
func demon() -> DemonData:
	var own := data as DemonData
	return own if own != null else DemonData.new()


#region Errand and channel
func _update_state(delta: float) -> void:
	_cast_rest_left = maxf(0.0, _cast_rest_left - delta)
	_blow_rest_left = maxf(0.0, _blow_rest_left - delta)
	if is_casting():
		velocity.x = 0.0
		velocity.z = 0.0
		_tick_cast(delta)
		return
	if is_blowing():
		velocity.x = 0.0
		velocity.z = 0.0
		_tick_blow(delta)
		return
	if _tick_elite(delta):
		velocity.x = 0.0
		velocity.z = 0.0
		return
	if _recover_left > 0.0:
		_recover_left -= delta
		velocity.x = 0.0
		velocity.z = 0.0
		return
	var struck := _find_blow_target() if _may_blow() else null
	if struck != null:
		start_blow(struck)
		return
	if _may_leave() and _run_errand(delta):
		_on_errand = true
		return
	# A stun is sat out first: ending the errand looks for a new target, and that would set it walking again.
	if _on_errand and current_state != Enums.EnemyState.STAGGER:
		_end_errand()
	super(delta)


## True while the demon may follow its own business.
func _may_leave() -> bool:
	if is_dead or is_ally or spawn_grace or in_hazard_room or chase_commander_only or taunted_by_player:
		return false
	return current_state != Enums.EnemyState.SPAWN and current_state != Enums.EnemyState.STAGGER


## Does this tick of the errand and returns true, or returns false when there is none. Override.
func _run_errand(_delta: float) -> bool:
	return false


func _end_errand() -> void:
	_on_errand = false
	nav.target_desired_distance = data.attack_range if data != null else 1.0
	_retarget_now()


#region The move of an elite
## Its own move, null while it is no elite or its kind has none.
func elite_move() -> DemonEliteMove:
	if _elite == null and is_elite and elite_move_path != "":
		_elite = (load(elite_move_path) as GDScript).new() as DemonEliteMove
		_elite.setup(self)
	return _elite


func _tick_elite(delta: float) -> bool:
	var move := elite_move()
	return move != null and move.tick(delta, _may_begin_elite())


## As for a blow of its kind: not before a plain swing already begun is over. These moves go for the commander, so one
## on its side has only its plain blows.
func _may_begin_elite() -> bool:
	if is_dead or is_ally or spawn_grace or in_hazard_room or frozen_timer > 0.0 or _recover_left > 0.0 or is_casting():
		return false
	if current_state == Enums.EnemyState.SPAWN or current_state == Enums.EnemyState.STAGGER:
		return false
	return current_state != Enums.EnemyState.ATTACK or is_attacking_active or attack_windup_timer <= 0.0


func is_in_elite_move() -> bool:
	return _elite != null and _elite.running


## Shows a clip whose hit lands in that many game seconds.
func play_strike(clip: StringName, seconds: float) -> void:
	var rig := rig_model()
	if rig != null:
		rig.play_strike(clip, seconds)


## Shows a clip over and over for that many game seconds.
func hold_clip(clip: StringName, seconds: float) -> void:
	var rig := rig_model()
	if rig != null:
		rig.hold_clip(clip, seconds)


## A stun its own side brought on it: nothing keeps it off, and it lasts as long as it is told.
func stun_for(seconds: float) -> void:
	effect_ward_left = 0.0
	stun_immunity_timer = 0.0
	if apply_stun(seconds):
		stagger_timer = maxf(stagger_timer, seconds)


## Hits harder by that share for as long as a red ward renews it.
func hold_fury(share: float, seconds: float) -> void:
	if is_dead:
		return
	if _fury_left <= 0.0:
		_calm_damage = hit_damage()
		scaled_damage = maxi(_calm_damage + 1, roundi(_calm_damage * (1.0 + share)))
	_fury_left = maxf(_fury_left, seconds)


func is_furious() -> bool:
	return _fury_left > 0.0


func _update_timers(delta: float) -> void:
	super(delta)
	if _fury_left <= 0.0:
		return
	_fury_left -= delta
	if _fury_left <= 0.0:
		scaled_damage = _calm_damage


## Something carried it to another place: its way from there is a new one.
func arrive() -> void:
	velocity = Vector3.ZERO
	_reset_stuck_tracking()
	nav.target_position = nav.target_position
#endregion


## Walks to a point along the navmesh. True once there (within reach metres of it).
func walk_to(point: Vector3, reach: float = ARRIVE_DISTANCE) -> bool:
	_leave_fight()
	var gap := point - global_position
	gap.y = 0.0
	if gap.length() <= reach:
		velocity.x = 0.0
		velocity.z = 0.0
		return true
	nav.target_desired_distance = minf(reach, ARRIVE_DISTANCE)
	if nav.target_position.distance_to(point) > 0.3:
		nav.target_position = point
	var step := nav.get_next_path_position() - global_position
	step.y = 0.0
	_move_towards_direction(step if step.length_squared() > 0.01 else gap)
	return false


## An errand starts from the march: the place held at a target is given up.
func _leave_fight() -> void:
	if current_state == Enums.EnemyState.ADVANCE or current_state == Enums.EnemyState.FRENZY:
		return
	_release_melee_slot()
	_holds_hero_place = false
	change_state(Enums.EnemyState.ADVANCE)


func can_rest_tick() -> bool:
	return not is_casting() and not is_blowing() and super()


func is_casting() -> bool:
	return cast_left >= 0.0


## Starts the channel unless the demon still rests from one that was cut.
func start_cast() -> void:
	if is_casting() or _cast_rest_left > 0.0:
		return
	_leave_fight()
	show_cast()


## The channel and its bar, without the rest of it: a co-op client shows no more.
func show_cast() -> void:
	cast_left = maxf(demon().cast_time, 0.0)
	_cast_bar = CAST_BAR.instantiate() as DemonCastBar
	add_child(_cast_bar)
	_cast_bar.position.y = maxf(_cast_bar.position.y, _head_top() + CAST_BAR_GAP)


func cancel_cast() -> void:
	if not is_casting():
		return
	_cast_rest_left = demon().cast_rest
	_close_cast()
	_drop_charges()


func _tick_cast(delta: float) -> void:
	cast_left -= delta
	_cast_bar.show_progress(1.0 - cast_left / maxf(demon().cast_time, 0.01))
	if cast_left > 0.0:
		return
	_close_cast()
	_on_cast_done()


func _close_cast() -> void:
	cast_left = -1.0
	if is_instance_valid(_cast_bar):
		_cast_bar.queue_free()
	_cast_bar = null


func is_channeling() -> bool:
	return is_casting()


func interrupt_channel() -> void:
	cancel_cast()


## The channel ran to its end. Override.
func _on_cast_done() -> void:
	pass


func change_state(new_state: Enums.EnemyState) -> void:
	if new_state == Enums.EnemyState.STAGGER or new_state == Enums.EnemyState.DEAD:
		cancel_cast()
		cancel_blow()
		if _elite != null:
			_elite.cut()
		_recover_left = 0.0
	super(new_state)


func cull(reason: StringName) -> bool:
	var gone := super(reason)
	if gone:
		cancel_blow()
		if _elite != null:
			_elite.cut()
			_elite.end()
	return gone


## Standing still to channel or to strike is not being stuck.
func _is_stuck_tracked() -> bool:
	return not is_casting() and not is_blowing() and not is_in_elite_move() and _recover_left <= 0.0 and super()
#endregion


#region The blow of its kind
func is_blowing() -> bool:
	return blow_left >= 0.0


## How far the wind-up is, from 0 to 1; the model raises its arms by it.
func blow_share() -> float:
	return clampf(1.0 - blow_left / maxf(_blow_time, 0.01), 0.0, 1.0) if is_blowing() else 0.0


## How far the wind-up of a plain hit or shot is, from 0 to 1; below 0 when none runs.
func attack_share() -> float:
	if current_state != Enums.EnemyState.ATTACK or is_attacking_active or attack_windup_timer <= 0.0:
		return -1.0
	return clampf(attack_windup_timer / maxf(_get_attack_windup(), 0.05), 0.0, 1.0)


## True when nothing keeps the demon from starting its blow now. A plain swing already begun is finished first.
func _may_blow() -> bool:
	if demon().blow_range <= 0.0 or _blow_rest_left > 0.0:
		return false
	if is_dead or spawn_grace or in_hazard_room or frozen_timer > 0.0:
		return false
	if current_state == Enums.EnemyState.SPAWN or current_state == Enums.EnemyState.STAGGER:
		return false
	return current_state != Enums.EnemyState.ATTACK or is_attacking_active or attack_windup_timer <= 0.0


## The commander when it is in range, else the barrier the demon is after.
func _find_blow_target() -> Node3D:
	var hero := _get_valid_commander()
	if hero != null and _in_blow_range(_flat_distance_to(hero)) and _has_clear_way(hero.global_position):
		return hero
	var fortress := _get_valid_fortress()
	if fortress != null and fortress == current_target and _in_blow_range(_flat_distance_to(fortress) - _ring_radius(fortress)):
		return fortress
	return null


func _in_blow_range(gap: float) -> bool:
	return gap <= demon().blow_range and gap >= demon().blow_min_range


## False when a rock or a pillar stands between.
func _has_clear_way(point: Vector3) -> bool:
	var ray := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP, point + Vector3.UP, Tower.SHOT_BLOCKER_LAYER)
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


## Turns to the target and marks the ground. The mark stays where it is: whoever walks off it is not hit.
## windup and power are DemonData's unless told.
func start_blow(target: Node3D, windup: float = demon().blow_windup, power: float = demon().blow_power) -> void:
	var aim := _get_attack_point(target)
	var way := aim - global_position
	way.y = 0.0
	way = way.normalized() if way.length_squared() > 0.001 else _facing()
	rotation.y = atan2(way.x, way.z)
	var from := Vector3(global_position.x, 0.0, global_position.z)
	match demon().blow_shape:
		DemonData.BlowShape.TARGET:
			_blow_area = DemonArea.circle(Vector3(aim.x, 0.0, aim.z), demon().blow_size)
		DemonData.BlowShape.LINE:
			_blow_area = DemonArea.line(from, way, demon().blow_size, demon().blow_width)
		DemonData.BlowShape.CONE:
			_blow_area = DemonArea.cone(from, way, demon().blow_size, demon().blow_arc_deg)
		_:
			_blow_area = DemonArea.circle(from, demon().blow_size)
	_blow_time = windup
	_blow_power = power
	blow_left = maxf(windup, 0.0)
	# Red ground is a warning to the commander: a blow for its side gives none.
	if not is_ally:
		_blow_area.mark(blow_left + _hit_delay())
	_show_windup(blow_left)


## Game seconds from the end of the wind-up to the hit: the red ground stays until then. Override.
func _hit_delay() -> float:
	return 0.0


func cancel_blow() -> void:
	if not is_blowing():
		return
	blow_left = -1.0
	_blow_rest_left = demon().blow_rest * CUT_REST_SHARE
	# The copy of a co-op run winds up by the server's clock and marks no ground of its own.
	if _blow_area != null:
		_blow_area.unmark()
	_drop_charges()


func _tick_blow(delta: float) -> void:
	blow_left -= delta
	if blow_left <= 0.0:
		_land_blow()


## On the commander's side it has no business of its own any more, and what it had begun ends here.
func join_hero_side() -> void:
	cancel_cast()
	cancel_blow()
	if _elite != null:
		_elite.cut()
		_elite.end()
	_on_errand = false
	super()


func _land_blow() -> void:
	blow_left = -1.0
	_blow_rest_left = demon().blow_rest
	_recover_left = demon().blow_recover
	var strike := DemonStrike.new(self, maxi(1, roundi(hit_damage() * _blow_power)))
	strike.push = demon().blow_push
	var hero := get_tree().get_first_node_in_group(&"commander") as Node3D
	var before := _hero_hp(hero)
	var hits := strike.land_in(get_tree(), _blow_area)
	var bled := _hero_hp(hero) < before
	_sound_attack(&"enemy_siege")
	_show_burst()
	if bled and demon().blow_pull > 0.0:
		hero.call(&"apply_pull", global_position, demon().blow_pull * 2.0 / PULL_TIME, PULL_TIME)
	if demon().pool_seconds > 0.0:
		_lay_pool()
	_after_blow(hits, hero if bled else null)


## What the blow of this kind does besides its damage. hits is all it touched, bled the commander when it lost
## HP to it, else null; always null for a demon on the commander's side. Override.
func _after_blow(_hits: Array[Node3D], _bled: Node3D) -> void:
	pass


func _show_burst() -> void:
	var burst := BURST.instantiate() as DemonBurst
	get_parent().add_child(burst)
	burst.burst(_blow_area, blow_material, look_of_fx(), blow_strength)


## What its blow builds in code, for the shader warm-up (ShaderWarmup).
func get_warmup_nodes() -> Array[Node]:
	var nodes: Array[Node] = []
	if blow_material != null:
		nodes.append(DemonBurst.sample(blow_material))
	return nodes


func look_of_fx() -> DemonFxLook:
	return fx_look if fx_look != null else DemonFxLook.of_material(blow_material)


## Energy gathering for the blow. The base shows nothing; a kind overrides it with charge_on.
func _show_windup(_seconds: float) -> void:
	pass


## Gathers energy on a part of the model for the wind-up; gone when the blow or the channel is cut short.
## See DemonCharge.gather.
func charge_on(part_name: String, seconds: float, size: float = 1.0, offset := Vector3.ZERO) -> void:
	var place := place_on(part_name, offset)
	_charges = _charges.filter(func(charge: Variant) -> bool: return is_instance_valid(charge))
	if not place.is_empty():
		_charges.append(DemonCharge.gather(place[0], seconds, look_of_fx(), size * model_size(), place[1]))


## A part of the model for an effect to hang on, and where on it: offset is from the joint of the part. [node, offset],
## or empty without that part.
func place_on(part_name: String, offset := Vector3.ZERO) -> Array:
	var rig := rig_model()
	if rig != null:
		return rig.anchor_at(part_name, offset)
	var part := find_child(part_name, true, false) as Node3D
	return [part, offset] if part != null else []


func part_of_model(part_name: String) -> Node3D:
	var place := place_on(part_name)
	return place[0] if not place.is_empty() else null


## Its model when that is a skin over a skeleton, else null.
func rig_model() -> DemonRigModel:
	var holder := get_node_or_null(^"Model")
	return holder.get_child(0) as DemonRigModel if holder != null and holder.get_child_count() > 0 else null


## How big its model is drawn beside the one that was made, the size of an elite aside: effects set by that model go by it.
func model_size() -> float:
	var rig := rig_model()
	return rig.scale.x if rig != null else 1.0


func _drop_charges() -> void:
	for charge in _charges:
		if is_instance_valid(charge):
			charge.stop()
	_charges.clear()


## Under the blow: all of a cone, or a circle round the point it struck.
func _lay_pool() -> void:
	var ground := _blow_area
	if ground.shape != DemonArea.Shape.CONE:
		ground = DemonArea.circle(_blow_area.origin, demon().pool_radius)
	var pool := DemonPool.create()
	get_parent().add_child(pool)
	pool.lay(ground, demon().pool_seconds, demon().pool_interval, demon().pool_slows,
			DemonStrike.new(self, maxi(1, roundi(hit_damage() * demon().pool_power))), pool_material)


func _hero_hp(hero: Node3D) -> int:
	var hero_health := hero.get(&"health") as HealthComponent if hero != null else null
	return hero_health.hp if hero_health != null else 0
#endregion


#region Blows
## This unit's hit as the wave scaled it.
func hit_damage() -> int:
	if scaled_damage > 0:
		return scaled_damage
	return data.base_damage if data != null else 1


func _execute_melee_strike() -> void:
	super()
	if is_ally:
		return
	var reach := _melee_reach() + FOOTING
	for node in get_tree().get_nodes_in_group(&"tower_wall"):
		var tower := node as Tower
		if tower == null or tower == current_target or tower.health.hp <= 0:
			continue
		if _flat_distance_to(tower) <= reach and _in_swing_arc(tower):
			tower.take_damage(DamageInfo.new(hit_damage(), data.damage_type, self))
#endregion


#region Death
## Whether its death leaves a black spot on the ground. Override.
func leaves_spot() -> bool:
	return not is_ally and not cleansed


func _on_died() -> void:
	var was_alive := not is_dead
	super()
	if is_dead and _elite != null:
		_elite.cut()
		_elite.end()
	if not was_alive or not is_dead or not leaves_spot():
		return
	var rules := DemonRules.find(get_tree())
	if rules != null:
		rules.drop_spot(global_position)


## No body stays: the model caves in and is gone.
func _play_death_anim() -> void:
	var model := get_node_or_null(^"Model") as Node3D
	if model == null or not is_inside_tree():
		queue_free()
		return
	var fall := create_tween()
	fall.tween_property(model, ^"scale", Vector3(1.3, 0.05, 1.3), COLLAPSE_TIME).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	fall.tween_callback(queue_free)
#endregion
