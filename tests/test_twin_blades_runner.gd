extends Node
## Run headless: godot --headless res://tests/test_twin_blades_runner.tscn
## Song Đao Phong Ba (id swift): a blade in each hand, swings that change hands and come half as fast again, a faster
## run and a harder push, and the last blow, which turns round with both blades out and sends four whirlwinds off along
## the diagonals. A whirlwind takes enemies along with it, but no boss, and lets them go at the end.

const COMMANDER := preload("res://entities/commander/commander.tscn")
const GRUNT := preload("res://entities/enemy/grunt.tscn")
const SWIFT := preload("res://data/weapons/swift.tres")
const LAST := 7
const STEP := 1.0 / 60.0
## Milliseconds the test waits for a swing to end before it calls that a failure.
const LONGEST_SWING := 3000

var _passed := 0
var _failed := 0


func _ready() -> void:
	var camera := Camera3D.new()
	add_child(camera)
	camera.look_at_from_position(Vector3(0, 12, 10), Vector3.ZERO)
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = WorldBoundaryShape3D.new()
	ground.add_child(shape)
	add_child(ground)
	await test_a_blade_in_each_hand()
	await test_swings_change_hands()
	await test_faster_and_harder()
	await test_last_blow_turns_round()
	await test_four_ways()
	await test_whirlwind_takes_enemies_along()
	print("TEST SUMMARY: %d PASSED, %d FAILED" % [_passed, _failed])
	get_tree().quit(1 if _failed > 0 else 0)


func assert_true(ok: bool, what: String) -> void:
	if ok:
		_passed += 1
		print("  [PASS] ", what)
	else:
		_failed += 1
		printerr("  [FAIL] ", what)


func _commander(sword: StringName = &"swift") -> CharacterBody3D:
	var commander: CharacterBody3D = COMMANDER.instantiate()
	add_child(commander)
	await get_tree().process_frame
	commander._apply_weapon(sword)
	commander.aim_dir = Vector3.FORWARD
	await get_tree().process_frame
	return commander


func _dummy(at: Vector3) -> Enemy:
	var enemy := GRUNT.instantiate() as Enemy
	add_child(enemy)
	enemy.global_position = at
	enemy.set_physics_process(false)
	enemy.set_process(false)
	enemy.spawn_grace = false
	enemy.is_in_spawn_zone = false
	enemy.health.max_hp = 100000
	enemy.health.hp = 100000
	return enemy


func _swing(commander: CharacterBody3D, hit: int, each_frame: Callable = Callable()) -> void:
	commander._start_attack(hit)
	var until := Time.get_ticks_msec() + LONGEST_SWING
	while Time.get_ticks_msec() < until and commander.is_attacking:
		await get_tree().process_frame
		if each_frame.is_valid():
			each_frame.call()


func test_a_blade_in_each_hand() -> void:
	print("\n[both hands]")
	var commander := await _commander()
	var fx: SwordFx = commander._sword_fx
	var hands: Array[String] = []
	for blade: SwordBlade in [fx.blade, fx.off_blade]:
		var at: Node = blade
		while at != null and not at is BoneAttachment3D:
			at = at.get_parent()
		hands.append(String((at as BoneAttachment3D).bone_name) if at != null else "-")
	assert_true(hands.size() == 2 and hands[0] != hands[1] and not "-" in hands, "There is a blade in each hand (%s)" % ", ".join(hands))
	commander._apply_weapon(&"sword_base")
	await get_tree().process_frame
	assert_true(commander._off_hand_model == null and commander.find_children("*", "SwordBlade", true, false).is_empty(), "Both are gone with the next sword")
	commander.free()


func test_swings_change_hands() -> void:
	print("\n[one hand at a time]")
	var commander := await _commander()
	var fx: SwordFx = commander._sword_fx
	var sides: Array[StringName] = []
	for hit in range(1, LAST):
		var near := {"right": 0.0, "left": 0.0}
		await _swing(commander, hit, func() -> void:
			var cut := fx.cut_now()
			if cut != null and cut.is_cutting():
				near.right += cut.edge_now().distance_to(fx.blade.tip())
				near.left += cut.edge_now().distance_to(fx.off_blade.tip()))
		sides.append(&"right" if near.right < near.left else &"left")
	var changes := true
	for i in range(1, sides.size()):
		changes = changes and sides[i] != sides[i - 1]
	assert_true(changes, "Each swing is the other hand's (%s)" % ", ".join(sides))
	var blows: Array[int] = [1]
	while blows[-1] != LAST and blows.size() < 9:
		blows.append(commander._hit_after(blows[-1]))
	assert_true(blows == [1, 2, 3, 4, 5, LAST], "Five of them, and the last blow is the sixth %s" % [blows])
	commander.free()


func test_faster_and_harder() -> void:
	print("\n[speed and push]")
	var seen: Dictionary[StringName, Dictionary] = {}
	for sword: StringName in [&"sword_base", &"swift"]:
		var commander := await _commander(sword)
		commander._start_attack(3)
		seen[sword] = {"swing": commander._attack_timer, "run": commander.get_stat(&"move_speed", 6.0), "push": commander._knockback_mult()}
		commander._end_attack()
		commander.free()
	assert_true(is_equal_approx(seen[&"sword_base"].swing / seen[&"swift"].swing, 1.3), "It swings 1.3 times as fast as the plain sword")
	assert_true(is_equal_approx(seen[&"swift"].run / seen[&"sword_base"].run, 1.3), "The commander runs 1.3 times as fast with it")
	assert_true(seen[&"swift"].push > seen[&"sword_base"].push, "and it throws enemies further back (x%.1f)" % seen[&"swift"].push)


func test_last_blow_turns_round() -> void:
	print("\n[last blow]")
	var commander := await _commander()
	var round_it: Array[Enemy] = []
	for i in commander.stats.sword_max_targets:
		round_it.append(_dummy(commander.global_position + Vector3.FORWARD.rotated(Vector3.UP, TAU * i / commander.stats.sword_max_targets) * 1.2))
	await get_tree().physics_frame
	await get_tree().physics_frame
	var fx: SwordFx = commander._sword_fx
	var both := [false]
	await _swing(commander, LAST, func() -> void:
		both[0] = both[0] or (fx._cut != null and fx._cut.is_cutting() and fx._left_cut != null and fx._left_cut.is_cutting()))
	assert_true(both[0], "Both blades cut in it")
	assert_true(round_it.all(func(enemy: Enemy) -> bool: return enemy.health.hp < enemy.health.max_hp), "It hits on every side")
	var storms := commander._sword_tornadoes as SwordTornadoes
	assert_true(storms != null and storms.is_out(), "and calls the whirlwinds up")
	for enemy in round_it:
		enemy.free()
	commander.free()


## Whirlwinds nobody but the test moves.
func _storms(commander: CharacterBody3D) -> SwordTornadoes:
	var storms := (load("res://art/vfx/twin_blades/twin_tornadoes.tscn") as PackedScene).instantiate() as SwordTornadoes
	commander.add_child(storms)
	storms.call_up(commander.global_position, Vector3.FORWARD, SWIFT, commander)
	storms.set_physics_process(false)
	return storms


func test_four_ways() -> void:
	print("\n[four whirlwinds]")
	var commander := await _commander()
	var storms := _storms(commander)
	var ways: Array[float] = []
	for run in storms._runs:
		ways.append(roundf(rad_to_deg(Vector3.FORWARD.signed_angle_to(run.way, Vector3.UP))))
	ways.sort()
	assert_true(ways == [-135.0, -45.0, 45.0, 135.0], "Four of them, on the diagonals of the way the commander looks %s" % [ways])
	var from := storms._runs.map(func(run: SwordTornadoes.Run) -> Vector3: return run.at)
	for i in 60:
		storms.tick(STEP)
	var gone: Array[float] = []
	for i in storms._runs.size():
		gone.append(storms._runs[i].at.distance_to(from[i]))
	assert_true(gone.size() == 4 and gone.all(func(way: float) -> bool: return way > 3.0 and is_equal_approx(way, gone[0])), "They leave the commander, all as fast (%.1f m in a second)" % gone[0])
	commander.free()


func test_whirlwind_takes_enemies_along() -> void:
	print("\n[taken along]")
	var commander := await _commander()
	var storms := _storms(commander)
	var way := storms._runs[0].way
	var caught := _dummy(way * 2.4)
	caught.set_physics_process(true)
	var boss := _dummy(storms._runs[1].way * 2.4)
	boss.data = BossData.new()
	var beside := _dummy(Vector3.FORWARD * 6.0)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var stood := caught.global_position
	var held := false
	var time: float = SWIFT.get_param(&"tornado_time")
	for i in roundi(time / STEP):
		await get_tree().physics_frame
		storms.tick(STEP)
		held = held or caught in storms.held()
	var went := caught.global_position - stood
	assert_true(held and went.dot(way) > 2.5, "An enemy in its way is taken along (%.1f m)" % went.dot(way))
	assert_true(boss.global_position.is_equal_approx(storms.global_position + Vector3(boss.global_position.x, 0, boss.global_position.z)) and not boss in storms.held(), "A boss is not")
	assert_true(not beside in storms.held(), "nor one that stands beside")
	assert_true(caught.health.hp == caught.health.max_hp, "Being carried does not hurt")
	for i in 120:
		await get_tree().physics_frame
		storms.tick(STEP)
	assert_true(not storms.is_out() and storms.held().is_empty(), "Then they burst and let go")
	var let := caught.global_position
	for i in 20:
		await get_tree().physics_frame
	assert_true(caught.global_position.distance_to(let) < 1.5, "and the enemy stays about where it was dropped")
	for enemy: Enemy in [caught, boss, beside]:
		enemy.free()
	commander.free()
