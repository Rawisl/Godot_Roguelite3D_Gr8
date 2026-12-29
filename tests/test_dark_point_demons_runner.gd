extends Node
## The demons of the dark point on the real level, each by its own trick, and the sacrifice rules:
## - the wave script only names demons the map can send, and the campaign's units stay out
## - offerlings die at the altar for a Dark Seal; enough of them make the wave surge
## - a killed demon leaves a black spot; a Corpse Pile raises a giant from them
## - a Life Trader's HP goes to the strongest near it; a ward keeps every effect off; meteors
##   hurt towers too; a portal brings the next wave closer; a leech slows cooldowns; a furnace slows
##   the commander; the Living Altar takes demons and bargains; a stalker shoots from a pillar until cut down

const DarkPointGame := preload("res://levels/dark_point/dark_point_game.gd")
const FROST := &"frost"
const ARROW := preload("res://entities/tower/arrow.tscn")

var passes := 0
var fails := 0
var _level: Node3D
var _commander: CharacterBody3D
var _rules: DemonRules
var _waves: WaveManager
var _run: RunState


func _ready() -> void:
	TimeManager.reset()
	_run = RunState.new()
	_run.mode = GameModeData.load_mode(GameModeData.DARK_POINT)
	add_child(_run)
	_level = (load("res://levels/dark_point/dark_point_level.tscn") as PackedScene).instantiate()
	add_child(_level)
	_commander = preload("res://entities/commander/commander.tscn").instantiate()
	_commander.position = (_level.get_node(^"Markers/DeployPoint") as Node3D).position
	add_child(_commander)
	_rules = DemonRules.find(get_tree())
	_waves = WaveManager.new()
	DarkPointGame.dress_waves(_waves)
	add_child(_waves)
	_waves._collect_spawn_zones()
	_waves.enemy_container = _level
	_waves.run_seed = 5
	# The waves only answer questions here: none may start by itself.
	_waves.set_physics_process(false)
	var map := _level.get_world_3d().navigation_map
	for i in 120:
		await get_tree().physics_frame
		if i >= 5 and _is_map_ready(map):
			break
	test_waves()
	test_units()
	await test_offerling()
	await test_surge()
	await test_boss_notches()
	await test_spots_and_pile()
	await test_life_trader()
	await test_ward()
	await test_meteor()
	await test_target_gone()
	await test_furnace()
	await test_portal()
	await test_leech()
	await test_breaker()
	await test_allies()
	await test_demons_fight_for_hero()
	await test_living_altar()
	await test_stalker()
	await test_blows()
	await test_blow_tricks()
	await test_barrage_and_volley()
	await test_marks_on_one_spot()
	await test_pedestal_sweep()
	await test_cast_in_the_dark()
	print("TEST SUMMARY: %d PASSED, %d FAILED" % [passes, fails])
	TimeManager.reset()
	Engine.time_scale = 1.0
	get_tree().quit(0 if fails == 0 else 1)


#region Helpers
func assert_true(condition: bool, label: String) -> void:
	if condition:
		passes += 1
		print("[PASS] %s" % label)
		return
	fails += 1
	printerr("[FAIL] %s" % label)


func _is_map_ready(map: RID) -> bool:
	if NavigationServer3D.map_get_iteration_id(map) == 0:
		return false
	var start := _lane(1).curve.get_point_position(0)
	return not NavigationServer3D.map_get_path(map, start, _at(11.2, -55.0), true, 1).is_empty()


func _frames(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


## Runs at four times the speed until the condition holds or that many game seconds passed.
func _until(condition: Callable, seconds: float) -> bool:
	Engine.time_scale = 4.0
	var left := seconds
	while left > 0.0 and not condition.call():
		await get_tree().physics_frame
		left -= get_physics_process_delta_time()
	Engine.time_scale = 1.0
	return condition.call()


func _at(metres: float, degrees: float) -> Vector3:
	return Vector3(cos(deg_to_rad(degrees)), 0.0, sin(deg_to_rad(degrees))) * metres


func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _lane(number: int) -> Path3D:
	return _level.get_node("LaneCurve%d" % number) as Path3D


## A demon on the field and out of its spawn grace, of wave 1 unless told. still ones do not think.
func _spawn(id: StringName, at: Vector3, lane := 1, wave := 1) -> DemonEnemy:
	var unit := (DarkPointGame.DEMONS[id] as PackedScene).instantiate() as DemonEnemy
	unit.position = at
	unit.lane_path = _lane(lane)
	unit.apply_wave_scale(1.0, 1.0, 1.0, wave)
	_level.add_child(unit)
	unit.spawn_grace = false
	unit.is_in_spawn_zone = false
	unit.change_state(Enums.EnemyState.ADVANCE)
	return unit


func _spawn_still(id: StringName, at: Vector3) -> DemonEnemy:
	var unit := _spawn(id, at)
	unit.set_physics_process(false)
	return unit


func _build_tower(at: Vector3) -> Tower:
	var tower := ARROW.instantiate() as Tower
	tower.position = at
	_level.add_child(tower)
	tower.add_to_group(&"tower_wall")
	tower.set_physics_process(false)
	Enemy.invalidate_node_cache()
	return tower


func _put_commander(at: Vector3) -> void:
	_commander.global_position = at + Vector3.UP * 0.05
	_commander.velocity = Vector3.ZERO
	_commander.health.max_hp = 100000
	_commander.health.hp = 100000
	await _frames(3)


func _kill(unit: Enemy) -> void:
	unit.take_damage(DamageInfo.new(999999, Enums.DamageType.PHYSICAL, _commander))


func _sword_hit(damage: int) -> DamageInfo:
	var info := DamageInfo.new(damage, Enums.DamageType.PHYSICAL, _commander, 0.0, Vector3.FORWARD)
	info.poise_damage = 1
	return info


## Clears the field and the rules for the next test.
func _clean() -> void:
	for node in get_tree().get_nodes_in_group(&"enemy"):
		(node as Enemy).cull(&"TEST")
	for node in get_tree().get_nodes_in_group(&"tower"):
		node.queue_free()
	for node in get_tree().get_nodes_in_group(DemonPortal.GROUP):
		node.queue_free()
	_rules._reset()
	await _frames(4)
	Enemy.invalidate_node_cache()
#endregion


func test_waves() -> void:
	var script := _waves.wave_script
	var known := true
	for wave in range(1, GameConfig.victory_wave + 1):
		var units := 0
		for entry in script.get_wave(wave):
			known = known and DarkPointGame.DEMONS.has(entry.enemy_type)
			units += entry.count
		known = known and units > 0
	assert_true(known, "every wave of the map sends demons this map has")
	assert_true(_waves.get_enemy_scene(&"grunt") == null, "the campaign's units stay out")
	var endless := _waves.generate_wave_composition(33, 5)
	assert_true(not endless.is_empty() and endless.all(func(unit: Dictionary) -> bool: return DarkPointGame.DEMONS.has(unit.id)),
			"and so they do in endless")


func test_units() -> void:
	var right := true
	for id: StringName in DarkPointGame.DEMONS:
		var data := _waves.get_enemy_data(id)
		var named := tr(StringName(data.display_name_key)) != data.display_name_key if data != null else false
		var unit := DarkPointGame.DEMONS[id].instantiate() as DemonEnemy
		var ok := data is DemonData and data.id == id and named and unit != null and unit.data == data \
				and unit.get_node(^"Model").get_child_count() == 1
		if not ok:
			printerr("  wrong: %s" % id)
		right = right and ok
		if unit != null:
			unit.free()
	assert_true(right, "each demon has its data, its name and a model")
	_check_parts()


## The bones effects hang on and the clips the model plays, by name: a new export of a model must keep them.
func _check_parts() -> void:
	var whole := true
	for id: StringName in DarkPointGame.DEMONS:
		var unit := DarkPointGame.DEMONS[id].instantiate() as DemonEnemy
		var model := unit.get_node(^"Model").get_child(0) as DemonModel
		var wanted: Array[String] = ["Body", "Head", "ArmL", "ArmR", "LegL", "LegR"]
		match id:
			&"mana_leech", &"life_trader", &"corpse_pile":
				wanted = ["Body", "Head", "ArmL", "ArmR"]
			&"living_furnace":
				wanted = ["Body", "ArmL", "ArmR", "LegL", "LegR"]
			&"living_altar":
				wanted = ["Body"]
		var rig := model as DemonRigModel
		var ok := wanted.all(func(part: String) -> bool: return model.find_child(part) is MeshInstance3D)
		if rig != null:
			var bones := rig.find_child("Skeleton3D") as Skeleton3D
			var clips := rig.find_child("AnimationPlayer") as AnimationPlayer
			var played: Array[String] = ["idle", "walk", "attack", "stagger"]
			if (unit.data as DemonData).blow_range > 0.0:
				played.append("blow")
			if id == &"pillar_stalker":
				played.append_array(["climb", "fall"])
			ok = wanted.all(func(part: String) -> bool: return bones.find_bone(part) >= 0) \
					and played.all(func(clip: String) -> bool: return clips.has_animation(clip))
		ok = ok and (rig != null or id == &"living_altar")
		if not ok:
			printerr("  parts missing: %s" % id)
		whole = whole and ok
		unit.free()
	assert_true(whole, "and every part of it that moves")


func test_offerling() -> void:
	assert_true(get_tree().get_nodes_in_group(DemonAltar.GROUP).size() == 1, "the map has one altar")
	var wave := 1
	var served := {}
	for number in range(1, 5):
		var probe := _spawn_still(&"offerling", _lane(number).curve.get_point_position(0))
		served[_rules.nearest_altar(probe)] = true
		probe.cull(&"TEST")
	assert_true(served.size() == 1 and not served.has(null), "every lane goes to it")
	# The lane farthest from the altar.
	var lane := 3
	var start := _lane(lane).curve.sample_baked(8.0)
	var unit := _spawn(&"offerling", start, lane, wave)
	var altar := _rules.nearest_altar(unit) as DemonAltar
	assert_true(altar != null, "an offerling picks it")
	var kneeling := await _until(func() -> bool: return unit.is_casting(), 60.0)
	assert_true(kneeling and _flat(unit.global_position, altar.global_position) <= altar.reach + 0.3, "walks to it and kneels")
	unit.apply_stun(0.2)
	assert_true(not unit.is_casting() and _rules.seals == 0, "a stun cuts the offering short")
	var died := await _until(func() -> bool: return _rules.seals == 1, 12.0)
	assert_true(died, "left alone it dies there for one Dark Seal")
	assert_true(_rules.spot_count() == 0, "and leaves no black spot")
	var other := _spawn(&"offerling", start, lane, wave)
	_kill(other)
	assert_true(_rules.seals == 1, "killed on the way it gives none")
	await _clean()


func test_surge() -> void:
	_waves.current_wave = 3
	var unit := _spawn_still(&"blade_breaker", _at(30.0, 79.0))
	unit.spawn_wave = 3
	var next := _spawn_still(&"blade_breaker", _at(32.0, 79.0))
	next.spawn_wave = 4
	var hp := unit.health.max_hp
	var speed := unit.speed_multiplier
	for i in _rules.data.seals_per_surge - 1:
		_rules.add_seal()
	assert_true(unit.health.max_hp == hp, "one seal short nothing happens")
	_rules.add_seal()
	assert_true(unit.health.max_hp == roundi(hp * _rules.data.surge_hp_mult) and unit.health.hp == unit.health.max_hp
			and unit.speed_multiplier > speed, "with enough seals the running wave has more HP and speed")
	assert_true(next.health.max_hp == hp, "the units of another wave do not")
	var late := _spawn_still(&"blade_breaker", _at(34.0, 79.0))
	late.spawn_wave = 3
	EventBus.enemy_spawned.emit(late)
	assert_true(late.health.max_hp == unit.health.max_hp, "one of that wave still to come does")
	_rules.surge(3)
	assert_true(unit.health.max_hp == roundi(hp * _rules.data.surge_hp_mult), "a wave surges once")
	await _clean()


func test_boss_notches() -> void:
	for i in 4:
		_rules.add_seal()
	_waves.fixed_bosses = {5: &"black_dragon"}
	EventBus.wave_started.emit(5, true)
	assert_true(_rules.boss_notches() == 4, "a boss comes with the seals there are")
	EventBus.wave_cleared.emit(4)
	assert_true(_rules.seals == 4, "clearing a normal wave keeps them")
	EventBus.wave_cleared.emit(5)
	assert_true(_rules.seals == 0 and _rules.boss_notches() == 0, "after the boss wave they start over")
	_waves.fixed_bosses = {}
	await _clean()


func test_spots_and_pile() -> void:
	await _put_commander(_at(12.0, -56.0))
	var pile := _spawn(&"corpse_pile", _at(33.0, 121.0), 4) as CorpsePile
	for i in pile.demon().spots_needed:
		var dead := _spawn_still(&"mana_leech", _at(30.0 + i, 118.0))
		_kill(dead)
	assert_true(_rules.spot_count() == pile.demon().spots_needed, "a killed demon leaves a black spot")
	var gathered := await _until(func() -> bool: return pile.is_casting(), 25.0)
	assert_true(gathered and _rules.spot_count() == 0, "a Corpse Pile gathers them and stops to raise something")
	var giants := func() -> Array: return get_tree().get_nodes_in_group(&"enemy").filter(
			func(node: Node) -> bool: return (node as Enemy).data.id == &"pile_giant")
	var before := _waves._wave_units.size()
	var raised := await _until(func() -> bool: return giants.call().size() == 1, 8.0)
	assert_true(raised and pile.spots_held == 0, "one big demon stands up and the pile starts over")
	assert_true(_waves._wave_units.size() == before + 1, "it counts for the wave")
	assert_true((giants.call()[0] as Enemy).reward_scale == Vector4.ZERO, "and pays nothing")
	await _clean()
	_rules.drop_spot(Vector3.ZERO)
	await _until(func() -> bool: return _rules.spot_count() == 0, _rules.data.spot_seconds + 2.0)
	assert_true(_rules.spot_count() == 0, "a spot nobody takes fades")


func test_life_trader() -> void:
	var trader := _spawn_still(&"life_trader", _at(30.0, 79.0))
	var weak := _spawn_still(&"mana_leech", _at(31.0, 79.0))
	var strong := _spawn_still(&"living_furnace", _at(33.0, 79.0))
	var far := _spawn_still(&"pile_giant", _at(48.0, 83.0))
	strong.health.hp = 10
	var gift := trader.health.max_hp
	var strong_max := strong.health.max_hp
	var far_max := far.health.max_hp
	var weak_max := weak.health.max_hp
	_kill(trader)
	assert_true(strong.health.max_hp == strong_max + gift and strong.health.hp == 10 + gift, "a Life Trader's HP goes to the strongest demon near it")
	assert_true(weak.health.max_hp == weak_max and far.health.max_hp == far_max, "not to a weaker one nor one too far")
	await _clean()


func test_ward() -> void:
	var bearer := _spawn_still(&"ward_bearer", _at(30.0, 79.0)) as WardBearer
	var near := _spawn_still(&"blade_breaker", _at(32.0, 79.0))
	var far := _spawn_still(&"blade_breaker", _at(42.0, 85.0))
	near.apply_slow(0.5, 5.0)
	near.apply_burn(50.0, 5.0, Enums.DamageType.PHYSICAL)
	bearer.ward_around()
	assert_true(is_equal_approx(near.get_slow_factor(), 1.0) and near.burn_timer <= 0.0, "a ward takes off the effects a demon has")
	var refused := not near.apply_slow(0.5, 5.0) and not near.apply_stun(1.0) and not near.apply_freeze(1.0) \
			and not near.apply_burn(50.0, 5.0, Enums.DamageType.PHYSICAL) and not near.apply_skill_slide(Vector3.RIGHT, 0.2, true) \
			and not near.apply_wound(0.2, 3.0)
	near.apply_commander_taunt(_commander, 3.0)
	near.apply_knockback(Vector3.RIGHT * 3.0)
	assert_true(refused and not near.taunted_by_player and near.velocity.is_zero_approx()
			and near.current_state != Enums.EnemyState.STAGGER, "and refuses every new one, pull, push and taunt too")
	var hp := near.health.hp
	near.take_damage(_sword_hit(20))
	assert_true(near.health.hp == hp - 20 and near.current_state != Enums.EnemyState.STAGGER, "damage still lands")
	assert_true(far.apply_slow(0.5, 5.0), "a demon outside the ward is slowed")
	_kill(bearer)
	near.set_physics_process(true)
	await _until(func() -> bool: return not near.is_effect_warded(), 2.0)
	assert_true(near.apply_slow(0.5, 5.0), "with the bearer dead effects work again")
	await _clean()


func test_meteor() -> void:
	await _put_commander(_at(12.0, -56.0))
	var tower := _build_tower(_at(33.0, 95.0))
	var caller := _spawn(&"meteor_caller", _at(46.0, 83.0), 3)
	var rings := [0]
	var count := func(kind: StringName, _at_point: Vector3, _radius: float, _time: float) -> void:
		if kind.begins_with(DemonMeteor.MARK):
			rings[0] += 1
	EventBus.telegraph_started.connect(count)
	var hp := tower.health.hp
	var called := await _until(func() -> bool: return rings[0] > 0, 15.0)
	assert_true(called and tower.health.hp == hp, "a Meteor Caller marks a circle on a tower first")
	assert_true(_flat(caller.global_position, tower.global_position) > 8.0, "from outside a tower's range")
	_kill(caller)
	var hit := await _until(func() -> bool: return tower.health.hp < hp, 3.0)
	assert_true(hit, "the meteor falls though its caller is dead, and hurts the tower")
	EventBus.telegraph_started.disconnect(count)
	await _put_commander(_at(30.0, 79.0))
	var standing := _spawn_still(&"meteor_caller", _at(36.0, 82.0))
	var meteor := MeteorCaller.METEOR.instantiate() as DemonMeteor
	_level.add_child(meteor)
	var bombs := [0]
	var bomb := func(_at_point: Vector3, _radius: float, _centre: Vector3) -> void: bombs[0] += 1
	EventBus.enemy_exploded.connect(bomb)
	meteor.fall(_commander.global_position, 2.2, 0.4, DemonStrike.new(standing, 14))
	var hero_hp: int = _commander.health.hp
	_commander.global_position += Vector3(4.0, 0.0, 0.0)
	await _frames(40)
	assert_true(_commander.health.hp == hero_hp, "the commander can walk out of the circle")
	EventBus.enemy_exploded.disconnect(bomb)
	assert_true(bombs[0] == 0 and not is_instance_valid(meteor), "the called rock lands with its own burst, not with a bomb's fire")
	await _clean()


## A tower taken off the field while a demon is on its way to it.
func test_target_gone() -> void:
	await _put_commander(_at(12.0, -56.0))
	for id: StringName in [&"meteor_caller", &"mana_leech"]:
		var tower := _build_tower(_at(33.0, 95.0))
		var unit := _spawn(id, _at(46.0, 83.0), 3)
		await _frames(2)
		unit.set_target(tower)
		unit.change_state(Enums.EnemyState.CHASE)
		tower.free()
		assert_true(not unit._is_hero(unit.current_target) and not unit._is_crowd_target(unit.current_target), "a freed target is nobody's hero (%s)" % id)
		await _frames(2)
		assert_true(unit.current_target == null or is_instance_valid(unit.current_target), "the next tick lets go of it")
		var from := unit.global_position
		await _until(func() -> bool: return _flat(unit.global_position, from) > 1.0, 4.0)
		assert_true(_flat(unit.global_position, from) > 1.0, "and the demon walks on")
		await _clean()


func test_furnace() -> void:
	var place := _at(33.0, 121.0)
	var tower := _build_tower(place)
	await _put_commander(place + Vector3(-2.5, 0.0, 0.0))
	var furnace := _spawn_still(&"living_furnace", place + Vector3(-3.0, 0.0, 2.0)) as LivingFurnace
	var tower_hp := tower.health.hp
	var hero_hp: int = _commander.health.hp
	var free_speed: float = _commander.get_move_speed()
	var free_swing := _swing_seconds()
	furnace.weigh_down()
	assert_true(is_equal_approx(_commander.get_move_speed(), free_speed * (1.0 - furnace.demon().aura_slow)), "a Living Furnace slows the commander beside it")
	assert_true(is_equal_approx(_swing_seconds(), free_swing / (1.0 - furnace.demon().aura_attack_slow)), "and its swings")
	# Stunned, so that it renews its breath without a blow.
	furnace.set_physics_process(true)
	furnace.spawn_grace = false
	furnace.apply_stun(3.0)
	await _until(func() -> bool: return false, 1.2)
	furnace.set_physics_process(false)
	assert_true(_commander.status.has(StatusComponent.ATTACK_SLOW), "for as long as it stays")
	assert_true(tower.health.hp == tower_hp and _commander.health.hp == hero_hp and is_equal_approx(tower.get_fire_rate_mult(), 1.0),
		"its breath hurts nobody and leaves the tower be")
	await _put_commander(place + Vector3(6.0, 0.0, -5.0))
	await _until(func() -> bool: return not _commander.status.has(StatusComponent.ATTACK_SLOW), 1.0)
	assert_true(is_equal_approx(_commander.get_move_speed(), free_speed) and is_equal_approx(_swing_seconds(), free_swing), "both pass once it is out of the ring")
	var heat := furnace.demon()
	_commander.status.apply(StatusComponent.SLOW, heat.aura_slow * 0.5, 3.0, 3.0)
	_commander.weigh_down(heat.aura_slow, heat.aura_attack_slow, LivingFurnace.HOLD)
	assert_true(is_equal_approx(_commander.get_move_speed(), free_speed * (1.0 - heat.aura_slow)), "its breath is stronger than a weak slow")
	await _until(func() -> bool: return false, LivingFurnace.HOLD + 0.3)
	assert_true(_commander.get_move_speed() > free_speed * (1.0 - heat.aura_slow) + 0.01, "but does not stay as long as that would have")
	_commander.status.remove(StatusComponent.SLOW)
	_commander.apply_slow_status()
	_commander.weigh_down(heat.aura_slow, heat.aura_attack_slow, LivingFurnace.HOLD)
	assert_true(_commander.status.strength(StatusComponent.SLOW) > heat.aura_slow and _commander.status.time_left(StatusComponent.SLOW) > 2.0,
		"a stronger slow stays as it is")
	_commander.status.clear()
	var ring := furnace.get_node(^"AuraRing") as MeshInstance3D
	assert_true(is_equal_approx(ring.global_basis.x.length(), furnace.demon().aura_radius * 2.0), "its ring is as wide as its heat")
	await _clean()


## Seconds the commander's first swing takes now.
func _swing_seconds() -> float:
	_commander._start_attack(1)
	var seconds: float = _commander._attack_timer
	_commander._interrupt_attack()
	return seconds


func test_portal() -> void:
	await _put_commander(_at(12.0, -56.0))
	var warden := _spawn(&"portal_warden", _lane(4).curve.sample_baked(4.0), 4, 1)
	var casting := await _until(func() -> bool: return warden.is_casting(), 25.0)
	assert_true(casting and get_tree().get_nodes_in_group(DemonPortal.GROUP).is_empty(), "a Portal Warden stops on its lane and channels")
	var rift := (warden as PortalWarden)._rift
	var torn_at := rift.global_transform
	var torn_size := (rift.mesh as QuadMesh).size
	var opened := await _until(func() -> bool: return not get_tree().get_nodes_in_group(DemonPortal.GROUP).is_empty(), 10.0)
	assert_true(opened, "left alone it opens a portal")
	if not opened:
		await _clean()
		return
	var portal := get_tree().get_first_node_in_group(DemonPortal.GROUP) as DemonPortal
	assert_true(portal.serves(2) and not portal.serves(1) and portal.lane == _lane(4), "for the next wave, on that lane")
	assert_true(_flat(portal.global_position, Vector3.ZERO) < _flat(_lane(4).curve.get_point_position(0), Vector3.ZERO) - 8.0,
			"much nearer than the spawn zone")
	var face := portal.get_node(^"Face") as MeshInstance3D
	assert_true(face.global_transform.is_equal_approx(torn_at) and portal.face_size() == torn_size and (face.mesh as QuadMesh).material == PortalWarden.RIFT,
			"it is the rift of the channel wide open: one shape, one place")
	_kill(warden)
	await _frames(2)
	portal.share = 1.0
	_waves._clear_spawn_queue()
	_waves._append_wave_to_queue(2)
	_waves._try_spawn_next_enemy()
	var out := _waves._wave_units.back() as Enemy
	assert_true(_flat(out.global_position, portal.global_position) < 2.0 and out.lane_path == _lane(4) and not out.spawn_grace,
			"a group of that wave comes out of it onto that lane")
	_waves._clear_spawn_queue()
	EventBus.wave_cleared.emit(2)
	await _frames(45)
	assert_true(not is_instance_valid(portal), "it closes once that wave is cleared")
	var cut := _spawn(&"portal_warden", _lane(2).curve.sample_baked(18.0), 2, 1)
	await _until(func() -> bool: return cut.is_casting(), 20.0)
	_kill(cut)
	await _frames(3)
	assert_true(get_tree().get_nodes_in_group(DemonPortal.GROUP).is_empty(), "killed in time it opens none")
	await _clean()


func test_leech() -> void:
	var runner := get_tree().get_first_node_in_group(&"skill_runner") as SkillRunner
	runner.state.active[0] = &"whirlwind"
	runner.state.active[1] = &"firebomb"
	var total := runner.cooldown_of(&"whirlwind")
	runner._cooldowns[&"whirlwind"] = total - 0.5
	await _put_commander(_at(30.0, 79.0))
	var leech := _spawn_still(&"mana_leech", _commander.global_position + Vector3(1.0, 0.0, 0.0))
	leech.set_target(_commander)
	leech.rotation.y = atan2(-1.0, 0.0)
	var ready_before := runner.get_cooldown_left(1)
	leech._execute_melee_strike()
	assert_true(is_equal_approx(ready_before, 0.0) and is_equal_approx(runner.get_cooldown_left(1), leech.demon().cooldown_added),
			"a Mana Leech's hit puts seconds on a ready skill")
	assert_true(is_equal_approx(runner.get_cooldown_left(0), total), "never more than the full cooldown")
	var model := leech.get_node(^"Model").get_child(0) as ManaLeechModel
	var swelled := await _until(func() -> bool: return model._full > 0.9, 1.0)
	assert_true(swelled and float(model._skin.get(ManaLeechModel.FULL)) > 0.9, "and its sac swells with it")
	runner.reset_cooldowns()
	_commander.is_dodging = true
	leech._execute_melee_strike()
	_commander.is_dodging = false
	assert_true(not runner.has_cooldown_left(), "a hit dodged costs nothing")
	runner.reset()
	await _clean()


## Ma Kiếm on this map: it calls the demons that were killed here, and nobody before the first.
func test_allies() -> void:
	var breaker := _spawn_still(&"blade_breaker", _at(30.0, 79.0))
	assert_true(HeroAlly.can_turn(breaker), "a demon can change sides")
	for id: StringName in [&"offerling", &"living_altar"]:
		var still := DarkPointGame.DEMONS[id].instantiate() as Enemy
		assert_true(not still.can_change_sides(), "%s never strikes: it stays out of it" % id)
		still.free()
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	_waves._beaten_kinds.clear()
	assert_true(_waves.make_ally_unit(rng, false, 1.0) == null, "nobody comes before the first kill")
	_waves._beaten_kinds.assign([&"offerling"])
	assert_true(_waves.make_ally_unit(rng, false, 1.0) == null, "nor when only Offerlings fell")
	_waves._beaten_kinds.assign([&"offerling", &"blade_breaker", &"mana_leech"])
	var came: Dictionary[StringName, bool] = {}
	for i in 24:
		var one := _waves.make_ally_unit(rng, i % 2 == 0, 1.0)
		came[one.data.id] = true
		one.free()
	assert_true(came.size() == 2 and came.has(&"blade_breaker") and came.has(&"mana_leech"), "only demons that were killed come (%s)" % [came.keys()])
	var ally := _waves.make_ally_unit(rng, false, 1.0)
	HeroAlly.call_up(ally, _level, _at(30.0, 77.0), 0.0, 8.0)
	await _frames(3)
	assert_true(not ally.has_node(^"DarkVeil") and Enemy.is_seen(ally), "the dark does not hide it")
	var hits := DemonStrike.new(breaker, 5).land(get_tree(), ally.global_position, 1.0)
	assert_true(ally in hits, "a demon's blow hurts it")
	ally.queue_free()
	var lord := _waves._make_ally(DarkPointGame.BOSSES[&"demon_lord"], 5, 1.0, false) as DemonLord
	HeroAlly.call_up(lord, _level, _at(30.0, 77.0), 0.0, 8.0)
	await _frames(3)
	lord.spawn_grace = false
	lord.take_damage(DamageInfo.new(100000000, Enums.DamageType.PHYSICAL, breaker))
	assert_true(lord.is_dead and not lord.is_down(), "the Demon Lord has one life on the commander's side")
	lord.queue_free()
	await _clean()


## Each demon, and each boss, called up beside a crowd of its own kind: it hurts them, never the commander, a tower
## or the barrier, and gives no red warning.
func test_demons_fight_for_hero() -> void:
	var warned: Array[StringName] = []
	var hear := func(kind: StringName, _a: Variant = null, _b: Variant = null, _c: Variant = null, _d: Variant = null, _e: Variant = null, _f: Variant = null) -> void:
		if DemonArea.is_mark(kind) or kind.begins_with(DemonMeteor.MARK):
			warned.append(kind)
	EventBus.telegraph_started.connect(hear)
	EventBus.melee_telegraph_started.connect(hear)
	var middle := _at(30.0, 79.0)
	await _put_commander(middle + Vector3(1.5, 0.0, 1.5))
	var kinds := DarkPointGame.DEMONS.duplicate()
	kinds.erase(&"offerling")
	kinds.erase(&"living_altar")
	var bosses := DarkPointGame.BOSSES
	for id: StringName in kinds.keys() + bosses.keys():
		var scene: PackedScene = bosses[id] if bosses.has(id) else kinds[id]
		# In the dark their shells take the first hits, so the hits count and not the HP.
		var blows: Array[int] = []
		for i in 5:
			var foe := _spawn_still(&"blade_breaker", middle + Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 5.0) * 3.5)
			foe.health.set_max_hp(1000000, false)
			foe.health.hp = 1000000
			foe.health.damaged.connect(func(amount: int, _info: DamageInfo) -> void: blows.append(amount))
		var hero_hp: int = _commander.health.hp
		var ally := _waves._make_ally(scene, 5, 1.0, false)
		assert_true(ally.can_change_sides(), "%s can fight for the commander" % id)
		warned.clear()
		HeroAlly.call_up(ally, _level, middle, 0.0, 7.0)
		var hurt := await _until(func() -> bool: return blows.any(func(amount: int) -> bool: return amount > 0), 7.0)
		assert_true(hurt, "%s hurts the wild ones" % id)
		var ally_id := ally.get_instance_id()
		var gone := await _until(func() -> bool: return not is_instance_id_valid(ally_id), 12.0)
		assert_true(gone and Enemy.allies.is_empty(), "%s is gone after its time" % id)
		assert_true(_commander.health.hp >= hero_hp, "%s leaves the commander alone" % id)
		assert_true(warned.is_empty(), "%s marks no red ground" % id)
		await _clean()
	EventBus.telegraph_started.disconnect(hear)
	EventBus.melee_telegraph_started.disconnect(hear)


func test_breaker() -> void:
	_run.grant_weapon(FROST)
	_run.equipped_weapon = FROST
	var full := _run.get_durability(FROST)
	var breaker := _spawn_still(&"blade_breaker", _at(30.0, 79.0))
	var iron := breaker.place_on("ArmR", BladeBreaker.IRON_R)
	assert_true((iron[0] as Node).name == "OnHandR", "what gathers on its fist hangs on the hand, not on the shoulder")
	breaker.take_damage(_sword_hit(5))
	assert_true(full > 0 and _run.get_durability(FROST) == full, "a sword hit on a Blade Breaker costs the weapon nothing")
	_run.equipped_weapon = RunState.BASE_WEAPON
	await _clean()


func test_living_altar() -> void:
	await _put_commander(_at(12.0, -56.0))
	EventBus.wave_started.emit(3, false)
	assert_true(_rules.living_altar() == null, "no Living Altar before its wave")
	EventBus.wave_started.emit(_rules.data.living_altar_from, false)
	var altar := _rules.living_altar() as LivingAltar
	assert_true(altar != null, "one rises on its wave")
	if altar == null:
		return
	var beside := false
	for zone in _waves.get_wave_zones(_rules.data.living_altar_from):
		var curve := _lane(int(String(zone.name).trim_prefix("Lane"))).curve
		beside = beside or curve.get_closest_point(altar.global_position).distance_to(altar.global_position) < 2.5
	assert_true(beside, "beside a lane of that wave")
	await _frames(3)
	assert_true(not altar.has_node(^"DarkVeil") and not altar.in_dark, "it shows in the dark")
	var victim := _spawn(&"mana_leech", altar.global_position + Vector3(0.8, 0.0, 0.0))
	await _until(func() -> bool: return _rules.seals == 1, 2.0)
	assert_true(_rules.seals == 1 and (not is_instance_valid(victim) or victim.is_dead), "a demon that brushes it is sacrificed")
	assert_true(not altar.can_bargain(), "the commander is too far to bargain")
	await _put_commander(altar.global_position + Vector3(1.8, 0.0, 0.0))
	var hp: int = _commander.health.hp
	var bonus: float = _commander.get_weapon_dealt_bonus()
	assert_true(altar.bargain() and _commander.health.hp == hp - roundi(hp * altar.demon().offer_hp_share), "beside it, blood is paid")
	assert_true(is_equal_approx(_commander.get_weapon_dealt_bonus(), bonus + altar.demon().offer_damage_bonus), "for more damage")
	assert_true(not altar.bargain(), "once per altar")
	await _until(func() -> bool: return _rules.bargain_left() <= 0.0, altar.demon().offer_seconds + 2.0)
	assert_true(is_equal_approx(_commander.get_weapon_dealt_bonus(), bonus), "until the time is up")
	_kill(altar)
	assert_true(_rules.living_altar() == null, "it can be broken")
	_rules.raise_living_altar(7)
	assert_true(_rules.living_altar() != null, "a later wave raises another")
	EventBus.wave_cleared.emit(7)
	assert_true(_rules.living_altar() == null, "gone when its wave is cleared")
	await _clean()


func test_stalker() -> void:
	await _put_commander(_at(12.0, -56.0))
	var tower := _build_tower(_at(31.0, -49.0))
	var stalker := _spawn(&"pillar_stalker", _at(42.0, -88.0), 1) as PillarStalker
	var rig := stalker.rig_model()
	await _until(func() -> bool: return stalker.perch_state == PillarStalker.Perch.CLIMBING, 25.0)
	await _frames(6)
	assert_true(rig._clip == &"climb", "on its way up it shows its climb")
	var up := await _until(func() -> bool: return stalker.perch_state == PillarStalker.Perch.UP, 25.0)
	assert_true(up, "a Pillar Stalker climbs a pillar")
	if not up:
		await _clean()
		return
	var model := stalker.get_node(^"Model") as Node3D
	assert_true(model.position.y > 4.0 and stalker.is_hidden_from_towers(), "and stands on top, out of the towers' aim")
	var hp := tower.health.hp
	var hit := await _until(func() -> bool: return tower.health.hp < hp, 10.0)
	assert_true(hit, "from there it hits the tower")
	var other := _spawn(&"pillar_stalker", _at(42.0, -88.0), 1) as PillarStalker
	await _until(func() -> bool: return other.is_perched(), 25.0)
	assert_true(other._pillar != stalker._pillar, "two never share a pillar")
	stalker.take_damage(_sword_hit(5))
	assert_true(not stalker.is_perched() and is_zero_approx(model.position.y), "a sword cut at the foot brings it down")
	assert_true(stalker.current_state == Enums.EnemyState.STAGGER and stalker.stagger_timer > 1.0, "stunned")
	assert_true(rig._clip == &"fall" and Vector2(rig.position.x, rig.position.z).length() > 1.0, "and is seen to fall from the top")
	await _until(func() -> bool: return rig._at > 1.0, 3.0)
	assert_true(rig._clip == &"fall" and rig.position.is_zero_approx(), "to where its body lies")
	assert_true(stalker.current_state == Enums.EnemyState.STAGGER, "and stays stunned there, whatever it was about to do")
	var walkable := NavigationServer3D.map_get_closest_point(_level.get_world_3d().navigation_map, stalker.global_position)
	assert_true(_flat(walkable, stalker.global_position) < 0.5 and stalker.collision_mask != 0, "on open ground")
	var again := await _until(func() -> bool: return stalker.perch_state == PillarStalker.Perch.UP, 30.0)
	assert_true(again, "then it climbs again")
	var field := StonePillars.find(get_tree())
	field.topple(stalker._pillar, Vector3.RIGHT, stalker.look_of_fx())
	await _frames(3)
	assert_true(not stalker.is_perched() and stalker.current_state == Enums.EnemyState.STAGGER, "a pillar that falls takes it down with it")
	field.restore()
	await _clean()


## A demon facing the commander that far off, its blow ready.
func _ready_to_blow(id: StringName, gap: float) -> DemonEnemy:
	await _put_commander(_at(29.0, 79.0))
	var unit := _spawn(id, _at(29.0 + gap, 79.0), 3)
	if unit is PortalWarden:
		unit._done = true
	unit._blow_rest_left = 0.0
	return unit


func test_blows() -> void:
	var kinds: Dictionary[StringName, float] = {&"life_trader": 4.0, &"living_furnace": 3.0, &"portal_warden": 6.0,
			&"corpse_pile": 5.5, &"pile_giant": 2.5, &"ward_bearer": 2.0, &"mana_leech": 4.5, &"blade_breaker": 2.4}
	var marks := [0, 0]
	var on_circle := func(kind: StringName, _p: Vector3, _r: float, _t: float) -> void:
		marks[0] += 1 if DemonArea.is_mark(kind) else 0
	var on_shape := func(kind: StringName, _p: Vector3, _w: Vector3, _r: float, _a: float, _b: float, _t: float) -> void:
		marks[0] += 1 if DemonArea.is_mark(kind) else 0
	var on_cancel := func(kind: StringName, _p: Vector3) -> void:
		marks[1] += 1 if DemonArea.is_mark(kind) else 0
	EventBus.telegraph_started.connect(on_circle)
	EventBus.melee_telegraph_started.connect(on_shape)
	EventBus.telegraph_cancelled.connect(on_cancel)
	for id in kinds:
		marks[0] = 0
		marks[1] = 0
		var unit := await _ready_to_blow(id, kinds[id])
		var begun := await _until(func() -> bool: return unit.is_blowing(), 1.0)
		var hp: int = _commander.health.hp
		assert_true(begun and marks[0] == 1, "%s winds its blow up and marks the ground" % id)
		var landed := await _until(func() -> bool: return not unit.is_blowing(), 3.0)
		var hit: bool = landed and _commander.health.hp < hp
		assert_true(hit and unit._blow_rest_left > 1.0, "it hurts a commander who stays, then rests")
		var rig := unit.rig_model()
		await _frames(2)
		assert_true(rig._clip == &"blow" and rig._at >= rig.blow_strike * 0.95, "its hand comes down with the hit (%.2f of %.2f s)" % [rig._at, rig.blow_strike])
		await _clean()
		unit = await _ready_to_blow(id, kinds[id])
		await _until(func() -> bool: return unit.is_blowing(), 1.0)
		hp = _commander.health.hp
		_commander.global_position = _at(29.0, 60.0)
		await _until(func() -> bool: return not unit.is_blowing(), 3.0)
		assert_true(_commander.health.hp == hp, "one who walks off the mark is not hit")
		await _clean()
		marks[1] = 0
		unit = await _ready_to_blow(id, kinds[id])
		await _until(func() -> bool: return unit.is_blowing(), 1.0)
		hp = _commander.health.hp
		unit.stun_immunity_timer = 0.0
		unit.effect_ward_left = 0.0
		unit.apply_stun(0.5)
		assert_true(not unit.is_blowing() and marks[1] == 1 and _commander.health.hp == hp, "a stun cuts it short and clears the mark")
		await _clean()
	EventBus.telegraph_started.disconnect(on_circle)
	EventBus.melee_telegraph_started.disconnect(on_shape)
	EventBus.telegraph_cancelled.disconnect(on_cancel)
	var quiet := true
	for id: StringName in [&"offerling", &"living_altar"]:
		quiet = quiet and (_waves.get_enemy_data(id) as DemonData).blow_range <= 0.0
	assert_true(quiet, "an Offerling and the Living Altar never strike")


func test_blow_tricks() -> void:
	# The blood thread heals the worst hurt demon near.
	var trader := await _ready_to_blow(&"life_trader", 4.0)
	trader.set_physics_process(false)
	var hurt := _spawn_still(&"living_furnace", trader.global_position + Vector3(3.0, 0.0, 3.0))
	hurt.health.take_damage(DamageInfo.new(100))
	var hp := hurt.health.hp
	trader.start_blow(_commander)
	trader._land_blow()
	assert_true(hurt.health.hp > hp, "a Life Trader's blow heals the demon hurt worst")
	await _clean()
	# Ground left behind; it slows only where it is meant to.
	for id: StringName in [&"living_furnace", &"corpse_pile"]:
		var unit := await _ready_to_blow(id, 3.0)
		unit.set_physics_process(false)
		_commander.status.clear_all() if _commander.status.has_method(&"clear_all") else null
		unit.start_blow(_commander)
		unit._land_blow()
		var pools := _level.find_children("*", "DemonPool", true, false)
		var before: int = _commander.health.hp
		if id == &"living_furnace":
			var fire := (pools[0] as DemonPool)._area
			var side := fire.way.cross(Vector3.UP)
			assert_true(fire.shape == DemonArea.Shape.CONE and fire.touches(fire.origin + fire.way * 4.0, 0.1)
					and not fire.touches(fire.origin + fire.way * 1.0 + side * 3.0, 0.1)
					and not fire.touches(fire.origin - fire.way * 2.0, 0.1), "the fire on the ground is the cone it breathed")
		unit.global_position = _at(50.0, 79.0)
		await _frames(45)
		var slowed: bool = _commander.status.strength(StatusComponent.SLOW) > 0.0
		assert_true(pools.size() == 1 and _commander.health.hp < before, "the ground a %s strikes goes on hurting" % id)
		assert_true(slowed == (id == &"corpse_pile"), "and %s" % ("slows the commander" if id == &"corpse_pile" else "does not slow"))
		await _until(func() -> bool: return _level.find_children("*", "DemonPool", true, false).is_empty(), 6.0)
		assert_true(_level.find_children("*", "DemonPool", true, false).is_empty(), "for its time only")
		await _clean()
		await _until(func() -> bool: return _commander.status.strength(StatusComponent.SLOW) <= 0.0, 5.0)
	# Pushes and pulls.
	for id: StringName in [&"ward_bearer", &"pile_giant", &"portal_warden"]:
		var unit := await _ready_to_blow(id, 5.0 if id == &"portal_warden" else 2.0)
		unit.set_physics_process(false)
		var gap := _flat(_commander.global_position, unit.global_position)
		unit.start_blow(_commander)
		unit._land_blow()
		await _frames(40)
		var moved := _flat(_commander.global_position, unit.global_position) - gap
		assert_true(moved < -1.0 if id == &"portal_warden" else moved > 1.0, "a %s moves the commander (%.1f m)" % [id, moved])
		await _clean()
	# The leap drains skills and carries the leech forward.
	var runner := get_tree().get_first_node_in_group(&"skill_runner") as SkillRunner
	runner.state.active[0] = &"whirlwind"
	var leech := await _ready_to_blow(&"mana_leech", 4.5)
	var from := leech.global_position
	await _until(func() -> bool: return leech.is_blowing(), 1.0)
	await _until(func() -> bool: return not leech.is_blowing(), 2.0)
	await _frames(20)
	assert_true(runner.has_cooldown_left() and _flat(leech.global_position, from) > 2.0, "a Mana Leech leaps at the commander and drains its skills")
	runner.reset()
	await _clean()
	# The chop leaves the weapon alone, and its arm is stuck for a moment.
	_run.grant_weapon(FROST)
	_run.equipped_weapon = FROST
	var full := _run.get_durability(FROST)
	var breaker := await _ready_to_blow(&"blade_breaker", 2.4)
	breaker.set_physics_process(false)
	breaker.start_blow(_commander)
	breaker._land_blow()
	assert_true(_run.get_durability(FROST) == full, "a Blade Breaker's chop costs the weapon nothing")
	var stood := breaker.global_position
	breaker.set_physics_process(true)
	await _frames(12)
	assert_true(_flat(breaker.global_position, stood) < 0.05 and breaker._recover_left > 0.0, "after its blow a demon stands a moment")
	_run.equipped_weapon = RunState.BASE_WEAPON
	await _clean()
	# On the barrier, and never on a tower's own numbers.
	EventBus.state_changed.emit(&"COMBAT", &"PREP")
	await _put_commander(_at(30.0, -94.0))
	var barrier := get_tree().get_first_node_in_group(&"fortress") as Fortress
	var giant := _spawn(&"pile_giant", _at(8.0, 79.0), 3)
	giant.set_target(barrier)
	giant._blow_rest_left = 0.0
	var wall := barrier.health.hp
	var struck := await _until(func() -> bool: return giant.is_blowing(), 6.0)
	await _until(func() -> bool: return not giant.is_blowing(), 3.0)
	assert_true(struck and barrier.health.hp < wall, "at the barrier the blow lands on the barrier")
	EventBus.state_changed.emit(&"PREP", &"COMBAT")
	await _clean()


func test_barrage_and_volley() -> void:
	await _put_commander(_at(12.0, -56.0))
	var tower := _build_tower(_at(33.0, 95.0))
	var caller := _spawn_still(&"meteor_caller", _at(42.0, 95.0)) as MeteorCaller
	caller.set_target(tower)
	var counts: Array[int] = []
	for i in caller.demon().barrage_every:
		var before := _level.find_children("*", "DemonMeteor", true, false).size()
		caller._execute_attack_action()
		counts.append(_level.find_children("*", "DemonMeteor", true, false).size() - before)
	assert_true(counts == [1, 1, caller.demon().barrage_count], "every third cast of a Meteor Caller is a barrage")
	await _until(func() -> bool: return _level.find_children("*", "DemonMeteor", true, false).is_empty(), 4.0)
	await _clean()
	_build_tower(_at(31.0, -49.0))
	var stalker := _spawn(&"pillar_stalker", _at(42.0, -88.0), 1) as PillarStalker
	await _until(func() -> bool: return stalker.perch_state == PillarStalker.Perch.UP, 25.0)
	stalker._shots = stalker.demon().volley_every - 1
	stalker._shot_clock = 100.0
	var thorns := 0
	for i in 60:
		var clock := stalker._volley_left
		await get_tree().physics_frame
		thorns += maxi(0, clock - stalker._volley_left)
	assert_true(thorns == stalker.demon().volley_count, "every third shot from a pillar is a volley (%d thorns)" % thorns)
	await _clean()


func test_marks_on_one_spot() -> void:
	var fx := TelegraphFxManager.new()
	add_child(fx)
	await _put_commander(_at(29.0, 79.0))
	var pile := _spawn_still(&"corpse_pile", _at(34.0, 79.0))
	var warden := _spawn_still(&"portal_warden", _at(34.0, 87.0))
	pile.start_blow(_commander)
	warden.start_blow(_commander)
	assert_true(pile._blow_area.origin.is_equal_approx(warden._blow_area.origin) and fx.get_active_count() == 2, "two demons mark the spot the commander stands on")
	pile.cancel_blow()
	assert_true(fx.get_active_count() == 1 and warden.is_blowing(), "the one cut short takes only its own mark away")
	warden.cancel_blow()
	assert_true(fx.get_active_count() == 0, "and the other one its own")
	var place := _at(33.0, 121.0)
	var tower := _build_tower(place)
	await _frames(3)
	var meteors: Array[DemonMeteor] = []
	for i in 2:
		var meteor := MeteorCaller.METEOR.instantiate() as DemonMeteor
		_level.add_child(meteor)
		meteor.fall(tower.global_position + Vector3.UP * 3.0, 2.2, 5.0, DemonStrike.new(warden, 14))
		meteors.append(meteor)
	assert_true(meteors[0].global_position.y > 0.3 and fx.get_active_count() == 4, "a meteor over a pedestal marks its top and the ground")
	meteors[0].call_off()
	assert_true(fx.get_active_count() == 2, "called off it takes both marks along and leaves those of the next one")
	meteors[1].call_off()
	assert_true(fx.get_active_count() == 0, "no mark stays behind")
	fx.queue_free()
	await _clean()


func test_pedestal_sweep() -> void:
	var place := _at(33.0, 121.0)
	var tower := _build_tower(place)
	await _put_commander(place + Vector3(-3.0, 0.0, 0.0))
	var unit := _spawn_still(&"blade_breaker", place + Vector3(-5.0, 0.0, 0.0))
	unit.set_target(_commander)
	unit.rotation.y = atan2(1.0, 0.0)
	var hp := tower.health.hp
	unit._execute_melee_strike()
	assert_true(tower.health.hp == hp, "a swing that ends short of a pedestal leaves its tower alone")
	unit.global_position = place + Vector3(-3.2, 0.0, 0.0)
	_commander.global_position = place + Vector3(-2.2, 0.0, 0.0)
	unit._execute_melee_strike()
	assert_true(tower.health.hp < hp, "one meant for the commander that passes over it hurts the tower")
	unit.set_target(null)
	assert_true(not unit._is_target_valid(tower), "a melee demon never picks a tower itself")
	await _clean()


func test_cast_in_the_dark() -> void:
	await _put_commander(_at(12.0, -56.0))
	var unit := _spawn(&"portal_warden", _at(35.0, 82.0), 3)
	unit.start_cast()
	await _frames(4)
	var bar := unit._cast_bar
	assert_true(unit.in_dark and bar.layers != 0, "a channel bar shows in the dark")
	var furnace := _spawn_still(&"living_furnace", _at(35.0, 79.0))
	await _frames(4)
	assert_true(furnace.in_dark and (furnace.get_node(^"AuraRing") as MeshInstance3D).layers != 0, "and so does a furnace's ring")
	await _clean()
