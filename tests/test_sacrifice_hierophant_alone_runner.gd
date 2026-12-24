extends "res://tests/test_sacrifice_hierophant_runner.gd"
## The Sacrifice Hierophant left to fight on its own in each stage, with some demons about and with none.


func run() -> void:
	await test_alone()


## Forty game seconds in each stage against a commander who moves about, with three demons kept near.
func test_alone() -> void:
	var seen := {}
	var turn := RandomNumberGenerator.new()
	turn.seed = 3
	for share: float in [0.9, 0.55, 0.24]:
		await clean()
		await put_commander(at(30.0, LANE))
		boss = spawn_boss(&"sacrifice_hierophant", at(37.0, LANE), false, 1) as SacrificeHierophant
		# With this one the thirty picks or so of the three stages come upon nearly every move.
		boss.set_ai_seed(11)
		set_hp_share(boss, share)
		var used := {}
		boss.move_started.connect(func(id: StringName) -> void:
			used[id] = used.get(id, 0) + 1
			seen[id] = true)
		var near := INF
		var off := 0.0
		var map := level.get_world_3d().navigation_map
		for i in 10:
			var place := LANE - (10.0 if i % 2 == 0 else 0.0)
			while boss.rites.demons_near(9.0).size() < 3:
				demon(commander.global_position + Vector3(2.5, 0.0, 0.0).rotated(Vector3.UP, turn.randf() * TAU))
			await until(func() -> bool: return false, 4.0)
			commander.global_position = at(30.0, place)
			# The commander fights the demons too: every other time one of them falls.
			var pack := boss.rites.demons_near(9.0)
			if i % 2 == 1 and not pack.is_empty():
				slay(pack[0])
			# It stays in the stage that is looked at.
			set_hp_share(boss, share)
			near = minf(near, flat(boss.global_position, Vector3.ZERO))
			off = maxf(off, flat(boss.global_position, NavigationServer3D.map_get_closest_point(map, boss.global_position)))
		print("moves at %d%%: %s, damage %d, nearest %.1f, off the floor %.2f" % [roundi(share * 100.0), used, hurt(), near, off])
		# A stage has time for seven picks or so: the last rite alone takes a good part of it.
		assert_true(used.size() >= 4 and hurt() > 0, "left to itself it fights with many moves")
		assert_true(near > 7.5 and off < 1.5, "and stays on the floor, outside the barrier")
	var all := (load("res://data/bosses/demon/sacrifice_hierophant.tres") as DemonBossData).moves
	print("moves never picked: %s" % [all.map(func(m: DemonBossMove) -> StringName: return m.id).filter(func(id: StringName) -> bool: return not seen.has(id))])
	assert_true(seen.size() >= 11, "over the three stages it uses its moves (%d of 12)" % seen.size())
	await clean()
	# With nothing to use up it still fights.
	await put_commander(at(30.0, LANE))
	boss = spawn_boss(&"sacrifice_hierophant", at(36.0, LANE), false) as SacrificeHierophant
	var alone := {}
	boss.move_started.connect(func(id: StringName) -> void: alone[id] = true)
	await until(func() -> bool: return false, 20.0)
	print("moves at an empty field: %s" % [alone.keys()])
	assert_true(alone.size() >= 3 and hurt() > 0, "on an empty field too")
	await clean()
