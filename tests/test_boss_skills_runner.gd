extends Node
## The moves only one boss of the main map has: the Gatebreaker's stakes (wave 3), the White
## Bone's grab (wave 6), the Iron Wall's march (wave 9), the Stinger's tail (wave 12), the Butcher's
## axe rally (wave 15) and the Night Blade's hunt (wave 18).
##   godot --headless --fixed-fps 60 --path . res://tests/test_boss_skills_runner.tscn

const MemorySave := preload("res://tests/memory_save.gd")
const BULWARK := preload("res://entities/enemy/bulwark.tscn")
const CENTIPEDE := preload("res://entities/enemy/skeletal_centipede.tscn")
const STEP := 1.0 / 60.0
## A run draws its bosses; this one has each of them, on a wave of its own.
const WAVES: Dictionary[int, StringName] = {3: &"gatebreaker", 6: &"white_bone", 9: &"iron_wall", 12: &"stinger", 15: &"butcher", 18: &"night_blade"}

var passed := 0
var failed := 0


class Commander extends Node3D:
	var is_dodging := false
	var is_dead := false
	var taken := 0
	var velocity := Vector3.ZERO
	var holder: Node
	var flung := Vector3.ZERO
	var shove := Vector3.ZERO
	var is_attacking := false
	var is_using_skill := false
	var aim := Vector3.ZERO

	func swing_direction() -> Vector3:
		return aim if is_attacking else Vector3.ZERO

	func pushed_velocity() -> Vector3:
		return shove

	func grab(by: Node) -> bool:
		if is_dodging or holder != null:
			return false
		holder = by
		return true

	func release_grab(fling := Vector3.ZERO) -> void:
		holder = null
		flung = fling

	func _init() -> void:
		add_to_group(&"commander")
		var hurt := Area3D.new()
		hurt.name = &"HurtBox"
		hurt.collision_layer = HitboxQuery.COMMANDER_HURT_LAYER
		hurt.collision_mask = 0
		hurt.monitoring = false
		var capsule := CapsuleShape3D.new()
		capsule.radius = 0.4
		capsule.height = 1.8
		var shape := CollisionShape3D.new()
		shape.shape = capsule
		shape.position = Vector3(0, 0.9, 0)
		hurt.add_child(shape)
		add_child(hurt)

	func take_damage(info: DamageInfo) -> void:
		taken += info.amount

	func apply_slow_status() -> void:
		pass

	func go(to: Vector3) -> void:
		global_position = to
		(get_node(^"HurtBox") as Node3D).force_update_transform()


func check(ok: bool, what: String) -> void:
	if ok:
		passed += 1
		print("  [PASS] ", what)
	else:
		failed += 1
		printerr("  [FAIL] ", what)


func _ready() -> void:
	TimeManager.reset()
	MemorySave.use()
	var manager := WaveManager.new()
	manager.fixed_bosses = WAVES
	manager.process_mode = Node.PROCESS_MODE_DISABLED
	# Beside this node: a test clears its own children.
	get_tree().root.add_child.call_deferred(manager)
	await get_tree().process_frame
	await _test_throw()
	await _test_hammer()
	await _test_lead()
	await _test_echo()
	await _test_broken_stake()
	await _test_chain()
	await _test_cleanup()
	await _test_ai_stakes()
	await _test_sting()
	await _test_sweep()
	await _test_drag()
	await _test_mark()
	await _test_grab_pick()
	await _test_grab_catch()
	await _test_grab_dodge()
	await _test_grab_held()
	await _test_grab_end()
	await _test_grab_commander()
	await _test_march()
	await _test_stance()
	await _test_slam()
	await _test_march_end()
	await _test_rally_won()
	await _test_rally_spam()
	await _test_rally_missed()
	await _test_rally_cut()
	await _test_gore_missed()
	await _test_gore_lured()
	await _test_gore_cut()
	await _test_tremor()
	await _test_ai_hands_back()
	await _test_hunt_still()
	await _test_hunt_heard()
	await _test_hunt_end()
	print("TEST SUMMARY: %d PASSED, %d FAILED" % [passed, failed])
	get_tree().quit(1 if failed > 0 else 0)


func _bulwark(cmd_at: Vector3, wave := 3) -> Array:
	var cmd := Commander.new()
	cmd.position = cmd_at
	add_child(cmd)
	var boss := BULWARK.instantiate() as Bulwark
	boss.spawn_wave = wave
	add_child(boss)
	boss.set_process(false)
	boss.set_physics_process(false)
	boss.spawn_grace = false
	boss.is_in_spawn_zone = false
	await get_tree().physics_frame
	return [boss, cmd]


func _end(nodes: Array) -> void:
	for node: Node in nodes:
		if is_instance_valid(node):
			node.free()
	for node in get_children():
		node.queue_free()
	await get_tree().physics_frame


func _run(boss: Bulwark, seconds: float) -> void:
	for i in ceili(seconds / STEP):
		boss._process(STEP)


func _until(boss: Bulwark, done: Callable, limit := 6.0) -> bool:
	for i in ceili(limit / STEP):
		if done.call():
			return true
		boss._process(STEP)
	return done.call()


func _plant(boss: Bulwark, cmd: Commander, at: Vector3) -> SiegeStake:
	cmd.go(at)
	# Put there, not running there.
	boss._stakes._seen = Vector3.INF
	boss._stakes._run = Vector3.ZERO
	boss.play_stake_throw()
	_until(boss, func() -> bool: return not boss.is_swinging())
	return boss._stakes.standing.back()


func _shown(boss: Bulwark) -> int:
	return boss._gear._stakes.filter(func(stake: Node3D) -> bool: return stake.visible).size()


func _test_throw() -> void:
	print("[1] The Gatebreaker throws a stake")
	var pair: Array = await _bulwark(Vector3(0, 0, 7))
	var boss: Bulwark = pair[0]
	var cmd: Commander = pair[1]
	var d := boss.data as BossData
	check(boss.style == Bulwark.Style.MACE and _shown(boss) == 3, "Three stakes can come off his back")
	var warned: Array[Vector3] = []
	var hear := func(_kind: StringName, at: Vector3, _radius: float, _time: float) -> void: warned.append(at)
	EventBus.telegraph_started.connect(hear)
	boss.play_stake_throw()
	_until(boss, func() -> bool: return not warned.is_empty())
	EventBus.telegraph_started.disconnect(hear)
	check(warned.size() == 1 and warned[0].distance_to(cmd.global_position) < 0.1, "The ring is drawn at the commander")
	_run(boss, 0.1)
	check(_shown(boss) == 2 and cmd.taken == 0, "The stake leaves his back before anything lands")
	_until(boss, func() -> bool: return not boss.is_swinging())
	check(cmd.taken > 0, "Standing in the ring hurts (%d)" % cmd.taken)
	var standing := boss._stakes.standing
	check(standing.size() == 1 and standing[0].global_position.distance_to(warned[0]) < 0.1, "The stake stands where the ring was")
	check(standing[0].is_in_group(&"enemy") and standing[0].can_be_targeted() or standing[0].is_in_spawn_zone, "It can be hit")
	check(standing[0].health.max_hp == maxi(roundi(boss.health.max_hp * d.stake_hp), 40), "Its health is a share of his (%d)" % standing[0].health.max_hp)
	var before := cmd.taken
	cmd.go(Vector3(5, 0, 5))
	boss.play_stake_throw()
	_until(boss, func() -> bool: return boss._stakes._locked)
	cmd.go(Vector3(-5, 0, 5))
	_until(boss, func() -> bool: return not boss.is_swinging())
	check(cmd.taken == before, "Out of the ring it does not hurt")
	_plant(boss, cmd, Vector3(0, 0, -6))
	check(_shown(boss) == 0 and standing.size() == 3, "Three thrown: none on his back")
	boss.play_stake_throw()
	check(not boss.is_swinging(), "There is no fourth")
	boss.play_stake_throw()
	await _end(pair)


func _test_hammer() -> void:
	print("[2] He hammers it and the ground splits")
	var pair: Array = await _bulwark(Vector3(0, 0, 6))
	var boss: Bulwark = pair[0]
	var cmd: Commander = pair[1]
	var stake := _plant(boss, cmd, Vector3(6, 0, 4))
	cmd.go(Vector3(6, 0, 12))
	await get_tree().physics_frame
	cmd.taken = 0
	var strips: Array = []
	var hear := func(_kind: StringName, from: Vector3, way: Vector3, reach: float, _arc: float, width: float, _time: float) -> void:
		strips.append([from, way, reach, width])
	EventBus.melee_telegraph_started.connect(hear)
	boss.play_stake_hammer()
	check(_until(boss, func() -> bool: return strips.size() > 0), "He gets there and lifts the hammer")
	EventBus.melee_telegraph_started.disconnect(hear)
	check((strips[0][0] as Vector3).distance_to(stake.global_position) < 0.2 and (strips[0][1] as Vector3).dot(Vector3.BACK) > 0.99,
			"The strip runs from the stake to the commander")
	check(boss.get_stomp_center().distance_to(stake.global_position) < 0.6, "The hammer comes down on the stake (%.2f m off)"
			% boss.get_stomp_center().distance_to(stake.global_position))
	_until(boss, func() -> bool: return not boss.is_swinging())
	check(cmd.taken > 0, "On the strip the split hurts, once (%d)" % cmd.taken)
	check(is_instance_valid(stake) and not stake.is_dead and stake.blows_left == 2, "The stake is part way in")
	cmd.taken = 0
	boss._stakes.hammer_cooldown_left = 0.0
	strips.clear()
	EventBus.melee_telegraph_started.connect(hear)
	boss.play_stake_hammer()
	_until(boss, func() -> bool: return strips.size() > 0)
	EventBus.melee_telegraph_started.disconnect(hear)
	cmd.go(cmd.global_position + Vector3(4, 0, 0))
	_until(boss, func() -> bool: return not boss.is_swinging())
	check(cmd.taken == 0, "Off the strip it does not")
	for i in 1:
		boss._stakes.hammer_cooldown_left = 0.0
		boss.play_stake_hammer()
		_until(boss, func() -> bool: return not boss.is_swinging())
	check(stake.is_dead, "The third blow drives it all the way in")
	await _end(pair)


## One throw at a commander already on the run; it stops this near to him.
func _throw_at_runner(boss: Bulwark, cmd: Commander, from: Vector3, run: Vector3, near := 0.0) -> void:
	boss._stakes.reset()
	boss.rotation.y = 0.0
	cmd.go(from - run * 0.5)
	boss._stakes._seen = Vector3.INF
	for i in 300:
		var next := cmd.global_position + run * STEP
		if next.length() > near:
			cmd.go(next)
		boss._process(STEP)
		if i == 30:
			boss.play_stake_throw()
		if i > 30 and boss._special_hits_done == 2:
			break
	boss.stop_attack_sequence()


func _test_lead() -> void:
	print("[2b] He throws where a runner will be")
	var pair: Array = await _bulwark(Vector3(0, 0, 4))
	var boss: Bulwark = pair[0]
	var cmd: Commander = pair[1]
	var d := boss.data as BossData
	var rings: Array[Vector3] = []
	var hear := func(_kind: StringName, at: Vector3, _radius: float, _time: float) -> void: rings.append(at)
	EventBus.telegraph_started.connect(hear)
	_throw_at_runner(boss, cmd, Vector3(-3, 0, 5), Vector3(6, 0, 0))
	check(rings.size() == 1 and rings[0].distance_to(cmd.global_position) < 0.8, "On one that runs past (%.1f m off)" % rings[0].distance_to(cmd.global_position))
	_throw_at_runner(boss, cmd, Vector3(0, 0, 8), Vector3(0, 0, -6), 2.0)
	check(rings[1].z > 1.0 and rings[1].distance_to(cmd.global_position) < 1.5, "In front of him when it runs at him, never behind")
	_throw_at_runner(boss, cmd, Vector3(0, 0, 3), Vector3(0, 0, 5))
	check(rings[2].distance_to(cmd.global_position) < 1.0, "On one that runs off (%.1f m off)" % rings[2].distance_to(cmd.global_position))
	_throw_at_runner(boss, cmd, Vector3(0, 0, 12), Vector3(0, 0, 6))
	check(rings[3].distance_to(boss.global_position) < d.stake_reach + 0.1, "Never further than %.1f m" % d.stake_reach)
	rings.clear()
	cmd.go(Vector3(0, 0, 6))
	boss.play_stake_throw()
	_until(boss, func() -> bool: return boss._special_time > d.stake_aim_time * 0.5)
	check(rings.is_empty(), "No ring while he still aims")
	_until(boss, func() -> bool: return not rings.is_empty())
	var gone: Array[Vector3] = []
	var lose := func(_kind: StringName, at: Vector3) -> void: gone.append(at)
	EventBus.telegraph_cancelled.connect(lose)
	boss.stop_attack_sequence()
	check(gone.size() == 1 and gone[0] == rings[0], "Cut short: the ring goes too")
	EventBus.telegraph_cancelled.disconnect(lose)
	EventBus.telegraph_started.disconnect(hear)
	boss._stakes.reset()
	check(boss._stakes.pick(cmd, 6.0) == BulwarkStakes.THROW, "He throws at one in reach")
	check(boss._stakes.pick(cmd, 20.0) == &"", "but not at one far off")
	boss._stakes._run = Vector3(0, 0, 9)
	check(boss._stakes.pick(cmd, 6.0) == &"", "nor at one that will be out of reach")
	_plant(boss, cmd, Vector3(0, 0, 6))
	_plant(boss, cmd, Vector3(0.5, 0, 6))
	var standing := boss._stakes.standing
	check(standing[0].global_position.distance_to(standing[1].global_position) > d.stake_apart - 0.1, "Two stakes never stand in one place")
	await _end(pair)


func _test_echo() -> void:
	print("[2c] The other stakes answer the hammer")
	var pair: Array = await _bulwark(Vector3(0, 0, 6))
	var boss: Bulwark = pair[0]
	var cmd: Commander = pair[1]
	_plant(boss, cmd, Vector3(0, 0, 5))
	var second := _plant(boss, cmd, Vector3(5, 0, 2))
	var third := _plant(boss, cmd, Vector3(-5, 0, 2))
	cmd.go(Vector3(0, 0, 9))
	await get_tree().physics_frame
	var strips: Array[Vector3] = []
	var hear := func(_kind: StringName, from: Vector3, _way: Vector3, _reach: float, _arc: float, _width: float, _time: float) -> void:
		strips.append(from)
	EventBus.melee_telegraph_started.connect(hear)
	cmd.taken = 0
	boss.play_stake_hammer()
	_until(boss, func() -> bool: return not boss.is_swinging())
	check(strips.size() == 3, "Three standing: three lines (%d)" % strips.size())
	check(cmd.taken == boss._scale_attack_damage(24) + 2 * boss._scale_attack_damage(15), "Standing still takes all of them (%d)" % cmd.taken)
	second.take_damage(DamageInfo.new(99999, Enums.DamageType.PHYSICAL, cmd))
	strips.clear()
	boss.play_stake_hammer()
	_until(boss, func() -> bool: return strips.size() == 2)
	third.take_damage(DamageInfo.new(99999, Enums.DamageType.PHYSICAL, cmd))
	cmd.taken = 0
	_until(boss, func() -> bool: return not boss.is_swinging())
	check(strips.size() == 2, "A broken stake has no line")
	check(cmd.taken <= boss._scale_attack_damage(24), "One broken while it shakes stays shut")
	EventBus.melee_telegraph_started.disconnect(hear)
	await _end(pair)


func _test_broken_stake() -> void:
	print("[3] Broken under his hammer")
	var pair: Array = await _bulwark(Vector3(0, 0, 6))
	var boss: Bulwark = pair[0]
	var cmd: Commander = pair[1]
	var stake := _plant(boss, cmd, Vector3(0, 0, 6))
	cmd.go(Vector3(0, 0, 9))
	cmd.taken = 0
	var steps: Array[StringName] = []
	boss.attack_step_started.connect(func(_attack: int, step: StringName, _clip: StringName, _time: float) -> void: steps.append(step))
	boss.play_stake_hammer()
	_until(boss, func() -> bool: return &"HAMMER_WINDUP" in steps)
	stake.take_damage(DamageInfo.new(99999, Enums.DamageType.PHYSICAL, cmd))
	check(stake.is_dead, "The commander can break it")
	_until(boss, func() -> bool: return &"HAMMER_MISS" in steps)
	check(&"HAMMER_MISS" in steps and cmd.taken == 0, "He strikes at nothing")
	_run(boss, 1.5)
	check(boss.is_swinging(), "and stands dazed for a good while")
	check(_until(boss, func() -> bool: return not boss.is_swinging(), 2.0), "then goes on")
	await _end(pair)


func _test_chain() -> void:
	print("[4] In his second half he hammers two in a row")
	var pair: Array = await _bulwark(Vector3(0, 0, 6))
	var boss: Bulwark = pair[0]
	var cmd: Commander = pair[1]
	_plant(boss, cmd, Vector3(4, 0, 4))
	_plant(boss, cmd, Vector3(-4, 0, 4))
	cmd.go(Vector3(0, 0, 8))
	var swings: Array[int] = [0]
	boss.attack_step_started.connect(func(_attack: int, step: StringName, _clip: StringName, _time: float) -> void:
		if step == &"HAMMER_WINDUP":
			swings[0] += 1)
	boss.play_stake_hammer()
	_until(boss, func() -> bool: return not boss.is_swinging(), 10.0)
	check(swings[0] == 1, "One blow while he is fresh (%d)" % swings[0])
	boss.current_core_hp = roundi((boss.max_armor_hp + boss.max_core_hp) * 0.4)
	boss.current_armor_hp = 0
	swings[0] = 0
	boss.play_stake_hammer()
	_until(boss, func() -> bool: return not boss.is_swinging(), 12.0)
	check(swings[0] == 2, "Two below half health (%d)" % swings[0])
	await _end(pair)


func _test_cleanup() -> void:
	print("[5] Nothing is left behind")
	var pair: Array = await _bulwark(Vector3(0, 0, 6))
	var boss: Bulwark = pair[0]
	var cmd: Commander = pair[1]
	var stake := _plant(boss, cmd, Vector3(0, 0, 6))
	boss.play_stake_throw()
	_run(boss, 0.6)
	boss.stop_attack_sequence()
	check(_shown(boss) == 2 and boss._gear._stake_held == null, "Cut short: the stake is back on his back")
	boss.play_stake_throw()
	_run(boss, 1.1)
	boss.stop_attack_sequence()
	check(boss._stakes._flying == null and not boss.is_swinging(), "Cut short in flight: no stake hangs in the air")
	boss.take_damage(DamageInfo.new(9999999, Enums.DamageType.PHYSICAL, cmd))
	check(boss.is_dead and stake.is_dead and not stake.is_in_group(&"enemy"), "His stakes fall with him")
	await _end(pair)


func _test_ai_stakes() -> void:
	print("[6] When he uses them")
	var pair: Array = await _bulwark(Vector3(0, 0, 6))
	var boss: Bulwark = pair[0]
	var cmd: Commander = pair[1]
	boss.current_target = cmd
	boss.provoked_by_player = true
	check(boss._pick_special() == BulwarkStakes.THROW, "Commander 6 m off: throws")
	cmd.go(Vector3(0, 0, 2))
	check(boss._pick_special() == &"", "Commander at his feet: the old moves")
	_plant(boss, cmd, Vector3(0, 0, 6))
	check(boss._pick_special() == &"", "Just thrown: time to break the stake first")
	boss._stakes.hammer_cooldown_left = 0.0
	check(boss._pick_special() == BulwarkStakes.HAMMER, "Then he goes for it")
	boss.style = Bulwark.Style.BUTCHER
	check(not boss._pick_special() in [BulwarkStakes.THROW, BulwarkStakes.HAMMER], "The other styles have no stakes")
	await _end(pair)


func _centipede(wave: int, cmd_at: Vector3) -> Array:
	var cmd := Commander.new()
	cmd.position = cmd_at
	add_child(cmd)
	var boss := CENTIPEDE.instantiate() as SkeletalCentipede
	boss.spawn_wave = wave
	add_child(boss)
	boss.set_process(false)
	boss.set_physics_process(false)
	boss.spawn_grace = false
	boss.is_in_spawn_zone = false
	boss.current_target = cmd
	boss.current_state = Enums.EnemyState.ATTACK
	await get_tree().physics_frame
	return [boss, cmd]


func _until_move(boss: SkeletalCentipede, done: Callable, limit := 12.0) -> bool:
	for i in ceili(limit / STEP):
		if done.call():
			return true
		boss._tick_move(STEP)
		await get_tree().physics_frame
	return done.call()


func _pools() -> Array[Node]:
	return get_tree().get_nodes_in_group(PoisonPool.GROUP)


## Where the drawn sting is: the last joint and the sting past it.
func _tip(boss: SkeletalCentipede) -> Vector3:
	var rig: Skeleton3D = boss.flair._tail._rig
	return rig.global_transform * rig.get_bone_global_pose(rig.get_bone_count() - 1) * Vector3(0, boss.flair._tail.STING, 0)


## How far the head's crest is under the tail where the tail passes over it.
func _head_room(boss: SkeletalCentipede) -> float:
	var rig: Skeleton3D = boss.flair._tail._rig
	var top := boss._skeleton.global_transform * boss._skeleton.get_bone_global_pose(boss._skeleton.find_bone("Head")).origin
	var way := boss._combo_forward()
	var ahead := (top - boss.global_position).dot(way)
	var best := -INF
	for k in rig.get_bone_count() - 1:
		var a := rig.global_transform * rig.get_bone_global_pose(k).origin
		var b := rig.global_transform * rig.get_bone_global_pose(k + 1).origin
		var za := (a - boss.global_position).dot(way)
		var zb := (b - boss.global_position).dot(way)
		if (za - ahead) * (zb - ahead) <= 0.0 and za != zb:
			best = maxf(best, lerpf(a.y, b.y, (ahead - za) / (zb - za)) - top.y)
	return best


func _test_sting() -> void:
	print("[7] The Stinger's tail")
	var other: Array = await _centipede(6, Vector3(0, 0, 6))
	check(not (other[0] as SkeletalCentipede).has_sting(), "The White Bone has none")
	await _end(other)
	var pair: Array = await _centipede(12, Vector3(0, 0, 6))
	var boss: SkeletalCentipede = pair[0]
	var cmd: Commander = pair[1]
	var d := boss.cdata
	check(boss.build_situation().sting_ready, "Ready for a commander 6 m off")
	var rings: Array[Vector3] = []
	var hear := func(_kind: StringName, at: Vector3, _radius: float, _time: float) -> void: rings.append(at)
	EventBus.telegraph_started.connect(hear)
	boss._start_move(SkeletalCentipede.MOVE_STING)
	check(boss.sting_cooldown_left > 0.0, "On cooldown from the start")
	await _until_move(boss, func() -> bool: return boss._stab == 0 and boss._stab_landed)
	check(cmd.taken > 0 and _pools().size() == 1, "The first stab hurts and leaves a pool")
	await get_tree().process_frame
	check(_tip(boss).distance_to(rings[0]) < 0.7, "The sting is on the mark (%.2f m off)" % _tip(boss).distance_to(rings[0]))
	check(_head_room(boss) > 0.6, "The tail passes over its head (%.2f m)" % _head_room(boss))
	var hurt := cmd.taken
	var from := boss.global_position
	cmd.go(from + Vector3(4.5, 0, 1))
	await _until_move(boss, func() -> bool: return boss._stab == 1)
	cmd.go(from + Vector3(-6, 0, -3))
	await _until_move(boss, func() -> bool: return boss._stab == 1 and boss._stab_landed)
	check(cmd.taken == hurt, "Out of the ring: no hit")
	check(absf(boss._yaw_to_point(rings[1])) < 0.3, "The body turned to the second mark (%.0f deg off)" % rad_to_deg(boss._yaw_to_point(rings[1])))
	await get_tree().process_frame
	check(_tip(boss).distance_to(rings[1]) < 0.7, "The sting is there as well (%.2f m off)" % _tip(boss).distance_to(rings[1]))
	cmd.go(boss.global_position + boss._combo_forward() * 1.5)
	await _until_move(boss, func() -> bool: return boss._stuck_box != null)
	check((rings[2] - boss.flair.sting_root()).slide(Vector3.UP).length() > 2.7, "One at its feet does not make it stab itself")
	await get_tree().process_frame
	check(_head_room(boss) > 0.4, "Near marks clear the head too (%.2f m)" % _head_room(boss))
	check(_pools().size() == 3 and boss._stuck_box != null, "Three pools, and the third stab sticks")
	cmd.go(boss._sting_point + Vector3(1.5, 0, 0))
	check(boss.get_flat_hit_point(cmd.global_position).distance_to(cmd.global_position) < 2.0, "It can be hit where it is stuck")
	var info := DamageInfo.new(40, Enums.DamageType.PHYSICAL, cmd)
	check(is_equal_approx(boss.get_taken_mult(info), d.sting_open_mult), "Hits there count double")
	cmd.go(boss._sting_point + Vector3(9, 0, 0))
	check(is_equal_approx(boss.get_taken_mult(info), 1.0), "Hits elsewhere do not")
	await _until_move(boss, func() -> bool: return boss._move == &"")
	check(boss._stuck_box == null and boss.get_node_or_null("HurtBox/" + SkeletalCentipede.STUCK_NAME) == null, "It comes free")
	check(is_zero_approx(boss._model.rotation.x), "and stands level again")
	check(rings.size() == 3, "No sweep while its armour holds")
	EventBus.telegraph_started.disconnect(hear)
	boss.global_position = Vector3.ZERO
	boss.rotation.y = 0.0
	cmd.velocity = Vector3(6, 0, 0)
	cmd.go(Vector3(-1, 0, 4))
	boss._start_move(SkeletalCentipede.MOVE_STING)
	await _until_move(boss, func() -> bool: return boss._stab == 0)
	check((boss._sting_point - cmd.global_position).x > 1.5, "The first aims ahead of a runner")
	await _until_move(boss, func() -> bool: return boss._stuck_box != null)
	boss.stop_attack_sequence()
	check(boss._stuck_box == null and not boss.flair._tail._aiming and is_zero_approx(boss._model.rotation.x), "Cut short: free at once")
	await _end(pair)


func _test_sweep() -> void:
	print("[8] The sweep once its armour is gone")
	var pair: Array = await _centipede(12, Vector3(0, 0, 6))
	var boss: SkeletalCentipede = pair[0]
	var cmd: Commander = pair[1]
	boss.phase_broken = true
	boss._start_move(SkeletalCentipede.MOVE_STING)
	await _until_move(boss, func() -> bool: return boss._stuck_box != null)
	cmd.go(boss.global_position + Vector3(4.5, 0, 0))
	cmd.taken = 0
	await _until_move(boss, func() -> bool: return boss._sweep_warned)
	var pools := cmd.taken
	var yaw := boss.rotation.y
	check(boss._sweep_from == INF, "Warned first")
	await _until_move(boss, func() -> bool: return boss._sweep_from != INF)
	check(cmd.taken == pools, "The tail has yet to come round")
	await _until_move(boss, func() -> bool: return boss._move == &"")
	check(cmd.taken == pools + boss._scale_attack_damage(boss.cdata.sting_sweep_damage), "It hits all round, once (%d)" % (cmd.taken - pools))
	check(absf(angle_difference(boss.rotation.y, yaw)) < 0.05, "Once round, facing as before")
	boss.global_position = Vector3.ZERO
	boss.rotation.y = 0.0
	cmd.go(Vector3(0, 0, 6))
	boss._start_move(SkeletalCentipede.MOVE_STING)
	await _until_move(boss, func() -> bool: return boss._stuck_box != null)
	cmd.go(boss.global_position + Vector3(8.5, 0, 0))
	cmd.taken = 0
	await _until_move(boss, func() -> bool: return boss._move == &"")
	check(cmd.taken == 0, "Out of the ring it does not reach")
	await _end(pair)


func _test_mark() -> void:
	print("[10] It turns onto a pool before it rolls")
	var pair: Array = await _centipede(12, Vector3(0, 0, 9))
	var boss: SkeletalCentipede = pair[0]
	var entered: Array[Vector3] = []
	var see := func(node: Node) -> void:
		if node is PoisonPool:
			entered.append((node as PoisonPool).global_position)
	get_tree().node_added.connect(see)
	boss._drop_pool(Vector3(5, 0.01, 4), boss._small_pool(boss.cdata.sting_pool_radius, 30.0))
	boss._drop_pool(Vector3(0, 0.01, -7), boss._small_pool(boss.cdata.sting_pool_radius, 30.0))
	get_tree().node_added.disconnect(see)
	check(entered.size() == 2 and entered[0].distance_to(Vector3(5, 0, 4)) < 0.1, "A pool is in its place when it enters")
	boss._start_move(SkeletalCentipede.MOVE_ROLL)
	check(boss._move == SkeletalCentipede.MOVE_TURN and boss._roll_mark.x > 4.0, "Onto the pool nearest the way to the commander")
	await _until_move(boss, func() -> bool: return boss._move == &"")
	check(absf(boss._yaw_to_point(Vector3(5, 0, 4))) < 0.05 and boss._roll_owed, "It faces it, the roll comes next")
	boss._recovery_left = 0.0
	boss._tick_attack_state(STEP)
	check(boss._move == SkeletalCentipede.MOVE_ROLL, "And it rolls")
	await _until_move(boss, func() -> bool: return boss._move == &"")
	check(_pools().any(func(pool: PoisonPool) -> bool: return pool.trail), "dragging the poison along")
	boss._start_move(SkeletalCentipede.MOVE_ROLL)
	boss.stop_attack_sequence()
	check(not boss._roll_owed, "Cut short: no roll is owed")
	await _end(pair)


func _test_drag() -> void:
	print("[9] Rolling through a pool")
	var pair: Array = await _centipede(12, Vector3(0, 0, 12))
	var boss: SkeletalCentipede = pair[0]
	var cmd: Commander = pair[1]
	boss._start_move(SkeletalCentipede.MOVE_ROLL)
	await _until_move(boss, func() -> bool: return boss._move == &"")
	check(_pools().is_empty(), "No pool in the way: no trail")
	boss.global_position = Vector3.ZERO
	boss.rotation.y = 0.0
	cmd.go(Vector3(0, 0, 14))
	boss._drop_pool(Vector3(0, 0.01, 2.0), boss._small_pool(boss.cdata.sting_pool_radius, 30.0))
	boss._start_move(SkeletalCentipede.MOVE_ROLL)
	await _until_move(boss, func() -> bool: return boss._move == &"")
	var trail := _pools().filter(func(pool: PoisonPool) -> bool: return pool.trail)
	check(trail.size() >= 2 and trail.size() <= boss.cdata.drag_pools, "The poison is dragged out behind it (%d pools)" % trail.size())
	if trail.size() >= 2:
		var between: Vector3 = (trail[0].global_position + trail[1].global_position) * 0.5 + Vector3(0, 0, 0.1)
		cmd.go(between)
		var biting := _pools().filter(func(pool: PoisonPool) -> bool: return pool.covers(between) and pool._can_hurt(cmd)).size()
		check(biting == 1, "Where pools overlap only one bites (%d)" % biting)
	await _end(pair)


# --- The White Bone's grab -----------------------------------------------------------------------

## Starts the grab and runs it until done() or its end.
func _grab_until(boss: SkeletalCentipede, done: Callable) -> void:
	boss._start_move(SkeletalCentipede.MOVE_GRAB)
	await _until_move(boss, func() -> bool: return done.call() or boss._move != SkeletalCentipede.MOVE_GRAB)


func _test_grab_pick() -> void:
	print("[9] The White Bone lunges at who is near")
	var pair: Array = await _centipede(6, Vector3(0, 0, 6))
	var boss: SkeletalCentipede = pair[0]
	var cmd: Commander = pair[1]
	var d := boss.cdata
	check(boss.has_grab() and not boss.has_sting(), "Wave 10 is the one that grabs")
	var s := boss.build_situation()
	check(s.grab_ready and s.roll_unlocked and not s.spit_unlocked, "It grabs, rolls from its first wave on, and never spits")
	check(boss._roll_damage() == d.white_roll_damage and d.white_roll_damage < d.roll_damage, "Its roll is the lighter one")
	cmd.go(Vector3(0, 0, d.grab_range + 1.0))
	check(not boss.build_situation().grab_ready, "Not one far off")
	cmd.go(Vector3(0, 0, -4))
	check(not boss.build_situation().grab_ready, "Nor one behind: it turns first")
	cmd.go(Vector3(0, 0, 6))
	boss._grab.cooldown_left = 1.0
	check(not boss.build_situation().grab_ready, "Nor right after the last")
	await _end(pair)
	pair = await _centipede(12, Vector3(0, 0, 6))
	check(not (pair[0] as SkeletalCentipede).has_grab() and not (pair[0] as SkeletalCentipede).build_situation().grab_ready, "The Stinger does not grab")
	await _end(pair)


func _test_grab_catch() -> void:
	print("[10] A strip shows the way; strolling does not save")
	var pair: Array = await _centipede(6, Vector3(0, 0, 6))
	var boss: SkeletalCentipede = pair[0]
	var cmd: Commander = pair[1]
	var d := boss.cdata
	var strips: Array[Dictionary] = []
	var gone: Array[StringName] = []
	var lay := func(kind: StringName, at: Vector3, way: Vector3, reach: float, _arc: float, width: float, _time: float) -> void:
		strips.append({"kind": kind, "at": at, "way": way, "reach": reach, "width": width})
	var turn := func(_kind: StringName, _at: Vector3, way: Vector3) -> void: strips[0].way = way
	var drop := func(kind: StringName, _at: Vector3) -> void: gone.append(kind)
	EventBus.melee_telegraph_started.connect(lay)
	EventBus.telegraph_turned.connect(turn)
	EventBus.telegraph_cancelled.connect(drop)
	boss._start_move(SkeletalCentipede.MOVE_GRAB)
	for i in 240:
		if cmd.holder != null or boss._move != SkeletalCentipede.MOVE_GRAB:
			break
		# Walks off to the side all the while.
		cmd.velocity = Vector3(6.0, 0, 0)
		cmd.go(cmd.global_position + cmd.velocity * STEP)
		boss._tick_move(STEP)
		await get_tree().physics_frame
	EventBus.melee_telegraph_started.disconnect(lay)
	EventBus.telegraph_turned.disconnect(turn)
	EventBus.telegraph_cancelled.disconnect(drop)
	check(cmd.holder == boss and boss._grab.step == CentipedeGrab.Step.HOLD, "Caught: it aims ahead of him (%.1f m to the side)" % cmd.global_position.x)
	check(strips.size() == 1 and strips[0].kind == CentipedeGrab.AIM and is_equal_approx(strips[0].width, d.grab_radius * 2.0)
			and strips[0].reach > d.grab_reach, "One strip, as wide as the jaws and as long as the leap")
	check((strips[0].way as Vector3).x > 0.2, "It swung round after him")
	check(gone.has(CentipedeGrab.AIM), "and goes once he is caught")
	check(cmd.taken == boss._scale_attack_damage(d.grab_bite), "The bite (%d)" % cmd.taken)
	check(cmd.global_position.distance_to(boss.global_position) < 3.5 and cmd.global_position.y > 0.4, "He is held up in its chest")
	await _end(pair)
	pair = await _centipede(6, Vector3(0, 0, 6))
	boss = pair[0]
	cmd = pair[1]
	var turns: Array[float] = []
	var clock: Array[float] = [0.0]
	var seen := func(_kind: StringName, _at: Vector3, _way: Vector3) -> void: turns.append(clock[0])
	EventBus.telegraph_turned.connect(seen)
	boss._start_move(SkeletalCentipede.MOVE_GRAB)
	while cmd.holder == null and boss._move == SkeletalCentipede.MOVE_GRAB and boss._grab.step != CentipedeGrab.Step.MISS and clock[0] < 4.0:
		# Strolls one way, and turns back a moment after the strip has stopped.
		var back := clock[0] >= d.grab_rear - d.grab_lock + 0.15
		cmd.velocity = Vector3(-6.0 if back else 6.0, 0, 0)
		cmd.go(cmd.global_position + cmd.velocity * STEP)
		boss._tick_move(STEP)
		clock[0] += STEP
		await get_tree().physics_frame
	EventBus.telegraph_turned.disconnect(seen)
	check(not turns.is_empty() and turns.max() < d.grab_rear - d.grab_lock + 2.0 * STEP, "The strip stops %.2f s before the leap" % d.grab_lock)
	check(cmd.holder == null and boss._grab.step == CentipedeGrab.Step.MISS, "Stepping off it then saves him")
	await _end(pair)


func _test_grab_dodge() -> void:
	print("[11] A dodge goes through it")
	var pair: Array = await _centipede(6, Vector3(0, 0, 6))
	var boss: SkeletalCentipede = pair[0]
	var cmd: Commander = pair[1]
	boss._start_move(SkeletalCentipede.MOVE_GRAB)
	await _until_move(boss, func() -> bool: return boss._grab.step == CentipedeGrab.Step.LUNGE)
	cmd.is_dodging = true
	await _until_move(boss, func() -> bool: return boss._grab.step == CentipedeGrab.Step.MISS)
	cmd.is_dodging = false
	check(cmd.holder == null and cmd.taken == 0, "Not caught, not hurt")
	var at := boss.global_position
	await _until_move(boss, func() -> bool: return boss._move_time > boss._grab._since + 1.0)
	check(boss._move == SkeletalCentipede.MOVE_GRAB and boss.global_position.distance_to(at) < 0.05, "It lies nose down for a good while")
	await _until_move(boss, func() -> bool: return boss._move != SkeletalCentipede.MOVE_GRAB)
	var model := boss.get_node(^"Model") as Node3D
	check(absf(model.rotation.x) < 0.01 and boss._grab.cooldown_left > 0.0, "then stands straight and waits to try again")
	await _end(pair)


func _test_grab_held() -> void:
	print("[12] Held: swing out, or be spat out")
	var pair: Array = await _centipede(6, Vector3(0, 0, 5))
	var boss: SkeletalCentipede = pair[0]
	var cmd: Commander = pair[1]
	var d := boss.cdata
	var fortress := Node3D.new()
	fortress.add_to_group(&"fortress")
	fortress.position = Vector3(0, 0, 30)
	add_child(fortress)
	await _grab_until(boss, func() -> bool: return cmd.holder != null)
	var from := boss.global_position
	await _until_move(boss, func() -> bool: return cmd.holder == null)
	var squeezes := int(d.grab_hold / d.grab_squeeze)
	var least := boss._scale_attack_damage(d.grab_bite) + (squeezes - 1) * boss._scale_attack_damage(d.grab_squeeze_damage) + boss._scale_attack_damage(d.grab_spit)
	check(cmd.taken >= least, "Left in there he takes the lot (%d)" % cmd.taken)
	check(boss.global_position.z < from.z - 1.0, "hauled away from the Fortress (%.1f m)" % (from.z - boss.global_position.z))
	check(cmd.flung.length() > 1.0 and absf(cmd.global_position.y) < 0.3, "and spat out on the ground")
	await _until_move(boss, func() -> bool: return boss._move != SkeletalCentipede.MOVE_GRAB)
	boss._grab.cooldown_left = 0.0
	cmd.go(boss.global_position + boss._combo_forward() * 5.0)
	await get_tree().physics_frame
	await _grab_until(boss, func() -> bool: return cmd.holder != null)
	cmd.taken = 0
	for i in d.grab_presses - 1:
		boss.struggle()
	check(cmd.holder == boss, "%d swings are not enough" % (d.grab_presses - 1))
	check(absf(boss._grab._meter.fill() - float(d.grab_presses - 1) / d.grab_presses) < 0.01, "The bar over him counts them")
	boss.struggle()
	check(cmd.holder == null and boss._grab.step == CentipedeGrab.Step.MISS and cmd.flung.length() > 1.0, "The last one tears him out and it reels")
	check(cmd.taken == 0, "with no spit")
	fortress.free()
	await _end(pair)


func _test_grab_end() -> void:
	print("[13] It lets go when the move ends some other way")
	for way: String in ["cut", "death", "free"]:
		var pair: Array = await _centipede(6, Vector3(0, 0, 5))
		var boss: SkeletalCentipede = pair[0]
		var cmd: Commander = pair[1]
		await _grab_until(boss, func() -> bool: return cmd.holder != null)
		match way:
			"cut":
				boss.stop_attack_sequence()
			"death":
				boss._play_death_anim()
			"free":
				boss.free()
		check(cmd.holder == null, "%s: released" % way)
		await _end([cmd] if way == "free" else pair)


func _test_grab_commander() -> void:
	print("[14] The commander himself in its jaws")
	var hero := (load("res://entities/commander/commander.tscn") as PackedScene).instantiate()
	add_child(hero)
	hero.set_physics_process(false)
	var camera := Camera3D.new()
	add_child(camera)
	await get_tree().physics_frame
	var jaws := Jaws.new()
	add_child(jaws)
	check(hero.grab(jaws) and hero.is_grabbed(), "He can be taken")
	check(not hero.grab(jaws), "but not twice")
	hero.command_input().register_press(&"attack")
	hero._physics_grabbed(camera)
	check(jaws.swings == 1 and not hero.is_attacking, "A sword press tears at the grip, it does not swing at the air")
	hero.command_input().register_press(&"dodge")
	hero._physics_grabbed(camera)
	check(jaws.swings == 1 and not hero.is_dodging, "No dodging out")
	hero.release_grab()
	check(not hero.is_grabbed(), "Let go")
	hero.grab(jaws)
	hero.drop_actions()
	check(not hero.is_grabbed(), "and when his actions are dropped (revive)")
	hero.grab(jaws)
	jaws.free()
	hero._physics_grabbed(camera)
	check(not hero.is_grabbed(), "Free when what held him is gone")
	hero.queue_free()
	camera.queue_free()
	await get_tree().physics_frame


class Jaws extends Node:
	var swings := 0

	func struggle() -> void:
		swings += 1


# --- The Iron Wall's march -----------------------------------------------------------------------

func _marching(cmd_at: Vector3) -> Array:
	var pair: Array = await _bulwark(cmd_at, 9)
	var boss: Bulwark = pair[0]
	boss.play_gate_march()
	_until(boss, func() -> bool: return boss._march.step == BulwarkMarch.Step.MARCH)
	return pair


func _shot(at: Enemy) -> int:
	var info := DamageInfo.new(100, Enums.DamageType.PHYSICAL)
	info.typeless = true
	return at.take_damage(info)


func _sword(boss: Bulwark, cmd: Commander) -> int:
	return boss.take_damage(DamageInfo.new(10, Enums.DamageType.PHYSICAL, cmd))


func _test_march() -> void:
	print("[15] The Iron Wall marches on the Fortress behind his gate")
	var fortress := Node3D.new()
	fortress.add_to_group(&"fortress")
	fortress.position = Vector3(0, 0, 40)
	add_child(fortress)
	var pair: Array = await _marching(Vector3(6, 0, 2))
	var boss: Bulwark = pair[0]
	var cmd: Commander = pair[1]
	check(boss._march.is_guarding() and boss._march._meter != null, "His gate up, his stance on show")
	var walk := boss.anim_player.get_animation(BulwarkMarch.WALK)
	var legs := 0
	for track in walk.get_track_count():
		if String(walk.track_get_path(track)).contains("upperleg") and walk.track_get_key_count(track) > 2:
			legs += 1
	check(boss.anim_player.current_animation == String(BulwarkMarch.WALK) and legs >= 2, "Behind it his legs still walk (%d thigh tracks)" % legs)
	check(_shot(boss) == 0, "Towers' shots break on it")
	check(_sword(boss, cmd) == 10, "The commander's blows do not")
	var from := boss.global_position
	_run(boss, 2.0)
	check(boss.global_position.z > from.z + 3.0, "He comes on toward the Fortress (%.1f m in 2 s)" % (boss.global_position.z - from.z))
	cmd.go(boss.global_position + boss._combo_forward() * 2.0)
	cmd.taken = 0
	await get_tree().physics_frame
	_run(boss, 0.2)
	check(cmd.taken > 0, "Who stands before the gate is shoved (%d)" % cmd.taken)
	await _end(pair)


func _test_stance() -> void:
	print("[16] Wear his stance away and he kneels")
	var pair: Array = await _marching(Vector3(0, 0, 9))
	var boss: Bulwark = pair[0]
	var cmd: Commander = pair[1]
	var d := boss.data as BossData
	for i in int(d.march_break_points) - 1:
		_sword(boss, cmd)
	check(boss._march.is_guarding(), "%d blows from the front are not enough" % (int(d.march_break_points) - 1))
	var burn := DamageInfo.outgoing(10.0, 1.0, Enums.DamageType.MAGIC, cmd, 0.0, Vector3.ZERO, true)
	boss.take_damage(burn)
	check(boss._march.worn < d.march_break_points, "A burn does not wear at it")
	_sword(boss, cmd)
	check(boss._march.step == BulwarkMarch.Step.BROKEN and boss._march._meter == null, "The last one breaks it")
	check(_shot(boss) > 0, "Down, the towers have him")
	for i in 60:
		await get_tree().process_frame
		boss._process(STEP)
		if boss.anim_player.current_animation == String(BulwarkMarch.DAZE):
			break
	var reeling := boss.anim_player.current_animation == String(BulwarkMarch.DAZE)
	check(reeling and boss.anim_player.speed_scale > 0.0, "Down there he reels, not frozen")
	var head := boss.anim_player.get_animation(BulwarkMarch.DAZE)
	var moves := false
	for track in head.get_track_count():
		if String(head.track_get_path(track)).ends_with("head") and head.track_get_type(track) == Animation.TYPE_ROTATION_3D:
			moves = head.rotation_track_interpolate(track, 0.0).angle_to(head.rotation_track_interpolate(track, BulwarkMarch.DAZE_TIME * 0.5)) > 0.2
	check(moves, "his head lolling")
	var model := boss.get_node(^"Model") as Node3D
	_until(boss, func() -> bool: return boss._special_time - boss._march._since >= d.march_broken_time - 0.8)
	check(boss.is_swinging() and absf(model.rotation.x) < 0.01, "He stays down")
	check(_until(boss, func() -> bool: return not boss.is_swinging(), 1.5), "then gets up")
	check(boss.has_shield(), "with his gate still")
	await _end(pair)
	pair = await _marching(Vector3(0, 0, 9))
	boss = pair[0]
	cmd = pair[1]
	cmd.go(boss.global_position - boss._combo_forward() * 3.0)
	for i in int(d.march_break_points / d.march_back_mult):
		_sword(boss, cmd)
	check(boss._march.step == BulwarkMarch.Step.BROKEN, "From behind half as many do it")
	await _end(pair)
	pair = await _marching(Vector3(0, 0, 9))
	boss = pair[0]
	cmd = pair[1]
	var skill := func() -> void:
		var info := DamageInfo.new(10, Enums.DamageType.PHYSICAL, cmd)
		info.is_skill = true
		boss.take_damage(info)
	skill.call()
	skill.call()
	check(is_equal_approx(boss._march.worn, d.march_skill_points), "A skill counts for more, its ticks together for once")
	_run(boss, BulwarkMarch.SKILL_GAP + 0.05)
	skill.call()
	check(is_equal_approx(boss._march.worn, d.march_skill_points * 2.0), "and again a moment later")
	await _end(pair)


func _test_slam() -> void:
	print("[17] Left alone, the gate comes down")
	var fortress := Node3D.new()
	fortress.add_to_group(&"fortress")
	fortress.position = Vector3(0, 0, 14)
	add_child(fortress)
	var pair: Array = await _marching(Vector3(8, 0, 0))
	var boss: Bulwark = pair[0]
	var cmd: Commander = pair[1]
	var d := boss.data as BossData
	boss.current_armor_hp = boss.max_armor_hp / 2
	var rings: Array[Vector3] = []
	var hear := func(_kind: StringName, at: Vector3, _radius: float, _time: float) -> void: rings.append(at)
	EventBus.telegraph_started.connect(hear)
	_until(boss, func() -> bool: return not rings.is_empty(), 10.0)
	EventBus.telegraph_started.disconnect(hear)
	check(rings.size() == 1 and boss.global_position.z > 14.0 - d.march_reach - 0.5 and boss.global_position.z < 14.0, "At the Fortress he stops and lifts it (%.1f m off)" % (14.0 - boss.global_position.z))
	cmd.go(rings[0] + Vector3(2, 0, 0))
	await get_tree().physics_frame
	cmd.taken = 0
	var armor := boss.current_armor_hp
	_until(boss, func() -> bool: return not boss.is_swinging())
	check(cmd.taken == boss._scale_attack_damage(d.march_slam_damage), "Who is still in the ring is crushed (%d)" % cmd.taken)
	check(boss.current_armor_hp == armor + roundi(boss.max_armor_hp * d.march_armor_regain), "and he patches his armour")
	await _end(pair)


func _test_march_end() -> void:
	print("[18] What ends it, and what he picks")
	var pair: Array = await _bulwark(Vector3(0, 0, 6), 9)
	var boss: Bulwark = pair[0]
	boss.provoked_by_player = true
	check(boss._pick_special() != BulwarkMarch.MARCH, "Not as his opening move")
	boss._march.cool_down((boss.data as BossData).march_first_delay)
	check(boss._pick_special() == BulwarkMarch.MARCH, "Then he marches")
	boss.play_gate_march()
	_run(boss, 1.5)
	boss._start_armor_break_transition()
	check(not boss._march.is_guarding() and boss._march._meter == null and not boss.has_shield(), "His armour breaking ends it, gate and all")
	check(boss._march.pick(6.0) == &"", "and he marches no more")
	var model := boss.get_node(^"Model") as Node3D
	check(absf(model.rotation.x) < 0.01, "standing straight")
	await _end(pair)


# --- The Butcher's axe rally ---------------------------------------------------------------------

func _rallying(cmd_at: Vector3) -> Array:
	var pair: Array = await _bulwark(cmd_at, 15)
	(pair[0] as Bulwark).play_axe_rally()
	return pair


## Steps him until done, swinging at the axe whenever it is near if swinging is on.
func _rally_until(boss: Bulwark, cmd: Commander, done: Callable, swinging: bool) -> bool:
	for i in 900:
		if done.call():
			return true
		cmd.is_attacking = swinging
		cmd.aim = (boss._rally.axe_position() - cmd.global_position).slide(Vector3.UP).normalized()
		boss._process(STEP)
		await get_tree().physics_frame
	return false


func _test_rally_won() -> void:
	print("[19] Sent back three times, the Butcher's axe bites him")
	var pair: Array = await _bulwark(Vector3(0, 0, 4), 15)
	var boss: Bulwark = pair[0]
	var cmd: Commander = pair[1]
	var d := boss.data as BossData
	boss.provoked_by_player = true
	check(boss._pick_special() != BulwarkRally.RALLY, "Not as his opening move")
	boss._rally.cool_down(d.rally_first_delay)
	check(boss._pick_special() == BulwarkRally.RALLY, "Then he whirls the great axe")
	boss.play_axe_rally()
	check(boss._rally._meter.saying() == &"hud.rally" and boss._rally._meter.fill() <= 0.01, "The bar says knock it back")
	await _rally_until(boss, cmd, func() -> bool: return boss._rally.step == BulwarkRally.Step.FLY, false)
	var apart := (cmd.global_position - boss.global_position).slide(Vector3.UP).length()
	check(apart > d.rally_space - 1.0, "He has sprung back to throw from afar (%.1f m)" % apart)
	check(not boss._gear.held_visible() and is_instance_valid(boss._gear._flying_axe), "The axe is out of his hand")
	var health := boss.health.hp
	var fills: Array[float] = []
	var seen := 0
	for i in 900:
		if boss._rally.step == BulwarkRally.Step.REEL:
			break
		await _rally_until(boss, cmd, func() -> bool: return boss._rally.deflects > seen \
				or boss._rally.step == BulwarkRally.Step.REEL or not boss.is_swinging(), true)
		if boss._rally.deflects > seen:
			seen = boss._rally.deflects
			fills.append(boss._rally._meter.fill())
			if seen == 1:
				# Walking up to him does not shorten the next throw.
				await _rally_until(boss, cmd, func() -> bool: return boss._rally.step == BulwarkRally.Step.WHIRL, false)
				var forward := boss.global_basis.z.normalized()
				cmd.go(boss.global_position + forward * 2.0)
				await _rally_until(boss, cmd, func() -> bool: return boss._rally.step == BulwarkRally.Step.FLY, false)
				var room := (cmd.global_position - boss.global_position).slide(Vector3.UP).length()
				check(room > d.rally_space - 1.5, "He springs back before the next throw (%.1f m)" % room)
	check(seen == 3 and fills.size() == 3 and fills[0] < fills[1] and fills[1] < fills[2], "Three times back, the bar filling")
	check(cmd.taken == 0, "without a scratch")
	await _rally_until(boss, cmd, func() -> bool: return boss._rally.step == BulwarkRally.Step.REEL, false)
	check(boss.health.hp < health and boss._rally._meter == null, "The last one hits him (%d)" % (health - boss.health.hp))
	await _rally_until(boss, cmd, func() -> bool: return boss._special_time - boss._rally._since > 1.0, false)
	check(boss.anim_player.current_animation == "gate_march/reel", "He reels, swaying")
	check(await _rally_until(boss, cmd, func() -> bool: return not boss.is_swinging(), false), "In time he gathers himself")
	check(boss._gear.held_visible() and not is_instance_valid(boss._gear._flying_axe) and boss.has_axe(), "with the axe back in hand")
	var model := boss.get_node(^"Model") as Node3D
	check(absf(model.rotation.x) < 0.01 and absf(model.rotation.z) < 0.01, "standing straight")
	await _end(pair)


func _test_rally_spam() -> void:
	print("[19b] Swinging only at him does not catch the ones from the side")
	for side: int in 3:
		var pair: Array = await _rallying(Vector3(0, 0, 8))
		var boss: Bulwark = pair[0]
		var cmd: Commander = pair[1]
		var said := false
		for i in 900:
			if not boss.is_swinging():
				break
			cmd.is_attacking = true
			cmd.aim = (boss.global_position - cmd.global_position).slide(Vector3.UP).normalized()
			said = said or (boss._rally._meter != null and boss._rally._meter.saying() == &"hud.rally_round")
			boss._process(STEP)
			await get_tree().physics_frame
		check(boss._rally.deflects == 1 and said, "Only the straight one goes back, and the bar warns of the next")
		check(cmd.taken == boss._scale_attack_damage((boss.data as BossData).rally_damage), "the second cuts him (%d)" % cmd.taken)
		await _end(pair)


func _test_rally_missed() -> void:
	print("[20] Left alone it follows and cuts; a dodge lets it by")
	for way: String in ["walk", "dodge", "back turned"]:
		var pair: Array = await _rallying(Vector3(0, 0, 8))
		var boss: Bulwark = pair[0]
		var cmd: Commander = pair[1]
		var d := boss.data as BossData
		var hurts := 0
		for i in 900:
			if not boss.is_swinging():
				break
			var vel := Vector3.ZERO
			if boss._rally.step == BulwarkRally.Step.FLY:
				if way == "walk":
					vel = Vector3(4.0, 0, 0)
				elif way == "dodge" and cmd.global_position.distance_to(boss._rally.axe_position()) < 3.0:
					cmd.is_dodging = true
				elif way == "back turned":
					cmd.is_attacking = true
					cmd.aim = (cmd.global_position - boss._rally.axe_position()).slide(Vector3.UP).normalized()
			cmd.velocity = vel
			cmd.go(cmd.global_position + vel * STEP)
			var before := cmd.taken
			boss._process(STEP)
			await get_tree().physics_frame
			if cmd.taken > before:
				hurts += 1
		check(boss._rally.deflects == 0 and not boss.is_swinging(), "%s: nothing sent back, the move ends" % way)
		if way == "dodge":
			check(cmd.taken == 0, "dodge: clear")
		else:
			check(hurts == 1 and cmd.taken == boss._scale_attack_damage(d.rally_damage), "%s: cut once (%d)" % [way, cmd.taken])
		check(boss._gear.held_visible() and boss._rally._meter == null, "%s: and the axe comes home" % way)
		await _end(pair)


func _test_rally_cut() -> void:
	print("[21] His armour breaking ends the rally, axe and all")
	var pair: Array = await _rallying(Vector3(0, 0, 8))
	var boss: Bulwark = pair[0]
	var cmd: Commander = pair[1]
	await _rally_until(boss, cmd, func() -> bool: return boss._rally.step == BulwarkRally.Step.FLY, false)
	var axe := boss._gear._flying_axe
	boss._start_armor_break_transition()
	check(not boss.is_swinging() and boss._rally._meter == null and not boss.has_axe(), "Over")
	await get_tree().process_frame
	check(not is_instance_valid(axe), "no axe left in the air")
	await _end(pair)


# --- The Night Blade's hunt ----------------------------------------------------------------------

func _hunting(cmd_at: Vector3) -> Array:
	var pair: Array = await _centipede(18, cmd_at)
	(pair[0] as SkeletalCentipede)._start_move(SkeletalCentipede.MOVE_HUNT)
	return pair


func _test_hunt_still() -> void:
	print("[22] Hold still and the Night Blade loses you")
	var pair: Array = await _centipede(18, Vector3(0, 0, 7))
	var boss: SkeletalCentipede = pair[0]
	var cmd: Commander = pair[1]
	var d := boss.cdata
	check(boss.has_hunt() and not boss.has_grab(), "Wave 30 is the one that hunts")
	check(not boss.build_situation().hunt_ready, "Not at once")
	boss._hunt.cool_down(d.hunt_first_delay)
	check(boss.build_situation().hunt_ready, "Then it may")
	boss._start_move(SkeletalCentipede.MOVE_HUNT)
	var night := boss._hunt._night
	check(is_instance_valid(night) and night.layer == 0, "The light goes")
	var listens := 0
	var was := CentipedeHunt.Step.DARKEN
	var stuck_seen := false
	var dark_when_stuck := true
	for i in 900:
		if boss._move != SkeletalCentipede.MOVE_HUNT:
			break
		boss._tick_move(STEP)
		await get_tree().physics_frame
		if boss._hunt.step != was:
			was = boss._hunt.step
			if was == CentipedeHunt.Step.LISTEN:
				listens += 1
				check(boss._hunt._meter.saying() == &"hud.hunt_still", "Stand still, says the bar")
			if was == CentipedeHunt.Step.STUCK:
				stuck_seen = true
				dark_when_stuck = is_instance_valid(night) and not night.is_closing()
	check(listens == 2, "It listens twice")
	check(cmd.taken == 0 and not boss._hunt.heard, "and strikes wide")
	check(stuck_seen and not dark_when_stuck, "Its blades stick and the light comes back")
	check(boss._move != SkeletalCentipede.MOVE_HUNT and boss._hunt.cooldown_left > 0.0, "then it pulls free")
	cmd.velocity = Vector3(6.0, 0, 0)
	cmd.shove = Vector3(6.0, 0, 0)
	check(not boss._hunt._noisy(cmd), "Being shoved makes no sound")
	cmd.shove = Vector3.ZERO
	check(boss._hunt._noisy(cmd), "running on his own does")
	await _end(pair)


func _test_hunt_heard() -> void:
	print("[23] Stir while it listens and it is on you")
	for way: String in ["walk", "creep", "dodge"]:
		var pair: Array = await _hunting(Vector3(0, 0, 8))
		var boss: SkeletalCentipede = pair[0]
		var cmd: Commander = pair[1]
		var d := boss.cdata
		await _until_move(boss, func() -> bool: return boss._hunt.step == CentipedeHunt.Step.LISTEN)
		var since := boss._hunt._since
		# Still stepping when the eyes open: forgiven for a moment.
		cmd.velocity = Vector3(6.0, 0, 0)
		await _until_move(boss, func() -> bool: return boss._move_time - since > d.hunt_react - 0.1)
		check(not boss._hunt.heard, "%s: a moment to stop" % way)
		if way == "creep":
			cmd.velocity = Vector3.ZERO
			await _until_move(boss, func() -> bool: return boss._hunt.step != CentipedeHunt.Step.LISTEN)
			# Moving while its eyes are shut costs nothing.
			cmd.velocity = Vector3(6.0, 0, 0)
			await _until_move(boss, func() -> bool: return boss._move_time - boss._hunt._since > d.hunt_blink - 0.1)
			check(not boss._hunt.heard, "creep: free to move between")
			cmd.velocity = Vector3.ZERO
		else:
			await _until_move(boss, func() -> bool: return boss._hunt.heard)
			check(boss._hunt.step == CentipedeHunt.Step.POUNCE, "%s: heard" % way)
			cmd.velocity = Vector3.ZERO
			if way == "dodge":
				await _until_move(boss, func() -> bool: return boss._hunt.step == CentipedeHunt.Step.CHOP)
				cmd.is_dodging = true
			await _until_move(boss, func() -> bool: return boss._move != SkeletalCentipede.MOVE_HUNT)
			if way == "walk":
				check(cmd.taken == boss._scale_attack_damage(d.hunt_damage), "walk: cut down (%d)" % cmd.taken)
			else:
				check(cmd.taken == 0, "dodge: a dodge still saves")
		await _end(pair)


func _test_hunt_end() -> void:
	print("[24] The light comes back however it ends")
	for way: String in ["cut", "death", "free"]:
		var pair: Array = await _hunting(Vector3(0, 0, 7))
		var boss: SkeletalCentipede = pair[0]
		await _until_move(boss, func() -> bool: return boss._hunt.step == CentipedeHunt.Step.LISTEN)
		var night := boss._hunt._night
		match way:
			"cut":
				boss.stop_attack_sequence()
			"death":
				boss._play_death_anim()
			"free":
				boss.free()
		check(not is_instance_valid(night) or night.is_closing(), "%s: lifting" % way)
		for i in 60:
			await get_tree().process_frame
		check(not is_instance_valid(night), "%s: gone" % way)
		await _end([pair[1]] if way == "free" else pair)


# --- Phase two: the Butcher's gore and the Iron Wall's tremor -----------------------------------

## A Bulwark of that wave with its armour just broken.
func _broken(cmd_at: Vector3, wave: int) -> Array:
	var pair: Array = await _bulwark(cmd_at, wave)
	var boss: Bulwark = pair[0]
	boss._start_armor_break_transition()
	boss._on_transition_finished()
	boss.provoked_by_player = true
	return pair


## Stands the commander where a charge from the boss has to cross the axe to reach him.
func _behind_axe(boss: Bulwark, cmd: Commander) -> void:
	var line := (boss._gore.axe_spot() - boss.global_position).slide(Vector3.UP)
	cmd.go(boss._gore.axe_spot() + line.normalized() * 2.5)


func _test_gore_missed() -> void:
	print("[22] Unarmed, the Butcher calls the axe down and charges three times")
	var pair: Array = await _broken(Vector3(0, 0, 7), 15)
	var boss: Bulwark = pair[0]
	var cmd: Commander = pair[1]
	var d := boss.data as BossData
	check(boss.is_unarmed() and boss._gear.lost_axe_at().is_finite(), "The axe lies where it was thrown")
	check(boss._pick_special() != BulwarkGore.GORE, "Not on the heels of the break")
	boss._gore.cool_down(d.gore_first_delay)
	check(boss._pick_special() == BulwarkGore.GORE, "Then he calls it")
	boss.play_axe_gore()
	check(boss._gore._meter != null and boss._gore._meter.saying() == &"hud.gore", "The bar says lead him into it")
	_until(boss, func() -> bool: return boss._gore.step == BulwarkGore.Step.AIM)
	var spot := boss._gore.axe_spot()
	var off := (spot - cmd.global_position).slide(Vector3.UP).length()
	check(absf(off - d.gore_axe_offset) < 0.5, "It bites in near the commander (%.1f m)" % off)
	check(boss._gore._crosses_axe(boss.global_position, boss._combo_forward()) < 0.0, "but not in the way of itself")
	var health := boss.health.hp
	var hurts := 0
	var most := 0
	var panting := false
	for i in 900:
		if not boss.is_swinging():
			break
		# Back to where he started for each charge, away from the axe's line.
		if boss._gore.step == BulwarkGore.Step.AIM and boss._special_time - boss._gore._since < STEP * 1.5:
			cmd.go(boss.global_position + (boss.global_position - spot).slide(Vector3.UP).normalized() * 6.0 \
					if boss._gore.charges > 0 else Vector3(0, 0, 7))
		var before := cmd.taken
		boss._process(STEP)
		await get_tree().physics_frame
		most = maxi(most, boss._gore.charges)
		panting = panting or (boss._gore.step == BulwarkGore.Step.SPENT
				and boss.anim_player.current_animation == "gate_march/pant" and boss.anim_player.speed_scale > 0.0)
		if cmd.taken > before:
			hurts += 1
	check(most == d.gore_charges and not boss.is_swinging(), "Three charges, then it is over (%d)" % most)
	check(hurts == d.gore_charges, "each one cuts who stands in it (%d)" % hurts)
	check(boss.health.hp == health and boss._gore._meter == null, "and he is none the worse")
	check(panting, "He heaves for breath after, not standing still")
	await _end(pair)


func _test_gore_lured() -> void:
	print("[23] Led across the axe, he runs onto it")
	for way: String in ["behind it", "in front of it"]:
		var pair: Array = await _broken(Vector3(0, 0, 7), 15)
		var boss: Bulwark = pair[0]
		var cmd: Commander = pair[1]
		boss.play_axe_gore()
		_until(boss, func() -> bool: return boss._gore.step == BulwarkGore.Step.AIM)
		var spot := boss._gore.axe_spot()
		if way == "behind it":
			_behind_axe(boss, cmd)
		else:
			# The charge goes through him to the axe: only a dodge saves him.
			cmd.go(spot.lerp(boss.global_position, 0.4))
		var health := boss.health.hp
		var lit := false
		for i in 300:
			if boss._gore.step == BulwarkGore.Step.REEL:
				break
			if way == "in front of it":
				cmd.is_dodging = boss._gore.step == BulwarkGore.Step.DASH
			boss._process(STEP)
			await get_tree().physics_frame
			if is_instance_valid(boss._gore._mark):
				lit = lit or (boss._gore._mark.material_override as StandardMaterial3D).albedo_color == BulwarkGore.MARK_LINED
		check(lit, "%s: the ring at the axe lights as it lines up" % way)
		check(boss._gore.step == BulwarkGore.Step.REEL and boss.health.hp < health,
				"%s: he hits it (%d)" % [way, health - boss.health.hp])
		check(cmd.taken == 0, "%s: unhurt" % way)
		check(_until(boss, func() -> bool: return not boss.is_swinging()), "%s: in time he gathers himself" % way)
		var model := boss.get_node(^"Model") as Node3D
		check(absf(model.rotation.x) < 0.01 and absf(model.rotation.z) < 0.01, "%s: standing straight" % way)
		check(boss._gear.lost_axe_at().is_finite(), "%s: the axe stays in the field" % way)
		await _end(pair)


func _test_gore_cut() -> void:
	print("[24] Cut short, its warning goes with it")
	var pair: Array = await _broken(Vector3(0, 0, 7), 15)
	var boss: Bulwark = pair[0]
	var cancelled: Array[StringName] = []
	var note := func(kind: StringName, _at: Vector3) -> void: cancelled.append(kind)
	EventBus.telegraph_cancelled.connect(note)
	boss.play_axe_gore()
	_until(boss, func() -> bool: return boss._gore._strip.is_finite())
	boss.stop_attack_sequence()
	check(cancelled == [&"stab"] and boss._gore._meter == null and not boss.is_swinging(), "Strip and bar gone")
	EventBus.telegraph_cancelled.disconnect(note)
	await _end(pair)


func _test_tremor() -> void:
	print("[25] With the gate gone the Iron Wall beats the ground: out, in, out")
	var bands: Array = []
	var note := func(_kind: StringName, _at: Vector3, inner: float, radius: float, _time: float) -> void:
		bands.append([inner, radius])
	EventBus.band_telegraph_started.connect(note)
	for way: String in ["answered", "stays close", "stays far", "dodges"]:
		var pair: Array = await _broken(Vector3(0, 0, 3), 9)
		var boss: Bulwark = pair[0]
		var cmd: Commander = pair[1]
		var d := boss.data as BossData
		if way == "answered":
			check(boss.lost_gate() and boss._pick_special() != BulwarkTremor.TREMOR, "Not on the heels of the break")
			boss._tremor.cool_down(d.tremor_first_delay)
			check(boss._pick_special() == BulwarkTremor.TREMOR, "Then he raises the mace")
		boss.play_gate_tremor()
		var centre := boss.global_position
		var close_blows := 0
		var hurts := 0
		var tugged := false
		var rose := false
		for i in 900:
			if not boss.is_swinging():
				break
			if boss._tremor.step == BulwarkTremor.Step.RAISE:
				var close := boss._tremor.is_close_blow()
				var far := way == "stays far" or (way == "answered" and close)
				cmd.go(centre + Vector3(0, 0, d.tremor_inner + 2.0 if far else 3.0))
				cmd.is_dodging = way == "dodges"
			var before := cmd.taken
			var landed := boss._tremor.beats
			var was_close := boss._tremor.is_close_blow()
			boss._process(STEP)
			await get_tree().physics_frame
			if boss._tremor.step == BulwarkTremor.Step.STUCK and boss.anim_player.speed_scale > 0.0:
				tugged = tugged or boss.anim_player.current_animation == "gate_march/tug"
				rose = rose or (tugged and boss.anim_player.current_animation == Bulwark.CLIP_SLAM_2H)
			if boss._tremor.beats > landed:
				close_blows += 1 if was_close else 0
			if cmd.taken > before:
				hurts += 1
		check(boss._tremor.beats == d.tremor_beats and not boss.is_swinging(), "%s: three blows, then over" % way)
		check(tugged and rose, "%s: stuck, he heaves at the mace, then stands up with it" % way)
		check(close_blows == 1 or close_blows == 2, "%s: turn about (%d of them close)" % [way, close_blows])
		if way == "stays close":
			check(hurts == close_blows, "staying close: caught by the close ones (%d)" % hurts)
		elif way == "stays far":
			check(hurts == d.tremor_beats - close_blows, "staying away: caught by the wide ones (%d)" % hurts)
		else:
			check(cmd.taken == 0, "%s: untouched" % way)
		await _end(pair)
	check(not bands.is_empty() and bands[0][0] < bands[0][1], "The wide blow is drawn with a safe middle")
	EventBus.band_telegraph_started.disconnect(note)


func _test_ai_hands_back() -> void:
	print("[26] Started by the AI, each hands back to the attack state when done")
	for case: Array in [[9, BulwarkTremor.TREMOR], [15, BulwarkGore.GORE]]:
		var pair: Array = await _broken(Vector3(0, 0, 3), case[0])
		var boss: Bulwark = pair[0]
		var d := boss.data as BossData
		boss.current_state = Enums.EnemyState.ATTACK
		boss.attack_recovery_timer = 0.0
		boss._start_move(case[1])
		check(_until(boss, func() -> bool: return not boss.is_swinging(), 20.0), "%s: it ends" % case[1])
		var rest: float = d.attack_recovery * (d.shield_broken_recovery_mult if boss.lost_gate() else 1.0)
		check(is_equal_approx(boss.attack_recovery_timer, rest / boss._combo_speed()),
				"%s: then it waits its recovery (%.2f s)" % [case[1], boss.attack_recovery_timer])
		await _end(pair)
