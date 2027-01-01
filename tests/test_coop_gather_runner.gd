extends Node
## The end of a won co-op run: the party's foxes come together on the field and leave as light. Who is in it, where
## they stand on every map, what is hidden round them, and that the results follow with nothing left stopped.

const GATHER := preload("res://levels/coop/gather/coop_gather.tscn")
## A boss whose fall lasts longer than the wait before the scene.
const FALLEN_BOSS := "res://entities/enemy/demon/boss/black_dragon/black_dragon.tscn"
const SAVE_PATH := "user://_test_coop_gather.json"
const RESULTS := "res://ui/screens/run_end.tscn"
const WAIT_SECONDS := 30.0

var passes := 0
var fails := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	GameState.settings_path = "user://_test_coop_gather.cfg"
	GameConfig.online_enabled = false
	SaveManager.set_repository(LocalSaveRepository.new(SAVE_PATH))
	SaveManager.data = SaveManager.DEFAULT_DATA.duplicate(true)
	SaveManager.can_write = true
	# The results replace the scene being shown, which must not take the runner with it.
	get_parent().remove_child.call_deferred(self)
	await tree_exited
	(Engine.get_main_loop() as SceneTree).root.add_child(self)
	# A headless window is square; the picture is judged at the game's own shape.
	get_window().size = Vector2i(1280, 720)

	await _test_formation()
	await _test_picture()
	await _test_every_map()
	await _test_a_fox_that_was_down()
	_test_who_was_in()
	await _test_from_the_win_to_the_results()
	await _test_skip()
	await _test_freed_in_the_middle()
	await _test_a_card_in_the_world()
	await _test_a_lost_run()
	DirAccess.remove_absolute(SAVE_PATH)
	print("TEST SUMMARY: %d PASSED, %d FAILED" % [passes, fails])
	get_tree().quit(0 if fails == 0 else 1)


func _check(ok: bool, label: String) -> void:
	passes += int(ok)
	fails += int(not ok)
	print("  [%s] %s" % ["PASS" if ok else "FAIL", label])


func _frames(count: int) -> void:
	for frame in count:
		await get_tree().process_frame


func _until(done: Callable) -> bool:
	var started := Time.get_ticks_msec()
	while Time.get_ticks_msec() - started < WAIT_SECONDS * 1000.0:
		if done.call():
			return true
		await get_tree().process_frame
	return false


## A client on the field of a map, as it stands when the run is won: the scene being shown, one companion beside it.
func _client_on(map: StringName) -> CoopClient:
	TimeManager.reset()
	GameState.current = GameState.AppState.RUN
	var client := CoopClient.new()
	get_tree().root.add_child(client)
	client.slot = 0
	client.names = {0: "Me", 1: "Ann"}
	var run := CoopGuestRun.new()
	client.add_child(run)
	run.open(client, 0, 77, map)
	client.run = run
	client.commander = run.commander
	get_tree().current_scene = client
	var ally := CoopAlly.new()
	client.add_child(ally)
	ally.setup(1, "Ann")
	client.allies[1] = ally
	return client


func _drop(client: CoopClient) -> void:
	CoopMode.finish()
	get_tree().current_scene = self
	client.run.free()
	client.free()
	GameState.current = GameState.AppState.MAIN_MENU
	TimeManager.reset()
	await get_tree().process_frame


## The results screen goes before the next case.
func _leave_the_screen() -> void:
	var screen := get_tree().current_scene
	get_tree().current_scene = self
	if screen != null and screen != self:
		screen.free()
	CoopMode.finish()
	GameState.current = GameState.AppState.MAIN_MENU
	await get_tree().process_frame


func _party(count: int, name_of_each := "") -> Array[Dictionary]:
	var party: Array[Dictionary] = []
	for slot in count:
		party.append({"slot": slot, "name": name_of_each if name_of_each != "" else "Fox %d" % slot, "is_dead": false})
	return party


func _open(client: CoopClient, party: Array[Dictionary]) -> CoopGather:
	# As CoopClient._close_run leaves it: in co-op nothing may stop the game.
	CoopMode.finish()
	var gather := GATHER.instantiate() as CoopGather
	client.add_child(gather)
	gather.open(party)
	# The test moves it by hand.
	gather.set_process(false)
	return gather


func _flat(from: Vector3, to: Vector3) -> float:
	return Vector2(from.x - to.x, from.z - to.z).length()


func _test_formation() -> void:
	print("\n[CASE] the formation of one to five")
	var client := _client_on(CoopMaps.ALL[0])
	await _frames(5)
	for count: int in [1, 2, 3, 4, 5]:
		var gather := _open(client, _party(count))
		gather.show_at(2.2)
		_check(gather.foxes.size() == count, "%d players, %d copies" % [count, gather.foxes.size()])
		var right := true
		for index in gather.foxes.size():
			var fox: Dictionary = gather.foxes[index]
			var body := (fox["model"] as Node3D).find_child(CoopAlly.BODY_MESH, true, false) as MeshInstance3D
			right = right and (index == 0 or body.material_override == CoopAlly.FUR[index])
			right = right and (fox["label"] as Label3D).text == "Fox %d" % index
			right = right and (fox["shade"] as ShaderMaterial).get_shader_parameter(&"body_color") \
					== CoopPlayerCard.fur_of(index).lightened(gather.fox_lighten)
		_check(right, "%d players: each in the fur and under the name of its slot" % count)
		var apart := true
		for first in gather.foxes.size():
			for second in range(first + 1, gather.foxes.size()):
				apart = apart and _flat(gather.foxes[first]["root"].global_position, gather.foxes[second]["root"].global_position) >= 0.89
		_check(apart, "%d players: no two stand closer than 0.9 m" % count)
		gather.show_at(gather.ring_to)
		var reach := float(gather._ring_look.get_shader_parameter(&"radius"))
		_check(reach >= gather.ring_radius - 0.01 and gather.foxes.all(func(fox: Dictionary) -> bool:
				return _flat(fox["spot"], gather.centre) + 0.5 <= reach), "%d players: the ring goes round every place (%.2f m)" % [count, reach])
		gather.free()
		await get_tree().process_frame
	client.names = {0: "Me", 1: "Ann", 3: "Ben"}
	var from_first := client.party_at_end()
	client.slot = 3
	var from_last := client.party_at_end()
	var slots := func(party: Array[Dictionary]) -> Array: return party.map(func(each: Dictionary) -> int: return each["slot"])
	_check(slots.call(from_first) == [0, 1, 3] and slots.call(from_last) == [0, 1, 3], "every machine lines the party up the same")
	await _drop(client)


## The box of a billboard name on the screen: the camera is orthogonal, so metres are pixels times one number.
func _name_box(gather: CoopGather, label: Label3D) -> Rect2:
	var height := get_viewport().get_visible_rect().size.y
	var size := label.get_aabb().size
	var on_screen := Vector2(size.x, size.y) * height / gather.camera.size
	return Rect2(gather.camera.unproject_position(label.global_position) - on_screen * 0.5, on_screen)


func _test_picture() -> void:
	print("\n[CASE] all in the picture")
	var client := _client_on(CoopMaps.ALL[0])
	await _frames(5)
	var view := get_viewport().get_visible_rect()
	_check(is_equal_approx(view.size.x / view.size.y, 16.0 / 9.0), "the picture is 16:9 (%s)" % view.size)
	for count: int in [1, 2, 3, 4, 5]:
		var gather := _open(client, _party(count, "WWWWWWWWWWWW"))
		gather.show_at(2.2)
		# The bounds of a billboard are padded to a cube for culling; the flat label has the box of its letters.
		for fox: Dictionary in gather.foxes:
			(fox["label"] as Label3D).billboard = BaseMaterial3D.BILLBOARD_DISABLED
		await _frames(3)
		var inside := true
		for moment: float in [2.2, 3.8]:
			gather.show_at(moment)
			for fox: Dictionary in gather.foxes:
				var feet: Vector3 = fox["root"].global_position
				var box := _name_box(gather, fox["label"])
				inside = inside and view.has_point(gather.camera.unproject_position(feet)) \
						and view.has_point(gather.camera.unproject_position(feet + Vector3.UP * 1.9)) and view.encloses(box)
		_check(inside, "%d players: feet, heads and names are in the picture" % count)
		gather.show_at(2.2)
		var over: Array[String] = []
		for first in gather.foxes.size():
			var box := _name_box(gather, gather.foxes[first]["label"])
			if box.size.x <= 1.0 or box.size.y <= 1.0:
				over.append("no box %d" % first)
			for second in range(first + 1, gather.foxes.size()):
				if box.intersects(_name_box(gather, gather.foxes[second]["label"])):
					over.append("%d over %d" % [first, second])
		_check(over.is_empty() and (gather.foxes[0]["label"] as Label3D).text.length() == gather.name_length,
				"%d players: long names are cut and none lies over another %s" % [count, over])
		gather.free()
		await get_tree().process_frame
	await _drop(client)


func _test_every_map() -> void:
	print("\n[CASE] the spot of every map")
	for map: StringName in CoopMaps.ALL:
		var client := _client_on(map)
		# The navigation map takes a moment to be there.
		var navigation := client.get_world_3d().navigation_map
		await _until(func() -> bool: return NavigationServer3D.map_get_iteration_id(navigation) > 0)
		await _frames(20)
		var gather := _open(client, _party(5))
		gather.show_at(2.2)
		var walkable := true
		var clear := INF
		for fox: Dictionary in gather.foxes:
			var spot: Vector3 = fox["spot"]
			walkable = walkable and _flat(NavigationServer3D.map_get_closest_point(navigation, spot), spot) < 0.5
			for node in client.find_children("*", "Node3D", true, false):
				if node is Slot:
					clear = minf(clear, _flat((node as Node3D).global_position, spot))
		_check(walkable, "%s: every place is on walkable ground" % map)
		_check(clear >= 2.0 and clear < INF, "%s: and 2 m clear of every slot (%.1f)" % [map, clear])
		var near := true
		var apart := true
		for first in gather.foxes.size():
			var from: Vector3 = gather.foxes[first]["from"]
			var raw: Vector3 = gather._on_field(CoopGather.STARTS[first])
			near = near and _flat(from, raw) <= 2.0
			for second in range(first + 1, gather.foxes.size()):
				apart = apart and _flat(from, gather.foxes[second]["from"]) > 0.5
		_check(near and apart, "%s: the starts are pulled 2 m at most and no two share one" % map)
		await get_tree().physics_frame
		var space := client.get_world_3d().direct_space_state
		var blocked := ""
		for fox: Dictionary in gather.foxes:
			var chest: Vector3 = fox["spot"] + Vector3.UP
			# The camera is orthogonal: the lines of sight all run along its own axis.
			var ray := PhysicsRayQueryParameters3D.create(chest, chest + gather.camera.global_basis.z * 30.0, 1 | 8)
			var hit := space.intersect_ray(ray)
			if not hit.is_empty():
				blocked = str(hit["collider"])
		_check(blocked == "", "%s: no wall or building stands between the camera and a fox %s" % [map, blocked])
		gather.free()
		await _drop(client)


func _test_a_fox_that_was_down() -> void:
	print("\n[CASE] a fox that was down")
	var client := _client_on(CoopMaps.ALL[0])
	await _frames(5)
	client.allies[1].is_dead = true
	client.commander.set(&"is_dead", true)
	var party := client.party_at_end()
	_check(party.size() == 2 and party[0]["is_dead"] and party[1]["is_dead"], "both are read as down, this player too")
	var gather := _open(client, party)
	gather.show_at(0.1)
	var player: AnimationPlayer = gather.foxes[1]["player"]
	_check(gather.foxes.size() == 2 and gather.foxes[1]["phase"] == &"down" and player.assigned_animation == CoopGather.DEATH,
			"it lies where it fell")
	gather.show_at(0.5)
	_check(gather.foxes[1]["phase"] == &"rise", "then gets up")
	gather.show_at(2.15)
	_check(gather.foxes.all(func(fox: Dictionary) -> bool: return _flat(fox["root"].global_position, fox["spot"]) < 0.05),
			"and is in its place before the paws go up")
	_check(player.assigned_animation != CoopGather.DEATH and player.current_animation != String(CoopGather.DEATH), "standing")
	gather.free()
	await _drop(client)


func _test_who_was_in() -> void:
	print("\n[CASE] who was in at the end")
	var ended := CoopRelay.SIGNALS.find(&"run_ended")
	var three := {0: "Me", 1: "Ann", 3: "Ben"}
	var none: Array[Dictionary] = []
	var client := CoopClient.new()
	client.slot = 0
	client._on_packet(CoopProtocol.full(1, 0.0, three, none))
	client._on_packet(CoopProtocol.relayed(2, 0.0, ended, []))
	client._on_packet(CoopProtocol.full(3, 0.0, {0: "Me"}, none))
	_check(client.party_at_end().size() == 3, "one who leaves after the end is still there")
	client.free()
	client = CoopClient.new()
	client.slot = 3
	client._on_packet(CoopProtocol.full(1, 0.0, three, none))
	client._on_packet(CoopProtocol.full(2, 0.0, {0: "Me", 3: "Ben"}, none))
	client._on_packet(CoopProtocol.relayed(3, 0.0, ended, []))
	var party := client.party_at_end()
	_check(party.size() == 2 and party[0]["slot"] == 0 and party[1]["slot"] == 3, "one who left before is not")
	client.free()


func _gather_of(client: Node) -> CoopGather:
	for child in client.get_children():
		if child is CoopGather and not child.is_queued_for_deletion():
			return child as CoopGather
	return null


func _at_results() -> bool:
	var screen := get_tree().current_scene
	return screen != null and screen.scene_file_path == RESULTS and not ScreenManager.is_fading()


## A boss that has just died and an effect, as they lie on the field the moment the run is won.
func _litter(client: CoopClient) -> Array[Node3D]:
	client._add_unit({"id": 1, "type": CoopProtocol.UNIT_SCENES.find(FALLEN_BOSS), "pos": Vector3(-11.0, 0.0, 0.0),
			"yaw": 0.0, "wave": 1, "pays": Vector4.ONE, "look": 0, "armour": Enums.BossPhase.ARMORED, "size": 1.0, "max_hp": 100, "hp": 1.0})
	var boss: Node3D = client.units[1].enemy
	client._kill_unit({"id": 1, "killer": 1, "how": 0, "by_hero": false, "by_sword": false})
	var effect := Node3D.new()
	client.find_child("Gameplay", true, false).get_node(^"Effects").add_child(effect)
	return [boss, effect]


## The floating words of the run that a camera would still draw.
func _drawn_words(client: CoopClient) -> Array[String]:
	var drawn: Array[String] = []
	for label: Label3D in client.run.find_children("*", "Label3D", true, false):
		if label.layers != 0 and label.is_visible_in_tree():
			drawn.append(label.text)
	return drawn


func _test_from_the_win_to_the_results() -> void:
	for map: StringName in CoopMaps.ALL:
		print("\n[CASE] from the win to the results on %s" % map)
		var client := _client_on(map)
		await _frames(10)
		var litter := _litter(client)
		var layers: Array[Node] = client.find_children("*", "CanvasLayer", true, false).filter(
				func(layer: CanvasLayer) -> bool: return layer.visible)
		# Words over the field, as the machines of some maps have, shown again every frame by what owns them.
		var words := Label3D.new()
		words.text = "2 left"
		client.run.add_child(words)
		ScreenManager.open_dialog(Control.new())
		var was_held := ScreenManager.dialogs_held
		_check(ScreenManager.has_dialog() and not layers.is_empty(), "a box is open over the HUD")
		client._on_run_over(GameState.VICTORY, {})
		_check(client.state == CoopClient.State.OVER, "the room is given up as the scene starts")
		var playing := await _until(func() -> bool: return _gather_of(client) != null and _gather_of(client).playing)
		_check(playing, "the foxes come together")
		if not playing:
			await _drop(client)
			continue
		var gather := _gather_of(client)
		await _frames(3)
		_check(client.find_children("*", "", true, false).filter(func(node: Node) -> bool: return node is CoopGather).size() == 1
				and get_tree().root.find_children("*", "", true, false).filter(func(node: Node) -> bool: return node is WinningOutro).is_empty(),
				"one gathering and no film")
		var seen: Array[String] = []
		var spots: Array[Node] = client.find_children("UnitShadows", "", true, false)
		_check(not spots.is_empty() and spots.all(func(each: Node3D) -> bool: return not each.is_visible_in_tree()),
				"no spot is left under a fox that is not shown")
		var on_field: Array = [client.commander, client.allies[1]] + litter
		for index in on_field.size():
			var node: Variant = on_field[index]
			if not is_instance_valid(node):
				seen.append("%d is gone" % index)
			elif (node as Node3D).is_visible_in_tree():
				seen.append(String((node as Node3D).name))
		_check(seen.is_empty(), "the real foxes, the fallen boss and the effect are out of sight %s" % [seen])
		_check(layers.all(func(layer: CanvasLayer) -> bool: return not layer.visible), "so is the HUD")
		words.visible = true
		_check(_drawn_words(client).is_empty(), "and no floating word is drawn %s" % [_drawn_words(client)])
		_check(not ScreenManager.has_dialog() and ScreenManager.dialogs_held, "the box is closed and none can open")
		_check(get_tree().paused, "the battle stands still")
		# Looked at again as the scene ends, when the game runs once more under the fade.
		var late: Array[String] = []
		gather.finished.connect(func() -> void: late.assign(_drawn_words(client)), CONNECT_ONE_SHOT)
		var looked := [false]
		gather.finished.connect(func() -> void: looked[0] = true, CONNECT_ONE_SHOT)
		gather.show_at(gather.seconds - 0.05)
		var shown := await _until(_at_results)
		_check(shown, "then the results")
		_check(looked[0] and late.is_empty(), "no word comes back before them %s" % [late])
		_check(not get_tree().paused and ScreenManager.dialogs_held == was_held, "with nothing left stopped or held")
		_check(get_tree().root.find_children("*", "", true, false).all(func(node: Node) -> bool: return not node is CoopGather),
				"and no copy left")
		await _leave_the_screen()


func _press(code: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)


func _test_skip() -> void:
	print("\n[CASE] skip")
	var client := _client_on(CoopMaps.ALL[0])
	await _frames(5)
	client._on_run_over(GameState.VICTORY, {})
	var playing := await _until(func() -> bool: return _gather_of(client) != null and _gather_of(client).playing)
	_check(playing, "playing")
	if not playing:
		await _drop(client)
		return
	var gather := _gather_of(client)
	gather.set_process(false)
	gather.show_at(0.5)
	_press(KEY_SPACE, true)
	await _frames(2)
	_press(KEY_SPACE, false)
	await _frames(2)
	_check(gather.playing, "a key at 0.5 s does nothing")
	client._on_closed()
	await _frames(2)
	_check(client.state == CoopClient.State.OVER and gather.playing, "a line lost meanwhile changes nothing")
	gather.show_at(1.5)
	_press(KEY_SPACE, true)
	var shown := await _until(_at_results)
	_press(KEY_SPACE, false)
	_check(shown, "a key at 1.5 s goes to the results")
	await _leave_the_screen()


func _test_freed_in_the_middle() -> void:
	print("\n[CASE] freed in the middle")
	var client := _client_on(CoopMaps.ALL[0])
	await _frames(5)
	var before := get_viewport().get_camera_3d()
	var was_held := ScreenManager.dialogs_held
	var words := Label3D.new()
	client.run.add_child(words)
	var drawn_on := words.layers
	var gather := _open(client, client.party_at_end())
	gather.show_at(2.0)
	_check(get_viewport().get_camera_3d() == gather.camera and get_tree().paused and not client.allies[1].visible, "it is playing")
	gather.free()
	await get_tree().process_frame
	_check(get_viewport().get_camera_3d() == before, "the old camera is back")
	_check(client.allies[1].visible and client.commander.visible, "the foxes are back")
	_check(words.layers == drawn_on and drawn_on != 0, "and the floating words")
	_check(not get_tree().paused and ScreenManager.dialogs_held == was_held, "nothing stays stopped")
	await _drop(client)


## Spirit foxes run under a plain node, which hides nothing below it.
func _test_a_card_in_the_world() -> void:
	print("\n[CASE] what a passive card keeps on the field")
	var client := _client_on(CoopMaps.ALL[0])
	(client.commander.get(&"passive_runner") as PassiveRunner).set_card_level(&"kill_streak", 1)
	client.allies[1].fx.set_cards([[&"kill_streak", 1, [0]]])
	await _frames(5)
	var foxes := func() -> Array: return client.find_children("*", "SpiritFox", true, false)
	var drawn := func() -> int: return foxes.call().filter(func(fox: SpiritFox) -> bool: return fox.is_visible_in_tree()).size()
	var had: int = drawn.call()
	var each := int((client.commander.get(&"passive_runner") as PassiveRunner).get_effect(&"kill_streak").value(&"foxes"))
	var gather := _open(client, client.party_at_end())
	gather.show_at(2.0)
	_check(each > 0 and had == 2 * each and drawn.call() == 0, "no spirit fox is left standing in the scene (%d of %d)" % [drawn.call(), had])
	gather.free()
	await get_tree().process_frame
	_check(drawn.call() == had, "and freed half way they are back")
	await _drop(client)


func _test_a_lost_run() -> void:
	print("\n[CASE] a lost run")
	var client := _client_on(GameModeData.DARK_POINT)
	await _frames(20)
	client._on_run_over(&"FORTRESS_DESTROYED", {})
	await get_tree().process_frame
	_check(client.get_children().filter(func(child: Node) -> bool: return child is DarkFall).size() == 1,
			"the film of the last map plays for a lost run")
	_check(_gather_of(client) == null, "and no gathering")
	_check(await _until(_at_results), "then the results")
	await _leave_the_screen()

	print("\n[CASE] the next room on another map")
	client = _client_on(GameModeData.DARK_POINT)
	_check(client.has_meta(GameState.DEFEAT_FILM), "the last map lends its film to the client")
	client.run.free()
	var run := CoopGuestRun.new()
	client.add_child(run)
	run.open(client, 0, 77, CoopMaps.ALL[0])
	client.run = run
	_check(not client.has_meta(GameState.DEFEAT_FILM), "and the next map takes it back")
	await _drop(client)
