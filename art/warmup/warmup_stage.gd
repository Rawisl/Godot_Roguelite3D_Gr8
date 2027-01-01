class_name WarmupStage
extends Node3D
## Draws a ShaderWarmupList at boot, under the boot screen, in the light the run uses: the arena's
## environment (fog, sky, tonemap) and the run level's sun with its shadow setup and the shadow
## quality row, seen through a camera like the run's. WebGL compiles a shader for the lights,
## shadows and environment it is drawn in, so a plain boot screen would compile the wrong versions.
## That light is a scene of its own (LIGHT_SCENE), kept equal to the arena's by tests/test_shader_warmup: the
## web's first download holds no map (LevelPacks). Frees itself once the warm-up has drawn.

signal finished
## A batch of the list was drawn; see ShaderWarmup.progress.
signal progress(done: int, total: int)

const LIGHT_SCENE := "res://art/warmup/run_light.tscn"

var list: ShaderWarmupList
## Items drawn in each batch; 0 draws all in one. See ShaderWarmup.items_per_frame.
var items_per_frame := 0
## See ShaderWarmup.grows.
var grows := false
## See ShaderWarmup.gentle.
var gentle := false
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
	if gentle:
		await ShaderWarmup.rested(get_tree())
	var packed := await _boot_scene(LIGHT_SCENE) if slice_boot_work else load(LIGHT_SCENE) as PackedScene
	var light := packed.instantiate()
	add_child(light)
	QualitySettings.apply_shadows(self)
	(light.get_node(^"Camera3D") as Camera3D).make_current()
	var warmup := ShaderWarmup.new()
	warmup.list = list
	warmup.items_per_frame = items_per_frame
	warmup.grows = grows
	warmup.gentle = gentle
	warmup.slice_boot_work = slice_boot_work
	warmup.covered = covered
	warmup.hidden_view = hidden_view
	warmup.progress.connect(progress.emit)
	add_child(warmup)
	await warmup.finished
	finished.emit()
	queue_free()
