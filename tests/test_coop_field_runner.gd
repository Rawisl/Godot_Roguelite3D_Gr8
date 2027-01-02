extends Node3D
## Automated test runner for what a map has for its players to use in a co-op run (CoopField), first as the server has it
## with two stand-ins for the players, then as a player's machine shows it:
## - the Inferno: its units and bosses are known to the players, a stone thrower serves one player at a time, stones
##   thrown and loosed by hand, the dragon in its three phases, a wagon and its load
## - the dark point: soul lamps with a load for each player, a burst, a tower the souls bring back
## - the dark point: the roads a wave comes in by light up on a player's machine too
## - the whole room stands still while a boss comes in
## - effects and things that run by themselves are told by the server, and shown without harm
## - every unit of the Inferno comes out, is shown and falls on a player's machine, and the demons in the middle of a blow

const Catapult := preload("res://levels/inferno/siege_catapult.gd")
const Dragon := preload("res://levels/inferno/bosses/dragon_boss.gd")
const ENTRANCE := preload("res://entities/enemy/cutscene/boss_entrance.gd")
const WAGON := preload("res://levels/inferno/siege_wagon.tscn")
const DRAGON := preload("res://levels/inferno/bosses/dragon_boss.tscn")

var passes: int = 0
var fails: int = 0
var run: CoopHostRun
var heroes: Array[CoopHeroProxy] = []
var _told: Array[Array] = []
var _link := Link.new()
## The roads of each wave of the dark point on the server.
var _roads_there: Array[Dictionary] = []


class ErrorCounter extends Logger:
	var count := 0

	func _log_error(_function: String, _file: String, _line: int, _code: String, _rationale: String, _editor_notify: bool,
			error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
		count += int(error_type == ERROR_TYPE_SCRIPT)


func _ready() -> void:
	SaveManager.set_repository(LocalSaveRepository.new("user://coop_field_test.json"))
	add_child(_link)
	test_units_are_known()
	await test_throwers()
	await test_dragon()
	await test_lamps()
	await test_guest_inferno()
	await test_guest_lamps()
	await test_effects()
	await test_intro()
	print("TEST SUMMARY: %d PASSED, %d FAILED" % [passes, fails])
	get_tree().quit(0 if fails == 0 else 1)


func assert_true(cond: bool, test_name: String) -> void:
	if cond:
		passes += 1
		print("  [PASS] %s" % test_name)
	else:
		fails += 1
		printerr("  [FAIL] %s" % test_name)


## Where the copies send what is done to them.
class Link extends Node:
	func send_hit(_id: int, _info: DamageInfo) -> void:
		pass

	func send_effect(_packet: PackedByteArray) -> void:
		pass

	func send_taunt(_id: int, _seconds: float, _lure: Variant) -> void:
		pass


#region Helpers
func _open(map: StringName) -> void:
	run = CoopHostRun.new()
	add_child(run)
	_told.clear()
	run.shown.connect(func(what: Array) -> void: _told.append(what))
	run.open(77, map, CoopServer.LEVEL_EXTRAS)
	for i in 2:
		var hero := CoopHeroProxy.new()
		hero.slot = i
		hero.flags = 0
		hero.health.max_hp = 1000
		hero.health.hp = 1000
		add_child(hero)
		heroes.append(hero)
	await _frames(4)
	run._run_state.start_run()


func _close() -> void:
	for hero in heroes:
		hero.queue_free()
	heroes.clear()
	run.queue_free()
	run = null
	await _frames(3)


## Asks as a player's machine does, through the packet.
func _ask(who: int, what: CoopProtocol.Ask, number: int, text := &"", other := &"") -> void:
	run.take_ask(heroes[who], CoopProtocol.decode(CoopProtocol.ask(what, number, text, other)), heroes)


func _field() -> Dictionary:
	return CoopProtocol.decode(CoopProtocol.world(0.0, run.get_world_state(heroes)))["state"]["field"]


func _told_of(verb: StringName) -> Array:
	return _told.filter(func(what: Array) -> bool: return what[0] == "thrower" and what[2] == verb)


func _stand(who: int, at: Vector3) -> void:
	heroes[who].silent = 0.0
	heroes[who].global_position = at


func _frames(count: int) -> void:
	for i in count:
		for hero in heroes:
			hero.silent = 0.0
		await get_tree().physics_frame


func _until(done: Callable, seconds: float) -> bool:
	var left := int(seconds * 60.0)
	while left > 0 and not done.call():
		left -= 1
		await _frames(1)
	return done.call()
#endregion


func test_units_are_known() -> void:
	print("[TEST] the units of every map")
	var known := CoopProtocol.UNIT_SCENES
	var game := load("res://levels/inferno/inferno_game.gd") as GDScript
	var scenes: Array = game.get_script_constant_map()["UNITS"].values() + game.get_script_constant_map()["BOSSES"].values()
	var missing := scenes.map(func(scene: PackedScene) -> String: return scene.resource_path).filter(func(path: String) -> bool: return not path in known)
	assert_true(missing.is_empty(), "all the Inferno sends out can be shown (%s)" % [missing])
	assert_true(known.all(func(path: String) -> bool: return ResourceLoader.exists(path)) and known.size() < 256, "every scene on the list is there (%d)" % known.size())
	assert_true(CoopMaps.ALL.has(GameModeData.INFERNO) and CoopMaps.picture_of(GameModeData.INFERNO) != null, "a room can be opened on the Inferno")
	var at := Vector3(-12.3, 4.5, 23.4)
	assert_true(CoopField.read_place(CoopField.pack_place(at)).is_equal_approx(at) and CoopField.read_place("x;1") == Vector3.ZERO, "a place survives its packet, and junk is none")


func test_throwers() -> void:
	print("[TEST] stone throwers on the server")
	await _open(GameModeData.INFERNO)
	var engine := CoopField.thrower(get_tree(), 0) as Catapult
	assert_true(engine != null and CoopField.thrower(get_tree(), 1) != null and CoopField.thrower(get_tree(), 2) == null and _field()["throwers"].size() == 2,
			"the players hear of both throwers")
	_stand(0, engine.global_position + Vector3(3.0, 0.0, 0.0))
	_stand(1, engine.global_position + Vector3(-3.0, 0.0, 0.0))
	_ask(0, CoopProtocol.Ask.THROWER, 0, CoopField.TAKE)
	assert_true(engine.crew_slot == -1, "a broken one cannot be taken")
	engine.mend()
	_ask(0, CoopProtocol.Ask.THROWER, 0, CoopField.TAKE)
	_ask(1, CoopProtocol.Ask.THROWER, 0, CoopField.TAKE)
	assert_true(engine.stage == Catapult.Stage.OURS and engine.crew_slot == 0 and _field()["throwers"][0][7] == 0, "the first who asks has the arm, and all know who")
	var had := engine.stones
	_ask(1, CoopProtocol.Ask.THROWER, 0, CoopField.THROW, CoopField.pack_place(engine.global_position + Vector3(10.0, 0.0, 0.0)))
	assert_true(engine.stones == had and _told_of(CoopField.THROW).is_empty(), "nobody else can throw with it")

	var unit := (load("res://levels/inferno/enemies/units/fire_slime.tscn") as PackedScene).instantiate() as Enemy
	unit.position = engine.global_position + Vector3(10.0, 0.0, 0.0)
	unit.wave_hp_mult = 100.0
	run.waves.enemy_container.add_child(unit)
	unit.spawn_grace = false
	unit.is_in_spawn_zone = false
	unit.set_physics_process(false)
	var hp := unit.health.hp
	_ask(0, CoopProtocol.Ask.THROWER, 0, CoopField.THROW, CoopField.pack_place(unit.global_position))
	assert_true(engine.stones == had - 1 and _told_of(CoopField.THROW).size() == 1, "a stone goes, and every player sees it")
	assert_true(await _until(func() -> bool: return not is_instance_valid(unit) or unit.health.hp < hp, 4.0), "it hurts what stands where it lands")
	_stand(0, engine.global_position + Vector3(20.0, 0.0, 0.0))
	await _frames(3)
	assert_true(engine.crew_slot == -1 and engine.stage == Catapult.Stage.READY and engine.stones == had - 1, "who walks off lets go of it, the stones left stay in")
	_ask(1, CoopProtocol.Ask.THROWER, 0, CoopField.TAKE)
	assert_true(engine.crew_slot == 1, "then the other player can take it")
	heroes[1].flags |= CoopProtocol.HERO_DEAD
	await _frames(3)
	assert_true(engine.crew_slot == -1, "a player who falls loses the arm")
	heroes[1].flags = 0
	_stand(1, engine.global_position + Vector3(-3.0, 0.0, 0.0))
	_ask(1, CoopProtocol.Ask.THROWER, 0, CoopField.TAKE)
	await get_tree().create_timer(Catapult.RELOAD).timeout
	_ask(1, CoopProtocol.Ask.THROWER, 0, CoopField.LOOSE, CoopField.pack_place(Vector3(5.0, 12.0, 0.0)))
	assert_true(engine.stones == had - 2 and _told_of(CoopField.LOOSE).size() == 1 and _told_of(CoopField.LOOSE)[0][4] == 1, "one loosed by hand is told with who loosed it")
	_ask(1, CoopProtocol.Ask.THROWER, 0, CoopField.MISS, CoopField.pack_place(engine.global_position + Vector3(9.0, 0.0, 0.0)))
	_ask(1, CoopProtocol.Ask.THROWER, 0, CoopField.HIT)
	assert_true(engine._in_air == 0 and engine._bolts.is_empty(), "each comes down once")
	assert_true(await _until(func() -> bool: return engine.stage == Catapult.Stage.BROKEN, 3.0), "out of stones it breaks")
	_ask(0, CoopProtocol.Ask.THROWER, 9, CoopField.TAKE)
	_ask(0, CoopProtocol.Ask.THROWER, 0, &"junk", &"junk")

	# A wagon.
	var server := CoopServer.new()
	server.run = run
	var wagon := WAGON.instantiate() as Enemy
	wagon.process_mode = PROCESS_MODE_DISABLED
	run.waves.enemy_container.add_child(wagon)
	assert_true(server._adopt(wagon) == 0, "a wagon that waits out of sight is told to nobody")
	wagon.process_mode = PROCESS_MODE_INHERIT
	assert_true(server._adopt(wagon) != 0 and (wagon.call(&"pack") as Array).size() == 4, "one that sets off is, with its load")
	var end := wagon.global_position + Vector3(4.0, 0.0, 0.0)
	assert_true(CoopServer._girth(wagon, end) > 1.5, "its end can be hit from beside it (%.1f m)" % CoopServer._girth(wagon, end))
	server.run = null
	server.free()
	await _close()


func test_dragon() -> void:
	print("[TEST] the dragon on the server")
	await _open(GameModeData.INFERNO)
	_stand(0, Vector3(8.0, 0.0, 3.0))
	_stand(1, Vector3(20.0, 0.0, 3.0))
	var dragon := DRAGON.instantiate() as Dragon
	dragon.position = Vector3(30.0, 0.0, 0.0)
	run.waves.apply_wave_scale_to(dragon, 30)
	run.waves.enemy_container.add_child(dragon)
	var state := func() -> Array: return dragon.pack()
	assert_true(await _until(func() -> bool: return not dragon.untouchable, 12.0), "it flies in and lands")
	assert_true(dragon.mind.get(&"_hero") == heroes[0], "it goes for the nearer player")
	_stand(0, Vector3(0.0, 0.0, 18.0))
	_stand(1, Vector3(6.0, 0.0, 0.0))
	assert_true(await _until(func() -> bool: return dragon.mind.get(&"_hero") == heroes[1], 12.0), "and for the other once that one is nearer")
	dragon.take_damage(DamageInfo.new(9999999, Enums.DamageType.PHYSICAL, heroes[0]))
	assert_true(await _until(func() -> bool: return dragon.flying and not dragon.untouchable, 20.0), "with its armour gone it takes to the air")
	assert_true(state.call()[0] == 1 and state.call()[1] == 2 and dragon.global_position.y > 2.0, "in its second shape (%s)" % [state.call()])
	var row := CoopProtocol.decode(CoopProtocol.snapshot(1.0, [], [{"id": 1, "pos": Vector3(1.0, 15.5, 2.0), "yaw": 0.0, "clip": 0, "phase": 0.0, "speed": 1.0, "hp": 1.0, "status": 0}]))
	assert_true(is_equal_approx(row["enemies"][0]["pos"].y, 15.5), "the packet knows how high it flies")
	var engine := CoopField.thrower(get_tree(), 0) as Catapult
	assert_true(engine.stage == Catapult.Stage.READY, "the throwers are mended for it")
	var hits := 0
	while hits < 4 and dragon.flying:
		if engine.stage != Catapult.Stage.READY and engine.crew_slot != 1:
			engine.mend()
		_stand(1, engine.global_position + Vector3(-3.0, 0.0, 0.0))
		_ask(1, CoopProtocol.Ask.THROWER, 0, CoopField.TAKE)
		if not await _until(func() -> bool: return not dragon.untouchable or not dragon.flying, 20.0):
			break
		engine._reload = 0.0
		engine.stones = 3
		var before: int = state.call()[2]
		_ask(1, CoopProtocol.Ask.THROWER, 0, CoopField.LOOSE, CoopField.pack_place(Vector3(5.0, 12.0, 0.0)))
		_ask(1, CoopProtocol.Ask.THROWER, 0, CoopField.HIT)
		if state.call()[2] > before:
			hits += 1
		await _frames(2)
	assert_true(hits == 4, "the stones a player reports hit it (%d)" % hits)
	assert_true(await _until(func() -> bool: return state.call()[0] == 2 and not dragon.untouchable, 20.0), "the fourth brings it down, and it stands up in its last shape")
	# Everybody gone in the middle of the fight.
	for hero in heroes:
		hero.remove_from_group(&"commander")
	await _frames(90)
	assert_true(is_instance_valid(dragon) and not dragon.is_dead, "with nobody left it waits")
	for hero in heroes:
		hero.add_to_group(&"commander")
	dragon.take_damage(DamageInfo.new(9999999, Enums.DamageType.PHYSICAL, heroes[0]))
	await _frames(5)
	assert_true(dragon.is_dead, "and then it falls")
	await _close()


func test_lamps() -> void:
	print("[TEST] soul lamps on the server")
	await _open(GameModeData.DARK_POINT)
	for wave in range(1, GameConfig.victory_wave + 1):
		_roads_there.append(_roads_of(run.waves, wave))
	var lamps := SoulLamps.find(get_tree())
	var rules := DemonRules.find(get_tree())
	assert_true(lamps != null and _field()["lamps"]["fuel"].size() == lamps.lamps().size(), "the players hear of the lamps")
	_stand(0, Vector3(0.0, 0.0, 0.0))
	_stand(1, Vector3(9.0, 0.0, 0.0))
	for i in 6:
		rules.drop_spot(Vector3(0.2 * i, 0.0, 0.0))
	rules.drop_spot(Vector3(9.0, 0.0, 0.0))
	assert_true((_field()["lamps"]["spots"] as PackedVector2Array).size() == 7, "and of the souls on the ground")
	await _frames(3)
	var loads: Dictionary = _field()["lamps"]["loads"]
	assert_true(loads[0] == 6 and loads[1] == 1 and rules.spot_count() == 0, "each carries what that player picked up (%s)" % [loads])
	var lamp: SoulLamp = lamps.lamps()[0]
	_stand(0, lamp.global_position)
	await _frames(90)
	loads = _field()["lamps"]["loads"]
	assert_true(loads[0] == 0 and loads[1] == 1 and lamp.is_burning(), "only the one at the lamp gives")

	lamp.fuel = lamps.data.lamp_most
	lamp.twin.fuel = lamp.fuel
	await _frames(30)
	var unit := (load("res://entities/enemy/demon/offerling.tscn") as PackedScene).instantiate() as Enemy
	unit.position = lamp.global_position + Vector3(4.0, 0.0, 0.0)
	unit.wave_hp_mult = 50.0
	run.waves.enemy_container.add_child(unit)
	unit.spawn_grace = false
	unit.is_in_spawn_zone = false
	unit.set_physics_process(false)
	await _frames(20)
	_ask(1, CoopProtocol.Ask.LAMP, 0)
	assert_true(lamp.fuel > 0.0, "who is not at the lamp cannot burst it")
	_ask(0, CoopProtocol.Ask.LAMP, 0)
	assert_true(lamp.fuel == 0.0 and _told.any(func(what: Array) -> bool: return what[0] == "lamp") and unit.burn_source == heroes[0],
			"who is can, all see it, and the fire is that player's")
	_ask(0, CoopProtocol.Ask.LAMP, 99)

	# A tower that fell.
	var slot: Slot = get_tree().get_nodes_in_group(&"slot").filter(func(each: Slot) -> bool: return each.is_free())[0]
	run.builds.place(slot, &"arrow")
	slot.ruin()
	await _frames(3)
	lamps._loads[1] = lamps.data.revive_souls
	_stand(0, Vector3(40.0, 0.0, 40.0))
	_stand(1, slot.anchor.global_position)
	assert_true(await _until(func() -> bool: return slot.state == Enums.SlotState.OCCUPIED, 12.0), "the souls of a player bring a fallen tower back")
	await _close()


## A run as a player's machine has it, with a line that goes nowhere.
func _open_guest(map: StringName) -> CoopClient:
	var client := CoopClient.new()
	client.slot = 1
	client.state = CoopClient.State.PLAYING
	client.map = map
	client.transport.free()
	client.transport = Wire.new()
	client.run = CoopGuestRun.new()
	client.run.stats = client.stats
	client.run.scenery.unit_of = func(id: int) -> Node: return client.units[id].enemy if client.units.has(id) else null
	add_child(client.run)
	client.run.open(client, 1, 77, map)
	client.commander = client.run.commander
	# The client itself stays out of the tree, so units need a place of their own.
	return client


func _close_guest(client: CoopClient) -> void:
	client.run.queue_free()
	client.run = null
	client.queue_free()
	await _frames(3)


class Wire extends CoopTransport:
	var sent: Array[Dictionary] = []

	func is_open() -> bool:
		return true

	func send(_peer: int, bytes: PackedByteArray) -> void:
		sent.append(CoopProtocol.decode(bytes))

	func asks(verb: StringName) -> int:
		return sent.filter(func(packet: Dictionary) -> bool: return packet.get("kind") == CoopProtocol.Kind.ASK and packet["text"] == verb).size()


func test_guest_inferno() -> void:
	print("[TEST] the Inferno on a player's machine")
	var client := _open_guest(GameModeData.INFERNO)
	await _frames(6)
	var wire := client.transport as Wire
	var engine := CoopField.thrower(get_tree(), 0) as Catapult
	var ready := [Catapult.Stage.READY, 3, 3, 0.0, 0, 0.0, 0.0, -1, 0.0, false]
	engine.follow(ready)
	var hero := client.commander
	hero.global_position = engine.global_position + Vector3(3.0, 0.0, 0.0)
	assert_true(engine.can_interact(), "a mended thrower can be taken")
	var press := InputEventAction.new()
	press.action = &"interact"
	press.pressed = true
	engine._unhandled_input(press)
	assert_true(wire.asks(CoopField.TAKE) == 1 and not engine.manned, "the key asks the server and waits for it")
	var mine := ready.duplicate()
	mine[0] = Catapult.Stage.OURS
	mine[7] = 1
	engine.follow(mine)
	assert_true(engine.manned, "with the arm given the player aims")
	await _frames(3)
	engine.fire()
	engine.fire()
	assert_true(wire.asks(CoopField.THROW) == 1 and engine.stones == 2, "one stone is asked for at a time")
	engine._unhandled_input(press)
	assert_true(wire.asks(CoopField.LEAVE) == 1 and not engine.manned, "the key lets go at once")
	engine.follow(mine)
	assert_true(not engine.manned, "news from before that does not take it again")
	var theirs := ready.duplicate()
	theirs[0] = Catapult.Stage.OURS
	theirs[7] = 0
	engine.follow(theirs)
	assert_true(not engine.manned and not engine.can_interact(), "one another player has cannot be taken")
	engine.show_ask(CoopField.LOOSE, Vector3(5.0, 12.0, 0.0), 0)
	engine.show_ask(CoopField.THEIRS, Catapult.WALL)
	var wreck := ready.duplicate()
	wreck[0] = Catapult.Stage.BROKEN
	engine.follow(wreck)
	assert_true(engine.stage == Catapult.Stage.BROKEN, "and it breaks here when it does there")

	# Every unit of this map as a copy.
	var first := CoopProtocol.UNIT_SCENES.find("res://levels/inferno/enemies/units/fire_slime.tscn")
	var fallen := 0
	for type in range(first, CoopProtocol.UNIT_SCENES.size()):
		var puppet := _copy(client, type, 100 + type)
		for i in 3:
			puppet.show(Vector3(10.0, 0.0, 0.1 * i), 0.0, {"clip": 0, "phase": 0.1 * i, "speed": 1.0, "hp": 0.9, "status": 0})
			await _frames(1)
		puppet.enemy.take_damage(DamageInfo.outgoing(1.0, 1.0, Enums.DamageType.PHYSICAL, hero))
		client.units.erase(100 + type)
		puppet.die(&"TOWER", false, true)
		fallen += int(puppet.enemy.is_dead)
		await _frames(1)
	assert_true(fallen == CoopProtocol.UNIT_SCENES.size() - first, "every unit of the map is shown and falls (%d)" % fallen)

	var dragon := _copy(client, CoopProtocol.UNIT_SCENES.find("res://levels/inferno/bosses/dragon_boss.tscn"), 60)
	var body := dragon.enemy as Dragon
	await _frames(30)
	assert_true(body.shape == 0 and not body.flying, "the dragon does nothing by itself here")
	client.run.show(["state", 60, [1, 2, 0, true, true, false, false, [0, &"", null, 0, {}]]])
	assert_true(body.shape == 1 and body.flying and dragon._clips == CoopPuppet.clip_names(body.anim_player) and bool(body.mind.call(&"is_sight_target")),
			"it changes its shape with the server's, and can be aimed at in the sky")
	assert_true((body.mind.call(&"hit_spheres") as Array).size() == 3, "its body can be met by a stone")
	client.run.show(["state", 60, [1, 2, 1, true, true, false, false, [0, &"", null, 0, {}]]])
	client.run.show(["state", 60, [2, 3, 4, false, false, false, false, [0, &"", null, 0, {}]]])
	assert_true(body.shape == 2 and not body.flying and not bool(body.mind.call(&"is_sight_target")), "and comes down with it")
	client.units.erase(60)
	dragon.enemy.queue_free()

	var wagon := _copy(client, CoopProtocol.UNIT_SCENES.find("res://levels/inferno/siege_wagon.tscn"), 61)
	client.run.show(["state", 61, [4, false, 0, 120]])
	assert_true(wagon.enemy.data.gold_reward == 120 and (wagon.enemy.get(&"_count") as Label3D).visible, "a wagon shows its load and pays for it")
	client.units.erase(61)
	wagon.enemy.queue_free()
	await _close_guest(client)


## The demons of the dark point as copies, killed in the middle of a blow: a copy winds up without an area of its own.
func _fall_mid_blow(client: CoopClient) -> void:
	var errors := ErrorCounter.new()
	OS.add_logger(errors)
	var demons := 0
	var fallen := 0
	for type in CoopProtocol.UNIT_SCENES.size():
		if not CoopProtocol.UNIT_SCENES[type].begins_with("res://entities/enemy/demon/"):
			continue
		var puppet := _copy(client, type, 200 + type)
		var demon := puppet.enemy as DemonEnemy
		if demon != null:
			demons += 1
			puppet._show_act(demon, CoopProtocol.Act.BLOW, 0.5)
			puppet.die(&"TOWER", false, true)
			fallen += int(demon.is_dead and not demon.is_blowing())
		else:
			puppet.enemy.queue_free()
		client.units.erase(200 + type)
		await _frames(1)
	OS.remove_logger(errors)
	assert_true(demons > 10 and fallen == demons and errors.count == 0,
			"every demon can fall in the middle of a blow (%d of %d, %d script errors)" % [fallen, demons, errors.count])


func _copy(client: CoopClient, type: int, id: int, at := Vector3(10.0, 0.0, 0.0), wave := 1) -> CoopPuppet:
	var unit := (load(CoopProtocol.UNIT_SCENES[type]) as PackedScene).instantiate() as Enemy
	unit.position = at
	unit.spawn_wave = wave
	add_child(unit)
	unit.health.restore_state(500.0, 500, 0.0)
	var puppet := CoopPuppet.new()
	puppet.setup(unit, id, _link)
	client.units[id] = puppet
	client.run.greet(unit)
	return puppet


func test_guest_lamps() -> void:
	print("[TEST] soul lamps on a player's machine")
	var client := _open_guest(GameModeData.DARK_POINT)
	await _frames(6)
	var lamps := SoulLamps.find(get_tree())
	var rules := DemonRules.find(get_tree())
	var most := lamps.data.lamp_most
	var fuel := lamps.lamps().map(func(_lamp: SoulLamp) -> float: return most)
	var state := {"fuel": fuel, "loads": {0: 3, 1: 5}, "souls": {}, "spots": PackedVector2Array([Vector2(1.0, 2.0), Vector2(3.0, 4.0)])}
	lamps.follow(state, 1)
	assert_true(lamps.carried == 5 and lamps.lamps()[0].fuel == most and rules.spot_count() == 2, "the player's own load, the fire and the souls are shown")
	client.commander.global_position = Vector3(1.0, 0.0, 2.0)
	await _frames(5)
	assert_true(rules.spot_count() == 2 and lamps.carried == 5, "this machine picks nothing up by itself")
	lamps.show_burst(0, 1.0)
	var slot: Slot = get_tree().get_nodes_in_group(&"slot").filter(func(each: Slot) -> bool: return each.is_free())[0]
	var builds := get_tree().get_first_node_in_group(&"build_service") as BuildService
	builds.follow(slot.slot_id, &"arrow", 1, 50)
	builds.follow(slot.slot_id, &"arrow", 0, 0)
	assert_true(slot.state == Enums.SlotState.RUINED, "a tower falls here when it does there")
	await _frames(2)
	state["souls"] = {slot.slot_id: 7}
	lamps.follow(state, 1)
	assert_true(lamps._revivals[slot.slot_id].souls == 7, "the souls given to it are counted")
	builds.follow(slot.slot_id, &"arrow", 1, 40)
	assert_true(slot.state == Enums.SlotState.OCCUPIED and slot.tower.health.hp == 40, "and stands again when it does there")
	await _fall_mid_blow(client)
	await _light_roads(client)
	await _close_guest(client)


## Names of the roads that are lit, in order.
func _lit_roads() -> Array[String]:
	var lit: Array[String] = []
	for node in find_children("Guide", "LaneGuide", true, false):
		if (node as LaneGuide).is_lit():
			lit.append(String((node as LaneGuide).lane))
	lit.sort()
	return lit


## Name of the road of each spawn zone a wave uses, in order -> where that zone is.
func _roads_of(waves: WaveManager, wave: int) -> Dictionary[String, Vector3]:
	var roads: Dictionary[String, Vector3] = {}
	for zone in waves.get_wave_zones(wave):
		roads[String(zone.name)] = zone.global_position
	roads.sort()
	return roads


## The units that came before have lit roads of their own.
func _light_roads(client: CoopClient) -> void:
	EventBus.wave_cleared.emit(GameConfig.victory_wave)
	var type := CoopProtocol.UNIT_SCENES.find("res://entities/enemy/demon/offerling.tscn")
	var is_same := true
	var wrong := ""
	for wave in range(1, GameConfig.victory_wave + 1):
		var roads := _roads_of(client.run.waves, wave)
		is_same = is_same and roads == _roads_there[wave - 1] and not roads.is_empty()
		for road in roads:
			_copy(client, type, 300 + wave, roads[road], wave).enemy.queue_free()
		if _lit_roads() != Array(roads.keys(), TYPE_STRING, &"", null):
			wrong = "wave %d: %s lit, %s used" % [wave, _lit_roads(), roads.keys()]
		EventBus.wave_cleared.emit(wave)
		if not _lit_roads().is_empty():
			wrong = "wave %d: %s lit once it is over" % [wave, _lit_roads()]
		await _frames(1)
	assert_true(is_same, "a wave has the same roads here as on the server")
	assert_true(wrong == "", "the roads its units come in by light up until it is over (%s)" % (wrong if wrong != "" else "all waves"))

	# A unit that is called in the middle of a fight, off the roads of its wave, and one out of a portal on another road.
	var own := _roads_of(client.run.waves, 1)
	var other: Area3D = get_tree().get_nodes_in_group(&"spawn_zone").filter(func(zone: Node) -> bool: return not own.has(String(zone.name)))[0]
	_copy(client, type, 400, other.global_position, 1).enemy.queue_free()
	assert_true(_lit_roads().all(func(road: String) -> bool: return own.has(road)), "a unit away from the roads of its wave lights no other (%s)" % [_lit_roads()])
	EventBus.wave_lane_chosen.emit(1, other.name)
	_copy(client, type, 401, other.global_position, 1).enemy.queue_free()
	assert_true(_lit_roads().has(String(other.name)), "a portal lights the road it stands on")
	client.units.erase(400)
	client.units.erase(401)


func test_effects() -> void:
	print("[TEST] what units leave in the world")
	await _open(GameModeData.CAVE)
	var unit := (load("res://levels/cave/enemies/units/frost_mage.tscn") as PackedScene).instantiate() as Enemy
	unit.position = Vector3(40.0, 0.0, 0.0)
	run.waves.enemy_container.add_child(unit)
	unit.set_physics_process(false)
	run.relay.id_of = func(node: Node) -> int: return 9 if node == unit else 0
	await _frames(2)
	_told.clear()
	var field := unit.get_parent()
	var cave := load(CoopScenery.ECHOED[&"cave_fx"]) as GDScript
	cave.call(&"ring", field, Vector3(3.0, 0.0, 0.0), 2.0, Color.RED)
	DemonImpact.play(field, DemonArea.ring(Vector3.ZERO, 1.0, 3.0), DemonFxLook.new())
	AbyssSparks.throw(field, 0, Vector3.UP, Vector3.UP, 4, DemonFxLook.new())
	DemonCharge.gather(unit.get_node(^"Model"), 1.0, DemonFxLook.new())
	DemonBeam.link(field, unit, heroes[1], DemonFxLook.new(), 1.0)
	# Effects go out at the end of the tick.
	await _frames(1)
	var told := _told.filter(func(what: Array) -> bool: return what[0] == "fx").map(func(what: Array) -> StringName: return what[2])
	assert_true(told == [&"ring", &"play", &"throw", &"gather", &"link"], "each effect is told once, what it draws with others is not (%s)" % [told])
	var shard: Node3D = (load("res://levels/cave/enemies/frost_shard.gd") as GDScript).new()
	shard.call(&"setup", unit, unit.data, Vector3(-6.0, 0.0, 0.0), Vector3.RIGHT, 50)
	field.add_child(shard)
	# The blade of an elite is only made as it is thrown.
	var blade: Node3D = (load("res://entities/enemy/skills/scythe_boomerang.gd") as GDScript).new()
	field.add_child(blade)
	blade.call(&"launch", unit, Vector3(-6.0, 0.0, 0.0), Vector3(6.0, 0.0, 0.0), unit.get_node(^"Model"))
	var ring: Node3D = (load("res://entities/enemy/demon/boss/sacrifice_hierophant/rite_ring.gd") as GDScript).new()
	field.add_child(ring)
	ring.call(&"open", 3.0, 5.0)
	var pile: Node3D = (load("res://levels/cave/enemies/bone_pile.gd") as GDScript).new()
	pile.call(&"setup", 30.0, 2, false)
	field.add_child(pile)
	pile.global_position = Vector3(-20.0, 0.0, 0.0)
	var giant := (load("res://levels/cave/enemies/units/ice_giant.tscn") as PackedScene).instantiate() as Enemy
	giant.position = Vector3(-30.0, 0.0, 0.0)
	field.add_child(giant)
	giant.set_physics_process(false)
	run.relay.id_of = func(node: Node) -> int: return 9 if node == unit else 10 if node == giant else 0
	giant.call(&"_drop_head")
	await _frames(1)
	_stand(1, Vector3(-19.0, 0.0, 0.0))
	run.take_ask(heroes[1], CoopProtocol.decode(CoopProtocol.ask(CoopProtocol.Ask.SWING, -PI * 0.5, "", "")), heroes)
	assert_true(pile.get(&"cuts_left") == 1 and _told[-1][0] == "thing_call", "the sword of any player cuts a pile of bones")
	var verbs := _told.map(func(what: Array) -> String: return what[0])
	assert_true("thing" in verbs and "thing_made" in verbs, "so is what runs by itself")
	ring.free()
	assert_true(_told[-1][0] == "thing_gone", "and that it is gone")
	# Over the wire, as the players get it.
	var plain: Array = _told.map(func(what: Array) -> Array: return CoopProtocol.decode(CoopProtocol.show(1, 0.0, what))["what"])
	plain.pop_back()
	await _close()

	var client := _open_guest(GameModeData.CAVE)
	await _frames(6)
	_copy(client, CoopProtocol.UNIT_SCENES.find("res://levels/cave/enemies/units/frost_mage.tscn"), 9)
	_copy(client, CoopProtocol.UNIT_SCENES.find("res://levels/cave/enemies/units/ice_giant.tscn"), 10)
	client.run.scenery.hero_of = func(_slot: int) -> Node3D: return client.commander
	client.commander.global_position = Vector3.ZERO
	var errors := ErrorCounter.new()
	OS.add_logger(errors)
	var empty := 0
	for what: Array in plain:
		var before := get_tree().get_node_count()
		client.run.show(what)
		empty += int(get_tree().get_node_count() == before)
	var health: HealthComponent = client.commander.health
	var hp := health.hp
	var here := CoopThings.to_cut(get_tree())
	assert_true(here.size() == 2 and here.any(func(thing: Node) -> bool: return thing.get(&"cuts_left") == 1), "the bones and the giant's head lie here too, the bones cut once (%d)" % here.size())
	EventBus.commander_swing_struck.emit(1, Vector3.LEFT)
	assert_true((client.transport as Wire).sent.any(func(packet: Dictionary) -> bool: return packet.get("what") == CoopProtocol.Ask.SWING), "a swing here is told to the server")
	await _frames(90)
	OS.remove_logger(errors)
	assert_true(empty == 0 and errors.count == 0, "all of it is shown on a player's machine (%d missing, %d script errors)" % [empty, errors.count])
	assert_true(health.hp == hp, "and hurts nobody there")
	await _close_guest(client)


func test_intro() -> void:
	print("[TEST] a boss comes in")
	var errors := ErrorCounter.new()
	OS.add_logger(errors)
	await _open(GameModeData.CAMPAIGN)
	var length := GameConfig.boss_intro_duration
	var stage := get_tree().get_first_node_in_group(&"boss_entrance_stage")
	run.waves.start_boss_intro()
	run.waves.enemy_container.add_child((load("res://entities/enemy/bulwark.tscn") as PackedScene).instantiate())
	EventBus.enemy_spawned.emit(run.waves.enemy_container.get_child(-1))
	await get_tree().create_timer(length * 0.7, true, false, true).timeout
	assert_true(get_tree().paused and not stage.playing, "the server stands still and draws nothing")
	await get_tree().create_timer(length * 0.3 + 0.2, true, false, true).timeout
	assert_true(not get_tree().paused and GameState.wave_state == &"BOSS_COMBAT", "and the fight goes on after it")
	await _close()

	for map in [GameModeData.CAMPAIGN, GameModeData.CAVE, GameModeData.DARK_POINT, GameModeData.INFERNO]:
		var client := _open_guest(map)
		await _frames(6)
		stage = get_tree().get_first_node_in_group(&"boss_entrance_stage")
		var bosses := 0
		var staged := 0
		for type in CoopProtocol.UNIT_SCENES.size():
			if not _comes_on(CoopProtocol.UNIT_SCENES[type], map):
				continue
			client.clock.start(100.0)
			client._run_signal(&"state_changed", {"index": CoopRelay.SIGNALS.find(&"state_changed"), "args": [&"BOSS_INTRO", &"COMBAT"]}, 0.0)
			var before := client.clock.server_now()
			var started := CoopClock.real_now()
			var copy := _copy(client, type, 300 + type)
			bosses += 1
			staged += int(get_tree().paused and stage.playing)
			await get_tree().create_timer(0.4, true, false, true).timeout
			# The first of a map is watched to its end.
			if bosses > 1:
				TimeManager.cut_boss_intro()
			await TimeManager.boss_intro_finished
			await _frames(2)
			staged -= int(get_tree().paused or stage.playing)
			# The server stands for the whole intro, also where this one was cut short.
			if absf(client.clock.server_now() - before - (CoopClock.real_now() - started) + length) > 0.15:
				staged = -100
			client.units.erase(300 + type)
			copy.enemy.queue_free()
			await _frames(2)
		assert_true(bosses > 0 and staged == bosses, "%s: every boss is shown coming in, and the clock stands meanwhile (%d of %d)" % [map, staged, bosses])
		await _close_guest(client)
	OS.remove_logger(errors)
	assert_true(errors.count == 0, "without script errors (%d)" % errors.count)


## Whether it is a boss of that map with an entrance of its own.
func _comes_on(path: String, map: StringName) -> bool:
	var home := "/cave/" if map == GameModeData.CAVE else "/demon/boss/" if map == GameModeData.DARK_POINT else "/inferno/" if map == GameModeData.INFERNO else "/enemy/"
	if not path.contains(home) or map == GameModeData.CAMPAIGN and path.contains("/demon/"):
		return false
	var unit := (load(path) as PackedScene).instantiate()
	var is_shown: bool = unit is BossEnemy and unit.data != null and ENTRANCE.has_entrance(unit)
	unit.free()
	return is_shown
