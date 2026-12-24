extends DemonBossTest
## The blows of the Shadow Dragon on the real level; its copies, its eclipse and the rest of its fight are in
## test_shadow_dragon_fight_runner:
## - every blow shows on the ground before it hurts, hurts who stays, misses who leaves, and leaves nothing of itself
##   when it is cut short or the dragon dies

## Move -> metres to the commander.
const MOVES: Dictionary[StringName, float] = {
	&"shadow_bite": 3.0, &"shadow_sink": 6.0, &"void_breath": 10.0, &"sky_breath": 4.0, &"night_veil": 4.0, &"shadow_hands": 6.0,
	&"rend": 6.0, &"shadow_dash": 5.0,
}
const HOME_DEG := 79.0

var marks := 0


func run() -> void:
	EventBus.telegraph_started.connect(func(_k: StringName, _p: Vector3, _r: float, _t: float) -> void: marks += 1)
	EventBus.melee_telegraph_started.connect(
			func(_k: StringName, _o: Vector3, _w: Vector3, _r: float, _a: float, _b: float, _t: float) -> void: marks += 1)
	for id in MOVES:
		await test_blow(id)
		await test_cut(id)


## The dragon in place, with the commander so many metres further along the crossway.
func _meet(metres: float) -> ShadowDragon:
	await put_commander(at(31.0, HOME_DEG))
	commander.status.clear()
	return spawn_boss(&"shadow_dragon", at(31.0, HOME_DEG + rad_to_deg(metres / 31.0))) as ShadowDragon


func wait(seconds: float) -> void:
	await until(func() -> bool: return false, seconds)


## Game seconds into a move at which it strikes.
func _hits_at(boss: ShadowDragon, m: DemonBossMove) -> float:
	return boss.own().melt_time + m.duration if m.id == &"shadow_sink" else m.windup


func _nothing_left(boss: ShadowDragon) -> bool:
	return left("DemonPool").is_empty() and left("ShadowStain").is_empty() and left("ShadowHand").is_empty() \
			and boss.placed().is_empty()


func _stands(boss: ShadowDragon) -> bool:
	return not boss.sunk and boss.visible and boss.lift == 0.0 and boss.collision_layer != 0 and boss.can_be_targeted()


func test_blow(id: StringName) -> void:
	var boss := await _meet(MOVES[id])
	var m := boss.boss().find_move(id)
	var hit_time := _hits_at(boss, m)
	marks = 0
	var hp: int = commander.health.hp
	boss.start_move(m, commander)
	await until(func() -> bool: return boss.move_time > hit_time - m.windup * 0.8, 6.0)
	assert_true(marks > 0 and commander.health.hp == hp, "%s: shows on the ground first" % id)
	await until(func() -> bool: return boss.move_time > hit_time - 0.1, 4.0)
	assert_true(commander.health.hp == hp, "%s: hurts nobody while it winds up" % id)
	await until(func() -> bool: return boss.move == null, 15.0)
	assert_true(boss.move == null and commander.health.hp < hp and _stands(boss), "%s: hurts who stays" % id)
	await clean()

	boss = await _meet(MOVES[id])
	hp = commander.health.hp
	boss.start_move(m, commander)
	await until(func() -> bool: return boss.move_time > hit_time - m.windup * 0.7, 6.0)
	commander.global_position = at(31.0, HOME_DEG - 60.0)
	await until(func() -> bool: return boss.move == null, 15.0)
	assert_true(boss.move == null and commander.health.hp == hp, "%s: misses who leaves" % id)
	await clean()


func test_cut(id: StringName) -> void:
	var boss := await _meet(MOVES[id])
	var m := boss.boss().find_move(id)
	var hit_time := _hits_at(boss, m)
	var moments: Array[float] = [m.windup * 0.4, hit_time - 0.3, hit_time + 0.3]
	for moment in moments:
		boss.start_move(m, commander)
		await until(func() -> bool: return boss.move_time > moment, 6.0)
		boss.stop_attack_sequence()
		await frames(2)
		var hp: int = commander.health.hp
		assert_true(_nothing_left(boss) and _stands(boss) and boss.move == null, "%s: cut short after %.1f s it leaves nothing" % [id, moment])
		await wait(0.8)
		assert_true(commander.health.hp == hp and _nothing_left(boss), "%s: and nothing comes after" % id)
		await clean()
		boss = await _meet(MOVES[id])
	boss.start_move(m, commander)
	await until(func() -> bool: return boss.move_time > hit_time + 0.3, 6.0)
	boss.kill_as_commander()
	await frames(3)
	var hp: int = commander.health.hp
	assert_true(boss.is_dead and boss.visible and _nothing_left(boss), "%s: gone with the dragon" % id)
	await wait(0.6)
	assert_true(commander.health.hp == hp and commander.status.strength(StatusComponent.SLOW) < 0.9, "%s: a dead dragon hurts nobody" % id)
	await clean()
