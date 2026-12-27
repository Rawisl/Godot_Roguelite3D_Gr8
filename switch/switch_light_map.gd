extends Node
## Switch builds only: hides the scenery of the arena that nothing walks into or reads, for the console's small graphics
## chip. The camera of the fight looks straight down on it, so the far mountains and forest are never in the frame, and
## the houses are the town's backdrop. A film (a boss's entrance, an armour break, the end of a run) looks across the
## map with a camera of its own: while one is on, all of it is shown.

const RUN_SCENE := "main.tscn"
const ARENA := ^"LevelHolder/Level/Arena"
## Parts under Arena without a body of their own. The fortress, its gate, the stalls and their fence stay.
const HIDDEN := {
	"ground bits": [^"Terrain/GroundScatter"],
	"mountains": [^"MountainRanges"],
	"forest and meadows": [^"OldForest", ^"RiverMeadows"],
	"houses": [^"FortressQuarter/NorthWard", ^"FortressQuarter/WestWard", ^"FortressQuarter/SouthWard", ^"FortressQuarter/InfillNearGate"],
}

const GROUND := ^"Terrain/Ground"
const GROUND_SHADER := "res://switch/ground/arena_ground_light.gdshader"
const GROUND_MAPS := {&"near_map": "res://switch/ground/arena_ground_near.webp", &"far_map": "res://switch/ground/arena_ground_far.webp"}
## Emitters that stand about unlit most of a run. Each costs time every frame while it is shown, burning or not:
## all of them were 17 ms of a 60 ms frame on the console.
const SLEEPERS: Array[NodePath] = [^"LevelHolder/Level/Arena/FortressDamageFx", ^"LevelHolder/Level/Weather/FogNear"]
const WAKE_EVERY := 0.25

var _emitters: Array[CPUParticles3D] = []
var _last_lit := {}
var _wait := 0.0
var _scene: Node
var _shown := true


func _ready() -> void:
	set_process(false)
	if OS.has_feature("switch"):
		get_tree().scene_changed.connect(_lighten)
		# Never drawn here, and the slowest shader of the arena to compile.
		var list: ShaderWarmupList = ScreenManager.shader_warmup_list
		list.skipped_paths = list.skipped_paths + PackedStringArray(["res://levels/arena_blockout/arena_ground."])
		var of_arena: PackedStringArray = list.map_files.get(&"arena", PackedStringArray())
		of_arena.append("res://switch/ground/arena_")
		list.map_files[&"arena"] = of_arena


## Shows the emitters that burn and hides the ones that have burnt out.
func _process(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = WAKE_EVERY
	var now := Time.get_ticks_msec() / 1000.0
	for emitter in _emitters:
		if not is_instance_valid(emitter):
			continue
		if emitter.emitting:
			_last_lit[emitter] = now
		emitter.visible = emitter.emitting or now - float(_last_lit.get(emitter, -100.0)) < emitter.lifetime * 2.0


func _lighten() -> void:
	_emitters.clear()
	_last_lit.clear()
	set_process(false)
	var scene := get_tree().current_scene
	if scene == null or scene.scene_file_path.get_file() != RUN_SCENE:
		return
	_scene = scene
	_shown = true
	var arena := scene.get_node(ARENA)
	var ground := arena.get_node_or_null(GROUND) as MeshInstance3D
	if ground != null:
		var paint := ShaderMaterial.new()
		paint.shader = load(GROUND_SHADER)
		for map: StringName in GROUND_MAPS:
			paint.set_shader_parameter(map, load(GROUND_MAPS[map]))
		# The scatter reads the rivers, the causeways and the cave off the ground's material.
		var painted := ground.get_active_material(0) as ShaderMaterial
		for uniform: Dictionary in painted.shader.get_shader_uniform_list():
			var value: Variant = painted.get_shader_parameter(uniform["name"])
			if value != null and not value is Texture:
				paint.set_shader_parameter(uniform["name"], value)
		ground.material_override = paint
		# The floor cuts itself into tiles as the level opens (GroundTiles).
		for tile in ground.get_children():
			if tile is MeshInstance3D:
				(tile as MeshInstance3D).material_override = paint
	# In daylight the lamps only tint the wall beside them, and every one is another light on the whole street.
	for lamp: OmniLight3D in arena.find_children("*", "OmniLight3D", true, false):
		lamp.visible = false
	# Shown until the loading screen goes, so the warm-up behind it draws the scenery's shaders too and the first film
	# does not stop for them.
	while ScreenManager.is_fading():
		await get_tree().process_frame
	if not is_instance_valid(scene):
		return
	if not RenderingServer.frame_pre_draw.is_connected(_follow_camera):
		RenderingServer.frame_pre_draw.connect(_follow_camera)
	# The damage effects are built as the level gets ready, a little after the scene is in.
	await get_tree().create_timer(1.0).timeout
	if not is_instance_valid(scene):
		return
	for path in SLEEPERS:
		var node := scene.get_node_or_null(path)
		if node != null:
			_emitters.append_array(node.find_children("*", "CPUParticles3D", true, false))
			if node is CPUParticles3D:
				_emitters.append(node)
	set_process(true)


## Right before each picture is drawn, so the first one of a film has its scenery already.
func _follow_camera() -> void:
	if not is_instance_valid(_scene) or not _scene.is_inside_tree():
		RenderingServer.frame_pre_draw.disconnect(_follow_camera)
		return
	var rig := get_tree().get_first_node_in_group(&"camera_rig") as CameraRig
	if rig == null:
		return
	var film := get_viewport().get_camera_3d() != rig.get_top_down_camera()
	if film == _shown:
		return
	_shown = film
	for part: String in HIDDEN:
		show_part(_scene, part, film)


static func show_part(scene: Node, part: String, on: bool) -> void:
	for path: NodePath in HIDDEN[part]:
		var node := scene.get_node_or_null(NodePath(String(ARENA) + "/" + String(path))) as Node3D
		if node == null:
			push_warning("SwitchLightMap: no %s in the arena" % path)
			continue
		node.visible = on
