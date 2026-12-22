extends Node
## The shields of the Hazard pillars, in the real room with the game's room camera. Open preview.tscn
## and press F6: the pillars rise, every one but the next to break wearing its purple shield, and the
## lasers run at the middle of the room. Space cuts the next pillar, W cuts a shielded one (refused),
## R raises a new set, Esc closes. No commander, so nothing is damaged and nothing is saved.

const LEVEL_SCENE: PackedScene = preload("res://levels/corridor/level.tscn")

var _room: HazardRoom
var _pillars: PillarSequence
var _sets := 0


func _ready() -> void:
	var level := LEVEL_SCENE.instantiate()
	add_child(level)
	(level.get_node(^"CameraRig/Camera3D") as Camera3D).current = true
	_room = level.get_node(^"HazardRoom") as HazardRoom

	var layer := CanvasLayer.new()
	add_child(layer)
	var label := Label.new()
	label.position = Vector2(16.0, 16.0)
	label.text = "Space: phá trụ kế tiếp    W: chém trụ còn khiên    R: dựng lại    Esc: thoát"
	label.add_theme_color_override(&"font_outline_color", Color.BLACK)
	label.add_theme_constant_override(&"outline_size", 6)
	layer.add_child(label)

	EventBus.state_changed.emit(&"PREP", GameState.wave_state)
	EventBus.hazard_trial_entered.emit(1, [])
	_raise()


func _raise() -> void:
	if _pillars != null:
		_pillars.queue_free()
	_sets += 1
	var rng := RandomNumberGenerator.new()
	rng.seed = _sets
	_pillars = PillarSequence.new()
	_room.add_child(_pillars)
	_pillars.setup(_room.get_enemy_spawns(), null, null, rng)
	_pillars.start()


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	match key.physical_keycode:
		KEY_SPACE:
			_cut(_pillars.next_to_break)
		KEY_W:
			_cut(_pillars.next_to_break + 1)
		KEY_R:
			_raise()
		KEY_ESCAPE:
			get_tree().quit()


func _cut(order: int) -> void:
	var pillar := _pillars.get_pillar(order)
	if pillar != null and pillar.can_be_targeted():
		pillar.cut.emit(pillar)
