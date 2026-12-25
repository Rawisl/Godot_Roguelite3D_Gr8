extends Node
## Switch test builds only: writes the memory and the frame rate to the game's log every two seconds, so a crash or a
## slow fight on the console can be read afterwards.

const EVERY := 2.0

var _frames := 0
var _worst := 0.0
var _since := 0


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	set_process(OS.has_feature("switch"))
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
