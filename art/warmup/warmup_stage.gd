class_name WarmupStage
extends Node3D
## Draws a ShaderWarmupList at boot, under the boot screen, in the light the run uses: the arena's
## environment (fog, sky, tonemap) and the run level's sun with its shadow setup and the shadow
## quality row, seen through a camera like the run's. WebGL compiles a shader for the lights,
## shadows and environment it is drawn in, so a plain boot screen would compile the wrong versions.
## The scenes are read without being built: only the few nodes copied here are made. Frees itself
## once the warm-up has drawn.

signal finished

## The run level: its sun and camera are copied.
const LEVEL_SCENE := "res://levels/arena/arena_level.tscn"
## The arena the run level loads: its environment is the one the run shows.
const ARENA_SCENE := "res://levels/arena_blockout/arena_blockout.tscn"

var list: ShaderWarmupList


func _ready() -> void:
	var level := load(LEVEL_SCENE) as PackedScene
	var arena := load(ARENA_SCENE) as PackedScene
	var environment := WorldEnvironment.new()
	environment.environment = node_properties(arena, &"Environment").get(&"environment") as Environment
	add_child(environment)
	var sun := DirectionalLight3D.new()
	_apply(sun, node_properties(level, &"DirectionalLight3D"))
	add_child(sun)
	QualitySettings.apply_shadows(self)
	var camera := Camera3D.new()
	_apply(camera, node_properties(level, &"Camera3D"))
	add_child(camera)
	camera.make_current()
	var warmup := ShaderWarmup.new()
	warmup.list = list
	add_child(warmup)
	await warmup.finished
	finished.emit()
	queue_free()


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
