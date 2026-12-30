extends Node3D
## Automated test runner for what one player sees of the other in a co-op run:
## - each of the skills, at both tiers, plays its effect from the other player's fox, and neither hurts a unit nor
##   passes for a cast of the local commander
## - damage dealt elsewhere shows on a unit as a number, on its bar and as a flash, and damage of one's own only once
## - the other fox holds that player's weapon, trails its sword and leaves the ground in a leap
## - in the room the owner starts the run, and only the owner gives it up
## About half a minute.

const COMMANDER := preload("res://entities/commander/commander.tscn")
const GRUNT := preload("res://entities/enemy/grunt.tscn")
const PORT := 8794

var passes: int = 0
var fails: int = 0
var _own_casts := 0
var _shakes := 0


## Counts what a copy of a unit would send to the server.
class Wire extends Node:
	var sent := 0

	func send_effect(_packet: PackedByteArray) -> void:
		sent += 1

	func send_hit(_id: int, _info: DamageInfo) -> void:
		sent += 1

	func send_taunt(_id: int, _seconds: float) -> void:
		sent += 1


func _ready() -> void:
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = WorldBoundaryShape3D.new()
	floor_body.add_child(shape)
	add_child(floor_body)
	var camera := Camera3D.new()
	camera.position = Vector3(0.0, 14.0, 12.0)
	camera.rotation_degrees.x = -50.0
	add_child(camera)
	EventBus.skill_cast.connect(func(_id: StringName, _s: int, _l: int, _o: Vector3, _r: float) -> void: _own_casts += 1)
	EventBus.screen_shake_requested.connect(func(_i: float, _s: StringName) -> void: _shakes += 1)
	await test_skills()
	await test_hits()
	await test_room()
	print("TEST SUMMARY: %d PASSED, %d FAILED" % [passes, fails])
	get_tree().quit(0 if fails == 0 else 1)


func assert_true(cond: bool, test_name: String) -> void:
	if cond:
		passes += 1
		print("  [PASS] %s" % test_name)
	else:
		fails += 1
		printerr("  [FAIL] %s" % test_name)


func _pose(more := {}) -> Dictionary:
	var pose := {"velocity": Vector3.ZERO, "aim": Vector3(4.0, 0.0, 0.0), "lift": Vector3.ZERO, "weapon": 0, "clip": 255, "phase": 0.0,
		"hp": 80, "max_hp": 100, "flags": 0}
	pose.merge(more, true)
	return pose


func _copy_of_unit(at: Vector3, wire: Node) -> CoopPuppet:
	var unit := GRUNT.instantiate() as Enemy
	add_child(unit)
	unit.global_position = at
	var puppet := CoopPuppet.new()
	puppet.setup(unit, 7, wire)
	return puppet


func test_skills() -> void:
	print("[TEST] the other player's skills")
	var me := COMMANDER.instantiate() as CharacterBody3D
	me.position = Vector3(-9.0, 0.0, 0.0)
	add_child(me)
	var ally := CoopAlly.new()
	add_child(ally)
	ally.setup(1, "Ban")
	ally.show_pose(Vector3.ZERO, PI * 0.5, _pose())
	var wire := Wire.new()
	add_child(wire)
	var puppets: Array[CoopPuppet] = [_copy_of_unit(Vector3(2.0, 0.0, 0.0), wire), _copy_of_unit(Vector3(4.0, 0.0, 0.5), wire)]
	await get_tree().physics_frame
	await get_tree().physics_frame
	var health: int = me.get(&"health").hp
	var silent := PackedStringArray()
	for data in SkillRunner.SKILLS:
		for high: bool in [false, true]:
			var before := _things(ally)
			ally.fx.cast(data.id, 1, high)
			# Some start their effect a moment later, or take the place of the last one.
			var is_new := func() -> bool: return _things(ally).any(func(id: int) -> bool: return not id in before)
			var shows := false
			for frame in 14:
				await get_tree().physics_frame
				shows = shows or is_new.call()
			if data.id == &"sky_blade":
				await get_tree().create_timer(SkyBladeSkill.DEFAULT_CUT + 0.2).timeout
				shows = shows or is_new.call()
			if not shows:
				silent.append("%s %s" % [data.id, high])
	assert_true(silent.is_empty(), "all %d skills show at both tiers (silent: %s)" % [SkillRunner.SKILLS.size(), silent])
	await get_tree().create_timer(9.0).timeout
	assert_true(wire.sent == 0, "none of them touches a unit (%d did)" % wire.sent)
	assert_true(puppets.all(func(p: CoopPuppet) -> bool: return p.enemy.health.hp == p.enemy.health.max_hp), "nor takes HP off one here")
	assert_true(_own_casts == 0 and me.get(&"health").hp == health, "none passes for a cast of the local commander")
	assert_true(_shakes == 0, "none shakes this player's camera (%d did)" % _shakes)
	assert_true(SkillActor.current == null, "afterwards the local commander acts again")

	ally.fx.cast(&"blade_tempest", 1, false)
	await get_tree().physics_frame
	var running := ally.fx._skills().size()
	EventBus.skill_cast_interrupted.emit(&"blade_tempest")
	assert_true(ally.fx._skills().size() == running, "a cast this player breaks off leaves the other one's alone")
	ally.fx.cut(&"blade_tempest", false)
	await get_tree().physics_frame
	assert_true(ally.fx._skills().size() < running, "and the other one's own cut ends it")

	(me.get(&"skill_runner") as SkillRunner).set_skill_slot(&"whirlwind", 0, 1)
	(me.get(&"skill_runner") as SkillRunner).activate(0)
	assert_true(_own_casts == 1, "a cast of one's own is still told to everybody")

	ally.show_pose(Vector3.ZERO, 0.0, _pose({"weapon": CoopProtocol.WEAPONS.find(&"frost"), "lift": Vector3(0.0, 2.5, 0.0)}))
	assert_true(is_instance_valid(ally.fx._weapon_model) and ally._model.position.y == 2.5, "it holds that player's weapon and leaves the ground in a leap")
	me.queue_free()
	ally.queue_free()
	for puppet in puppets:
		puppet.enemy.queue_free()
	await get_tree().process_frame


## What is on the field of the other player's effects, by instance.
func _things(ally: CoopAlly) -> Array:
	return ally.fx._fx.find_children("*", "", true, false).map(func(node: Node) -> int: return node.get_instance_id())


func test_hits() -> void:
	print("[TEST] damage from elsewhere")
	var server := CoopServer.new()
	var hero := CoopHeroProxy.new()
	hero.slot = 1
	add_child(hero)
	var unit := GRUNT.instantiate() as Enemy
	add_child(unit)
	unit.spawn_grace = false
	unit.health.damaged.connect(server._note_loss.bind(7))
	unit.health.take_damage(DamageInfo.new(5, Enums.DamageType.PHYSICAL))
	unit.health.take_damage(DamageInfo.new(6, Enums.DamageType.PHYSICAL))
	server._landing = true
	unit.health.take_damage(DamageInfo.new(4, Enums.DamageType.PHYSICAL, hero))
	server._landing = false
	var rows: Array = CoopProtocol.decode(CoopProtocol.hits(1, 0.0, server._lost))["rows"]
	assert_true(rows.size() == 2 and rows[0]["amount"] == 11 and rows[0]["from"] == CoopServer.NO_TARGET
			and rows[1]["amount"] == 4 and rows[1]["from"] == 1, "the server adds up what a unit lost, by whose it was (%s)" % [rows])
	unit.queue_free()

	var client := CoopClient.new()
	var wire := Wire.new()
	add_child(wire)
	var puppet := _copy_of_unit(Vector3.ZERO, wire)
	client.units[7] = puppet
	client.slot = 1
	var seen: Array = []
	puppet.enemy.health.damaged.connect(func(amount: int, _info: DamageInfo) -> void: seen.append(amount))
	client._show_hits(rows)
	assert_true(seen == [11], "a player sees what others did and not one's own twice (%s)" % [seen])
	client.slot = 0
	client._show_hits(rows)
	assert_true(seen == [11, 11, 4], "the other player sees both (%s)" % [seen])
	client.free()
	server.free()
	puppet.enemy.queue_free()
	hero.queue_free()
	await get_tree().process_frame


func _until(what: Callable, limit := 6.0) -> bool:
	while limit > 0.0 and not what.call():
		await get_tree().create_timer(0.1).timeout
		limit -= 0.1
	return what.call()


## One player's line, without a game behind it.
class Guest extends CoopTransport:
	var slot := -1
	var room := {}
	var over := &""

	func _ready() -> void:
		super()
		opened.connect(func() -> void: send(SERVER, CoopProtocol.hello("Guest", "", randi() | 1)))
		packet_received.connect(_hear)

	func _hear(_peer: int, bytes: PackedByteArray) -> void:
		var packet := CoopProtocol.decode(bytes)
		var kind: int = packet.get("kind", 0)
		if kind == CoopProtocol.Kind.WELCOME:
			slot = packet["slot"]
		elif kind == CoopProtocol.Kind.ROOM:
			room = packet
		elif kind == CoopProtocol.Kind.SIGNAL and CoopRelay.SIGNALS[packet["index"]] == &"run_ended":
			over = packet["args"][0]

	func wish(what: CoopProtocol.Ask, number := 0.0) -> void:
		send(SERVER, CoopProtocol.ask(what, number, "", ""))


func test_room() -> void:
	print("[TEST] the room before the run")
	var server := CoopServer.new()
	server.port = PORT
	add_child(server)
	assert_true(not server.run.is_open, "the room is open before the map is loaded")
	var guests: Array[Guest] = []
	for i in 2:
		var guest := Guest.new()
		add_child(guest)
		guest.join("ws://127.0.0.1:%d" % PORT)
		await _until(func() -> bool: return guest.slot >= 0)
		guests.append(guest)
	var a := guests[0]
	var b := guests[1]
	await _until(func() -> bool: return not b.room.is_empty())
	assert_true(a.room["owner"] == a.slot and b.room["owner"] == a.slot and not a.room["begun"], "who came first owns the room, and the run waits")
	assert_true(await _until(func() -> bool: return a.room["server_load"] == 100, 30.0) and server.run.is_open, "the players hear when the server has it")
	a.wish(CoopProtocol.Ask.LOADED, 1.0)
	b.wish(CoopProtocol.Ask.LOADED, 0.4)
	assert_true(await _until(func() -> bool: return a.room["loads"] == {a.slot: 100, b.slot: 40}), "and how far each of them is (%s)" % [a.room["loads"]])
	b.send(CoopTransport.SERVER, CoopProtocol.ping(1, 164))
	assert_true(await _until(func() -> bool: return a.room["pings"].get(b.slot) == 164), "and what ping the other has (%s)" % [a.room["pings"]])
	a.wish(CoopProtocol.Ask.BEGIN)
	await get_tree().create_timer(0.4).timeout
	assert_true(not server._has_begun, "nobody can start it while one is still loading")
	b.wish(CoopProtocol.Ask.LOADED, 1.0)
	b.wish(CoopProtocol.Ask.BEGIN)
	await get_tree().create_timer(0.4).timeout
	assert_true(server.is_all_loaded() and not server._has_begun, "somebody else cannot start it")
	a.close_with(CoopProtocol.leave())
	assert_true(await _until(func() -> bool: return b.room["owner"] == b.slot), "when the owner leaves the room goes to who is left")
	b.wish(CoopProtocol.Ask.BEGIN)
	assert_true(await _until(func() -> bool: return b.room["begun"]) and server._has_begun, "who then starts it, alone if need be")
	var c := Guest.new()
	add_child(c)
	c.join("ws://127.0.0.1:%d" % PORT)
	assert_true(await _until(func() -> bool: return not c.room.is_empty()) and c.room["begun"], "somebody who comes later goes straight into the run")
	c.wish(CoopProtocol.Ask.ABANDON)
	await get_tree().create_timer(0.4).timeout
	assert_true(not server.run.ended, "only the owner can give the run up")
	b.wish(CoopProtocol.Ask.ABANDON)
	assert_true(await _until(func() -> bool: return c.over == &"ABANDONED" and b.over == &"ABANDONED"), "and then it ends for both")
	server._closing = true
	for guest: Guest in [b, c]:
		guest.close()
