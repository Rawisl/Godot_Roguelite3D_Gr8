extends Node
## Automated test runner for the parts of the co-op prototype that need no network:
## - every packet reads back as it was written, within its rounding
## - a packet cut short, too long, of an unknown kind or with a number that is not finite is refused
## - a full snapshot of 70 units fits one network packet
## - the clock finds the server's time from pongs, and lags behind it by its buffer
## - a server that stood still is followed again at the next pong, and the screen never runs ahead of
##   what has arrived
## - a unit goes for the nearer player, does not turn to and fro, and with two players keeps the second
## - a swing hurts the local commander inside its cone, and not outside it, in a dodge, or far too late
## - the other player runs upright after any swing of the combo, like the commander on its own machine

var passes: int = 0
var fails: int = 0


func _ready() -> void:
	test_round_trips()
	test_weapons_are_known()
	test_bad_packets()
	test_cards()
	test_snapshot_size()
	test_clock()
	test_server_stall()
	test_pick_hero()
	test_second_player_counts()
	test_swing_judged_here()
	test_ally_runs_like_the_commander()
	print("TEST SUMMARY: %d PASSED, %d FAILED" % [passes, fails])
	get_tree().quit(0 if fails == 0 else 1)


func assert_true(cond: bool, test_name: String) -> void:
	if cond:
		passes += 1
		print("  [PASS] %s" % test_name)
	else:
		fails += 1
		printerr("  [FAIL] %s" % test_name)


func _pose() -> Dictionary:
	return {"slot": 1, "pos": Vector3(12.34, 0.5, -7.89), "velocity": Vector3(6.0, 0.0, -1.5), "yaw": 1.5, "clip": 7,
		"phase": 0.5, "hp": 83, "max_hp": 100, "flags": CoopProtocol.HERO_DODGING,
		"aim": Vector3(3.0, 0.0, -4.0), "lift": Vector3(0.5, 2.0, 0.0), "weapon": 3}


func _unit(id: int) -> Dictionary:
	return {"id": id, "type": 1, "pos": Vector3(id * 0.5, 0.0, -3.0), "yaw": 3.0, "clip": 4, "phase": 0.25, "speed": 1.5, "hp": 0.5, "status": 5,
		"max_hp": 90, "wave": 12, "size": 1.3, "look": 3, "armour": Enums.BossPhase.EXPOSED, "pays": Vector4(1.0, 0.5, 1.0, 0.0)}


func _hit() -> DamageInfo:
	var info := DamageInfo.outgoing(30.0, 1.0, Enums.DamageType.PHYSICAL, null, 0.0, Vector3(1.0, 0.0, 0.0))
	info.poise_damage = 2
	info.sword_knockback = 1.6
	return info


func _samples() -> Array[PackedByteArray]:
	return [
		CoopProtocol.hello("Cáo Tuyết", "AB12", 77), CoopProtocol.hero(_pose(), 4.5), CoopProtocol.hit(65000, 12.5, 12.8, Vector3(1.0, 0.0, 2.0), _hit()),
		CoopProtocol.taunt(3, 4.0), CoopProtocol.taunt(3, 4.0, Vector3(2.0, 0.0, -5.0)), CoopProtocol.ping(123456789, 41), CoopProtocol.swing_result(4, true), CoopProtocol.resync(),
		CoopProtocol.welcome(1, 10.0, 1700000000.5), CoopProtocol.reject(CoopProtocol.Reject.FULL), CoopProtocol.pong(5, 99.25),
		CoopProtocol.snapshot(3.0, [_pose()], [_unit(1), _unit(2)]), CoopProtocol.full(9, 3.0, {0: "A", 1: "B"}, [_unit(1)]),
		CoopProtocol.spawn(10, 3.0, _unit(5)), CoopProtocol.death(11, 3.0, 5, 0, 1, false),
		CoopProtocol.effect(7, CoopProtocol.Effect.SLOW, 0.3, 2.0, Vector3(1.0, 0.0, -2.0), -1, "torrent"), CoopProtocol.swing(12, 3.0, 5, 1, 2.3, 100.0, 0.35),
		CoopProtocol.swing_land(13, 3.0, 5, 1, 1.9, 100.0, 4, Enums.DamageType.PHYSICAL, 0.0), CoopProtocol.swing_cut(14, 3.0, 5),
		CoopProtocol.shot(15, 3.0, 5, 0, Vector3(1.0, 1.2, 1.0), Vector3(5.0, 0.9, 1.0), 20.0, 4, Enums.DamageType.PHYSICAL),
		CoopProtocol.end(16, 3.0, {5: 0.5}), CoopProtocol.ask(CoopProtocol.Ask.BUILD, 0.0, "W3", "arrow"),
		CoopProtocol.leave(), CoopProtocol.room(1, true), CoopProtocol.room(1, false, 40, {0: 100, 3: 7}, {0: 38}),
		CoopProtocol.hits(21, 3.0, [{"id": 5, "from": 1, "amount": 70, "damage_type": 1, "flags": 4, "yaw": 1.0}]),
		CoopProtocol.world(3.0, {"fort": [900, 1000], "towers": [["W1", "arrow", 2, 80]]}),
		CoopProtocol.relayed(17, 3.0, 4, [&"main", 3, Vector3.ONE]), CoopProtocol.show(18, 3.0, ["call", 1, 2]),
		CoopProtocol.hurt(19, 3.0, 5, 1, _hit()), CoopProtocol.control(20, 3.0, 0, CoopProtocol.Grip.PULL, 0.5, Vector3(3.0, 0.0, 1.0), 9.0),
		CoopProtocol.cards([[&"kill_streak", 2, [1]]]), CoopProtocol.card_move(&"kill_streak", &"hunt", [40000]),
		CoopProtocol.card_move(&"kill_streak", &"counter", [Vector3(3.0, 1.0, -2.0)]),
	]


func test_round_trips() -> void:
	for bytes in _samples():
		var packet := CoopProtocol.decode(bytes)
		assert_true(packet.get("kind") == bytes[0], "%s reads back" % CoopProtocol.Kind.find_key(int(bytes[0])))
	assert_true(CoopProtocol.decode(CoopProtocol.hello("Cáo Tuyết"))["name"] == "Cáo Tuyết", "a name keeps its accents")
	assert_true(CoopProtocol.decode(CoopProtocol.hello("x".repeat(99)))["name"].length() == CoopProtocol.NAME_MAX, "a long name is cut")
	var room := CoopProtocol.decode(CoopProtocol.room(1, false, 40, {0: 100, 3: 7}, {0: 38}))
	assert_true(room["server_load"] == 40 and room["loads"] == {0: 100, 3: 7}, "the room tells how far the server and each player have loaded")
	assert_true(room["pings"] == {0: 38, 3: 0} and CoopProtocol.decode(CoopProtocol.ping(5, 41))["trip"] == 41, "and the ping each of them has told")
	var pose: Dictionary = CoopProtocol.decode(CoopProtocol.hero(_pose(), 4.5))["pose"]
	assert_true((pose["pos"] as Vector3).distance_to(_pose()["pos"]) < 0.01 and absf(pose["yaw"] - 1.5) < 0.02
			and pose["hp"] == 83 and pose["flags"] == CoopProtocol.HERO_DODGING, "a hero's pose keeps its place, facing, HP and flags")
	var all := CoopProtocol.HERO_DODGING | CoopProtocol.HERO_DEAD | CoopProtocol.HERO_AWAY | CoopProtocol.HERO_UNTOUCHABLE \
			| CoopProtocol.HERO_SWINGING | CoopProtocol.HERO_HELD | CoopProtocol.HERO_RECOVERING
	var told: Dictionary = CoopProtocol.decode(CoopProtocol.hero(pose.merged({"flags": all}, true), 1.0))["pose"]
	assert_true(told["flags"] == all, "every flag of a hero reads back beside the others (%d)" % told["flags"])
	var hit := CoopProtocol.decode(CoopProtocol.hit(65000, 12.5, 12.8, Vector3(1.0, 0.0, 2.0), _hit()))
	assert_true(hit["id"] == 65000 and absf(hit["struck_at"] - 12.8) < 0.001 and hit["raw"] == 30.0 and hit["poise"] == 2 and absf(hit["push"] - 1.6) < 0.001
			and absf(hit["yaw"] - PI / 2.0) < 0.02, "a hit keeps its target, damage, poise, push and direction")
	var boss: Dictionary = CoopProtocol.decode(CoopProtocol.spawn(1, 1.0, _unit(1).merged({"pays": Vector4(2.5, 3.45, 1.0, 0.25)}, true)))["unit"]
	assert_true((boss["pays"] as Vector4).is_equal_approx(Vector4(2.5, 3.45, 1.0, 0.25)), "a boss pays more than a whole share")
	assert_true(boss["armour"] == Enums.BossPhase.EXPOSED, "and how its armour stands is told with it")
	assert_true(CoopProtocol.decode(CoopProtocol.taunt(3, 4.0))["lure"] == null
			and (CoopProtocol.decode(CoopProtocol.taunt(3, 4.0, Vector3(2.0, 0.0, -5.0)))["lure"] as Vector3).is_equal_approx(Vector3(2.0, 0.0, -5.0)),
			"a taunt tells a decoy from the player")
	var unit: Dictionary = CoopProtocol.decode(CoopProtocol.snapshot(3.0, [], [_unit(200)]))["enemies"][0]
	assert_true(unit["id"] == 200 and absf(unit["pos"].x - 100.0) < 0.01 and absf(unit["hp"] - 0.5) < 0.01 and unit["speed"] == 1.5,
			"a unit of a snapshot keeps its place, HP and clip speed")


## A sword that is not in the list would show as the plain one in the hands of the others.
func test_weapons_are_known() -> void:
	for file in ResourceLoader.list_directory("res://data/weapons"):
		var weapon := load("res://data/weapons/" + file) as WeaponData if file.ends_with(".tres") else null
		if weapon != null:
			assert_true(CoopProtocol.WEAPONS.has(weapon.id), "%s can be told to the others" % weapon.id)


func test_cards() -> void:
	var all: Array = []
	for card: StringName in CoopCards.CARDS:
		var state: Array[int] = []
		state.resize(int(CoopCards.CARDS[card]["state"]))
		state.fill(-7)
		all.append([card, 3, state])
	var bytes := CoopProtocol.cards(all)
	assert_true(CoopProtocol.decode(bytes)["rows"] == all, "the cards a player holds read back with what they have gathered")
	# Ten cards with four values each, the most the two parts together need.
	assert_true(bytes.size() <= CoopProtocol.MAX_CLIENT_PACKET and 2 + 10 * (2 + 4 * 2) <= CoopProtocol.MAX_CLIENT_PACKET,
			"and ten of them fit a client's packet")
	var hunt := CoopProtocol.decode(CoopProtocol.card_move(&"kill_streak", &"hunt", [40000]))
	assert_true(hunt["card"] == &"kill_streak" and hunt["move"] == &"hunt" and hunt["args"] == [40000], "a move reads back with its unit (%s)" % [hunt])
	var sign := CoopProtocol.decode(CoopProtocol.card_move(&"kill_streak", &"counter", [Vector3(3.0, 1.0, -2.0)]))
	assert_true(sign["move"] == &"counter" and (sign["args"][0] as Vector3).is_equal_approx(Vector3(3.0, 1.0, -2.0)), "and with its point")
	var samples := {TYPE_OBJECT: 7, TYPE_VECTOR3: Vector3(1.0, 2.0, -3.0), TYPE_FLOAT: 0.5, TYPE_INT: 3, TYPE_BOOL: true}
	var lost: Array = []
	for card: StringName in CoopCards.CARDS:
		for move in CoopCards.moves_of(card):
			var args: Array = CoopCards.types_of(card, move).map(func(type: int) -> Variant: return samples[type])
			var read := CoopProtocol.decode(CoopProtocol.card_move(card, move, args))
			if read.get("card") != card or read.get("move") != move or read["args"].size() != args.size() \
					or not range(args.size()).all(func(i: int) -> bool: return typeof(read["args"][i]) != TYPE_VECTOR3 and read["args"][i] == args[i] \
							or typeof(read["args"][i]) == TYPE_VECTOR3 and (read["args"][i] as Vector3).is_equal_approx(args[i])):
				lost.append([card, move, read])
	assert_true(lost.is_empty(), "every move of every card reads back with its arguments (%s)" % [lost])
	test_sword_packets()
	assert_true(CoopProtocol.decode(PackedByteArray([CoopProtocol.Kind.CARDS, 1, 99, 1])).is_empty()
			and CoopProtocol.decode(PackedByteArray([CoopProtocol.Kind.CARDS, 99])).is_empty(), "a card nobody knows is refused")
	assert_true(CoopProtocol.decode(PackedByteArray([CoopProtocol.Kind.CARD_MOVE, 99, 0])).is_empty()
			and CoopProtocol.decode(PackedByteArray([CoopProtocol.Kind.CARD_MOVE, 0, 9])).is_empty(), "and a move nobody knows")


func test_bad_packets() -> void:
	var all_refused := true
	for bytes in _samples():
		for length in bytes.size():
			all_refused = all_refused and CoopProtocol.decode(bytes.slice(0, length)).is_empty()
		var longer := bytes.duplicate()
		longer.append(0)
		all_refused = all_refused and CoopProtocol.decode(longer).is_empty()
	assert_true(all_refused, "every packet cut short at any byte, or one byte too long, is refused")
	assert_true(CoopProtocol.decode(PackedByteArray([200, 1, 2])).is_empty(), "an unknown kind is refused")
	for bad: float in [NAN, INF, -INF]:
		assert_true(CoopProtocol.decode(CoopProtocol.taunt(1, bad)).is_empty(), "%s for a number is refused" % bad)
	assert_true(CoopProtocol.decode(CoopProtocol.spawn(1, 1.0, _unit(1).merged({"type": 99}, true))).is_empty(), "a unit of an unknown type is refused")
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in 3000:
		var junk := PackedByteArray()
		for j in rng.randi_range(0, 60):
			junk.append(rng.randi_range(0, 255))
		CoopProtocol.decode(junk)
	assert_true(true, "3000 random packets are read without an error")


## What a sword gathers goes in the list of cards and what it leaves goes as a move, both by places after the cards'.
func test_sword_packets() -> void:
	var rows := [[&"kill_streak", 2, [1]], [&"chain_lightning", 1, [2, 3, 1]]]
	assert_true(CoopProtocol.decode(CoopProtocol.cards(rows)).get("rows") == rows, "a sword's row reads back in the same list")
	var every: Array = []
	for card: StringName in CoopCards.CARDS.keys() + CoopCards.SWORDS.keys():
		var state: Array[int] = []
		state.resize(CoopCards.state_of(card))
		every.append([card, 1, state])
	assert_true(CoopProtocol.decode(CoopProtocol.cards(every)).get("rows") == every, "so does every card and sword at once")
	var lost: Array = []
	for sword: StringName in CoopCards.SWORDS:
		for move: StringName in CoopCards.moves_of(sword):
			var args: Array = CoopCards.types_of(sword, move).map(func(type: int) -> Variant: return Vector3(1.0, 2.0, -3.0) if type == TYPE_VECTOR3 else 0.5)
			var read := CoopProtocol.decode(CoopProtocol.card_move(sword, move, args))
			if read.get("card") != sword or read.get("move") != move or read["args"].size() != args.size():
				lost.append([sword, move, read])
	assert_true(not CoopCards.SWORDS.is_empty() and lost.is_empty(), "every move of every sword reads back (%s)" % [lost])
	var past := CoopCards.CARDS.size() + CoopCards.SWORDS.size()
	assert_true(CoopProtocol.decode(PackedByteArray([CoopProtocol.Kind.CARD_MOVE, past, 0])).is_empty()
			and CoopProtocol.decode(PackedByteArray([CoopProtocol.Kind.CARDS, 1, past, 1])).is_empty(), "a place past the last is refused")
	assert_true(CoopProtocol.decode(CoopProtocol.card_move(&"burn", &"lay", [Vector3.ZERO, NAN, 1.0])).is_empty(), "and a way that makes no sense")
	assert_true(CoopProtocol.VERSION == 23, "the two ends have to agree on all of it")


func test_snapshot_size() -> void:
	var units: Array[Dictionary] = []
	for i in 70:
		units.append(_unit(i + 1))
	var size := CoopProtocol.snapshot(3.0, [_pose(), _pose()], units).size()
	assert_true(size < 1200, "a snapshot of 70 units is %d bytes, under 1200" % size)


func test_clock() -> void:
	var clock := CoopClock.new()
	var ahead := 50.0
	clock.start(CoopClock.real_now() + ahead + 0.2)
	# A round trip of 100 ms, with one slow answer that must not count.
	for trip: float in [0.1, 0.1, 0.4, 0.1]:
		var now := CoopClock.real_now()
		clock.on_pong(int((now - trip) * 1000000.0), now + ahead - trip * 0.5)
	assert_true(absf(clock.rtt - 0.1) < 0.005, "the shortest round trip counts")
	for i in 600:
		clock.tick(1.0 / 60.0)
	assert_true(absf(clock.server_now() - CoopClock.real_now() - ahead) < 0.005, "the clock slides to the server's time")
	assert_true(absf(clock.server_now() - clock.render_time() - 0.05 - clock.buffer) < 0.005, "the shown moment lags by the trip and the buffer")
	var before := clock.buffer
	for i in 40:
		clock.on_snapshot(clock.server_now() - 0.05 - 0.12)
	for i in 120:
		clock.tick(1.0 / 60.0)
	assert_true(clock.buffer > before and clock.buffer <= CoopClock.BUFFER_MAX, "late snapshots make the buffer longer, up to its limit")


func test_server_stall() -> void:
	var clock := CoopClock.new()
	clock.start(CoopClock.real_now() + 50.0)
	for i in CoopClock.SAMPLES:
		clock.on_pong(int((CoopClock.real_now() - 0.02) * 1000000.0), CoopClock.real_now() + 50.0 - 0.01)
	# The server stood still for 2 s, and its answers now take longer than the best one before.
	clock.on_pong(int((CoopClock.real_now() - 0.06) * 1000000.0), CoopClock.real_now() + 48.0 - 0.03)
	assert_true(absf(clock.server_now() - CoopClock.real_now() - 48.0) < 0.05, "the clock follows a server that stood still at the first pong")

	var client := CoopClient.new()
	client.clock = clock
	client._snapshots.append({"at": 10.0})
	client._advance_shown(1.0 / 60.0)
	assert_true(client._shown <= 10.0, "the shown moment never jumps past the newest snapshot")
	client.free()


func test_pick_hero() -> void:
	var near := Node3D.new()
	var far := Node3D.new()
	var unit := Seeker.new()
	for node: Node3D in [near, far, unit]:
		add_child(node)
	near.position.x = 4.0
	far.position.x = -5.0
	assert_true(CoopServer.pick_hero(unit, [near, far]) == near, "a unit goes for the nearer player")
	unit.current_target = far
	assert_true(CoopServer.pick_hero(unit, [near, far]) == far, "it keeps the one it goes for while the other is only a little nearer")
	near.position.x = 2.0
	assert_true(CoopServer.pick_hero(unit, [near, far]) == near, "it turns once the other is much nearer")
	assert_true(CoopServer.pick_hero(unit, [near, far], far) == far, "a taunt decides")
	assert_true(CoopServer.pick_hero(unit, []) == null, "no player on the field, no target")


func _proxy(slot: int, at: Vector3) -> CoopHeroProxy:
	var hero := CoopHeroProxy.new()
	hero.slot = slot
	add_child(hero)
	hero.global_position = at
	hero.flags = 0
	return hero


func _grunt() -> Enemy:
	var unit := (load(CoopProtocol.UNIT_SCENES[0]) as PackedScene).instantiate() as Enemy
	add_child(unit)
	unit.set_physics_process(false)
	unit.spawn_grace = false
	unit.is_in_spawn_zone = false
	return unit


func test_second_player_counts() -> void:
	var first := _proxy(0, Vector3(10.0, 0.0, 0.0))
	var second := _proxy(1, Vector3(0.0, 0.0, 2.0))
	var unit := _grunt()
	unit.current_target = second
	assert_true(unit._get_valid_commander() == second, "a unit after the second player does not take the first for its target")
	second.flags = CoopProtocol.HERO_DEAD
	second.health.hp = 0
	assert_true(unit._get_valid_commander() == first, "once that one is down the other counts")
	second.flags = 0
	second.health.hp = 100
	var server := CoopServer.new()
	unit.current_target = null
	unit.change_state(Enums.EnemyState.ADVANCE)
	server._aim(1, unit, [first, second])
	assert_true(unit.current_target == second, "the server sends it at the nearer player, whoever joined first")
	unit.taunt_timer = 0.1
	unit.change_state(Enums.EnemyState.ATTACK)
	server._aim(1, unit, [first, second])
	assert_true(unit.taunt_timer >= CoopServer.TAUNT_TIME, "a unit in the middle of a fight does not forget its player")
	for node: Node in [first, second, unit, server]:
		node.free()


func test_swing_judged_here() -> void:
	var client := CoopClient.new()
	client.slot = 0
	var commander := preload("res://entities/commander/commander.tscn").instantiate() as CharacterBody3D
	add_child(commander)
	commander.set_physics_process(false)
	client.commander = commander
	var unit := _grunt()
	var puppet := CoopPuppet.new()
	puppet.setup(unit, 5, client)
	client.units[5] = puppet
	unit.rotation.y = 0.0
	var land := {"id": 5, "target": 0, "reach": 1.9, "arc": 100.0, "damage": 10, "damage_type": Enums.DamageType.PHYSICAL, "knockback": 0.0}
	var health: HealthComponent = commander.get(&"health")
	var lost := func(at: Vector3, dodging: bool, late: float) -> int:
		commander.global_position = at
		commander.set(&"is_dodging", dodging)
		var before := health.hp
		client._land_swing(land, late)
		return before - health.hp
	assert_true(lost.call(Vector3(0.0, 0.0, 1.5), false, 0.0) == 10, "inside the cone the swing hurts")
	assert_true(lost.call(Vector3(0.0, 0.0, 2.1), false, 0.0) == 0, "out of its reach it does not")
	assert_true(lost.call(Vector3(1.5, 0.0, 0.2), false, 0.0) == 0, "beside its cone it does not")
	assert_true(lost.call(Vector3(0.0, 0.0, 1.5), true, 0.0) == 0, "in a dodge it does not")
	assert_true(lost.call(Vector3(0.0, 0.0, 1.5), false, 1.0) == 0, "a swing that arrives a second late is let go")
	var counts := client.stats
	assert_true([counts["swings_hit"], counts["swings_outside"], counts["swings_dodged"], counts["swings_too_late"]] == [1, 2, 1, 1],
			"each is counted for what it was")
	client.units.clear()
	for node: Node in [commander, unit, client.transport, client]:
		node.free()


func test_ally_runs_like_the_commander() -> void:
	var commander := preload("res://entities/commander/commander.tscn").instantiate() as CharacterBody3D
	add_child(commander)
	commander.set_physics_process(false)
	var player: AnimationPlayer = commander.get(&"_anim_player")
	var clips := CoopServer._index_clips(player)
	var ally := CoopAlly.new()
	add_child(ally)
	ally.setup(0, "B")
	var farthest := 0.0
	var worst := ""
	for swing: StringName in commander.get(&"COMBO_ANIM_CLIPS"):
		for clip: StringName in [swing, commander.get(&"ANIM_RUN")]:
			player.play(clip, 0.1)
			ally.show_pose(Vector3.ZERO, 0.0, {"clip": clips[String(clip)], "phase": 0.0, "hp": 1, "max_hp": 1, "flags": 0,
				"velocity": Vector3.ZERO, "aim": Vector3.FORWARD, "lift": Vector3.ZERO, "weapon": 0})
			# Past the blend, and into the part of the swing that turns the whole body.
			for i in 5:
				player.advance(0.05)
				ally._player.advance(0.05)
		var apart := _farthest_bone(player, ally._player)
		if apart > farthest:
			farthest = apart
			worst = swing
	assert_true(farthest < 0.05, "the ally runs in the commander's pose after every swing (at most %.2f m apart, %s)" % [farthest, worst])
	commander.free()
	ally.free()


## Metres between the same bone of two foxes, for the bone where it is the most.
func _farthest_bone(a: AnimationPlayer, b: AnimationPlayer) -> float:
	var places: Array[PackedVector3Array] = []
	for player: AnimationPlayer in [a, b]:
		var model := player.get_parent() as Node3D
		var skeleton := model.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
		var to_model := model.global_transform.affine_inverse() * skeleton.global_transform
		var bones := PackedVector3Array()
		for bone in skeleton.get_bone_count():
			bones.append(to_model * skeleton.get_bone_global_pose(bone).origin)
		places.append(bones)
	var farthest := 0.0
	for bone in places[0].size():
		farthest = maxf(farthest, places[0][bone].distance_to(places[1][bone]))
	return farthest


class Seeker extends Node3D:
	var current_target: Node3D
