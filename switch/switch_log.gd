extends Node
## Switch test builds only: writes the memory and the frame rate to the game's log every two seconds, so a crash or a
## slow fight on the console can be read afterwards.

const EVERY := 2.0
## There from the start of a warm-up until the screen after it has stood for a while, with how many launches in a row
## ended in between. Once may be the player who left, so only the second goes without the warm-up, and stutters, but
## opens.
const WARMING := "user://switch_warming"
const SAFE_AFTER := 8.0
const MOST_ENDED := 2

var _frames := 0
var _worst := 0.0
var _since := 0
var _ended := 0


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	set_process(OS.has_feature("switch"))
	if not OS.has_feature("switch"):
		return
	get_tree().node_added.connect(_on_node_added)
	if FileAccess.file_exists(WARMING):
		_ended = FileAccess.get_file_as_string(WARMING).to_int()
	if _ended >= MOST_ENDED:
		DirAccess.remove_absolute(WARMING)
		ScreenManager.warm_shaders_on_first_run = false
		if ScreenManager.late_warmup != null:
			ScreenManager.late_warmup.list = null
		print("SWITCH warm-up left out: the last launch ended in it")
	else:
		_mark()
		get_tree().scene_changed.connect(_on_scene_changed)
	_since = Time.get_ticks_usec()


func _process(_delta: float) -> void:
	_frames += 1
	_worst = maxf(_worst, Performance.get_monitor(Performance.TIME_PROCESS) + Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS))
	var seconds := (Time.get_ticks_usec() - _since) / 1e6
	if seconds < EVERY:
		return
	var scene := get_tree().current_scene
	print("SWITCH t=%d %s fps=%.1f cpu=%.0fms physics=%.0fms worst=%.0fms draws=%d tris=%dk | mem static=%d tex=%d buf=%d res=%d nodes=%d" % [
		Time.get_ticks_msec() / 1000, scene.scene_file_path.get_file() if scene != null else "-", _frames / seconds,
		Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0,
		_worst * 1000.0, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000.0,
		Performance.get_monitor(Performance.MEMORY_STATIC) / 1e6, Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1e6,
		Performance.get_monitor(Performance.RENDER_BUFFER_MEM_USED) / 1e6, Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT),
		Performance.get_monitor(Performance.OBJECT_NODE_COUNT)])
	_frames = 0
	_worst = 0.0
	_since = Time.get_ticks_usec()


func _mark() -> void:
	var file := FileAccess.open(WARMING, FileAccess.WRITE)
	if file != null:
		file.store_string(str(_ended + 1))


## The menu and a run each end a warm-up; a run begins one of its own as it opens.
func _on_scene_changed() -> void:
	var scene := get_tree().current_scene
	if scene == null or scene.scene_file_path.get_file() == "boot.tscn":
		return
	if RunLoader.is_run_scene(scene.scene_file_path):
		_mark()
	while ScreenManager.is_fading():
		await get_tree().process_frame
	await get_tree().create_timer(SAFE_AFTER, true, false, true).timeout
	if is_instance_valid(scene) and scene == get_tree().current_scene and FileAccess.file_exists(WARMING):
		DirAccess.remove_absolute(WARMING)
		_ended = 0
		print("SWITCH warm-up of %s survived" % scene.scene_file_path.get_file())


## The driver has died putting a shader together, and its report does not say which: the log names the files of a
## warm-up before it draws them, and how far it came.
func _on_node_added(node: Node) -> void:
	if not node is ShaderWarmup:
		return
	var warmup := node as ShaderWarmup
	var list := warmup.list
	if list != null:
		print("SHADER start scenes=%s files=%s" % [_names(list.scenes), _names(list.shader_files)])
	warmup.progress.connect(func(done: int, total: int) -> void: print("SHADER %d/%d" % [done, total]))
	warmup.finished.connect(func() -> void: print("SHADER done"))


func _names(paths: PackedStringArray) -> String:
	var names := PackedStringArray()
	for path in paths:
		names.append(path.get_file())
	return ",".join(names)
