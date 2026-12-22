extends DemonBossTest
## The Demon Lord in its armour and in its true body, on the real level: each move warns, hits who stays, misses who
## leaves and leaves nothing behind when it is cut short; the stages; the fight on its own. The rite has its own runner.

const CENTRE := Vector2(31.0, 79.0)

var lord: DemonLord
var _marks: Array = []


func run() -> void:
	EventBus.telegraph_started.connect(func(kind: StringName, _p: Vector3, _r: float, _t: float) -> void: _marks.append(kind))
	EventBus.melee_telegraph_started.connect(func(kind: StringName, _p: Vector3, _f: Vector3, _r: float, _a: float, _w: float, _t: float) -> void:
		_marks.append(kind))
	test_data()
	await test_armour_moves()
	await test_chain()
	await test_throne()
	await test_glide()
	await test_pounce()
	await test_combo()
	await test_eye()
	await test_ruin()
	await test_cut()
	await test_stages()
	await test_alone()


## The lord in the open crossway with the commander so many metres from it, at a share of its HP.
func setup(gap: float, share: float = 1.0, notches: int = 0) -> void:
	await clean()
	await put_commander(at(CENTRE.x, CENTRE.y))
	lord = spawn_boss(&"demon_lord", at(CENTRE.x, CENTRE.y) + side() * gap, true, notches) as DemonLord
	if share < 1.0:
		set_hp_share(lord, share)
	await frames(3)
	_marks.clear()
	commander.health.hp = 100000


## Along the ring road, square to the way out from the barrier.
func side() -> Vector3:
	return at(1.0, CENTRE.y + 90.0)


func hurt() -> bool:
	return commander.health.hp < 100000


## Starts a move and takes the commander far off as soon as it warned.
func play_and_leave(id: StringName, seconds: float = 0.1) -> void:
	lord.start_move_id(id, commander)
	await until(func() -> bool: return lord.move_time >= seconds, 5.0)
	commander.global_position = at(31.0, 40.0)
	await until(func() -> bool: return lord.move == null, 25.0)


func over() -> bool:
	return await until(func() -> bool: return lord.move == null, 25.0)


func test_data() -> void:
	var data := load("res://data/bosses/demon/demon_lord.tres") as DemonLordData
	var ids := {}
	var sound := true
	for m in data.moves:
		ids[m.id] = true
		sound = sound and (m.windup >= 0.6 or m.id == &"lord_combo") and m.power <= 2.2
	assert_true(ids.size() == 16 and sound, "sixteen moves, none without a wind-up")
	assert_true(data.armor_hp + data.core_hp == 2000 and is_equal_approx(data.armor_hp / 2000.0, 1.0 - data.stages[0]), "the armour is the first stage")


func test_armour_moves() -> void:
	for id: StringName in [&"great_cleave", &"wide_sweep", &"armour_stomp"]:
		await setup(2.8)
		lord.start_move_id(id, commander)
		assert_true(_marks.has(DemonArea.MARK) and not hurt(), "%s warns first" % id)
		await over()
		assert_true(hurt(), "%s hits who stays" % id)
		await setup(2.8)
		await play_and_leave(id)
		assert_true(not hurt(), "%s misses who leaves" % id)


func test_chain() -> void:
	await setup(9.0)
	lord.start_move_id(&"lord_chain", commander)
	var seen := [false]
	await until(func() -> bool:
		seen[0] = seen[0] or not left("LordLinks").is_empty()
		return lord.move == null, 10.0)
	await frames(20)
	var gap := flat(commander.global_position, lord.global_position)
	assert_true(hurt() and seen[0] and gap < 6.0 and gap > 1.5, "the chain hits and drags the commander up to the lord (%.1f m)" % gap)
	assert_true(left("LordLinks").is_empty(), "then it is gone")
	await setup(9.0)
	await play_and_leave(&"lord_chain")
	assert_true(not hurt(), "beside it nobody is caught")


func test_throne() -> void:
	await setup(3.0)
	lord.start_move_id(&"throne_of_fire", commander)
	var ground: DemonArea = lord._marks[0]
	var out := -ground.way
	assert_true(is_equal_approx(ground.arc_deg, 300.0) and lord.clear_way(out, ground.reach) >= ground.reach, "the fire leaves one way out over open ground")
	commander.global_position = lord.feet() + out * 4.0
	await until(func() -> bool: return lord.move_time >= 2.4, 5.0)
	assert_true(not hurt(), "in the gap the commander is safe, from the fire that stays too")
	assert_true(left("DemonPool").size() == 1, "which burns on")
	commander.global_position = lord.feet() - out * 4.0
	await frames(60)
	assert_true(hurt(), "and hurts whoever steps into it")
	await setup(3.0)
	lord.start_move_id(&"throne_of_fire", commander)
	commander.global_position = lord.feet() - (-(lord._marks[0] as DemonArea).way) * 4.0
	await until(func() -> bool: return lord.move_time >= 1.6, 5.0)
	assert_true(hurt(), "anywhere else round it hurts")
	var sides := {}
	for i in 12:
		lord.stop_attack_sequence()
		lord.start_move_id(&"throne_of_fire", commander)
		sides[roundi(rad_to_deg(atan2(lord._marks[0].way.x, lord._marks[0].way.z)) / 30.0)] = true
	assert_true(sides.size() > 3, "the way out is on another side each time")


func test_glide() -> void:
	await setup(8.0, 0.25)
	var from := lord.feet()
	lord.start_move_id(&"wing_glide", commander)
	assert_true(_marks.has(DemonArea.MARK) and lord.feet().is_equal_approx(from), "the glide warns before it goes")
	await over()
	assert_true(hurt() and flat(from, lord.feet()) > 6.0, "it goes through the commander")
	assert_true(left("DemonPool").size() == 1 and lord.lift == 0.0 and lord.collision_layer != 0, "leaves its fire and stands again")
	await setup(8.0, 0.25)
	await play_and_leave(&"wing_glide")
	assert_true(not hurt(), "who leaves the strip is not hit")
	await clean()
	await put_commander(at(12.0, 79.0))
	lord = spawn_boss(&"demon_lord", at(20.0, 79.0)) as DemonLord
	set_hp_share(lord, 0.25)
	await frames(2)
	await play(lord, &"wing_glide")
	assert_true(lord.barrier_gap(lord.feet()) > 1.0, "it stops before the barrier")


func test_pounce() -> void:
	await setup(8.0, 0.25)
	lord.start_move_id(&"pounce", commander)
	await until(func() -> bool: return lord.move_time >= 1.2, 5.0)
	assert_true(lord.lift > 1.0 and left("MeshInstance3D").any(func(n: Node) -> bool: return n.name.begins_with("LordShadow")), "it leaps, its shadow on the ground")
	assert_true(flat(lord.feet(), commander.global_position) < 3.0 and lord._marks.is_empty(), "which follows the commander")
	var hp := lord.current_core_hp
	lord.take_damage(sword_hit(20))
	assert_true(lord.current_core_hp < hp, "the sword still reaches it")
	await until(func() -> bool: return lord.move_time >= 1.6, 5.0)
	var spot := lord.feet()
	assert_true(lord._marks.size() == 1, "then stops and marks where it lands")
	await over()
	assert_true(hurt() and lord.feet().distance_to(spot) < 1.5 and lord.lift == 0.0, "and lands there")
	await setup(8.0, 0.25)
	await play_and_leave(&"pounce", 1.6)
	assert_true(not hurt(), "not on who has left")


func test_combo() -> void:
	await setup(2.8, 0.25)
	lord.start_move_id(&"lord_combo", commander)
	var blows := [0]
	var was := [0]
	await until(func() -> bool:
		if lord._marks.size() > was[0]:
			blows[0] += 1
		was[0] = lord._marks.size()
		return lord.move == null or lord.pose == &"kneel", 15.0)
	var tired := lord.move_time
	assert_true(blows[0] == 3 and hurt(), "three blows of the first stage in a row (%d)" % blows[0])
	await over()
	assert_true(tired > 0.0 and lord.boss().find_move(&"lord_combo").recover >= 2.5, "then it rests")
	assert_true(is_equal_approx(lord.boss().find_move(&"great_cleave").windup, 1.1), "the moves themselves keep their numbers")


func test_eye() -> void:
	await setup(6.0, 0.25)
	var to_lord := lord.feet() - commander.global_position
	commander.face_toward(to_lord)
	assert_true(lord.is_seen_by_eye(commander), "facing it is being seen")
	commander.face_toward(-to_lord)
	assert_true(not lord.is_seen_by_eye(commander), "a turned back is not")
	commander.face_toward(to_lord)
	lord.start_move_id(&"abyss_eye", commander)
	await until(func() -> bool: return lord.move_time >= 1.8, 5.0)
	var eye := left("LordEye")
	assert_true(eye.size() == 1 and (eye[0] as LordEye)._dark.color.a > 0.3 and not commander.is_stunned, "the eye opens and the picture darkens")
	await until(func() -> bool: return commander.is_stunned or lord.move == null, 3.0)
	assert_true(commander.is_stunned, "who looks is stunned")
	await over()
	assert_true(left("LordEye").is_empty(), "the eye is gone")
	commander.status.clear()
	await setup(6.0, 0.25)
	commander.face_toward(commander.global_position - lord.feet())
	await play(lord, &"abyss_eye")
	assert_true(not commander.is_stunned, "who looks away is not")
	var pillar := get_tree().get_nodes_in_group(DemonLord.PILLAR_GROUP)[6] as Node3D
	var out := (pillar.global_position * Vector3(1.0, 0.0, 1.0)).normalized()
	commander.global_position = pillar.global_position * Vector3(1.0, 0.0, 1.0) + out * 3.0
	lord.global_position = pillar.global_position * Vector3(1.0, 0.0, 1.0) - out * 5.0
	commander.face_toward(-out)
	await frames(2)
	assert_true(not lord.is_seen_by_eye(commander), "nor who stands behind a pillar")
	assert_true(lord.has_cover_near(commander, 2.0), "near a pillar it may use the eye")
	commander.global_position = at(20.0, 79.0)
	assert_true(not lord.has_cover_near(commander, 0.5), "far from one it may not")


func test_ruin() -> void:
	await setup(6.0, 0.08)
	var m := lord.boss().find_move(&"black_apocalypse")
	assert_true(lord._may_use(m, 6.0) == (lord._target == commander), "below a tenth of its HP it may bring the ruin")
	var spots := lord.ruin_spots(m)
	var apart := true
	for i in spots.size():
		for k in i:
			apart = apart and flat(spots[i][0], spots[k][0]) >= m.size * 2.0 + 2.0
	assert_true(spots.size() >= 5 and apart, "circles all over with ground between them (%d)" % spots.size())
	assert_true(flat(spots.filter(func(s: Array) -> bool: return s[1] == 0)[0][0], commander.global_position) < 0.1, "one on the commander")
	lord.start_move_id(&"black_apocalypse", commander)
	var landed := [0]
	var up := [false]
	await until(func() -> bool:
		if lord.lift > 0.0:
			up[0] = true
		elif up[0]:
			landed[0] += 1
			up[0] = false
		return lord.move == null, 25.0)
	assert_true(hurt() and landed[0] >= 3, "it comes down after each of three waves (%d)" % landed[0])
	assert_true(lord._cooldowns[&"black_apocalypse"] > 20.0, "and does not do it again soon")
	set_hp_share(lord, 0.2)
	lord._cooldowns.clear()
	assert_true(not lord._may_use(m, 6.0), "above a tenth never")


func test_cut() -> void:
	for id: StringName in [&"throne_of_fire", &"lord_chain", &"wing_glide", &"pounce", &"lord_combo", &"abyss_eye", &"black_apocalypse"]:
		await setup(6.0, 0.25)
		lord.start_move_id(id, commander)
		await until(func() -> bool: return lord.move_time >= 0.5, 5.0)
		lord.stop_attack_sequence()
		# Nothing of its own accord while the test looks for what the cut move still does.
		lord._rest = 100000.0
		await frames(3)
		var clear := lord.placed().is_empty() and lord.lift == 0.0 and lord.collision_layer != 0 and lord._marks.is_empty()
		await frames(110)
		assert_true(clear and not hurt() and not commander.is_stunned, "%s cut short leaves nothing" % id)


func test_stages() -> void:
	await setup(6.0)
	var model := lord.find_child("DemonLordModel", true, false) as DemonLordModel
	var plate := model.find_child("PlateChest", true, false) as Node3D
	var wing := model.find_child("WingL", true, false) as Node3D
	assert_true(plate.visible and not wing.visible, "it comes in armour")
	set_hp_share(lord, 0.6)
	await frames(3)
	assert_true(lord.stage == 2 and plate.visible, "the rite is held in armour")
	set_hp_share(lord, 0.28)
	await frames(3)
	assert_true(lord.stage == 3 and not plate.visible and wing.visible, "the true body has wings and no armour")
	lord.start_move_id(&"pounce", commander)
	await frames(10)
	lord.kill_as_commander()
	await frames(4)
	assert_true(lord.is_dead and left("LordShadow").is_empty() and get_tree().get_nodes_in_group(&"enemy").is_empty(), "dead it leaves nothing")
	await until(func() -> bool: return get_tree().get_nodes_in_group(&"boss").is_empty(), 3.0)


## Left to itself in its first and its last stage it plays different moves and stays on the ground it can walk.
func test_alone() -> void:
	for share: float in [1.0, 0.25]:
		await setup(6.0, share)
		var played := {}
		var worst := [INF, 0.0]
		lord.move_started.connect(func(id: StringName) -> void: played[id] = true)
		lord._rest = 0.0
		await until(func() -> bool:
			worst[0] = minf(worst[0], lord.barrier_gap(lord.feet()))
			var map := lord.get_world_3d().navigation_map
			worst[1] = maxf(worst[1], flat(NavigationServer3D.map_get_closest_point(map, lord.feet()), lord.feet()))
			return false, 25.0)
		assert_true(played.size() >= 3, "at %d%% it plays its moves: %s" % [roundi(share * 100.0), played.keys()])
		assert_true(worst[0] > 0.5 and worst[1] < 2.0, "never in the barrier nor off the ground (%.1f, %.1f)" % worst)
	await clean()
