extends Node3D
## Standalone trial of the NPC conversation UI: walk up to the shopkeeper and press E.
## 1 / 2 / 3 switch the look of the balloon, C the conversation camera.
## Run this scene on its own (F6); the game never loads it.

const FOX := preload("res://contents/assets/characters/fox_commander/fox_commander_model.tscn")
const KEEPER := preload("res://contents/assets/characters/shopkeeper/shopkeeper.glb")
const KEEPER_SCRIPT := preload("res://levels/menu_room/shopkeeper.gd")
const CHAT := preload("res://tools/dialogue_preview/town_chat.dialogue")
const NPC_NAME := "Cô chủ quán"
const REACH := 2.8
const SPEED := 5.0
## Idle chatter over her head while nobody is talking to her.
const BARKS: Array[String] = [
	"Trà nóng đây, lính gác giảm nửa giá!",
	"Gió hôm nay lạnh thật...",
	"Ai lại để quên cái khiên ở sạp tôi thế này?",
]

var _fox: Node3D
var _fox_anim: AnimationPlayer
var _keeper: Node3D
var _camera := Camera3D.new()
var _keeper_portrait: Camera3D
var _fox_portrait: Camera3D
var _balloon := DialogueBalloon.new()
var _prompt := Label3D.new()
var _bark := Label3D.new()
var _help := Label.new()
var _close_up := true
var _look_at := Vector3.ZERO
var _bark_time := 2.0
var _bark_index := 0


func _ready() -> void:
	_build_town()
	_keeper = KEEPER.instantiate() as Node3D
	_keeper.set_script(KEEPER_SCRIPT)
	_stand(_keeper, 2.1, Vector3(0, 0, -1))
	_fox = FOX.instantiate() as Node3D
	_stand(_fox, 1.9, Vector3(0, 0, 4))
	_fox.rotation.y = PI
	_fox_anim = _fox.find_child("FoxAnimationPlayer", true, false) as AnimationPlayer

	_camera.fov = 45
	add_child(_camera)
	_camera.make_current()
	_look_at = _fox.position
	_camera.position = _fox.position + Vector3(0, 9, 10)
	_camera.look_at(_look_at)

	add_child(_balloon)
	_keeper_portrait = _portrait(NPC_NAME, 1.0)
	_fox_portrait = _portrait("Chỉ huy", 1.6)
	_frame_portraits()
	_balloon.anchor_of = _head_on_screen
	_balloon.closed.connect(_on_closed)

	_label_3d(_prompt, "[E]  Nói chuyện", 44, Color("#ffedb8"), _keeper.position + Vector3(0, 2.7, 0))
	_label_3d(_bark, "", 34, Color("#fbf1d6"), _keeper.position + Vector3(0, 2.7, 0))

	var overlay := CanvasLayer.new()
	add_child(overlay)
	_help.position = Vector2(28, 20)
	_help.add_theme_font_override(&"font", DialogueBalloon.BODY)
	_help.add_theme_font_size_override(&"font_size", 22)
	_help.add_theme_constant_override(&"outline_size", 6)
	_help.add_theme_color_override(&"font_outline_color", Color("#120c07"))
	overlay.add_child(_help)
	_refresh_help()


func _process(delta: float) -> void:
	var talking := _balloon.is_open()
	var move := Vector2.ZERO if talking else Input.get_vector(&"move_left", &"move_right", &"move_up", &"move_down")
	if move != Vector2.ZERO:
		var step := Vector3(move.x, 0, move.y) * SPEED * delta
		_fox.position = (_fox.position + step).clamp(Vector3(-9, 0, 0.2), Vector3(9, 0, 9))
		_fox.rotation.y = lerp_angle(_fox.rotation.y, atan2(move.x, move.y), 12.0 * delta)
	_play(&"move/Running_A" if move != Vector2.ZERO else &"general/Idle_A")

	var near := _fox.position.distance_to(_keeper.position) <= REACH
	var to_fox := _fox.position - _keeper.position
	_keeper.rotation.y = lerp_angle(_keeper.rotation.y, atan2(to_fox.x, to_fox.z) if near or talking else 0.0, 5.0 * delta)
	if talking:
		_fox.rotation.y = lerp_angle(_fox.rotation.y, atan2(-to_fox.x, -to_fox.z), 8.0 * delta)

	_prompt.visible = near and not talking
	_bark_time -= delta
	if _bark_time <= 0.0:
		_bark.text = "" if not _bark.text.is_empty() else BARKS[_bark_index % BARKS.size()]
		if not _bark.text.is_empty():
			_bark_index += 1
		_bark_time = 3.5 if not _bark.text.is_empty() else 4.0
	_bark.visible = not near and not talking
	_move_camera(delta, talking)
	_frame_portraits()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"interact") and _prompt.visible:
		_balloon.start(CHAT)
		return
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	match key.physical_keycode:
		KEY_1, KEY_2, KEY_3:
			_balloon.set_look(key.physical_keycode - KEY_1)
		KEY_C:
			_close_up = not _close_up
		_:
			return
	_refresh_help()


func _on_closed() -> void:
	_bark.text = ""
	_bark_time = 4.0


func _move_camera(delta: float, talking: bool) -> void:
	var target := _fox.position + Vector3(0, 0.5, -0.5)
	var offset := Vector3(0, 9, 10)
	if talking and _close_up:
		var middle := (_fox.position + _keeper.position) * 0.5
		# Looks below the two of them, so they stand clear of the board at the bottom.
		target = middle + Vector3(0, 0.6 if _balloon.look != DialogueBalloon.Look.BUBBLE else 1.6, 0)
		offset = Vector3(3.2, 2.4, 6.4)
	var weight := 1.0 - exp(-5.0 * delta)
	_look_at = _look_at.lerp(target, weight)
	_camera.position = _camera.position.lerp(target + offset, weight)
	_camera.look_at(_look_at)


func _refresh_help() -> void:
	_help.text = "WASD đi  ·  E nói chuyện / tiếp  ·  Esc thoát thoại\n1 2 3 kiểu khung: %s\nC camera cận cảnh khi nói: %s" % [
		DialogueBalloon.LOOK_NAMES[_balloon.look], "BẬT" if _close_up else "TẮT"]


## A second look into the same world, for one speaker's picture. `near` cuts away whatever
## stands between the lens and the face.
func _portrait(speaker: String, near: float) -> Camera3D:
	var view := SubViewport.new()
	view.size = Vector2i(384, 384)
	view.world_3d = get_viewport().find_world_3d()
	add_child(view)
	var camera := Camera3D.new()
	camera.fov = 30
	camera.near = near
	view.add_child(camera)
	camera.make_current()
	_balloon.portraits[speaker] = view.get_texture()
	return camera


## Keeps both lenses in front of the faces while the two turn and walk.
func _frame_portraits() -> void:
	_frame(_keeper_portrait, _keeper, 1.62, 2.0)
	_frame(_fox_portrait, _fox, 1.28, 2.7)


func _frame(camera: Camera3D, model: Node3D, height: float, distance: float) -> void:
	var face := model.position + Vector3(0, height, 0)
	var front := model.global_basis.z.normalized()
	camera.position = face + front.rotated(Vector3.UP, 0.25) * distance + Vector3(0, 0.15, 0)
	camera.look_at(face)


func _keeper_head() -> Vector3:
	return _keeper.position + Vector3(0, 1.75, 0)


func _head_on_screen(speaker: String) -> Vector2:
	var head := _keeper_head() if speaker == NPC_NAME else _fox.position + Vector3(0, 1.7, 0)
	return _camera.unproject_position(head + Vector3(0, 0.55, 0))


func _play(clip: StringName) -> void:
	if _fox_anim.current_animation != clip:
		_fox_anim.play(clip, 0.15)


## Scales a model to the given height and puts its feet on the ground at `at`.
func _stand(model: Node3D, height: float, at: Vector3) -> void:
	add_child(model)
	var bounds := AABB()
	var first := true
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		if not mesh.visible or mesh.mesh == null:
			continue
		var box := model.global_transform.affine_inverse() * mesh.global_transform * mesh.get_aabb()
		bounds = box if first else bounds.merge(box)
		first = false
	var factor := height / maxf(bounds.size.y, 0.01)
	model.scale = Vector3.ONE * factor
	model.position = at + Vector3(0, -bounds.position.y * factor, 0)


func _label_3d(label: Label3D, text: String, font_size: int, color: Color, at: Vector3) -> void:
	label.text = text
	label.font = DialogueBalloon.BODY
	label.font_size = font_size
	label.outline_size = 10
	label.modulate = color
	label.pixel_size = 0.006
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.position = at
	add_child(label)


## A plain stand-in square: paving, a tea stall and a few crates, enough to judge the UI on.
func _build_town() -> void:
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("#2a3040")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("#8a86a0")
	environment.ambient_light_energy = 0.7
	var world := WorldEnvironment.new()
	world.environment = environment
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48, 28, 0)
	sun.light_color = Color("#ffd9a8")
	sun.shadow_enabled = true
	add_child(sun)

	_block(Vector3(40, 0.2, 30), Vector3(0, -0.1, 0), Color("#5d574f"))
	for x in [-2.0, 2.0]:
		for z in [-2.2, -0.4]:
			_block(Vector3(0.18, 3.0, 0.18), Vector3(x, 1.5, z), Color("#62432e"))
	for i in 6:
		_block(Vector3(0.75, 0.12, 2.3), Vector3(-1.875 + i * 0.75, 3.05, -1.3),
				Color("#8a3b2c") if i % 2 == 0 else Color("#d8c396"))
	_block(Vector3(3.6, 0.9, 0.5), Vector3(0, 0.45, -2.0), Color("#7a5335"))
	for spot: Vector3 in [Vector3(-3.2, 0.4, -1.4), Vector3(-3.9, 0.4, -0.6), Vector3(3.3, 0.4, -1.6),
			Vector3(-3.4, 1.2, -1.3)]:
		_block(Vector3(0.8, 0.8, 0.8), spot, Color("#906747"))
	_block(Vector3(20, 3.4, 0.8), Vector3(0, 1.7, -6.0), Color("#6f6a66"))


func _block(size: Vector3, at: Vector3, color: Color) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 1.0
	mesh.material = material
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.position = at
	add_child(instance)
