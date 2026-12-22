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
	EventBus.telegraph_started.connect(func(kind: StringName, _p: Vector3, _r: float, _t: float) -> void: marks += 1 if kind == DemonArea.MARK else 0)
	EventBus.melee_telegraph_started.connect(func(kind: StringName, _o: Vector3, _f: Vector3, _r: float, _a: float, _w: float, _t: float) -> void:
		marks += 1 if kind == DemonArea.MARK else 0)
	EventBus.telegraph_cancelled.connect(func(kind: StringName, _p: Vector3) -> void: clears += 1 if kind == DemonArea.MARK else 0)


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
	await frames(2)
	assert_true(boss.stage == 2 and sword.visible, "at half its HP it draws it")
	marks = 0
	await play(boss, &"three_cuts")
	assert_true(marks == 4, "and its chain grows by a cut")
	marks = 0
	start(&"twin_flurry")
	var flurry := boss.move
	await after(flurry.gap * 2.0 + flurry.windup + 0.05)
	var before := marks
	hp = hero_hp()
	await after(flurry.gap * 3.0 + boss.own().flurry_pause - 0.15)
	assert_true(before == 3 and marks == 3 and hero_hp() == hp, "the flurry rests after three cuts")
	await until(func() -> bool: return boss.move == null, 10.0)
	assert_true(marks == 6 and hero_hp() < hp, "then makes three more")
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
	await play(boss, &"backstep_trap")
	var traps := left("DuelistTrap")
	assert_true(traps.size() == 1 and flat((traps[0] as Node3D).global_position, from) < 0.5, "it leaves a seal where it stood")
	assert_true(flat(boss.global_position, commander.global_position) > 5.0, "and jumps back")
	await frames(40)
	var hp := hero_hp()
	assert_true(marks == 0 and not (traps[0] as DuelistTrap).is_set_off(), "the seal waits")
	commander.global_position = from
	await until(func() -> bool: return marks == 1, 2.0)
	assert_true(marks == 1 and hero_hp() == hp, "stepped on it warns")
	await until(func() -> bool: return left("DuelistTrap").is_empty(), 3.0)
	assert_true(left("DuelistTrap").is_empty() and hero_hp() < hp, "then blows up")
	await clean()
	await meet(3.0)
	from = boss.global_position
	await play(boss, &"backstep_trap")
	hp = hero_hp()
	await frames(30)
	commander.global_position = from
	await until(func() -> bool: return marks == 1, 2.0)
	commander.global_position = at(30.0, LANE - 40.0)
	await until(func() -> bool: return left("DuelistTrap").is_empty(), 3.0)
	assert_true(marks == 1 and hero_hp() == hp, "who runs on is not hit")
	await play(boss, &"backstep_trap")
	marks = 0
	await until(func() -> bool: return left("DuelistTrap").is_empty(), 12.0)
	assert_true(left("DuelistTrap").is_empty() and marks == 0, "left alone it fades")
	await clean()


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
	assert_true(boss.spinning and first < hp, "then it turns")
	await until(func() -> bool: return boss.move == null, 6.0)
	assert_true(hp - hero_hp() == (hp - first) * spin.hits and not boss.spinning, "hitting as often as it says")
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
