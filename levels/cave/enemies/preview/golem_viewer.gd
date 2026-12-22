extends Node3D
## The ice golem up close, with the fox beside it for size. Run this scene with F6. Drag to turn
## the view, scroll to come closer; the buttons play each clip, crack its armour or slow it down.

const GOLEM := preload("res://levels/cave/enemies/units/ice_golem.tscn")
const FOX := preload("res://contents/assets/characters/fox_commander/fox_commander_model.tscn")
## Button -> clip.
const CLIPS: Array = [
	["Đứng", &"general/Idle_A"], ["Đi", &"move/Walking_A"], ["Đập hai tay", &"golem/Slam"],
	["Quét tay", &"golem/Sweep"], ["Ném băng", &"golem/Throw"], ["Gai băng ba vòng", &"golem/Erupt"],
	["Vỡ giáp", &"golem/Break"], ["Trúng đòn", &"general/Hit_B"], ["Choáng", &"golem/Stun"],
	["Chết", &"general/Death_A"],
]
const SLOW := 0.3
## Seconds a finished clip holds its last pose before it plays again.
const HOLD := 0.8

var _camera := Camera3D.new()
var _golem: Node3D
var _player: AnimationPlayer
var _clip: StringName = &"general/Idle_A"
var _yaw := 0.35
var _pitch := 0.22
var _distance := 11.0
var _turning := false
var _slow := false
var _cracked := false
var _held := 0.0


func _ready() -> void:
	_build_stage()
	var unit := GOLEM.instantiate()
	_golem = unit.get_node(^"Model") as Node3D
	unit.remove_child(_golem)
	for child in _golem.find_children("*", "", true, false):
		child.owner = null
	unit.free()
	add_child(_golem)
	_player = _golem.find_child("AnimationPlayer", true, false) as AnimationPlayer
	var fox := FOX.instantiate() as Node3D
	add_child(fox)
	fox.position = Vector3(3.0, 0.0, 0.8)
	_build_ui()
	_play(_clip)
	_aim()


func _build_stage() -> void:
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.background_mode = Environment.BG_COLOR
	world.environment.background_color = Color("3a3c58")
	world.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world.environment.ambient_light_color = Color("7f8fb4")
	world.environment.ambient_light_energy = 0.75
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40, -30, 0)
	sun.shadow_enabled = true
	add_child(sun)
	var floor_mesh := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(60, 60)
	floor_mesh.mesh = plane
	var ground := StandardMaterial3D.new()
	ground.albedo_color = Color("34374f")
	ground.roughness = 1.0
	floor_mesh.material_override = ground
	add_child(floor_mesh)
	_camera.fov = 30.0
	add_child(_camera)


func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var panel := PanelContainer.new()
	panel.position = Vector2(12, 12)
	layer.add_child(panel)
	var list := VBoxContainer.new()
	panel.add_child(list)
	for row: Array in CLIPS:
		_button(list, row[0], _play.bind(row[1]))
	list.add_child(HSeparator.new())
	_button(list, "Sáng vỡ giáp (B)", _crack)
	_button(list, "Quay chậm (S)", _toggle_slow)


func _button(list: VBoxContainer, text: String, pressed: Callable) -> void:
	var button := Button.new()
	button.text = text
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(pressed)
	list.add_child(button)


func _play(clip: StringName) -> void:
	_clip = clip
	_held = 0.0
	if _player != null:
		_player.stop()
		_player.play(clip)
		_player.speed_scale = SLOW if _slow else 1.0


func _crack() -> void:
	_cracked = not _cracked
	_golem.get_node(^"Look").call(&"blaze", _cracked)


func _toggle_slow() -> void:
	_slow = not _slow
	if _player != null:
		_player.speed_scale = SLOW if _slow else 1.0


func _process(delta: float) -> void:
	if _player == null or _player.is_playing():
		return
	_held += delta
	if _held >= HOLD:
		_play(_clip)


func _aim() -> void:
	var middle := Vector3(0.5, 1.8, 0.0)
	var away := Vector3(sin(_yaw) * cos(_pitch), sin(_pitch), cos(_yaw) * cos(_pitch))
	_camera.look_at_from_position(middle + away * _distance, middle)


func _unhandled_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button != null:
		if button.button_index == MOUSE_BUTTON_LEFT:
			_turning = button.pressed
		elif button.pressed and button.button_index == MOUSE_BUTTON_WHEEL_UP:
			_distance = maxf(6.0, _distance - 1.0)
		elif button.pressed and button.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_distance = minf(30.0, _distance + 1.0)
		_aim()
	var motion := event as InputEventMouseMotion
	if motion != null and _turning:
		_yaw -= motion.relative.x * 0.008
		_pitch = clampf(_pitch + motion.relative.y * 0.006, -0.05, 1.2)
		_aim()
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo:
		if key.keycode == KEY_B:
			_crack()
		elif key.keycode == KEY_S:
			_toggle_slow()
