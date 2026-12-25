extends DemonBossTest
## The Abyss Duelist on the real level: each of its moves marks the ground first, does what it is for, misses who
## leaves; its stages and its notches. What a cut or its death leaves, and the boss left to itself, are in
## test_abyss_duelist_fight_runner.

const LANE := 79.0

var boss: AbyssDuelist
var marks := 0
var clears := 0


## Counts the marks the boss lays on the ground, and those it takes back.
func watch() -> void:
	# No demons of a wave: every mark counted here is the boss's.
	waves.process_mode = Node.PROCESS_MODE_DISABLED
	EventBus.telegraph_started.connect(func(kind: StringName, _p: Vector3, _r: float, _t: float) -> void: marks += 1 if DemonArea.is_mark(kind) else 0)
	EventBus.melee_telegraph_started.connect(func(kind: StringName, _o: Vector3, _f: Vector3, _r: float, _a: float, _w: float, _t: float) -> void:
		marks += 1 if DemonArea.is_mark(kind) else 0)
	EventBus.telegraph_cancelled.connect(func(kind: StringName, _p: Vector3) -> void: clears += 1 if DemonArea.is_mark(kind) else 0)


func run() -> void:
	watch()
	await test_chains()
	await test_guard()
	await test_pierce()
	await test_wave()
	await test_trap()
	await test_duel()
	await test_leap_and_spin()
	await test_echo()
	await test_final_duel()
	await test_scarf()


## A fresh idle boss that many metres from the commander, who stands on the open crossway.
func meet(gap: float, notches: int = 0) -> void:
	await put_commander(at(30.0, LANE))
	boss = spawn_boss(&"abyss_duelist", at(30.0 + gap, LANE), true, notches) as AbyssDuelist
	# It makes no move of its own after one it was told to make either.
	boss.data = boss.data.duplicate()
	boss.boss().attack_interval = 100000.0
	await frames(3)
	# Where it was put, not where it walked to meanwhile.
	boss.global_position = at(30.0 + gap, LANE) + Vector3.UP * boss.global_position.y
	marks = 0
	clears = 0


func hero_hp() -> int:
	return commander.health.hp


func start(id: StringName) -> void:
	boss.start_move_id(id, commander)


func after(seconds: float) -> void:
	await until(func() -> bool: return boss.move == null or boss.move_time >= seconds, seconds + 2.0)


## Plays a move against a commander who stands far off by the time it lands.
func whiffs(id: StringName) -> bool:
	marks = 0
	start(id)
	await until(func() -> bool: return marks > 0, 12.0)
	commander.global_position = at(30.0, LANE - 40.0)
	var hp := hero_hp()
	await until(func() -> bool: return boss.move == null, 20.0)
	return hero_hp() == hp


func test_chains() -> void:
	await meet(2.5)
	start(&"three_cuts")
	var hp := hero_hp()
	assert_true(marks == 1 and hero_hp() == hp, "a chain marks its ground before the first cut")
	await play(boss, &"three_cuts")
	assert_true(marks >= 4 and hero_hp() < hp, "and hurts who stays")
	marks = 0
	await play(boss, &"three_cuts")
	assert_true(marks == 3, "three cuts in all")
	assert_true(await whiffs(&"three_cuts"), "who walks off is not hit")
	await clean()
	await meet(2.5, 2)
	await play(boss, &"three_cuts")
	assert_true(marks == 5, "two Dark Seals make it five")
	boss.notches = 50
	assert_true(boss.extra_cuts() == boss.own().most_extra_cuts, "with an end to it")
	boss.notches = 0
	assert_true(not boss.boss().moves.any(func(m: DemonBossMove) -> bool: return m.id == &"twin_flurry" and boss._may_use(m, 2.0)),
			"the twin flurry waits for the second sword")
	var model := boss.find_child("AbyssDuelistModel", true, false) as AbyssDuelistModel
	var sword := model.find_child("SecondSword") as Node3D
	assert_true(not sword.visible, "which it does not hold yet")
	set_hp_share(boss, 0.45)
	await until(func() -> bool: return sword.visible, 1.0)
	assert_true(boss.stage == 2 and sword.visible, "at half its HP it draws it")
	marks = 0
	await play(boss, &"three_cuts")
	assert_true(marks == 4, "and its chain grows by a cut")
	marks = 0
	start(&"twin_flurry")
	var flurry := boss.move
	var reaches: Array[float] = []
	var on_reach := func(_k: StringName, _o: Vector3, _f: Vector3, reach: float, _a: float, _w: float, _t: float) -> void: reaches.append(reach)
	EventBus.melee_telegraph_started.connect(on_reach)
	hp = hero_hp()
	await after(flurry.windup + flurry.gap * 2.0 + 0.05)
	assert_true(marks >= 3 and hero_hp() < hp, "the flurry does not rest between its cuts")
	await until(func() -> bool: return boss.move == null, 10.0)
	EventBus.melee_telegraph_started.disconnect(on_reach)
	assert_true(marks == 5 and reaches.size() == 4, "five cuts in all")
	assert_true(reaches[1] < reaches[2] and is_equal_approx(reaches[2], reaches[3]), "and the last two reach farther")
	assert_true(await whiffs(&"twin_flurry"), "who walks off is not hit by it")
	await clean()


func test_guard() -> void:
	await meet(2.5)
	start(&"guard")
	assert_true(not boss.guarding, "the sword goes up first")
	await after(boss.own().guard_raise + 0.1)
	await frames(2)
	var model := boss.find_child("AbyssDuelistModel", true, false) as AbyssDuelistModel
	assert_true(boss.guarding and model._rim[0].visible, "then the rim lights up")
	var hp := boss.health.hp
	var skill := sword_hit(20)
	skill.is_skill = true
	assert_true(boss.take_damage(skill) > 0 and boss.guarding, "a skill gets through")
	assert_true(boss.take_damage(DamageInfo.new(20)) > 0 and boss.guarding, "a tower too")
	hp = boss.health.hp
	var mine := hero_hp()
	assert_true(boss.take_damage(sword_hit(50)) == 0 and boss.health.hp == hp, "a sword is blocked")
	await frames(2)
	assert_true(not boss.guarding and marks == 1 and hero_hp() == mine, "the answer is marked")
	assert_true(boss.take_damage(sword_hit(50)) > 0, "the guard is down by then")
	await until(func() -> bool: return boss.move == null, 5.0)
	assert_true(marks == 1 and hero_hp() < mine and not model._rim[0].visible, "one cut and no more")
	marks = 0
	mine = hero_hp()
	await play(boss, &"guard")
	assert_true(marks == 0 and hero_hp() == mine and not boss.guarding, "left alone it lowers the sword")
	await clean()


func test_pierce() -> void:
	await meet(5.0)
	var hp := hero_hp()
	start(&"pierce")
	assert_true(marks == 1 and hero_hp() == hp, "the dash marks its strip")
	await until(func() -> bool: return boss.move == null, 6.0)
	assert_true(flat(boss.global_position, Vector3.ZERO) < 28.5 and marks == 2 and hero_hp() < hp, "it goes through the commander and cuts behind")
	await clean()
	await meet(5.0)
	assert_true(await whiffs(&"pierce"), "who walks off is not hit")
	await clean()


func test_wave() -> void:
	await meet(8.0)
	start(&"sword_wave")
	var hp := hero_hp()
	await after(boss.move.windup + 0.05)
	assert_true(marks == 1 and left("DemonWave").size() == 1 and hero_hp() == hp, "a blade runs along the marked strip")
	await until(func() -> bool: return left("DemonWave").is_empty(), 4.0)
	assert_true(hero_hp() < hp, "and hits on its way")
	assert_true(await whiffs(&"sword_wave"), "who walks off is not hit")
	await clean()


func test_trap() -> void:
	await meet(3.0)
	var from := boss.global_position
	await _step_back()
	var traps := left("DuelistTrap")
	assert_true(traps.size() == 1 and flat((traps[0] as Node3D).global_position, from) < 0.5, "it leaves a seal where it stood")
	assert_true(boss.move != null and boss.move.id == &"sky_cleave", "and out of the jump back it leaps at once")
	var seal := traps[0] as DuelistTrap
	await until(func() -> bool: return boss.move == null, 6.0)
	assert_true(flat(boss.global_position, seal.global_position if is_instance_valid(seal) else from) > 3.0, "over the commander, to the side away from the seal")
	await until(func() -> bool: return not is_instance_valid(seal) or seal.is_set_off(), 1.5)
	assert_true(not is_instance_valid(seal) or seal.is_set_off(), "so that the blow throws the commander into the seal")
	await clean()
	await meet(3.0)
	await _step_back()
	boss.stop_attack_sequence()
	assert_true(left("DuelistTrap").all(func(trap: Node) -> bool: return trap.is_queued_for_deletion()), "a leap cut short takes the seal along")
	await clean()
	await meet(3.0)
	from = boss.global_position
	_lay_trap()
	traps = left("DuelistTrap")
	await frames(40)
	var hp := hero_hp()
	marks = 0
	assert_true(not (traps[0] as DuelistTrap).is_set_off(), "the seal waits")
	commander.global_position = from
	await until(func() -> bool: return marks == 1, 2.0)
	assert_true(marks == 1 and hero_hp() == hp, "stepped on it warns")
	await until(func() -> bool: return left("DuelistTrap").is_empty(), 3.0)
	assert_true(left("DuelistTrap").is_empty() and hero_hp() < hp, "then blows up")
	await clean()
	await meet(3.0)
	from = boss.global_position
	_lay_trap()
	hp = hero_hp()
	await frames(30)
	commander.global_position = from
	await until(func() -> bool: return marks == 1, 2.0)
	commander.global_position = at(30.0, LANE - 40.0)
	await until(func() -> bool: return left("DuelistTrap").is_empty(), 3.0)
	assert_true(marks == 1 and hero_hp() == hp, "who runs on is not hit")
	_lay_trap()
	marks = 0
	await until(func() -> bool: return left("DuelistTrap").is_empty(), 12.0)
	assert_true(left("DuelistTrap").is_empty() and marks == 0, "left alone it fades")
	await clean()


## Plays the backstep up to the leap that follows it.
func _step_back() -> void:
	start(&"backstep_trap")
	await until(func() -> bool: return boss.move == null or boss.move.id == &"sky_cleave", 5.0)


## A seal at its feet without the moves round it.
func _lay_trap() -> void:
	var trap := AbyssDuelist.TRAP.instantiate() as DuelistTrap
	boss.place(trap, boss.feet())
	trap.lay(boss, boss.boss().find_move(&"backstep_trap"), boss.own())


func test_duel() -> void:
	await meet(4.0)
	start(&"duel")
	await after(0.3)
	var ring := left("DuelRing")[0] as DuelRing
	assert_true(not ring.is_binding() and ring.scale.x < boss.move.size * 2.0, "the ring opens while it points its sword")
	await until(func() -> bool: return boss.move == null, 5.0)
	await frames(30)
	assert_true(ring.is_binding() and not commander.status.has(StatusComponent.SLOW), "inside nothing happens")
	boss._target = commander
	assert_true(not boss._may_use(boss.boss().find_move(&"backstep_trap"), 3.0), "no backstep while it stands")
	commander.global_position = at(30.0, LANE - 30.0)
	await frames(30)
	assert_true(commander.status.has(StatusComponent.SLOW), "outside the commander is slowed")
	await until(func() -> bool: return left("DuelRing").is_empty(), 12.0)
	assert_true(left("DuelRing").is_empty() and not boss.is_dueling(), "it ends by itself")
	commander.status.clear()
	await put_commander(at(30.0, LANE))
	boss.global_position = at(33.0, LANE) + Vector3.UP * boss.global_position.y
	boss.face(commander.global_position)
	boss._cooldowns.clear()
	boss._target = commander
	assert_true(boss._may_use(boss.boss().find_move(&"backstep_trap"), 3.0), "then it may step back again")
	await clean()


func test_leap_and_spin() -> void:
	await meet(7.0)
	var hp := hero_hp()
	start(&"sky_cleave")
	await after(boss.own().leap_crouch + 0.3)
	assert_true(marks == 1 and boss.lift > 1.0 and hero_hp() == hp, "it is in the air over a marked circle")
	await until(func() -> bool: return boss.move == null, 6.0)
	assert_true(boss.lift == 0.0 and hero_hp() < hp and flat(boss.global_position, at(30.0, LANE)) < 2.5, "and comes down on it")
	assert_true(await whiffs(&"sky_cleave"), "who walks off is not hit")
	await clean()
	await meet(2.5)
	hp = hero_hp()
	start(&"spin")
	var spin := boss.move
	assert_true(marks == 1 and not boss.spinning, "the whirl is marked")
	await after(spin.windup + 0.1)
	var first := hero_hp()
	var one_turn := hp - first
	assert_true(boss.spinning and first < hp, "then it turns")
	assert_true(spin.gap * (spin.hits - 1) > 3.0, "for more than three seconds")
	commander.global_position = at(30.0, LANE) + (at(30.0, LANE) - boss.feet()).normalized() * 4.0
	var stood := boss.feet()
	await frames(20)
	var slow := flat(boss.feet(), stood)
	assert_true(slow > 0.6 and flat(boss._spin_ground.origin, boss.feet()) < 0.3, "walking after the commander, its mark with it")
	await after(spin.windup + spin.gap * (spin.hits - 2))
	stood = boss.feet()
	commander.global_position = boss.global_position + (at(30.0, LANE) - boss.feet()).normalized() * 6.0
	await frames(20)
	var fast := flat(boss.feet(), stood)
	assert_true(fast > slow * 1.4, "faster and faster (%.1f m, then %.1f m in as long)" % [slow, fast])
	await until(func() -> bool: return boss.move == null, 6.0)
	assert_true(hero_hp() < first and not boss.spinning, "and stops after its last turn")
	await clean()
	await meet(2.5)
	hp = hero_hp()
	await play(boss, &"spin")
	assert_true(hp - hero_hp() == one_turn * spin.hits, "it hits whoever stays as often as it says")
	assert_true(await whiffs(&"spin"), "who walks off is not hit")
	await clean()


func test_echo() -> void:
	await meet(2.5)
	start(&"echo")
	var hp := hero_hp()
	var cut := boss.move
	await after(cut.windup + 0.05)
	var first := hero_hp()
	var copies := left("DuelistEcho")
	assert_true(first < hp and copies.size() == 1 and marks == 2, "the cut leaves a copy, with a mark of its own")
	await frames(30)
	assert_true(hero_hp() == first, "which waits")
	await until(func() -> bool: return left("DuelistEcho").is_empty(), 4.0)
	assert_true(left("DuelistEcho").is_empty() and hp - hero_hp() == (hp - first) * 2, "and makes the same cut again")
	await until(func() -> bool: return boss.move == null, 4.0)
	boss.global_position = commander.global_position + at(2.5, LANE)
	start(&"echo")
	await after(cut.windup + 0.05)
	hp = hero_hp()
	commander.global_position = at(30.0, LANE - 40.0)
	await until(func() -> bool: return left("DuelistEcho").is_empty(), 4.0)
	assert_true(hero_hp() == hp, "who walks off after the cut is not hit by the copy")
	await clean()


func swords() -> Array[Node]:
	return get_tree().get_nodes_in_group(&"enemy").filter(func(node: Node) -> bool: return node is DemonProp)


func test_final_duel() -> void:
	await meet(4.0)
	set_hp_share(boss, 0.14)
	await frames(2)
	boss._target = commander
	assert_true(boss.stage == 3 and boss._choose(4.0).id == &"final_duel", "below its last share it calls the final duel at once")
	start(&"final_duel")
	await after(boss.own().plant_windup + 0.1)
	var planted := swords()
	assert_true(planted.size() == 3 and boss.channeling and is_instance_valid(boss._bar), "three swords stand round it and a bar runs")
	var apart := flat((planted[0] as Node3D).global_position, (planted[1] as Node3D).global_position)
	assert_true(apart > 4.5 and planted.all(func(sword: Node) -> bool: return flat((sword as Node3D).global_position, boss.global_position) < 4.5), "in a triangle")
	var skill := DamageInfo.new(100, Enums.DamageType.PHYSICAL)
	var dealt := boss.take_damage(skill)
	assert_true(dealt == 5, "a hundred damage is five to it, got %d" % dealt)
	var hp := hero_hp()
	for sword: DemonProp in planted:
		for i in 3:
			sword.take_damage(sword_hit(9999))
		assert_true(not sword.is_dead, "a sword stands three hits")
		sword.take_damage(sword_hit(1))
		assert_true(sword.is_dead, "and breaks at the fourth")
	await frames(3)
	assert_true(boss.move == null and not boss.channeling and boss.hazard_stun_left == 0.0 and boss._bar == null, "all three broken end it, with no stun")
	assert_true(boss.take_damage(DamageInfo.new(20)) > 1, "and it takes whole hits again")
	await frames(60)
	assert_true(marks == 0 and hero_hp() == hp, "no blow comes")
	assert_true(not boss._may_use(boss.boss().find_move(&"final_duel"), 4.0), "it does so once")
	await clean()
	await meet(4.0)
	set_hp_share(boss, 0.14)
	start(&"final_duel")
	hp = hero_hp()
	await after(boss.own().plant_windup + boss.move.duration - 0.2)
	(swords()[0] as DemonProp).take_damage(sword_hit(1))
	assert_true(boss.channeling and marks == 0 and hero_hp() == hp, "it channels its whole time")
	await after(boss.own().plant_windup + boss.move.duration + 0.1)
	assert_true(not boss.channeling and marks == 1 and swords().is_empty() and hero_hp() == hp, "then the great cut is marked and the swords go")
	await until(func() -> bool: return boss.move == null, 6.0)
	assert_true(hero_hp() < hp, "and lands")
	await clean()
	await meet(4.0)
	set_hp_share(boss, 0.14)
	assert_true(await whiffs(&"final_duel"), "who walks off is not hit")
	await clean()


## The tails of its scarf hang behind it as it stands, stream back as it is carried along, settle again and are never
## swung through its breast.
func test_scarf() -> void:
	await meet(12.0)
	# It stands where it is put instead of walking up.
	boss.set_physics_process(false)
	await frames(120)
	var model := boss.find_child("AbyssDuelistModel", true, false) as AbyssDuelistModel
	var hanging := _tail_ends(model)
	assert_true(hanging.size() == 2 and hanging.all(func(way: Vector3) -> bool: return way.y < -0.8), "both tails hang down as it stands %s" % [hanging])
	var ahead := boss.global_basis.z.normalized()
	for i in 40:
		boss.global_position += ahead * 9.0 / 60.0
		await get_tree().physics_frame
	var streaming := _tail_ends(model)
	assert_true(range(2).all(func(i: int) -> bool: return streaming[i].y > hanging[i].y + 0.2 and streaming[i].dot(ahead) < -0.4),
			"they stream behind it as it is carried ahead %s" % [streaming])
	await frames(150)
	assert_true(_tail_ends(model).all(func(way: Vector3) -> bool: return way.y < -0.8), "and hang down again")
	for id: StringName in [&"three_cuts", &"sky_cleave", &"spin"]:
		await clean()
		await meet(3.5)
		model = boss.find_child("AbyssDuelistModel", true, false) as AbyssDuelistModel
		var body := model.find_child("Body", true, false) as Node3D
		start(id)
		var through := 0
		while boss.move != null:
			await get_tree().process_frame
			var to_body := body.global_basis.orthonormalized().inverse()
			through += _tail_ends(model).filter(func(way: Vector3) -> bool: return not way.is_finite() or (to_body * way).z > 0.0).size()
		assert_true(through == 0, "%s swings no tail through its breast (%d)" % [id, through])
	await clean()


## The way from the top of each tail of the scarf to the middle of its end.
func _tail_ends(model: AbyssDuelistModel) -> Array:
	return AbyssDuelistModel.TAILS.map(func(side: String) -> Vector3:
		var end := model.find_child("ScarfEnd" + side, true, false) as MeshInstance3D
		var top := model.find_child("ScarfTail" + side, true, false) as Node3D
		return top.global_position.direction_to(end.global_transform * end.mesh.get_aabb().get_center()))
