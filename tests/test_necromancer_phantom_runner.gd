extends "res://tests/test_necromancer_boss_runner.gd"

## Automated runner for the Necromancer's phantoms (same stage as the boss runner):
## - the combo waits 2 s, then the phantoms appear at their own sides of the commander in a 2-2-1 beat
##   (0.2 s within a pair, 1 s between the pairs, then 1 s); each shows its claw box as a warning before it strikes
## - four light hits, then the heavy one; every phantom is gone once its move is over
## - phantoms are 1.3 times the size of the bosses they copy and take no hits
## - the slam: quick and small (4 m) on a close commander, slow and wide (8 m) farther, pushing the
##   commander out by its radius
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
	await test_p6_phantom_takes_no_hits()
	await test_p7_cooldowns()
	await test_p8_freed_phantom_mid_move()
	await test_p9_phantoms_are_bigger()
	await test_p10_heavy_warning_covers_hitbox()
	await test_p11_first_pair_slower()
	await test_p12_heavy_swings_slower()
	await test_p13_heavy_across_the_run()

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
	assert_eq(_live_count(&"necro_phantom"), 0, "P1 no phantom during the 2 s windup")
	var spots: Array[Vector3] = []
	var seen := {}
	for i in 240:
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
	assert_eq(hits.map(func(h): return h[1]), [light, light, light, light, heavy], "P2 four light hits, then the heavy one")
	if hits.size() == 5:
		var gaps := []
		for k in range(1, 5):
			gaps.append(snappedf(hits[k][0] - hits[k - 1][0], 0.01))
		# A phantom hurts as its window opens: window.x clip seconds in, at the speed that puts the window's
		# middle combo_hit_lead after it appears; the first pair runs at combo_first_pair_speed of that.
		var w := d.combo_hit_window_la1
		var open := d.combo_hit_lead * w.x / ((w.x + w.y) * 0.5)
		var slow_open := open / d.combo_first_pair_speed
		var w3 := d.combo_hit_window_la3
		var heavy_open := (d.combo_hit_lead + d.combo_heavy_extra_lead) * w3.x / ((w3.x + w3.y) * 0.5)
		var want := [d.combo_pair_inner_delay, d.combo_pair_delay - slow_open + open, d.combo_pair_inner_delay, d.combo_heavy_delay - open + heavy_open]
		var ok := true
		for k in 4:
			ok = ok and absf(gaps[k] - want[k]) < 0.05
		assert_true(ok, "P2 a 2-2-1 beat with a slower first pair (%s)" % str(gaps))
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


func test_p6_phantom_takes_no_hits() -> void:
	var boss := await _spawn_boss()
	_place_commander(Vector3(0, 0, 6))
	boss.start_action(NecromancerBrain.PHANTOM_SLAM)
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
	boss.start_action(NecromancerBrain.PHANTOM_SLAM)
	assert_eq(boss.cooldowns[Necromancer.PHANTOM_GAP], d.phantom_cooldown_phase2, "P7 stage 2 uses the shorter phantom gap")
	assert_eq(boss.cooldowns[NecromancerBrain.PHANTOM_SLAM], d.slam_cooldown, "P7 the slam starts its own cooldown")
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
	boss.start_action(NecromancerBrain.PHANTOM_SLAM)
	_step(boss, 0.1)
	var phantom := get_tree().get_nodes_in_group(&"necro_phantom")[0] as NecroPhantom
	var model := phantom.get_child(0) as Node3D
	assert_true(is_equal_approx(model.scale.x, d.phantom_scale_mult), "P9 a Bulwark phantom is 1.3 times the Bulwark")
	_clear(boss)
	boss = await _spawn_boss()
	boss.start_action(NecromancerBrain.PHANTOM_COMBO)
	_step(boss, d.combo_windup + 0.05)
	phantom = get_tree().get_nodes_in_group(&"necro_phantom")[0] as NecroPhantom
	model = phantom.get_child(0) as Node3D
	assert_true(is_equal_approx(model.scale.x, Necromancer.CENTIPEDE_DATA.model_scale * d.phantom_scale_mult),
			"P9 a Centipede phantom is 1.3 times the Centipede")
	_clear(boss)


## The heavy claw box is wider than it is long: its warning must show its full width, not be cut
## to a square.
func test_p10_heavy_warning_covers_hitbox() -> void:
	var fx: Node = (load("res://art/vfx/telegraph_fx_manager.gd") as Script).new()
	add_child(fx)
	var boss := await _spawn_boss()
	var d := boss._nd()
	_place_commander(Vector3(0, 0, 6))
	boss.start_action(NecromancerBrain.PHANTOM_COMBO)
	_step(boss, d.combo_windup + d.combo_pair_inner_delay * 2.0 + d.combo_pair_delay + d.combo_heavy_delay + 0.02)
	var heavy: Array = _shapes[_shapes.size() - 1] if not _shapes.is_empty() else []
	var drawn: MeshInstance3D = fx.get_child(fx.get_child_count() - 1) if fx.get_child_count() > 0 else null
	var plane := drawn.mesh as PlaneMesh if drawn != null else null
	assert_true(heavy.size() > 0 and heavy[4] > heavy[2] * 2.0, "P10 the heavy box is wider than it is long")
	assert_true(plane != null and plane.size.x >= heavy[4], "P10 its warning is drawn the full width (%.1f m plane, %.1f m box)" % [plane.size.x if plane else 0.0, heavy[4] if heavy.size() > 0 else 0.0])
	fx.queue_free()
	_clear(boss)


func test_p11_first_pair_slower() -> void:
	var boss := await _spawn_boss()
	var d := boss._nd()
	_place_commander(Vector3(0, 0, 6))
	boss.start_action(NecromancerBrain.PHANTOM_COMBO)
	var speeds := {}
	for i in 360:
		boss._physics_process(STEP)
		for hit in boss._phantom_live:
			speeds[int(hit.ghost)] = float(hit.speed)
		if speeds.size() >= 4:
			break
	# Phantoms 0 and 2 both swing LA1, 1 and 3 both LA2: the first pair's clip runs at 60%.
	assert_true(speeds.size() >= 4 and is_equal_approx(speeds[0], speeds[2] * d.combo_first_pair_speed)
			and is_equal_approx(speeds[1], speeds[3] * d.combo_first_pair_speed),
			"P11 the first pair plays at 40%% of the second pair's speed (%s)" % str(speeds))
	_clear(boss)


func test_p12_heavy_swings_slower() -> void:
	var d := NecromancerBossData.new()
	var steps := NecromancerRules.combo_schedule(d)
	var heavy_window: Vector2 = steps[4].window
	var light_window: Vector2 = steps[2].window
	var heavy_speed := NecromancerRules.clip_speed_for(heavy_window, d.combo_hit_lead) * float(steps[4].speed_mult)
	var light_speed := NecromancerRules.clip_speed_for(light_window, d.combo_hit_lead) * float(steps[2].speed_mult)
	var mid := (heavy_window.x + heavy_window.y) * 0.5
	assert_true(absf(mid / heavy_speed - (d.combo_hit_lead + d.combo_heavy_extra_lead)) < 0.001, "P12 the heavy strike lands 0.3 s later than the others'")
	assert_true(heavy_speed < light_speed, "P12 and swings slower than the second pair (%.2f vs %.2f)" % [heavy_speed, light_speed])


## The heavy phantom stands ahead of a running commander: the long side of its claw box lies square
## across the way the commander is going.
func test_p13_heavy_across_the_run() -> void:
	var boss := await _spawn_boss()
	_place_commander(Vector3(0, 0, 6))
	_commander.velocity = Vector3(5, 0, 0)
	_shapes.clear()
	boss.start_action(NecromancerBrain.PHANTOM_COMBO)
	for i in 400:
		boss._physics_process(STEP)
		if _shapes.size() >= 5:
			break
	_commander.velocity = Vector3.ZERO
	var heavy: Array = _shapes[4] if _shapes.size() >= 5 else []
	var fwd: Vector3 = heavy[1] if heavy.size() > 0 else Vector3.ZERO
	# The box is laid along forward; its width (the long side) is square to forward.
	assert_true(heavy.size() > 0 and absf(absf(fwd.dot(Vector3(1, 0, 0))) - 1.0) < 0.01 and heavy[4] > heavy[2],
			"P13 the long side of the heavy box lies square across the run (%s)" % str(fwd))
	for k in [1, 3]:
		var f: Vector3 = _shapes[k][1] if _shapes.size() > k else Vector3.ZERO
		assert_true(absf(absf(f.dot(Vector3(1, 0, 0))) - 1.0) < 0.01, "P13 so does the second hit of pair %d (%s)" % [(k + 1) / 2, str(f)])
	assert_true(_shapes.size() >= 5, "P13 five warnings")
	var phantoms := get_tree().get_nodes_in_group(&"necro_phantom")
	var last: Node3D = phantoms[phantoms.size() - 1] if not phantoms.is_empty() else null
	assert_true(last != null and last.global_position.x > _commander.global_position.x + 1.0
			and absf(last.global_position.z - _commander.global_position.z) < 0.5, "P13 standing ahead of the commander on its path")
	_clear(boss)


func _live_count(group: StringName) -> int:
	var n := 0
	for node in get_tree().get_nodes_in_group(group):
		if not node.is_queued_for_deletion():
			n += 1
	return n
