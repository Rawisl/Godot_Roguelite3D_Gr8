class_name BeginnerStage
extends Node
## Sets the scenes of the beginner run for BeginnerRun: the hurt commander of wave 1, the gold and
## Mithril a step needs, the views of the spawn point, and the siege of the Fortress. clear_all()
## takes everything back, whatever was going on.

## Sent every frame the game is not paused. The scenes wait on it, so one that is still waiting when
## the run scene goes simply ends with it.
signal _ticked

## Metres in front of their places at the wall the siege units appear, so they are seen running in.
const SIEGE_RUN_UP := 4.0
## The Fortress loses the siege's HP in this many steps.
const SIEGE_TICKS := 12
## The walk to the gate ends this near it, or after this many seconds whatever is in the way.
const GATE_REACH := 1.5
const WALK_MAX := 5.0
## Seconds the commander then stands before the shut gate.
const GATE_REST := 0.8
## Seconds the view takes to go out to a scene, and rests on the spawn point.
const GLIDE_OUT := 0.6
const SPAWN_REST := 1.2
const SIEGE_VIEW_SCALE := 1.35
## Height of the middle of a tower over its slot.
const TOWER_MIDDLE := 2.5

@export var wave_manager: WaveManager
@export var run_state: RunState
@export var marks: BeginnerMarks

var data: BeginnerData
var lure_struck := false
var siege_units: Array[Enemy] = []
## Siege units told to fight back; one swing may cut several at once.
var _turned: Array[Enemy] = []
## Metres from the gate the commander may go, INF for anywhere.
var _roam := INF
## What freeze() stopped, with the process mode each had.
var _frozen: Dictionary[Node, ProcessMode] = {}
## Goes up when the scenes are cleared, so a scene still waiting stops there.
var _take := 0
var _shown_walls: Array[FortressOccluder] = []


#region Parts of the run
func commander() -> Node3D:
	return get_tree().get_first_node_in_group(&"commander") as Node3D


func fortress() -> Fortress:
	return get_tree().get_first_node_in_group(&"fortress") as Fortress


func hero_health() -> HealthComponent:
	var hero := commander()
	return hero.get(&"health") as HealthComponent if hero != null else null


func town() -> TownState:
	var hero := commander()
	return hero.get(&"town_state") as TownState if hero != null else null


func supplies() -> TownSupplies:
	var hero := commander()
	return hero.get(&"town_supplies") as TownSupplies if hero != null else null


func revive() -> CommanderRevive:
	var hero := commander()
	return hero.get(&"revive_state") as CommanderRevive if hero != null else null


func builds() -> BuildService:
	return get_tree().get_first_node_in_group(&"build_service") as BuildService


func rewards() -> RewardService:
	return get_tree().get_first_node_in_group(&"reward_service") as RewardService


func gold() -> GoldManager:
	return get_tree().get_first_node_in_group(&"gold_manager") as GoldManager
#endregion


#region Set-up of a step
## By the gate, so the wall slots are in view, or back metres deeper in the quarter.
func put_in_town(back := 0.0) -> void:
	var area := TownArea.find(get_tree())
	if town() == null or area == null or area.entry_point == null:
		return
	var spot := area.entry_point.global_position
	if back > 0.0 and area.gate != null:
		var out := area.gate.global_basis.x
		out.y = 0.0
		spot -= out.normalized() * back
	town().enter(spot)


func hold_gate(held: bool) -> void:
	if town() != null:
		town().gate_held = held


## The two wall slots built on, the second and the third from the top of the screen down.
func guided_slots() -> Array[Slot]:
	var camera := get_viewport().get_camera_3d()
	var up := camera.global_basis.y if camera != null else Vector3.FORWARD
	var slots: Array[Slot] = []
	for node in get_tree().get_nodes_in_group(&"slot"):
		if node is Slot:
			slots.append(node)
	slots.sort_custom(func(a: Slot, b: Slot) -> bool: return a.global_position.dot(up) > b.global_position.dot(up))
	return slots.slice(1, 3)


## Only this tower on this slot can be placed; the view moves to the slot.
func guide_build(slot: Slot, type: StringName) -> void:
	builds().guide_placement(slot.slot_id, type)
	if _rig() != null:
		_rig().show_wall_spot(slot.global_position, GLIDE_OUT)


func free_build() -> void:
	if builds() != null:
		builds().clear_guided_placement()
	if _rig() != null:
		_rig().release_spot(GLIDE_OUT)


## The Fortress cannot be lost before wave 2.
func protect() -> void:
	if fortress() != null:
		fortress().health.min_hp = 1


## The commander starts hurt, each hit takes hero_hit_cap, and none takes it under the floor.
func weaken_hero() -> void:
	var health := hero_health()
	if health == null:
		return
	health.restore_state(ceilf(health.max_hp * data.hero_start_hp), health.max_hp, 0.0)
	health.min_hp = ceili(health.max_hp * data.hero_floor_hp)
	health.max_hit = data.hero_hit_cap


## Puts the commander at drink_hp before a potion lesson, so the potions have something to heal.
func ready_to_drink() -> void:
	var health := hero_health()
	if health != null and health.get_health_ratio() > data.drink_hp:
		health.restore_state(ceilf(health.max_hp * data.drink_hp), health.max_hp, 0.0)
	if hero_health() != null:
		hero_health().max_hit = 0


func drop_limits() -> void:
	for health: HealthComponent in [hero_health(), fortress().health if fortress() != null else null]:
		if health != null:
			health.min_hp = 0
			health.max_hit = 0


func ensure_gold(amount: int) -> void:
	if gold() != null and gold().gold < amount:
		gold().add(amount - gold().gold, true, false)


func ensure_mithril(amount: int) -> void:
	if run_state.mithril < amount:
		run_state.add_mithril(amount - run_state.mithril)


func ready_battle_cry() -> void:
	if commander() != null:
		commander().ready_battle_cry_now()
		EventBus.skill_cooldown_changed.emit(&"battle_cry", 0.0, 1.0)


func ready_skills() -> void:
	var runner := get_tree().get_first_node_in_group(&"skill_runner") as SkillRunner
	if runner != null:
		runner.reset_cooldowns()


func ready_repair() -> void:
	ensure_mithril(GameConfig.repair_mithril_cost)
	var repair := get_tree().get_first_node_in_group(EmergencyRepair.GROUP) as EmergencyRepair
	if repair != null:
		repair.reset()
#endregion


#region The frozen fight
## The enemy whose first swing at the commander is about to land, null when none is.
func find_striker() -> Enemy:
	var hero := commander()
	for node in get_tree().get_nodes_in_group(&"enemy"):
		var unit := node as Enemy
		if unit == null or unit.is_dead or unit.current_target != hero or unit.current_state != Enums.EnemyState.ATTACK:
			continue
		if not unit.is_attacking_active and unit.attack_windup_timer >= unit._get_attack_windup() - data.freeze_before_hit:
			return unit
	return null


func living_enemies() -> Array[Node]:
	return get_tree().get_nodes_in_group(&"enemy").filter(func(unit: Node) -> bool: return unit is Enemy and not unit.is_dead)


## Metres from the commander to the nearest enemy on the ground plane, INF with none.
func nearest_enemy_distance() -> float:
	var at := commander().global_position
	var nearest := INF
	for unit: Enemy in living_enemies():
		var off := unit.global_position - at
		nearest = minf(nearest, Vector2(off.x, off.z).length())
	return nearest


## Stops the whole fight while the HUD, the touch controls and the pause menu go on. The
## commander's dodge is ready for when it moves again.
func freeze_fight() -> void:
	commander().ready_dodge_now()
	# It would not hear the key come up.
	var swap := commander().get_node_or_null(^"WeaponSwap") as WeaponSwap
	if swap != null:
		swap.cancel()
	_stop_node(commander())
	# Whatever still flies or burns cannot hurt it while it stands still.
	hero_health().invulnerable = true
	freeze_enemies()


## Keep skill press, aim and release working while the character and its animations stand still.
func freeze_for_skill() -> void:
	# The zone has ended. Do not freeze its fade-out over the aiming marker.
	var zone := commander().get_node_or_null(^"BattleCryZone") as BattleCryZone
	if zone != null and commander().battle_cry_time_left() <= 0.0:
		zone.hide()
	freeze_fight()
	var reader := commander().command_input() as CommanderInput
	reader.clear_held()
	_stop_node(reader)
	reader.process_mode = Node.PROCESS_MODE_PAUSABLE


## Stops the wave and the towers; the commander goes on.
func freeze_enemies() -> void:
	_stop_node(wave_manager)
	_stop_node(wave_manager.enemy_container)
	_stop_node(get_parent().get_node_or_null(^"Projectiles"))
	# Enemy arrows fly outside that node.
	for shot in get_tree().current_scene.find_children("*", "Projectile", true, false):
		_stop_node(shot)
	freeze_towers()


func freeze_towers() -> void:
	for tower in get_tree().get_nodes_in_group(&"tower"):
		_stop_node(tower)


func _stop_node(node: Node) -> void:
	if node == null or _frozen.has(node):
		return
	_frozen[node] = node.process_mode
	node.process_mode = Node.PROCESS_MODE_DISABLED


## True while the commander is stopped with the fight.
func is_fight_frozen() -> bool:
	return _frozen.has(commander())


func unfreeze() -> void:
	if is_fight_frozen():
		hero_health().invulnerable = false
	for node: Node in _frozen:
		if is_instance_valid(node):
			node.process_mode = _frozen[node]
	_frozen.clear()
#endregion


#region Places on the ground
## Where the emergency repair is done from, in front of the gate.
func repair_spot() -> Vector3:
	return TownArea.find(get_tree()).outside_gate.global_position


func show_repair_spot() -> void:
	marks.show_gate(fortress())


func is_on_repair_spot() -> bool:
	var off := commander().global_position - repair_spot()
	return Vector2(off.x, off.z).length() <= data.repair_spot_radius


## The chevrons on the ground from the commander into the gate's passage, while shown is true; called
## every frame.
func lead_out(shown: bool) -> void:
	var area := TownArea.find(get_tree())
	if not shown or area == null or area.gate == null or commander() == null:
		marks.hide_way_out()
		return
	marks.show_way_out(commander().global_position, area)


## Metres the commander stands past the gate on the field side, negative inside the quarter.
func past_gate() -> float:
	var area := TownArea.find(get_tree())
	if area == null or area.gate == null or commander() == null:
		return INF
	return -area.gate.offset_of(commander().global_position).x


## Keeps the commander this near the gate.
func limit_roam() -> void:
	_roam = data.scroll_roam


func free_roam() -> void:
	_roam = INF


## From the Fortress toward the field.
func _way_out() -> Vector3:
	return fortress().global_basis.x.normalized()


func _physics_process(_delta: float) -> void:
	if _roam == INF or commander() == null or town().in_town:
		return
	var past := (commander().global_position - repair_spot()).dot(_way_out()) - _roam
	if past > 0.0:
		commander().global_position -= _way_out() * past
#endregion


#region Scenes
## Looks at the tower a card has just raised. False when cleared meanwhile.
func play_tower_view(type: StringName) -> bool:
	var rig := _rig()
	var slots := guided_slots().filter(func(slot: Slot) -> bool: return slot.tower != null and slot.tower.data.id == type)
	if rig == null or slots.is_empty():
		return true
	var take := _take
	rig.show_wall_spot(slots[0].global_position + Vector3.UP * TOWER_MIDDLE, GLIDE_OUT)
	if not await _wait(GLIDE_OUT + data.tower_look, take):
		return false
	# Only now, so the model is seen changing.
	builds().apply_held_upgrades()
	if not await _wait(data.tower_rest, take):
		return false
	rig.release_spot(GLIDE_OUT)
	return await _wait(GLIDE_OUT, take)


## Looks at the place the wave comes out of, then glides back to the commander. False when cleared
## meanwhile.
func play_spawn_view(wave: int, glide: float) -> bool:
	var zone := wave_manager.get_wave_zone(wave)
	var rig := _rig()
	if zone == null or rig == null:
		return true
	var take := _take
	if rig.is_third_person_chosen():
		rig.toggle_view()
	rig.show_spot(zone.global_position, 1.0, GLIDE_OUT)
	if not await _wait(GLIDE_OUT + SPAWN_REST, take):
		return false
	rig.release_spot(glide)
	return await _wait(glide, take)


## Leaves the card that rises out of the drawer the time to be seen. False when cleared meanwhile.
func play_card_rise() -> bool:
	return await _wait(data.card_rise_time, _take)


## Leaves the new weapon in hand, with a moment to read. False when cleared meanwhile.
func play_weapon_shown() -> bool:
	return await _wait(data.swap_back_time, _take)


## Leaves the new weapon in hand for a moment, then puts the base sword back. False when cleared
## meanwhile.
func play_swap_back() -> bool:
	if not await _wait(data.swap_back_time, _take):
		return false
	run_state.reset_weapon_change()
	return true


## The way to change weapons that works, empty for both; the change is ready when it is taught.
func teach_swap(way: StringName) -> void:
	var swap := commander().get_node_or_null(^"WeaponSwap") as WeaponSwap if commander() != null else null
	if swap == null:
		return
	swap.only_way = way
	if way in [WeaponSwap.WAY_TAP, WeaponSwap.WAY_PRESS]:
		# The run has already switched back. Combat practice leaves the new sword in hand.
		run_state.clear_weapon_swap_cooldown()
	elif way == WeaponSwap.WAY_WHEEL:
		run_state.reset_weapon_change()


## Walks the commander to the gate from outside, as its keys would. False when cleared meanwhile.
func play_gate_walk() -> bool:
	var area := TownArea.find(get_tree())
	var camera := get_viewport().get_camera_3d()
	var input := commander().command_input() as CommanderInput
	if area == null or camera == null:
		return true
	var take := _take
	var until := TimeManager.pausable_real_time + WALK_MAX
	while TimeManager.pausable_real_time < until:
		var way := area.outside_gate.global_position - commander().global_position
		way.y = 0.0
		if way.length() <= GATE_REACH:
			break
		way = way.normalized()
		var right := camera.global_basis.x.slide(Vector3.UP).normalized()
		var forward := (-camera.global_basis.z).slide(Vector3.UP).normalized()
		input.guided_move = Vector2(way.dot(right), -way.dot(forward))
		await _ticked
		if take != _take:
			return false
	input.guided_move = Vector2.ZERO
	return await _wait(GATE_REST, take)


## The siege: the units appear in front of the walls and run in, the Fortress falls to siege_hp_left
## of its max HP over siege_time, and the view goes back to the commander. False when cleared meanwhile.
func play_siege(hp_left: float) -> bool:
	var target := fortress()
	if target == null:
		return true
	var take := _take
	dismiss_siege()
	_spawn_siege(target)
	# During the scroll lesson the real wave remains frozen behind the demonstration.
	if _frozen.has(wave_manager.enemy_container):
		for unit in siege_units:
			unit.process_mode = Node.PROCESS_MODE_PAUSABLE
	var rig := _rig()
	if rig != null:
		# The wall is the subject of the shot, even when it hides the commander.
		for node in get_tree().get_nodes_in_group(OcclusionManager.OCCLUDER_GROUP):
			if node is FortressOccluder and town().in_town:
				_shown_walls.append(node)
				node.remove_from_group(OcclusionManager.OCCLUDER_GROUP)
		var impact := _siege_center() - target.global_basis.x.normalized() * SIEGE_RUN_UP
		rig.show_wall_spot(impact + Vector3.UP, GLIDE_OUT, SIEGE_VIEW_SCALE)
	if not await _wait(GLIDE_OUT, take):
		return false
	if not await _drain_wall(target, hp_left, take):
		return false
	_restore_walls()
	if rig != null:
		rig.release_spot(data.siege_glide)
	return await _wait(data.siege_glide, take)


## Trade practice stays in town. The HUD highlights the bar before and after the drop.
func show_wall_damage(hp_left: float) -> bool:
	var take := _take
	if not await _wait(0.6, take) or not await _drain_wall(fortress(), hp_left, take):
		return false
	return await _wait(1.0, take)


func _drain_wall(target: Fortress, hp_left: float, take: int) -> bool:
	var start := target.get_hp()
	var loss := maxi(0, start - roundi(target.get_max_hp() * hp_left))
	for i in SIEGE_TICKS:
		if not await _wait(data.siege_time / SIEGE_TICKS, take):
			return false
		var goal := start - roundi(float(loss) * (i + 1) / SIEGE_TICKS)
		if target.get_hp() > goal:
			target.health.take_damage(DamageInfo.true_damage(target.get_hp() - goal))
	return true


## Outside the wave: not counted by it, no reward. In PREP the Fortress takes nothing from them, so
## it only loses what play_siege takes.
func start_lure() -> void:
	freeze_towers()
	ready_battle_cry()
	hero_health().invulnerable = true
	lure_struck = false
	fortress().struck.connect(_on_wall_struck)
	_spawn_siege(fortress(), true)


func _on_wall_struck(source: Node) -> void:
	if source in siege_units:
		lure_struck = true


## Play each practice skeleton's death instead of deleting it. Besiegers pay no rewards.
func defeat_lure() -> void:
	for unit in living_siege():
		unit.health.min_hp = 0
		unit.health.take_damage(DamageInfo.true_damage(unit.health.max_hp))
	finish_lure()


func finish_lure() -> void:
	var wall := fortress()
	if wall != null and wall.struck.is_connected(_on_wall_struck):
		wall.struck.disconnect(_on_wall_struck)
	dismiss_siege()
	hero_health().invulnerable = false
	ready_battle_cry()
	unfreeze()


func _spawn_siege(target: Fortress, lure := false) -> void:
	var scene := wave_manager.get_enemy_scene(data.siege_enemy)
	if scene == null:
		return
	var out := target.global_basis.x.normalized()
	for i in (3 if lure else data.siege_count):
		var unit := scene.instantiate() as Enemy
		unit.besieging = true
		wave_manager.apply_wave_scale_to(unit, 1)
		unit.spawn_wave = 0
		wave_manager.enemy_container.add_child(unit)
		unit.spawn_grace = false
		unit.is_in_spawn_zone = false
		unit.health.min_hp = 1
		target.claim_melee_slot(unit)
		if lure:
			unit.global_position = commander().global_position + out * 3.0 + target.global_basis.z.normalized() * (i - 1) * 1.5
		else:
			unit.global_position = target.get_melee_slot_position(unit) + out * SIEGE_RUN_UP
		unit.change_state(Enums.EnemyState.ADVANCE)
		siege_units.append(unit)
		EventBus.enemy_spawned.emit(unit)
	# The places at the wall only spread them out. Each unit must take its own as it comes: that is
	# what tells it to walk all the way there before it swings.
	for unit in siege_units:
		target.release_melee_slot(unit)


func _siege_center() -> Vector3:
	var sum := Vector3.ZERO
	for unit in siege_units:
		sum += unit.global_position
	return sum / maxi(1, siege_units.size())


func living_siege() -> Array[Enemy]:
	return siege_units.filter(func(unit: Variant) -> bool: return is_instance_valid(unit) and not unit.is_dead)


func is_siege_taunted() -> bool:
	return living_siege().any(func(unit: Enemy) -> bool: return unit.taunted_by_player)


## Before the taunt the sword takes 1 HP off a siege unit and hardly any turns round for it; those that
## do hit the commander as softly as in wave 1.
func harden_siege() -> void:
	for unit in living_siege():
		unit.health.max_hit = 1
		unit.health.max_hit_spares_skills = true
		if not unit.health.damaged.is_connected(_on_siege_cut):
			unit.health.damaged.connect(_on_siege_cut.bind(unit))
	hero_health().max_hit = data.hero_hit_cap


## The skill is learned: the sword hits in full again.
func soften_siege() -> void:
	for unit in living_siege():
		unit.health.max_hit = 0


func _on_siege_cut(_amount: int, info: DamageInfo, unit: Enemy) -> void:
	if info == null or not info.is_from_commander() or unit.health.max_hit == 0 or unit.taunted_by_player:
		return
	if _turned.size() < data.siege_turn_count and not _turned.has(unit):
		_turned.append(unit)
		# After the hit has run its course.
		unit.turn_on_hero.call_deferred()


func let_siege_die() -> void:
	for unit in living_siege():
		unit.health.min_hp = 0


## Waits real seconds that stand still on a pause. False when the scenes were cleared meanwhile.
func _wait(seconds: float, take: int) -> bool:
	var until := TimeManager.pausable_real_time + seconds
	while TimeManager.pausable_real_time < until:
		await _ticked
		if take != _take:
			return false
	return true


func _rig() -> CameraRig:
	return get_tree().get_first_node_in_group(&"camera_rig") as CameraRig
#endregion


func _restore_walls() -> void:
	for wall in _shown_walls:
		if is_instance_valid(wall):
			wall.add_to_group(OcclusionManager.OCCLUDER_GROUP)
	_shown_walls.clear()


## Ends a scene that still runs, and the walk it led.
func stop_scene() -> void:
	_take += 1
	_restore_walls()
	if commander() != null:
		(commander().command_input() as CommanderInput).guided_move = Vector2.ZERO


func dismiss_siege() -> void:
	for unit in living_siege():
		if fortress() != null:
			fortress().release_melee_slot(unit)
		unit.queue_free()
	siege_units.clear()
	_turned.clear()


func clear_all() -> void:
	stop_scene()
	dismiss_siege()
	unfreeze()
	if builds() != null:
		builds().clear_guided_placement()
	drop_limits()
	marks.hide_gate()
	marks.hide_way_out()
	free_roam()
	if builds() != null:
		builds().apply_held_upgrades()
	teach_swap(&"")
	run_state.equips_boss_drop = true
	hold_gate(false)
	if _rig() != null:
		_rig().release_spot(data.siege_glide)
	if rewards() != null:
		rewards().stop_guided_offers()


func _process(_delta: float) -> void:
	_ticked.emit()
