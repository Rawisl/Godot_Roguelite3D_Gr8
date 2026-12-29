extends Node
## Shows the dome of the barrier on the real map: open barrier_test.tscn and press F6. Nothing is saved.
##   1 a light blow, 2 a heavy one, 3 a crowd at once, 4 the great blow that runs over all of it
##   5 a quarter of its HP lost, 6 a quarter repaired, 7 whole again, 8 the run is lost
## The blows come from where the commander stands. The same as buttons on the left.

var _home: Fortress
var _random := RandomNumberGenerator.new()


func _ready() -> void:
	await EventBus.run_started
	await get_tree().process_frame
	_home = get_tree().get_first_node_in_group(&"fortress") as Fortress
	var layer := CanvasLayer.new()
	layer.layer = 50
	add_child(layer)
	var list := VBoxContainer.new()
	layer.add_child(list)
	list.position = Vector2(12.0, 260.0)
	var acts := _acts()
	for i in acts.size():
		var button := Button.new()
		button.text = "%d  %s" % [i + 1, acts[i][0]]
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.focus_mode = Control.FOCUS_NONE
		button.pressed.connect(acts[i][1])
		list.add_child(button)


func _acts() -> Array[Array]:
	return [
		["Light blow", func() -> void: _blow(0.003)],
		["Heavy blow", func() -> void: _blow(0.02)],
		["Crowd", _crowd],
		["Great blow", func() -> void: _blow(0.05)],
		["Lose 25%", func() -> void: _change(-0.25)],
		["Repair 25%", func() -> void: _change(0.25)],
		["Whole", func() -> void: _change(1.0)],
		["Lose the run", func() -> void: _change(-1.0)],
	]


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo or _home == null:
		return
	var index := key.physical_keycode - KEY_1
	if index >= 0 and index < _acts().size():
		(_acts()[index][1] as Callable).call()


func _blow(share: float, turn: float = 0.0) -> void:
	var commander := get_tree().get_first_node_in_group(&"commander") as Node3D
	_home.jarred.emit(share, (_home.global_position - commander.global_position).rotated(Vector3.UP, turn))


func _crowd() -> void:
	for i in 24:
		_blow(_random.randf_range(0.001, 0.006), _random.randf_range(-1.2, 1.2))
		await get_tree().create_timer(0.12).timeout


func _change(share: float) -> void:
	if share > 0.0:
		_home.repair(share)
		return
	_blow(0.02)
	var least := 0 if share <= -1.0 else 1
	_home.health.take_damage(DamageInfo.true_damage(mini(roundi(_home.health.max_hp * -share), _home.health.hp - least)))
