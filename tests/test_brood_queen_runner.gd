extends DemonBossTest
## The Brood Queen on the real level:
## - every move of hers marks its ground or shows a sign first, does its work, and misses who leaves
## - eggs: broken in time, hatched, faster from half HP, held back while the field is full; the clutch at the end
## - whelps: called, covered, fed, led in flight, avenged; the Dark Seals bring more of them
## - cut short or dead she leaves nothing of her own; left to think she fights with all of it

const HERO := 31.0
const LANE := 79.0

var queen: BroodQueen
## Marks laid and cleared since the last look.
var marks := 0
var cleared := 0


## Every cue moves the camera here, not only those of one or two moves: how each is felt is under test.
var _whole_feel := load("res://data/bosses/demon/brood_queen_feel.tres") as BossFeel


func run() -> void:
	_whole_feel.shaking.clear()
	EventBus.telegraph_started.connect(func(kind: StringName, _p: Vector3, _r: float, _t: float) -> void: marks += int(DemonArea.is_mark(kind)))
	EventBus.melee_telegraph_started.connect(func(kind: StringName, _o: Vector3, _f: Vector3, _r: float, _a: float, _w: float, _t: float) -> void:
		marks += int(DemonArea.is_mark(kind)))
	EventBus.telegraph_cancelled.connect(func(kind: StringName, _p: Vector3) -> void: cleared += int(DemonArea.is_mark(kind)))
	await test_plain_blows()
	await test_eggs()
	await test_clutch()
	await test_call()
	await test_shelter()
	await test_nest_fire()
	await test_vengeance()
	await test_feeding()
	await test_flight()
	await test_body()
	await test_feel()
	await test_cuts()
	await test_death()
	await test_thinking()


func _start(gap: float, notches: int = 0) -> void:
	await put_commander(at(HERO, LANE))
	queen = spawn_boss(&"brood_queen", at(HERO + gap, LANE), true, notches) as BroodQueen
	await frames(3)
	marks = 0
	cleared = 0


func _whelp(point: Vector3) -> DragonWhelp:
	var whelp := queen.raise(BroodQueen.WHELP, point) as DragonWhelp
	queen._adopt(whelp)
	return whelp


## Runs the move to the given game second.
func _run_to(seconds: float) -> void:
	await until(func() -> bool: return queen.move == null or queen.move_time >= seconds, 20.0)


func _hearth() -> BroodHearth:
	return queen.find_child("Wrath", true, false) as BroodHearth


func _over() -> bool:
	return await until(func() -> bool: return queen.move == null, 25.0)


func test_plain_blows() -> void:
	for id: StringName in [&"claw", &"tail_lash", &"mother_breath"]:
		await _start(3.5)
		var m := queen.boss().find_move(id)
		var hp: int = commander.health.hp
		queen.start_move(m, commander)
		await _run_to(m.windup * 0.7)
		assert_true(marks == 1 and commander.health.hp == hp and queen.pose_wind > 0.4, "%s marks its ground first" % id)
		await _over()
		assert_true(commander.health.hp < hp, "%s hits who stays" % id)
		assert_true((left("DemonPool").size() == 1) == (id == &"mother_breath"), "%s: only the breath leaves fire" % id)
		if id == &"mother_breath":
			assert_true((left("DemonPool")[0] as DemonPool)._area.shape == DemonArea.Shape.CONE, "in a cone, as she breathed")
		for pool in left("DemonPool"):
			pool.free()
		hp = commander.health.hp
		queen.start_move(m, commander)
		commander.global_position = queen.global_position - queen._facing() * 6.0
		await _run_to(m.windup + 0.1)
		assert_true(commander.health.hp == hp, "%s misses who got behind her" % id)
		await clean()


func test_eggs() -> void:
	await _start(6.0)
	queen.start_move_id(&"lay_eggs", commander)
	await frames(2)
	assert_true(marks == 3 and queen.eggs().is_empty(), "three places are marked before eggs come down")
	await _over()
	var eggs := queen.eggs()
	assert_true(eggs.size() == 3, "three eggs lie there")
	assert_true(eggs.all(func(egg: DragonEgg) -> bool:
		var from_hero := flat(egg.global_position, commander.global_position)
		return from_hero > 3.0 and from_hero < 12.0 and flat(egg.global_position, Vector3.ZERO) > 7.5), "round the commander, not on it and not in the barrier")
	eggs[0].take_damage(sword_hit(5000))
	await frames(3)
	assert_true(queen.eggs().size() == 2, "one can be broken")
	await until(func() -> bool: return queen.eggs().is_empty(), 14.0)
	assert_true(queen.whelps().size() == 2, "the two left alone hatch")
	await clean()

	await _start(6.0)
	queen.start_move_id(&"lay_eggs", commander)
	await _over()
	var life := queen.eggs()[0].life
	assert_true(queen.eggs()[0].haste == 1.0, "an egg takes its whole time at first")
	set_hp_share(queen, 0.45)
	await frames(3)
	var egg := queen.eggs()[0]
	var age := egg.age
	await until(func() -> bool: return egg.age > age + 1.9, 1.05)
	assert_true(queen.stage == 2 and egg.age > age + 1.8 and egg.life == life, "below half HP it ages twice as fast")
	queen._lay_egg(at(HERO, LANE + 20.0))
	assert_true(queen.eggs().back().haste == 2.0, "and so do those laid from then on")
	await clean()

	await _start(6.0)
	for i in 8:
		_whelp(at(45.0, LANE + i))
	queen._lay_egg(at(HERO, LANE + 15.0))
	assert_true(queen.egg_room() < 0 and not queen._may_use(queen.boss().find_move(&"lay_eggs"), 5.0), "she lays none while the field is full")
	var held := queen.eggs()[0]
	held.age = held.life - 0.5
	await until(func() -> bool: return false, 1.5)
	assert_true(is_instance_valid(held) and not held.is_dead and queen.whelps().size() == 8, "an egg that is due waits")
	queen.whelps()[0].take_damage(sword_hit(5000))
	await until(func() -> bool: return queen.eggs().is_empty(), 2.0)
	assert_true(queen.eggs().is_empty() and queen.whelps().size() == 8, "until there is room")
	await clean()


func test_clutch() -> void:
	await _start(6.0)
	queen._target = commander
	assert_true(queen._choose(5.0).id != BroodQueen.CLUTCH, "no clutch while she is well")
	set_hp_share(queen, 0.15)
	await frames(3)
	assert_true(queen.stage == 3 and queen._choose(5.0).id == BroodQueen.CLUTCH, "under a fifth of her HP it comes first")
	marks = 0
	queen.start_move_id(BroodQueen.CLUTCH, commander)
	await frames(2)
	assert_true(marks >= 5 and queen.eggs().is_empty(), "a ring of ground is marked")
	await _over()
	var eggs := queen.eggs()
	assert_true(eggs.size() >= 5 and eggs.size() <= 6, "the eggs lie in it")
	assert_true(eggs.all(func(egg: DragonEgg) -> bool: return flat(egg.global_position, commander.global_position) > 3.0), "round the commander")
	assert_true(queen._choose(5.0) == null or queen._choose(5.0).id != BroodQueen.CLUTCH, "once in the fight")
	await clean()


func test_call() -> void:
	for seals: int in [0, 3, 40]:
		await _start(7.0, seals)
		queen.start_move_id(&"brood_call", commander)
		await _run_to(0.8)
		assert_true(left("BroodPortal").size() == 1 and queen.whelps().is_empty(), "a portal opens before anything comes (%d seals)" % seals)
		await _over()
		var count := queen.whelps().size()
		var more := mini(seals, 5)
		assert_true(count >= mini(2 + more, 6) and count <= mini(3 + more, 6), "%d seals: %d whelps come out" % [seals, count])
		await until(func() -> bool: return left("BroodPortal").is_empty(), 2.0)
		assert_true(left("BroodPortal").is_empty(), "and it closes")
		await clean()


func test_shelter() -> void:
	await _start(6.0)
	var m := queen.boss().find_move(&"shelter")
	queen._target = commander
	assert_true(not queen._may_use(m, 5.0), "there must be a whelp to cover")
	var whelp := _whelp(at(HERO + 3.0, LANE + 6.0))
	assert_true(queen._may_use(m, 5.0), "with one she may")
	queen.start_move(m, commander)
	await _run_to(0.4)
	assert_true(left("BroodMark").size() == 1 and whelp.guard_left <= 0.0, "a ring picks it out first")
	await _run_to(m.windup + 0.05)
	var hp := whelp.health.hp
	whelp.take_damage(sword_hit(30))
	assert_true(whelp.health.hp == hp and whelp.guard_left > 3.0 and whelp._guard_ring.visible, "covered it takes nothing, and shows it")
	await _over()
	assert_true(queen.body().is_covering() and queen.move == null, "her wings stay round it after the move, she is free")
	await until(func() -> bool: return whelp.guard_left <= 0.0, 6.0)
	await frames(3)
	assert_true(not queen.body().is_covering(), "and open when the cover goes")
	whelp.take_damage(sword_hit(30))
	assert_true(whelp.health.hp < hp and not whelp._guard_ring.visible and left("BroodMark").is_empty(), "for a while only")
	await clean()


func test_nest_fire() -> void:
	await _start(6.0)
	var m := queen.boss().find_move(&"nest_fire")
	queen._target = commander
	assert_true(not queen._may_use(m, 5.0), "no fire without an egg")
	queen._lay_egg(at(HERO, LANE + 3.0))
	queen._lay_egg(at(HERO, LANE + 14.0))
	var hp: int = commander.health.hp
	var once := queen.strike_of(m.power).amount
	queen.start_move(m, commander)
	await frames(2)
	assert_true(marks == 2 and commander.health.hp == hp, "the ground round every egg is marked")
	await _run_to(m.windup)
	assert_true(commander.health.hp == hp - once and left("DemonPool").size() == 2, "then it burns, and goes on burning")
	assert_true(queen.eggs().size() == 2, "the eggs stand in it unhurt")
	await _over()
	hp = commander.health.hp
	await until(func() -> bool: return commander.health.hp < hp, 2.0)
	assert_true(commander.health.hp < hp, "whoever stays by an egg burns")
	await clean()

	await _start(6.0)
	queen._lay_egg(at(HERO, LANE + 3.0))
	hp = commander.health.hp
	queen.start_move(m, commander)
	commander.global_position = at(HERO, LANE - 12.0)
	await _over()
	assert_true(commander.health.hp == hp, "who leaves is not hit")
	await clean()


func test_vengeance() -> void:
	await _start(6.0)
	var plain := queen.strike_of(1.0).amount
	assert_true(queen.wrath() == 0.0 and _hearth().level == 0, "she starts calm")
	for i in 2:
		_whelp(at(40.0, LANE + i * 4.0)).take_damage(sword_hit(5000))
	await frames(2)
	assert_true(queen.avenged == 2 and queen.strike_of(1.0).amount > plain, "each dead whelp adds to her damage")
	assert_true(_hearth().level == 2, "and the fire on her back stands higher")
	queen.avenged = 100
	assert_true(is_equal_approx(queen.damage_factor(), 1.4), "up to a limit")
	await until(func() -> bool: return _hearth().level == BroodQueenModel.LAST_ANGER, 1.0)
	assert_true(_hearth().level == BroodQueenModel.LAST_ANGER, "and so does what it looks like")
	await clean()


func test_feeding() -> void:
	await _start(8.0)
	var m := queen.boss().find_move(&"feeding")
	queen._target = commander
	var whelp := _whelp(at(HERO + 2.0, LANE + 14.0))
	var prey := queen.raise(DarkPointGame.DEMONS[&"blade_breaker"], at(HERO + 12.0, LANE)) as DemonEnemy
	assert_true(not queen._may_use(m, 5.0), "nobody is hurt, nobody is eaten")
	whelp.health.hp = 10
	assert_true(queen._may_use(m, 5.0) and queen._prey(m) == prey, "a hurt whelp and a demon near by: she may")
	queen.start_move(m, commander)
	await _run_to(0.5)
	assert_true(left("BroodMark").size() == 1 and not prey.is_dead, "a ring marks the one she wants")
	await _over()
	assert_true(not is_instance_valid(prey) or prey.is_dead, "she eats it")
	assert_true(whelp.health.hp > 10 and left("BroodMark").is_empty(), "and the whelps are healed")
	await clean()

	await _start(8.0)
	whelp = _whelp(at(HERO + 2.0, LANE + 14.0))
	whelp.health.hp = 10
	prey = queen.raise(DarkPointGame.DEMONS[&"blade_breaker"], at(HERO + 12.0, LANE)) as DemonEnemy
	queen.start_move(m, commander)
	await _run_to(0.3)
	prey.take_damage(sword_hit(5000))
	await _over()
	assert_true(whelp.health.hp == 10, "a demon killed first feeds nobody")
	await clean()


func test_flight() -> void:
	await _start(8.0)
	for i in 2:
		_whelp(at(HERO + 9.0, LANE + 4.0 + i * 4.0))
	var m := queen.boss().find_move(&"menace_flight")
	var middle := commander.global_position
	var seen := {}
	var far := [0.0, 0.0, INF]
	var near := [INF]
	var along := [1.0]
	queen.start_move(m, commander)
	await until(func() -> bool:
		if queen._flying:
			var away := flat(queen.global_position, middle)
			far[0] = maxf(far[0], away)
			near[0] = minf(near[0], away)
			far[2] = minf(far[2], flat(queen.global_position, Vector3.ZERO))
			seen[int(rad_to_deg(queen._fly_angle)) / 60] = true
			if queen.move_time > m.windup + 0.1:
				along[0] = minf(along[0], absf(queen._facing().cross((queen.global_position - middle).normalized()).y))
			for whelp in queen.whelps():
				far[1] = maxf(far[1], float(whelp.is_trailing()))
		return queen._flying and queen.move_time > m.windup + m.duration - 0.3, 12.0)
	assert_true(queen.lift > 3.0 and queen.global_position.y < 1.0, "she is seen well over the ground, her body stays where a sword reaches")
	assert_true(near[0] > 2.5 and far[0] < 9.0 and seen.size() >= 6, "once round the commander (%.1f to %.1f m)" % [near[0], far[0]])
	assert_true(along[0] > 0.8, "looking the way she flies (%.2f)" % along[0])
	assert_true(far[2] > 7.5, "and never over the barrier")
	assert_true(far[1] > 0.0, "the whelps follow her")
	assert_true(marks > 7 and left("DemonPool").size() >= 3, "fire comes down along the way, marked first")
	await _over()
	assert_true(queen.lift == 0.0 and not queen._flying, "then she lands")
	await clean()

	await _start(8.0)
	var hp: int = commander.health.hp
	queen.start_move(m, commander)
	await _over()
	assert_true(commander.health.hp == hp, "who stays in the middle is not burnt")
	hp = commander.health.hp
	queen.start_move(m, commander)
	await _run_to(m.windup + 0.2)
	commander.global_position = queen._marks[0].origin
	await _run_to(m.windup * 2.0 + 0.1)
	assert_true(commander.health.hp < hp, "who stands under it is")
	await clean()
	await _start(8.0)
	queen._target = commander
	queen.global_position = at(12.0, LANE + 180.0)
	commander.global_position = at(12.0, LANE)
	assert_true(not queen._may_use(m, 5.0), "she does not take off across the barrier")
	await clean()


## Her body does what the move says for as long as it does, and comes to rest after it.
func test_body() -> void:
	await _start(6.0)
	var body := queen.body()
	for m in queen.boss().moves:
		assert_true(BroodMotions.MOTIONS.has(m.pose), "%s has a motion" % m.id)
	queen.start_move_id(&"mother_breath", commander)
	var m := queen.move
	await _run_to(m.windup + BroodQueen.BREATH_TIME * 0.8)
	assert_true(body._now["Jaw"].x > 30.0, "her mouth is open while fire comes out of it (%.0f deg)" % body._now["Jaw"].x)
	await _over()
	assert_true(body._now["Jaw"].x < 20.0, "and shut after")
	queen.start_move_id(&"tail_lash", commander)
	await _run_to(queen.move.windup - 0.02)
	var in_front := func() -> bool: return absf(wrapf(body._spin, -180.0, 180.0)) > 90.0
	assert_true(await until(in_front, 0.25), "her tail comes round in front as it hits")
	await _over()
	await frames(40)
	assert_true(absf(wrapf(body._spin, -180.0, 180.0)) < 8.0, "she ends the way she began")
	queen.start_move_id(&"claw", commander)
	await _run_to(0.3)
	queen.stop_attack_sequence()
	queen._rest = 100000.0
	await frames(70)
	assert_true(body._weight == 0.0 and body._now["HandR"].length() < 0.2, "cut short she puts her paw down")
	var feet_low := minf(body.mark("ArmL").global_position.y, body.mark("LegL").global_position.y)
	assert_true(feet_low > -0.1 and feet_low < 0.7, "and stands on her feet (%.2f m)" % feet_low)
	await clean()


## Heavy blows shake the camera and hold the game, light ones do not, and nothing piles up.
func test_feel() -> void:
	var shakes: Array[float] = []
	var heard := func(intensity: float, _source: StringName) -> void: shakes.append(intensity)
	EventBus.screen_shake_requested.connect(heard)
	for id: StringName in [&"claw", &"tail_lash", &"mother_breath"]:
		for stays: bool in [true, false]:
			await _start(3.5)
			await until(func() -> bool: return queen.felt.level() <= 0.0 and TimeManager.real_time > TimeManager._stop_ready_at, 6.0)
			shakes.clear()
			var m := queen.boss().find_move(id)
			queen.start_move(m, commander)
			await _run_to(m.windup * 0.8)
			var early := shakes.size()
			if not stays:
				commander.global_position = queen.global_position - queen._facing() * 6.0
			await _run_to(m.windup + 0.01)
			var impact := queen.brood().feel.find_cue(id)
			assert_true(early == 0 and not shakes.is_empty() and is_equal_approx(shakes[0], impact.strength(true)), "%s shakes the camera as it lands, not before" % id)
			assert_true(is_equal_approx(queen.felt._stop_for, impact.stop_hit if stays else 0.0), "%s: the game holds still only when it hits (%s)" % [id, "hit" if stays else "dodged"])
			await clean()
	await _start(6.0)
	await until(func() -> bool: return queen.felt.level() <= 0.0 and TimeManager.real_time > TimeManager._stop_ready_at, 6.0)
	queen.feel(&"tail_lash", true)
	var held := false
	for i in 20:
		await get_tree().process_frame
		held = held or TimeManager.is_hit_stopped()
	assert_true(held, "the clock of the game does stand still")
	while TimeManager.is_hit_stopped():
		await get_tree().process_frame
	assert_true(is_equal_approx(Engine.time_scale, 1.0), "and goes on as before")
	await until(func() -> bool: return queen.felt.level() <= 0.0, 6.0)
	shakes.clear()
	for i in 5:
		queen.feel(&"nest_fire")
	assert_true(shakes.size() == 1 and queen.felt.level() <= 0.69, "five at once are felt as one")
	commander.global_position = queen.global_position + Vector3.RIGHT * 55.0
	await until(func() -> bool: return queen.felt.level() <= 0.0, 6.0)
	shakes.clear()
	queen.feel(&"tail_lash")
	assert_true(shakes.size() == 1 and shakes[0] < 0.3, "far off it is weak")
	EventBus.screen_shake_requested.disconnect(heard)
	await clean()


## Every move cut in its wind-up, and the long ones in the middle too.
func test_cuts() -> void:
	for m in (load("res://data/bosses/demon/brood_queen.tres") as BroodQueenData).moves:
		for share: float in ([0.5, 2.6] if m.id == &"menace_flight" else [0.5]):
			await _start(5.0)
			var whelp := _whelp(at(HERO + 8.0, LANE + 10.0))
			whelp.health.hp = 20
			var prey := queen.raise(DarkPointGame.DEMONS[&"blade_breaker"], at(HERO + 9.0, LANE)) as DemonEnemy
			# Only her own marks are counted.
			whelp._blow_rest_left = 100.0
			prey._blow_rest_left = 100.0
			queen._lay_egg(at(HERO, LANE + 14.0))
			marks = 0
			queen.start_move(m, commander)
			await _run_to(m.windup * share)
			var laid := marks
			var open := queen._marks.size()
			var stood := queen.eggs().size()
			queen.stop_attack_sequence()
			# A cut leaves her a short pause; no new move of her own here.
			queen._rest = 100000.0
			await frames(2)
			var clear := cleared == open and left("BroodPortal").is_empty() and left("BroodMark").is_empty()
			assert_true(clear and queen.lift == 0.0 and not queen._flying, "%s cut at %.1f leaves nothing" % [m.id, share])
			await until(func() -> bool: return false, 1.6)
			assert_true(queen.eggs().size() == stood and queen.whelps().size() == 1 and marks == laid, "%s cut at %.1f does nothing more" % [m.id, share])
			await clean()


func test_death() -> void:
	await _start(6.0)
	queen._lay_egg(at(HERO, LANE + 12.0))
	var whelp := _whelp(at(HERO + 8.0, LANE + 8.0))
	queen.start_move_id(&"brood_call", commander)
	await _run_to(0.7)
	set_hp_share(queen, 0.01)
	queen.kill_as_commander()
	assert_true(queen.is_dead and left("BroodPortal").is_empty(), "she is dead at once, whatever is still to be seen of her")
	await until(func() -> bool: return left("BroodQueenDeath").is_empty() or (left("BroodQueenDeath")[0] as BroodQueenDeath)._age > BroodQueenDeath.FIRE_FROM + 0.2, 6.0)
	assert_true(left("BroodQueenDeath").size() == 1 and not (left("BroodQueenDeath")[0] as BroodQueenDeath)._burning.is_empty(), "she falls, then her own fire takes her")
	await until(func() -> bool: return get_tree().get_nodes_in_group(&"boss").is_empty(), 5.0)
	assert_true(get_tree().get_nodes_in_group(&"boss").is_empty(), "and nothing of her stays")
	assert_true(left("DragonEgg").is_empty() and left("BroodPortal").is_empty() and left("BroodMark").is_empty(), "with her go her eggs and her portal")
	assert_true(is_instance_valid(whelp) and not whelp.is_dead, "a whelp stays to be fought")
	await clean()


func test_thinking() -> void:
	await put_commander(at(HERO, LANE))
	queen = spawn_boss(&"brood_queen", at(HERO + 9.0, LANE), false, 2) as BroodQueen
	for i in 3:
		queen.raise(DarkPointGame.DEMONS[&"blade_breaker"], at(HERO + 9.0, LANE + 5.0 * i))
	var used := {}
	var most := [0, 0, INF]
	queen.move_started.connect(func(id: StringName) -> void: used[id] = used.get(id, 0) + 1)
	var hp: int = commander.health.hp
	for share: float in [1.0, 0.45, 0.15]:
		set_hp_share(queen, share)
		await until(func() -> bool:
			most[0] = maxi(most[0], queen.eggs().size())
			most[1] = maxi(most[1], queen.whelps().size())
			most[2] = minf(most[2], flat(queen.global_position, Vector3.ZERO))
			return false, 16.0)
	print("used ", used, " damage ", hp - commander.health.hp, " eggs ", most[0], " whelps ", most[1])
	assert_true(used.size() >= 6 and used.get(BroodQueen.CLUTCH, 0) == 1, "alone she uses her moves (%d kinds), the clutch once" % used.size())
	assert_true(commander.health.hp < hp, "and hurts who stands still")
	assert_true(most[0] <= 12 and most[1] <= 8, "the field never drowns in eggs or whelps")
	assert_true(most[2] > 7.0, "and she stays outside the barrier")
	await clean()
