extends DemonBossTest
## The moves of the Black Dragon on the real level; the rest of its fight is in test_black_dragon_fight_runner:
## - every move shows on the ground before it hurts, hurts who stays, misses who leaves, and leaves nothing of itself
##   when it is cut short or the dragon dies

## Move -> metres to the commander.
const MOVES: Dictionary[StringName, float] = {
	&"claw": 3.0, &"tail": 3.0, &"black_breath": 8.0, &"fire_nova": 4.0, &"fire_sweep": 4.0, &"fire_orbs": 7.0, &"wing_beat": 4.0,
	&"landing": 7.0, &"dark_roar": 5.0, &"bite": 3.0, &"fire_rain": 5.0, &"chase_fire": 6.0,
}
const HOME_DEG := 79.0

var marks := 0


func run() -> void:
	# Its hit stops would write over the pace of until(); test_black_dragon_feel_runner is about them.
	TimeManager._stop_ready_at = INF
	# Its own waves would come in the middle of a long run.
	waves.process_mode = Node.PROCESS_MODE_DISABLED
	EventBus.telegraph_started.connect(func(_k: StringName, _p: Vector3, _r: float, _t: float) -> void: marks += 1)
	EventBus.melee_telegraph_started.connect(
			func(_k: StringName, _o: Vector3, _w: Vector3, _r: float, _a: float, _b: float, _t: float) -> void: marks += 1)
	for id in MOVES:
		await test_move(id)


func _spot() -> Vector3:
	return at(30.0, HOME_DEG)


## The dragon in place, with the commander so many metres further along the crossway.
func _meet(metres: float, notches: int = 0) -> BlackDragon:
	await put_commander(at(30.0, HOME_DEG + rad_to_deg(metres / 30.0)))
	commander.status.clear()
	return spawn_boss(&"black_dragon", _spot(), true, notches) as BlackDragon


func wait(seconds: float) -> void:
	await until(func() -> bool: return false, seconds)


func _nothing_left() -> bool:
	return left("DemonPool").is_empty() and left("DemonMeteor").is_empty()


func test_move(id: StringName) -> void:
	var boss := await _meet(MOVES[id])
	var m := boss.boss().find_move(id)
	assert_true(m != null, "%s: is one of its moves" % id)
	if m == null:
		return
	marks = 0
	var hp: int = commander.health.hp
	boss.start_move(m, commander)
	assert_true(marks > 0 and commander.health.hp == hp, "%s: shows on the ground first" % id)
	await until(func() -> bool: return boss.move_time > m.windup * 0.85, 4.0)
	assert_true(commander.health.hp == hp, "%s: hurts nobody while it winds up" % id)
	await until(func() -> bool: return boss.move == null, 15.0)
	assert_true(boss.move == null and commander.health.hp < hp, "%s: hurts who stays" % id)
	await clean()

	boss = await _meet(MOVES[id])
	hp = commander.health.hp
	boss.start_move(m, commander)
	await until(func() -> bool: return boss.move_time > m.windup * 0.3, 4.0)
	commander.global_position = at(30.0, HOME_DEG + 90.0)
	if id == &"fire_rain" or id == &"chase_fire":
		# These two follow: whoever keeps running at walking pace gets away.
		var turned := [HOME_DEG + 90.0]
		await until(func() -> bool:
			turned[0] += rad_to_deg(6.0 * get_physics_process_delta_time() / 30.0)
			commander.global_position = at(30.0, turned[0]) + Vector3.UP * 0.05
			return boss.move == null, 15.0)
	else:
		await until(func() -> bool: return boss.move == null, 15.0)
	assert_true(boss.move == null and commander.health.hp == hp, "%s: misses who leaves" % id)
	await clean()

	for moment: float in [m.windup * 0.6, m.windup + 0.4]:
		boss = await _meet(MOVES[id])
		boss.start_move(m, commander)
		await until(func() -> bool: return boss.move_time > moment, 4.0)
		boss.stop_attack_sequence()
		await frames(2)
		hp = commander.health.hp
		assert_true(_nothing_left() and boss.lift == 0.0 and boss.move == null, "%s: cut short after %.1f s it leaves nothing" % [id, moment])
		await wait(0.9)
		assert_true(commander.health.hp == hp and _nothing_left(), "%s: and nothing comes after" % id)
		await clean()

	boss = await _meet(MOVES[id])
	boss.start_move(m, commander)
	await until(func() -> bool: return boss.move_time > m.windup + 0.4, 4.0)
	boss.kill_as_commander()
	await frames(3)
	hp = commander.health.hp
	assert_true(_nothing_left(), "%s: gone with the dragon" % id)
	await wait(0.6)
	assert_true(commander.health.hp == hp, "%s: a dead dragon hurts nobody" % id)
	await clean()
