extends DemonBossTest
## The body, the pictures and the voice of the Black Dragon on the real level:
## - its motions name bones it has, every sound it asks for is there
## - its feet stay where they stand as it walks, its wings fold and spread as one mesh, its tail keeps out of the ground
## - a blow starts at the root and ends at the tip: neck and tail come one part after the other
## - fire orbs leave its mouth; its roar has no heat in it; the last stage adds smoke, embers and light
## - a move cut short takes its pictures and its voice with it

const HOME_DEG := 79.0
## Metres a second a standing foot may slip while it walks at 2.6.
const MOST_SLIP := 0.45


func run() -> void:
	# Its hit stops would write over the pace of until(); test_black_dragon_feel_runner is about them.
	TimeManager._stop_ready_at = INF
	waves.process_mode = Node.PROCESS_MODE_DISABLED
	test_lists()
	await test_walk()
	await test_turn()
	await test_wings()
	await test_claw()
	await test_order()
	await test_tail_clear()
	await test_orbs()
	await test_breath_follows()
	await test_nova()
	await test_round()
	await test_gates()
	await test_chase()
	await test_roar()
	await test_last_stage()
	await test_cut()


func _meet(metres: float) -> BlackDragon:
	await put_commander(at(30.0, HOME_DEG + rad_to_deg(metres / 30.0)))
	commander.status.clear()
	return spawn_boss(&"black_dragon", at(30.0, HOME_DEG)) as BlackDragon


func _wait(seconds: float) -> void:
	var left := seconds
	while left > 0.0:
		await get_tree().process_frame
		left -= get_process_delta_time()


func test_lists() -> void:
	var model := (load("res://entities/enemy/demon/boss/models/black_dragon_model.tscn") as PackedScene).instantiate() as BlackDragonModel
	level.add_child(model)
	var strange: Array[String] = []
	for motion in BlackDragonMotions.MOTIONS:
		for bone: String in BlackDragonMotions.keys.tracks_of(motion):
			if not model.rig.has(bone) and not BlackDragonModel.PLACED.has(bone) and bone != "Lean" and bone != "Wings":
				strange.append("%s %s" % [motion, bone])
	assert_true(strange.is_empty(), "every motion moves parts it has %s" % [strange])
	model.free()
	var data := load("res://data/bosses/demon/black_dragon.tres") as BlackDragonData
	var still := data.moves.filter(func(m: DemonBossMove) -> bool: return not BlackDragonMotions.MOTIONS.has(m.pose)).map(func(m: DemonBossMove) -> StringName: return m.id)
	assert_true(still.is_empty(), "every move has a motion %s" % [still])
	var missing: Array[String] = []
	for cue: StringName in BlackDragon.Sfx.CUES:
		var takes: int = BlackDragon.Sfx.CUES[cue][1]
		for i in takes:
			var file := String(cue) if takes == 1 else "%s_%d" % [cue, i + 1]
			if not ResourceLoader.exists(BlackDragon.Sfx.PATH % file):
				missing.append(file)
	assert_true(missing.is_empty(), "every sound is there %s" % [missing])


## It walks up by itself. A foot is watched from the moment it is put down until it is lifted again.
func test_walk() -> void:
	var boss := await _meet(24.0)
	var body := boss._body
	var steps := [0]
	body.stepped.connect(func(_at: Vector3) -> void: steps[0] += 1)
	var put_down := {}
	var slips: Array[float] = []
	var seconds := 0.0
	var from := boss.global_position
	while seconds < 4.0:
		await get_tree().process_frame
		seconds += get_process_delta_time()
		for foot: String in BlackDragonModel.FEET:
			var spot := body.mark(foot).global_position
			var stands: bool = body._down[foot]
			if stands and not put_down.has(foot) and seconds > 1.5:
				put_down[foot] = [spot, seconds, spot]
			elif stands and put_down.has(foot):
				put_down[foot][2] = spot
			elif put_down.has(foot):
				if seconds - put_down[foot][1] > 0.3:
					slips.append(flat(put_down[foot][0], put_down[foot][2]) / (seconds - put_down[foot][1]))
				put_down.erase(foot)
	var slip: float = slips.reduce(func(sum: float, one: float) -> float: return sum + one, 0.0) / maxf(slips.size(), 1.0)
	assert_true(flat(boss.global_position, from) > 7.0 and slips.size() >= 6 and slip < MOST_SLIP, "a standing foot stays where it is (%.2f m/s over %d steps)" % [slip, slips.size()])
	assert_true(steps[0] >= 6, "each step is told of (%d)" % steps[0])
	await clean()


## The boss faces another way in an instant; its body gathers speed, comes round and is still again.
func test_turn() -> void:
	var boss := await _meet(8.0)
	boss.set_physics_process(false)
	await _wait(0.5)
	var body := boss._body
	boss.rotation.y += 2.4
	await get_tree().process_frame
	var behind := absf(body.rotation.y)
	var fastest := 0.0
	var tail := 0.0
	var seconds := 0.0
	while seconds < 1.6:
		await get_tree().process_frame
		seconds += get_process_delta_time()
		fastest = maxf(fastest, absf(body._turn_speed))
		tail = maxf(tail, absf((body._now["Tail5"] as Vector3).y))
	assert_true(behind > 2.0 and absf(body.rotation.y) < 0.05, "its body comes round after the boss (%.1f, %.2f)" % [behind, body.rotation.y])
	assert_true(fastest < 9.0 and tail > 12.0, "not all at once, the tail swinging out (%.1f rad/s, %.0f degrees)" % [fastest, tail])
	await clean()


func test_wings() -> void:
	var boss := await _meet(8.0)
	await _wait(0.4)
	var folded := boss._body.wings_open()
	boss.take_off()
	await _wait(1.6)
	assert_true(folded < 0.2 and boss._body.wings_open() > 0.7, "its wings are half shut on foot and spread in the air (%.2f, %.2f)" % [folded, boss._body.wings_open()])
	assert_true(boss.find_children("WingLOpen", "", true, false).is_empty(), "with one pair of wings")
	await clean()


func test_claw() -> void:
	var boss := await _meet(3.0)
	var m := boss.boss().find_move(&"claw")
	boss.start_move(m, commander)
	var highest := 0.0
	while boss.move_time < m.windup * 0.95:
		await get_tree().process_frame
		highest = maxf(highest, boss._body.mark("ArmR").global_position.y)
	var hips := boss._body.rig.place("Body").origin
	await _wait(0.35)
	assert_true(highest > 2.4 and boss._body.mark("ArmR").global_position.y < 1.0, "the paw goes up and comes down on the ground (%.1f m)" % highest)
	assert_true(boss._body.rig.place("Body").origin.z > hips.z + 0.3, "with its weight behind it")
	await clean()


## Seconds after the blow at which a bone has turned the farthest to one side.
func test_order() -> void:
	var boss := await _meet(3.0)
	var m := boss.boss().find_move(&"tail")
	boss.start_move(m, commander)
	await until(func() -> bool: return boss.move_time > m.windup * 0.8, 4.0)
	var passed := {}
	while passed.size() < 5 and boss.move_time < m.windup + 0.6:
		await get_tree().process_frame
		for i in range(1, 6):
			if not passed.has(i) and (boss._body._now["Tail%d" % i] as Vector3).y < -10.0:
				passed[i] = boss.move_time
	assert_true(passed.size() == 5 and passed[1] < passed[3] and passed[3] < passed[5], "the root of the tail swings first, its end last %s" % [passed])
	await clean()


func test_tail_clear() -> void:
	for id: StringName in [&"dark_roar", &"wing_beat", &"landing"]:
		var boss := await _meet(5.0)
		if id == &"landing":
			boss.take_off()
			await _wait(0.6)
		boss.start_move_id(id, commander)
		var lowest := INF
		while boss.move != null:
			await get_tree().process_frame
			lowest = minf(lowest, boss._body.mark("Tail").global_position.y)
		assert_true(lowest > 0.0, "%s: its tail stays over the ground (%.2f m)" % [id, lowest])
		await clean()


func test_orbs() -> void:
	var boss := await _meet(7.0)
	set_hp_share(boss, 0.5)
	await frames(2)
	boss._mode_left = 1000.0
	var m := boss.boss().find_move(&"fire_orbs")
	boss.start_move(m, commander)
	await until(func() -> bool: return boss.move_time > m.windup * BlackDragon.ORB_LAUNCH + 0.02, 4.0)
	await frames(2)
	var rock := (left("DemonMeteor")[0] as DemonMeteor)._rock
	assert_true(rock.visible and rock.global_position.distance_to(boss.mouth().global_position) < 5.0, "the first orb comes out of its mouth")
	assert_true(left("DragonOmen").size() == 3, "over three red signs")
	await until(func() -> bool: return boss.move == null, 6.0)
	assert_true(left("DragonOmen").is_empty() and left("DemonMeteor").is_empty(), "which go as they land")
	await clean()


## The commander stands far to one side, then to the other.
func test_breath_follows() -> void:
	var boss := await _meet(10.0)
	var m := boss.boss().find_move(&"black_breath")
	boss.start_move(m, commander)
	var facing := boss.rotation.y
	var way := boss._facing()
	await until(func() -> bool: return boss.move_time > m.windup, 4.0)
	# The last tick at four times the speed is still to come.
	await frames(3)
	var seen := {"most": 0.0, "least": 0.0, "pace": 0.0, "jump": 0.0, "last": rad_to_deg(boss._aim_pace), "off": 0.0}
	var watch := func(seconds: float) -> void:
		var end := boss.move_time + seconds
		while boss.move != null and boss.move_time < end:
			await get_tree().physics_frame
			var pace := rad_to_deg(boss._aim_pace)
			# Its neck stops it at the end of its reach.
			if absf(rad_to_deg(boss._aim)) < 59.5:
				seen.jump = maxf(seen.jump, absf(pace - seen.last) / get_physics_process_delta_time())
			seen.last = pace
			seen.pace = maxf(seen.pace, absf(pace))
			seen.most = maxf(seen.most, rad_to_deg(boss._aim))
			seen.least = minf(seen.least, rad_to_deg(boss._aim))
	commander.global_position = boss.feet() + way.rotated(Vector3.UP, deg_to_rad(100.0)) * 9.0
	await watch.call(2.2)
	var ahead := boss._body.rig.place("Head").basis.z
	seen.off = absf(rad_to_deg(atan2(ahead.x, ahead.z)) - rad_to_deg(boss._aim))
	var mouth_gap := flat(boss._sear.global_position - boss._sear.global_basis.z * 0.5, boss.mouth().global_position)
	commander.global_position = boss.feet() + way.rotated(Vector3.UP, deg_to_rad(-100.0)) * 9.0
	await watch.call(2.6)
	assert_true(seen.most > 45.0 and seen.most <= 60.1 and seen.least >= -60.1 and seen.least < 0.0, "its head follows no farther than sixty degrees (%.0f, %.0f)" % [seen.most, seen.least])
	assert_true(seen.pace <= boss.dragon().aim_speed_deg + 0.1 and seen.jump <= boss.dragon().aim_rise_deg * 1.05, "it gathers and loses speed (%.0f, %.0f)" % [seen.pace, seen.jump])
	assert_true(seen.off < 12.0, "the head points where the fire goes (%.1f degrees off)" % seen.off)
	assert_true(mouth_gap < 2.0, "the fire starts under its mouth (%.1f m off)" % mouth_gap)
	assert_true(is_equal_approx(boss.rotation.y, facing), "its body stays")
	var over := boss.move_time
	await until(func() -> bool: return left("DragonSear").is_empty(), 4.0)
	assert_true(over < m.windup + 5.0 and boss.move_time >= m.windup + 4.9, "for five seconds")
	await clean()


## Over the commander wherever they stand in reach, and down on where they are by then.
func test_nova() -> void:
	var boss := await _meet(12.0)
	var m := boss.boss().find_move(&"fire_nova")
	var circles: Array[Vector4] = []
	var hear := func(_k: StringName, p: Vector3, radius: float, _t: float) -> void: circles.append(Vector4(p.x, 0.0, p.z, radius))
	EventBus.telegraph_started.connect(hear)
	var first := commander.global_position
	boss.start_move(m, commander)
	await until(func() -> bool: return boss.move_time > m.windup + 0.1, 4.0)
	assert_true(boss.lift > 2.0 and left("DemonPool").size() == 1, "it burns the ground from the air")
	assert_true(flat(boss.mouth().global_position, first) < 3.0, "its head over the middle of the fire (%.1f m off)" % flat(boss.mouth().global_position, first))
	var second := at(30.0, HOME_DEG + rad_to_deg(18.0 / 30.0))
	commander.global_position = second + Vector3.UP * 0.05
	commander.velocity = Vector3.ZERO
	var hp: int = commander.health.hp
	await until(func() -> bool: return boss.move_time > m.windup + m.gap + 0.1, 4.0)
	EventBus.telegraph_started.disconnect(hear)
	var sizes := circles.map(func(c: Vector4) -> float: return c.w)
	assert_true(sizes.has(7.0) and sizes.has(5.0), "a circle of seven metres, then one of five %s" % [sizes])
	assert_true(circles.any(func(c: Vector4) -> bool: return c.w == 7.0 and flat(Vector3(c.x, 0.0, c.z), first) < 1.0), "the first round the commander")
	assert_true(circles.any(func(c: Vector4) -> bool: return c.w == 5.0 and flat(Vector3(c.x, 0.0, c.z), second) < 1.5), "the second round where they went")
	assert_true(boss.lift == 0.0 and commander.health.hp < hp and flat(boss.global_position, second) < 2.0, "and it comes down there")
	await clean()
	boss = await _meet(20.0)
	assert_true(boss._under(commander, m.max_range).distance_to(boss.feet()) < 0.1, "out of reach it burns where it stands")
	await clean()


func test_round() -> void:
	var boss := await _meet(6.0)
	set_hp_share(boss, 0.2)
	await frames(2)
	boss._mode_left = 1000.0
	var ways: Array[float] = []
	var hear := func(_k: StringName, _o: Vector3, way: Vector3, _r: float, _a: float, _b: float, _t: float) -> void: ways.append(fposmod(rad_to_deg(atan2(way.x, way.z)), 360.0))
	EventBus.melee_telegraph_started.connect(hear)
	await play(boss, &"fire_sweep")
	EventBus.melee_telegraph_started.disconnect(hear)
	ways.sort()
	var widest := ways[0] + 360.0 - ways[-1]
	for i in ways.size() - 1:
		widest = maxf(widest, ways[i + 1] - ways[i])
	assert_true(widest < 20.0, "in the last stage the sweep goes all the way round (%d slices, %.0f degrees between two)" % [ways.size(), widest])
	await clean()


func test_gates() -> void:
	var boss := await _meet(6.0)
	set_hp_share(boss, 0.5)
	await frames(2)
	boss.take_off()
	boss._mode_left = 1000.0
	boss.start_move_id(&"fire_rain", commander)
	await until(func() -> bool: return boss.move_time > 0.5, 3.0)
	assert_true(left("DragonPortal").size() == boss.dragon().portals, "gates open round the commander")
	var rocks := left("DemonMeteor").filter(func(meteor: DemonMeteor) -> bool: return meteor._rock.visible)
	var near := rocks.all(func(meteor: DemonMeteor) -> bool:
		return left("DragonPortal").any(func(gate: Node3D) -> bool: return gate == meteor.get(&"_mouth")))
	assert_true(not rocks.is_empty() and near, "the fire comes out of them")
	await until(func() -> bool: return boss.move == null, 12.0)
	assert_true(left("DragonPortal").is_empty(), "and they shut")
	await clean()


func test_chase() -> void:
	var boss := await _meet(8.0)
	set_hp_share(boss, 0.5)
	await frames(2)
	boss.take_off()
	boss._mode_left = 1000.0
	var m := boss.boss().find_move(&"chase_fire")
	boss.start_move(m, commander)
	await until(func() -> bool: return boss.move_time > m.windup + 0.2, 4.0)
	Engine.time_scale = 1.0
	await _wait(1.0)
	var look := boss._body.rig.place("Head").basis.z
	assert_true(boss.lift > 3.5 and look.y < -0.75, "it flies high with its head down (%.2f)" % look.y)
	assert_true(boss._breath != null and boss._breath._mouth == boss.mouth(), "the fire comes out of its mouth")
	var gap := flat(boss.mouth().global_position, boss._fire_spot())
	assert_true(gap < 2.0, "and falls under it (%.1f m off)" % gap)
	var trails := left("DragonTrail")
	assert_true(trails.size() == 1 and (trails[0] as DragonTrail)._bends.size() > 8, "on one unbroken trail (%d of them)" % trails.size())
	var pools := left("DemonPool")
	assert_true(not pools.is_empty() and pools.all(func(pool: DemonPool) -> bool: return not pool.visible and pool._area.shape == DemonArea.Shape.LINE), "with no circles to be seen")
	commander.global_position = (trails[0] as DragonTrail).fire_at() - boss._facing() * 1.5
	var hp: int = commander.health.hp
	await _wait(0.8)
	assert_true(commander.health.hp < hp, "that burns who stands on it")
	await clean()


func test_roar() -> void:
	var boss := await _meet(5.0)
	boss.start_move_id(&"dark_roar", commander)
	var look := boss.look_of_fx()
	assert_true(look.core.b > look.core.r and look.glow.b > look.glow.r, "its roar has no heat in it")
	await until(func() -> bool: return boss.move == null, 6.0)
	assert_true(boss.look_of_fx().core.r > boss.look_of_fx().core.b, "its fire has")
	await clean()


func test_last_stage() -> void:
	var boss := await _meet(8.0)
	await frames(2)
	assert_true(left("DragonAura").is_empty(), "nothing hangs about it at first")
	set_hp_share(boss, 0.2)
	await frames(3)
	assert_true(left("DragonAura").size() == 1 and boss._body._light_goal["Ridge"] > 0.0, "smoke, embers and light in the last stage")
	boss._mode_left = 1000.0
	boss.kill_as_commander()
	await frames(3)
	assert_true(left("DragonAura").is_empty(), "gone when it dies")
	assert_true(boss._body.plays_dead, "it falls before it caves in")
	await until(func() -> bool: return not is_instance_valid(boss), 7.0)
	assert_true(not is_instance_valid(boss), "and is gone")
	await clean()


func test_cut() -> void:
	for id: StringName in [&"black_breath", &"fire_nova", &"dark_roar", &"fire_rain", &"chase_fire", &"landing"]:
		var boss := await _meet(6.0)
		var m := boss.boss().find_move(id)
		boss.start_move(m, commander)
		await until(func() -> bool: return boss.move_time > (m.windup * 0.5 if id != &"black_breath" else m.windup + 1.0), 4.0)
		boss.stop_attack_sequence()
		await frames(2)
		assert_true(left("DragonStreams").is_empty() and left("DragonOmen").is_empty() and left("DragonSear").is_empty() and left("DragonPortal").is_empty() and left("DragonTrail").is_empty(), "%s: cut short it leaves no picture" % id)
		var speaking := boss._sfx._voices.filter(func(voice: AudioStreamPlayer) -> bool: return voice.playing and not BlackDragon.Sfx.STAYS.has(boss._sfx._what[voice]))
		assert_true(speaking.is_empty(), "%s: and falls silent" % id)
		await _wait(1.4)
		assert_true(boss._body._motion == &"", "%s: its body comes to rest" % id)
		await clean()
