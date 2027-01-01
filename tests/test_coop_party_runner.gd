extends Node3D
## Automated test runner for what the players of a co-op run share and what each has alone, with the server's run in
## this process and up to five stand-ins for the players:
## - the free towers are one pool, and anybody may use all of it
## - there are as many tower cards as levels left to give; one on a table is out of the pool, and one bought too late
##   costs its price and does nothing
## - a wave is called once everybody here has voted; a player who goes no longer counts
## - the rules grow with the players and never shrink in a run
## - two players on one unit: the first Battle Cry keeps it, the deeper wound and the hotter fire stay
## - every boss pays every player, not only the first
## - the full repair is sold once a wave to all of them together
## - who comes in late may load for long

const COMMANDER := preload("res://entities/commander/commander.tscn")
const GRUNT := preload("res://entities/enemy/grunt.tscn")

var passes: int = 0
var fails: int = 0
var run: CoopHostRun
var heroes: Array[CoopHeroProxy] = []
var _shown: Array[Array] = []
var _calls := 0


func _ready() -> void:
	await test_shared_run()
	test_clashes()
	await test_cards()
	test_sword_moves()
	test_sword_lists()
	await test_sword_owner()
	test_every_boss_pays()
	test_places()
	test_late_comer()
	await test_results()
	print("TEST SUMMARY: %d PASSED, %d FAILED" % [passes, fails])
	get_tree().quit(0 if fails == 0 else 1)


func assert_true(cond: bool, test_name: String) -> void:
	if cond:
		passes += 1
		print("  [PASS] %s" % test_name)
	else:
		fails += 1
		printerr("  [FAIL] %s" % test_name)


func _ask(who: int, what: CoopProtocol.Ask, number := 0.0, text := "", other := "") -> void:
	run.take_ask(heroes[who], CoopProtocol.decode(CoopProtocol.ask(what, number, text, other)), heroes)


func _world() -> Dictionary:
	return CoopProtocol.decode(CoopProtocol.world(0.0, run.get_world_state(heroes)))["state"]


func _bit(card: StringName) -> int:
	return 1 << TowerCards.ALL.find(card)


func _hero(slot: int) -> CoopHeroProxy:
	var hero := CoopHeroProxy.new()
	hero.slot = slot
	hero.flags = 0
	hero.health.max_hp = 100
	hero.health.hp = 100
	add_child(hero)
	return hero


func test_shared_run() -> void:
	print("[TEST] what the party shares")
	var hp_before := GameModeData.load_mode(GameModeData.CAMPAIGN).enemy_hp_mult
	run = CoopHostRun.new()
	add_child(run)
	run.shown.connect(func(what: Array) -> void: _shown.append(what))
	run.open(77, GameModeData.CAMPAIGN, CoopServer.LEVEL_EXTRAS)
	EventBus.next_wave_requested.connect(func() -> void: _calls += 1)
	for i in 5:
		heroes.append(_hero(i))
	for i in 3:
		await get_tree().process_frame
	# It starts by itself only under the scene of the server.
	run._run_state.start_run()
	run.set_players(5)
	var map_rules := GameModeData.load_mode(GameModeData.CAMPAIGN)
	assert_true(run._run_state.mode.enemy_hp_mult > map_rules.enemy_hp_mult and run._run_state.mode.damage_to_commander_mult > map_rules.damage_to_commander_mult,
			"units of a run for five have more HP and hit harder")
	assert_true(map_rules == GameModeData.load_mode(GameModeData.CAMPAIGN) and is_equal_approx(map_rules.enemy_hp_mult, hp_before), "and the map's own rules stay as they are")

	# Towers.
	var free := get_tree().get_nodes_in_group(&"slot").filter(func(slot: Slot) -> bool: return slot.is_free()).map(func(slot: Slot) -> String: return slot.slot_id)
	var turns := run.builds.get_placements_left()
	assert_true(turns >= 2 and _world()["left"] == turns, "everybody sees the same %d free towers" % turns)
	_ask(3, CoopProtocol.Ask.BUILD, 0.0, free[0], "arrow")
	_ask(1, CoopProtocol.Ask.BUILD, 0.0, free[0], "cannon")
	assert_true(run.builds.get_tower_levels() == {&"arrow": [1]} and _world()["left"] == turns - 1, "two on one slot: the first builds, and the other's turn is not lost")
	for i in range(1, turns):
		_ask(3, CoopProtocol.Ask.BUILD, 0.0, free[i], "arrow")
	assert_true(run.builds.get_tower_levels()[&"arrow"].size() == turns and _world()["left"] == 0, "one player may use up all of them")
	_ask(0, CoopProtocol.Ask.BUILD, 0.0, free[-1], "arrow")
	assert_true(run.builds.get_tower_levels()[&"arrow"].size() == turns, "and then nobody has one left")

	# Tower cards.
	var arrows := turns * 2
	var up := _bit(TowerCards.UPGRADE_ARROW)
	assert_true(run.cards_left(TowerCards.UPGRADE_ARROW) == arrows and run.cards_left(TowerCards.UPGRADE_CANNON) == 0, "one card for each level the standing towers can rise")
	for i in 5:
		_ask(i, CoopProtocol.Ask.TABLE, up)
	var holding := CoopHostRun.count_on_tables(run._tables, TowerCards.ALL.find(TowerCards.UPGRADE_ARROW))
	assert_true(holding == mini(arrows, 5) and _shown.filter(func(what: Array) -> bool: return what[0] == "refused").size() == 5 - mini(arrows, 5),
			"no more tables hold one than there are (%d of %d)" % [holding, arrows])
	while run.cards_left(TowerCards.UPGRADE_ARROW) > 1:
		_ask(0, CoopProtocol.Ask.TABLE, up)
		var before := run.cards_left(TowerCards.UPGRADE_ARROW)
		if int(run._tables.get(0, 0)) & up == 0:
			for i in range(1, 5):
				_ask(i, CoopProtocol.Ask.TABLE, 0)
			continue
		_ask(0, CoopProtocol.Ask.TOWER_CARD, 0.0, TowerCards.UPGRADE_ARROW)
		if run.cards_left(TowerCards.UPGRADE_ARROW) != before - 1:
			assert_true(false, "a card raises one tower by one level")
			break
	for i in range(1, 5):
		_ask(i, CoopProtocol.Ask.TABLE, 0)
	_shown.clear()
	_ask(2, CoopProtocol.Ask.TABLE, up)
	_ask(4, CoopProtocol.Ask.TABLE, up)
	assert_true(run._tables.has(2) and not run._tables.has(4) and _shown == [["refused", 4, up]], "the last card goes to whoever drew it first, the other draws again")
	var levels: Dictionary = run.builds.get_tower_levels().duplicate(true)
	_ask(4, CoopProtocol.Ask.TOWER_CARD, 0.0, TowerCards.UPGRADE_ARROW)
	assert_true(run.builds.get_tower_levels() == levels, "a card that is not on one's table does nothing")
	run.clear_table(2)
	_ask(4, CoopProtocol.Ask.TABLE, up)
	assert_true(run._tables.has(4), "the card of a player who went is free again")
	# The tower it was meant for rises on its own, as if two had been sold at once.
	for slot: Slot in get_tree().get_nodes_in_group(&"slot"):
		if slot.tower != null:
			slot.tower.apply_level(GameConfig.tower_max_level)
	_ask(4, CoopProtocol.Ask.TOWER_CARD, 0.0, TowerCards.UPGRADE_ARROW)
	assert_true(run.builds.get_tower_levels()[&"arrow"].all(func(level: int) -> bool: return level == GameConfig.tower_max_level) and not int(run._tables.get(4, 0)) & up,
			"a card with nothing left to raise is used up and does nothing")
	var wound := _bit(TowerCards.WOUND)
	var most := run.cards_left(TowerCards.WOUND)
	for i in most:
		_ask(i % 5, CoopProtocol.Ask.TABLE, wound)
		_ask(i % 5, CoopProtocol.Ask.TOWER_CARD, 0.0, TowerCards.WOUND)
	assert_true(run.cards_left(TowerCards.WOUND) == 0 and _world()["card_levels"][TowerCards.ALL.find(TowerCards.WOUND)] == most, "the levels of the other tower cards belong to all, whoever buys them")

	# Votes.
	_calls = 0
	for i in 4:
		_ask(i, CoopProtocol.Ask.NEXT_WAVE)
	_ask(0, CoopProtocol.Ask.NEXT_WAVE)
	assert_true(_calls == 0 and _world()["ready"].size() == 4 and _world()["here"] == 5, "four of five votes do not call a wave")
	heroes[4].silent = CoopHostRun.VOTE_PATIENCE + 1.0
	assert_true(_world()["here"] == 4, "a player nothing has been heard of for long is not waited for")
	heroes[4].silent = 0.0
	var gone: CoopHeroProxy = heroes.pop_back()
	gone.remove_from_group(&"commander")
	run.count_votes(heroes)
	assert_true(_calls == 1 and run._started, "when the last one missing goes, the votes of the others are enough")
	assert_true(_world()["ready"].is_empty(), "and the next wave needs new ones")
	run.set_players(4)
	assert_true(run._players == 5, "a run for five stays one")
	gone.free()

	# A bonus is told to every player.
	_shown.clear()
	run.waves._pay_cycle_bonus(60.0, 5)
	assert_true(_shown.size() == 1 and _shown[0][0] == "bonus" and _shown[0][1] > 0, "the bonus of a wave cleared early goes to everybody (%s)" % [_shown])

	# The one full repair of a wave.
	assert_true(not _world()["restored"], "at first nobody has bought the full repair")
	_ask(0, CoopProtocol.Ask.REPAIR, 1.0)
	assert_true(_world()["restored"], "once one has, everybody hears that it is gone")
	run.waves.current_wave += 1
	assert_true(not _world()["restored"], "until the next wave")
	_ask(0, CoopProtocol.Ask.RESTORE_TOWERS)
	assert_true(_world()["restored"], "it is gone too when only the towers were hurt")
	run.fortress.health.hp -= 50
	_ask(1, CoopProtocol.Ask.REPAIR, 1.0)
	assert_true(run.fortress.is_full(), "and one who paid at the same moment still gets the Fortress repaired")
	run.waves.current_wave -= 1

	for hero in heroes:
		hero.queue_free()
	heroes.clear()
	run.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame


## Two players do something to the same unit at the same time.
func test_clashes() -> void:
	print("[TEST] two players on one unit")
	var server := CoopServer.new()
	server.run = CoopHostRun.new()
	var one := _hero(0)
	var other := _hero(1)
	other.global_position = Vector3(2.0, 0.0, 0.0)
	var unit := GRUNT.instantiate() as Enemy
	add_child(unit)
	unit.spawn_grace = false
	unit.is_in_spawn_zone = false
	unit.global_position = Vector3(1.0, 0.0, 0.0)
	server._units[7] = unit
	var cry := func(hero: CoopHeroProxy) -> void: server._take_taunt(hero, CoopProtocol.decode(CoopProtocol.taunt(7, 4.0)))
	cry.call(one)
	cry.call(other)
	assert_true(unit.current_target == one and unit.taunted_by_player, "the first of two cries keeps the unit")
	one.flags = CoopProtocol.HERO_AWAY
	cry.call(other)
	assert_true(unit.current_target == other, "until that player is off the field: then the next cry counts")
	other.health.hp = 0
	one.flags = 0
	cry.call(one)
	assert_true(unit.current_target == one, "or down")
	one.free()
	other.health.hp = 100
	cry.call(other)
	assert_true(unit.current_target == other, "or gone from the run altogether")
	var third := _hero(2)
	var effect := func(hero: CoopHeroProxy, what: CoopProtocol.Effect, x: float, seconds: float) -> void:
		server._take_effect(hero, CoopProtocol.decode(CoopProtocol.effect(7, what, x, seconds, Vector3.ZERO, Enums.DamageType.PHYSICAL, "test")))
	effect.call(other, CoopProtocol.Effect.WOUND, 0.2, 3.0)
	effect.call(third, CoopProtocol.Effect.WOUND, 0.05, 3.0)
	assert_true(is_equal_approx(unit.wound_pct, 0.2), "a weaker wound does not take the deeper one away")
	effect.call(other, CoopProtocol.Effect.BURN, 60.0, 3.0)
	effect.call(third, CoopProtocol.Effect.BURN, 6.0, 3.0)
	assert_true(is_equal_approx(unit.burn_per_tick, 20.0) and unit.burn_source == other, "nor a weaker fire the hotter one")
	effect.call(third, CoopProtocol.Effect.BURN, 90.0, 3.0)
	assert_true(is_equal_approx(unit.burn_per_tick, 30.0) and unit.burn_source == third, "a hotter one takes over")
	effect.call(other, CoopProtocol.Effect.STUN, 1.0, 0.0)
	var stunned := unit.is_long_stunned()
	effect.call(third, CoopProtocol.Effect.STUN, 1.0, 0.0)
	unit.health.hp = 1
	unit.is_dead = true
	effect.call(third, CoopProtocol.Effect.WOUND, 0.9, 3.0)
	cry.call(third)
	assert_true(is_equal_approx(unit.wound_pct, 0.2) and unit.current_target == other, "nothing reaches a unit another player has just killed (stunned before: %s)" % stunned)
	unit.free()
	other.free()
	third.free()
	server.run.free()
	server.free()


## Keeps what the server or a player would have put on the line.
class Line extends CoopTransport:
	var sent: Array[Dictionary] = []
	## Who each packet of sent went to.
	var peers: Array[int] = []

	func send(peer: int, bytes: PackedByteArray) -> void:
		peers.append(peer)
		sent.append(CoopProtocol.decode(bytes))

	func send_cards(rows: Array) -> void:
		sent.append(CoopProtocol.decode(CoopProtocol.cards(rows)))

	## What was shown to everybody under this name.
	func shown(name_of: String) -> Array:
		return sent.filter(func(packet: Dictionary) -> bool: return packet.get("kind") == CoopProtocol.Kind.SHOW and packet["what"][0] == name_of) \
				.map(func(packet: Dictionary) -> Array: return packet["what"])


## The passive cards of one player on their way to the others, through the server.
func test_cards() -> void:
	print("[TEST] passive cards between players")
	var server := CoopServer.new()
	var line := Line.new()
	server.transport.free()
	server.transport = line
	server.run = CoopHostRun.new()
	server._has_begun = true
	server._on_peer_joined(7)
	var hero := _hero(0)
	server._peers[7]["proxy"] = hero
	var client: Dictionary = server._peers[7]
	var move := CoopProtocol.card_move(&"kill_streak", &"hunt", [3])
	var held := CoopProtocol.cards([[&"kill_streak", 99, [1]]])
	server._on_packet(7, move)
	assert_true(line.sent.is_empty(), "a move of a card its player does not hold is dropped")
	server._on_packet(7, held)
	assert_true(hero.cards == [[&"kill_streak", CoopHeroProxy.CARD_LEVEL_MAX, [1]]], "the server keeps the list, levels within bounds (%s)" % [hero.cards])
	server._on_packet(7, move)
	var names := line.sent.map(func(packet: Dictionary) -> String: return packet["what"][0])
	assert_true(names == ["cards", "card"], "a list and a move in one tick reach the others in that order (%s)" % [names])
	assert_true(line.shown("card") == [["card", 0, &"kill_streak", &"hunt", [3]]], "with whose card it is and what it does")
	line.sent.clear()
	server._tell_cards()
	assert_true(line.sent.is_empty(), "an unchanged list is not told again")
	server._send_full(7)
	server._tell_cards()
	assert_true(line.shown("cards").size() == 1, "somebody who comes in is told every list again")
	line.sent.clear()
	hero.flags = CoopProtocol.HERO_DEAD
	server._on_packet(7, move)
	hero.flags = CoopProtocol.HERO_AWAY
	server._on_packet(7, move)
	assert_true(line.shown("card").is_empty(), "nothing moves for a fox that is down or off the field")
	hero.flags = 0
	var told: Array = []
	server.run.shown.connect(func(what: Array) -> void: told.append(what))
	client["card_moves"] = 0
	for i in 200:
		server._on_packet(7, move)
	assert_true(line.shown("card").size() == CoopServer.CARD_MOVES_PER_SECOND, "200 moves in a second: %d are shown" % line.shown("card").size())
	server._on_packet(7, CoopProtocol.ask(CoopProtocol.Ask.CAST, 1.0, "whirlwind", "0"))
	assert_true(told.size() == 1, "and what the player asks right after is still heard")
	line.sent.clear()
	client["card_lists"] = 0
	for i in 200:
		server._on_packet(7, CoopProtocol.cards([[&"kill_streak", 1 + i % 2, [0]]]))
		server._tell_cards()
	assert_true(line.shown("cards").size() == CoopServer.CARD_LISTS_PER_SECOND, "lists have their own measure too (%d)" % line.shown("cards").size())
	server._watch_peer(7, 1.0)
	assert_true(client["card_moves"] == 0 and client["card_lists"] == 0, "both start over each second")
	line.sent.clear()
	server._on_packet(7, CoopProtocol.cards([[&"frost_edge", 1, [32767]], [&"soul_harvest", 1, [-5]]]))
	server._tell_cards()
	var bounded := [[&"frost_edge", 1, [CoopHeroProxy.CARD_STATE_MAX]], [&"soul_harvest", 1, [0]]]
	assert_true(hero.cards == bounded, "a made-up count is held within bounds (%s)" % [hero.cards])
	assert_true(line.shown("cards").size() == 1 and line.shown("cards")[0][2] == bounded, "and so the others get it (%s)" % [line.shown("cards")])
	_check_card_counts_fit()
	server.run.free()
	server.free()
	line.free()

	var commander := COMMANDER.instantiate() as CharacterBody3D
	add_child(commander)
	var guest := CoopGuestRun.new()
	var mine := Line.new()
	guest._slot = 0
	guest._client = mine
	guest.commander = commander
	guest._tell_cards(0.1)
	assert_true(mine.sent.is_empty(), "a player without a card says nothing")
	(commander.get(&"passive_runner") as PassiveRunner).set_card_level(&"kill_streak", 2)
	guest._tell_cards(0.1)
	guest._tell_cards(0.1)
	assert_true(mine.sent.size() == 1 and mine.sent[0]["rows"] == [[&"kill_streak", 2, [0]]], "a new card is told once (%s)" % [mine.sent])
	guest.show(["cards", 0, []])
	guest._tell_cards(0.01)
	guest._tell_cards(0.1)
	assert_true(mine.sent.size() == 2, "a server that holds nothing, as after a lost line, is told again")
	guest.show(["cards", 0, mine.sent[1]["rows"]])
	guest._tell_cards(0.1)
	assert_true(mine.sent.size() == 2, "until it holds the same")
	var heard: Array = []
	guest.ally_cards.connect(func(slot: int, rows: Array) -> void: heard.append([slot, rows]))
	guest.ally_card.connect(func(slot: int, card: StringName, what: StringName, args: Array) -> void: heard.append([slot, card, what, args]))
	guest.show(["cards", 1, []])
	guest.show(["card", 1, &"kill_streak", &"hunt", [3]])
	guest.show(["card", 0, &"kill_streak", &"hunt", [3]])
	assert_true(heard == [[1, []], [1, &"kill_streak", &"hunt", [3]]], "the others' cards are passed on, one's own are not (%s)" % [heard])
	guest.free()
	mine.free()
	commander.queue_free()
	await get_tree().process_frame


## The bound on a card's counts must leave room for every card as full as its own data lets it get.
## A server with one player in peer 7, over a line that keeps what it sends.
func _sword_server(line: Line) -> CoopServer:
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


## What lies on the field as peer is told of it when it asks for everything.
func _told_in_full(server: CoopServer, line: Line, peer: int) -> Array:
	line.sent.clear()
	line.peers.clear()
	server._send_full(peer)
	return line.shown("sword")


## The server's counts of a second start over; the player has not gone quiet in it.
func _next_second(server: CoopServer) -> void:
	server._watch_peer(7, 1.0)
	server._peers[7]["proxy"].silent = 0.0


## What a sword leaves on the field, on its way to the others and to whoever comes in later.
func test_sword_moves() -> void:
	print("[TEST] what a sword leaves on the field")
	var line := Line.new()
	var server := _sword_server(line)
	var hero: CoopHeroProxy = server._peers[7]["proxy"]
	var fire := CoopProtocol.card_move(&"burn", &"lay", [Vector3(2.0, 0.0, 0.0), 1.0, 1.25])
	var burns := (load("res://data/weapons/burn.tres") as WeaponData).get_param(&"ground_duration")
	hero.weapon = CoopProtocol.WEAPONS.find(&"sword_base")
	server._on_packet(7, fire)
	hero.weapon = 200
	server._on_packet(7, fire)
	server._on_packet(7, CoopProtocol.card_move(&"swift", &"call_up", [Vector3.ZERO, 0.0]))
	assert_true(line.shown("sword").is_empty(), "nothing is laid by a sword its player does not hold, whatever weapon they say")
	hero.weapon = CoopProtocol.WEAPONS.find(&"burn")
	server._on_packet(7, fire)
	var laid := line.shown("sword")
	assert_true(laid.size() == 1 and laid[0].slice(0, 4) == ["sword", 0, &"burn", &"lay"] and laid[0][5] == 0.0, "the one in hand does (%s)" % [laid])
	assert_true(not laid.is_empty() and (laid[0][4][0] as Vector3).is_equal_approx(Vector3(2.0, 0.0, 0.0))
			and is_equal_approx(laid[0][4][1], 1.0) and is_equal_approx(laid[0][4][2], 1.25), "with where, which way and how fast")

	line.sent.clear()
	hero.flags = CoopProtocol.HERO_DEAD
	server._on_packet(7, fire)
	hero.flags = CoopProtocol.HERO_AWAY
	server._on_packet(7, fire)
	hero.flags = 0
	var refused: int = server.stats["refused"]
	server._on_packet(7, CoopProtocol.card_move(&"burn", &"lay", [Vector3(30.0, 0.0, 0.0), 0.0, 1.0]))
	assert_true(line.shown("sword").is_empty(), "nothing for a fox that is down or off the field, or far from them")
	assert_true(server.stats["refused"] == refused + 1, "which the server counts (%d)" % (server.stats["refused"] - refused))
	server._on_packet(7, CoopProtocol.card_move(&"burn", &"lay", [Vector3.ZERO, 9.0, -3.0]))
	server._on_packet(7, CoopProtocol.card_move(&"burn", &"lay", [Vector3.ZERO, 0.0, 100.0]))
	var held := line.shown("sword")
	assert_true(held.size() == 2 and is_equal_approx(held[0][4][1], wrapf(9.0, -PI, PI)) and is_equal_approx(held[0][4][2], 0.5)
			and is_equal_approx(held[1][4][2], 2.5), "a made-up way or speed is held within bounds (%s)" % [held])
	line.sent.clear()
	_next_second(server)
	for i in 200:
		server._on_packet(7, fire)
	assert_true(line.shown("sword").size() == CoopServer.CARD_MOVES_PER_SECOND, "200 in a second: %d are shown" % line.shown("sword").size())

	hero.flags = CoopProtocol.HERO_DEAD
	server._tell_cards()
	hero.flags = 0
	assert_true(_told_in_full(server, line, 7).is_empty(), "nothing of a fox that fell lies on")
	_next_second(server)
	line.sent.clear()
	for i in 5:
		server._on_packet(7, CoopProtocol.card_move(&"burn", &"lay", [Vector3(i, 0.0, 0.0), 0.0, 1.0]))
	var numbers := line.shown("sword").map(func(what: Array) -> int: return what[6])
	assert_true(numbers.size() == 5 and numbers == range(numbers[0], numbers[0] + 5), "each is numbered (%s)" % [numbers])
	server.now += 2.0
	_join(server, 8, 1)
	var late := _told_in_full(server, line, 8)
	assert_true(late.map(func(what: Array) -> int: return what[6]) == numbers.slice(1),
			"who comes in is told of the last four that still lie, by the same numbers (%s)" % [late])
	assert_true(late.size() == 4 and late.all(func(what: Array) -> bool: return is_equal_approx(what[5], 2.0)), "with how long they have")
	var to := {}
	for i in line.sent.size():
		if line.sent[i].get("kind") == CoopProtocol.Kind.SHOW and line.sent[i]["what"][0] == "sword":
			to[line.peers[i]] = true
	assert_true(to.keys() == [8], "and only they are (%s)" % [to.keys()])
	hero.weapon = CoopProtocol.WEAPONS.find(&"sword_base")
	server._tell_cards()
	assert_true(_told_in_full(server, line, 8).size() == 4, "another sword in hand takes none of it away")
	server.now += burns
	assert_true(_told_in_full(server, line, 8).is_empty(), "when its time is over it is gone")

	hero.weapon = CoopProtocol.WEAPONS.find(&"burn")
	_next_second(server)
	server._on_packet(7, fire)
	hero.flags = CoopProtocol.HERO_AWAY
	server._tell_cards()
	hero.flags = 0
	assert_true(_told_in_full(server, line, 8).is_empty(), "nothing of one who left the field lies on")
	line.sent.clear()
	server._on_packet(7, fire)
	var before: int = line.shown("sword")[0][6]
	server._on_peer_left(7)
	server._tell_cards()
	assert_true(_told_in_full(server, line, 8).is_empty(), "nor of one who left the run")
	var newcomer := _join(server, 9, 0)
	newcomer.weapon = CoopProtocol.WEAPONS.find(&"burn")
	line.sent.clear()
	server._on_packet(9, fire)
	var next := line.shown("sword")
	assert_true(not next.is_empty() and next[0][6] > before, "somebody new in their place is numbered on, so everybody sees it (%s, %d)" % [next, before])
	for peer in [8, 9]:
		server._peers[peer]["proxy"].free()
	server.run.free()
	server.free()
	line.free()


## The list of a player as the others get it: the row of a sword only while it is in their hand.
func test_sword_lists() -> void:
	print("[TEST] what the sword in hand has gathered")
	var line := Line.new()
	var server := _sword_server(line)
	var hero: CoopHeroProxy = server._peers[7]["proxy"]
	var card := [&"kill_streak", 2, [1]]
	hero.weapon = CoopProtocol.WEAPONS.find(&"sword_base")
	server._on_packet(7, CoopProtocol.cards([card, [&"chain_lightning", 1, [32767, -5, 1]]]))
	server._tell_cards()
	var lists := line.shown("cards")
	assert_true(lists.size() == 1 and lists[0][2] == [card], "the row of a sword not in hand is not passed on (%s)" % [lists])
	hero.weapon = CoopProtocol.WEAPONS.find(&"thunder_greatsword")
	line.sent.clear()
	server._tell_cards()
	lists = line.shown("cards")
	assert_true(lists.size() == 1 and lists[0][2] == [card, [&"chain_lightning", 1, [CoopHeroProxy.CARD_STATE_MAX, 0, 1]]],
			"it is once the pose says they hold it, under either of its two shapes and within bounds (%s)" % [lists])
	line.sent.clear()
	server._tell_cards()
	assert_true(line.sent.is_empty(), "and only once")
	hero.free()
	server.run.free()
	server.free()
	line.free()


## Keeps what a player's run would have asked of the server.
class Spy extends Node:
	var told: Array = []

	func tell_card(card: StringName, move: StringName, args: Array) -> void:
		told.append([card, move, args])


## What this player's own sword says of itself.
func test_sword_owner() -> void:
	print("[TEST] what a player's own sword says")
	var commander := COMMANDER.instantiate() as CharacterBody3D
	add_child(commander)
	await get_tree().physics_frame
	var guest := CoopGuestRun.new()
	var mine := Line.new()
	guest._slot = 0
	guest._client = mine
	guest.commander = commander
	commander.call(&"_apply_weapon", &"burn")
	guest._tell_cards(0.1)
	assert_true(mine.sent.is_empty(), "a sword with nothing to gather says nothing")
	commander.call(&"_apply_weapon", &"chain_lightning")
	guest._tell_cards(0.3)
	assert_true(mine.sent.size() == 1 and mine.sent[0]["rows"] == [[&"chain_lightning", 1, [0, 0, 0]]],
			"the lightning sword says how far it has charged (%s)" % [mine.sent])
	guest.show(["cards", 0, []])
	guest._tell_cards(0.3)
	assert_true(mine.sent.size() == 2, "a server that left it out is told again")
	guest.show(["cards", 0, mine.sent[1]["rows"]])
	guest._tell_cards(0.3)
	assert_true(mine.sent.size() == 2, "and once it has it, no more")
	var heard: Array = []
	guest.ally_sword.connect(func(slot: int, sword: StringName, move: StringName, args: Array, age: float, number: int) -> void:
		heard.append([slot, sword, move, args, age, number]))
	guest.show(["sword", 1, &"burn", &"lay", [Vector3.ZERO, 0.0, 1.0], 2.0, 5])
	guest.show(["sword", 0, &"burn", &"lay", [Vector3.ZERO, 0.0, 1.0], 0.0, 6])
	assert_true(heard == [[1, &"burn", &"lay", [Vector3.ZERO, 0.0, 1.0], 2.0, 5]], "another's is passed on, one's own is not (%s)" % [heard])

	var spy := Spy.new()
	add_child(spy)
	CoopMode.role = CoopMode.Role.CLIENT
	CoopMode.link = spy
	commander.set(&"_attack_strike_dir", Vector3.RIGHT)
	commander.call(&"_apply_weapon", &"burn")
	commander.call(&"_slam_ground", 10.0)
	commander.call(&"_apply_weapon", &"swift")
	commander.call(&"_slam_ground", 10.0)
	CoopMode.role = CoopMode.Role.NONE
	CoopMode.link = null
	assert_true(spy.told.size() == 2 and spy.told[0][0] == &"burn" and spy.told[0][1] == &"lay" and spy.told[1][0] == &"swift" and spy.told[1][1] == &"call_up",
			"the fire and the whirlwinds are told as they are laid (%s)" % [spy.told])
	if spy.told.size() == 2:
		assert_true(is_equal_approx(spy.told[0][2][1], PI * 0.5) and (spy.told[0][2][0] as Vector3).distance_to(commander.global_position) < 6.0
				and spy.told[0][2][2] > 0.0, "the fire with where, which way and how fast (%s)" % [spy.told[0][2]])
		assert_true((spy.told[1][2][0] as Vector3).is_equal_approx(commander.global_position) and is_equal_approx(spy.told[1][2][1], PI * 0.5),
				"the whirlwinds with where and which way (%s)" % [spy.told[1][2]])
	spy.free()
	commander.free()
	guest.free()
	mine.free()


func _check_card_counts_fit() -> void:
	var fill := {
		&"aftershock": func(card: PassiveEffect) -> void: card.charge = int(card.value(&"hits")),
		&"elemental_resonance": func(card: PassiveEffect) -> void:
			card.hits = int(card.value(&"charge_hits"))
			card.magic_ready = true
			card.left = 1.0
			card._rest = 1.0,
		&"fourth_edge": func(card: PassiveEffect) -> void:
			card.count = int(card.value(&"swings"))
			card.primed = true,
		&"frost_edge": func(card: PassiveEffect) -> void: card.shards = int(card.value(&"shards")),
		&"kill_streak": func(card: PassiveEffect) -> void: card.roused = 1.0,
		&"soul_harvest": func(card: PassiveEffect) -> void: card.souls = int(card.value(&"souls")),
		&"spell_echo": func(card: PassiveEffect) -> void:
			for i in card.blades.size():
				card.blades[i] = i < int(card.value(&"bolts")),
	}
	for card_id: StringName in CoopCards.CARDS:
		var slots := int(CoopCards.CARDS[card_id]["state"])
		if slots == 0:
			continue
		var data := load("res://data/skills/%s.tres" % card_id) as SkillData
		var card := data.passive_effect.new() as PassiveEffect
		card.data = data
		card.level = CoopHeroProxy.CARD_LEVEL_MAX
		var counts: Array = []
		if fill.has(card_id):
			fill[card_id].call(card)
			counts = card.pack_state()
		assert_true(counts.size() == slots and counts.all(func(count: int) -> bool: return count > 0 and count <= CoopHeroProxy.CARD_STATE_MAX),
				"%s at its fullest is within the bound (%s)" % [card_id, counts])
		card.free()


## A player's machine follows the waves of the server: the reward of each boss is settled there anew.
func test_every_boss_pays() -> void:
	print("[TEST] every boss pays")
	var waves := WaveManager.new()
	var state := waves.get_followed()
	state["started"] = 5
	waves.follow(state)
	waves._boss_defeated_this_wave = true
	waves.follow(state)
	assert_true(waves._boss_defeated_this_wave, "one boss pays once")
	state["started"] = 10
	waves.follow(state)
	assert_true(not waves._boss_defeated_this_wave, "the next boss pays again")
	waves.free()


## The board at the end is the game's own, without what only an account has.
func test_results() -> void:
	var before := [GameState.last_run_end_type, GameState.last_run_summary]
	GameState.last_run_end_type = &"FORTRESS_DESTROYED"
	for is_coop: bool in [true, false]:
		GameState.last_run_summary = {"coop": is_coop, "run_result": &"DEFEAT", "wave_index": 7, "waves_cleared": 6, "run_kills": 41, "commander_level": 5,
			"run_elapsed": 300.0, "prestige_gain": 12, "prestige_pending": 40, "chests": {"ash": 2}}
		var board: Control = (load("res://ui/screens/run_end.tscn") as PackedScene).instantiate()
		add_child(board)
		await get_tree().process_frame
		var strip := board.get_node("%PrestigeStrip") as Control
		var shop := board.get_node("%MetaShop") as Control
		assert_true((board.get_node("%StatsBar") as Control).is_visible_in_tree() and strip.visible != is_coop and shop.visible != is_coop,
				"the results of a %s run show its numbers, %s the account's" % ["co-op" if is_coop else "normal", "without" if is_coop else "with"])
		assert_true((board.get_node("%MainMenu") as Button).text == tr(&"coop.to_menu" if is_coop else &"run_end.main_menu"),
				"and the way back names the %s" % ["menu" if is_coop else "map"])
		board.queue_free()
		await get_tree().process_frame
	GameState.last_run_end_type = before[0]
	GameState.last_run_summary = before[1]


## Somebody who comes into a run that goes on is not heard of while the map loads, however long that takes.
func test_late_comer() -> void:
	for load_time: float in [30.0, 100.0]:
		var server := CoopServer.new()
		server.run = CoopHostRun.new()
		server._has_begun = true
		server._on_peer_joined(7)
		var hero := CoopHeroProxy.new()
		add_child(hero)
		server._peers[7]["proxy"] = hero
		for i in int(load_time):
			server._on_packet(7, CoopProtocol.ask(CoopProtocol.Ask.LOADED, i / load_time, "", ""))
			_next_second(server)
		server._on_packet(7, CoopProtocol.ask(CoopProtocol.Ask.LOADED, 1.0, "", ""))
		server._watch_peer(7, 0.1)
		assert_true(server._peers.has(7), "a player who loads for %d s still comes in" % load_time)
		server._watch_peer(7, CoopServer.GIVE_UP_AFTER)
		assert_true(not server._peers.has(7), "but not one who then falls silent")
		server.run.free()
		server.free()


func test_places() -> void:
	var places := range(CoopServer.PLAYERS_MAX).map(CoopGuestRun.place_beside)
	assert_true(range(5).all(func(i: int) -> bool: return places.count(places[i]) == 1), "nobody comes in on top of another (%s)" % [places])
	assert_true(CoopAlly.FUR.size() == CoopServer.PLAYERS_MAX and CoopPlayerCard.FUR.size() == CoopServer.PLAYERS_MAX, "every place has its colour")
