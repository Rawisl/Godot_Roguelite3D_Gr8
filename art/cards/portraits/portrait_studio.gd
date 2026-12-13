extends Node
## Renders the portrait of every enemy and boss for the wave cards, from the same model scenes the
## game uses, with one camera and one set of lights. Run this scene (F6) to render them again; the
## PNGs land next to it with a transparent background. Nothing here runs in the game.

## Card id and model scene of each portrait.
const MODELS := {
	&"grunt": "res://contents/assets/characters/enemy and boss/grunt_model.tscn",
	&"archer": "res://contents/assets/characters/enemy and boss/archer_model.tscn",
	&"brute": "res://contents/assets/characters/enemy and boss/brute_model.tscn",
	&"assassin": "res://contents/assets/characters/enemy and boss/assassin_model.tscn",
	&"captain": "res://contents/assets/characters/enemy and boss/captain_model.tscn",
	&"knight": "res://contents/assets/characters/enemy and boss/knight_model.tscn",
	&"rider": "res://contents/assets/characters/enemy and boss/rider/rider_model.tscn",
	&"sniper": "res://contents/assets/characters/enemy and boss/sniper_model.tscn",
	&"suicide_squad": "res://contents/assets/characters/enemy and boss/suicide_squad_model.tscn",
	&"undead": "res://contents/assets/characters/enemy and boss/undead_model.tscn",
	&"bulwark": "res://contents/assets/characters/enemy and boss/boss_bulwark_model.tscn",
	&"skeletal_centipede":
			"res://contents/assets/characters/enemy and boss/skeletal_centipede/skeletal_centipede_model.tscn",
	&"necromancer": "res://entities/enemy/necromancer/necromancer_model.tscn",
}
## Share of the model's height shown, from the top: a bust rather than the whole body.
const DEFAULT_CROP := 0.45
## Models whose shape needs another framing (the share of height shown, from the top).
const CROP := {&"rider": 0.7, &"skeletal_centipede": 0.8, &"bulwark": 0.6}
## Per model, to fix a portrait by hand:
## ZOOM above 1 makes the model bigger in the picture, below 1 smaller.
const ZOOM := {&"rider": 1.25, &"skeletal_centipede": 1.1, &"bulwark": 1.55, &"sniper": 0.8, &"necromancer": 0.75}
## RAISE moves the model up in the picture (negative moves it down), as a share of the picture's
## height: 0.1 lifts it by a tenth.
## SHIFT moves the model right in the picture (negative moves it left), as a share of the
## picture's width.
const SHIFT := {&"skeletal_centipede": -0.3}
const RAISE := {&"brute": 0.3, &"captain": 0.3, &"knight": 0.3, &"assassin": 0.3, &"rider": 0.08, &"bulwark": 0.2, &"sniper": 0.3, &"undead": 0.1, &"suicide_squad": 0.1, &"necromancer": 0.1}
## Turn of the model towards the camera, in degrees, so it stands three-quarters on.
const TURN := 28.0
const OUT_DIR := "res://art/cards/portraits/"

## Pixel size of a portrait: three times the picture window on the enemy card (156 × 136).
@export var size := Vector2i(468, 408)
## Seconds into the idle animation where the pose is taken.
@export var pose_time := 0.4

var _viewport: SubViewport
var _camera: Camera3D
var _stage: Node3D


func _ready() -> void:
	_build_studio()
	for id: StringName in MODELS:
		await _render(id, MODELS[id])
	print("Portraits done: %d" % MODELS.size())
	get_tree().quit()


func _build_studio() -> void:
	_viewport = SubViewport.new()
	_viewport.size = size
	_viewport.transparent_bg = true
	_viewport.own_world_3d = true
	_viewport.msaa_3d = Viewport.MSAA_4X
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_viewport)
	var environment := Environment.new()
	environment.background_mode = Environment.BG_CLEAR_COLOR
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.62, 0.6, 0.66)
	environment.ambient_light_energy = 0.9
	var world := WorldEnvironment.new()
	world.environment = environment
	_viewport.add_child(world)
	# Key light from the front left, a cool fill from the right, a warm rim from behind.
	_light(Vector3(-40, -35, 0), 1.0, Color(1.0, 0.95, 0.88), true)
	_light(Vector3(-15, 55, 0), 0.35, Color(0.75, 0.82, 1.0), false)
	_light(Vector3(-25, 165, 0), 0.9, Color(1.0, 0.82, 0.6), false)
	_camera = Camera3D.new()
	_camera.fov = 30.0
	_viewport.add_child(_camera)
	_stage = Node3D.new()
	_viewport.add_child(_stage)


func _light(rotation_deg: Vector3, energy: float, color: Color, shadow: bool) -> void:
	var light := DirectionalLight3D.new()
	light.rotation_degrees = rotation_deg
	light.light_energy = energy
	light.light_color = color
	light.shadow_enabled = shadow
	_viewport.add_child(light)


func _render(id: StringName, path: String) -> void:
	var model := (load(path) as PackedScene).instantiate() as Node3D
	_stage.add_child(model)
	model.rotation_degrees.y = TURN
	_pose(model)
	await get_tree().process_frame
	var box := _bounds(model)
	_frame(box, CROP.get(id, DEFAULT_CROP), ZOOM.get(id, 1.0), RAISE.get(id, 0.0),
			SHIFT.get(id, 0.0))
	for i in 4:
		await RenderingServer.frame_post_draw
	var image := _viewport.get_texture().get_image()
	image.save_png(OUT_DIR + String(id) + ".png")
	print("Portrait %s" % id)
	model.queue_free()
	await get_tree().process_frame


## Holds the model still in its idle pose.
func _pose(model: Node) -> void:
	var player := model.find_children("*", "AnimationPlayer", true, false)
	if player.is_empty():
		return
	var animations := player[0] as AnimationPlayer
	var pick := ""
	for name in animations.get_animation_list():
		if name.to_lower().contains("idle"):
			pick = name
			break
	if pick == "":
		return
	animations.play(pick)
	animations.seek(pose_time, true)
	animations.pause()


## World bounds of every visible mesh of the model.
func _bounds(model: Node3D) -> AABB:
	var box := AABB()
	var first := true
	for node in model.find_children("*", "VisualInstance3D", true, false):
		var visual := node as VisualInstance3D
		if not visual.is_visible_in_tree() or visual is Light3D:
			continue
		var part := visual.global_transform * visual.get_aabb()
		box = part if first else box.merge(part)
		first = false
	return box


## Points the camera at the top `crop` share of the box and backs off until it fits the frame,
## then applies the model's own zoom and raise.
func _frame(box: AABB, crop: float, zoom: float, raise: float, shift: float) -> void:
	var top := box.position.y + box.size.y
	var shown := box.size.y * crop
	# A little room above the head, so horns and hats stay inside the frame.
	var centre := Vector3(box.get_center().x, top - shown * 0.44, box.get_center().z)
	var half_v := tan(deg_to_rad(_camera.fov) * 0.5)
	# Fit the height; weapons held out to the side may run past the frame, as in a bust.
	var distance := (shown * 0.5 * 1.12 / half_v + box.size.z * 0.35) / zoom
	# Lowering the camera and its aim together lifts the model in the picture.
	var visible_height := 2.0 * (distance - box.size.z * 0.35) * half_v
	centre.y -= raise * visible_height
	# The camera looks along -Z, so moving it and its aim along -X moves the model right.
	centre.x -= shift * visible_height * float(size.x) / size.y
	_camera.look_at_from_position(centre + Vector3(0, shown * 0.08, distance), centre, Vector3.UP)
