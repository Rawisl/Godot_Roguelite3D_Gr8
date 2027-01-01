extends Node
## Automated test runner for what a co-op run changes in the systems of a normal run (CoopMode):
## - time neither stops nor speeds up, and does again afterwards
## - nothing of the run reaches the account
## - the config both sides build is the same, and pays a unit of the bigger waves in full
## - a blow the server saw land is refused outside its warning, and only then
## - nothing is sold while the line is broken
## - leaving while the map loads does not hold the game
## - the lobby lists rooms and goes into them, by mouse, also when its scene is opened on its own
## - a run for two keeps its rules when one leaves
## - the arrow to a player off screen points their way, also when they are behind the camera

var passes: int = 0
var fails: int = 0


func _ready() -> void:
	test_time()
	test_account()
	test_rules()
	test_warnings()
	test_blows_without_warning()
	test_grips_after_blows()
	test_broken_line()
	await test_loader_stops()
	await test_lobby()
	await test_ally_arrow()
	await test_focus_in_a_run()
	test_kept_rules()
	test_late_wave_button()
	await test_menu_frees_cursor()
	await test_menu_by_mouse()
	await test_wheel_by_mouse()
	test_screens_over_a_run()
	print("TEST SUMMARY: %d PASSED, %d FAILED" % [passes, fails])
	get_tree().quit(0 if fails == 0 else 1)


func assert_true(cond: bool, test_name: String) -> void:
	if cond:
		passes += 1
		print("  [PASS] %s" % test_name)
	else:
		fails += 1
		printerr("  [FAIL] %s" % test_name)


func test_time() -> void:
	CoopMode.start(CoopMode.Role.SERVER)
	TimeManager.request_pause(TimeManager.REASON_USER)
	assert_true(not TimeManager.is_paused and not get_tree().paused, "a menu does not stop a co-op run")
	assert_true(not TimeManager.set_time_scale(3) and TimeManager.get_time_scale() == 1, "it does not run faster")
	TimeManager.hit_stop(0.1)
	assert_true(not TimeManager.is_hit_stopped() and Engine.time_scale == 1.0, "a heavy hit does not hold it")
	TimeManager.begin_boss_intro()
	assert_true(get_tree().paused, "the fight stands still under a boss intro, for everybody")
	var ended := [false]
	var on_end := func() -> void: ended[0] = true
	TimeManager.boss_intro_finished.connect(on_end, CONNECT_ONE_SHOT)
	TimeManager.tick_boss_intro(GameConfig.boss_intro_duration + 0.1)
	assert_true(ended[0], "which still ends after its time")
	CoopMode.stop()
	TimeManager.request_pause(TimeManager.REASON_USER)
	assert_true(get_tree().paused, "after it a menu stops the game again")
	TimeManager.release_pause(TimeManager.REASON_USER)


func test_account() -> void:
	var repository := MemoryRepository.new()
	SaveManager.set_repository(repository)
	var before := SaveManager.data.duplicate(true)
	repository.writes = 0
	CoopMode.start(CoopMode.Role.CLIENT)
	SaveManager.record_run_start(1, 1.0, GameModeData.COOP)
	SaveManager.record_run_progress(3, 50, 1, 1.0, GameModeData.COOP)
	SaveManager.mark_campaign_done()
	SaveManager.mark_guide_page_seen("coop_test_page", true)
	BookDiscovery.record("encyclopedia.quan_dich", "enemy.archer")
	SaveManager.save_now()
	assert_true(repository.writes == 0, "nothing is written during a co-op run")
	CoopMode.stop()
	assert_true(SaveManager.data.hash() == before.hash(), "and after it the account is what it was")
	SaveManager.save_now()
	assert_true(repository.writes == 1, "then saves work again")

	# The cloud answers in the middle of a run.
	var cloud := SaveManager.data.duplicate(true)
	cloud["profile"]["prestige_balance"] = 777
	CoopMode.start(CoopMode.Role.CLIENT)
	SaveManager.record_run_start(1, 1.0, GameModeData.COOP)
	var played := SaveManager.data.hash()
	var told := [0]
	var note := func() -> void: told[0] += 1
	SaveManager.save_loaded.connect(note)
	assert_true(SaveManager.has_sync_changes(cloud) and SaveManager.apply_synced(cloud, 20) == OK, "the account of the cloud is taken in the middle of a run")
	assert_true(SaveManager.data.hash() == played and told[0] == 0, "which goes on as it was")
	assert_true(repository.stored["revision"] == 20 and int(repository.stored["data"]["profile"]["prestige_balance"]) == 777
			and not bool(repository.stored["data"]["run_flag"]["run_in_progress"]), "it is written at once, without the run")
	assert_true(not SaveManager.has_sync_changes(cloud), "and what is sent to the cloud is the account's")
	CoopMode.stop()
	SaveManager.save_loaded.disconnect(note)
	assert_true(int(SaveManager.get_section(SaveManager.PROFILE)["prestige_balance"]) == 777 and SaveManager.get_revision() == 20 and told[0] == 1,
			"after the run the account is the cloud's, and the menu hears of it")


func test_rules() -> void:
	var one := RunLoader.build_coop_config(77)
	var other := RunLoader.build_coop_config(77)
	assert_true(one.run_seed == 77 and one.starting_gold == other.starting_gold and one.fortress_max_hp == other.fortress_max_hp
			and one.mode.id == GameModeData.CAMPAIGN, "all sides build the same run from the seed")
	for map in CoopMaps.ALL:
		var rules := GameModeData.load_mode(map)
		var config := RunLoader.build_coop_config(77, map)
		assert_true(config.mode.id == map and config.mode != rules,
				"%s is played by its own rules, in a copy" % map)
		var before := [config.mode.enemy_hp_mult, config.mode.enemy_count_mult, config.mode.damage_to_commander_mult, config.mode.boss_hp_mult]
		var scaling := CoopScaling.load_default()
		scaling.apply(config.mode, rules, 1)
		assert_true(before == [config.mode.enemy_hp_mult, config.mode.enemy_count_mult, config.mode.damage_to_commander_mult, config.mode.boss_hp_mult]
				and is_equal_approx(config.mode.get_fall_cost(), rules.get_fall_cost()), "somebody alone plays %s as it is" % map)
		scaling.apply(config.mode, rules, 5)
		assert_true(is_equal_approx(config.mode.enemy_hp_mult / rules.enemy_hp_mult, config.mode.boss_hp_mult / rules.boss_hp_mult), "%s: units and bosses grow alike" % map)
		var last := before
		for players in range(2, CoopServer.PLAYERS_MAX + 1):
			scaling.apply(config.mode, rules, players)
			var now := [config.mode.enemy_hp_mult, config.mode.enemy_count_mult, config.mode.damage_to_commander_mult, config.mode.boss_hp_mult]
			assert_true(range(4).all(func(i: int) -> bool: return now[i] > last[i]), "%s is harder for %d (%s)" % [map, players, now])
			last = now


func test_warnings() -> void:
	var run := CoopGuestRun.new()
	run.commander = CharacterBody3D.new()
	add_child(run.commander)
	run._lay(&"slam", Vector3.ZERO, Vector3.ZERO, 3.0, 360.0, 0.0, 0.0, 0.1)
	run.commander.global_position = Vector3(5.0, 0.0, 0.0)
	run._physics_process(0.01)
	assert_true(not run.is_out_of_it(), "a full warning this commander never stood in says nothing about the blow")
	run.commander.global_position = Vector3(2.0, 0.0, 0.0)
	run._physics_process(0.01)
	run.commander.global_position = Vector3(5.0, 0.0, 0.0)
	assert_true(run.is_out_of_it(), "out of a warning that is full in time, the blow is refused")
	run.commander.global_position = Vector3(2.0, 0.0, 0.0)
	assert_true(not run.is_out_of_it(), "inside it is not")
	run._zones[0]["left"] = 1.0
	run.commander.global_position = Vector3(5.0, 0.0, 0.0)
	assert_true(not run.is_out_of_it(), "a warning that still fills says nothing about this blow")
	run._zones.clear()
	run._lay(&"line", Vector3.ZERO, Vector3.FORWARD, 6.0, 0.0, 2.0, 0.0, 0.0)
	run.commander.global_position = Vector3(0.0, 0.0, -4.0)
	run._physics_process(0.01)
	assert_true(not run.is_out_of_it(), "a strip covers what lies along it")
	run.commander.global_position = Vector3(2.0, 0.0, -4.0)
	assert_true(run.is_out_of_it(), "and not what lies beside it")
	run._zones.clear()
	run._lay(&"band", Vector3.ZERO, Vector3.ZERO, 6.0, 360.0, 0.0, 3.0, 0.0)
	run.commander.global_position = Vector3(1.0, 0.0, 0.0)
	assert_true(run.is_out_of_it(), "the middle of a band is safe")
	run.commander.free()
	run.free()


## What a blow of the server does here while a warning elsewhere on the map is full.
func test_blows_without_warning() -> void:
	var run := CoopGuestRun.new()
	run.stats = {"blows": 0, "blows_outside": 0}
	var body := HitCounter.new()
	run.commander = body
	add_child(body)
	run._physics_process(0.01)
	run._lay(&"slam", Vector3(60.0, 0.0, 0.0), Vector3.ZERO, 3.0, 360.0, 0.0, 0.0, 0.1)
	var blow := {"flags": 0, "damage": 9, "damage_type": Enums.DamageType.PHYSICAL, "knockback": 0.0, "yaw": 0.0, "hp_share": 0.0}
	run.take_hurt(blow, null)
	assert_true(body.hits == 1, "a blow with no warning hurts, whatever is full far away")
	run._lay(&"slam", Vector3.ZERO, Vector3.ZERO, 3.0, 360.0, 0.0, 0.0, 0.1)
	run._physics_process(0.01)
	body.global_position = Vector3(5.0, 0.0, 0.0)
	run.take_hurt(blow, null)
	assert_true(body.hits == 1, "one whose warning was left in time does not")
	blow["flags"] = CoopProtocol.HIT_DOT
	run.take_hurt(blow, null)
	assert_true(body.hits == 2, "poison burns on all the same")
	for i in 70:
		run._physics_process(0.01)
	assert_true(run._places.size() <= 61, "only the last moments are remembered (%d)" % run._places.size())
	body.free()
	run.free()


## What a demon's blow does besides hurting only comes to a player it has hurt here.
func test_grips_after_blows() -> void:
	var run := CoopGuestRun.new()
	run.stats = {"blows": 0, "blows_outside": 0}
	var body := Bleeder.new()
	run.commander = body
	add_child(body)
	body.add_child(body.health)
	body.health.max_hp = 100
	body.health.hp = 100
	var demon := (load("res://entities/enemy/demon/portal_warden.tscn") as PackedScene).instantiate() as Enemy
	var blow := {"at": 3.0, "flags": 0, "damage": 9, "damage_type": Enums.DamageType.PHYSICAL, "knockback": 0.0, "yaw": 0.0, "hp_share": 0.0}
	var pull := {"at": 3.0, "what": CoopProtocol.Grip.PULL, "seconds": 0.5, "toward": Vector3.ZERO, "speed": 4.0, "stop": 0.0}
	run.take_hurt(blow, demon)
	run.take_control(pull)
	assert_true(body.pulls == 1, "a demon's blow that drew blood pulls")
	body.is_safe = true
	run.take_hurt(blow, demon)
	run.take_control(pull)
	assert_true(body.pulls == 1, "one that was dodged here does not")
	pull["at"] = 3.1
	run.take_control(pull)
	assert_true(body.pulls == 2, "a pull with no blow before it does")
	demon.free()
	body.free()
	run.free()


class Bleeder extends CharacterBody3D:
	var health := HealthComponent.new()
	var is_safe := false
	var pulls := 0

	func take_damage(info: DamageInfo) -> void:
		if not is_safe:
			health.hp -= info.amount

	func apply_pull(_toward: Vector3, _speed: float, _seconds: float) -> void:
		pulls += 1


class HitCounter extends CharacterBody3D:
	var hits := 0

	func take_damage(_info: Variant) -> void:
		hits += 1


## Whether the server hears a wish, as CoopClient tells.
class Line extends Node:
	var is_open := true
	var asked: Array = []

	func is_heard() -> bool:
		return is_open

	func may_draw(_card: StringName) -> bool:
		return true

	func ask(what: int, _number: float, _text: StringName, _other: StringName) -> void:
		asked.append(what)


## Nothing is sold while the line is broken: the server would never hear of it.
func test_broken_line() -> void:
	var line := Line.new()
	add_child(line)
	CoopMode.start(CoopMode.Role.CLIENT, line)
	var gold := GoldManager.new()
	add_child(gold)
	gold.add(1000, false)
	var had := gold.gold
	var service := RewardService.new()
	add_child(service)
	var card := {"id": TowerCards.WOUND, "price": 100, "data": load("res://data/skills/%s.tres" % TowerCards.WOUND), "next_level": 1}
	service._offer.assign([card])
	line.asked.clear()
	line.is_open = false
	assert_true(not service.pick(TowerCards.WOUND) and gold.gold == had and line.asked.is_empty(), "a tower card is not sold while the line is broken")
	var repair := EmergencyRepair.new()
	add_child(repair)
	assert_true(repair.get_denial_reasons() == [EmergencyRepair.REASON_NO_LINE], "nor is the Fortress repaired")
	line.is_open = true
	assert_true(repair.get_denial_reasons() != [EmergencyRepair.REASON_NO_LINE], "with the line back it asks for the usual again")
	assert_true(service.pick(TowerCards.WOUND) and gold.gold == had - 100, "and the card is sold")
	CoopMode.stop()
	for node: Node in [repair, service, gold, line]:
		node.free()


## A player goes while the map is loading: the game must go on, whichever part is on its way.
func test_loader_stops() -> void:
	var big := "res://levels/arena_blockout/arena_blockout.tscn"
	for way: String in ["stopped", "freed"]:
		var loader := CoopLoader.new()
		add_child(loader)
		loader._parts.assign([big, "res://main.tscn"])
		while loader._batch == null:
			await get_tree().process_frame
		if way == "stopped":
			await loader.stop()
			assert_true(loader._batch == null and loader.share() < 1.0, "a loader that is stopped ends with the part on its way")
			loader.queue_free()
			await _frames(2)
			continue
		loader.queue_free()
		await _frames(2)
		var rests := func() -> Array: return get_tree().root.get_children().filter(func(node: Node) -> bool: return node is CoopLoader.Rest)
		var frames := 0
		while not rests.call().is_empty() and frames < 3000:
			frames += 1
			await get_tree().process_frame
		assert_true(rests.call().is_empty(), "one that goes with its page leaves nothing behind")


class MemoryRepository extends SaveRepository:
	var writes := 0
	var stored := {}

	func save_data(envelope: Dictionary) -> Error:
		writes += 1
		stored = envelope.duplicate(true)
		return OK

	func load_data() -> Dictionary:
		return stored


## The rooms of a service that is not there.
class FakeRooms extends CoopRooms:
	var asked: Array = []
	var rows: Array = []
	var version := CoopProtocol.VERSION
	var answer := {"ok": false, "error": &"FULL", "data": {}}

	func list() -> Dictionary:
		return {"ok": true, "error": &"", "data": {"version": version, "accounts": false, "free": 1, "rooms": rows}}

	func open(is_public: bool, player_name := "", map: StringName = &"") -> Dictionary:
		asked = ["open", is_public, player_name, map]
		return answer

	var is_open := false
	var given_up := ""

	func resume(_ticket: String) -> Dictionary:
		return {"ok": true, "error": &"", "data": {"open": is_open}}

	func give_up(ticket: String) -> Dictionary:
		given_up = ticket
		return {"ok": true, "error": &"", "data": {}}

	func join(room_id: String, player_name := "") -> Dictionary:
		asked = ["join", room_id, player_name]
		return answer

	func join_by_code(code: String, player_name := "") -> Dictionary:
		asked = ["code", code, player_name]
		return answer


## The way into a room, by mouse, as it is when its scene was opened by itself.
func test_lobby() -> void:
	var game := (load("res://levels/coop/coop_game.tscn") as PackedScene).instantiate() as CoopClient
	var fake := FakeRooms.new()
	fake.rows = [{"id": "a", "name": "An", "players": 1, "places": 2, "wave": 1, "started": false},
		{"id": "b", "name": "Binh", "players": 2, "places": 2, "wave": 7, "started": true}]
	game.rooms.free()
	game.rooms = fake
	var before := GameState.current
	GameState.current = GameState.AppState.RUN
	add_child(game)
	await _frames(6)
	var lobby := game.get_node("CoopHud").get_node("%Lobby") as CoopLobby
	var rows := lobby.get_node("%Rows").get_children()
	assert_true(GameState.current == GameState.AppState.MAIN_MENU, "looking for a room is a page of the menu, not a run")
	assert_true(rows.size() == 2 and rows[0].can_enter() and not rows[1].can_enter(), "every public room is listed, and a full one cannot be entered")
	var name_field := lobby.get_node("%PlayerName") as LineEdit
	await _click(name_field)
	assert_true(name_field.has_focus() and name_field.is_editing(), "a field can be typed into after a click")
	name_field.text = "Chi"
	name_field.text_changed.emit("Chi")
	await _click(rows[0].get_node("%Enter"))
	assert_true(fake.asked == ["join", "a", "Chi"], "a click goes for that room")
	assert_true((lobby.get_node("%Message") as Label).text == tr("coop.full") and lobby.can_play(), "who comes too late reads that it is full, and can try another")
	var page := game.get_node("CoopHud").get_node("%WaitingRoom") as CoopWaitingRoom
	await _click(lobby.get_node("%Create"))
	assert_true(page.is_visible_in_tree() and page.is_setting_up() and not lobby.is_visible_in_tree(), "a room of one's own is set up on its page")
	var picks := page.get_node("%MapPick") as OptionButton
	assert_true(picks.item_count == CoopMaps.ALL.size(), "every map of the campaign can be picked")
	picks.select(1)
	picks.item_selected.emit(1)
	assert_true((page.get_node("%MapPicture") as TextureRect).texture == CoopMaps.picture_of(GameModeData.CAVE), "its picture stands beside")
	await _click(page.get_node("%Private"))
	await _click(page.get_node("%Begin"))
	assert_true(fake.asked == ["open", false, "Chi", GameModeData.CAVE], "a private room is opened as one, on that map (%s)" % [fake.asked])
	assert_true((page.get_node("%SetupMessage") as Label).text == tr("coop.full") and not (page.get_node("%Begin") as Button).disabled,
			"what went wrong is told there, and it can be tried again")
	await _click(page.get_node("%Public"))
	await _click(page.get_node("%Begin"))
	assert_true(fake.asked == ["open", true, "Chi", GameModeData.CAVE], "and a public one as one")
	page.show_room({0: "An", 3: "Chi"}, 3, 0, {"code": "KX7M4P"}, GameModeData.CAVE)
	assert_true((page.get_node("%Party") as Control).visible and not (page.get_node("%Setup") as Control).visible
			and (page.get_node("%MapPicture") as TextureRect).texture == CoopMaps.picture_of(GameModeData.CAVE), "once it is open the party stands in that place")
	var begin := page.get_node("%Begin") as Button
	page.show_room({0: "An", 3: "Chi"}, 0, 0, {"code": "KX7M4P"}, GameModeData.CAVE)
	page.show_loads({0: 1.0, 3: 0.4}, 1.0, false)
	assert_true(begin.disabled and page._cards[3]._load._text.text == "40%" and page._cards[0]._load._text.text == tr("coop.loaded")
			and (page.get_node("%Hint") as Label).text == tr("coop.wait_loads"), "each shows how much of the map is loaded, and the start waits for all")
	assert_true(page._cards[0]._key.visible and not page._cards[1]._key.visible and not page._cards[3]._key.visible, "the key stands at the owner of the room alone")
	assert_true(page._cards[0].visible and not page._cards[1].visible, "nothing hangs over a free place")
	page.show_loads({0: 1.0, 3: 0.4}, 1.0, false, {0: 38, 3: 164})
	assert_true(page._cards[0]._ping.text.contains("38") and page._cards[3]._ping.text.contains("164")
			and page._cards[0]._ping.get_theme_color(&"font_color") != page._cards[3]._ping.get_theme_color(&"font_color"), "each shows its ping, a slow one in another colour")
	assert_true(not (page.get_node("%Background") as Control).visible and not (page.get_node("%ServerRow") as Control).visible,
			"the board does not stand in front of the tavern, and a server that is ready takes no room")
	page.show_loads({0: 1.0, 3: 1.0}, 1.0, true)
	assert_true(not begin.disabled, "with everybody ready it can begin")
	fake.answer = {"ok": true, "error": &"", "data": {"ticket": "t1", "code": "KX7M4P", "name": "Chi", "public": true, "map": "cave", "owner": "Chi",
		"mine": true, "open": false}}
	page.show_setup()
	await _click(begin)
	await _frames(3)
	assert_true(game.state == CoopClient.State.OPENING and page.is_visible_in_tree() and not page.is_setting_up()
			and (page.get_node("%RoomCode") as Label).text == "KX7M4P", "a new room is there at once, with its code, while its server starts")
	assert_true(begin.visible and begin.disabled and page._server_bar._text.text == tr("coop.server_starts"), "and says so")
	assert_true(page.tavern != null and page.tavern.foxes.keys() == [CoopTavern.LEADER], "whoever opened it stands in the tavern already")
	assert_true(game.go_back() and fake.given_up == "t1" and game.state == CoopClient.State.IDLE, "going back gives the place up")
	assert_true(page.tavern == null and game.find_children("*", "CoopTavern", false, false).is_empty(), "and closes the tavern")
	game._set_state(CoopClient.State.IDLE)
	game.get_node("CoopHud")._set_creating(true)
	fake.answer = {"ok": false, "error": &"FULL", "data": {}}
	picks.select(0)
	picks.item_selected.emit(0)
	assert_true(game.go_back() and not page.visible and lobby.is_visible_in_tree(), "Esc goes back to the rooms first")
	await _click(lobby.get_node("%ByCode"))
	var code := lobby.get_node("%Code") as LineEdit
	assert_true(code.is_editing(), "the code can be typed at once")
	code.text = " kx7-m4p "
	code.text_changed.emit(code.text)
	fake.answer = {"ok": false, "error": &"CODE", "data": {}}
	await _click(lobby.get_node("%CodeGo"))
	assert_true(fake.asked == ["code", "KX7M4P", "Chi"] and (lobby.get_node("%CodeError") as Label).text == tr("coop.wrong_code"),
			"a code counts however it is typed, and a wrong one is told so")
	lobby.close_box()
	fake.rows = [fake.rows[1], {"id": "c", "name": "Dung", "players": 1, "places": 2, "wave": 1, "started": false}]
	lobby._look()
	await _frames(3)
	var names := lobby.get_node("%Rows").get_children().map(func(row: CoopRoomRow) -> StringName: return row.room_id)
	assert_true(names == [&"b", &"c"], "a closed room leaves the list and a new one comes last (%s)" % [names])
	fake.version += 1
	lobby._look()
	await _frames(3)
	assert_true(not lobby.can_play() and not lobby.get_node("%Rows").get_child(1).can_enter(), "with another version nothing can be entered")
	await game.loader.stop()
	game.queue_free()
	GameState.current = before


## The arrow to who is off screen points their way, also when they are behind a camera that looks through perspective.
func test_ally_arrow() -> void:
	var game := (load("res://levels/coop/coop_game.tscn") as PackedScene).instantiate() as CoopClient
	game.rooms.free()
	game.rooms = FakeRooms.new()
	var before := GameState.current
	GameState.current = GameState.AppState.RUN
	add_child(game)
	await _frames(6)
	var hud := game.get_node("CoopHud") as CoopHud
	var ally := CoopAlly.new()
	add_child(ally)
	ally.setup(1, "Ban")
	var camera := Camera3D.new()
	camera.position = Vector3(0.0, 3.0, 0.0)
	add_child(camera)
	camera.make_current()

	var way := _arrow_to(hud, ally, Vector3(20.0, 0.0, 8.0))
	assert_true(way.x > 0.0, "one behind and to the right has the arrow on the right (%s)" % way)
	way = _arrow_to(hud, ally, Vector3(-20.0, 0.0, 8.0))
	assert_true(way.x < 0.0, "one behind and to the left has it on the left (%s)" % way)
	way = _arrow_to(hud, ally, Vector3(0.0, 0.0, 8.0))
	assert_true(way.y > 0.0, "one right behind has it at the bottom (%s)" % way)
	way = _arrow_to(hud, ally, Vector3.ZERO)
	assert_true(way != Vector2.ZERO, "one level with the camera has an arrow (%s)" % way)
	# Looking up, what is behind stands above the camera's own level.
	camera.rotation_degrees.x = 30.0
	way = _arrow_to(hud, ally, Vector3(0.0, 0.0, 8.0))
	assert_true(way.y > 0.0, "with the camera tilted up, one right behind still has it at the bottom (%s)" % way)
	camera.rotation_degrees.x = 0.0
	way = _arrow_to(hud, ally, Vector3(0.0, 0.0, -10.0))
	assert_true(way == Vector2.ZERO, "one in sight has none (%s)" % way)
	way = _arrow_to(hud, ally, Vector3(30.0, 0.0, -10.0))
	assert_true(way.x > 0.0, "one past the right edge has it on the right (%s)" % way)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 10.0
	way = _arrow_to(hud, ally, Vector3(30.0, 0.0, -10.0))
	assert_true(way.x > 0.0, "also for a camera without perspective (%s)" % way)

	camera.queue_free()
	ally.queue_free()
	await game.loader.stop()
	game.queue_free()
	GameState.current = before


## Where the HUD puts the arrow to the ally standing there, from the middle of the screen; zero when it shows none.
func _arrow_to(hud: CoopHud, ally: CoopAlly, at: Vector3) -> Vector2:
	for shown: Label in hud._arrows.values():
		shown.hide()
	ally.global_position = at
	hud._point_at(ally, false)
	var arrow: Label = hud._arrows.get(ally.slot)
	if arrow == null or not arrow.visible:
		return Vector2.ZERO
	return arrow.position + arrow.size * 0.5 - get_viewport().get_visible_rect().size * 0.5


## Buttons of a run give the focus back, text fields keep it.
func test_focus_in_a_run() -> void:
	var before := GameState.current
	GameState.current = GameState.AppState.RUN
	var edit := LineEdit.new()
	var button := Button.new()
	add_child(edit)
	add_child(button)
	edit.edit()
	await _frames(3)
	assert_true(edit.has_focus() and edit.is_editing(), "a text field keeps the focus in a run")
	button.grab_focus()
	await _frames(3)
	assert_true(not button.has_focus(), "a button gives it back")
	edit.queue_free()
	button.queue_free()
	GameState.current = before


## A run for three stays one, whoever leaves.
func test_kept_rules() -> void:
	var run := CoopHostRun.new()
	run._started = true
	run._players = 3
	run.set_players(1)
	assert_true(run._players == 3, "the rules for three stay when two leave a run")
	run.free()


## Over the shoulder the mouse belongs to the camera, but not while the menu is open, though the run goes on.
func test_menu_frees_cursor() -> void:
	var rig: Node3D = load("res://systems/camera/camera_rig.gd").new()
	rig._chase_on = true
	add_child(rig)
	rig.set_process(false)
	CoopMode.start(CoopMode.Role.CLIENT)
	assert_true(rig._wants_captured_cursor(), "over the shoulder the camera holds the mouse")
	GameState.open_pause()
	assert_true(not get_tree().paused and not rig._wants_captured_cursor(), "the open menu frees it, though the run goes on")
	GameState.resume()
	assert_true(rig._wants_captured_cursor(), "and closing the menu gives it back")
	CoopMode.stop()
	rig.queue_free()
	await _frames(2)


## The menu of a run that goes on, by mouse: every plank can be pressed.
func test_menu_by_mouse() -> void:
	var before := GameState.current
	GameState.current = GameState.AppState.RUN
	CoopMode.start(CoopMode.Role.CLIENT)
	for plank: String in ["%Resume", "%Settings", "%Encyclopedia"]:
		GameState.open_pause()
		var menu := GameState._pause_menu
		# The board drops in first.
		await get_tree().create_timer(2.6).timeout
		var pressed := [false]
		var button := menu.get_node(plank) as Button
		button.pressed.connect(func() -> void: pressed[0] = true)
		await _click(button)
		assert_true(pressed[0], "a click on %s counts" % plank.trim_prefix("%"))
		GameState.resume()
		for child in GameState._pause_layer.get_children():
			child.queue_free()
		await _frames(2)
	CoopMode.stop()
	GameState.current = before


## The server says a wave can be called when its run opens, before anybody is in the room.
func test_late_wave_button() -> void:
	var button: StartWaveButton = load("res://ui/hud/parts/start_wave_button.tscn").instantiate()
	add_child(button)
	CoopMode.start(CoopMode.Role.CLIENT)
	var waves := WaveManager.new()
	var state := waves.get_followed()
	state["can_call"] = true
	assert_true(not button.visible, "no wave button before the server has been heard")
	waves.follow(state)
	assert_true(button.visible, "somebody who comes in later gets the wave button")
	state["can_call"] = false
	waves.follow(state)
	assert_true(not button.visible, "and it goes when no wave can be called")
	CoopMode.stop()
	waves.free()
	button.queue_free()


## The wheel of a fallen boss in a run that goes on, by mouse: its button counts, and so does the skill to give up.
func test_wheel_by_mouse() -> void:
	var before := GameState.current
	GameState.current = GameState.AppState.RUN
	CoopMode.start(CoopMode.Role.CLIENT)
	var rig: Node3D = load("res://systems/camera/camera_rig.gd").new()
	rig._chase_on = true
	add_child(rig)
	rig.set_process(false)
	var wheel: CanvasLayer = load("res://ui/hud/parts/boss_wheel.tscn").instantiate()
	add_child(wheel)
	var slots: Array[int] = []
	var note := func(slot: int) -> void: slots.append(slot)
	EventBus.boss_wheel_closed.connect(note)
	var cards: Array[StringName] = [&"nine_tails:S", &"arcane_lance:A", &"star_shower:A", &"triple_dash:A"]
	var held: Array[StringName] = [&"arcane_lance:A", &"star_shower:A", &"triple_dash:A"]
	TimeManager.request_pause(TimeManager.REASON_BOSS_WHEEL)
	EventBus.boss_wheel_opened.emit(cards, BossWheel.award({}, &"nine_tails:S").merged({"slot": -1, "has_skill": false, "held": held}))
	await _frames(2)
	assert_true(not get_tree().paused and not rig._wants_captured_cursor(), "the wheel frees the mouse, though the run goes on")
	wheel.show_at(wheel._done_from() + 0.05)
	await _frames(2)
	await _click(wheel._go_on)
	assert_true(wheel._leaving >= 0.0, "a click on its button goes on")
	await get_tree().create_timer(wheel._leave_length() + 0.2).timeout
	await get_tree().create_timer(wheel._swap._up_from() + 0.3).timeout
	assert_true(wheel._swap.is_waiting(), "the held skills come up to give one of them up")
	await _click(wheel._swap.choices()[1])
	await get_tree().create_timer(wheel._swap._turn_length() + wheel._swap.back_time + 0.3).timeout
	assert_true(slots == [1], "a click on one of them gives it up")
	TimeManager.release_pause(TimeManager.REASON_BOSS_WHEEL)
	assert_true(rig._wants_captured_cursor(), "and the camera has the mouse again")
	EventBus.boss_wheel_closed.disconnect(note)
	wheel.queue_free()
	rig.queue_free()
	CoopMode.stop()
	GameState.current = before
	await _frames(2)


## Only the screens that wait for the mouse are noted, and leaving the run forgets them.
func test_screens_over_a_run() -> void:
	CoopMode.start(CoopMode.Role.CLIENT)
	TimeManager.request_pause(TimeManager.REASON_BOSS_INTRO)
	assert_true(not TimeManager.is_screen_over_run(), "a boss coming in is no such screen")
	TimeManager.cancel_boss_intro()
	TimeManager.release_pause(TimeManager.REASON_BOSS_INTRO)
	TimeManager.request_pause(TimeManager.REASON_WEAPON_PICK)
	assert_true(TimeManager.is_screen_over_run() and not TimeManager.is_paused, "the weapon panel is one, and nothing pauses")
	TimeManager.reset()
	assert_true(not TimeManager.is_screen_over_run(), "leaving the run forgets it")
	TimeManager.request_pause(TimeManager.REASON_BOSS_WHEEL)
	assert_true(TimeManager.is_screen_over_run() and not TimeManager.is_paused, "the skill wheel after a boss is one too")
	TimeManager.release_pause(TimeManager.REASON_BOSS_WHEEL)
	assert_true(not TimeManager.is_screen_over_run(), "until it is made")
	TimeManager.request_pause(TimeManager.REASON_SKILL_DETAIL)
	assert_true(not TimeManager.is_paused, "and reading what a skill does stops nobody's fight")
	TimeManager.release_pause(TimeManager.REASON_SKILL_DETAIL)
	CoopMode.stop()


## Down and up some frames apart, as from a hand.
func _click(control: Control) -> void:
	for down: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		event.position = control.get_global_transform_with_canvas() * (control.size * 0.5)
		event.global_position = event.position
		get_viewport().push_input(event, true)
		await _frames(4)


func _frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame
