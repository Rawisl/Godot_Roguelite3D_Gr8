extends Node3D
## Test scene for the weather, apart from the game: the arena with a fox to walk around, a
## third-person or top-down camera, and buttons to switch the weather, the view and the particle
## limit. Nothing here runs in the game.
##   WASD: walk the fox
##   right mouse drag: turn the third-person camera, mouse wheel: zoom it

const FOX := preload("res://contents/assets/characters/fox_commander/fox_commander_model.tscn")
const GRUNT := preload("res://entities/enemy/grunt.tscn")

## Where the fox starts, on the lane in front of the gate.
@export var start := Vector3(-8.8, 0.0, 0.8)
@export var walk_speed := 6.0
@export var orbit_sensitivity := 0.3

@onready var _weather := $Weather as WeatherController

var _fox: Node3D
## The level's own top-down camera, the one in use when the scene starts.
var _top_camera: Camera3D
var _camera: Camera3D
var _yaw := 90.0
var _pitch := -14.0
var _distance := 6.0
var _third := true
var _instant: CheckBox
var _info: Label


func _ready() -> void:
	_top_camera = get_viewport().get_camera_3d()
	_fox = FOX.instantiate() as Node3D
	add_child(_fox)
	_fox.global_position = start
	_fox.add_to_group(&"commander")
	_camera = Camera3D.new()
	_camera.fov = 70.0
	add_child(_camera)
	_build_ui()
	_set_view(true)
	_weather.hazards.always_on = true


func _process(delta: float) -> void:
	_walk(delta)
	if _third:
		var turn := Basis.from_euler(Vector3(deg_to_rad(_pitch), deg_to_rad(_yaw), 0.0))
		var pivot := _fox.global_position + Vector3.UP * 1.6
		_camera.global_position = pivot + turn * Vector3(0.0, 0.0, _distance)
		_camera.look_at(pivot, Vector3.UP)
	_info.text = "FPS %d\nThời tiết: %s\nGiới hạn hạt: %d\nTấm sương: %d" % [
			Engine.get_frames_per_second(), _weather.current, ParticleBudget.limit,
			_weather.fog_slices.get_sheet_count()]


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
		var motion := event as InputEventMouseMotion
		_yaw -= motion.relative.x * orbit_sensitivity
		_pitch = clampf(_pitch - motion.relative.y * orbit_sensitivity, -70.0, 10.0)
	elif event is InputEventMouseButton and event.pressed:
		var button := event as InputEventMouseButton
		if button.button_index == MOUSE_BUTTON_WHEEL_UP:
			_distance = maxf(_distance - 0.5, 3.0)
		elif button.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_distance = minf(_distance + 0.5, 14.0)


func _walk(delta: float) -> void:
	var input := Vector2(
			Input.get_action_strength(&"move_right") - Input.get_action_strength(&"move_left"),
			Input.get_action_strength(&"move_down") - Input.get_action_strength(&"move_up"))
	if input.length() < 0.01:
		return
	var view := get_viewport().get_camera_3d()
	var forward := -view.global_basis.z
	forward.y = 0.0
	forward = forward.normalized()
	var right := forward.cross(Vector3.UP)
	var move := (right * input.x - forward * input.y).normalized()
	_fox.global_position += move * walk_speed * delta
	_fox.look_at(_fox.global_position - move, Vector3.UP)


func _set_view(third: bool) -> void:
	_third = third
	_weather.view_override = 2 if third else 1
	(_camera if third else _top_camera).make_current()


func _build_ui() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 10
	add_child(layer)
	var panel := PanelContainer.new()
	panel.position = Vector2(12, 12)
	layer.add_child(panel)
	var box := VBoxContainer.new()
	panel.add_child(box)
	_add_title(box, "Thời tiết")
	var ids: Array[StringName] = [WeatherController.CLEAR]
	for data in _weather.weathers:
		ids.append(data.id)
	for id in ids:
		_add_button(box, tr("weather.%s" % id),
				func() -> void: _weather.set_weather(id, _instant.button_pressed))
	_instant = CheckBox.new()
	_instant.text = "Đổi ngay, không chuyển dần"
	box.add_child(_instant)
	_add_title(box, "Hiểm họa")
	_add_button(box, "Sét đánh ngay", func() -> void: _weather.hazards.strike_now())
	_add_button(box, "Gọi lốc", func() -> void: _weather.hazards.tornado_now())
	_add_button(box, "Làm mù", func() -> void: EventBus.commander_blinded.emit(2.5))
	_add_button(box, "Lính bộ gần và xa", _spawn_grunts)
	_add_title(box, "Góc nhìn")
	_add_button(box, "Góc nhìn thứ ba", func() -> void: _set_view(true))
	_add_button(box, "Top-down", func() -> void: _set_view(false))
	_add_title(box, "Giới hạn hạt")
	for limit in QualitySettings.PARTICLE_LIMITS:
		_add_button(box, str(limit), func() -> void: ParticleBudget.limit = limit)
	_info = Label.new()
	box.add_child(_info)


## Grunts standing still round the fox, to look at the fog and the aura.
func _spawn_grunts() -> void:
	for distance: float in [5.0, 9.0, 18.0, 24.0]:
		var grunt := GRUNT.instantiate() as Enemy
		add_child(grunt)
		grunt.global_position = _fox.global_position + Vector3(distance, 0.0, 0.0)
		grunt.set_physics_process(false)


func _add_title(box: VBoxContainer, text: String) -> void:
	var label := Label.new()
	label.text = text
	box.add_child(label)


func _add_button(box: VBoxContainer, text: String, pressed: Callable) -> void:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(pressed)
	box.add_child(button)
