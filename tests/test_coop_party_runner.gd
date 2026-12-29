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
			server._watch_peer(7, 1.0)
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
