extends Node
## Switch test builds only: in the middle of a fight on the first map it holds the game still, turns one thing off at a
## time and writes what each costs to the log. Frame times are in milliseconds, without the wait for the screen.
## It takes about a minute, so it only runs when a file named ASKED lies in the game's data folder, and takes that away.

const LightMap := preload("res://switch/switch_light_map.gd")
const SCREENS := {"main.tscn": 1.0}
## Enemies up from which on it is a fight worth measuring.
const CROWD := 12
const ASKED := "user://do_toc_do"
const SETTLE := 0.25
const SECONDS := 0.9

var _seen := {}
var _open := ""
var _since := 0.0
var _busy := false


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	set_process(OS.has_feature("switch") and FileAccess.file_exists(ASKED))


func _process(delta: float) -> void:
	var scene := get_tree().current_scene
	var id := scene.scene_file_path.get_file() if scene != null else ""
	if id != _open:
		_open = id
		_since = 0.0
	if _busy or not SCREENS.has(id) or _seen.has(id) or ScreenManager.is_fading() or get_tree().paused \
			or get_tree().get_node_count_in_group(&"enemy") < CROWD:
		return
	_since += delta / maxf(Engine.time_scale, 0.001)
	if _since >= SCREENS[id]:
		_seen[id] = true
		_run(id, scene)


func _run(id: String, scene: Node) -> void:
	_busy = true
	DirAccess.remove_absolute(ASKED)
	set_process(false)
	var note := CanvasLayer.new()
	note.layer = 120
	var label := Label.new()
	label.add_theme_font_size_override(&"font_size", 40)
	label.position = Vector2(620, 180)
	label.text = "Đang đo tốc độ, chờ chút nhé..."
	note.add_child(label)
	add_child(note)
	var root := get_tree().root
	var vsync := DisplayServer.window_get_vsync_mode()
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var views: Array[Viewport] = [root]
	for v: SubViewport in scene.find_children("*", "SubViewport", true, false):
		views.append(v)
	var kinds := {}
	for n in scene.find_children("*", "", true, false):
		if n is VisualInstance3D and (n as Node3D).is_visible_in_tree():
			kinds[n.get_class()] = kinds.get(n.get_class(), 0) + 1
	print("BENCH %s views=%d %s" % [id, views.size(), kinds])
	for v in views:
		if v is SubViewport:
			print("BENCH view %s %s mode=%d msaa=%d own3d=%s" % [v.get_path(), (v as SubViewport).size, (v as SubViewport).render_target_update_mode, v.msaa_3d, v.own_world_3d])
	_say(id, "fight going on, %d enemies" % get_tree().get_node_count_in_group(&"enemy"), await _measure(), 0.0)
	TimeManager.request_pause(TimeManager.REASON_OPENING)
	var base := await _measure()
	_say(id, "everything", base, base)
	var scale := root.scaling_3d_scale
	for s: float in [0.5]:
		root.scaling_3d_scale = scale * s
		_say(id, "3d scale %.2f" % s, await _measure(), base)
	root.scaling_3d_scale = scale
	root.disable_3d = true
	_say(id, "main 3d view off", await _measure(), base)
	root.disable_3d = false
	var subs := views.filter(func(v: Viewport) -> bool: return v is SubViewport and (v as SubViewport).render_target_update_mode != SubViewport.UPDATE_DISABLED)
	if not subs.is_empty():
		var modes := subs.map(func(v: SubViewport) -> int: return v.render_target_update_mode)
		for v: SubViewport in subs:
			v.render_target_update_mode = SubViewport.UPDATE_DISABLED
		_say(id, "sub views off (%d)" % subs.size(), await _measure(), base)
		for i in subs.size():
			subs[i].render_target_update_mode = modes[i]
	var hud_picture := get_node_or_null(^"../SwitchHud")
	if hud_picture != null:
		hud_picture.set(&"on", false)
		_say(id, "hud drawn every frame", await _measure(), base)
		hud_picture.set(&"on", true)
	for layer: CanvasLayer in scene.find_children("*", "CanvasLayer", true, false):
		if layer.visible and layer.get_child_count() > 0:
			await _hidden(id, "layer %s" % scene.get_path_to(layer), [layer], base)
	await _hidden(id, "2d layers off", scene.find_children("*", "CanvasLayer", true, false), base)
	var hud := scene.get_node_or_null(^"Hud/Root")
	if hud != null:
		for part in hud.get_children():
			if part is Control and part.visible and part.size.x > 0.0 and not part.is_queued_for_deletion():
				part.visible = false
				var ms := await _measure(0.4)
				part.visible = true
				_say(id, "hud %s" % part.name, ms, base)
	for type: String in ["GPUParticles3D", "CPUParticles3D", "MultiMeshInstance3D"]:
		await _hidden(id, type + " off", scene.find_children("*", type, true, false), base)
	var skinned := scene.find_children("*", "MeshInstance3D", true, false).filter(func(m: MeshInstance3D) -> bool: return m.skin != null)
	await _hidden(id, "skinned meshes off", skinned, base)
	var lights := scene.find_children("*", "Light3D", true, false).filter(func(l: Light3D) -> bool: return l.shadow_enabled)
	if not lights.is_empty():
		for l: Light3D in lights:
			l.shadow_enabled = false
		_say(id, "shadows off (%d)" % lights.size(), await _measure(), base)
		for l: Light3D in lights:
			l.shadow_enabled = true
	var worlds := scene.find_children("*", "WorldEnvironment", true, false).filter(func(w: WorldEnvironment) -> bool: return w.environment != null)
	if not worlds.is_empty():
		var env := (worlds[0] as WorldEnvironment).environment
		var had := [env.glow_enabled, env.fog_enabled, env.adjustment_enabled]
		print("BENCH env glow=%s fog=%s adjust=%s sky=%s" % [had[0], had[1], had[2], env.background_mode])
		env.glow_enabled = false
		env.adjustment_enabled = false
		_say(id, "glow and colour off", await _measure(), base)
		env.glow_enabled = had[0]
		env.adjustment_enabled = had[2]
	# What SwitchLightMap leaves out: each put back for a moment, so its price shows as a loss.
	if id == LightMap.RUN_SCENE:
		for part: String in LightMap.HIDDEN:
			LightMap.show_part(scene, part, true)
			_say(id, "with the %s" % part, await _measure(), base)
			LightMap.show_part(scene, part, false)
	TimeManager.release_pause(TimeManager.REASON_OPENING)
	base = await _measure()
	var mode := scene.process_mode
	scene.process_mode = PROCESS_MODE_DISABLED
	_say(id, "scripts off", await _measure(), base)
	scene.process_mode = mode
	_say(id, "everything again", await _measure(), base)
	DisplayServer.window_set_vsync_mode(vsync)
	note.queue_free()
	_busy = false


func _hidden(id: String, what: String, nodes: Array, base: float) -> void:
	var shown := nodes.filter(func(n: Node) -> bool: return is_instance_valid(n) and n.visible)
	if shown.is_empty():
		return
	for n: Node in shown:
		n.visible = false
	_say(id, "%s (%d)" % [what, shown.size()], await _measure(), base)
	for n: Node in shown:
		if is_instance_valid(n):
			n.visible = true


func _say(id: String, what: String, ms: float, base: float) -> void:
	print("BENCH %s | %-32s %6.2f ms  saves %6.2f  draws %d" % [id, what, ms, base - ms, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)])


## Middle frame time over a short stretch.
func _measure(seconds := SECONDS) -> float:
	await get_tree().create_timer(SETTLE, true, false, true).timeout
	var times: Array[float] = []
	var from := Time.get_ticks_usec()
	var last := from
	while Time.get_ticks_usec() - from < seconds * 1e6 or times.size() < 5:
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		times.append((now - last) / 1000.0)
		last = now
	times.sort()
	return times[times.size() / 2]
