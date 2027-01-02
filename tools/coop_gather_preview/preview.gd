extends Node
## The scene of a won co-op run on the field of a map, with no server: open preview.tscn and press F6, or run it
## with arguments after "--": players=1..5  map=<id>  dead=<slot> (that fox is down)  shots=<folder> (a picture
## of it at a few moments). It quits when the scene is over. Nothing of the player's save or settings is read or
## written.

const GATHER := preload("res://levels/coop/gather/coop_gather.tscn")
const NAMES: Array[String] = ["Fox", "Ember", "Starlight", "Willow", "Pine"]
## Moments of the scene a picture is taken at.
const MOMENTS: Array[float] = [0.3, 1.2, 2.3, 3.5, 4.3, 5.2, 6.0]
## Frames drawn before the scene opens, so the map is in view and its shaders are built.
const SETTLE_FRAMES := 45

var _players := 5
var _map: StringName
var _dead := -1
var _shots := ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	GameState.settings_path = "user://_coop_gather_preview.cfg"
	GameConfig.online_enabled = false
	SaveManager.set_repository(LocalSaveRepository.new("user://_coop_gather_preview.json"))
	SaveManager.data = SaveManager.DEFAULT_DATA.duplicate(true)
	SaveManager.can_write = true
	_map = CoopMaps.ALL[0]
	for word in OS.get_cmdline_user_args():
		var value := word.get_slice("=", 1)
		match word.get_slice("=", 0):
			"players":
				_players = clampi(int(value), 1, NAMES.size())
			"map":
				_map = StringName(value)
			"dead":
				_dead = int(value)
			"shots":
				_shots = value
	# The root is still adding this scene.
	await get_tree().process_frame
	_play()


func _play() -> void:
	var client := CoopClient.new()
	get_tree().root.add_child(client)
	client.slot = 0
	for slot in _players:
		client.names[slot] = NAMES[slot]
	var run := CoopGuestRun.new()
	client.add_child(run)
	run.open(client, 0, 77, _map)
	client.run = run
	client.commander = run.commander
	get_tree().current_scene = client
	for slot in range(1, _players):
		var ally := CoopAlly.new()
		client.add_child(ally)
		ally.setup(slot, NAMES[slot])
		ally.is_dead = slot == _dead
		client.allies[slot] = ally
	if _dead == 0:
		client.commander.set(&"is_dead", true)
	run.waves.process_mode = Node.PROCESS_MODE_DISABLED
	for frame in SETTLE_FRAMES:
		await get_tree().process_frame
	# As CoopClient._close_run leaves it. And no run is on, so a window left in the background pauses nothing.
	CoopMode.finish()
	GameState.current = GameState.AppState.MAIN_MENU
	var party := client.party_at_end()
	var gather := GATHER.instantiate() as CoopGather
	client.add_child(gather)
	print("[gather preview] opens at frame %d" % Engine.get_frames_drawn())
	gather.open(party)
	var due := MOMENTS.duplicate()
	while gather.playing:
		await RenderingServer.frame_post_draw
		if _shots != "" and not due.is_empty() and gather.time >= due[0]:
			var tag := "%s_%dp%s_t%.1f" % [_map, _players, "" if _dead < 0 else "_down%d" % _dead, due.pop_front()]
			get_viewport().get_texture().get_image().save_png(_shots.path_join(tag + ".png"))
	for frame in 15:
		await get_tree().process_frame
	print("[gather preview] done")
	get_tree().quit()
