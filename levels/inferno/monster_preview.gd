extends Node3D
## A bench for the Inferno map's new monster models (open monster_preview.tscn and press F6): all
## of them on dark stone beside a skeleton grunt for scale. tools/inferno/boss_preview.tscn is the
## same bench showing the six bosses' draft shapes instead. Nothing here is part of the game.

const DIR := "res://contents/assets/characters/inferno_monsters/"
const DRAFTS := "res://tools/inferno/boss_drafts/"
const GRUNT := "res://contents/assets/characters/enemy and boss/grunt_model.tscn"
## Front row first: the small ones, so none hides behind a larger one.
const ROWS: Array = [
	["fire_slime", "cinder_spider", "spore_fiend", "cinder_beetle", "magma_crab"],
	["ember_wasp", "ash_wolf", "ember_golem", "crimson_elemental", "flame_elemental"],
	["fire_golem", "lava_elemental", "slag_brute", "basalt_golem", "rock_dragon", "forge_knight"],
]
## The bosses in wave order, the first five in the front two rows and the last one's three phases,
## left to right, in the back one. The drafts are tools/art/boss_drafts.py's, with their basic
## clips; the dragon's first phase is its model as it is.
const BOSS_AT := {
	"vac_lua": Vector3(-9, 0, 0), "hoa_son": Vector3(-3, 0, 0),
	"thiet_quyen": Vector3(3.5, 0, 0), "xich_kiem": Vector3(10, 0, 0),
	"tan_ky": Vector3(0, 0, -9),
	"rock_dragon": Vector3(-8.5, 0, -18), "viem_long_p2": Vector3(0, 0, -18), "viem_long": Vector3(8.5, 0, -18),
}
const BOSS_NAMES := {
	"vac_lua": "Wave 5 · Vạc Lửa", "hoa_son": "Wave 10 · Hỏa Sơn",
	"thiet_quyen": "Wave 15 · Thiết Quyền", "xich_kiem": "Wave 20 · Xích Kiếm",
	"tan_ky": "Wave 25 · Tàn Kỳ", "rock_dragon": "Wave 30 · Viêm Long, phase 1",
	"viem_long_p2": "Wave 30 · Viêm Long, phase 2", "viem_long": "Wave 30 · Viêm Long, phase 3",
}
const BOSS_HELP := """XEM BOSS INFERNO (bản nháp: hoạt ảnh, chưa có chiêu trong trận)
1  đứng yên    2  đi    3  đánh    4  chết    5  trúng đòn (chớp trắng như trong game)
Rồng phase 1, 2:  6  phun lửa (chưa có lửa)    7  gầm    8  cất cánh    9  bay tới    0  sà xuống vồ    -  hạ cánh
← →    xem từng con        ↑    xem cả sáu
kéo chuột trái    xoay        lăn chuột    gần / xa"""
const SPACING := 4.6
const ROW_DEPTH := 7.0
const PITCH := 0.62
## The last six are for a dragon that flies (phases 1 and 2); a model without one stands idle instead.
const CLIPS: Array[String] = ["idle", "walk", "attack", "death", "hit", "breath", "roar", "takeoff", "fly",
	"swoop", "land"]
const CLIP_NAMES: Array[String] = ["đứng yên", "đi", "đánh", "chết", "trúng đòn", "phun lửa", "gầm", "cất cánh",
	"bay tới", "sà xuống vồ", "hạ cánh"]
## The key that plays each clip, in the order of CLIPS.
const CLIP_KEYS: Array[Key] = [KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8, KEY_9, KEY_0, KEY_MINUS]
## What a clip leads into.
const THEN := {"takeoff": "hover", "swoop": "hover", "land": "idle"}
## The game's own answer to a hit (art/vfx/hit_reaction_manager.gd): white, and a held pose.
const HIT_FLASH: Material = preload("res://art/materials/hit_flash.tres")
const FLASH_TIME := 0.1
const FREEZE_TIME := 0.05
## A death or attack holds this long before it plays again.
const REPLAY_AFTER := 1.2
const HELP := """XEM QUÁI INFERNO
1  đứng yên    2  đi    3  đánh    4  chết    5  trúng đòn
← →    xem từng con        ↑    xem cả bầy
kéo chuột trái    xoay        lăn chuột    gần / xa"""

@export var bosses := false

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
	var places := {}
	if bosses:
		places = BOSS_AT
	else:
		for row in ROWS.size():
			for col in ROWS[row].size():
				places[ROWS[row][col]] = Vector3((col - (ROWS[row].size() - 1) * 0.5) * SPACING, 0, -row * ROW_DEPTH)
	for key: String in places:
		var path := DIR + key + ".glb"
		if bosses and ResourceLoader.exists(DRAFTS + key + ".glb"):
			path = DRAFTS + key + ".glb"
		if ResourceLoader.exists(path):
			_add(key, path, places[key])
	var grunt := (load(GRUNT) as PackedScene).instantiate() as Node3D
	grunt.position = Vector3(-13.5 if bosses else -3.5 * SPACING, 0, 0)
	add_child(grunt)
	_label("lính xương (để so cỡ)", grunt.position + Vector3(0, 0.1, 1.6))
	_make_text()
	_play(0)
	_frame(-1)
	_camera.position = _wanted_camera()


func _process(delta: float) -> void:
	_camera.position = _camera.position.lerp(_wanted_camera(), 1.0 - exp(-8.0 * delta))
	_camera.look_at(_camera.position - Vector3(0, sin(PITCH), cos(PITCH)))
	if CLIPS[_clip] in ["idle", "walk", "fly"]:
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
		if CLIP_KEYS.has(key.physical_keycode):
			_play(CLIP_KEYS.find(key.physical_keycode))
		match key.physical_keycode:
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
	# A look still being tried has no clips: it only stands there.
	for player in model.find_children("*", "AnimationPlayer", true, false):
		_players.append(player as AnimationPlayer)
	_holders.append(holder)
	var shown: String = BOSS_NAMES.get(key, key) if bosses else key
	_names.append(shown)
	_label(shown, at + Vector3(0, 0.1, 2.4 if bosses else 1.9))


func _play(clip: int) -> void:
	_clip = clip
	_replay = 0.0
	for player in _players:
		var wanted := CLIPS[clip] if player.has_animation(CLIPS[clip]) else "idle"
		player.stop()
		player.clear_queue()
		if player.has_animation(wanted):
			player.play(wanted, 0.15)
			if THEN.has(wanted):
				player.queue(THEN[wanted])
	if CLIPS[clip] == "hit":
		_show_blow()
	_retitle()


## The flash and the held pose a hit gets in the game, on every model at once.
func _show_blow() -> void:
	var meshes: Array = []
	for holder in _holders:
		meshes.append_array(holder.find_children("*", "GeometryInstance3D", true, false).filter(
				func(node: Node) -> bool: return not node is Label3D))
	for mesh: GeometryInstance3D in meshes:
		mesh.material_overlay = HIT_FLASH
	for player in _players:
		player.speed_scale = 0.0
	await get_tree().create_timer(FREEZE_TIME).timeout
	for player in _players:
		player.speed_scale = 1.0
	await get_tree().create_timer(FLASH_TIME - FREEZE_TIME).timeout
	for mesh: GeometryInstance3D in meshes:
		mesh.material_overlay = null


## Looks at one monster, or at all of them with -1.
func _frame(index: int) -> void:
	_focus = index
	_yaw = 0.0
	_zoom = 1.0
	for holder in _holders:
		holder.rotation.y = 0.0
	if index < 0:
		_target = Vector3(-0.5, 0.0, -7.5 if bosses else -ROW_DEPTH * 0.8)
		_distance = 40.0 if bosses else 34.0
	else:
		_target = _holders[index].position + Vector3(0, 2.2 if bosses else 1.4, 0)
		_distance = 12.0 if bosses else 9.0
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
	help.text = BOSS_HELP if bosses else HELP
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
