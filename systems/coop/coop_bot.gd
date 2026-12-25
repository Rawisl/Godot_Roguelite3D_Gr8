class_name CoopBot
extends Node
## Plays the local commander in tests: walks to the nearest unit, swings, and dodges some of the
## swings it sees coming. In a run it also builds its tower, calls the waves and buys the first card of
## each offer that it can pay. It uses the same input path as a player, so what it does is what is sent.

const REACH := 1.9
const DODGE_SHARE := 0.4
const GUARD_RADIUS := 16.0
const SHOT_EVERY := 4.0

var client: CoopClient
var _dodge_in := -1.0
var _think_in := 2.0
var _built := false
var _offer: Array = []
var _shot_in := SHOT_EVERY
var _shots := 0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = 7
	EventBus.melee_telegraph_started.connect(func(kind: StringName, _o: Vector3, _f: Vector3, _r: float, _a: float, _w: float, windup: float) -> void:
		if kind == Enemy.SWING_MARK and _dodge_in < 0.0 and _rng.randf() < DODGE_SHARE:
			_dodge_in = maxf(0.0, windup - 0.15))
	EventBus.reward_offered.connect(func(cards: Array, _rerolls: int) -> void: _offer = cards)


func _physics_process(delta: float) -> void:
	_shot_in -= delta
	if client.shots_path != "" and _shot_in <= 0.0:
		_shot_in = SHOT_EVERY
		_shots += 1
		get_viewport().get_texture().get_image().save_png(client.shots_path.path_join("%02d.png" % _shots))
	var commander := client.commander
	if commander == null:
		queue_free()
		return
	var input: CommanderInput = commander.call(&"command_input")
	input.guided_move = Vector2.ZERO
	if commander.get(&"is_dead"):
		return
	if client.run != null:
		_think_in -= delta
		if _think_in <= 0.0:
			_think_in = 1.0
			_run_the_run()
	if _dodge_in >= 0.0:
		_dodge_in -= delta
		if _dodge_in < 0.0:
			input.register_press(&"dodge")
	var target: Enemy = null
	for puppet: CoopPuppet in client.units.values():
		if target == null or puppet.enemy.global_position.distance_squared_to(commander.global_position) \
				< target.global_position.distance_squared_to(commander.global_position):
			target = puppet.enemy
	if target == null or (client.run != null and target.global_position.distance_to(_post()) > GUARD_RADIUS):
		# Nothing near enough to the wall: waits in front of it, as leaving it would let the others in.
		if client.run != null and commander.global_position.distance_to(_post()) > 2.0:
			var back := _post() - commander.global_position
			back.y = 0.0
			input.guided_move = _keys_for(back.normalized())
		return
	var way := target.global_position - commander.global_position
	way.y = 0.0
	# To the side of the body, not its middle: a boss is wider than a sword is long.
	if sqrt(target.flat_hit_distance_sq(commander.global_position)) > REACH - 0.4:
		input.guided_move = _keys_for(way.normalized())
		return
	commander.call(&"face_toward", way)
	if client.run != null and _think_in > 0.95:
		input.register_press([&"skill_1", &"skill_2", &"skill_3"][_rng.randi() % 3])
	if not commander.get(&"is_attacking") and not commander.get(&"is_dodging"):
		commander.call(&"_try_attack")


## Once a second, what is not fighting.
func _run_the_run() -> void:
	var builds := get_tree().get_first_node_in_group(&"build_service") as BuildService
	if not _built and builds.get_placements_left() > 0:
		var free := get_tree().get_nodes_in_group(&"slot").filter(func(node: Node) -> bool: return (node as Slot).is_free())
		if not free.is_empty():
			_built = builds.build((free[client.slot % free.size()] as Slot).slot_id, &"arrow" if client.slot == 0 else &"cannon")
			return
	# By the button, so a run cannot go on for a bot where it would not for a player.
	var button := client.run.find_child("StartWaveButton", true, false) as StartWaveButton
	# During a wave it only goes along when another player has voted for the next one.
	var is_wanted: bool = client.run.waves.wave_state == Enums.WaveState.PREP or not (client.run.world.get("ready", []) as Array).is_empty()
	if is_wanted and button != null and button.is_visible_in_tree() and not button.disabled:
		button.pressed.emit()
	if _offer.is_empty():
		EventBus.reward_offer_requested.emit()
		return
	var gold := (get_tree().get_first_node_in_group(&"run_state") as RunState).gold
	for card: Dictionary in _offer:
		if int(card["price"]) <= gold:
			_offer = []
			EventBus.reward_pick_requested.emit(card["id"], &"", 1)
			return


## Where it stands guard: in front of the gate.
func _post() -> Vector3:
	return client.run.post + Vector3(3.0, 0.0, 2.0 if client.slot == 0 else -2.0)


## The movement keys that walk this way under the current camera.
func _keys_for(way: Vector3) -> Vector2:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return Vector2.ZERO
	var right := Vector3(camera.global_basis.x.x, 0.0, camera.global_basis.x.z).normalized()
	var forward := Vector3(-camera.global_basis.z.x, 0.0, -camera.global_basis.z.z).normalized()
	return Vector2(way.dot(right), -way.dot(forward))
