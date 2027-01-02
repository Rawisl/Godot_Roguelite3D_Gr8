extends Node3D
## Automated test runner for what the players of a co-op run see of the units each other's demon sword calls up:
## - the server passes on who comes up and where they are, within bounds, and tells whoever comes in later
## - the owner's machine says who came up, and where they are ten times a second
## - every other machine shows each kind that can be called up as a picture only: it walks and strikes as told, nothing
##   can hit it and it hits nothing, it blows up or falls on its own, and melts with its owner
## About a minute.

const COMMANDER := preload("res://entities/commander/commander.tscn")
const GRUNT := preload("res://entities/enemy/grunt.tscn")
const RAMPAGE := preload("res://data/weapons/rampage.tres")
const BULWARK := "res://entities/enemy/bulwark.tscn"
## Metres between two copies of the every-kind test: farther than anything reaches.
const APART := 30.0

var passes: int = 0
var fails: int = 0
var _last_number := 0


class Line extends CoopTransport:
	var sent: Array[Dictionary] = []
	## Who each packet of sent went to.
	var peers: Array[int] = []

	func send(peer: int, bytes: PackedByteArray) -> void:
		peers.append(peer)
		sent.append(CoopProtocol.decode(bytes))

	func shown(name_of: String) -> Array:
		return sent.filter(func(packet: Dictionary) -> bool: return packet.get("kind") == CoopProtocol.Kind.SHOW and packet["what"][0] == name_of) \
				.map(func(packet: Dictionary) -> Array: return packet["what"])

	func hosted() -> Array:
		return sent.filter(func(packet: Dictionary) -> bool: return packet.get("kind") == CoopProtocol.Kind.HOSTED)


## Stands where the client's link would: keeps what the owner's machine would send.
class Wire extends Node:
	var moves: Array = []
	var places: Array = []
	var hits := 0

	func tell_card(card: StringName, move: StringName, args: Array) -> void:
		moves.append([card, move, args])

	func send_host(rows: Array) -> void:
		places.append(rows.duplicate(true))

	func send_hit(_id: int, _info: DamageInfo) -> void:
		hits += 1

	func send_effect(_packet: PackedByteArray) -> void:
		hits += 1


func _ready() -> void:
	var camera := Camera3D.new()
	add_child(camera)
	camera.look_at_from_position(Vector3(0, 14, 12), Vector3.ZERO)
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = WorldBoundaryShape3D.new()
	ground.add_child(shape)
	add_child(ground)
	print("\n[on the wire]")
	test_packets()
	print("\n[through the server]")
	test_server_takes_units()
	test_server_sword_gone_after_the_blow()
	test_server_passes_places()
	print("\n[the owner tells]")
	await test_owner_tells()
	await test_alone_tells_nothing()
	print("\n[the others see]")
	await test_copy_comes_up()
	await test_copy_stands_apart()
	await test_copy_walks_between_packets()
	await test_copy_runs_out()
	await test_copy_falls_silent()
	await test_copy_melts("down")
	await test_copy_melts("away")
	await test_copy_melts("gone")
	await test_copy_late()
	await test_copy_boss_look()
	await test_copies_capped()
	await test_one_built_a_frame()
	await test_waiting_time_counts()
	await test_owner_gone_while_waiting()
	await test_built_where_it_is_now()
	await test_wreck_is_cleared()
	await test_bosses_swing()
	await test_every_kind("plain")
	await test_every_kind("elite")
	print("\nTEST SUMMARY: %d PASSED, %d FAILED" % [passes, fails])
	get_tree().quit(0 if fails == 0 else 1)


func assert_true(cond: bool, test_name: String) -> void:
	if cond:
		passes += 1
		print("  [PASS] %s" % test_name)
	else:
		fails += 1
		printerr("  [FAIL] %s" % test_name)


func _wait(seconds: float) -> void:
	for i in ceili(seconds * Engine.physics_ticks_per_second):
		await get_tree().physics_frame


func _type(path: String) -> int:
	return CoopProtocol.UNIT_SCENES.find(path)


func _row(number: int, at: Vector3, yaw := 0.0) -> Dictionary:
	return {"number": number, "pos": at, "yaw": yaw, "clip": 255, "phase": 0.0, "speed": 1.0}


## The arguments of the move that says a unit came up.
func _come(number: int, at: Vector3, type: int, elite := false, size := 1.0, wave := 1) -> Array:
	return [at, 0.0, number, type, elite, size, wave]


#region On the wire
func test_packets() -> void:
	var rows: Array[Dictionary] = []
	for i in CoopProtocol.HOST_MOST:
		rows.append({"number": i + 1, "pos": Vector3(1.5 + i, 0.25, -3.0), "yaw": 1.0, "clip": 3, "phase": 0.5, "speed": 1.25})
	var bytes := CoopProtocol.host(rows)
	assert_true(bytes.size() <= CoopProtocol.MAX_CLIENT_PACKET, "a full host fits in what a client may send (%d bytes)" % bytes.size())
	var read: Array = CoopProtocol.decode(bytes).get("rows", [])
	assert_true(read.size() == rows.size() and read[2]["number"] == 3 and (read[2]["pos"] as Vector3).distance_to(rows[2]["pos"]) < 0.02
			and absf(read[2]["yaw"] - 1.0) < 0.03 and read[2]["clip"] == 3 and absf(read[2]["phase"] - 0.5) < 0.01
			and absf(read[2]["speed"] - 1.25) < 0.04, "and reads back")
	var relayed := CoopProtocol.decode(CoopProtocol.hosted(12.5, 3, read))
	assert_true(relayed.get("slot") == 3 and is_equal_approx(relayed.get("at", 0.0), 12.5) and relayed.get("rows", []).size() == rows.size(),
			"the server says whose they are and when")
	rows.append(rows[0])
	assert_true(CoopProtocol.decode(CoopProtocol.host(rows)).is_empty(), "more than there can be is a broken packet")
	assert_true(CoopProtocol.decode(bytes.slice(0, bytes.size() - 1)).is_empty(), "as is a cut one")
#endregion


#region Through the server
func _hero(slot: int) -> CoopHeroProxy:
	var hero := CoopHeroProxy.new()
	hero.slot = slot
	hero.flags = 0
	hero.weapon = CoopProtocol.WEAPONS.find(&"rampage")
	hero.health.max_hp = 100
	hero.health.hp = 100
	add_child(hero)
	return hero


func _server(line: Line) -> CoopServer:
	var server := CoopServer.new()
	server.transport.free()
	server.transport = line
	server.run = CoopHostRun.new()
	server._has_begun = true
	_join(server, 7, 0)
	return server


func _join(server: CoopServer, peer: int, slot: int) -> CoopHeroProxy:
	server._on_peer_joined(peer)
	var hero := _hero(slot)
	server._peers[peer]["proxy"] = hero
	return hero


func _close(server: CoopServer, line: Line) -> void:
	for peer: int in server._peers:
		(server._peers[peer]["proxy"] as Node).free()
	server.run.free()
	server.free()
	line.free()


func _call_up(server: CoopServer, peer: int, args: Array) -> void:
	server._on_packet(peer, CoopProtocol.card_move(&"rampage", &"come", args))


func _next_second(server: CoopServer, peer: int) -> void:
	server._watch_peer(peer, 1.0)
	server._peers[peer]["proxy"].silent = 0.0


func _told_in_full(server: CoopServer, line: Line, peer: int) -> Array:
	line.sent.clear()
	line.peers.clear()
	server._send_full(peer)
	return line.shown("sword")


func test_server_takes_units() -> void:
	var line := Line.new()
	var server := _server(line)
	var hero: CoopHeroProxy = server._peers[7]["proxy"]
	var lives := RAMPAGE.get_param(&"ally_time")
	hero.weapon = CoopProtocol.WEAPONS.find(&"sword_base")
	_call_up(server, 7, _come(1, Vector3.ZERO, 0))
	assert_true(line.shown("sword").is_empty(), "nobody comes without the demon sword in hand")
	hero.weapon = CoopProtocol.WEAPONS.find(&"rampage")
	hero.flags = CoopProtocol.HERO_DEAD
	_call_up(server, 7, _come(1, Vector3.ZERO, 0))
	hero.flags = CoopProtocol.HERO_AWAY
	_call_up(server, 7, _come(1, Vector3.ZERO, 0))
	hero.flags = 0
	assert_true(line.shown("sword").is_empty(), "nor for a fox that is down or off the field")
	_call_up(server, 7, _come(1, Vector3(8.0, 0.0, 0.0), _type("res://entities/enemy/brute.tscn"), true, 1.5, 1))
	var told := line.shown("sword")
	assert_true(told.size() == 1 and told[0][2] == &"rampage" and told[0][3] == &"come" and told[0][4][2] == 1 and told[0][4][3] == 2
			and told[0][4][4] == true and is_equal_approx(told[0][4][5], 1.5), "a unit that came up is told to the others (%s)" % [told])
	line.sent.clear()
	var refused: int = server.stats["refused"]
	_call_up(server, 7, _come(2, Vector3(CoopServer.SKILL_REACH + 5.0, 0.0, 0.0), 0))
	_call_up(server, 7, _come(2, Vector3.ZERO, CoopProtocol.UNIT_SCENES.size()))
	_call_up(server, 7, _come(2, Vector3.ZERO, -1))
	_call_up(server, 7, _come(0, Vector3.ZERO, 0))
	assert_true(line.shown("sword").is_empty() and server.stats["refused"] == refused + 4,
			"one too far, of no kind or with no number is refused and counted (%d)" % (server.stats["refused"] - refused))
	_call_up(server, 7, _come(2, Vector3.ZERO, 0, false, 40.0, 999))
	var bound := line.shown("sword")
	assert_true(bound.size() == 1 and bound[0][4][5] <= 3.0 and bound[0][4][6] == 1,
			"a made-up size or wave is held to what there is (%s)" % [bound])
	_next_second(server, 7)
	line.sent.clear()
	refused = server.stats["refused"]
	for i in 30:
		_call_up(server, 7, _come(3 + i, Vector3.ZERO, 0))
	var room := CoopProtocol.HOST_MOST - 2
	assert_true(line.shown("sword").size() == room and server.stats["refused"] == refused + 30 - room,
			"with %d up, no more are told to anybody (%d shown)" % [CoopProtocol.HOST_MOST, line.shown("sword").size()])
	server.now += 1.0
	_join(server, 8, 1)
	var late := _told_in_full(server, line, 8)
	assert_true(late.size() == CoopProtocol.HOST_MOST and late[0][4][2] == 1 and is_equal_approx(late[-1][5], 1.0),
			"who comes in is told of those still up, with their age (%d)" % late.size())
	server.now += lives
	assert_true(_told_in_full(server, line, 8).is_empty(), "and of none whose time is over")
	_next_second(server, 7)
	_call_up(server, 7, _come(40, Vector3.ZERO, 0))
	hero.flags = CoopProtocol.HERO_DEAD
	server._tell_cards()
	hero.flags = 0
	assert_true(_told_in_full(server, line, 8).is_empty(), "nor of those of a fox that fell")
	_close(server, line)


## The last blow may wear the sword out, or the player take another, while its units are still coming up.
func test_server_sword_gone_after_the_blow() -> void:
	var line := Line.new()
	var server := _server(line)
	var hero: CoopHeroProxy = server._peers[7]["proxy"]
	server._watch_peer(7, 0.0)
	for i in 3:
		_call_up(server, 7, _come(i + 1, Vector3.ZERO, 0))
	hero.weapon = CoopProtocol.WEAPONS.find(&"sword_base")
	server.now += 0.4
	server._watch_peer(7, 0.0)
	for i in 7:
		_call_up(server, 7, _come(i + 4, Vector3.ZERO, 0))
	assert_true(line.shown("sword").size() == 10, "all of one call are told, though the sword goes right after (%d)" % line.shown("sword").size())
	line.sent.clear()
	server.now += 1.0
	server._watch_peer(7, 0.0)
	_call_up(server, 7, _come(20, Vector3.ZERO, 0))
	assert_true(line.shown("sword").is_empty(), "a while after it went, none")
	_close(server, line)


func test_server_passes_places() -> void:
	var line := Line.new()
	var server := _server(line)
	var hero: CoopHeroProxy = server._peers[7]["proxy"]
	_join(server, 8, 1)
	_join(server, 9, 2)
	_call_up(server, 7, _come(1, Vector3.ZERO, 0))
	_call_up(server, 7, _come(2, Vector3.ZERO, 0))
	var rows: Array[Dictionary] = [_row(1, Vector3(2.0, 0.0, 0.0)), _row(2, Vector3(CoopServer.SKILL_REACH + 5.0, 0.0, 0.0)),
			_row(9, Vector3.ZERO)]
	line.sent.clear()
	line.peers.clear()
	hero.weapon = CoopProtocol.WEAPONS.find(&"sword_base")
	server.now = 3.0
	server._on_packet(7, CoopProtocol.host(rows))
	var passed := line.hosted()
	assert_true(line.peers == [8, 9] and passed.size() == 2 and passed[0]["slot"] == 0 and is_equal_approx(passed[0]["at"], 3.0),
			"where they are goes to everybody else, with whose and when (%s)" % [line.peers])
	assert_true(passed.size() == 2 and passed[0]["rows"].size() == 1 and passed[0]["rows"][0]["number"] == 1,
			"only of those that came up and are near, whatever sword is in hand now")
	line.sent.clear()
	hero.flags = CoopProtocol.HERO_DEAD
	server._on_packet(7, CoopProtocol.host(rows))
	hero.flags = 0
	assert_true(line.hosted().is_empty(), "nothing of a fox that fell")
	_call_up(server, 7, _come(3, Vector3.ZERO, 0))
	hero.weapon = CoopProtocol.WEAPONS.find(&"rampage")
	_call_up(server, 7, _come(3, Vector3.ZERO, 0))
	_next_second(server, 7)
	line.sent.clear()
	for i in 100:
		server._on_packet(7, CoopProtocol.host([_row(3, Vector3.ZERO)]))
	assert_true(line.hosted().size() == CoopServer.HOSTS_PER_SECOND * 2, "100 in a second: %d pass on to each" % (line.hosted().size() / 2))
	server.now += RAMPAGE.get_param(&"ally_time")
	_next_second(server, 7)
	line.sent.clear()
	server._on_packet(7, CoopProtocol.host([_row(3, Vector3.ZERO)]))
	assert_true(line.hosted().is_empty(), "nothing once their time is over")
	_close(server, line)
#endregion


#region The owner tells
func _commander() -> CharacterBody3D:
	var commander: CharacterBody3D = COMMANDER.instantiate()
	add_child(commander)
	await get_tree().process_frame
	commander._apply_weapon(&"rampage")
	await get_tree().process_frame
	return commander


func test_owner_tells() -> void:
	var wire := Wire.new()
	add_child(wire)
	CoopMode.start(CoopMode.Role.CLIENT, wire)
	var commander := await _commander()
	var host: DemonHost = commander._host_of_demons()
	host.call_up(commander.global_position, Vector3.FORWARD, RAMPAGE, commander)
	await _wait(1.0)
	var up := Enemy.allies.duplicate()
	var came := wire.moves.filter(func(move: Array) -> bool: return move[1] == &"come")
	assert_true(not up.is_empty() and came.size() == up.size() and came.all(func(move: Array) -> bool: return move[0] == &"rampage"),
			"each unit that came up is told once (%d of %d)" % [came.size(), up.size()])
	var numbers := came.map(func(move: Array) -> int: return move[2][2])
	var same := came.size() == up.size()
	for i in mini(came.size(), up.size()):
		var unit: Enemy = up[i]
		var args: Array = came[i][2]
		same = same and args[3] == _type(unit.scene_file_path) and args[4] == unit.is_elite and is_equal_approx(args[5], unit.scale.x) \
				and args[6] == unit.spawn_wave and (args[0] as Vector3).distance_to(unit.global_position) < 4.0
	assert_true(same and numbers == range(numbers[0], numbers[0] + numbers.size()), "with a number, its kind, rank, size, wave and place")
	assert_true(wire.places.size() >= 8 and wire.places.size() <= 11, "where they are is told ten times a second (%d in a second)" % wire.places.size())
	var last: Array = wire.places[-1] if not wire.places.is_empty() else []
	var placed := last.size() == up.size()
	for i in mini(last.size(), up.size()):
		placed = placed and last[i]["number"] == numbers[i] and (last[i]["pos"] as Vector3).distance_to((up[i] as Enemy).global_position) < 1.0
	assert_true(placed, "for every one of them, under the number it came up with")
	commander.is_dead = true
	await _wait(0.3)
	var sent := wire.places.size()
	await _wait(0.5)
	assert_true(wire.places.size() == sent, "and no more once they melt")
	commander.queue_free()
	for unit: Variant in up:
		if is_instance_valid(unit):
			(unit as Node).queue_free()
	CoopMode.stop()
	wire.queue_free()
	await _wait(0.2)


func test_alone_tells_nothing() -> void:
	var wire := Wire.new()
	add_child(wire)
	CoopMode.start(CoopMode.Role.NONE, wire)
	var commander := await _commander()
	var host: DemonHost = commander._host_of_demons()
	host.call_up(commander.global_position, Vector3.FORWARD, RAMPAGE, commander)
	await _wait(0.8)
	assert_true(not Enemy.allies.is_empty() and wire.moves.is_empty() and wire.places.is_empty(), "alone, nothing is told")
	var up := Enemy.allies.duplicate()
	commander.queue_free()
	for unit: Variant in up:
		(unit as Node).queue_free()
	CoopMode.stop()
	wire.queue_free()
	await _wait(0.2)
#endregion


#region The others see
## Copies of another player's units, with that player's fox, and the clock the test turns by hand.
class Stage extends Node3D:
	var copies := CoopHostCopies.new()
	var fox := CoopAlly.new()
	var allies: Dictionary = {}
	var at := 0.0
	## Number -> where the unit is told to be, asked every tick; a number left out is not heard of.
	var places: Dictionary = {}
	var clips: Dictionary = {}
	var is_told := true
	## Number -> the slot whose unit it is, 1 where none is said: a player has only so many.
	var slot_of: Dictionary = {}
	var _ticks := 0

	func _ready() -> void:
		add_child(copies)
		add_child(fox)
		fox.setup(1, "B")
		fox.global_position = Vector3(0.0, 0.0, 40.0)
		allies[1] = fox

	func _physics_process(delta: float) -> void:
		at += delta
		_ticks += 1
		if _ticks % 6 == 0 and is_told:
			for slot: int in allies:
				var rows: Array = []
				for number: int in places:
					if slot_of.get(number, 1) != slot:
						continue
					var row := {"number": number, "pos": places[number], "yaw": 0.0, "clip": 255, "phase": 0.0, "speed": 1.0}
					row.merge(clips.get(number, {}), true)
					rows.append(row)
				copies.hear(slot, at, rows)
		copies.tick(at, delta, allies)

	## The copy that came up under number, null for none.
	func unit(number: int) -> Enemy:
		var copy: Variant = copies.copy_of(slot_of.get(number, 1), number)
		return copy as Enemy if is_instance_valid(copy) else null

	func come(number: int, args: Array, age := 0.0) -> Enemy:
		places[number] = args[0]
		var slot: int = slot_of.get(number, 1)
		if slot != 1 and not allies.has(slot):
			var other := CoopAlly.new()
			add_child(other)
			other.setup(slot, "P%d" % slot)
			other.global_position = fox.global_position
			allies[slot] = other
		copies.come(slot, allies.get(slot, fox), args, age)
		copies._wait = 0.0
		copies._process(0.0)
		return unit(number)


func _stage() -> Stage:
	var stage := Stage.new()
	add_child(stage)
	return stage


func _clear(stage: Stage) -> void:
	stage.queue_free()
	await _wait(0.2)


func _enemy(at: Vector3) -> Enemy:
	var unit := GRUNT.instantiate() as Enemy
	unit.position = at
	add_child(unit)
	unit.spawn_grace = false
	unit.is_in_spawn_zone = false
	unit.health.max_hp = 100000
	unit.health.hp = 100000
	unit.set_physics_process(false)
	return unit


func _ally_of(unit: Enemy) -> HeroAlly:
	return unit.get_node_or_null(^"HeroAlly") as HeroAlly


func _blasts() -> int:
	var count := 0
	for pools in get_tree().get_nodes_in_group(AllyPools.GROUP):
		count += (pools as AllyPools).blasts()
	return count


func _number() -> int:
	_last_number += 1
	return _last_number


func test_copy_comes_up() -> void:
	var stage := _stage()
	var number := _number()
	var unit := stage.come(number, _come(number, Vector3(2.0, 0.0, 0.0), _type("res://entities/enemy/brute.tscn"), true, 1.5))
	assert_true(unit != null and unit.is_elite and is_equal_approx(unit.scale.x, 1.5) and unit.global_position.distance_to(Vector3(2.0, 0.0, 0.0)) < 0.01,
			"a unit told of stands where it came up, of its kind, rank and size")
	if unit == null:
		await _clear(stage)
		return
	var model := unit.get_node(^"Model") as Node3D
	assert_true(model.position.y < -0.5 and _ally_of(unit) != null, "it rises out of its pool")
	await _wait(HeroAlly.RISE_TIME + 0.2)
	assert_true(absf(model.position.y) < 0.01 and _ally_of(unit).pool_spread() > 0.95, "and stands on it")
	stage.copies.come(1, stage.fox, _come(number, Vector3(9.0, 0.0, 0.0), 0), 0.0)
	assert_true(stage.unit(number) == unit, "told again, it is the same one")
	await _clear(stage)


func test_copy_stands_apart() -> void:
	var wire := Wire.new()
	add_child(wire)
	CoopMode.start(CoopMode.Role.CLIENT, wire)
	var stage := _stage()
	var foe := _enemy(Vector3(1.2, 0.0, 0.0))
	var number := _number()
	var unit := stage.come(number, _come(number, Vector3.ZERO, 0))
	await _wait(1.0)
	assert_true(unit != null and not unit.is_in_group(&"enemy") and not Enemy.allies.has(unit), "a picture is in no fight: neither an enemy nor an ally of this machine")
	var layers := 0
	for body: Node in [unit] + unit.find_children("*", "CollisionObject3D", true, false):
		layers |= (body as CollisionObject3D).collision_layer | (body as CollisionObject3D).collision_mask
	assert_true(layers == 0 and not unit.is_physics_processing(), "on no collision layer, with no mind of its own")
	stage.clips[number] = {"clip": 0, "phase": 0.5}
	await _wait(1.0)
	assert_true(foe.health.hp == 100000 and wire.hits == 0, "it strikes nobody and tells the server of no blow (%d, %d)" % [foe.health.hp, wire.hits])
	CoopMode.stop()
	foe.queue_free()
	wire.queue_free()
	await _clear(stage)


func test_copy_walks_between_packets() -> void:
	var stage := _stage()
	var number := _number()
	var unit := stage.come(number, _come(number, Vector3.ZERO, 0))
	var speed := 3.0
	var last := 0.0
	var biggest := 0.0
	var stood := 0
	for i in 90:
		stage.places[number] = Vector3(speed * stage.at, 0.0, 0.0)
		await get_tree().physics_frame
		if i > 30:
			var step := unit.global_position.x - last
			biggest = maxf(biggest, absf(step))
			stood += int(step < 0.001)
		last = unit.global_position.x
	var frame := speed / Engine.physics_ticks_per_second
	assert_true(biggest < frame * 2.0 and stood <= 3, "it walks smoothly from one told place to the next (biggest step %.3f m, stood %d frames)" % [biggest, stood])
	await _clear(stage)


func test_copy_runs_out() -> void:
	var stage := _stage()
	var number := _number()
	var lives := RAMPAGE.get_param(&"ally_time")
	var foe := _enemy(Vector3(1.2, 0.0, 0.0))
	var unit := stage.come(number, _come(number, Vector3.ZERO, 0), lives - 1.0)
	var before := _blasts()
	await _wait(0.5)
	assert_true(unit != null and not unit.is_dead and absf((unit.get_node(^"Model") as Node3D).position.y) < 0.01,
			"one heard of late does not rise again")
	await _wait(0.5 + HeroAlly.DRAIN_TIME + 0.1)
	assert_true(is_instance_valid(unit) and unit.is_dead and _blasts() == before + 1, "when its time is up it blows, though word of it keeps coming")
	assert_true(foe.health.hp == 100000, "and the blast hurts nobody here")
	foe.queue_free()
	await _clear(stage)


func test_copy_falls_silent() -> void:
	var stage := _stage()
	var number := _number()
	var unit := stage.come(number, _come(number, Vector3.ZERO, 0))
	await _wait(1.0)
	var before := _blasts()
	stage.is_told = false
	await _wait(CoopHostCopies.SILENT_GONE - 0.5)
	assert_true(not unit.is_dead, "no word of it for a moment leaves it standing")
	await _wait(0.8)
	assert_true(not is_instance_valid(unit) or unit.is_dead, "none for long and it falls")
	assert_true(_blasts() == before, "with no blast")
	await _clear(stage)


func test_copy_melts(how: String) -> void:
	var stage := _stage()
	var units: Array = []
	for i in 2:
		var number := _number()
		units.append(stage.come(number, _come(number, Vector3(i * 2.0, 0.0, 0.0), 0)))
	await _wait(1.0)
	var before := _blasts()
	match how:
		"down":
			stage.fox.is_dead = true
		"away":
			stage.fox.is_away = true
		"gone":
			stage.fox.queue_free()
			stage.allies.clear()
	var model := (units[0] as Enemy).get_node(^"Model") as Node3D
	await _wait(HeroAlly.RISE_TIME * 0.5)
	assert_true(is_instance_valid(units[0]) and (units[0] as Enemy).is_dead and model.position.y < -0.05,
			"owner %s: their units sink back into the pool" % how)
	await _wait(HeroAlly.RISE_TIME)
	assert_true(units.all(func(unit: Variant) -> bool: return not is_instance_valid(unit)) and _blasts() == before,
			"owner %s: and are gone, with no blast" % how)
	if how != "gone":
		stage.fox.is_dead = false
		stage.fox.is_away = false
		await _wait(0.3)
		var number := _number()
		assert_true(stage.come(number, _come(number, Vector3.ZERO, 0)) != null, "owner %s: a new call still shows" % how)
	await _clear(stage)


func test_copy_late() -> void:
	var stage := _stage()
	var lives := RAMPAGE.get_param(&"ally_time")
	var number := _number()
	var unit := stage.come(number, _come(number, Vector3.ZERO, 0), 6.0)
	assert_true(unit != null and is_equal_approx(_ally_of(unit).left, lives - 6.0), "who comes in late sees it with the time it has left")
	var gone := _number()
	assert_true(stage.come(gone, _come(gone, Vector3.ZERO, 0), lives) == null, "and none whose time is over")
	await _clear(stage)


func test_copy_boss_look() -> void:
	var stage := _stage()
	for wave: int in [1, 25]:
		var number := _number()
		var unit := stage.come(number, _come(number, Vector3(wave, 0.0, 0.0), _type(BULWARK), false, 1.0, wave)) as Bulwark
		assert_true(unit != null and unit.spawn_wave == wave and unit.style == BossLooks.BULWARKS.find(BossLooks.of(&"bulwark", wave))
				and not unit.is_in_group(&"boss"), "a boss called again wears the look of its wave %d" % wave)
	await _clear(stage)


func test_copies_capped() -> void:
	var stage := _stage()
	for i in CoopProtocol.HOST_MOST + 8:
		var number := _number()
		stage.come(number, _come(number, Vector3(i % 6 * 2.0, 0.0, i / 6 * 2.0), 0))
	var count := stage.copies.get_children().filter(func(child: Node) -> bool: return child is Enemy).size()
	assert_true(count == CoopProtocol.HOST_MOST, "one player has %d pictures at most (%d)" % [CoopProtocol.HOST_MOST, count])
	await _clear(stage)


func _pictures(stage: Stage) -> Array:
	return stage.copies.get_children().filter(func(child: Node) -> bool: return child is Enemy)


## Told of all at once, as to who comes in late: many more than one frame could build.
func _tell_all(stage: Stage, count: int, age := 0.0) -> Array[int]:
	var numbers: Array[int] = []
	for i in count:
		var number := _number()
		numbers.append(number)
		var at := Vector3(i % 6 * 2.0, 0.0, i / 6 * 2.0)
		stage.places[number] = at
		stage.copies.come(1, stage.fox, _come(number, at, 0), age)
	return numbers


func test_one_built_a_frame() -> void:
	var stage := _stage()
	var numbers := _tell_all(stage, CoopProtocol.HOST_MOST + 8)
	stage.copies.come(1, stage.fox, _come(numbers[5], Vector3.ZERO, 0), 0.0)
	var most := 0
	var last := _pictures(stage).size()
	var spent := 0.0
	var builds: Array[float] = []
	while spent < 3.0:
		await get_tree().process_frame
		spent += get_process_delta_time()
		var count := _pictures(stage).size()
		most = maxi(most, count - last)
		if count > last:
			builds.append(spent)
		last = count
	assert_true(most == 1 and last == CoopProtocol.HOST_MOST, "told all at once, one is built a frame, %d in all (%d a frame at most, %d)"
			% [CoopProtocol.HOST_MOST, most, last])
	var span: float = builds[-1] - builds[0] if builds.size() > 1 else 0.0
	assert_true(span > (CoopProtocol.HOST_MOST - 1) * CoopHostCopies.BUILD_GAP * 0.9, "with a pause between two (%.2f s for all)" % span)
	await _clear(stage)


func test_waiting_time_counts() -> void:
	var stage := _stage()
	var lives := RAMPAGE.get_param(&"ally_time")
	var numbers := _tell_all(stage, 10, 2.0)
	await _wait(1.0)
	var first := stage.unit(numbers[0])
	var last := stage.unit(numbers[9])
	assert_true(first != null and last != null and absf(_ally_of(first).left - _ally_of(last).left) < 0.05 and _ally_of(last).left < lives - 2.0,
			"the wait is taken from its time, so those of one call run out together")
	assert_true(absf((last.get_node(^"Model") as Node3D).position.y) < 0.01, "one that had risen when heard of stands")
	var fresh := _tell_all(stage, 8)
	await get_tree().create_timer(0.02).timeout
	var newest: Enemy = null
	var spent := 0.0
	while newest == null and spent < 2.0:
		await get_tree().process_frame
		spent += get_process_delta_time()
		newest = stage.unit(fresh[7])
	assert_true(newest != null and (newest.get_node(^"Model") as Node3D).position.y < -0.5, "one just called rises when its turn comes")
	var short := _tell_all(stage, 12, lives - 0.05)
	await _wait(0.6)
	assert_true(stage.unit(short[11]) == null, "one whose time ends while it waits is never built")
	await _clear(stage)


func test_owner_gone_while_waiting() -> void:
	var stage := _stage()
	_tell_all(stage, 20)
	await _wait(0.2)
	stage.fox.is_dead = true
	await _wait(HeroAlly.RISE_TIME + 0.5)
	assert_true(_pictures(stage).is_empty(), "owner down with units still to build: none shows after (%d)" % _pictures(stage).size())
	stage.fox.is_dead = false
	await _wait(0.3)
	assert_true(_pictures(stage).is_empty(), "nor when the fox is up again")
	_tell_all(stage, 3)
	stage.copies.clear()
	await _wait(0.5)
	assert_true(_pictures(stage).is_empty(), "nor after the fight is told anew")
	await _clear(stage)


## One that has walked on while it waited is not drawn where it came up, not even for the frame before the next tick.
func test_built_where_it_is_now() -> void:
	var stage := _stage()
	var number := _number()
	var now_at := Vector3(6.0, 0.0, -3.0)
	stage.is_told = false
	stage.copies.come(1, stage.fox, _come(number, Vector3.ZERO, 0), 2.0)
	for i in 2:
		stage.copies.hear(1, stage.at + i * 0.1, [{"number": number, "pos": now_at, "yaw": 1.2, "clip": 255, "phase": 0.0, "speed": 1.0}])
	stage.copies._wait = 0.0
	stage.copies._process(0.0)
	var unit := stage.unit(number)
	assert_true(unit != null and unit.position.distance_to(now_at) < 0.01 and is_equal_approx(unit.rotation.y, 1.2),
			"built where it was last told to be (%s)" % (unit.position if unit != null else "none"))
	await _clear(stage)


## A wagon leaves its wreck for the run to clear, and a picture is no part of the run.
func test_wreck_is_cleared() -> void:
	var stage := _stage()
	var lives := RAMPAGE.get_param(&"ally_time")
	for kind: String in ["siege_wagon", "siege_hull"]:
		var type := CoopProtocol.UNIT_SCENES.find("res://levels/cave/enemies/units/%s.tscn" % kind)
		if type < 0:
			type = CoopProtocol.UNIT_SCENES.find("res://entities/enemy/%s.tscn" % kind)
		if type < 0:
			for i in CoopProtocol.UNIT_SCENES.size():
				if CoopProtocol.UNIT_SCENES[i].get_file() == "%s.tscn" % kind:
					type = i
		var number := _number()
		var unit := stage.come(number, _come(number, Vector3(number % 5 * 8.0, 0.0, 0.0), type), lives - 0.5) if type >= 0 else null
		assert_true(unit != null, "%s can be told of" % kind)
		await _wait(0.5 + HeroAlly.DRAIN_TIME + HeroAlly.WRECK_TIME + 0.5)
		assert_true(stage.unit(number) == null, "%s is gone a while after its time is up" % kind)
	await _clear(stage)


## The bosses of the dark point show their moves by a pose, not by clips.
func test_bosses_swing() -> void:
	var wire := Wire.new()
	add_child(wire)
	CoopMode.start(CoopMode.Role.CLIENT, wire)
	var stage := _stage()
	stage.is_told = false
	var names: Array[String] = ["black_dragon", "brood_queen", "abyss_duelist", "shadow_dragon", "sacrifice_hierophant", "chained_dragon"]
	var share := CoopHostShare.new()
	var owners: Array[Enemy] = []
	var foes: Array[Enemy] = []
	for i in names.size():
		var place := Vector3((i % 3) * 60.0, 0.0, 300.0 + (i / 3) * 60.0)
		var type := -1
		for j in CoopProtocol.UNIT_SCENES.size():
			if CoopProtocol.UNIT_SCENES[j].get_file() == "%s.tscn" % names[i]:
				type = j
		var own := (load(CoopProtocol.UNIT_SCENES[type]) as PackedScene).instantiate() as Enemy
		var foe := _enemy(place + Vector3(0.0, 0.0, 3.5))
		var ally := HeroAlly.call_up(own, self, place, 0.0, 30.0)
		share.came(ally)
		owners.append(own)
		foes.append(foe)
	var told := wire.moves.filter(func(move: Array) -> bool: return move[1] == &"come")
	var copies: Array[Enemy] = []
	for move: Array in told:
		copies.append(stage.come(move[2][2], move[2]))
	stage.places.clear()
	assert_true(copies.size() == names.size() and copies.all(func(unit: Enemy) -> bool: return unit != null), "all six are shown")
	var thrown: Array[Dictionary] = []
	var seen: Array[Dictionary] = []
	for i in names.size():
		thrown.append({})
		seen.append({})
	var at := stage.at
	for frame in 540:
		share.tick(1.0 / Engine.physics_ticks_per_second)
		if not wire.places.is_empty():
			stage.copies.hear(1, stage.at, wire.places.pop_back())
			wire.places.clear()
		await get_tree().physics_frame
		for i in names.size():
			var own := owners[i] as DemonBoss
			if is_instance_valid(own) and own.pose != &"" and own.pose_blow > 0.5:
				thrown[i][own.pose] = true
			var copy := copies[i] as DemonBoss
			if is_instance_valid(copy) and copy.pose != &"" and copy.pose_blow > 0.3:
				# A dragon's model moves by what it is told to play, the others by the pose alone.
				var model := _model_of(copy)
				if not model is DragonModel or (model as DragonModel)._motion == copy.pose:
					seen[i][copy.pose] = true
	for i in names.size():
		var missed: Array = thrown[i].keys().filter(func(pose: StringName) -> bool: return not seen[i].has(pose))
		assert_true(not thrown[i].is_empty() and missed.is_empty(), "%s swings on the picture as on its owner's machine (%s; missed %s)" % [names[i], thrown[i].keys(), missed])
	CoopMode.stop()
	for unit: Variant in owners + foes:
		if is_instance_valid(unit):
			(unit as Node).queue_free()
	wire.queue_free()
	await _clear(stage)
	assert_true(at >= 0.0, "done")


func _model_of(unit: Enemy) -> DemonBossModel:
	for node: Node in unit.find_children("*", "Node3D", true, false):
		if node is DemonBossModel:
			return node
	return null


## Every kind a wave can have, as called up: the picture can be built, walks, strikes and runs out, and counts its clips
## as the owner's machine does.
func test_every_kind(rank: String) -> void:
	var stage := _stage()
	var lives := RAMPAGE.get_param(&"ally_time")
	var wire := Wire.new()
	add_child(wire)
	CoopMode.start(CoopMode.Role.CLIENT, wire)
	var units: Array = []
	var numbers: Array[int] = []
	var foes: Array[Enemy] = []
	var clips_differ: Array[String] = []
	for type in CoopProtocol.UNIT_SCENES.size():
		var path: String = CoopProtocol.UNIT_SCENES[type]
		var own := (load(path) as PackedScene).instantiate() as Enemy
		if not own.can_change_sides():
			own.free()
			continue
		var i := units.size()
		var place := Vector3((i % 8) * APART, 0.0, 100.0 + (i / 8) * APART)
		own.is_ally = true
		add_child(own)
		own.set_physics_process(false)
		if own.has_method(&"make_all_clips"):
			own.call(&"make_all_clips")
		var number := _number()
		stage.slot_of[number] = 1 + i / CoopProtocol.HOST_MOST
		var unit := stage.come(number, _come(number, place, type, rank == "elite", 1.5 if rank == "elite" else 1.0, 25), lives - 3.0)
		if unit == null:
			own.queue_free()
			continue
		if CoopServer._index_clips(own.anim_player).keys() != Array(CoopPuppet.clip_names(unit.anim_player)):
			clips_differ.append(path.get_file().get_basename())
		own.queue_free()
		units.append(unit)
		numbers.append(number)
		foes.append(_enemy(place + Vector3(1.5, 0.0, 0.0)))
	assert_true(units.size() > 30, "%d kinds can be shown, %s" % [units.size(), rank])
	assert_true(clips_differ.is_empty(), "both sides count the clips of every kind alike %s" % [clips_differ])
	for i in units.size():
		stage.places[numbers[i]] = (units[i] as Enemy).global_position + Vector3(0.0, 0.0, 1.0)
		var demon := units[i] as DemonEnemy
		var count := (units[i] as Enemy).anim_player.get_animation_list().size() if (units[i] as Enemy).anim_player != null else 0
		stage.clips[numbers[i]] = {"clip": CoopProtocol.Act.SWING, "phase": 0.6} if demon != null else {"clip": maxi(0, count - 1), "phase": 0.4}
	await _wait(1.0)
	var walked := 0
	for i in units.size():
		walked += int(is_instance_valid(units[i]) and (units[i] as Enemy).global_position.distance_to(stage.places[numbers[i]]) < 0.1)
	assert_true(walked == units.size(), "each walks where it is told (%d of %d)" % [walked, units.size()])
	var before := _blasts()
	await _wait(2.0 + HeroAlly.DRAIN_TIME + 0.2)
	var down := units.filter(func(unit: Variant) -> bool: return not is_instance_valid(unit) or (unit as Enemy).is_dead).size()
	assert_true(down == units.size() and _blasts() - before >= units.size() / 2, "each runs out and blows (%d down, %d blasts seen)" % [down, _blasts() - before])
	var unhurt := foes.all(func(foe: Enemy) -> bool: return foe.health.hp == 100000)
	assert_true(unhurt and wire.hits == 0 and wire.places.is_empty() and wire.moves.is_empty(),
			"none of them hurts anybody or has anything sent (%d sends)" % (wire.hits + wire.places.size() + wire.moves.size()))
	CoopMode.stop()
	for foe in foes:
		foe.queue_free()
	wire.queue_free()
	await _clear(stage)
#endregion
