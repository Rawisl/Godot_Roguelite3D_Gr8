extends Node3D
## Automated test runner for the tavern in which a co-op party waits, without a server:
## - everybody who is in has a seat in the colour of their place, and the owner of the room has the one in the middle
## - a seat is cleared and taken as players come and go; the others stay as they are
## - the way out ends on a white screen for a party of any make-up, with nobody left inside
## - a key cuts it short, but not the one that started it
## - whoever waits for its end hears of it when the room goes in the middle
## - nothing it is made of is left out of an exported game
## - the page keeps the names over the heads and is gone while the party leaves
## - everybody the room service knows of stands there at once, and stays put while the server takes them in

const TAVERN := preload("res://levels/coop/tavern/coop_tavern.tscn")
const PARTIES: Array[Array] = [[0], [0, 1], [0, 2], [0, 3], [0, 4], [0, 2, 3], [0, 1, 2, 3, 4]]

var passes := 0
var fails := 0


## Answers what it is told to, instead of a room service.
class Service extends CoopRooms:
	var answer := {"ok": true, "error": &"", "data": {"open": false, "party": []}}
	var asks := 0

	func resume(_ticket: String) -> Dictionary:
		asks += 1
		return answer


func _ready() -> void:
	await test_seats()
	await test_ways_out()
	await test_skip()
	await test_gone_in_the_middle()
	await test_page()
	await test_party_before_the_server()
	test_exports()
	print("[TEST SUMMARY] %d passed, %d failed" % [passes, fails])
	get_tree().quit(0 if fails == 0 else 1)


func assert_true(condition: bool, what: String) -> void:
	if condition:
		passes += 1
	else:
		fails += 1
		printerr("[FAIL] %s" % what)


func _frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame


func _open(slots: Array, owner_slot := 0) -> CoopTavern:
	var tavern := TAVERN.instantiate() as CoopTavern
	add_child(tavern)
	var names := {}
	for slot: int in slots:
		names[slot] = "P%d" % (slot + 1)
	tavern.show_party(names, owner_slot)
	return tavern


## The seats that have a fox, in order.
func _seats(tavern: CoopTavern) -> Array:
	var seats := tavern.foxes.keys()
	seats.sort()
	return seats


func _fur(tavern: CoopTavern, seat: int) -> Material:
	return (tavern.foxes[seat].node.find_child(CoopAlly.BODY_MESH, true, false) as MeshInstance3D).material_override


func test_seats() -> void:
	print("[TEST] seats")
	assert_true(range(5).map(func(slot: int) -> int: return CoopTavern.seat_of(slot, 3)) == [3, 1, 2, 0, 4], "the owner has the middle, and who had it takes the owner's seat")
	assert_true(CoopTavern.seat_of(2, CoopServer.NO_TARGET) == 2, "without an owner everybody has the seat of their slot")
	var tavern := _open([0, 1, 4])
	assert_true(tavern.foxes.keys() == [0, 1, 4] and tavern.mug != null and tavern.stone == null, "a fox for each who is in, and only their things")
	assert_true(_fur(tavern, 1) == CoopAlly.FUR[1] and _fur(tavern, 4) == CoopAlly.FUR[4], "in the colour of that player")
	assert_true(not tavern.room.get_node("Fox").visible and not tavern.room.get_node("ShopKeeper").visible, "nobody else is about")
	var stays := tavern.foxes[4].node
	tavern.show_party({1: "P2", 2: "P3", 4: "P5"}, 1)
	await _frames(2)
	assert_true(tavern.foxes.keys() == [4, 0, 2] and tavern.foxes[4].node == stays, "who stays is left alone when others come and go")
	assert_true(_fur(tavern, 0) == CoopAlly.FUR[1] and tavern.mug == null and tavern.stone != null, "a new owner moves to the middle in the old colour")
	var sharpener := tavern.foxes[CoopTavern.SHARPENER]
	var head := sharpener.skeleton.find_bone(&"head")
	var before := sharpener.skeleton.get_bone_global_pose(head).basis
	await _frames(90)
	assert_true(before.get_rotation_quaternion().angle_to(sharpener.skeleton.get_bone_global_pose(head).basis.get_rotation_quaternion()) < 0.5,
			"what bends a fox does not add up from frame to frame")
	var over := tavern.tag_spot(1)
	assert_true(over.is_finite() and get_viewport().get_visible_rect().has_point(over) and not tavern.tag_spot(0).is_finite(), "a name hangs over who is in, on the screen")
	tavern.queue_free()
	await _frames(2)


func test_ways_out() -> void:
	print("[TEST] ways out")
	for party in PARTIES:
		var tavern := _open(party)
		var ends := [0]
		tavern.departed.connect(func() -> void: ends[0] += 1)
		tavern.depart()
		tavern.depart()
		var keeper := tavern.room.get_node("ShopKeeper") as Node3D
		var door := tavern.room.find_child("DoorHinge_L", true, false) as Node3D
		var early := false
		var is_broken := false
		while ends[0] == 0 and tavern._exit.time < 12.0:
			await get_tree().process_frame
			early = early or (keeper.visible and tavern._exit.time < 7.0)
			for seat: int in tavern.foxes:
				is_broken = is_broken or not tavern.foxes[seat].node.global_transform.is_finite()
		assert_true(ends[0] == 1 and tavern.white.color.a == 1.0, "%s: ends once, on a white screen" % [party])
		assert_true(not is_broken and tavern.foxes.values().all(func(body: TavernBody) -> bool: return not body.node.visible), "%s: nobody is left inside" % [party])
		assert_true(keeper.visible and not early and (tavern.get_node("%Shout") as Label3D).visible, "%s: the shopkeeper comes for the last one, not before" % [party])
		assert_true(absf(door.rotation.y) > 1.0, "%s: the door stands open" % [party])
		tavern.queue_free()
		await _frames(2)


func _press(key: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.physical_keycode = key
	event.pressed = true
	Input.parse_input_event(event)
	await _frames(2)


func test_skip() -> void:
	print("[TEST] skip")
	var tavern := _open([0, 1])
	var ends := [0]
	tavern.departed.connect(func() -> void: ends[0] += 1)
	await _press(KEY_SPACE)
	assert_true(not tavern.is_departing(), "a key does nothing while the party waits")
	tavern.depart()
	await _press(KEY_ENTER)
	assert_true(not tavern._skipping, "the key that started it does not end it")
	while tavern._exit.time < CoopTavern.SKIP_GRACE + 0.1:
		await get_tree().process_frame
	await _press(KEY_SPACE)
	await _press(KEY_SPACE)
	await get_tree().create_timer(tavern.skip_fade + 0.2).timeout
	assert_true(ends[0] == 1 and tavern.white.color.a == 1.0 and tavern._exit.time < 3.0, "a later one goes straight to the white screen, once")
	tavern.queue_free()
	await _frames(2)


func test_gone_in_the_middle() -> void:
	print("[TEST] gone in the middle")
	var tavern := _open([0, 2, 3])
	var ends := [0]
	tavern.departed.connect(func() -> void: ends[0] += 1)
	tavern.depart()
	await _frames(20)
	tavern.free()
	assert_true(ends[0] == 1, "nobody waits for ever when the line breaks on the way out")


func test_page() -> void:
	print("[TEST] page")
	var before := GameState.current
	var game := (load("res://levels/coop/coop_game.tscn") as PackedScene).instantiate() as CoopClient
	add_child(game)
	game.set_physics_process(false)
	var hud := game.get_node("CoopHud") as CoopHud
	var page := hud.get_node("%WaitingRoom") as CoopWaitingRoom
	game.place = {"ticket": "t", "code": "KX7M4P", "name": "An", "map": "campaign", "owner": "An"}
	game.slot = 0
	game.owner_slot = 0
	game._set_state(CoopClient.State.WAITING)
	assert_true(page.tavern != null and page.tavern.foxes.is_empty(), "the tavern is there before the names are")
	game.names = {0: "An", 2: "Nguoi choi co ten rat la dai"}
	game.state_changed.emit()
	await _frames(3)
	var cards := page._cards
	var first := cards[0].get_global_rect()
	assert_true(cards[0].visible and cards[2].visible and not cards[1].visible, "a name for each who is in")
	assert_true(absf(first.get_center().x - page.tavern.tag_spot(0).x) < 2.0 and absf(first.end.y - page.tavern.tag_spot(0).y) < 2.0, "it hangs over that head")
	assert_true(get_viewport().get_visible_rect().encloses(cards[2].get_global_rect()) and cards[2].size.x < 460.0, "a long name is cut")
	var is_back := [false]
	(func() -> void:
		await hud.play_departure()
		is_back[0] = true).call()
	await get_tree().create_timer(page.leave_fade + 0.2).timeout
	assert_true(page.modulate.a == 0.0 and page.tavern.is_departing() and not is_back[0], "the page is out of the way while they leave")
	page.tavern.skip()
	await get_tree().create_timer(page.tavern.skip_fade + 0.2).timeout
	assert_true(is_back[0], "and the run is built after that")
	game.covered.emit()
	assert_true(page.tavern == null and game.find_children("*", "CoopTavern", false, false).is_empty(), "nothing of the tavern stays in the run")
	await game.loader.stop()
	game.queue_free()
	await _frames(2)
	GameState.current = before


## A row of the party as it comes from the service; its numbers come out of JSON.
func _row(place: int, player: String, is_in := false) -> Dictionary:
	return {"place": float(place), "name": player, "in": is_in}


func test_party_before_the_server() -> void:
	print("[TEST] the party before the server")
	var before := GameState.current
	var game := (load("res://levels/coop/coop_game.tscn") as PackedScene).instantiate() as CoopClient
	add_child(game)
	game.set_physics_process(false)
	var service := Service.new()
	game.add_child(service)
	game.rooms = service
	var page := game.get_node("CoopHud").get_node("%WaitingRoom") as CoopWaitingRoom
	var party := [_row(0, "An"), _row(1, "Binh"), _row(2, "Chi")]
	game.enter({"ticket": "t", "code": "KX7M4P", "name": "Chi", "map": "campaign", "owner": "An", "mine": false, "open": false, "place": 2.0,
			"party": party})
	var tavern := page.tavern
	assert_true(_seats(tavern) == [0, 1, 2] and not CoopAlly.FUR.has(_fur(tavern, 0)) and _fur(tavern, 1) == CoopAlly.FUR[1]
			and _fur(tavern, 2) == CoopAlly.FUR[2], "everybody is there at once, each in their own colour")
	assert_true(page._cards[0]._name.text == "An" and page._cards[2]._name.text == "Chi" and page._cards[0]._key.visible
			and not (page.get_node("%Begin") as Button).visible, "under their names, with the key at the owner")
	var nodes := [0, 1, 2].map(func(seat: int) -> Node3D: return tavern.foxes[seat].node)
	var is_as_before := func() -> bool:
		return _seats(tavern) == [0, 1, 2] and [0, 1, 2].all(func(seat: int) -> bool: return tavern.foxes[seat].node == nodes[seat]) \
				and page._cards[0]._key.visible and not (page.get_node("%Begin") as Button).visible

	# The one who came after the owner reaches the server first.
	game._set_state(CoopClient.State.CONNECTING)
	assert_true(is_as_before.call(), "nothing moves while the line is opened")
	game._on_packet(CoopProtocol.welcome(2, 0.0, 0.0, 7, "campaign"))
	assert_true(game.state == CoopClient.State.WAITING and is_as_before.call(), "nor on the welcome, before any name has come")
	game._on_packet(CoopProtocol.full(0, 0.0, {1: "Binh", 2: "Chi"}, []))
	game._on_packet(CoopProtocol.room(1, false, 100))
	assert_true(is_as_before.call(), "nor while the server does not know the owner yet")
	game._on_packet(CoopProtocol.full(1, 0.0, {0: "An", 1: "Binh", 2: "Chi"}, []))
	game._on_packet(CoopProtocol.room(0, false, 100))
	assert_true(is_as_before.call(), "nor once it has everybody")

	# Somebody new has a place and no line yet.
	service.answer["data"] = {"open": true, "party": [_row(0, "An", true), _row(1, "Binh", true), _row(2, "Chi", true), _row(3, "Dung")]}
	await game._knock(CoopClient.KNOCK_EVERY * 2.0)
	assert_true(service.asks == 0, "with everybody in there is nothing to ask about")
	game._on_packet(CoopProtocol.room(0, false, 40))
	await game._knock(CoopClient.KNOCK_EVERY * 2.0)
	assert_true(service.asks == 1 and tavern.foxes.size() == 4 and _fur(tavern, 3) == CoopAlly.FUR[3], "who gets a place is seen before they are in")
	service.answer = {"ok": false, "error": CoopRooms.OFFLINE, "data": {}}
	for i in CoopClient.DEAF_MAX + 1:
		await game._knock(CoopClient.KNOCK_EVERY * 2.0)
	assert_true(game.state == CoopClient.State.WAITING and tavern.foxes.size() == 4, "a service that does not answer changes nothing by then")
	service.answer = {"ok": true, "error": &"", "data": {"open": true, "party": [_row(0, "An", true), _row(1, "Binh", true), _row(2, "Chi", true)]}}
	await game._knock(CoopClient.KNOCK_EVERY * 2.0)
	assert_true(tavern.foxes.size() == 3 and is_as_before.call(), "who leaves before getting in is gone again")
	game._on_packet(CoopProtocol.full(2, 0.0, {0: "An", 2: "Chi"}, []))
	assert_true(_seats(tavern) == [0, 2], "and who was in and has left does not come back")

	# Whoever is told of as in already, but then is not among the names, has left in between.
	game.enter({"ticket": "u", "code": "KX7M4P", "name": "Chi", "map": "campaign", "owner": "An", "mine": false, "open": false, "place": 2.0,
			"party": [_row(0, "An", true), _row(2, "Chi")]})
	tavern = page.tavern
	assert_true(_seats(tavern) == [0, 2], "another room starts from its own party")
	game._set_state(CoopClient.State.CONNECTING)
	game._on_packet(CoopProtocol.welcome(2, 0.0, 0.0, 7, "campaign"))
	game._on_packet(CoopProtocol.full(0, 0.0, {2: "Chi"}, []))
	assert_true(_seats(tavern) == [2], "the server has the last word on who had got in")

	await game.loader.stop()
	game.queue_free()
	await _frames(2)
	GameState.current = before


## Everything a file needs, and what those need.
func _needs(path: String, known: Dictionary) -> void:
	for entry in ResourceLoader.get_dependencies(path):
		var needed := entry.get_slice("::", 2) if entry.contains("::") else entry
		if not known.has(needed):
			known[needed] = path
			_needs(needed, known)


func test_exports() -> void:
	print("[TEST] exports")
	var needed := {}
	for start in ["res://levels/coop/coop_game.tscn", TAVERN.resource_path]:
		_needs(start, needed)
	assert_true(needed.has("res://levels/menu_room/menu_room.tscn"), "the look through what it needs goes deep enough (%d files)" % needed.size())
	assert_true(not FileAccess.get_file_as_string("res://autoload/game_config.gd").contains("preload("),
			"the settings preload nothing: what they need reads them, and an exported game would start without them")
	var presets := ConfigFile.new()
	assert_true(presets.load("res://export_presets.cfg") == OK, "the export presets load")
	for section in presets.get_sections():
		var left_out: Array[String] = []
		for pattern in String(presets.get_value(section, "exclude_filter", "")).split(",", false):
			for path: String in needed:
				if path.trim_prefix("res://").match(pattern.strip_edges()):
					left_out.append(path)
		assert_true(left_out.is_empty(), "%s leaves out %s" % [presets.get_value(section, "name", section), left_out])
