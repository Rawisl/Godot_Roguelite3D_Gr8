extends DemonBossTest
## The Shadow Dragon left to itself on the real level: it goes for the barrier without a commander and never into it,
## uses all its moves and stays on the floor. Its model stands without a boss, for whoever shows it as a ghost.

const HOME_DEG := 79.0


func run() -> void:
	await test_barrier()
	await test_alone()
	await test_ghost()


func test_barrier() -> void:
	await put_commander(at(30.0, -94.0))
	commander.health.hp = 0
	var boss := spawn_boss(&"shadow_dragon", at(9.8, HOME_DEG)) as ShadowDragon
	await frames(3)
	var open := func(gap: float) -> Array: return boss.own().moves.filter(func(m: DemonBossMove) -> bool: return boss._may_use(m, gap)).map(
			func(m: DemonBossMove) -> StringName: return m.id)
	assert_true(boss._target == barrier and open.call(3.0) == [&"shadow_bite"] and open.call(10.0) == [&"void_breath"], "without a commander it bites the barrier, or breathes at it from afar")
	for id: StringName in [&"shadow_bite", &"void_breath"]:
		var hp := barrier.health.hp
		await play(boss, id, barrier)
		assert_true(barrier.health.hp < hp, "%s reaches it" % id)
	await clean()
	# Next to the barrier nothing of it goes under.
	await put_commander(at(10.0, HOME_DEG))
	boss = spawn_boss(&"shadow_dragon", at(16.0, HOME_DEG), true, 3) as ShadowDragon
	var hp := barrier.health.hp
	await play(boss, &"rend")
	assert_true(barrier.health.hp == hp, "the lines of a rend stop before the barrier")
	for id: StringName in [&"shadow_dash", &"shadow_sink", &"split"]:
		await play(boss, id)
		assert_true(flat(boss.global_position, Vector3.ZERO) > 7.5, "%s keeps out of the barrier" % id)
	assert_true(boss.copies().all(func(copy: Node3D) -> bool: return flat(copy.global_position, Vector3.ZERO) > 7.5), "and so do its copies")
	await clean()


## 60 game seconds of its own mind in each stage range, the commander strolling about.
func test_alone() -> void:
	var ever := {}
	for share: float in [1.0, 0.45, 0.2]:
		await put_commander(at(31.0, HOME_DEG))
		var boss := spawn_boss(&"shadow_dragon", at(38.0, HOME_DEG), false, 1) as ShadowDragon
		set_hp_share(boss, share)
		var used := {}
		var seen := {"near": INF, "off": 0.0, "moves": 0, "deg": HOME_DEG}
		boss.move_started.connect(func(id: StringName) -> void:
			used[id] = used.get(id, 0) + 1
			ever[id] = true
			seen.moves += 1)
		await until(func() -> bool:
			seen.near = minf(seen.near, flat(boss.global_position, Vector3.ZERO))
			seen.off = maxf(seen.off, flat(boss.global_position, boss.floor_spot(boss.global_position)))
			seen.deg += get_physics_process_delta_time() * 3.0
			var stroll := at(31.0 + sin(seen.deg), seen.deg)
			commander.global_position = Vector3(stroll.x, commander.global_position.y, stroll.z)
			return false, 60.0)
		print("alone %.2f: %s %s" % [share, seen, used])
		assert_true(seen.moves >= 7 and used.size() >= 5, "at %d%% it fights with many moves" % roundi(share * 100.0))
		assert_true(seen.near > 7.5 and seen.off < 1.0, "and stays on the floor, out of the barrier")
		assert_true(not boss.sunk or not boss.visible, "never half gone")
		await clean()
	print("alone never used: %s" % [[&"shadow_bite", &"shadow_sink", &"split", &"void_breath", &"sky_breath", &"night_veil", &"shadow_hands", &"rend", &"swap",
			&"shadow_dash", &"eclipse"].filter(func(id: StringName) -> bool: return not ever.has(id))])
	assert_true(ever.size() == 11, "over the whole fight every move comes up")


func test_ghost() -> void:
	var ghost := (load("res://entities/enemy/demon/boss/models/shadow_dragon_model.tscn") as PackedScene).instantiate() as ShadowDragonModel
	level.add_child(ghost)
	await frames(20)
	assert_true(ghost != null and ghost.position.y == 0.0 and (ghost.find_child("Eyes") as Node3D).visible, "its model stands alone, eyes and all")
	ghost.queue_free()
