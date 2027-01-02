class_name BossEnemy
extends Enemy
## Shared base of every boss. Holds what the bosses have in common: the armored, transition and
## exposed phases with their resist table, Enrage, the Hazard Trial flag, the utility AI's
## bookkeeping (RNG, push-on and away timers, scores), target picking between the commander and
## structures, turning between moves, the stuck ladder, and the reach helpers (sector
## test against the nearest point of a target's collider, for the AI's reach prediction).
## A concrete boss extends this and overrides the hooks at the bottom: it owns its moves, its
## animation and its brain.

## The fastest run lead_commander reckons with, in metres per second.
const LEAD_SPEED_MAX := 6.5

var current_phase: Enums.BossPhase = Enums.BossPhase.ARMORED
var current_armor_hp: int = 1200
var max_armor_hp: int = 1200
var current_core_hp: int = 900
var max_core_hp: int = 900
var phase_broken: bool = false
## True up to GameConfig.armorless_boss_last_wave: the boss starts with its core bare.
var armorless: bool = false
## The combat lesson has a full core without an armor layer.
var practice_boss := false
var is_enraged: bool = false

## Breaks ties between close scores; seeded from the run so a replay makes the same choices.
var _ai_rng: RandomNumberGenerator = null
## Last action the utility AI picked and the scores behind it, for the debug scenes.
var last_decision: StringName = &""
var last_scores: Dictionary = {}
## Seconds the commander has stayed where the boss cannot hit it; pushes the boss on to structures.
var t_away: float = 0.0
## Game seconds left in which the boss ignores the commander after pushing on.
var push_commit_left: float = 0.0
var _pushing: bool = false
## True after the boss left the commander to push on, until it picks a commander move again.
var _left_commander: bool = false
## Seconds the commander has stood in reach without a break.
var _in_reach_time: float = 0.0
var _think_timer: float = 0.0
## Set on the boss copy spawned inside the Hazard Trial room: an easier moveset, no structures to
## push on to, and a faster turn.
var in_hazard_trial: bool = false
## The arena boss while the fight runs in the Hazard room: hidden, still, not a target.
var away_in_hazard: bool = false
## Game seconds left of the stun from the Hazard pillars. Bosses refuse apply_stun, so this one
## has its own clock: the boss stands, does not think and does not attack.
var hazard_stun_left: float = 0.0
## The room boss stands in its idle pose and does nothing while the room is being shown and the
## pillars rise; HazardTrial lets it go with set_hazard_hold(false).
var hazard_hold: bool = false
var _stun_stars: Node3D
var _away_layers := Vector2i.ZERO

var _transition_timer: float = 0.0
var _cached_boss_melee_point: Node3D = null
## How close to boss_melee_point the boss stops before attacking the Fortress.
const BOSS_POINT_ARRIVE_DISTANCE := 0.2
## Within this distance of boss_melee_point the boss walks straight onto it, without avoidance.
const BOSS_POINT_DIRECT_APPROACH := 2.0

## Minimum interval between boss stuck-progress checks, wider than Enemy's 0.3s nav_progress tick.
const BOSS_STUCK_CHECK_INTERVAL := 1.0

var _stuck_timer: float = 0.0
var _stuck_check_timer: float = 0.0
var _last_stuck_progress: float = -INF
## Instance id of the target the stuck progress is measured toward; a new target starts it over.
var _boss_stuck_target_id: int = 0
var _normal_progress_timer: float = 0.0
## Hurt boxes that follow a bone: the shape, the bone's index in _hurt_skeleton, and the box's
## transform relative to the bone at the rest pose.
var _hurt_skeleton: Skeleton3D
var _bone_shapes: Array[CollisionShape3D] = []
var _bone_indices: PackedInt32Array = PackedInt32Array()
var _bone_offsets: Array[Transform3D] = []
var _current_stuck_tier: int = 0


func _ready() -> void:
	super._ready()
	if not is_ally:
		add_to_group(&"boss")
	_size_hurt_box()
	_init_boss_stats()
	if not is_ally:
		EventBus.boss_enraged.connect(enter_enrage)
	_use_large_navmesh.call_deferred()


## Builds the hurt boxes from BossData.hurt_parts (at most MAX_HURT_PARTS); no parts keeps the
## shape the scene has. The first part uses the scene's shape, the rest are extra shapes of the
## HurtBox. Safe to call again (the centipede does after scaling its model): extra shapes are
## reused and surplus ones removed.
func _size_hurt_box() -> void:
	var boss_data := data as BossData
	if boss_data == null or boss_data.hurt_parts.is_empty() or _hurt_shape == null:
		return
	var parts := boss_data.hurt_parts
	if parts.size() > BossData.MAX_HURT_PARTS:
		push_warning("BossEnemy: %d hurt parts given, only the first %d are built." % [parts.size(), BossData.MAX_HURT_PARTS])
	var count := mini(parts.size(), BossData.MAX_HURT_PARTS)
	var hurt_box := _hurt_shape.get_parent()
	for i in count:
		var shape_node := _hurt_shape
		if i > 0:
			var shape_name := "HurtShape%d" % i
			shape_node = hurt_box.get_node_or_null(shape_name) as CollisionShape3D
			if shape_node == null:
				shape_node = CollisionShape3D.new()
				shape_node.name = shape_name
				hurt_box.add_child(shape_node)
		_size_box(shape_node, _box_v3(parts[i].size), _box_v3(parts[i].center))
	var extra := count
	while true:
		var surplus := hurt_box.get_node_or_null("HurtShape%d" % extra) as CollisionShape3D
		if surplus == null:
			break
		hurt_box.remove_child(surplus)
		surplus.free()
		extra += 1
	_collect_hurt_shapes()
	_bind_hurt_bones(parts, count)


## Remembers, for every part with a bone, where its box sits relative to that bone at the rest
## pose (in the boss's own space), so _update_hurt_parts can carry the box along with the bone.
func _bind_hurt_bones(parts: Array[HurtPart], count: int) -> void:
	_bone_shapes.clear()
	_bone_indices.clear()
	_bone_offsets.clear()
	_hurt_skeleton = null
	var skeletons := find_children("*", "Skeleton3D", true, false)
	if skeletons.is_empty():
		return
	var skeleton := skeletons[0] as Skeleton3D
	var boss_inv := global_transform.affine_inverse()
	for i in count:
		if parts[i].bone == &"":
			continue
		var idx := skeleton.find_bone(parts[i].bone)
		if idx < 0:
			push_warning("BossEnemy: hurt part bone '%s' not found, its box stays put." % parts[i].bone)
			continue
		var bone_rest := (boss_inv * skeleton.global_transform * skeleton.get_bone_global_rest(idx)).orthonormalized()
		var shape_node := _hurt_shapes[i]
		var box_in_boss := boss_inv * shape_node.global_transform
		_bone_shapes.append(shape_node)
		_bone_indices.append(idx)
		_bone_offsets.append(bone_rest.affine_inverse() * box_in_boss)
	if not _bone_shapes.is_empty():
		_hurt_skeleton = skeleton


## Moves every bone-following hurt box to its bone's current pose. The skeleton's scale is dropped
## so a scaled model does not stretch the box.
func _update_hurt_parts() -> void:
	if _hurt_skeleton == null or is_dead or not is_inside_tree():
		return
	var skeleton_in_world := _hurt_skeleton.global_transform
	var boss_xform := global_transform
	var boss_inv := boss_xform.affine_inverse()
	for i in _bone_shapes.size():
		var bone_pose := (boss_inv * skeleton_in_world * _hurt_skeleton.get_bone_global_pose(_bone_indices[i])).orthonormalized()
		_bone_shapes[i].global_transform = boss_xform * bone_pose * _bone_offsets[i]


## Paths on the navmesh baked for the large agent (BossData.nav_layers), which keeps a wide enough
## way to the gate and to boss_melee_point. A map without that navmesh (a test arena) keeps the
## regular one so the boss can still walk.
func _use_large_navmesh() -> void:
	var boss_data := data as BossData
	if boss_data == null or boss_data.nav_layers == 0 or not is_inside_tree():
		return
	# Regions join the map on its next sync.
	await get_tree().physics_frame
	if not is_instance_valid(self) or not is_inside_tree():
		return
	var map := nav.get_navigation_map()
	for region in NavigationServer3D.map_get_regions(map):
		if NavigationServer3D.region_get_navigation_layers(region) & boss_data.nav_layers:
			nav.navigation_layers = boss_data.nav_layers
			return
	push_warning("BossEnemy: no navmesh on layers %d, the boss walks on the regular one." % boss_data.nav_layers)


func _exit_tree() -> void:
	if EventBus.boss_enraged.is_connected(enter_enrage):
		EventBus.boss_enraged.disconnect(enter_enrage)


## A hit of the commander's, whether it gets through or not, has the boss go for it from farther
## for a while.
func _remember_attacker(info: DamageInfo) -> void:
	if is_instance_valid(info.source) and _is_hero(info.source):
		provoked_by_player = true
		provoked_timer = GameConfig.aggro_duration


## Faster movement, quicker stomps and harder hits for the rest of the fight. Idempotent.
func enter_enrage() -> void:
	if is_enraged or is_dead:
		return
	is_enraged = true
	speed_multiplier *= GameConfig.enrage_speed_mult


## The boss bar and the music follow the wave's boss, never one that fights for the commander.
func _tell_hp(armor: int, core: int, phase: StringName) -> void:
	if not is_ally:
		EventBus.boss_hp_changed.emit(armor, core, phase)


func _tell_phase(phase: StringName) -> void:
	if is_ally:
		return
	EventBus.boss_phase_changed.emit(phase)
	# The bar and the music follow the signal; the boss is named as well, or every other would turn with it.
	if CoopMode.is_server() and coop_number() != 0:
		CoopMode.tell(["boss_phase", coop_number(), phase])


## Co-op server: the number the players know this unit by, 0 before they do.
func coop_number() -> int:
	var scenery := CoopMode.link as CoopScenery
	return scenery.id_of.call(self) if scenery != null and scenery.id_of.is_valid() else 0


func _init_boss_stats() -> void:
	var boss_data := data as BossData
	if boss_data != null:
		max_armor_hp = boss_data.get_scaled_armor_hp(wave_hp_mult)
		max_core_hp = boss_data.get_scaled_core_hp(wave_hp_mult)
		armorless = practice_boss or is_ally \
				or (spawn_wave >= GameConfig.mid_boss_first_wave and spawn_wave <= GameConfig.armorless_boss_last_wave)
		if armorless:
			# The armour's share of health moves to the core as it is.
			if not practice_boss:
				max_core_hp += max_armor_hp
			max_armor_hp = 0
			phase_broken = true
			current_phase = Enums.BossPhase.EXPOSED
		current_armor_hp = max_armor_hp
		current_core_hp = max_core_hp
		if health != null:
			health.max_hp = max_armor_hp + max_core_hp
			health.hp = health.max_hp
		_tell_hp(current_armor_hp, current_core_hp, _get_phase_name())
		_tell_phase(_get_phase_name())


## Makes the armour and the core factor times as big, and what is left of them with it.
func scale_hp(factor: float) -> void:
	max_armor_hp = roundi(max_armor_hp * factor)
	max_core_hp = maxi(1, roundi(max_core_hp * factor))
	current_armor_hp = mini(roundi(current_armor_hp * factor), max_armor_hp)
	if current_core_hp > 0:
		current_core_hp = clampi(roundi(current_core_hp * factor), 1, max_core_hp)
	if health != null:
		health.max_hp = max_armor_hp + max_core_hp
		health.hp = current_core_hp + current_armor_hp
	EventBus.boss_hp_changed.emit(current_armor_hp, current_core_hp, _get_phase_name())


## Makes a boss about to spawn size times as big: its body and hurt boxes grow with the node, and the
## reach of its attacks (_sized_fields) in a copy of its data, so the warnings on the ground follow.
func set_size(size: float) -> void:
	scale = Vector3.ONE * size
	if data == null:
		return
	data = data.duplicate() as EnemyData
	for field in _sized_fields():
		data.set(field, float(data.get(field)) * size)


## Marks a boss about to spawn as elite: only the purple column, its strength is set by the spawner.
func mark_elite() -> void:
	is_elite = true
	if _markers != null:
		_markers.refresh()


func elite_aura_size() -> Vector2:
	var boss_data := data as BossData
	return boss_data.elite_aura_size if boss_data != null else super.elite_aura_size()


## Distances in the data that belong to the boss's attacks, so they grow with it.
func _sized_fields() -> Array[StringName]:
	return []


func apply_wave_scale(hp_mult: float, dmg_mult: float, p_speed_mult: float, wave_num: int = 1, p_scale_config: ScaleConfig = null) -> void:
	super.apply_wave_scale(hp_mult, dmg_mult, p_speed_mult, wave_num, p_scale_config)
	_init_boss_stats()


func _physics_process(delta: float) -> void:
	_update_hurt_parts()
	if hazard_hold:
		velocity = Vector3.ZERO
		_tick_status(delta)
		return
	if hazard_stun_left > 0.0:
		velocity = Vector3.ZERO
		_tick_status(delta)
		hazard_stun_left = maxf(0.0, hazard_stun_left - delta)
		_tick_hazard_stun_anim(hazard_stun_left)
		if hazard_stun_left <= 0.0:
			_end_hazard_stun()
		return
	if current_phase == Enums.BossPhase.TRANSITION:
		velocity = Vector3.ZERO
		_tick_status(delta)
		_transition_timer -= delta
		if _transition_timer <= 0.0:
			_on_transition_finished()
		return
	if _locks_movement():
		velocity.x = 0.0
		velocity.z = 0.0
	super._physics_process(delta)
	if _locks_movement():
		velocity.x = 0.0
		velocity.z = 0.0
	_update_stuck_detection(delta)


func _turn_toward_target(delta: float) -> void:
	if current_target == null or not is_instance_valid(current_target):
		return
	# The target itself, not its attack point: at a structure that point is where the boss stands.
	var look_dir := current_target.global_position - global_position
	look_dir.y = 0.0
	if look_dir.length_squared() > 0.001:
		rotation.y = _turn_limited(rotation.y, atan2(look_dir.x, look_dir.z), delta)


## Phase 2 and Enrage turn the boss faster by the same ratio they shorten its attack interval.
func _turn_limited(from_yaw: float, to_yaw: float, delta: float) -> float:
	var boss_data := data as BossData
	if boss_data == null:
		return to_yaw
	return from_yaw + clampf(angle_difference(from_yaw, to_yaw), -get_turn_rate_rad() * delta, get_turn_rate_rad() * delta)


## Top turning speed between moves, in radians per second.
func get_turn_rate_rad() -> float:
	var boss_data := data as BossData
	if boss_data == null:
		return INF
	var rate := boss_data.ai_turn_rate_deg * _combo_speed()
	if in_hazard_trial:
		rate *= boss_data.hazard_turn_rate_mult
	return deg_to_rad(rate)


## Gives the shape its own box of this size and centre. The scene's shape is shared by every
## instance, so each boss sizes its own copy. A shape that is not a box is replaced by a box.
func _size_box(shape_node: CollisionShape3D, size: Vector3, center: Vector3) -> void:
	if shape_node == null:
		return
	var box: BoxShape3D
	if shape_node.shape is BoxShape3D:
		box = (shape_node.shape as BoxShape3D).duplicate() as BoxShape3D
	else:
		box = BoxShape3D.new()
	box.size = size
	shape_node.shape = box
	shape_node.position = center


## Maps a box size or centre from BossData into the boss's own space. A boss that scales its body
## (the centipede's model_scale) overrides it.
func _box_v3(value: Vector3) -> Vector3:
	return value


## The resisted type's reduction for the current phase; an armorless boss starts EXPOSED.
func get_resist(dmg_type: Enums.DamageType) -> float:
	var boss_data := data as BossData
	if boss_data == null:
		return 1.0
	return boss_data.get_resist(dmg_type, current_phase)


## Only a tower's hits have no type; the tower itself may be gone by the time its shot lands.
func get_taken_mult(info: DamageInfo = null) -> float:
	var mult := super.get_taken_mult(info)
	return mult * GameConfig.tower_boss_damage_mult if info != null and info.typeless else mult


func take_damage(damage_input: Variant, p_damage_type: Enums.DamageType = Enums.DamageType.PHYSICAL) -> int:
	if net_link != null:
		return net_link.send_hit(damage_input as DamageInfo)
	if is_dead or spawn_grace or away_in_hazard:
		return 0

	var info: DamageInfo = null
	if damage_input is DamageInfo:
		info = damage_input
	elif damage_input is int:
		info = DamageInfo.new(damage_input, p_damage_type)

	if info == null or (is_ally and BattleSide.is_hero_side(info.source)):
		return 0

	_credit_ally_hit(info)
	_remember_attacker(info)

	var effective_damage: int = DamageCalc.resolve(info, self)
	if effective_damage <= 0:
		if info.immune and info.is_from_commander():
			EventBus.damage_immune.emit(self, info)
		return 0

	if effective_damage >= 1 and health != null and not health.hit_by_commander:
		if info != null and (info.hit_by_commander or info.is_from_commander()):
			health.hit_by_commander = true

	var actual_damage := 0
	match current_phase:
		Enums.BossPhase.ARMORED:
			var cost := _armor_cost(effective_damage, info)
			if cost >= current_armor_hp:
				actual_damage = current_armor_hp
				current_armor_hp = 0
				if health != null:
					health.hp = current_core_hp
					health.hp_changed.emit(health.hp, health.max_hp)
					health.damaged.emit(actual_damage, info)
				_tell_hp(current_armor_hp, current_core_hp, _get_phase_name())
				_start_armor_break_transition()
			else:
				actual_damage = effective_damage
				current_armor_hp -= cost
				if health != null:
					health.hp = current_core_hp + current_armor_hp
					health.hp_changed.emit(health.hp, health.max_hp)
					health.damaged.emit(actual_damage, info)
				_tell_hp(current_armor_hp, current_core_hp, _get_phase_name())

		Enums.BossPhase.TRANSITION, Enums.BossPhase.EXPOSED:
			actual_damage = mini(current_core_hp, effective_damage)
			current_core_hp = maxi(0, current_core_hp - actual_damage)
			if health != null:
				health.hp = current_core_hp
				health.hp_changed.emit(health.hp, health.max_hp)
				health.damaged.emit(actual_damage, info)
				if current_core_hp == 0:
					health.died.emit()
			_tell_hp(current_armor_hp, current_core_hp, _get_phase_name())
	_notify_weapon_hit(info, actual_damage)
	return actual_damage


## What a hit on the armour takes off its HP. Override for armour that is not worn down by every hit.
func _armor_cost(dealt: int, _info: DamageInfo) -> int:
	return dealt


func _start_armor_break_transition() -> void:
	if phase_broken:
		return
	phase_broken = true
	current_phase = Enums.BossPhase.TRANSITION

	stop_attack_sequence()
	attack_windup_timer = 0.0
	attack_recovery_timer = 0.0
	is_attacking_active = false
	if anim_player != null and is_instance_valid(anim_player):
		_stop_for_break()
	if current_state == Enums.EnemyState.ATTACK:
		current_state = Enums.EnemyState.ADVANCE

	var boss_data := data as BossData
	_transition_timer = boss_data.transition_duration if boss_data != null else 2.5
	_tell_phase(&"TRANSITION")
	_tell_hp(current_armor_hp, current_core_hp, &"TRANSITION")


func _on_transition_finished() -> void:
	if is_dead:
		return
	current_phase = Enums.BossPhase.EXPOSED
	var boss_data := data as BossData
	if boss_data != null:
		speed_multiplier = wave_speed_mult * boss_data.phase2_speed_mult
		if is_enraged:
			speed_multiplier *= GameConfig.enrage_speed_mult
	_walk_on()
	_tell_phase(&"EXPOSED")
	_tell_hp(current_armor_hp, current_core_hp, &"EXPOSED")


## Co-op client: the look and the resists of the phase the server's boss is in. Its clip comes with the snapshots.
func follow_phase(phase: StringName, quiet := false) -> void:
	var before := current_phase
	current_phase = Enums.BossPhase.get(String(phase), current_phase)
	phase_broken = current_phase != Enums.BossPhase.ARMORED
	if before == Enums.BossPhase.ARMORED and phase_broken and _drops_armour_with_phase(quiet):
		_show_broken(quiet)


## Co-op client: whether the armour leaves the model with the word of the phase. Override.
func _drops_armour_with_phase(_quiet: bool) -> bool:
	return true


## Co-op: a copy made in the middle of the fight starts with the armour and the share of health the boss has left.
func take_over(phase: Enums.BossPhase, share: float) -> void:
	follow_phase(Enums.BossPhase.find_key(phase), true)
	var left := roundi(share * (max_armor_hp + max_core_hp))
	current_armor_hp = clampi(left - max_core_hp, 0, max_armor_hp) if phase == Enums.BossPhase.ARMORED else 0
	current_core_hp = clampi(left - current_armor_hp, 1, max_core_hp)
	_tell_hp(current_armor_hp, current_core_hp, _get_phase_name())


## The armour gone from the model, for a boss that wears any; quiet leaves out the pieces that fly off. Override.
func _show_broken(_quiet := false) -> void:
	pass


## What the animation does as the armour goes, and as the boss comes out of it.
func _stop_for_break() -> void:
	anim_player.stop()


func _walk_on() -> void:
	_play_locomotion_anim()


# --- Hazard room -------------------------------------------------------------------------------

## The boss is never a target while it is away in the Hazard room.
func can_be_targeted() -> bool:
	return not away_in_hazard and super.can_be_targeted()


## Takes the arena boss off the arena while the fight runs in the room, or puts it back. It keeps
## its place, its phase and its HP; import_hp_state writes the HP the room left it with.
func set_away_in_hazard(away: bool) -> void:
	if away == away_in_hazard:
		return
	away_in_hazard = away
	if away:
		stop_attack_sequence()
		velocity = Vector3.ZERO
		_away_layers = Vector2i(collision_layer, collision_mask)
		collision_layer = 0
		collision_mask = 0
		release_commander_aggro()
	else:
		collision_layer = _away_layers.x
		collision_mask = _away_layers.y
	visible = not away
	for hurt_shape in _hurt_shapes:
		hurt_shape.set_deferred("disabled", away)
	process_mode = Node.PROCESS_MODE_DISABLED if away else Node.PROCESS_MODE_INHERIT
	# Going away left the boss in its idle pose; back on the arena it walks again, not slides.
	if not away and not is_dead and current_phase != Enums.BossPhase.TRANSITION and hazard_stun_left <= 0.0:
		_play_locomotion_anim()


## Armor, core and phase, for the copy between the arena boss and the room boss.
func export_hp_state() -> Dictionary:
	return {"armor": current_armor_hp, "core": current_core_hp, "phase": current_phase}


## Writes HP and phase from export_hp_state. A boss caught in its armor break comes out exposed.
func import_hp_state(state: Dictionary) -> void:
	current_armor_hp = clampi(int(state.get("armor", current_armor_hp)), 0, max_armor_hp)
	current_core_hp = clampi(int(state.get("core", current_core_hp)), 0, max_core_hp)
	var phase: Enums.BossPhase = state.get("phase", current_phase)
	if phase == Enums.BossPhase.ARMORED and current_armor_hp > 0:
		current_phase = Enums.BossPhase.ARMORED
		phase_broken = false
	elif current_phase != Enums.BossPhase.EXPOSED:
		phase_broken = true
		current_armor_hp = 0
		current_phase = Enums.BossPhase.TRANSITION
		_on_transition_finished()
	if health != null:
		health.hp = current_core_hp + (current_armor_hp if current_phase == Enums.BossPhase.ARMORED else 0)
		health.hp_changed.emit(health.hp, health.max_hp)
	_tell_hp(current_armor_hp, current_core_hp, _get_phase_name())


## Takes a share of the HP left (armor plus core) without a hit: no resist, no armor, no phase immunity.
## Armor goes first; breaking it starts the armor break as a hit would. Can kill the boss, as the
## commander's kill.
func lose_current_hp_share(share: float) -> int:
	if is_dead or share <= 0.0:
		return 0
	var left := roundi(share * float((current_armor_hp if current_phase == Enums.BossPhase.ARMORED else 0) + current_core_hp))
	var taken := 0
	if current_phase == Enums.BossPhase.ARMORED and current_armor_hp > 0:
		var from_armor := mini(left, current_armor_hp)
		current_armor_hp -= from_armor
		left -= from_armor
		taken += from_armor
	var from_core := mini(left, current_core_hp)
	current_core_hp -= from_core
	taken += from_core
	if health != null:
		health.hit_by_commander = true
		health.hp = current_core_hp + (current_armor_hp if current_phase == Enums.BossPhase.ARMORED else 0)
		health.hp_changed.emit(health.hp, health.max_hp)
	_tell_hp(current_armor_hp, current_core_hp, _get_phase_name())
	if current_core_hp <= 0:
		kill_as_commander()
	elif current_phase == Enums.BossPhase.ARMORED and current_armor_hp <= 0:
		_start_armor_break_transition()
	return taken


## Stuns the boss for seconds of game time, cutting any move in progress.
## Holds the room boss still in its idle pose (on) or lets it start the fight (off).
func set_hazard_hold(hold: bool) -> void:
	if hold == hazard_hold:
		return
	hazard_hold = hold
	if hold:
		stop_attack_sequence()
		attack_windup_timer = 0.0
		attack_recovery_timer = 0.0
		is_attacking_active = false
		velocity = Vector3.ZERO
		_play_hold_anim()
	elif not is_dead and hazard_stun_left <= 0.0:
		_play_locomotion_anim()


## Idle pose while held. The base boss plays its idle clip; a boss without it overrides this.
func _play_hold_anim() -> void:
	if anim_player != null and is_instance_valid(anim_player) and anim_player.has_animation(&"general/Idle_A"):
		anim_player.play(&"general/Idle_A", 0.2)


func apply_hazard_stun(seconds: float) -> void:
	if is_dead or seconds <= 0.0:
		return
	stop_attack_sequence()
	attack_windup_timer = 0.0
	attack_recovery_timer = 0.0
	is_attacking_active = false
	if current_state == Enums.EnemyState.ATTACK:
		current_state = Enums.EnemyState.ADVANCE
	velocity = Vector3.ZERO
	var was_stunned := hazard_stun_left > 0.0
	hazard_stun_left = maxf(hazard_stun_left, seconds)
	if not was_stunned:
		_play_hazard_stun_anim()
	_show_stun_stars(true)


func _end_hazard_stun() -> void:
	_show_stun_stars(false)
	if is_dead:
		return
	_end_hazard_stun_anim()
	_play_locomotion_anim()


## Pose of the stunned boss. The base boss only holds its idle clip; each boss plays its own fall.
func _play_hazard_stun_anim() -> void:
	if anim_player != null and is_instance_valid(anim_player) and anim_player.has_animation(&"general/Idle_A"):
		anim_player.play(&"general/Idle_A", 0.2)


## Called every stunned frame with the game seconds left, so a boss can start getting up in time.
@warning_ignore("unused_parameter")
func _tick_hazard_stun_anim(left: float) -> void:
	pass


## Undoes what _play_hazard_stun_anim changed before the walk clip plays again.
func _end_hazard_stun_anim() -> void:
	pass


## Stars spinning over the boss's head while the Hazard stun lasts.
func _show_stun_stars(on: bool) -> void:
	if not on:
		if is_instance_valid(_stun_stars):
			_stun_stars.queue_free()
		_stun_stars = null
		return
	if is_instance_valid(_stun_stars):
		return
	_stun_stars = StunStars.new()
	add_child(_stun_stars)
	_stun_stars.position = Vector3.UP * (_visual_top() + 0.4)


## Height of the top of the boss's meshes above its origin, in its own frame.
func _visual_top() -> float:
	var top := 0.0
	for node in find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		if mesh == null or not mesh.is_visible_in_tree() or mesh.mesh == null:
			continue
		var box := global_transform.affine_inverse() * mesh.global_transform * mesh.get_aabb()
		top = maxf(top, box.end.y)
	return top if top > 0.0 else 3.0


## Dies as a kill by the commander, whatever HP it had: the boss fight won in the Hazard room
## ends here, on the arena, with the boss reward, the weapon drop and the boss count.
func kill_as_commander() -> void:
	if is_dead:
		return
	killer_source = &"HERO"
	current_armor_hp = 0
	current_core_hp = 0
	if health != null:
		health.hit_by_commander = true
		health.hp = 0
		health.hp_changed.emit(0, health.max_hp)
		health.died.emit()


func _get_phase_name() -> StringName:
	match current_phase:
		Enums.BossPhase.ARMORED:
			return &"ARMORED"
		Enums.BossPhase.TRANSITION:
			return &"TRANSITION"
		Enums.BossPhase.EXPOSED:
			return &"EXPOSED"
	return &"ARMORED"


func _on_died() -> void:
	if is_dead:
		return
	stop_attack_sequence()
	_tell_hp(0, 0, _get_phase_name())
	# Announce the boss death first: when the boss is the last unit, enemy_died ends the wave and the summary must already see it.
	# The room boss is not the wave's boss: no prestige, repair charge, weapon or boss count.
	if not in_hazard_trial:
		EventBus.boss_defeated.emit()
	super._on_died()


func _get_attack_interval() -> float:
	var boss_data := data as BossData
	if boss_data == null:
		return 2.5
	var interval: float = boss_data.attack_interval
	if in_hazard_trial:
		interval *= GameConfig.hazard_boss_attack_interval_mult
	if current_phase == Enums.BossPhase.EXPOSED and not armorless:
		interval /= maxf(0.1, boss_data.phase2_attack_rate_mult)
	if is_enraged:
		interval /= maxf(0.1, GameConfig.enrage_attack_rate_mult)
	return interval


## Leave the commander and push on to the next structure, ignoring it for push_commit_time.
func _push_on() -> void:
	# Nothing to push on to in the Hazard room.
	if in_hazard_room or is_ally:
		_retarget_commander()
		return
	var boss_data := data as BossData
	_pushing = true
	_left_commander = true
	push_commit_left = boss_data.push_commit_time if boss_data != null else 0.0
	provoked_by_player = false
	provoked_timer = 0.0
	var structure := _find_structure_target()
	if structure != null:
		set_target(structure)
		change_state(Enums.EnemyState.CHASE)
	else:
		_find_default_target()
		change_state(Enums.EnemyState.ADVANCE)


func _retarget_commander() -> void:
	var cmd := _get_valid_commander()
	if cmd != null and current_target != cmd:
		set_target(cmd)


## Next structure by target_rules, skipping the commander rule.
func _find_structure_target() -> Node3D:
	if is_ally:
		return null
	if data == null:
		return _get_valid_fortress()
	for rule in data.target_rules:
		var found: Node3D = null
		match rule:
			&"TOWER":
				found = _find_closest_valid_tower_any()
			&"TOWER_GROUND":
				found = _find_closest_valid_tower(false)
			&"FORTRESS":
				found = _get_valid_fortress()
		if found != null:
			return found
	return _get_valid_fortress()


## Without a type on purpose, as Enemy._is_hero: the target may have been freed.
func _is_commander(target: Variant) -> bool:
	return _is_hero(target)


## The boss minds the commander when it is close, or hit the boss recently and is within the
## leash. Inside the Hazard Trial room the commander is the only target, so always.
func _is_engaged(cmd: Node3D) -> bool:
	if cmd == null:
		return false
	if in_hazard_trial or is_ally:
		return true
	var offset := cmd.global_position - global_position
	offset.y = 0.0
	var dist := offset.length()
	if dist <= _engage_range():
		return true
	# Bosses ignore Battle Cry, so a taunt only comes from scripted fights (the AI test arena).
	if taunted_by_player and dist <= GameConfig.leash_distance:
		return true
	return provoked_by_player and dist <= _engage_leash()


## Distance within which the boss minds the commander on its own; a boss may size it to its body.
func _engage_range() -> float:
	return data.aggro_range if data != null else 4.0


## Distance within which the boss keeps minding a commander that hit it recently.
func _engage_leash() -> float:
	var boss_data := data as BossData
	return boss_data.commander_leash if boss_data != null else 0.0


## Counts while the commander keeps out of reach. It starts only once the boss minds the commander
## (or has already left it to push on), and resets as soon as the commander stands in reach.
## Only standing in reach for reach_reset_time resets it: circling past the front cone just
## pauses the count. Landing a hit on the commander also resets it (see _on_commander_hit).
func _update_t_away(delta: float) -> void:
	var cmd := _get_valid_commander()
	if cmd == null or (not _left_commander and not _is_engaged(cmd)):
		t_away = 0.0
		_in_reach_time = 0.0
		return
	if _commander_in_reach(cmd):
		_in_reach_time += delta
		var boss_data := data as BossData
		if boss_data == null or _in_reach_time >= boss_data.reach_reset_time:
			t_away = 0.0
	else:
		_in_reach_time = 0.0
		t_away += delta


## True when the commander parried the last blow at it. Such a blow is spent, so it does not strike again, but
## what it brings besides its damage stays away.
var was_parried := false


## A hit that lands on the commander means the fight is on: the commander is not out of reach.
func _on_commander_hit() -> void:
	t_away = 0.0


## How far along its line of forms this boss is: 1 for its first look, 2 for the next, and so on (BossLooks).
func get_appearance() -> int:
	return BossLooks.appearance(data.id if data != null else &"", spawn_wave)


func get_name_key() -> String:
	return BossLooks.name_key(data, spawn_wave)


## How many of its moves the boss knows, by how far the run is and not by its look; the Hazard Trial copy steps back.
func get_moveset_appearance() -> int:
	var boss_data := data as BossData
	# One that fights for the commander has a few seconds: the plain moves, nothing that takes a while to set up.
	if is_ally:
		return 1
	var appearance := BossLooks.stage_of(spawn_wave)
	if in_hazard_trial and boss_data != null:
		appearance -= boss_data.hazard_appearance_offset
	return maxi(1, appearance)


## True when the target sits inside the front cone (ai_front_arc_deg) of the boss's facing.
func is_in_front(target: Node3D) -> bool:
	var boss_data := data as BossData
	var offset := target.global_position - global_position
	offset.y = 0.0
	if offset.length_squared() < 0.01:
		return true
	return rad_to_deg(_combo_forward().angle_to(offset)) <= boss_data.ai_front_arc_deg * 0.5


## Armor and core together, 1.0 at full health.
func get_hp_fraction() -> float:
	var total_max := max_armor_hp + max_core_hp
	if total_max <= 0:
		return 0.0
	return float(current_armor_hp + current_core_hp) / float(total_max)


func _ai_roll() -> float:
	if _ai_rng == null:
		_ai_rng = RandomNumberGenerator.new()
		var run_seed := 0
		var run_state := get_tree().get_first_node_in_group(&"run_state") if is_inside_tree() else null
		if run_state != null and "run_seed" in run_state:
			run_seed = int(run_state.run_seed)
		_ai_rng.seed = hash([run_seed, "boss_ai", spawn_wave])
	return _ai_rng.randf()


func set_ai_seed(seed_value: int) -> void:
	_ai_rng = RandomNumberGenerator.new()
	_ai_rng.seed = seed_value


## Creates a timer on game time that pauses when the game is paused and scales with game speed.
func _game_timer(duration: float) -> SceneTreeTimer:
	return get_tree().create_timer(duration, false, false, false)


## Phase 2 and Enrage speed the whole combo up by the same ratio they speed up the stomp.
func _combo_speed() -> float:
	var boss_data := data as BossData
	if boss_data == null:
		return 1.0
	return maxf(1.0, boss_data.attack_interval / maxf(0.1, _get_attack_interval()))


## Where the commander will be in this many seconds if it keeps running as it does; share 0..1 of the
## way. A dodge is faster than a run and does not count as more than one.
func lead_commander(cmd: Node3D, seconds: float, share := 1.0) -> Vector3:
	var run: Variant = cmd.get(&"velocity")
	if not run is Vector3:
		return cmd.global_position
	return cmd.global_position + (run as Vector3).slide(Vector3.UP).limit_length(LEAD_SPEED_MAX) * seconds * share


func _combo_forward() -> Vector3:
	var fwd := global_transform.basis.z
	fwd.y = 0.0
	return fwd.normalized() if fwd.length_squared() > 0.001 else Vector3.LEFT


## Sector in front of the boss, measured to the nearest point of the target's body. It only
## predicts reach for the AI; what a swing actually hurts is decided by the weapon hitbox query.
func _in_slash_hitbox(target: Node3D, reach: float, arc_deg: float) -> bool:
	var offset := _closest_point_on_target(target, global_position) - global_position
	offset.y = 0.0
	var dist := offset.length() - _target_body_radius(target)
	if dist > reach:
		return false
	if offset.length() < 0.3:
		return true
	return rad_to_deg(_combo_forward().angle_to(offset)) <= arc_deg * 0.5


## Commander capsules have no closest-point helper; count their radius as reach instead.
func _target_body_radius(target: Node3D) -> float:
	var col := _find_collision_shape(target)
	if col != null and col.shape is CapsuleShape3D:
		return (col.shape as CapsuleShape3D).radius
	return 0.0


func _scale_attack_damage(base_damage: int) -> int:
	if wave_dmg_mult <= 0.0 and not is_enraged:
		return base_damage
	var dmg: float = float(base_damage)
	if wave_dmg_mult > 0.0:
		dmg *= wave_dmg_mult
	if is_enraged:
		dmg *= GameConfig.enrage_damage_mult
	return maxi(1, int(round(dmg)))


## On its way to the Fortress the boss walks right onto boss_melee_point before it attacks, so
## its Stomp lands on the wall; other targets keep attack_range.
func _arrive_distance(t: Node3D) -> float:
	var arrive: float = super._arrive_distance(t)
	if t != null and is_instance_valid(t) and t.is_in_group(&"fortress") and _get_boss_melee_point() != null:
		arrive = BOSS_POINT_ARRIVE_DISTANCE
	return arrive


## The navigation agent stops where the boss attacks, so it walks onto boss_melee_point.
func _set_nav_arrive_distance(arrive: float) -> void:
	nav.target_desired_distance = arrive


## The last metres onto boss_melee_point are walked straight: avoidance would keep the large
## agent off a point that sits by design right at the edge of its navmesh.
func _steers_without_avoidance() -> bool:
	if current_target == null or not is_instance_valid(current_target) or not current_target.is_in_group(&"fortress"):
		return false
	var point := _get_boss_melee_point()
	if point == null:
		return false
	var gap := point.global_position - global_position
	gap.y = 0.0
	return gap.length() <= BOSS_POINT_DIRECT_APPROACH


func _get_boss_melee_point() -> Node3D:
	var points := get_tree().get_nodes_in_group(&"boss_melee_point")
	if points.size() > 1:
		return _nearest_point(points)
	if _cached_boss_melee_point == null or not is_instance_valid(_cached_boss_melee_point):
		_cached_boss_melee_point = get_tree().get_first_node_in_group(&"boss_melee_point") as Node3D
		if _cached_boss_melee_point == null:
			var root := get_tree().current_scene
			if root != null:
				_cached_boss_melee_point = root.find_child("BossMeleePoint", true, false) as Node3D
	return _cached_boss_melee_point if is_instance_valid(_cached_boss_melee_point) else null


## A Fortress reached from several sides has a point on each: the boss takes the one it is nearest to.
func _nearest_point(points: Array[Node]) -> Node3D:
	var best: Node3D = null
	var best_d := INF
	for node in points:
		var point := node as Node3D
		var d := global_position.distance_squared_to(point.global_position)
		if d < best_d:
			best = point
			best_d = d
	return best


func _get_attack_point(t: Node3D) -> Vector3:
	if t != null and is_instance_valid(t) and t.is_in_group(&"fortress"):
		var point := _get_boss_melee_point()
		return point.global_position if point != null else t.global_position
	return super._get_attack_point(t)


func can_be_recycled() -> bool:
	return false


func can_be_culled() -> bool:
	return false


func _update_stuck_detection(delta: float) -> void:
	# Progress is measured along the lane, so chasing the commander off the lane is not being stuck.
	if is_dead or spawn_grace or current_phase == Enums.BossPhase.TRANSITION or is_in_attack_state() \
			or _is_commander(current_target):
		_stuck_timer = 0.0
		_stuck_check_timer = 0.0
		_last_stuck_progress = -INF
		return

	if current_state != Enums.EnemyState.ADVANCE and current_state != Enums.EnemyState.CHASE:
		return

	if current_target == null or not is_instance_valid(current_target):
		return

	var progress := _stuck_progress()
	# A new target measures from a new baseline; the time already stuck carries on, so the tier 2
	# retarget onto the blocking structure still leads to the hop.
	if current_target.get_instance_id() != _boss_stuck_target_id:
		_boss_stuck_target_id = current_target.get_instance_id()
		_last_stuck_progress = -INF
	if _last_stuck_progress == -INF:
		_last_stuck_progress = progress

	_stuck_check_timer += delta
	if _stuck_check_timer < BOSS_STUCK_CHECK_INTERVAL:
		return
	var step := _stuck_check_timer
	_stuck_check_timer = 0.0

	var progress_delta: float = progress - _last_stuck_progress
	if progress_delta >= GameConfig.stuck_progress_min:
		_normal_progress_timer += step
		_last_stuck_progress = progress
		if _normal_progress_timer >= GameConfig.stuck_reset_time:
			_stuck_timer = 0.0
			_current_stuck_tier = 0
	else:
		_normal_progress_timer = 0.0
		_stuck_timer += step

	_evaluate_stuck_ladder()


## What the stuck check measures progress by. Toward the Fortress it is the way along the lane
## (nav_progress). Toward a tower it is how close the boss has come to it: a tower off the lane or
## behind the boss is reached by walking across or back along the lane, which nav_progress reads as
## standing still, and the ladder used to hop the boss onto the tower from mid-path.
func _stuck_progress() -> float:
	if current_target == null or not is_instance_valid(current_target) or current_target.is_in_group(&"fortress"):
		return nav_progress
	var offset := _get_attack_point(current_target) - global_position
	offset.y = 0.0
	return -offset.length()


func _evaluate_stuck_ladder() -> void:
	var wave_idx: int = _get_wave_index()
	if _stuck_timer >= GameConfig.boss_stuck_time + GameConfig.boss_stuck_step_time * 2.0:
		if _current_stuck_tier < 3:
			_current_stuck_tier = 3
			EventBus.stuck_event_logged.emit(3, _boss_id(), global_position, wave_idx)
			_resolve_stuck_tier_3()
			_stuck_timer = 0.0
			_current_stuck_tier = 0
			_last_stuck_progress = _stuck_progress()
	elif _stuck_timer >= GameConfig.boss_stuck_time + GameConfig.boss_stuck_step_time:
		if _current_stuck_tier < 2:
			_current_stuck_tier = 2
			EventBus.stuck_event_logged.emit(2, _boss_id(), global_position, wave_idx)
			_resolve_stuck_tier_2()
	elif _stuck_timer >= GameConfig.boss_stuck_time:
		if _current_stuck_tier < 1:
			_current_stuck_tier = 1
			EventBus.stuck_event_logged.emit(1, _boss_id(), global_position, wave_idx)
			_resolve_stuck_tier_1()


func _resolve_stuck_tier_1() -> void:
	if current_target != null and is_instance_valid(current_target):
		nav.target_position = _get_attack_point(current_target)


func _resolve_stuck_tier_2() -> void:
	var obstacle := _find_blocking_structure()
	if obstacle != null:
		current_target = obstacle
		nav.target_position = obstacle.global_position
		_break_blocking_structure(obstacle)


func _resolve_stuck_tier_3() -> void:
	var hop_dist: float = GameConfig.boss_hop_radius
	var forward_dir := Vector3.LEFT
	if current_target != null and is_instance_valid(current_target):
		var diff := current_target.global_position - global_position
		diff.y = 0.0
		if diff.length_squared() > 0.01:
			forward_dir = diff.normalized()
	var target_hop_pos := global_position + forward_dir * hop_dist
	var tree := get_tree()
	if tree != null:
		var fortress := tree.get_first_node_in_group(&"fortress") as Node3D
		if fortress != null and not in_hazard_room:
			var ring := _ring_radius(fortress)
			var out := (target_hop_pos - fortress.global_position) * Vector3(1.0, 0.0, 1.0)
			if ring > 0.0 and out.length() < ring + 1.0:
				# Never over or into a round Fortress: back to the side the boss came from.
				var side := (global_position - fortress.global_position) * Vector3(1.0, 0.0, 1.0)
				target_hop_pos = fortress.global_position + side.normalized() * (ring + 1.0)
			elif ring <= 0.0 and forward_dir.x < 0.0 and target_hop_pos.x < fortress.global_position.x:
				target_hop_pos.x = fortress.global_position.x + 1.0
	var map := nav.get_navigation_map()
	var land := _closest_point_on_own_layers(map, target_hop_pos) if map.is_valid() else target_hop_pos
	_hop_to(land)


## Game seconds of the stuck hop and how high it goes: the boss visibly jumps over what holds it.
const HOP_TIME: float = 0.5
const HOP_HEIGHT: float = 2.0

## Moves the boss to land at once (its logic and hit boxes are there right away) and plays the
## jump on its model: the model flies from where the boss stood to land along an arc, with dust on
## take-off and landing.
func _hop_to(land: Vector3) -> void:
	var start := global_position
	global_position = land
	velocity = Vector3.ZERO
	_after_hop()
	var model := get_node_or_null(^"Model") as Node3D
	if model == null or not is_inside_tree():
		return
	play_relocate_dust(start)
	var rest := model.position
	var tween := create_tween()
	tween.tween_method(func(t: float) -> void:
		if is_instance_valid(model):
			model.global_position = start.lerp(land, t) + Vector3.UP * sin(t * PI) * HOP_HEIGHT + global_transform.basis * rest,
			0.0, 1.0, HOP_TIME)
	tween.tween_callback(func() -> void:
		if is_instance_valid(model):
			model.position = rest
		play_relocate_dust(global_position))


func _after_hop() -> void:
	if current_target != null and is_instance_valid(current_target):
		nav.target_position = _get_attack_point(current_target)


## Closest navmesh point to pos on the regions of the boss's navigation_layers only, so a hop never
## lands on the regular navmesh, too narrow for the large agent. With no such region (a
## map without the large navmesh) the closest point of the whole map.
func _closest_point_on_own_layers(map: RID, pos: Vector3) -> Vector3:
	var best := Vector3.ZERO
	var best_dist := INF
	for region in NavigationServer3D.map_get_regions(map):
		if not NavigationServer3D.region_get_enabled(region):
			continue
		if not (NavigationServer3D.region_get_navigation_layers(region) & nav.navigation_layers):
			continue
		var pt := NavigationServer3D.region_get_closest_point(region, pos)
		var d := pt.distance_squared_to(pos)
		if d < best_dist:
			best_dist = d
			best = pt
	if best_dist == INF:
		return NavigationServer3D.map_get_closest_point(map, pos)
	return best


func _find_blocking_structure() -> Node3D:
	var tree := get_tree()
	if tree == null or in_hazard_room or is_ally:
		return null
	var best: Node3D = null
	var min_dist: float = INF
	var candidates: Array[Node] = []
	candidates.append_array(tree.get_nodes_in_group(&"tower"))
	for cand in candidates:
		var n3d := cand as Node3D
		if n3d == null or not is_instance_valid(n3d):
			continue
		if n3d.is_in_group(&"fortress"):
			continue
		if "slot" in n3d and n3d.slot != null and "zone" in n3d.slot:
			if n3d.slot.zone == Enums.SlotZone.WALL:
				continue
		var diff := n3d.global_position - global_position
		var d := diff.length()
		if d < min_dist:
			min_dist = d
			best = n3d
	return best


func _get_wave_index() -> int:
	var tree := get_tree()
	if tree != null and tree.current_scene != null:
		var wm := tree.current_scene.find_child("WaveManager", true, false)
		if wm != null and "current_wave" in wm:
			return int(wm.current_wave)
	return spawn_wave if spawn_wave > 0 else 1


func _cut_moves() -> void:
	stop_attack_sequence()


func drain_to(hp: float) -> void:
	super(hp)
	current_core_hp = maxi(1, floori(hp))


## Ends any running attack or attack sequence and returns the boss to its idle pose.
func stop_attack_sequence() -> void:
	pass


## True while the boss is committed to a move (locked from moving and turning).
func is_in_attack_state() -> bool:
	return current_state == Enums.EnemyState.ATTACK


## True when the boss must not walk: the physics step then zeroes its horizontal velocity.
## A boss whose move is itself movement (a charge, an advance) returns false while it moves.
func _locks_movement() -> bool:
	return is_in_attack_state()


## True when the commander stands where the boss's moves can hit it; keeps t_away at zero.
@warning_ignore("unused_parameter")
func _commander_in_reach(cmd: Node3D) -> bool:
	return false


## Called by the stuck ladder when a structure blocks the way and is now the target.
@warning_ignore("unused_parameter")
func _break_blocking_structure(obstacle: Node3D) -> void:
	pass


## Enemy type reported by the stuck ladder.
func _boss_id() -> StringName:
	return data.id if data != null else &""
