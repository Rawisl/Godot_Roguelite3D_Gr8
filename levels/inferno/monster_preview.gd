extends Node3D
## A bench for the Inferno map's new monster models (open monster_preview.tscn and press F6): all
## of them on dark stone beside a skeleton grunt for scale. Nothing here is part of the game.

const DIR := "res://contents/assets/characters/inferno_monsters/"
const GRUNT := "res://contents/assets/characters/enemy and boss/grunt_model.tscn"
## Front row first: the small ones, so none hides behind a larger one.
const ROWS: Array = [
	["fire_slime", "cinder_spider", "spore_fiend", "cinder_beetle", "magma_crab"],
	["ember_wasp", "ash_wolf", "ember_golem", "crimson_elemental", "flame_elemental"],
	["fire_golem", "lava_elemental", "slag_brute", "basalt_golem", "rock_dragon"],
]
const SPACING := 4.6
const ROW_DEPTH := 7.0
const PITCH := 0.62
const CLIPS: Array[String] = ["idle", "walk", "attack", "death"]
const CLIP_NAMES: Array[String] = ["đứng yên", "đi", "đánh", "chết"]
## A death or attack holds this long before it plays again.
const REPLAY_AFTER := 1.2
const HELP := """XEM QUÁI INFERNO
1  đứng yên    2  đi    3  đánh    4  chết
← →    xem từng con        ↑    xem cả bầy
kéo chuột trái    xoay        lăn chuột    gần / xa"""

var _players: Array[AnimationPlayer] = []
var _holders: Array[Node3D] = []
var _names: Array[String] = []
var _camera: Camera3D
var _title: Label
var _clip := 0
var _focus := -1
var _yaw := 0.0
var _zoom := 1.0
var _replay := 0.0
var _target := Vector3.ZERO
var _distance := 30.0


func _ready() -> void:
	_make_stage()
	for row in ROWS.size():
		for col in ROWS[row].size():
			var key: String = ROWS[row][col]
			var path := DIR + key + ".glb"
			if ResourceLoader.exists(path):
				_add(key, path, Vector3((col - (ROWS[row].size() - 1) * 0.5) * SPACING, 0, -row * ROW_DEPTH))
	var grunt := (load(GRUNT) as PackedScene).instantiate() as Node3D
	grunt.position = Vector3(-3.5 * SPACING, 0, 0)
	add_child(grunt)
	_label("lính xương (để so cỡ)", grunt.position + Vector3(0, 0.1, 1.6))
	_make_text()
	_play(0)
	_frame(-1)
	_camera.position = _wanted_camera()


func _process(delta: float) -> void:
	_camera.position = _camera.position.lerp(_wanted_camera(), 1.0 - exp(-8.0 * delta))
	_camera.look_at(_camera.position - Vector3(0, sin(PITCH), cos(PITCH)))
	if _clip < 2:
		return
	for player in _players:
		if player.is_playing():
			return
	_replay += delta
	if _replay >= REPLAY_AFTER:
		_play(_clip)


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo:
		match key.physical_keycode:
			KEY_1, KEY_2, KEY_3, KEY_4:
				_play(key.physical_keycode - KEY_1)
			KEY_RIGHT:
				_frame(wrapi(_focus + 1, 0, _holders.size()))
			KEY_LEFT:
				_frame(wrapi(_focus - 1, 0, _holders.size()) if _focus >= 0 else _holders.size() - 1)
			KEY_UP:
				_frame(-1)
	var drag := event as InputEventMouseMotion
	if drag != null and drag.button_mask & MOUSE_BUTTON_MASK_LEFT:
		_yaw += drag.relative.x * 0.01
		for i in _holders.size():
			if _focus < 0 or i == _focus:
				_holders[i].rotation.y = _yaw
	var wheel := event as InputEventMouseButton
	if wheel != null and wheel.pressed:
		if wheel.button_index == MOUSE_BUTTON_WHEEL_UP:
			_zoom = maxf(_zoom * 0.9, 0.4)
		elif wheel.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_zoom = minf(_zoom * 1.1, 2.0)


func _add(key: String, path: String, at: Vector3) -> void:
	var holder := Node3D.new()
	holder.position = at
	add_child(holder)
	var model := (load(path) as PackedScene).instantiate()
	holder.add_child(model)
	var player := model.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	_players.append(player)
	_holders.append(holder)
	_names.append(key)
	_label(key, at + Vector3(0, 0.1, 1.9))


func _play(clip: int) -> void:
	_clip = clip
	_replay = 0.0
	for player in _players:
		player.stop()
		player.play(CLIPS[clip], 0.15)
	_retitle()


## Looks at one monster, or at all of them with -1.
func _frame(index: int) -> void:
	_focus = index
	_yaw = 0.0
	_zoom = 1.0
	for holder in _holders:
		holder.rotation.y = 0.0
	if index < 0:
		_target = Vector3(-1.5, 0.0, -ROW_DEPTH * 0.8)
		_distance = 34.0
	else:
		_target = _holders[index].position + Vector3(0, 1.4, 0)
		_distance = 9.0
	_retitle()


func _wanted_camera() -> Vector3:
	return _target + Vector3(0, sin(PITCH), cos(PITCH)) * _distance * _zoom


func _retitle() -> void:
	if _title != null:
		var who := "cả bầy" if _focus < 0 else _names[_focus]
		_title.text = "%s  ·  %s" % [who, CLIP_NAMES[_clip]]


func _label(text: String, at: Vector3) -> void:
	var label := Label3D.new()
	label.text = text
	label.position = at
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.font_size = 40
	label.outline_size = 10
	label.pixel_size = 0.008
	label.modulate = Color(1.0, 0.86, 0.7)
	add_child(label)


func _make_text() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var box := VBoxContainer.new()
	box.position = Vector2(16, 12)
	layer.add_child(box)
	_title = Label.new()
	_title.add_theme_font_size_override(&"font_size", 24)
	box.add_child(_title)
	var help := Label.new()
	help.text = HELP
	box.add_child(help)


func _make_stage() -> void:
	var world := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color(0.07, 0.04, 0.04)
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.8, 0.62, 0.55)
	environment.ambient_light_energy = 0.8
	world.environment = environment
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48, 28, 0)
	sun.light_color = Color(1.0, 0.86, 0.74)
	sun.light_energy = 1.2
	add_child(sun)
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(160, 160)
	ground.mesh = plane
	var stone := StandardMaterial3D.new()
	stone.albedo_color = Color(0.17, 0.13, 0.13)
	stone.roughness = 1.0
	ground.material_override = stone
	add_child(ground)
	_camera = Camera3D.new()
	_camera.fov = 40.0
	add_child(_camera)
	_camera.make_current()
