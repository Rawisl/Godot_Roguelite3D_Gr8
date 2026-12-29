extends DemonBossTest
## What single moves of the Chained Dragon add to a plain blow: the burning strip, the haul and the bite, the cage, the
## lash behind the rush, the dive that stays in the field, the chained demons, the free roar, and how hard its blows are felt.

const HOME_DEG := 79.0
const DEMONS := preload("res://levels/dark_point/dark_point_game.gd").DEMONS

var marks := 0


## Every cue moves the camera here, not only those of one or two moves: how each is felt is under test.
var _whole_feel := load("res://data/bosses/demon/chained_dragon_feel.tres") as BossFeel


func run() -> void:
	_whole_feel.shaking.clear()
	EventBus.telegraph_started.connect(func(_k: StringName, _p: Vector3, _r: float, _t: float) -> void: marks += 1)
	EventBus.melee_telegraph_started.connect(
			func(_k: StringName, _o: Vector3, _w: Vector3, _r: float, _a: float, _b: float, _t: float) -> void: marks += 1)
	await test_sweep()
	await test_breath()
	await test_hook()
	await test_cage()
	await test_rush()
	await test_dive()
	await test_bonds()
	await test_roar()
	await test_feel()


## The dragon in place in a stage, its chains broken as they are by then, with the commander so many metres further
## along the crossway. It makes no move of its own.
func _meet(metres: float, stage: int = 1) -> ChainedDragon:
	await put_commander(at(30.0, HOME_DEG + rad_to_deg(metres / 30.0)))
	commander.status.clear()
	var boss := spawn_boss(&"chained_dragon", at(30.0, HOME_DEG)) as ChainedDragon
	boss.stage = stage
	boss.legs_free = stage >= 2
	boss.wings_free = stage >= 3
	boss._mode_left = 100000.0
	# Its model stands still in the headless run: the way it looks is what the moves are aimed by.
	boss.face(commander.global_position)
	return boss


func wait(seconds: float) -> void:
	await until(func() -> bool: return false, seconds)


## Two rounds, the second marked as the first strikes and as long after it as the move says.
func test_sweep() -> void:
	var boss := await _meet(4.0)
	var m := boss.boss().find_move(&"chain_sweep")
	var seen := {"at": [], "hp": commander.health.hp}
	marks = 0
	boss.start_move(m, commander)
	var home := commander.global_position
	await until(func() -> bool:
		if commander.health.hp < seen.hp:
			seen.at.append(boss.move_time)
			commander.global_position = home
		seen.hp = commander.health.hp
		return boss.move == null, 6.0)
	assert_true(marks == 2 and seen.at.size() == 2, "the chains go round twice, each round marked (%d marks, %d hits)" % [marks, seen.at.size()])
	assert_true(seen.at.size() == 2 and absf(seen.at[1] - seen.at[0] - m.gap) < 0.1 and is_equal_approx(m.gap, 0.8), "with a rest between them")
	await clean()


func test_breath() -> void:
	var boss := await _meet(6.0)
	await play(boss, &"binding_breath")
	var pools := left("DemonPool")
	assert_true(pools.size() == 1 and (pools[0] as DemonPool)._area.shape == DemonArea.Shape.LINE, "the breath leaves a burning strip")
	assert_true(commander.status.strength(StatusComponent.SLOW) > 0.0, "and binds the feet of who it burns")
	await clean()


func test_hook() -> void:
	var boss := await _meet(8.0)
	var m := boss.boss().find_move(&"chain_hook")
	var hp: int = commander.health.hp
	boss.start_move(m, commander)
	await until(func() -> bool: return commander.health.hp < hp, 3.0)
	marks = 0
	hp = commander.health.hp
	await until(func() -> bool: return boss.move_time > m.windup + DemonBoss.PULL_TIME + 0.1, 3.0)
	var gap := flat(commander.global_position, boss.global_position)
	assert_true(gap < ChainedDragon.JAW_ROOM + 1.0 and gap > ChainedDragon.JAW_ROOM - 1.0, "the hook hauls the commander to its jaws (%.1f m)" % gap)
	assert_true(marks == 1 and commander.health.hp == hp, "the bite is marked before it comes")
	await until(func() -> bool: return boss.move == null, 5.0)
	assert_true(commander.health.hp < hp, "then it bites")
	await clean()
	boss = await _meet(8.0)
	boss.start_move(m, commander)
	await frames(5)
	commander.global_position = at(26.0, HOME_DEG)
	marks = 0
	await until(func() -> bool: return boss.move == null, 5.0)
	assert_true(marks == 0, "a hook that misses brings no bite")
	await clean()


## A cage shut round the commander.
func _caged() -> ChainedDragon:
	var boss := await _meet(7.0)
	boss.start_move_id(&"chain_stakes", commander)
	await until(func() -> bool: return boss.cage() != null and boss.cage().stakes().size() == 6, 4.0)
	return boss


func test_cage() -> void:
	var boss := await _caged()
	var cage := boss.cage()
	assert_true(cage != null and cage.stakes().size() == 6, "six stakes shut round the commander")
	var spot := cage.global_position
	assert_true(not boss._may_use(boss.boss().find_move(&"chain_sweep"), 4.0), "what cannot be stepped out of in there waits")
	var hp: int = commander.health.hp
	await wait(1.0)
	assert_true(commander.health.hp == hp and is_instance_valid(cage), "who stays inside is left alone")
	commander.global_position = spot + Vector3.FORWARD.rotated(Vector3.UP, TAU / 12.0) * 4.2
	await wait(0.7)
	assert_true(commander.health.hp < hp and flat(commander.global_position, spot) < 3.3, "who pushes through is hit and dragged back")
	await until(func() -> bool: return boss.cage() == null, 6.0)
	await frames(3)
	assert_true(boss.cage() == null and left("DemonProp").filter(func(p: DemonProp) -> bool: return not p.is_dead).is_empty(), "it opens by itself")
	await clean()

	boss = await _caged()
	cage = boss.cage()
	var stake := cage.stakes()[0]
	stake.take_damage(sword_hit(5000))
	assert_true(not stake.is_dead, "one blow does not break a stake")
	stake.take_damage(sword_hit(1))
	assert_true(stake.is_dead and cage.stakes().size() == 5, "two do")
	hp = commander.health.hp
	commander.global_position = cage.global_position + Vector3.FORWARD.rotated(Vector3.UP, 0.3) * 4.0
	await frames(4)
	assert_true(boss.cage() == null and commander.health.hp == hp, "the way beside a broken stake is open")
	await clean()

	boss = await _caged()
	commander.global_position = boss.cage().global_position + Vector3.RIGHT * 7.0
	await frames(4)
	assert_true(boss.cage() == null, "it lets go of who got away")
	await clean()


func test_rush() -> void:
	var boss := await _meet(6.0, 2)
	var from := boss.global_position
	var m := boss.boss().find_move(&"rush")
	var hp: int = commander.health.hp
	boss.start_move(m, commander)
	var way := boss._facing()
	await until(func() -> bool: return boss.move_time > m.windup * 0.5, 3.0)
	# A step to the side: clear of the body, not of the chains.
	commander.global_position = from + way * 6.0 + way.cross(Vector3.UP) * 2.8 + Vector3.UP * 0.05
	marks = 0
	await until(func() -> bool: return boss.move_time > m.windup + m.duration + 0.05, 3.0)
	assert_true(flat(boss.global_position, from) > 8.0 and commander.health.hp == hp, "it dashes past who stepped aside")
	await until(func() -> bool: return boss.move == null, 5.0)
	assert_true(marks == 1 and commander.health.hp < hp, "then its chains lash the way behind it, marked first")
	await clean()
	await put_commander(at(12.0, HOME_DEG))
	boss = spawn_boss(&"chained_dragon", at(20.0, HOME_DEG)) as ChainedDragon
	boss.stage = 2
	boss.legs_free = true
	await play(boss, &"rush")
	assert_true(flat(boss.global_position, Vector3.ZERO) > 7.5, "a rush at someone by the barrier stops before it")
	await clean()


func test_dive() -> void:
	await put_commander(at(28.0, HOME_DEG + 180.0))
	var boss := spawn_boss(&"chained_dragon", at(12.0, HOME_DEG)) as ChainedDragon
	boss.stage = 3
	boss.legs_free = true
	boss.wings_free = true
	boss._mode_left = 1000.0
	var nearest := [INF]
	boss.start_move_id(&"dive", commander)
	await until(func() -> bool:
		nearest[0] = minf(nearest[0], flat(boss.global_position, Vector3.ZERO))
		return boss.move == null, 5.0)
	assert_true(nearest[0] > 7.5, "no dive crosses the barrier (%.1f m)" % nearest[0])
	await clean()


func _demon(id: StringName, point: Vector3) -> Enemy:
	var unit := (DEMONS[id] as PackedScene).instantiate() as Enemy
	unit.position = point
	level.add_child(unit)
	unit.apply_wave_scale(1.0, 1.0, 1.0, 5)
	unit.spawn_grace = false
	unit.is_in_spawn_zone = false
	unit.health.max_hp = 10000
	unit.health.hp = 10000
	unit.change_state(Enums.EnemyState.ADVANCE)
	Enemy.invalidate_node_cache()
	return unit


func _bleed(unit: Enemy) -> int:
	var hp := unit.health.hp
	unit.take_damage(DamageInfo.new(100, Enums.DamageType.PHYSICAL, null))
	return hp - unit.health.hp


func test_bonds() -> void:
	var boss := await _meet(7.0)
	boss._target = commander
	boss._forge_tether()
	boss.tether().plant()
	var m := boss.boss().find_move(&"demon_chains")
	assert_true(not boss._may_use(m, 7.0), "with no demon near there is none to chain")
	var kin: Array[Enemy] = []
	for i in 4:
		kin.append(_demon(&"life_trader", at(33.0, HOME_DEG - 6.0 + i * 3.0)))
	await frames(2)
	assert_true(boss._may_use(m, 7.0) and boss.kin_near(m).size() == 3, "three of the demons near it")
	var plain := _bleed(kin[0])
	boss.start_move(m, commander)
	await until(func() -> bool: return boss.move_time > 0.3, 2.0)
	assert_true(left("DragonLinks").size() == 5 and boss.bonds() == null, "the chains crawl out first")
	await until(func() -> bool: return boss.bonds() != null, 3.0)
	await frames(3)
	var held := boss.bonds().held()
	assert_true(held.size() == 3, "then hold three")
	var bled := _bleed(held[0])
	assert_true(bled == roundi(plain * 0.6), "a chained demon loses four tenths less (%d of %d)" % [bled, plain])
	held[0].stun_immunity_timer = 0.0
	held[0].apply_stun(0.5)
	await frames(3)
	assert_true(boss.bonds().held().size() == 2 and _bleed(held[0]) == plain, "a stun shakes the chain off")
	held[1].global_position = at(30.0, HOME_DEG + 60.0)
	await frames(3)
	assert_true(boss.bonds().held().size() == 1 and _bleed(held[1]) == plain, "and so does the distance")
	held[2].apply_wound(0.5, 1.0)
	assert_true(_bleed(held[2]) == roundi(plain * 1.5), "a wound of a tower gets through it")
	await wait(1.3)
	boss._rest = 100000.0
	assert_true(_bleed(held[2]) == roundi(plain * 0.6), "until it closes")
	boss.kill_as_commander()
	await frames(3)
	assert_true(_bleed(held[2]) == plain and left("DragonBonds").is_empty(), "dead, the dragon spares nobody")
	await clean()


func test_roar() -> void:
	var boss := await _meet(4.0, 3)
	var m := boss.boss().find_move(&"free_roar")
	var seen := {"first": 0.0, "last": 0.0, "end": 0.0, "hits": 0, "hp": commander.health.hp}
	marks = 0
	boss.start_move(m, commander)
	await until(func() -> bool:
		if commander.health.hp < seen.hp:
			seen.hits += 1
			seen.last = boss.move_time
		seen.hp = commander.health.hp
		if boss.move != null:
			seen.end = boss.move_time
		return boss.move == null, 20.0)
	assert_true(marks == m.hits and seen.hits >= 4, "blow after blow, each one marked (%d marks, %d hits)" % [marks, seen.hits])
	assert_true(seen.end - seen.last > 3.0, "then it stands open for a while (%.1f s)" % (seen.end - seen.last))
	await clean()


## Plays a move from a stage, the commander so many metres off, and tells what was felt of it: each shake with its game
## second into the move, and how often the game held still. At the speed of the game: both are kept in real time.
func _felt(id: StringName, metres: float, stage: int, dodges: bool) -> Dictionary:
	var boss := await _meet(metres, stage)
	# Real time passes first, so that nothing is left of the shakes and stops before.
	await get_tree().create_timer(1.0, true, false, true).timeout
	var felt := {"shakes": [], "stops": 0, "source": &""}
	var listen := func(strength: float, source: StringName) -> void:
		felt.shakes.append([boss.move_time, strength])
		felt.source = source
	EventBus.screen_shake_requested.connect(listen)
	boss.start_move_id(id, commander)
	var held := false
	while boss.move != null:
		# Dodging it stands where the blow lands and is not hit.
		commander.is_dodging = dodges
		commander.health.hp = commander.health.max_hp
		if TimeManager.is_hit_stopped() and not held:
			felt.stops += 1
		held = TimeManager.is_hit_stopped()
		# Hardly a physics frame falls into a stop.
		await get_tree().process_frame
	EventBus.screen_shake_requested.disconnect(listen)
	commander.is_dodging = false
	await clean()
	return felt


func _hardest(felt: Dictionary) -> float:
	return felt.shakes.reduce(func(most: float, one: Array) -> float: return maxf(most, one[1]), 0.0)


## A blow that hits holds the game a moment and shakes harder than one that only meets the ground; the great ones are felt
## either way, after smaller beats before them. Shakes close together do not add up, and "Reduce flashing" calms it all.
func test_feel() -> void:
	var hit := await _felt(&"chain_sweep", 4.0, 1, false)
	var miss := await _felt(&"chain_sweep", 4.0, 1, true)
	assert_true(hit.stops == 2 and miss.stops == 0, "each round of the sweep that hits holds the game, a dodged one does not (%d, %d)" % [hit.stops, miss.stops])
	assert_true(hit.source == BossFeelPlayer.HEAVY and miss.shakes.size() == 2 and _hardest(hit) > _hardest(miss) + 0.05, "and shakes harder (%.2f, %.2f)" % [_hardest(hit), _hardest(miss)])
	assert_true(miss.shakes.size() == 2 and miss.shakes[1][1] > miss.shakes[0][1], "the second round comes harder than the first")
	var dive := await _felt(&"dive", 8.0, 3, true)
	assert_true(dive.stops == 1 and dive.shakes[0][1] < _hardest(dive), "a dive holds the game even dodged, after the lighter beat of its leap")
	var leg := await _felt(&"break_leg_chain", 5.0, 1, true)
	assert_true(leg.stops == 1 and leg.shakes.size() >= 3 and leg.shakes[0][1] < 0.3 and _hardest(leg) > 0.5, "the anchor gives twice before the chain breaks")
	var boss := await _meet(5.0)
	await get_tree().create_timer(1.0, true, false, true).timeout
	var sent := [0.0]
	var listen := func(strength: float, _source: StringName) -> void: sent[0] += strength
	EventBus.screen_shake_requested.connect(listen)
	for i in 4:
		boss.feel(&"dive")
	assert_true(is_equal_approx(sent[0], boss.own().feel.find_cue(&"dive").strength(false)), "four at once shake no harder than one (%.2f)" % sent[0])
	await get_tree().create_timer(1.0, true, false, true).timeout
	GameState._settings[&"reduce_flash"] = true
	sent[0] = 0.0
	boss.feel(&"dive", true)
	assert_true(not TimeManager.is_hit_stopped() and is_equal_approx(sent[0], boss.own().feel.find_cue(&"dive").strength(true) * boss.own().feel.reduced_share), "reduced flashing: no stop, half the shake")
	GameState._settings.erase(&"reduce_flash")
	EventBus.screen_shake_requested.disconnect(listen)
	await clean()
