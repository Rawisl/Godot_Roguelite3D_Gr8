extends Node3D
## Open photo_mode.tscn with F6 to stage screenshots in the arena.

const ENEMIES: Array[PackedScene] = [
	preload("res://entities/enemy/grunt.tscn"),
	preload("res://entities/enemy/archer.tscn"),
	preload("res://entities/enemy/knight.tscn"),
	preload("res://entities/enemy/rider.tscn"),
	preload("res://entities/enemy/assassin.tscn"),
	preload("res://entities/enemy/captain.tscn"),
	preload("res://entities/enemy/brute.tscn"),
	preload("res://entities/enemy/sniper.tscn"),
	preload("res://entities/enemy/suicide_squad.tscn"),
	preload("res://entities/enemy/undead.tscn"),
	preload("res://entities/enemy/bulwark.tscn"),
	preload("res://entities/enemy/skeletal_centipede.tscn"),
]
const OUTPUT := "user://arena_photos"
const LOOK_SENSITIVITY := 0.0025
const COMMANDER_MODEL := preload("res://contents/assets/characters/fox_commander/fox_commander_model.tscn")
const COMMANDER := preload("res://entities/commander/commander.gd")
const ATTACKS := [
	[&"photo_mode.attack_1", COMMANDER.COMBO_ANIM_CLIPS[0]],
	[&"photo_mode.attack_2", COMMANDER.COMBO_ANIM_CLIPS[1]],
	[&"photo_mode.attack_3", COMMANDER.COMBO_ANIM_CLIPS[2]],
	[&"photo_mode.attack_4", COMMANDER.COMBO_ANIM_CLIPS[3]],
	[&"photo_mode.attack_5", COMMANDER.COMBO_ANIM_CLIPS[4]],
	[&"skill.whirlwind.name", COMMANDER.ANIM_SKILL_SPIN],
	[&"skill.sword_wave.name", COMMANDER.SKILL_CLIPS[&"sword_wave"]["clip"]],
	[&"skill.firebomb.name", COMMANDER.SKILL_CLIPS[&"firebomb"]["clip"]],
	[&"skill.ground_pound.name", COMMANDER.SKILL_CLIPS[&"ground_pound"]["clip"]],
	[&"skill.sky_blade.name", COMMANDER.ANIM_SKY_BLADE],
	[&"photo_mode.dash_1", COMMANDER.DASH_CLIPS[0]],
	[&"photo_mode.dash_2", COMMANDER.DASH_CLIPS[1]],
	[&"photo_mode.dash_3", COMMANDER.DASH_CLIPS[2]],
	[&"photo_mode.rain_summon", COMMANDER.ANIM_RAIN_SUMMON],
	[&"photo_mode.rain_launch", COMMANDER.ANIM_RAIN_LAUNCH],
]

@onready var _camera: Camera3D = $Camera
@onready var _subjects: Node3D = $Subjects
@onready var _interface: CanvasLayer = $Interface
@onready var _picker: OptionButton = %EnemyPicker
@onready var _status: Label = %Status
@export var _ground: Marker3D
@onready var _attack_picker: OptionButton = %AttackPicker
@onready var _attack_time: HSlider = %AttackTime
@onready var _attack_clock: Label = %AttackClock
@onready var _attack_preview: Button = %AttackPreview

var _capturing := false
var _interface_hidden := false
var _commander_model: Node3D
var _commander_animation: AnimationPlayer
var _attack_playing := false


func _ready() -> void:
	_picker.add_item(tr(&"enemy.grunt"))
	_picker.add_item(tr(&"enemy.archer"))
	_picker.add_item(tr(&"enemy.knight"))
	_picker.add_item(tr(&"enemy.rider"))
	_picker.add_item(tr(&"enemy.assassin"))
	_picker.add_item(tr(&"enemy.captain"))
	_picker.add_item(tr(&"enemy.brute"))
	_picker.add_item(tr(&"enemy.sniper"))
	_picker.add_item(tr(&"enemy.suicide_squad"))
	_picker.add_item(tr(&"enemy.undead"))
	_picker.add_item(tr(&"enemy.bulwark"))
	_picker.add_item(tr(&"enemy.skeletal_centipede"))
	for attack in ATTACKS:
		_attack_picker.add_item(tr(attack[0]))
	_attack_picker.item_selected.connect(_select_attack)
	_attack_time.value_changed.connect(_seek_attack)
	_attack_time.drag_started.connect(_hold_attack)
	_attack_preview.pressed.connect(_toggle_attack_preview)
	%SpawnCommander.text = tr(&"photo_mode.spawn_commander")
	%SpawnCommander.pressed.connect(_spawn_commander)
	%Hints.text = tr(&"photo_mode.controls")
	_camera.position = _ground.position + Vector3(11.0, 4.5, -4.0)
	_camera.look_at(_ground.global_position + Vector3(5.0, 0.0, 0.0))
	_camera.make_current()
	_update_status()


func _exit_tree() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	TimeManager.release_pause(TimeManager.REASON_USER)


func _process(delta: float) -> void:
	var horizontal := Vector2(
		float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)),
		float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W))
	)
	var vertical := float(Input.is_physical_key_pressed(KEY_E)) - float(Input.is_physical_key_pressed(KEY_Q))
	var movement := _camera.basis * Vector3(horizontal.x, 0.0, horizontal.y) + Vector3.UP * vertical
	var speed := 24.0 if Input.is_physical_key_pressed(KEY_SHIFT) else 8.0
	var real_delta := delta / Engine.time_scale
	_camera.position += movement.limit_length() * speed * real_delta
	if _attack_playing:
		_attack_time.value = minf(_attack_time.value + real_delta, _attack_time.max_value)
		if _attack_time.value >= _attack_time.max_value:
			_hold_attack()


func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if event.pressed else Input.MOUSE_MODE_VISIBLE
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_camera.rotation.y -= event.screen_relative.x * LOOK_SENSITIVITY
		_camera.rotation.x = clampf(_camera.rotation.x - event.screen_relative.y * LOOK_SENSITIVITY, -1.55, 1.55)


func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	match event.physical_keycode:
		KEY_F:
			_spawn_subject()
		KEY_G:
			_spawn_commander()
		KEY_P:
			if TimeManager.is_paused:
				TimeManager.release_pause(TimeManager.REASON_USER)
			else:
				TimeManager.request_pause(TimeManager.REASON_USER)
				_hold_attack()
			_update_status()
		KEY_R:
			for subject in _subjects.get_children():
				subject.queue_free()
		KEY_H:
			_interface_hidden = not _interface_hidden
			_interface.visible = not _interface_hidden and not _capturing
		KEY_F12:
			_capture()
		_:
			return
	get_viewport().set_input_as_handled()


func _spawn_subject() -> void:
	var subject := ENEMIES[_picker.selected].instantiate() as Enemy
	_place_at_aim(subject)
	_subjects.add_child(subject)
	subject.change_state(Enums.EnemyState.ADVANCE)
	if subject.anim_player != null:
		subject.anim_player.advance(0.0)
	var markers := subject.get_node_or_null("UnitMarkers") as Node3D
	if markers != null:
		markers.hide()


func _place_at_aim(subject: Node3D) -> void:
	var ground_plane := Plane(Vector3.UP, _ground.global_position.y)
	var forward := -_camera.global_basis.z
	var aimed: Variant = ground_plane.intersects_ray(_camera.global_position, forward)
	var location := _ground.global_position
	if aimed != null and _camera.global_position.distance_to(aimed) < 80.0:
		location = aimed
	subject.position = location
	var facing := _camera.global_position - location
	subject.rotation.y = atan2(facing.x, facing.z)


func _spawn_commander() -> void:
	if is_instance_valid(_commander_model):
		_place_at_aim(_commander_model)
		return
	_commander_model = COMMANDER_MODEL.instantiate() as Node3D
	_place_at_aim(_commander_model)
	add_child(_commander_model)
	_commander_animation = _commander_model.get_node("%FoxAnimationPlayer") as AnimationPlayer
	_commander_animation.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	%AttackControls.show()
	_select_attack(_attack_picker.selected)


func _select_attack(index: int) -> void:
	_hold_attack()
	var clip: StringName = ATTACKS[index][1]
	_commander_animation.play(clip)
	_attack_time.set_value_no_signal(0.0)
	_attack_time.max_value = _commander_animation.get_animation(clip).length
	_seek_attack(0.0)


func _seek_attack(seconds: float) -> void:
	_commander_animation.seek(seconds, true, true)
	_attack_clock.text = "%.2f / %.2f s" % [seconds, _attack_time.max_value]


func _toggle_attack_preview() -> void:
	if _attack_playing:
		_hold_attack()
		return
	if is_equal_approx(_attack_time.value, _attack_time.max_value):
		_attack_time.value = 0.0
	_attack_playing = true
	_attack_preview.text = tr(&"photo_mode.hold_attack")


func _hold_attack() -> void:
	_attack_playing = false
	_attack_preview.text = tr(&"photo_mode.play_attack")


func _capture() -> void:
	if _capturing or DisplayServer.get_name() == "headless":
		return
	_capturing = true
	_interface.hide()
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	var folder := ProjectSettings.globalize_path(OUTPUT)
	var result := DirAccess.make_dir_recursive_absolute(folder)
	if result == OK:
		var timestamp := Time.get_datetime_string_from_system().replace(":", "-")
		var path := folder.path_join("arena_%s_%d.png" % [timestamp, int(TimeManager.real_time * 1000.0)])
		result = image.save_png(path)
		if result == OK:
			print(path)
	_status.text = tr(&"photo_mode.saved") if result == OK else error_string(result)
	_capturing = false
	_interface.visible = not _interface_hidden


func _update_status() -> void:
	_status.text = tr(&"photo_mode.frozen") if TimeManager.is_paused else tr(&"photo_mode.running")
