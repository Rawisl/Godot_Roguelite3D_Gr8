extends DemonBossTest
## The fight of the Black Dragon on the real level; its moves one by one are in test_black_dragon_runner:
## - what single moves add: a push, a stun, a smear, burning ground, a landing, a flight round the commander
## - on foot at first, then in the air and down again; wider, longer fire at the end; longer fire for each notch
## - left to think for itself it stays on the floor, out of the barrier, and mixes its moves
## - its model stands on its own without a boss, for whoever shows it as a ghost

const HOME_DEG := 79.0

var blinded := 0.0


func run() -> void:
	# Its hit stops would write over the pace of until(); test_black_dragon_feel_runner is about them.
	TimeManager._stop_ready_at = INF
	# Its own waves would come in the middle of a long run.
	waves.process_mode = Node.PROCESS_MODE_DISABLED
	EventBus.commander_blinded.connect(func(seconds: float) -> void: blinded = seconds)
	await test_effects()
	await test_landing()
	await test_flights()
	await test_stages()
	await test_barrier()
	await test_choices()
	await test_alone()
	await test_ghost()


func _spot() -> Vector3:
	return at(30.0, HOME_DEG)


## The dragon in place, with the commander so many metres further along the crossway.
func _meet(metres: float, notches: int = 0) -> BlackDragon:
	await put_commander(at(30.0, HOME_DEG + rad_to_deg(metres / 30.0)))
	commander.status.clear()
	return spawn_boss(&"black_dragon", _spot(), true, notches) as BlackDragon


func wait(seconds: float) -> void:
	await until(func() -> bool: return false, seconds)


func test_effects() -> void:
	var boss := await _meet(3.0)
	var before := flat(commander.global_position, boss.global_position)
	await play(boss, &"tail")
	assert_true(flat(commander.global_position, boss.global_position) > before + 2.0, "the tail throws the commander back")
	assert_true(boss._facing().dot(boss._way_to(commander)) < -0.7, "the dragon had turned its back for it")
	await clean()
	boss = await _meet(3.0)
	before = flat(commander.global_position, boss.global_position)
	await play(boss, &"wing_beat")
	assert_true(flat(commander.global_position, boss.global_position) > before + 3.0, "the wings blow it away")
	await clean()
	boss = await _meet(3.0)
	boss.start_move_id(&"bite", commander)
	await until(func() -> bool: return commander.status.strength(StatusComponent.STUN) > 0.0, 3.0)
	assert_true(commander.status.strength(StatusComponent.STUN) > 0.0, "the bite stuns")
	await clean()
	boss = await _meet(5.0)
	blinded = 0.0
	await play(boss, &"dark_roar")
	assert_true(blinded >= 2.0, "the roar blinds for a few seconds")
	blinded = 0.0
	commander.global_position = at(30.0, HOME_DEG + 60.0)
	await play(boss, &"dark_roar")
	assert_true(blinded == 0.0, "only within its circle")
	await clean()
	boss = await _meet(9.0)
	boss.start_move_id(&"black_breath", commander)
	await until(func() -> bool:
		commander.global_position = at(30.0 + sin(boss.move_time * 1.5) * 5.0, HOME_DEG + rad_to_deg(9.0 / 30.0))
		return boss.move_time > 3.5, 5.0)
	assert_true(left("DragonTrail").size() >= 1 and not left("DemonPool").is_empty(), "the breath leaves a burning trail as it swings")
	await clean()
	boss = await _meet(4.0)
	var way := boss._way_to(commander)
	await play(boss, &"fire_sweep")
	var fan := left("DemonPool").map(func(pool: DemonPool) -> float: return rad_to_deg(pool._area.way.signed_angle_to(way, Vector3.UP)))
	assert_true(fan.size() == 9 and fan.max() > 60.0 and fan.min() < -60.0, "the sweep leaves a wide fan of fire")
	await clean()


func test_landing() -> void:
	var boss := await _meet(8.0)
	boss.take_off()
	assert_true(boss.airborne and boss.lift > 1.0 and boss.global_position.y < 0.5, "in the air its body stays where the sword reaches")
	var goal := commander.global_position
	commander.is_dodging = false
	await play(boss, &"landing")
	assert_true(not boss.airborne and boss.lift == 0.0 and flat(boss.global_position, goal) < 1.5, "it comes down on the circle")
	await clean()
	# The barrier lies between the two.
	await put_commander(at(28.0, HOME_DEG + 180.0))
	boss = spawn_boss(&"black_dragon", at(12.0, HOME_DEG)) as BlackDragon
	var spot := boss.landing_spot(commander, 40.0)
	assert_true(flat(spot, Vector3.ZERO) > 7.5 and flat(spot, boss.global_position) < 6.0, "it never lands past the barrier")
	await clean()


func test_flights() -> void:
	for id: StringName in [&"fire_rain", &"chase_fire"]:
		var boss := await _meet(6.0)
		boss.take_off()
		var m := boss.boss().find_move(id)
		var from := boss.global_position
		var seen := {"far": 0.0, "gap": 0.0, "off": 0.0, "last": from, "fast": 0.0}
		boss.start_move(m, commander)
		await until(func() -> bool:
			seen.far = maxf(seen.far, flat(boss.global_position, from))
			seen.gap = maxf(seen.gap, flat(boss.global_position, commander.global_position))
			seen.off = maxf(seen.off, flat(boss.global_position, boss.floor_spot(boss.global_position)))
			seen.fast = maxf(seen.fast, flat(boss.global_position, seen.last) / get_physics_process_delta_time())
			seen.last = boss.global_position
			return boss.move == null, 15.0)
		assert_true(seen.far > 4.0 and seen.gap < 12.0, "%s: flies round the commander" % id)
		assert_true(seen.off < 0.5, "%s: over ground the commander can walk on" % id)
		assert_true(boss.airborne and is_equal_approx(boss.lift, boss.dragon().hover_lift), "%s: and hovers on after it" % id)
		if id == &"chase_fire":
			assert_true(seen.fast < 6.0, "the chase is slower than the commander (%.1f m/s)" % seen.fast)
		await clean()
	# A chase at someone on the far side goes round the barrier.
	await put_commander(at(14.0, HOME_DEG + 180.0))
	var boss := spawn_boss(&"black_dragon", at(13.0, HOME_DEG)) as BlackDragon
	var nearest := [INF]
	boss.start_move_id(&"chase_fire", commander)
	await until(func() -> bool:
		nearest[0] = minf(nearest[0], flat(boss.global_position, Vector3.ZERO))
		return boss.move == null, 15.0)
	assert_true(nearest[0] > 7.5, "no flight crosses the barrier (%.1f m)" % nearest[0])
	var clear := left("DemonPool").all(func(pool: DemonPool) -> bool: return flat(pool._area.origin, Vector3.ZERO) - pool._area.reach > 6.5)
	assert_true(clear, "and no fire burns in it")
	await clean()


## Game seconds the fire of its circle lies for, and how wide it is.
func _breath_of(share: float, notches: int) -> Vector2:
	var boss := await _meet(5.0, notches)
	set_hp_share(boss, share)
	await frames(2)
	boss._mode_left = 1000.0
	boss.start_move_id(&"fire_nova", commander)
	await until(func() -> bool: return not left("DemonPool").is_empty(), 4.0)
	var pool := left("DemonPool")[0] as DemonPool
	var out := Vector2(pool._left, pool._area.reach)
	await clean()
	return out


func test_stages() -> void:
	var boss := await _meet(6.0)
	await wait(2.0)
	assert_true(boss.stage == 1 and not boss.airborne, "it fights on foot at first")
	set_hp_share(boss, 0.55)
	await until(func() -> bool: return boss.airborne, 5.0)
	assert_true(boss.stage == 2 and boss.airborne and boss.lift > 1.0, "in the second stage it takes to the air")
	assert_true(not boss._may_use(boss.boss().find_move(&"claw"), 3.0) and boss._may_use(boss.boss().find_move(&"fire_rain"), 3.0),
			"with the moves of the air")
	boss._mode_left = 0.0
	boss._target = commander
	assert_true(boss._choose(20.0).id == &"landing", "when its time is up it lands")
	boss._rest = 0.0
	await until(func() -> bool: return not boss.airborne and boss.move == null, 6.0)
	boss._rest = 100000.0
	assert_true(not boss.airborne and boss.lift == 0.0 and not boss._may_use(boss.boss().find_move(&"fire_rain"), 3.0), "then it walks")
	await until(func() -> bool: return boss.airborne, 12.0)
	assert_true(boss.airborne, "and rises again")
	await clean()
	var plain: Vector2 = await _breath_of(1.0, 0)
	var last: Vector2 = await _breath_of(0.2, 0)
	assert_true(last.x > plain.x * 1.3 and last.y > plain.y * 1.2, "in the last stage its fire is wider and lies longer")
	var two: Vector2 = await _breath_of(1.0, 2)
	var five: Vector2 = await _breath_of(1.0, 5)
	var nine: Vector2 = await _breath_of(1.0, 9)
	assert_true(two.x > plain.x * 1.2 and five.x > two.x * 1.2 and is_equal_approx(two.y, plain.y), "each notch makes it lie longer")
	assert_true(absf(nine.x - five.x) < 0.1, "up to a limit")


func test_barrier() -> void:
	await put_commander(at(30.0, -94.0))
	commander.health.hp = 0
	var boss := spawn_boss(&"black_dragon", at(9.8, HOME_DEG)) as BlackDragon
	var hp := barrier.health.hp
	await play(boss, &"black_breath", barrier)
	assert_true(barrier.health.hp < hp, "without a commander its breath reaches the barrier")
	hp = barrier.health.hp
	await wait(1.5)
	assert_true(barrier.health.hp == hp, "and the fire it leaves does not burn under it")
	await clean()


func test_choices() -> void:
	var boss := await _meet(3.0)
	boss._target = commander
	var known := boss.boss().moves.map(func(m: DemonBossMove) -> StringName: return m.id)
	assert_true(known.size() == 12, "twelve moves")
	var open := known.filter(func(id: StringName) -> bool: return boss._may_use(boss.boss().find_move(id), 3.0))
	assert_true(open.size() == 7 and not open.has(&"landing"), "seven of them on foot in the first stage")
	assert_true(boss._may_use(boss.boss().find_move(&"black_breath"), 9.0) and not boss._may_use(boss.boss().find_move(&"claw"), 9.0), "each at its range")
	await clean()


## About 40 game seconds of its own mind, 14 in each stage.
func test_alone() -> void:
	await put_commander(at(30.0, HOME_DEG))
	var boss := spawn_boss(&"black_dragon", at(38.0, HOME_DEG), false) as BlackDragon
	var used := {}
	var seen := {"near": INF, "off": 0.0, "up": 0, "down": 0, "was": false, "moves": 0}
	boss.move_started.connect(func(id: StringName) -> void:
		used[id] = true
		seen.moves += 1)
	for share: float in [1.0, 0.5, 0.25]:
		set_hp_share(boss, share)
		await until(func() -> bool:
			seen.near = minf(seen.near, flat(boss.global_position, Vector3.ZERO))
			seen.off = maxf(seen.off, flat(boss.global_position, boss.floor_spot(boss.global_position)))
			if boss.airborne != seen.was:
				seen["up" if boss.airborne else "down"] += 1
				seen.was = boss.airborne
			return false, 14.0)
	print("alone: %s, moves %s" % [seen, used.keys()])
	assert_true(seen.moves >= 6 and used.size() >= 5, "it fights with many moves")
	assert_true(seen.up >= 1 and seen.down >= 1, "it rises and lands")
	assert_true(seen.near > 7.5 and seen.off < 1.0, "it never leaves the floor or enters the barrier")
	await clean()


func test_ghost() -> void:
	var ghost := (load("res://entities/enemy/demon/boss/models/black_dragon_model.tscn") as PackedScene).instantiate() as BlackDragonModel
	level.add_child(ghost)
	await frames(20)
	assert_true(ghost != null and ghost.position.y == 0.0 and ghost.wings_open() > 0.6, "its model stands alone, wings open")
	ghost.queue_free()
