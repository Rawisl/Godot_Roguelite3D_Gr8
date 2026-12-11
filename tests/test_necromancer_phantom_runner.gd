extends "res://tests/test_necromancer_boss_runner.gd"

## Automated runner for the Necromancer's phantoms (same stage as the boss runner):
## - the combo waits 1 s, then each phantom appears at its own side of the commander, 0.1 s apart,
##   the last 0.4 s after the fourth; each shows its claw box as a warning before it strikes
## - four light hits, then the heavy one; every phantom is gone once its move is over
## - phantoms are 1.3 times the size of the bosses they copy and take no hits
## - the slam: quick and small (4 m) on a close commander, slow and wide (8 m) farther, pushing the
##   commander out by its radius
## - the spit: a cone warning for its 1 s windup, a stream, then a see-through purple pool
## - each phantom move has its own cooldown on top of the shared gap, shorter in stage 2
## - a phantom freed before its move ends leaves no error


func _ready() -> void:
	print("\n=======================================================")
	print("       AUTOMATED NECROMANCER PHANTOM RUNNER TEST       ")
	print("=======================================================")
	_build_floor()
	_listen_telegraphs()
	await get_tree().physics_frame

	await test_p1_combo_phantoms_around_commander()
	await test_p2_four_light_then_heavy()
	await test_p3_phantoms_gone_after_move()
	await test_p4_slam_sizes_and_push()
	await test_p5_spit_windup_stream_pool()
	await test_p6_phantom_takes_no_hits()
	await test_p7_cooldowns()
	await test_p8_freed_phantom_mid_move()
	await test_p9_phantoms_are_bigger()

	print("=======================================================")
	print("TEST SUMMARY: %d PASSED, %d FAILED" % [passes, fails])
	print("=======================================================\n")
	if quit_when_done:
		get_tree().quit(0 if fails == 0 else 1)


func test_p1_combo_phantoms_around_commander() -> void:
	var boss := await _spawn_boss()
	var d := boss._nd()
	_place_commander(Vector3(0, 0, 6))
	_shapes.clear()
	boss.start_action(NecromancerBrain.PHANTOM_COMBO)
	_step(boss, d.combo_windup - 0.05)
	assert_eq(_live_count(&"necro_phantom"), 0, "P1 no phantom during the 1 s windup")
	var spots: Array[Vector3] = []
	var seen := {}
	for i in 120:
		boss._physics_process(STEP)
		for p in get_tree().get_nodes_in_group(&"necro_phantom"):
			if not seen.has(p.get_instance_id()) and is_instance_valid(p):
				seen[p.get_instance_id()] = true
				spots.append(p.global_position)
	assert_eq(spots.size(), 5, "P1 five phantoms")
	var apart := true
	for i in spots.size():
		for j in i:
			if _flat(spots[i], spots[j]) < 1.5:
				apart = false
	assert_true(apart, "P1 each at its own spot around the commander")
	var around := spots.all(func(p): return _flat(p, _commander.global_position) > 3.0)
	assert_true(around, "P1 standing beside the commander, not on it")
	assert_eq(_shapes.size(), 5, "P1 every strike shows its claw box first")
	_clear(boss)


func test_p2_four_light_then_heavy() -> void:
	var boss := await _spawn_boss()
	var d := boss._nd()
	_place_commander(Vector3(0, 0, 6))
	boss.start_action(NecromancerBrain.PHANTOM_COMBO)
	var hits: Array = []
	var hp := _commander.health.hp
	for i in 600:
		boss._physics_process(STEP)
		if _commander.health.hp < hp:
			hits.append([i * STEP, hp - _commander.health.hp])
			hp = _commander.health.hp
		if boss.current_action == &"":
			break
	var light := boss._scale_attack_damage(d.combo_light_damage)
	var heavy := boss._scale_attack_damage(d.combo_heavy_damage)
	assert_eq(hits.size(), 5, "P2 five combo hits land")
	if hits.size() == 5:
		assert_eq(hits.map(func(h): return h[1]), [light, light, light, light, heavy], "P2 four light hits, then the heavy one")
		var gaps := [hits[1][0] - hits[0][0], hits[2][0] - hits[1][0], hits[3][0] - hits[2][0]]
		assert_true(gaps.all(func(g): return absf(g - d.combo_interval) < 0.05), "P2 light hits 0.1 s apart (%s)" % str(gaps))
		var last_gap: float = hits[4][0] - hits[3][0]
		assert_true(absf(last_gap - d.combo_heavy_delay) < 0.05, "P2 the heavy one 0.4 s after (%.2f)" % last_gap)
	_clear(boss)


func test_p3_phantoms_gone_after_move() -> void:
	var boss := await _spawn_boss()
	_place_commander(Vector3(0, 0, 6))
	boss.start_action(NecromancerBrain.PHANTOM_COMBO)
	for i in 900:
		boss._physics_process(STEP)
		if boss.current_action == &"":
			break
	boss._physics_process(STEP)
	assert_eq(boss.current_action, &"", "P3 the combo ends")
	assert_eq(_live_count(&"necro_phantom"), 0, "P3 no phantom stays after its move")
	_clear(boss)


func test_p4_slam_sizes_and_push() -> void:
	var boss := await _spawn_boss()
	var d := boss._nd()
	_rings.clear()
	_place_commander(Vector3(0, 0, 5))
	boss.start_action(NecromancerBrain.PHANTOM_SLAM)
	_step(boss, d.slam_small_windup - 0.05)
	assert_eq(_commander.health.hp, _commander.health.max_hp, "P4 nothing before the slam lands")
	_step(boss, 0.3)
	assert_true(_rings.size() >= 1 and is_equal_approx(_rings[0][1], d.slam_small_radius) and is_equal_approx(_rings[0][2], d.slam_small_windup),
			"P4 a close commander gets the small, quick slam's warning")
	var info := _commander.last_info
	assert_true(info != null and is_equal_approx(info.knockback_force, d.slam_small_radius), "P4 it pushes the commander out by its radius")
	_clear(boss)
	_rings.clear()
	boss = await _spawn_boss()
	_place_commander(Vector3(0, 0, 10))
	boss.start_action(NecromancerBrain.PHANTOM_SLAM)
	_place_commander(Vector3(0, 0, 10 + d.slam_large_radius + 1.0))
	_step(boss, d.slam_large_windup + 0.3)
	assert_true(_rings.size() >= 1 and is_equal_approx(_rings[0][1], d.slam_large_radius) and is_equal_approx(_rings[0][2], d.slam_large_windup),
			"P4 a farther commander gets the wide, slow slam's warning")
	assert_eq(_commander.health.hp, _commander.health.max_hp, "P4 stepping out of the 8 m ring avoids it")
	_clear(boss)


func test_p5_spit_windup_stream_pool() -> void:
	var boss := await _spawn_boss()
	var d := boss._nd()
	_place_commander(Vector3(0, 0, 9))
	_shapes.clear()
	boss.start_action(NecromancerBrain.PHANTOM_SPIT)
	_step(boss, 0.1)
	assert_true(_shapes.size() == 1 and is_equal_approx(_shapes[0][3], d.phantom_spit_arc_deg), "P5 the spit cone shows as a warning")
	assert_true(_shapes.size() == 1 and _shapes[0][5] >= d.phantom_spit_windup - 0.05, "P5 for its 1 s windup")
	_step(boss, d.phantom_spit_windup - 0.2)
	assert_eq(_commander.health.hp, _commander.health.max_hp, "P5 nothing during the windup")
	var stream := false
	for i in 600:
		boss._physics_process(STEP)
		for s in boss._spells:
			if is_instance_valid(s) and s is NecroSpit:
				stream = true
		if boss.current_action == &"":
			break
	assert_true(stream, "P5 the phantom spits a stream")
	assert_true(_commander.health.hp < _commander.health.max_hp, "P5 the stream hurts a commander in front of it")
	var pools := get_tree().get_nodes_in_group(&"necro_pool")
	assert_true(pools.size() >= 1, "P5 it leaves a pool")
	if pools.size() >= 1:
		var mat := (pools[0].get_node("Mesh") as MeshInstance3D).material_override as ShaderMaterial
		var core: Color = mat.get_shader_parameter(&"core_color") if mat != null else Color.BLACK
		assert_true(core.b > core.g and core.r > core.g and core.a < 0.6, "P5 in see-through purple")
	_clear(boss)


func test_p6_phantom_takes_no_hits() -> void:
	var boss := await _spawn_boss()
	_place_commander(Vector3(0, 0, 6))
	boss.start_action(NecromancerBrain.PHANTOM_SPIT)
	_step(boss, 0.2)
	var phantoms := get_tree().get_nodes_in_group(&"necro_phantom")
	var solid := false
	for p in phantoms:
		if not p.find_children("*", "CollisionObject3D", true, false).is_empty() or p.is_in_group(&"enemy"):
			solid = true
	assert_true(not phantoms.is_empty() and not solid, "P6 a phantom has no body to hit or bump into")
	_clear(boss)


func test_p7_cooldowns() -> void:
	var boss := await _stage2_boss()
	var d := boss._nd()
	boss.start_action(NecromancerBrain.PHANTOM_SPIT)
	assert_eq(boss.cooldowns[Necromancer.PHANTOM_GAP], d.phantom_cooldown_phase2, "P7 stage 2 uses the shorter phantom gap")
	assert_eq(boss.cooldowns[NecromancerBrain.PHANTOM_SPIT], d.spit_cooldown, "P7 the spit starts its own cooldown")
	_clear(boss)
	boss = await _spawn_boss()
	boss.start_action(NecromancerBrain.PHANTOM_COMBO)
	assert_eq(boss.cooldowns[Necromancer.PHANTOM_GAP], d.phantom_cooldown_phase1, "P7 stage 1 uses the longer gap")
	assert_eq(boss.cooldowns[NecromancerBrain.PHANTOM_COMBO], d.combo_cooldown, "P7 the combo starts its own cooldown")
	_clear(boss)


func test_p8_freed_phantom_mid_move() -> void:
	var boss := await _spawn_boss()
	_place_commander(Vector3(0, 0, 6))
	boss.start_action(NecromancerBrain.PHANTOM_COMBO)
	_step(boss, boss._nd().combo_windup + 0.15)
	# A phantom gone before its hit window closes (it faded out, or something freed it).
	for p in get_tree().get_nodes_in_group(&"necro_phantom"):
		p.free()
	for i in 600:
		boss._physics_process(STEP)
		if boss.current_action == &"":
			break
	assert_eq(boss.current_action, &"", "P8 the combo still ends after its phantoms were freed")
	_clear(boss)


func test_p9_phantoms_are_bigger() -> void:
	var boss := await _spawn_boss()
	var d := boss._nd()
	_place_commander(Vector3(0, 0, 6))
	boss.start_action(NecromancerBrain.PHANTOM_SPIT)
	_step(boss, 0.1)
	var phantom := get_tree().get_nodes_in_group(&"necro_phantom")[0] as NecroPhantom
	var model := phantom.get_child(0) as Node3D
	assert_true(is_equal_approx(model.scale.x, Necromancer.CENTIPEDE_DATA.model_scale * d.phantom_scale_mult),
			"P9 a Centipede phantom is 1.3 times the Centipede")
	_clear(boss)


func _live_count(group: StringName) -> int:
	var n := 0
	for node in get_tree().get_nodes_in_group(group):
		if not node.is_queued_for_deletion():
			n += 1
	return n
