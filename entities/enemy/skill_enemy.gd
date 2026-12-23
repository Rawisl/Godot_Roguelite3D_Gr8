class_name SkillEnemy
extends Enemy
## Base of the units that have a skill: the cave monsters and the regular units of the arena. While a
## skill runs it takes the place of the usual state machine; a stagger, a stun or death cuts it short.
## Timers, gravity, avoidance and moving stay with Enemy.
## An arena unit takes its skill's numbers from EnemyData.skill and has no skill without one. The cave
## monsters keep theirs in their own data classes.

const CASTER_GROUP := &"enemy_skill_caster"
## Seconds before the first use, so a unit does not open with its skill the moment it appears.
const OPENING_DELAY := 1.5
const ARROW_SCENE := preload("res://entities/projectile/enemy_projectile.tscn")
## A unit walking its own way that gets no further than this in BLOCKED_AFTER seconds is against
## something: it goes back to the usual state machine for BLOCKED_REST seconds.
const BLOCKED_STEP := 0.4
const BLOCKED_AFTER := 1.2
const BLOCKED_REST := 3.0
const HERO_CONTACT := 2.5

var skill: StringName = &""
var skill_time := 0.0
var skill_cooldown := OPENING_DELAY
## True while the unit keeps a place of its own near the commander instead of walking its lane.
var holding_ground := false

## Ground warnings of the running skill: [kind, position].
var _warnings: Array[Array] = []
var _anchor := Vector3.ZERO
var _anchor_time := 0.0
var _blocked_left := 0.0


func _update_state(delta: float) -> void:
	if skill != &"":
		skill_time += delta
		velocity.x = 0.0
		velocity.z = 0.0
		_tick_skill(delta)
		return
	skill_cooldown = maxf(0.0, skill_cooldown - delta)
	var held := holding_ground
	holding_ground = false
	_blocked_left = maxf(0.0, _blocked_left - delta)
	if _is_free_to_act():
		if _blocked_left <= 0.0 and _hold_ground(delta):
			holding_ground = true
			_watch_blocked(delta)
			return
		_anchor_time = 0.0
		if held:
			change_state(Enums.EnemyState.ADVANCE)
		# A swing being wound up lands first: a skill does not eat it.
		if skill_cooldown <= 0.0 and not _is_mid_swing() and _may_use_skill():
			_try_skill()
			if skill != &"":
				return
	super(delta)


## True once the unit has turned on the commander by the campaign's rules (the roll as the commander
## comes near, a blow from them, a taunt). Only then does it use a skill on them or hold ground by
## them; walking past on its lane, it leaves them be like any campaign unit.
func is_after_hero() -> bool:
	return current_target != null and is_instance_valid(current_target) and _is_hero(current_target)


## True when the unit may start a skill now. Override for a unit that uses its skill on something else
## than the commander it is after.
func _may_use_skill() -> bool:
	return is_after_hero() and (data.skill == null or (has_skill() and has_cast_room()))


## True for an arena unit whose data gives it a skill it may use: some are for elites only, and in the
## tutorial an elite is only bigger and stronger.
func has_skill() -> bool:
	if data == null or data.skill == null:
		return false
	if not data.skill.elite_only:
		return true
	return has_elite_skill()


## True for an elite outside the tutorial: it has the elite part of its skill.
func has_elite_skill() -> bool:
	if not is_elite:
		return false
	var run_state := get_tree().get_first_node_in_group(&"run_state") as RunState
	return run_state == null or not run_state.is_tutorial


## True while fewer than GameConfig.enemy_skill_max_casters arena units are using a skill on the
## commander, so a crowd of elites does not cover the ground in warnings.
func has_cast_room() -> bool:
	return get_tree().get_node_count_in_group(CASTER_GROUP) < GameConfig.enemy_skill_max_casters


func _is_mid_swing() -> bool:
	return current_state == Enums.EnemyState.ATTACK and attack_windup_timer > 0.0 and not is_attacking_active


## Its own walking takes no notice of walls, so it is checked here: pushing on without getting
## anywhere hands the unit back to the path-finding (and its anti-stuck rules).
func _watch_blocked(delta: float) -> void:
	if skill != &"" or Vector2(velocity.x, velocity.z).length_squared() < 0.04:
		_anchor_time = 0.0
		return
	if _anchor_time <= 0.0:
		_anchor = global_position
	_anchor_time += delta
	if _anchor_time < BLOCKED_AFTER:
		return
	_anchor_time = 0.0
	# Pressed against the commander is not against a wall.
	if flat_distance(_anchor) < BLOCKED_STEP and hero_within(HERO_CONTACT) == null:
		_blocked_left = BLOCKED_REST
		holding_ground = false


## Walks towards point along the navmesh, round what stands in the way.
func walk_to(point: Vector3) -> void:
	var way := point - global_position
	if _has_navmesh():
		if nav.target_position.distance_to(point) > 0.5:
			nav.target_position = point
		var next := nav.get_next_path_position() - global_position
		if Vector2(next.x, next.z).length_squared() > 0.04:
			way = next
	_move_towards_direction(way)


## Walks off in a direction; where that leads off the floor it goes along the wall instead.
func walk_along(way: Vector3) -> void:
	way = way.normalized()
	if not _has_navmesh():
		_move_towards_direction(way)
		return
	var map := get_world_3d().navigation_map
	for turn: float in [0.0, PI * 0.35, -PI * 0.35, PI * 0.6, -PI * 0.6]:
		var goal := global_position + way.rotated(Vector3.UP, turn) * 2.5
		var floor_at := NavigationServer3D.map_get_closest_point(map, goal)
		if Vector2(floor_at.x - goal.x, floor_at.z - goal.z).length() < 0.6:
			walk_to(goal)
			return
	velocity.x = 0.0
	velocity.z = 0.0


## A leap, a hop or a charge goes where it was aimed: dodging round others would stop it short.
func _steers_without_avoidance() -> bool:
	return skill != &"" or super()


## True while a skill cannot be knocked out of the unit by blows. Override.
func is_steady() -> bool:
	return false


func _ignores_knockback() -> bool:
	return is_steady() or super()


func _take_poise_hit(info: DamageInfo) -> bool:
	return true if is_steady() else super(info)


func _start_sword_nudge(info: DamageInfo) -> void:
	if not is_steady():
		super(info)


## Moves the unit its own way this tick, in place of the usual state machine; true when it did.
## Override.
func _hold_ground(_delta: float) -> bool:
	return false


## Keeping its place by the commander, or casting there, is not being stuck.
func _is_stuck_tracked() -> bool:
	return skill == &"" and not holding_ground and super()


## True while the unit is walking or fighting, so a skill may start.
func _is_free_to_act() -> bool:
	return current_state == Enums.EnemyState.ADVANCE or current_state == Enums.EnemyState.CHASE \
			or current_state == Enums.EnemyState.ATTACK or current_state == Enums.EnemyState.FRENZY


## Starts a skill if its moment has come. Override.
func _try_skill() -> void:
	pass


## One tick of the running skill. Override.
func _tick_skill(_delta: float) -> void:
	pass


## The skill was cut short. Override to put the model back.
func _on_skill_cancelled() -> void:
	pass


func start_skill(id: StringName) -> void:
	change_state(Enums.EnemyState.ADVANCE)
	if data.skill != null and _counts_as_caster():
		add_to_group(CASTER_GROUP)
	skill = id
	skill_time = 0.0
	velocity.x = 0.0
	velocity.z = 0.0


## True when the running skill takes one of the places of has_cast_room. Override for a skill that is
## not aimed at the commander.
func _counts_as_caster() -> bool:
	return true


func end_skill(cooldown: float) -> void:
	skill = &""
	if is_in_group(CASTER_GROUP):
		remove_from_group(CASTER_GROUP)
	skill_cooldown = cooldown
	_warnings.clear()
	if not is_dead and current_state != Enums.EnemyState.STAGGER:
		_play_locomotion_anim()


func cancel_skill(cooldown: float = OPENING_DELAY) -> void:
	if skill == &"":
		return
	for warning in _warnings:
		EventBus.telegraph_cancelled.emit(warning[0], warning[1])
	_on_skill_cancelled()
	end_skill(cooldown)


func change_state(new_state: Enums.EnemyState) -> void:
	if new_state == Enums.EnemyState.STAGGER or new_state == Enums.EnemyState.DEAD:
		cancel_skill()
	super(new_state)


## Red circle on the ground that fills over duration.
func warn_circle(kind: StringName, at: Vector3, radius: float, duration: float) -> void:
	_warnings.append([kind, at])
	EventBus.telegraph_started.emit(kind, at, radius, duration)


## Red strip from here along forward.
func warn_line(kind: StringName, forward: Vector3, reach: float, width: float, duration: float) -> void:
	_warnings.append([kind, global_position])
	EventBus.melee_telegraph_started.emit(kind, global_position, forward, reach, 0.0, width, duration)


## Red cone in front of the unit, arc_deg wide.
func warn_cone(kind: StringName, forward: Vector3, reach: float, arc_deg: float, duration: float) -> void:
	_warnings.append([kind, global_position])
	EventBus.melee_telegraph_started.emit(kind, global_position, forward, reach, arc_deg, 0.0, duration)


## The commander when it is on the field and within range metres, else null.
func hero_within(distance: float) -> Node3D:
	var hero := _get_valid_commander()
	if hero == null or flat_distance(hero.global_position) > distance:
		return null
	return hero


func flat_distance(to: Vector3) -> float:
	return Vector2(to.x - global_position.x, to.z - global_position.z).length()


func face(point: Vector3) -> void:
	var to := point - global_position
	if Vector2(to.x, to.z).length_squared() > 0.001:
		rotation.y = atan2(to.x, to.z)


## Walks this tick's step so the unit is at point when seconds_left runs out.
func glide_to(point: Vector3, seconds_left: float, delta: float) -> void:
	var step := maxf(seconds_left, delta)
	velocity.x = (point.x - global_position.x) / step
	velocity.z = (point.z - global_position.z) / step


## Lifts the model alone, so a leap shows while the body stays on the floor.
func set_model_height(height: float) -> void:
	var model := get_node_or_null(^"Model") as Node3D
	if model != null:
		model.position.y = height


## Hits the commander if it stands within radius of centre. Returns true on a hit that landed.
func strike_hero(centre: Vector3, radius: float, damage_mult: float, knockback: float) -> bool:
	var hero := _get_valid_commander()
	if hero == null or not hero.has_method(&"take_damage"):
		return false
	var away := hero.global_position - centre
	away.y = 0.0
	if away.length() > radius:
		return false
	var base := scaled_damage if scaled_damage > 0 else data.base_damage
	var direction := away.normalized() if away.length_squared() > 0.001 else _facing()
	var info := DamageInfo.new(roundi(base * damage_mult), data.damage_type, self, knockback, direction)
	if hero.has_method(&"is_untouchable") and hero.is_untouchable():
		return false
	# A dodge through the blow is a miss: no slow either. The commander still gets the call.
	var dodged: bool = hero.get(&"is_dodging") == true
	hero.take_damage(info)
	return not dodged


## Hits the commander if it stands in the cone from this unit along forward. True on a hit that landed.
func strike_cone(forward: Vector3, reach: float, arc_deg: float, damage_mult: float, knockback: float) -> bool:
	var hero := _get_valid_commander()
	if hero == null or not in_cone(hero.global_position - global_position, forward, reach, arc_deg):
		return false
	return hurt_commander(hero, roundi(hit_damage() * damage_mult), data.damage_type, self, knockback,
			hero.global_position - global_position)


## Hits the commander if it stands on the strip from this unit along forward. True on a hit that landed.
func strike_line(forward: Vector3, reach: float, width: float, damage_mult: float, knockback: float) -> bool:
	var hero := _get_valid_commander()
	if hero == null or not in_strip(hero.global_position - global_position, forward, reach, width):
		return false
	return hurt_commander(hero, roundi(hit_damage() * damage_mult), data.damage_type, self, knockback, forward)


## True when offset (flat, from the blow's origin) lies in the cone along forward.
static func in_cone(offset: Vector3, forward: Vector3, reach: float, arc_deg: float) -> bool:
	offset.y = 0.0
	if offset.length() > reach:
		return false
	return offset.length_squared() < 0.0001 or rad_to_deg(forward.angle_to(offset)) <= arc_deg * 0.5


## True when offset (flat, from the blow's origin) lies on the strip along forward.
static func in_strip(offset: Vector3, forward: Vector3, reach: float, width: float) -> bool:
	offset.y = 0.0
	var way := Vector3(forward.x, 0.0, forward.z).normalized()
	var along := offset.dot(way)
	return along >= 0.0 and along <= reach and (offset - way * along).length() <= width * 0.5


## One hit on the commander from a skill or from something a skill left in the world, whose source may
## be gone by then. A dodge or the fortress quarter makes it a miss. Returns true on a hit that landed.
static func hurt_commander(hero: Node3D, amount: int, type: Enums.DamageType, from: Variant, knockback: float,
		away: Vector3, is_dot := false) -> bool:
	if hero == null or not is_instance_valid(hero) or not hero.has_method(&"take_damage") or amount <= 0:
		return false
	if hero.has_method(&"is_untouchable") and hero.is_untouchable():
		return false
	away.y = 0.0
	var direction := away.normalized() if away.length_squared() > 0.001 else Vector3.FORWARD
	var info := DamageInfo.new(amount, type, from, knockback, direction)
	info.is_dot = is_dot
	info.is_area = true
	var dodged: bool = hero.get(&"is_dodging") == true
	hero.take_damage(info)
	return not dodged


## Slows the commander: pct off its speed for duration seconds. A stronger slow already on it wins.
func slow_hero(pct: float, duration: float) -> void:
	var hero := _get_valid_commander()
	if hero != null:
		slow_commander(hero, pct, duration)


static func slow_commander(hero: Node3D, pct: float, duration: float) -> void:
	if hero.has_method(&"is_untouchable") and hero.is_untouchable():
		return
	var status: Variant = hero.get(&"status")
	var stats: Variant = hero.get(&"stats")
	if status is StatusComponent:
		var longest: float = stats.commander_slow_max_duration if stats != null else 3.0
		(status as StatusComponent).apply(StatusComponent.SLOW, pct, duration, longest)


## The unit's blow as the wave scaled it.
func hit_damage() -> int:
	return scaled_damage if scaled_damage > 0 else data.base_damage


## Looses an arrow at target from height metres up, as Archer does.
func shoot(target: Node3D, height: float) -> void:
	var aim := target.global_position
	if target is CharacterBody3D or target is StaticBody3D:
		aim.y += 0.9
	var arrow := ARROW_SCENE.instantiate() as Projectile
	get_parent().add_child(arrow)
	arrow.launch(global_position + Vector3.UP * height, aim, hit_damage(), self, data.damage_type, true, 2.5,
			target, data.projectile_speed)
	_sound_attack(&"enemy_bow")


## A unit born of this one as it dies, set up like any of its wave and counted for it. The caller
## adds it to the tree (deferred), and makes it before this unit is counted out, or the wave could
## read as cleared in between.
func make_offspring(scene: PackedScene) -> Enemy:
	var child := scene.instantiate() as Enemy
	child.position = position
	child.rotation.y = rotation.y
	child.lane_path = lane_path
	child.reward_scale = reward_scale
	child.in_hazard_room = in_hazard_room
	child.apply_wave_scale(wave_hp_mult, wave_dmg_mult, wave_speed_mult, spawn_wave, scale_config)
	# Born in the fight: no spawn zone to walk out of, so no protection either.
	child.spawn_grace = false
	child.is_in_spawn_zone = false
	child.change_state(Enums.EnemyState.ADVANCE)
	var waves := get_tree().get_first_node_in_group(&"wave_manager") as WaveManager
	if waves != null and not in_hazard_room:
		waves.register_wave_unit(child)
	return child


## Plays clip unless it is already playing.
func keep_clip(clip: StringName) -> void:
	if anim_player != null and anim_player.current_animation != clip:
		play_anim(clip)
