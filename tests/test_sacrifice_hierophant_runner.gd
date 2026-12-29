extends DemonBossTest
## The Sacrifice Hierophant on the real level: each of its moves warns first, does what it is for, and spares who
## leaves or uses its counter; its stages and its notches. What a cut or its death leaves, and the boss left to
## itself, are in test_sacrifice_hierophant_fight_runner and test_sacrifice_hierophant_alone_runner.

const LANE := 79.0
const FULL := 100000

var boss: SacrificeHierophant
var marks := 0
var clears := 0


## Counts the marks the boss lays on the ground, and those it takes back.
func watch() -> void:
	EventBus.telegraph_started.connect(func(kind: StringName, _p: Vector3, _r: float, _t: float) -> void: marks += 1 if DemonArea.is_mark(kind) else 0)
	EventBus.melee_telegraph_started.connect(func(kind: StringName, _o: Vector3, _f: Vector3, _r: float, _a: float, _w: float, _t: float) -> void:
		marks += 1 if DemonArea.is_mark(kind) else 0)
	EventBus.telegraph_cancelled.connect(func(kind: StringName, _p: Vector3) -> void: clears += 1 if DemonArea.is_mark(kind) else 0)


## Every cue moves the camera here, not only those of one or two moves: how each is felt is under test.
var _whole_feel := load("res://data/bosses/demon/sacrifice_hierophant_feel.tres") as BossFeel


func run() -> void:
	_whole_feel.shaking.clear()
	watch()
	await test_scythe_and_rain()
	await test_orbs()
	await test_victim()
	await test_offerlings()
	await test_altar()
	await test_chain()
	await test_drain()
	await test_trade()
	await test_spots()
	await test_seal()
	await test_last_rite()
	await test_stages()
	await test_body()
	await test_feel()


## A fresh idle boss that many metres from the commander, who stands on the open crossway.
func meet(gap: float, notches: int = 0) -> void:
	await clean()
	await put_commander(at(30.0, LANE))
	boss = spawn_boss(&"sacrifice_hierophant", at(30.0 + gap, LANE), true, notches) as SacrificeHierophant
	# It makes no move of its own after one it was told to make either.
	boss.data = boss.data.duplicate()
	boss.boss().attack_interval = 100000.0
	boss._target = commander
	await frames(3)
	# Where it was put, not where it walked to meanwhile.
	boss.global_position = at(30.0 + gap, LANE) + Vector3.UP * boss.global_position.y
	marks = 0
	clears = 0


## An ordinary demon that stands where it is put.
func demon(point: Vector3, kind: StringName = &"mana_leech") -> Enemy:
	var unit := (DarkPointGame.DEMONS[kind] as PackedScene).instantiate() as Enemy
	unit.position = point
	# Its death pays nothing: a new level would give the commander its real HP back.
	unit.reward_scale = Vector4.ZERO
	level.add_child(unit)
	unit.apply_wave_scale(1.0, 1.0, 1.0, 5)
	unit.spawn_grace = false
	unit.is_in_spawn_zone = false
	unit.change_state(Enums.EnemyState.ADVANCE)
	unit.set_physics_process(false)
	return unit


## As a tower does it.
func slay(unit: Enemy) -> void:
	unit.take_damage(DamageInfo.new(100000))


func hurt() -> int:
	return FULL - int(commander.health.hp)


func heal_up() -> void:
	commander.health.hp = FULL


func start(id: StringName) -> void:
	boss.start_move_id(id, commander)


func after(seconds: float) -> void:
	await until(func() -> bool: return boss.move == null or boss.move_time >= seconds, seconds + 2.0)


func over(seconds: float = 20.0) -> bool:
	return await until(func() -> bool: return boss.move == null, seconds)


func may(id: StringName, gap: float = 5.0) -> bool:
	return boss._may_use(boss.boss().find_move(id), gap)


func test_scythe_and_rain() -> void:
	await meet(3.0)
	start(&"blood_scythe")
	assert_true(marks == 1 and hurt() == 0, "the scythe marks its cone first")
	await over()
	assert_true(hurt() > 0, "then cuts who stayed")
	heal_up()
	start(&"blood_scythe")
	commander.global_position = at(30.0, LANE - 15.0)
	await over()
	assert_true(hurt() == 0, "and misses who left")
	await meet(8.0)
	start(&"blood_rain")
	await after(1.0)
	assert_true(marks >= 4 and hurt() == 0 and not left("BloodMover").is_empty(), "the rain marks circles and drops hang over them")
	await over()
	assert_true(marks == 9 and hurt() > 0, "nine of them come down, the first on the commander")
	assert_true(left("BloodMover").is_empty(), "and no drop stays")
	heal_up()
	marks = 0
	start(&"blood_rain")
	# On the run it is never where a drop was meant for it.
	await until(func() -> bool:
		commander.global_position = at(30.0, LANE - 20.0 - boss.move_time * 12.0) if boss.move != null else commander.global_position
		return boss.move == null, 10.0)
	assert_true(hurt() == 0, "who keeps running stays dry")


func orbs_hunting() -> Array[Node]:
	return left("BloodOrb").filter(func(orb: BloodOrb) -> bool: return orb.is_hunting())


func test_orbs() -> void:
	await meet(8.0)
	start(&"blood_orbs")
	await after(0.4)
	assert_true(left("BloodOrb").size() == 3 and orbs_hunting().is_empty(), "three orbs gather over it first")
	var hits := [0]
	var count := func(_amount: int, _info: DamageInfo) -> void: hits[0] += 1
	commander.health.damaged.connect(count)
	await until(func() -> bool: return left("BloodOrb").is_empty(), 12.0)
	commander.health.damaged.disconnect(count)
	assert_true(hits[0] == 3 and hurt() > 0, "each finds a commander who stands still, once (%d)" % hits[0])
	await meet(8.0)
	start(&"blood_orbs")
	await until(func() -> bool: return orbs_hunting().size() == 3, 5.0)
	var degrees := [LANE]
	await until(func() -> bool:
		# A plain run round the crossway, at the commander's own speed.
		degrees[0] -= rad_to_deg(6.0 * get_physics_process_delta_time() / 30.0)
		commander.global_position = at(30.0, degrees[0])
		return left("BloodOrb").is_empty(), 12.0)
	assert_true(hurt() == 0 and left("BloodOrb").is_empty(), "who runs is not caught, and their time runs out")
	await meet(8.0)
	commander.health.hp = 0
	boss.global_position = at(14.0, LANE)
	var hp := barrier.health.hp
	boss.start_move_id(&"blood_orbs", barrier)
	await until(func() -> bool: return boss.move == null and left("BloodOrb").is_empty(), 12.0)
	assert_true(barrier.health.hp < hp, "against the barrier they burst on it")


func test_victim() -> void:
	await meet(8.0)
	assert_true(not may(&"sacrifice_demon"), "nobody to sacrifice, no sacrifice")
	rules.raise_living_altar(8)
	rules.living_altar().global_position = commander.global_position + Vector3(2.0, 0.0, 0.0)
	assert_true(boss.rites.demons().is_empty() and not may(&"sacrifice_demon"), "the Living Altar and the boss are no demons to use up")
	# It would take the demons for itself.
	rules._drop_living_altar()
	var near := demon(at(30.0, LANE - 3.0))
	var far := demon(at(30.0, LANE - 30.0))
	near.spawn_grace = true
	assert_true(not may(&"sacrifice_demon"), "nor is one still on its way in")
	near.spawn_grace = false
	assert_true(may(&"sacrifice_demon") and boss.rites.find_victim() == near, "the demon beside the commander is")
	start(&"sacrifice_demon")
	await after(0.6)
	assert_true(left("VictimMark").size() == 1 and left("BloodThread").size() == 1 and not near.is_dead and hurt() == 0, "a circle and a thread point it out")
	near.global_position = at(30.0, LANE - 4.0)
	await frames(2)
	assert_true(flat((left("VictimMark")[0] as Node3D).global_position, near.global_position) < 0.2, "the circle goes with it")
	await over()
	assert_true(hurt() > 0 and (not is_instance_valid(near) or near.is_dead) and not far.is_dead, "it bursts and is gone, the others are not")
	assert_true(left("VictimMark").is_empty() and rules.spot_count() == 1, "it leaves only a black spot")
	near = demon(at(30.0, LANE - 3.0))
	heal_up()
	start(&"sacrifice_demon")
	await after(0.5)
	slay(near)
	await over()
	assert_true(hurt() == 0, "slain in time it does not burst")
	near = demon(at(30.0, LANE - 3.0))
	start(&"sacrifice_demon")
	await after(0.3)
	commander.global_position = at(30.0, LANE + 25.0)
	await over()
	assert_true(hurt() == 0 and (not is_instance_valid(near) or near.is_dead), "who gets away from it is not hurt")
	var plain := await _victim_damage(0)
	var fed := await _victim_damage(3)
	var most := await _victim_damage(5)
	var over_cap := await _victim_damage(9)
	assert_true(plain < fed and fed < most and most == over_cap, "each notch makes the burst stronger, up to five (%d %d %d %d)" % [plain, fed, most, over_cap])


func _victim_damage(notches: int) -> int:
	await meet(8.0, notches)
	demon(at(30.0, LANE - 3.0))
	start(&"sacrifice_demon")
	await over()
	return hurt()


func offerlings() -> Array[Node]:
	return get_tree().get_nodes_in_group(&"enemy").filter(func(unit: Node) -> bool: return unit is RingOfferling and not unit.is_dead)


func test_offerlings() -> void:
	await meet(8.0)
	assert_true(not may(&"call_offerlings"), "unhurt it calls for no blood")
	set_hp_share(boss, 0.7)
	assert_true(may(&"call_offerlings"), "hurt it does")
	start(&"call_offerlings")
	await after(0.5)
	assert_true(marks == 3 and offerlings().is_empty(), "three places are marked first")
	await over()
	var came := offerlings()
	assert_true(came.size() == 3 and came.all(func(unit: Enemy) -> bool: return flat(unit.global_position, boss.global_position) > 5.0), "three offerlings rise away from the ring")
	assert_true(not may(&"call_offerlings"), "not three more on top of them")
	var hp := boss.current_core_hp
	slay(came[0])
	slay(came[1])
	# It walks to the ring wherever that is by then.
	boss.global_position = at(33.0, LANE + 12.0)
	await until(func() -> bool: return offerlings().is_empty(), 20.0)
	assert_true(offerlings().is_empty() and boss.current_core_hp == hp + roundi(boss.max_core_hp * boss.own().offering_heal), "the one left alive gives its blood, the slain nothing")
	assert_true(rules.seals == 0, "and makes no Dark Seal")
	boss._set_core(boss.max_core_hp - 3)
	boss.heal_core(50)
	assert_true(boss.current_core_hp == boss.max_core_hp and boss.health.hp == boss.max_core_hp, "never past its whole")


func test_altar() -> void:
	await meet(8.0)
	var plain := boss.take_damage(sword_hit(100))
	start(&"raise_altar")
	await after(0.6)
	assert_true(marks == 1 and not boss.is_shielded(), "the place of the altar is marked first")
	await over()
	var shell := boss.find_child("Shell", true, false) as Node3D
	assert_true(boss.is_shielded() and shell.visible and left("BloodThread").size() == 1, "while it stands a shell is round the boss")
	assert_true(flat(boss.altar.global_position, boss.global_position) > 4.0 and flat(boss.altar.global_position, Vector3.ZERO) > 8.5, "it stands to the side, off the barrier")
	var less := boss.take_damage(sword_hit(100))
	assert_true(less > 0 and less <= plain * 0.5, "which takes most of a blow (%d of %d)" % [less, plain])
	assert_true(not may(&"raise_altar") and boss.rites.demons().is_empty(), "one altar at a time, and it is no demon")
	boss.altar.take_damage(sword_hit(100000))
	await frames(4)
	assert_true(not boss.is_shielded() and not shell.visible and boss.take_damage(sword_hit(100)) == plain, "broken, the shield is gone")
	assert_true(left("BloodThread").is_empty(), "with its thread")


func test_chain() -> void:
	await meet(5.0)
	start(&"blood_chain")
	await after(0.5)
	assert_true(left("BloodChain").size() == 1 and not (left("BloodChain")[0] as BloodChain).tied and hurt() == 0, "the thread runs out first")
	await over()
	var chain := left("BloodChain")[0] as BloodChain
	assert_true(chain.tied and hurt() == 0 and not may(&"blood_chain"), "it ties the commander, who is not hurt near the boss")
	commander.global_position = boss.feet() - at(1.0, LANE) * 9.5 + Vector3.UP * 0.05
	await until(func() -> bool: return hurt() > 0, 2.0)
	await frames(45)
	assert_true(hurt() > 0 and flat(commander.global_position, boss.global_position) < 8.0, "past its end it is hurt and dragged back (%.1f m)" % flat(commander.global_position, boss.global_position))
	await until(func() -> bool: return left("BloodChain").is_empty(), 9.0)
	assert_true(left("BloodChain").is_empty(), "it holds its time only")
	await meet(5.0)
	start(&"blood_chain")
	commander.global_position = at(30.0, LANE - 25.0)
	await over()
	assert_true(left("BloodChain").is_empty() and hurt() == 0, "who is out of reach in time is not tied")


func test_drain() -> void:
	await meet(4.0)
	set_hp_share(boss, 0.7)
	var hp := boss.current_core_hp
	start(&"ring_of_sacrifice")
	await after(1.0)
	assert_true(marks == 1 and hurt() == 0, "the ring is marked first")
	await after(3.0)
	var early := hurt()
	assert_true(early > 0 and boss.current_core_hp == hp + early, "inside the commander bleeds and the boss drinks as much")
	commander.global_position = at(30.0, LANE - 20.0)
	await frames(2)
	early = hurt()
	await over()
	assert_true(hurt() == early and left("MeshInstance3D").all(func(node: Node) -> bool: return node.name != &"DrainRing"), "outside it does not, and the ring goes out")
	await meet(4.0, 5)
	set_hp_share(boss, 0.7)
	start(&"ring_of_sacrifice")
	await after(1.3)
	var fed := hurt()
	await meet(4.0)
	set_hp_share(boss, 0.7)
	start(&"ring_of_sacrifice")
	await after(1.3)
	assert_true(fed > hurt() and hurt() > 0, "notches make it drink more (%d, %d)" % [hurt(), fed])


func test_trade() -> void:
	await meet(12.0)
	set_hp_share(boss, 0.55)
	await frames(2)
	assert_true(not may(&"trade_lives", 12.0), "nobody to trade places with")
	var unit := demon(at(30.0, LANE - 3.5))
	assert_true(may(&"trade_lives", 12.0), "a demon by the commander will do")
	var own_place := boss.feet()
	var its_place := unit.global_position
	start(&"trade_lives")
	await after(0.5)
	assert_true(left("VictimMark").size() == 2 and flat(boss.feet(), own_place) < 0.3 and hurt() == 0, "both are marked first")
	await over()
	assert_true(flat(boss.feet(), its_place) < 1.0 and flat(unit.global_position, own_place) < 1.0 and hurt() > 0, "then they change places, and the ground there is hit")
	await meet(12.0)
	unit = demon(at(30.0, LANE - 3.5))
	own_place = boss.feet()
	start(&"trade_lives")
	await after(0.5)
	slay(unit)
	await over()
	assert_true(flat(boss.feet(), own_place) < 0.3 and hurt() == 0, "slain in time, it stays where it was")


func test_spots() -> void:
	await meet(9.0)
	assert_true(not may(&"grasp_spots", 9.0), "no black spots, no hands")
	rules.drop_spot(at(30.0, LANE))
	rules.drop_spot(at(30.0, LANE - 9.0))
	rules.drop_spot(at(30.0, LANE - 40.0))
	assert_true(may(&"grasp_spots", 9.0), "with some near the commander it calls them")
	start(&"grasp_spots")
	await after(0.7)
	assert_true(marks == 2 and rules.spot_count() == 1 and hurt() == 0, "those near are marked and used up, the far one stays")
	await over()
	assert_true(hurt() > 0 and commander.status.strength(StatusComponent.SLOW) > 0.0, "a hand strikes and slows who stands there")
	await until(func() -> bool: return left("BloodMover").is_empty(), 3.0)
	assert_true(left("BloodMover").is_empty(), "then sinks again")
	heal_up()
	rules.drop_spot(at(30.0, LANE))
	start(&"grasp_spots")
	commander.global_position = at(30.0, LANE - 20.0)
	await over()
	assert_true(hurt() == 0, "who walks off the spot is not held")


func _ready_seal() -> Array[Enemy]:
	await meet(8.0)
	set_hp_share(boss, 0.55)
	await frames(2)
	var units: Array[Enemy] = []
	for i in 3:
		units.append(demon(at(30.0, LANE - 5.0 - 4.0 * i)))
	return units


func test_seal() -> void:
	await meet(8.0)
	set_hp_share(boss, 0.55)
	await frames(2)
	demon(at(30.0, LANE - 5.0))
	assert_true(not may(&"death_seal"), "no seal without enough demons to break it by")
	var units := await _ready_seal()
	assert_true(may(&"death_seal"), "three near the commander are enough")
	start(&"death_seal")
	await over()
	assert_true(boss.is_sealing() and not may(&"death_seal") and hurt() == 0, "the seal counts down on the commander")
	var count := boss.seal._count as Label3D
	assert_true(count.text.to_int() >= 4 and count.text.to_int() <= 6, "in numbers over its head (%s)" % count.text)
	commander.global_position = at(30.0, LANE + 6.0)
	await frames(3)
	assert_true(flat(boss.seal.global_position, commander.global_position) < 0.3, "it goes along")
	await until(func() -> bool: return not boss.is_sealing(), 9.0)
	assert_true(hurt() > boss.boss().base_damage, "and goes off at the end (%d)" % hurt())
	units = await _ready_seal()
	start(&"death_seal")
	await over()
	slay(units[0])
	await frames(3)
	assert_true(boss.is_sealing() and boss.seal.kills_left == 1, "one demon slain is not enough")
	units[2].cull(&"SACRIFICED")
	await frames(3)
	assert_true(boss.is_sealing() and boss.seal.kills_left == 1, "one the boss used up does not count")
	slay(units[1])
	await frames(3)
	assert_true(not boss.is_sealing() and hurt() == 0, "two break the seal")
	await _ready_seal()
	start(&"death_seal")
	await over()
	for i in 3:
		assert_true(boss.is_sealing(), "the seal stands before hit %d" % (i + 1))
		boss.take_damage(sword_hit(10))
	await until(func() -> bool: return false, 7.0)
	assert_true(not boss.is_sealing() and hurt() == 0, "three hits on the boss break it too")


func test_last_rite() -> void:
	await meet(3.0)
	set_hp_share(boss, 0.4)
	await frames(2)
	assert_true(not may(&"last_rite"), "the last rite waits for the last quarter")
	set_hp_share(boss, 0.24)
	await frames(2)
	assert_true(may(&"last_rite"), "then it comes")
	var hp := boss.current_core_hp
	start(&"last_rite")
	await after(1.0)
	assert_true(left("BloodPulse").size() == 1 and hurt() == 0 and boss.current_core_hp < hp, "it bleeds itself, and the first band shows on the ground")
	await after(1.3)
	assert_true(hurt() > 0, "who stands in the band is hit")
	heal_up()
	# In step with the rings: always in the band that was struck last.
	await until(func() -> bool:
		commander.global_position = _safe_spot()
		return boss.move == null and left("BloodPulse").is_empty(), 20.0)
	assert_true(hurt() == 0, "between the bands there is safe ground")
	assert_true(boss.current_core_hp < hp - 50, "it has lost a part of its HP to it (%d of %d)" % [hp - boss.current_core_hp, hp])
	boss._set_core(ceili((boss.max_core_hp + boss.max_armor_hp) * boss.own().rite_floor) + 3)
	start(&"last_rite")
	await over()
	assert_true(not boss.is_dead and boss.current_core_hp == ceili((boss.max_core_hp + boss.max_armor_hp) * boss.own().rite_floor), "but never the last of it")


## The middle of a band that no pulse is about to strike.
func _safe_spot() -> Vector3:
	var taken: Array[int] = []
	for pulse: BloodPulse in left("BloodPulse"):
		taken.append(pulse.step())
	for step in range(0, 6):
		if not taken.has(step):
			return boss.feet() - at(1.0, LANE) * (boss.own().rite_from + boss.own().rite_band * (step + 0.5)) + Vector3.UP * 0.05
	return commander.global_position


func test_stages() -> void:
	await meet(9.0)
	var stood := boss.feet()
	await until(func() -> bool: return false, 2.0)
	assert_true(flat(boss.feet(), stood) < 0.4, "in the first stage it stays in its ring")
	assert_true(not may(&"trade_lives", 9.0) and not may(&"last_rite", 9.0), "with the moves of that stage")
	set_hp_share(boss, 0.55)
	await until(func() -> bool: return flat(boss.feet(), stood) > 2.0, 4.0)
	assert_true(boss.stage == 2 and flat(boss.feet(), stood) > 2.0, "in the second it walks after the commander")
	assert_true(flat((boss._ring as Node3D).global_position, boss.feet()) < 0.1 and boss._ring.visible, "and takes the ring along")
	set_hp_share(boss, 0.2)
	await frames(2)
	assert_true(boss.stage == 3, "the third follows")
	await meet(20.0)
	stood = boss.feet()
	await until(func() -> bool: return flat(boss.feet(), stood) > 1.5, 4.0)
	assert_true(boss.stage == 1 and flat(boss.feet(), stood) > 1.5, "a commander far off is walked after in the first stage too")
	await clean()


## Its body says which move comes, is cut out of a trade of places whole, and every sound it asks for is there.
func test_body() -> void:
	await meet(8.0)
	var poses := {}
	for m in boss.boss().moves:
		poses[m.pose] = true
		assert_true(HierophantPoses.POSES.has(m.pose), "%s has a pose of its own (%s)" % [m.id, m.pose])
	assert_true(poses.size() == boss.boss().moves.size(), "no two moves share one")
	var model := boss.find_children("*", "SacrificeHierophantModel", true, false)[0] as SacrificeHierophantModel
	var hand := model.find_child("HandL", true, false) as Node3D
	var fore := model.find_child("ForeL", true, false) as Node3D
	var arm := model.find_child("ArmL", true, false) as Node3D
	var upper := arm.global_position.distance_to(fore.global_position)
	var lower := fore.global_position.distance_to(hand.global_position)
	start(&"blood_orbs")
	await after(0.7)
	assert_true(hand.global_position.y > arm.global_position.y, "the hand goes up over the shoulder to call the orbs")
	assert_true(absf(arm.global_position.distance_to(fore.global_position) - upper) < 0.02 and absf(fore.global_position.distance_to(hand.global_position) - lower) < 0.02,
			"the arm bends and does not stretch")
	await until(func() -> bool: return boss.move == null, 5.0)
	var side := boss.global_basis.x
	await until(func() -> bool:
		boss.global_position += side * 2.6 * get_physics_process_delta_time()
		return false, 1.0)
	assert_true(model._heap_low.length() > 0.2, "the heap trails behind on its way (%.2f m)" % model._heap_low.length())
	boss.rotation.y += PI * 0.5
	await frames(2)
	assert_true(absf(model._yaw) > 0.8, "its body comes round after the boss has turned")
	await until(func() -> bool: return absf(model._yaw) < 0.1, 2.0)
	assert_true(absf(model._yaw) < 0.1, "and then looks the same way")
	await meet(12.0)
	set_hp_share(boss, 0.55)
	await frames(2)
	var unit := demon(at(30.0, LANE - 3.5))
	var shown := unit.get_node(^"Model") as Node3D
	start(&"trade_lives")
	await after(0.85)
	assert_true(left("BloodCloud").size() == 2, "two clouds cross over in a trade")
	boss.stop_attack_sequence()
	await until(func() -> bool: return false, 0.5)
	model = boss.find_children("*", "SacrificeHierophantModel", true, false)[0] as SacrificeHierophantModel
	assert_true(left("BloodCloud").is_empty() and shown.visible and model._form == 1.0, "cut short, both have their bodies back")
	for entry in HierophantVoice.LIBRARY.entries:
		assert_true(entry.stream != null, "the sound %s is there" % entry.id)


## A heavy blow holds the game for an instant and strikes the camera, more when it reached the commander; one that comes
## many times in a row never holds it.
func test_feel() -> void:
	var shakes: Array[Array] = []
	var on_shake := func(force: float, source: StringName) -> void: shakes.append([force, source])
	EventBus.screen_shake_requested.connect(on_shake)
	await meet(3.0)
	shakes.clear()
	start(&"blood_scythe")
	var held := await _held_in_move()
	var full := _strongest(shakes)
	assert_true(held and full[1] == BossFeelPlayer.HEAVY, "the scythe holds the game as it bites and strikes the camera")
	await meet(3.0)
	shakes.clear()
	start(&"blood_scythe")
	commander.global_position = at(30.0, LANE - 12.0)
	held = await _held_in_move()
	assert_true(not held and _strongest(shakes)[0] < full[0], "dodged it holds nothing, and shakes less")
	await meet(8.0)
	shakes.clear()
	start(&"blood_rain")
	held = false
	# At the pace of the game: a shake dies down in real time.
	while boss.move != null:
		await get_tree().physics_frame
		held = held or TimeManager.is_hit_stopped()
	assert_true(not held and hurt() > 0 and shakes.size() > 3, "the drops of the rain only shake it, one by one")
	GameState._settings[&"reduce_flash"] = true
	await meet(3.0)
	shakes.clear()
	start(&"blood_scythe")
	held = await _held_in_move()
	GameState._settings[&"reduce_flash"] = false
	assert_true(not held and _strongest(shakes)[0] < full[0] * 0.6, "with flashing reduced nothing is held, and the shake is halved")
	await meet(3.0)
	shakes.clear()
	boss.feel(&"stage", true, commander.global_position)
	boss.feel(&"scythe_fall", false, commander.global_position)
	var most := boss.felt.level()
	for i in 12:
		await get_tree().process_frame
		most = maxf(most, boss.felt.level())
	assert_true(most <= boss.own().feel.find_cue(&"stage").strength(true) + 0.001 and shakes.size() == 2, "two blows at once are felt as the stronger one (%.2f)" % most)
	# A blow falls in a physics step; what it asks for must last all the same.
	await get_tree().create_timer(TimeManager.HIT_STOP_MAX + TimeManager.HIT_STOP_GAP + 0.1, true, false, true).timeout
	await frames(1)
	boss.feel(&"altar_broken", true, commander.global_position)
	await _until_held(true)
	var began := Time.get_ticks_msec()
	await _until_held(false)
	var lasted := Time.get_ticks_msec() - began
	assert_true(lasted >= 50, "a hit stop of 70 ms is not over at once (%d ms)" % lasted)
	EventBus.screen_shake_requested.disconnect(on_shake)
	await clean()


## Real seconds: a held game does not get on with its own.
func _until_held(wanted: bool) -> void:
	var gives_up := Time.get_ticks_msec() + 1500
	while TimeManager.is_hit_stopped() != wanted and Time.get_ticks_msec() < gives_up:
		await get_tree().process_frame


## Whether the game was held at any time in the running move.
func _held_in_move() -> bool:
	var held := [false]
	await until(func() -> bool:
		held[0] = held[0] or TimeManager.is_hit_stopped()
		return boss.move == null, 10.0)
	return held[0]


func _strongest(shakes: Array[Array]) -> Array:
	var best: Array = [0.0, &""]
	for shake in shakes:
		if shake[0] > best[0]:
			best = shake
	return best
