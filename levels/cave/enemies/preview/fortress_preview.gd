extends Node
## Run with F6 to look at the cave's Fortress at each state. Keys 1-5: 100, 75, 50, 25 % and
## destroyed. G swings the gate. V changes the view (field side, quarter side). Changes no save.

const LEVEL := preload("res://levels/cave/cave_level.tscn")
const HP: Array[int] = [100, 75, 50, 25, 0]
const NAMES: Array[String] = ["100%", "75%", "50%", "25%", "Sập"]
## [camera position, what it looks at]
const VIEWS := [
	[Vector3(1.0, 17.0, 17.0), Vector3(-19.0, 1.0, 0.0)],
	[Vector3(-34.0, 8.0, 8.0), Vector3(-19.0, 1.5, 0.0)],
	[Vector3(-8.0, 6.0, -20.0), Vector3(-19.0, 1.0, -13.0)],
]

var _camera := Camera3D.new()
var _label := Label.new()
var _view := 0
var _state := 0
var _open := false
var _swing := 0.0


func _ready() -> void:
	add_child(LEVEL.instantiate())
	_camera.fov = 45.0
	add_child(_camera)
	_camera.make_current()
	var layer := CanvasLayer.new()
	add_child(layer)
	_label.position = Vector2(16.0, 12.0)
	_label.add_theme_font_size_override(&"font_size", 22)
	layer.add_child(_label)
	show_view(0)
	show_state(0)


func show_view(index: int) -> void:
	_view = index % VIEWS.size()
	_camera.position = VIEWS[_view][0]
	_camera.look_at(VIEWS[_view][1])


func show_state(index: int) -> void:
	# A repair only leaves a stage a little above its threshold, so go up from full.
	var fx := get_tree().get_first_node_in_group(&"fortress_damage_fx") as FortressDamageFx
	if index < _state:
		EventBus.fortress_hp_changed.emit(100, 100, 0)
		if fx.stage == FortressDamageFx.FALLEN:
			get_tree().reload_current_scene()
			return
	_state = index
	EventBus.fortress_hp_changed.emit(HP[index], 100, 0)
	_label.text = "Thành: %s    [1-5] mức máu    [G] cổng    [V] góc nhìn" % NAMES[index]


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	if key.keycode >= KEY_1 and key.keycode <= KEY_5:
		show_state(key.keycode - KEY_1)
	elif key.keycode == KEY_G:
		_open = not _open
	elif key.keycode == KEY_V:
		show_view(_view + 1)


func _process(delta: float) -> void:
	var fx := get_tree().get_first_node_in_group(&"fortress_damage_fx") as FortressDamageFx
	if fx == null or fx.gate == null:
		return
	_swing = move_toward(_swing, 1.0 if _open else 0.0, delta / TownGate.SWING_SECONDS)
	fx.gate.open = smoothstep(0.0, 1.0, _swing)
	fx.gate.apply()
