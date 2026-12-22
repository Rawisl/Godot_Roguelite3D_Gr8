extends DemonBossTest
## The moves of the Chained Dragon on the real level; what single moves add is in test_chained_dragon_moves_runner, its
## chain and stages in test_chained_dragon_fight_runner, its own mind in test_chained_dragon_alone_runner:
## - every move shows on the ground before it hurts, hurts who stays, misses who leaves, and leaves nothing of itself
##   when it is cut short or the dragon dies

## Move -> [metres to the commander, stage it is played in].
const MOVES: Dictionary[StringName, Array] = {
	&"chain_lunge": [6.0, 1], &"chain_sweep": [4.0, 1], &"binding_breath": [6.0, 1], &"chain_stakes": [6.0, 1],
	&"chain_hook": [7.0, 1], &"rush": [7.0, 2], &"dive": [7.0, 3], &"free_roar": [4.0, 3],
}
const HOME_DEG := 79.0

var marks := 0


func run() -> void:
	EventBus.telegraph_started.connect(func(_k: StringName, _p: Vector3, _r: float, _t: float) -> void: marks += 1)
	EventBus.melee_telegraph_started.connect(
			func(_k: StringName, _o: Vector3, _w: Vector3, _r: float, _a: float, _b: float, _t: float) -> void: marks += 1)
	for id in MOVES:
		await test_move(id)


## The dragon in place in a stage, its chains broken as they are by then, with the commander so many metres further
## along the crossway. It makes no move of its own.
func _meet(metres: float, stage: int = 1) -> ChainedDragon:
	await put_commander(at(30.0, HOME_DEG + rad_to_deg(metres / 30.0)))
	commander.status.clear()
	var boss := spawn_boss(&"chained_dragon", at(30.0, HOME_DEG)) as ChainedDragon
	boss.stage = stage
	boss.legs_free = stage >= 2
	boss.wings_free = stage >= 3
	boss._mode_left = 100000.0
	# Its model stands still in the headless run: the way it looks is what the moves are aimed by.
	boss.face(commander.global_position)
	return boss


func wait(seconds: float) -> void:
	await until(func() -> bool: return false, seconds)


## Nothing the dragon made is left but its anchor.
func _nothing_left(boss: ChainedDragon = null) -> bool:
	var anchors := 0 if boss == null or boss.legs_free else 1
	# The anchor carries two chains.
	return left("DemonPool").is_empty() and left("DragonCage").is_empty() and left("DragonBonds").is_empty() \
			and left("DragonLinks").size() == anchors * 2 and left("DragonTether").size() == anchors \
			and left("DemonProp").filter(func(prop: DemonProp) -> bool: return not prop.is_dead).is_empty()


func test_move(id: StringName) -> void:
	var metres: float = MOVES[id][0]
	var in_stage: int = MOVES[id][1]
	var boss := await _meet(metres, in_stage)
	var m := boss.boss().find_move(id)
	marks = 0
	var hp: int = commander.health.hp
	boss.start_move(m, commander)
	assert_true(marks > 0 and commander.health.hp == hp, "%s: shows on the ground first" % id)
	await until(func() -> bool: return boss.move_time > m.windup * 0.85, 4.0)
	assert_true(commander.health.hp == hp, "%s: hurts nobody while it winds up" % id)
	await until(func() -> bool: return boss.move == null, 15.0)
	assert_true(boss.move == null and commander.health.hp < hp, "%s: hurts who stays" % id)
	await clean()

	boss = await _meet(metres, in_stage)
	hp = commander.health.hp
	boss.start_move(m, commander)
	await until(func() -> bool: return boss.move_time > m.windup * 0.3, 4.0)
	commander.global_position = at(30.0, HOME_DEG + 90.0)
	await until(func() -> bool:
		if id == &"free_roar":
			# It follows: whoever keeps running gets away.
			commander.global_position = at(30.0, HOME_DEG + 90.0 + boss.move_time * 11.0) + Vector3.UP * 0.05
		return boss.move == null, 15.0)
	assert_true(boss.move == null and commander.health.hp == hp, "%s: misses who leaves" % id)
	await clean()

	for moment: float in [m.windup * 0.6, m.windup + 0.2]:
		boss = await _meet(metres, in_stage)
		boss.start_move(m, commander)
		await until(func() -> bool: return boss.move_time > moment, 4.0)
		boss._rest = 100000.0
		boss.stop_attack_sequence()
		boss._rest = 100000.0
		await frames(3)
		hp = commander.health.hp
		assert_true(_nothing_left(boss) and boss.lift == 0.0 and boss.move == null and boss.collision_layer != 0,
				"%s: cut short after %.1f s it leaves nothing" % [id, moment])
		await wait(0.9)
		assert_true(commander.health.hp == hp and _nothing_left(boss), "%s: and nothing comes after" % id)
		await clean()

	boss = await _meet(metres, in_stage)
	boss.start_move(m, commander)
	await until(func() -> bool: return boss.move_time > m.windup + 0.2, 4.0)
	boss.kill_as_commander()
	await frames(3)
	hp = commander.health.hp
	assert_true(_nothing_left(), "%s: gone with the dragon, its anchor too" % id)
	await wait(0.6)
	assert_true(commander.health.hp == hp, "%s: a dead dragon hurts nobody" % id)
	await clean()
