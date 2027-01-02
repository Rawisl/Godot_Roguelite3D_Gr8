extends Node
## Runner for the Inferno's bosses (levels/inferno/bosses): every move of every boss runs to its end,
## hurts a commander that stands in it, and each one's own rule holds.
## Runs on physics ticks; add --fixed-fps 60 to run it faster than real time. -- <boss id> runs one alone.

const PREVIEW := preload("res://levels/inferno/enemies/preview/inferno_enemy_preview.tscn")
const InfernoGame := preload("res://levels/inferno/inferno_game.gd")
const GATE := Vector3(33.0, 0.0, -15.0)
## Boss -> its moves: [name, metres to the commander, whether one that stands still is hurt].
const MOVES := {
	&"vac_lua": [[&"nen", 2.4, true], [&"nap_lo", 3.0, false], [&"nung_dat", 5.0, true], [&"no_lo", 5.0, true]],
	&"hoa_son": [[&"quat_tay", 3.5, true], [&"gia_dat", 3.2, true], [&"phun_trao", 8.0, true], [&"ngoi_no", 6.0, true]],
	&"thiet_quyen": [[&"nen_thanh", 2.9, true], [&"de_bua", 3.4, true], [&"dong_dinh", 2.9, true],
			[&"quyen_trang", 6.0, true], [&"tom_thieu", 3.5, true]],
	&"xich_kiem": [[&"chem_kiem", 3.0, true], [&"bo_kiem", 3.5, true], [&"dam_dat", 5.0, true], [&"cam_kiem", 2.8, true]],
	&"tan_ky": [[&"quet_co", 3.5, true], [&"dam_co", 4.0, true], [&"goi_loc", 8.0, true], [&"nhay_bo", 7.0, true]],
}

var passes := 0
var fails := 0
var bench: Node
var hero: Node3D


func _ready() -> void:
	bench = PREVIEW.instantiate()
	add_child(bench)
	await _frames(30)
	bench.auto = false
	hero = get_tree().get_first_node_in_group(&"commander")
	var asked := OS.get_cmdline_user_args()
	for id: StringName in MOVES:
		if asked.is_empty() or String(id) in asked:
			await test_moves(id)
			await test_fight(id)
			await call("test_" + id)
	if asked.is_empty() or "leaving" in asked:
		await test_leaving()
	print("TEST SUMMARY: %d PASSED, %d FAILED" % [passes, fails])
	get_tree().quit(0 if fails == 0 else 1)


## A run is left in the middle of a move. The wait for its next moment has no frame to wait for then: an exported game
## never came out of it. Out of the tree it stands still, and goes on should it come back.
func test_leaving() -> void:
	print("\n[CASE] a boss leaves the tree in the middle of a move")
	var stage: Node3D = preload("res://levels/inferno/bosses/boss_stage.gd").new()
	stage.set_process(false)
	add_child(stage)
	var ends: Array[bool] = []
	var wait := func() -> void: ends.append(await stage._until(1.0))
	wait.call()
	await _frames(2)
	remove_child(stage)
	await _frames(3)
	check(ends.is_empty(), "Out of the tree the wait neither ends nor goes round")
	stage._time = 2.0
	add_child(stage)
	await _frames(3)
	check(ends == [true], "Back in it, the move goes on %s" % [ends])
	# On a player's machine in co-op the wait for the server's word is such a loop too.
	stage.is_copy = true
	var told: Array = []
	var ask := func() -> void: told.append(await stage._came_to("struck"))
	ask.call()
	remove_child(stage)
	await _frames(3)
	check(told.is_empty(), "Out of the tree the wait for the server stands still as well")
	stage._outcomes["struck"] = 7
	add_child(stage)
	await _frames(3)
	check(told == [7], "and ends with its word once back %s" % [told])
	stage.queue_free()


func check(cond: bool, what: String) -> void:
	if cond:
		passes += 1
		print("  [PASS] %s" % what)
	else:
		fails += 1
		print("  [FAIL] %s" % what)


func _frames(count: int) -> void:
	for i in count:
		get_tree().paused = false
		await get_tree().physics_frame


func _until(done: Callable, seconds: float) -> bool:
	for i in ceili(seconds * Engine.physics_ticks_per_second):
		if done.call():
			return true
		await _frames(1)
	return done.call()


## A boss of a wave, the commander so many metres before it. Its mind rests until _wake.
func _put(id: StringName, distance: float, wave := 9) -> Enemy:
	bench._clear()
	await _frames(3)
	bench._place_commander(Vector3(distance, 0, 0))
	hero.health.max_hp = 100000
	hero.health.hp = 100000
	var boss := InfernoGame.BOSSES[id].instantiate() as Enemy
	boss.apply_wave_scale(1.0, 1.0, 1.0, wave)
	# In by a gate, as WaveManager puts it: its effects must not count from there.
	boss.position = GATE
	bench._units.add_child(boss)
	boss.global_position = Vector3.ZERO
	boss.spawn_grace = false
	boss.is_in_spawn_zone = false
	boss.change_state(Enums.EnemyState.ADVANCE)
	boss._gap = 1000.0
	Enemy.invalidate_node_cache()
	await _frames(3)
	bench._place_commander(Vector3(distance, 0, 0))
	return boss


func _run(boss: Enemy, move: StringName, seconds := 20.0) -> bool:
	boss._gap = 0.0
	boss.start_move(move, hero)
	boss._gap = 1000.0
	return await _until(func() -> bool: return boss.move == &"", seconds)


func test_moves(id: StringName) -> void:
	var fresh := await _put(id, 5.0)
	check(fresh.moves.global_transform.is_equal_approx(Transform3D.IDENTITY), "%s: its effects show where it fights, not at its gate" % id)
	for entry: Array in MOVES[id]:
		var boss := await _put(id, entry[1])
		var before: int = hero.health.hp
		var ended := await _run(boss, entry[0])
		check(ended and boss.anim_player.is_playing(), "%s: %s runs to its end" % [id, entry[0]])
		var lost: int = before - hero.health.hp
		if entry[2]:
			check(lost > 0, "%s: %s hurts one who stands in it (%d)" % [id, entry[0], lost])
		check(not hero.is_grabbed(), "%s: %s leaves the commander free" % [id, entry[0]])
		# From too far off it touches nobody.
		if entry[2] and entry[0] not in [&"ngoi_no", &"goi_loc", &"nung_dat", &"phun_trao", &"nhay_bo", &"dam_dat", &"quyen_trang"]:
			boss = await _put(id, 13.0)
			before = hero.health.hp
			await _run(boss, entry[0])
			check(hero.health.hp == before, "%s: %s misses one far off" % [id, entry[0]])
		# Cut short, it lets go of everything.
		boss = await _put(id, entry[1])
		boss.start_move(entry[0], hero)
		await _frames(90)
		boss.stop_attack_sequence()
		await _frames(5)
		check(boss.move == &"" and not boss.moves.running and not hero.is_grabbed(), "%s: %s can be cut short" % [id, entry[0]])


## Left to itself it fights with more than one move, breaks its armour, and dies.
func test_fight(id: StringName) -> void:
	var boss := await _put(id, 6.0, 9)
	boss._gap = 0.0
	var seen := {}
	for i in 60 * 40:
		if boss.move != &"":
			seen[boss.move] = true
		elif boss._flat_distance(hero.global_position) > 5.5:
			# Thrown off, the commander comes back for more: out of its sight it would go for the Fortress.
			bench._place_commander(boss.global_position + Vector3(4.0, 0, 0))
		await _frames(1)
	check(seen.size() >= 3, "%s: fights with %s" % [id, ", ".join(PackedStringArray(seen.keys()))])
	boss.take_damage(DamageInfo.new(boss.current_armor_hp * 20, Enums.DamageType.PHYSICAL, hero))
	check(boss.current_phase == Enums.BossPhase.TRANSITION and boss.move == &"", "%s: its armour breaks" % id)
	check(await _until(func() -> bool: return boss.current_phase == Enums.BossPhase.EXPOSED, 4.0), "%s: and it fights on" % id)
	boss.take_damage(DamageInfo.new(boss.current_core_hp * 20, Enums.DamageType.PHYSICAL, hero))
	check(boss.is_dead, "%s: dies" % id)
	await _frames(60)
	check(not hero.is_grabbed(), "%s: leaves nothing behind" % id)
	await _frames(240)
	check(not is_instance_valid(boss), "%s: its body goes" % id)


func test_vac_lua() -> void:
	var boss := await _put(&"vac_lua", 14.0)
	await _run(boss, &"nap_lo")
	check(boss.moves.heat == 3, "vac_lua: fed in peace its furnace fills (%d)" % boss.moves.heat)
	check(boss.moves.must(5.0) == &"no_lo", "vac_lua: and it wants to go off")
	var before: int = hero.health.hp
	boss = await _put(&"vac_lua", 5.0)
	boss.moves.heat = 3
	boss.start_move(&"no_lo", hero)
	await _until(func() -> bool: return boss.moves._time > 1.8, 3.0)
	before = hero.health.hp
	hero.global_position = boss.moves._spot(0, -2.0)
	await _until(func() -> bool: return boss.move == &"", 8.0)
	check(hero.health.hp == before, "vac_lua: behind it the blast does not reach")
	boss = await _put(&"vac_lua", 14.0)
	boss.start_move(&"nap_lo", hero)
	await _frames(20)
	for slime: Enemy in get_tree().get_nodes_in_group(&"enemy"):
		if slime.data.id == &"fire_slime":
			slime.take_damage(DamageInfo.new(9999, Enums.DamageType.PHYSICAL, hero))
	await _until(func() -> bool: return boss.move == &"", 8.0)
	check(boss.moves.heat <= 2, "vac_lua: slimes killed on the way do not feed it (%d)" % boss.moves.heat)


func test_hoa_son() -> void:
	# The fuse, led out and back to its feet.
	var boss := await _put(&"hoa_son", 3.0)
	boss.start_move(&"ngoi_no", hero)
	var blown := false
	for i in 60 * 14:
		var t: float = boss.moves._time
		var out := 3.0 + 6.0 * clampf((t - 1.4) / 2.0, 0.0, 1.0) - 6.6 * clampf((t - 3.6) / 2.2, 0.0, 1.0)
		hero.global_position = Vector3(out, hero.global_position.y, 0.0) if t > 1.4 else hero.global_position
		if boss.moves.open:
			blown = true
		if boss.move == &"":
			break
		await _frames(1)
	check(blown, "hoa_son: the fuse led back to its feet sets it off and leaves it open")


func test_thiet_quyen() -> void:
	# Struck enough while the commander is nailed down, it drops the second blow.
	var boss := await _put(&"thiet_quyen", 2.9)
	boss.start_move(&"dong_dinh", hero)
	await _until(func() -> bool: return boss.moves._pin != null, 4.0)
	check(boss.moves._pin != null, "thiet_quyen: the first blow nails the commander down")
	var before: int = hero.health.hp
	boss.take_damage(DamageInfo.new(120, Enums.DamageType.PHYSICAL, hero))
	await _until(func() -> bool: return boss.move == &"", 8.0)
	check(hero.health.hp == before, "thiet_quyen: hurt in time it spares the second")
	# Its grab: held, there is no breaking free; missed, it lies open.
	boss = await _put(&"thiet_quyen", 3.5)
	boss.start_move(&"tom_thieu", hero)
	check(await _until(func() -> bool: return hero.is_grabbed(), 2.0), "thiet_quyen: the grab takes hold")
	await _until(func() -> bool: return not hero.is_grabbed(), 4.0)
	check(boss.moves._time > 3.0, "thiet_quyen: and lets go only when it throws")
	boss = await _put(&"thiet_quyen", 12.0)
	boss.start_move(&"tom_thieu", hero)
	await _until(func() -> bool: return boss.moves.open, 4.0)
	check(boss.moves.open and boss.get_taken_mult() > 1.2, "thiet_quyen: a missed grab leaves it open")


func test_xich_kiem() -> void:
	var boss := await _put(&"xich_kiem", 9.0)
	var before: int = hero.health.hp
	boss.start_move(&"cam_kiem", hero)
	await _until(func() -> bool: return boss.moves.open, 8.0)
	check(boss.moves.open and hero.health.hp == before, "xich_kiem: the storm over, it is open to one who kept off")


func test_tan_ky() -> void:
	var boss := await _put(&"tan_ky", 6.0)
	check(boss.moves.must(6.0) == &"trieu_quan", "tan_ky: calls its knights up first")
	await _run(boss, &"trieu_quan")
	var knights: Array = boss.moves._knights
	check(knights.size() == 2, "tan_ky: two knights stand up")
	check(boss.moves.must(6.0) == &"", "tan_ky: and only once")
	for knight: Enemy in knights:
		knight.take_damage(DamageInfo.new(99999, Enums.DamageType.PHYSICAL, hero))
	await _frames(5)
	check(boss.moves.must(6.0) == &"co_tan", "tan_ky: both down, it tears its helmet off")
	await _run(boss, &"co_tan")
	check(boss.moves.raging and boss.moves.tempo > 1.0, "tan_ky: and fights on faster")
	check(boss.moves._bones.get_bone_pose_scale(boss.moves._bones.find_bone("helm")).x < 0.1, "tan_ky: bareheaded")
