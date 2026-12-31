class_name WarmupStage
extends Node3D
## Draws a ShaderWarmupList at boot, under the boot screen, in the light the run uses: the arena's
## environment (fog, sky, tonemap) and the run level's sun with its shadow setup and the shadow
## quality row, seen through a camera like the run's. WebGL compiles a shader for the lights,
## shadows and environment it is drawn in, so a plain boot screen would compile the wrong versions.
## The scenes are read without being built: only the few nodes copied here are made. Frees itself
## once the warm-up has drawn.

signal finished
## A batch of the list was drawn; see ShaderWarmup.progress.
signal progress(done: int, total: int)

## The run level: its sun and camera are copied.
const LEVEL_SCENE := "res://levels/arena/arena_level.tscn"
## The arena the run level loads: its environment is the one the run shows.
const ARENA_SCENE := "res://levels/arena_blockout/arena_blockout.tscn"
## The run level's cap on the sun's shadow distance (SHADOW_MAX_DISTANCE in arena_level.gd).
const SHADOW_MAX_DISTANCE := 60.0

var list: ShaderWarmupList
## Items drawn in each batch; 0 draws all in one. See ShaderWarmup.items_per_frame.
var items_per_frame := 0
## See ShaderWarmup.grows.
var grows := false
var slice_boot_work := false
## See ShaderWarmup.covered.
var covered := true
## See ShaderWarmup.hidden_view.
var hidden_view := false


func _boot_scene(path: String) -> PackedScene:
	if ResourceLoader.load_threaded_request(path, "PackedScene") != OK:
		return load(path) as PackedScene
	while ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		await get_tree().process_frame
	return ResourceLoader.load_threaded_get(path) as PackedScene


func _ready() -> void:
	var level := await _boot_scene(LEVEL_SCENE) if slice_boot_work else load(LEVEL_SCENE) as PackedScene
	var arena := await _boot_scene(ARENA_SCENE) if slice_boot_work else load(ARENA_SCENE) as PackedScene
	var environment := WorldEnvironment.new()
	environment.environment = node_properties(arena, &"Environment").get(&"environment") as Environment
	add_child(environment)
	var sun := DirectionalLight3D.new()
	_apply(sun, node_properties(level, &"DirectionalLight3D"))
	_match_arena_sun(sun, node_properties(arena, &"Sun"))
	add_child(sun)
	QualitySettings.apply_shadows(self)
	var camera := Camera3D.new()
	_apply(camera, node_properties(level, &"Camera3D"))
	add_child(camera)
	camera.make_current()
	var warmup := ShaderWarmup.new()
	warmup.list = list
	warmup.items_per_frame = items_per_frame
	warmup.grows = grows
	warmup.slice_boot_work = slice_boot_work
	warmup.covered = covered
	warmup.hidden_view = hidden_view
	warmup.progress.connect(progress.emit)
	add_child(warmup)
	await warmup.finished
	finished.emit()
	queue_free()


## The run level copies the arena sun's shadow setup onto its own sun when it opens (arena_level.gd):
## the same here. The cascade count is a shader version of its own, so a boot warm-up lit with the
## level's stored four cascades compiled every lit shader again in the run, which uses two.
static func _match_arena_sun(sun: DirectionalLight3D, arena_sun: Dictionary) -> void:
	if arena_sun.has(&"directional_shadow_mode"):
		sun.directional_shadow_mode = arena_sun[&"directional_shadow_mode"]
	if arena_sun.has(&"directional_shadow_max_distance"):
		sun.directional_shadow_max_distance = minf(arena_sun[&"directional_shadow_max_distance"],
				SHADOW_MAX_DISTANCE)


## The stored properties of the first node called node_name in a packed scene, without building it.
static func node_properties(packed: PackedScene, node_name: StringName) -> Dictionary:
	var found := {}
	if packed == null:
		return found
	var state := packed.get_state()
	for i in state.get_node_count():
		if state.get_node_name(i) != node_name:
			continue
		for p in state.get_node_property_count(i):
			found[state.get_node_property_name(i, p)] = state.get_node_property_value(i, p)
		break
	return found


## Copies stored properties onto a node, leaving out the ones that only make sense in its scene.
static func _apply(node: Node, properties: Dictionary) -> void:
	for key: StringName in properties:
		if key in [&"script", &"unique_name_in_owner"] or properties[key] is NodePath:
			continue
		node.set(key, properties[key])
