extends "res://tests/test_abyss_duelist_runner.gd"
## The Abyss Duelist cut short in each of its moves, killed in the middle of some, and left to fight on its own in
## both halves of its HP.


func run() -> void:
	watch()
	await test_cuts()
	await test_alone()


## Nothing a move changed or put down may stay when it is cut, or when the boss dies in it.
func bare() -> bool:
	for kind: String in ["DuelistTrap", "DuelRing", "DuelistEcho", "DemonWave", "DemonCastBar"]:
		if not left(kind).is_empty():
			return false
	return swords().is_empty()


func test_cuts() -> void:
	# Each move, and the game seconds into it when it is cut.
	var times := {&"three_cuts": 0.9, &"guard": 0.8, &"pierce": 0.8, &"sword_wave": 0.9, &"backstep_trap": 0.8, &"duel": 0.5,
			&"sky_cleave": 0.8, &"spin": 1.0, &"echo": 0.9, &"twin_flurry": 0.9, &"final_duel": 3.0}
	assert_true(times.size() == boss_moves() and times.keys().all(func(id: StringName) -> bool: return boss_has(id)), "eleven moves")
	for id: StringName in times:
		await meet(4.0)
		start(id)
		await after(times[id])
		if id == &"three_cuts":
			# The first two boss waves have no armour to break; a later one has.
			boss.apply_wave_scale(1.0, 1.0, 1.0, 15)
			set_hp_share(boss, 1.0)
			boss.take_damage(DamageInfo.new(boss.max_armor_hp * 5))
			assert_true(boss.current_phase == Enums.BossPhase.TRANSITION, "the armour breaks")
		else:
			boss.stop_attack_sequence()
		await frames(3)
		if [&"three_cuts", &"sky_cleave", &"spin", &"echo", &"twin_flurry"].has(id):
			assert_true(clears > 0, "%s takes its mark back" % id)
		var hp := hero_hp()
		var whole := not boss.guarding and not boss.spinning and not boss.channeling and boss.lift == 0.0 and boss.get_taken_mult() == 1.0
		var clear := bare()
		await frames(70)
		assert_true(boss.move == null and whole and clear and hero_hp() == hp, "%s cut short leaves nothing" % id)
		await clean()
	for id: StringName in [&"echo", &"final_duel", &"duel"]:
		await meet(4.0)
		start(id)
		await after(times[id])
		boss.kill_as_commander()
		await frames(3)
		assert_true(boss.is_dead and bare(), "nor does its death in %s" % id)
		await until(func() -> bool: return get_tree().get_nodes_in_group(&"boss").is_empty(), 3.0)
		assert_true(get_tree().get_nodes_in_group(&"boss").is_empty() and left("DuelistFall").size() == 1, "its body goes first")
		await until(func() -> bool: return left("DuelistFall").is_empty(), 4.0)
		assert_true(left("DuelistFall").is_empty(), "then what is left of it")
		await clean()


func boss_moves() -> int:
	return (load("res://data/bosses/demon/abyss_duelist.tres") as DemonBossData).moves.size()


func boss_has(id: StringName) -> bool:
	return (load("res://data/bosses/demon/abyss_duelist.tres") as DemonBossData).find_move(id) != null


## Forty game seconds in each half of the fight against a commander who moves about.
func test_alone() -> void:
	for share: float in [1.0, 0.45]:
		await put_commander(at(30.0, LANE))
		boss = spawn_boss(&"abyss_duelist", at(36.0, LANE), false, 1) as AbyssDuelist
		if share < 1.0:
			set_hp_share(boss, share)
		var used := {}
		boss.move_started.connect(func(id: StringName) -> void: used[id] = used.get(id, 0) + 1)
		var hp := hero_hp()
		var near := INF
		var off := 0.0
		var map := level.get_world_3d().navigation_map
		for i in 10:
			await until(func() -> bool: return false, 4.0)
			commander.global_position = at(30.0, LANE - (12.0 if i % 2 == 0 else 0.0))
			near = minf(near, flat(boss.global_position, Vector3.ZERO))
			off = maxf(off, flat(boss.global_position, NavigationServer3D.map_get_closest_point(map, boss.global_position)))
		print("moves at %d%%: %s, damage %d, nearest %.1f, off the floor %.2f" % [roundi(share * 100.0), used, hp - hero_hp(), near, off])
		assert_true(used.size() >= 5 and hero_hp() < hp, "left to itself it fights with many moves")
		assert_true(near > 7.5 and off < 1.5, "and stays on the floor, outside the barrier")
		await clean()
