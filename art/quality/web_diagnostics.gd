class_name WebDiagnostics
extends Control
## Field log for the phone web build, where no inspector is at hand: every few seconds it writes the
## state of the game (wave, units, frame rate, Godot memory, GPU memory) to the browser's
## localStorage, and keeps the peaks of the session. A tab the browser kills (Safari on an iPhone
## that runs out of memory) never says goodbye: the page-hide handler marks a session that ends on
## purpose, so a session found unmarked on the next start ended by force, and its last record shows
## in a small panel until closed. The panel's text is what a tester sends back.
## A line at the bottom shows all along how many pixels the phone has and how many the game draws.
##
## Only with ?diag in the page address, or once switched on by SWITCH_TAPS quick taps on the title of the settings
## (TapSwitch), so players never see it. itch.io runs the game in a frame of its own, which never hears what was added to
## the link of its page. The switch is kept in the browser, so the log is still on after a page that was killed.
## Outside a browser it keeps its records in `storage` instead, for tests.

## localStorage key of the running session's record.
const SESSION_KEY := "gr8_diag_session"
## localStorage key of the last session that ended by force, kept until the panel is closed.
const CRASH_KEY := "gr8_diag_crash"
## localStorage key of the switch: "1" while it is on.
const SWITCH_KEY := "gr8_diag_on"
## Taps on the settings' title that switch the log on or off, and the most seconds between two of them.
const SWITCH_TAPS := 7
const SWITCH_GAP := 0.8
## Records kept in a session's history, newest last.
const HISTORY := 30

## Seconds between two records; boss_interval in a boss fight and in the Hazard realm, where
## the browser has killed the tab, so the last record sits closer to the end.
@export var interval := 1.5
@export var boss_interval := 0.5
## Game events kept, newest last: what happened just before a tab died.
const EVENTS := 20
## A frame in a run longer than this (ms) is a hitch and goes in the log, the longest HITCHES kept.
const HITCH_MS := 100
const HITCHES := 12
## A session with a hitch this long (ms) shows its report on the next start too.
const SHOW_HITCH_MS := 1000
## EventBus signals left out of the event list: they fire too often to tell anything.
const NOISY: Array[StringName] = [&"gold_changed", &"hp_changed", &"enemy_damaged", &"damage_dealt",
		&"skill_cooldown_changed", &"xp_changed", &"mithril_changed", &"enemy_spawned", &"enemy_died",
		&"projectile_fired", &"hit_landed", &"combo_step", &"stamina_changed"]

## Records outside a browser, key -> JSON text; for tests.
var storage: Dictionary = {}
## The last session that ended by force, empty when none.
var crashed: Dictionary = {}

var _session: Dictionary = {}
var _clock := 0.0
var _events: Array = []
var _hitches: Array = []
## Runs opened since the page was loaded.
var _runs := 0
## Longest frame (real ms) since the last record.
var _worst_ms := 0
var _timer: Timer
var _panel: PanelContainer
var _screen_line: Label


## True where the log runs: a browser opened with ?diag, or one it was switched on in.
static func wanted() -> bool:
	if not OS.has_feature("web"):
		return false
	return bool(JavaScriptBridge.eval("""(function () {
		try { if (localStorage.getItem('%s') === '1') return true; } catch (e) {}
		return location.search.indexOf('diag') !== -1;
	})()""" % SWITCH_KEY, true))


## Switches the log on or off, now and for the next visits. True when it is on now.
static func switch(host: Node) -> bool:
	for child in host.get_children():
		if child is WebDiagnostics:
			child._write(SWITCH_KEY, "")
			child.mark_ended()
			child.queue_free()
			return false
	var log := WebDiagnostics.new()
	host.add_child(log)
	log._write(SWITCH_KEY, "1")
	return true


## Counts quick taps on a control and switches the log after SWITCH_TAPS of them.
class TapSwitch extends RefCounted:
	var host: Node
	var _taps := 0
	var _last := -INF

	func _init(target: Control, log_host: Node) -> void:
		host = log_host
		target.mouse_filter = Control.MOUSE_FILTER_STOP
		target.gui_input.connect(_on_input)

	func _on_input(event: InputEvent) -> void:
		var click := event as InputEventMouseButton
		if click == null or not click.pressed or click.button_index != MOUSE_BUTTON_LEFT:
			return
		_taps = _taps + 1 if TimeManager.real_time - _last <= SWITCH_GAP else 1
		_last = TimeManager.real_time
		if _taps >= SWITCH_TAPS:
			_taps = 0
			WebDiagnostics.switch(host)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_check_last_session()
	_session = {"started": Time.get_datetime_string_from_system(), "ended": false, "history": [], "peak": {}}
	_mark_hide()
	_listen()
	_timer = Timer.new()
	_timer.wait_time = interval
	_timer.ignore_time_scale = true
	_timer.timeout.connect(_on_timer)
	add_child(_timer)
	_timer.start()
	if OS.has_feature("web"):
		_add_screen_line()
	ScreenManager.screen_changed.connect(_on_screen_changed)
	record()
	if not crashed.is_empty():
		_show_panel(report(crashed))


func _on_screen_changed(scene_path: String) -> void:
	if RunLoader.is_run_scene(scene_path):
		_runs += 1


func _on_timer() -> void:
	_clock += _timer.wait_time
	record()
	var state := str(_session.history[-1].get("state", "")) if not _session.history.is_empty() else ""
	var fast := state.begins_with("BOSS") or bool(_session.history[-1].get("hazard", false))
	_timer.wait_time = boss_interval if fast else interval


## Notes every EventBus signal, collapsing repeats, so the log shows what just happened.
func _listen() -> void:
	for info in EventBus.get_signal_list():
		var name: StringName = info.name
		if name in NOISY:
			continue
		var note := func() -> void: _note(name)
		var count := (info.args as Array).size()
		EventBus.connect(name, note.unbind(count) if count > 0 else note)


func _process(delta: float) -> void:
	if GameState.current != GameState.AppState.RUN:
		return
	var ms := int(delta / maxf(Engine.time_scale, 0.01) * 1000.0)
	_worst_ms = maxi(_worst_ms, ms)
	if ms < HITCH_MS:
		return
	var last := get_tree().get_first_node_in_group(&"wave_manager") as WaveManager
	var hazard := get_tree().get_first_node_in_group(&"hazard_room") as Node3D
	_hitches.append({"t": snappedf(_clock + (_timer.wait_time - _timer.time_left if _timer != null else 0.0), 0.1),
			"ms": ms, "wave": last.current_wave if last != null else 0,
			"hazard": hazard != null and hazard.is_visible_in_tree(),
			"after": _events[-1][1] if not _events.is_empty() else ""})
	_hitches.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.ms) > int(b.ms))
	while _hitches.size() > HITCHES:
		_hitches.pop_back()


static func _longest_hitch(session: Dictionary) -> int:
	var longest := 0
	for h in session.get("hitches", []):
		longest = maxi(longest, int(h.get("ms", 0)))
	return longest


func _note(name: StringName) -> void:
	var t := snappedf(_clock + (_timer.wait_time - _timer.time_left if _timer != null else 0.0), 0.1)
	if not _events.is_empty() and _events[-1][1] == String(name):
		_events[-1][2] = int(_events[-1][2]) + 1
		_events[-1][0] = t
		return
	_events.append([t, String(name), 1])
	while _events.size() > EVENTS:
		_events.pop_front()


## Writes one record of the game now. Called by the timer; tests call it directly.
func record() -> void:
	var snap := snapshot()
	snap["t"] = snappedf(_clock, 0.1)
	snap["worst_ms"] = _worst_ms
	_worst_ms = 0
	_session["events"] = _events
	_session["hitches"] = _hitches
	var history: Array = _session.history
	history.append(snap)
	while history.size() > HISTORY:
		history.pop_front()
	var peak: Dictionary = _session.peak
	for key in ["wasm_mb", "video_mb", "texture_mb", "enemies", "draws", "ab_live_mb", "gl_programs", "an_live", "aw_live"]:
		if float(snap.get(key, 0.0)) >= float(peak.get(key, -1.0)):
			peak[key] = snap.get(key, -1)
			peak[key + "_wave"] = snap.get("wave", 0)
	_write(SESSION_KEY, JSON.stringify(_session))
	if _screen_line != null:
		_screen_line.text = "%s, %s FPS" % [screen_text(snap), _n(snap.fps)]


func _add_screen_line() -> void:
	_screen_line = Label.new()
	_screen_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_screen_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_screen_line.add_theme_font_size_override(&"font_size", 24)
	_screen_line.add_theme_constant_override(&"outline_size", 8)
	_screen_line.add_theme_color_override(&"font_outline_color", Color.BLACK)
	add_child(_screen_line)
	_screen_line.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_screen_line.grow_vertical = Control.GROW_DIRECTION_BEGIN


## The pixels of a record: "Màn 3x, vẽ 2x: canvas 1704×786, 3D 1278×590".
static func screen_text(snap: Dictionary) -> String:
	return "Màn %sx, vẽ %sx: canvas %s×%s, 3D %s×%s" % [_n(snap.get("ratio")), _n(snap.get("ratio_drawn")),
			_n(snap.get("canvas_w")), _n(snap.get("canvas_h")), _n(snap.get("view_w")), _n(snap.get("view_h"))]


## The state of the game right now.
func snapshot() -> Dictionary:
	var snap := {
		"static_mb": snappedf(Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0, 0.1),
		"video_mb": snappedf(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0, 0.1),
		"texture_mb": snappedf(Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0, 0.1),
		"objects": int(Performance.get_monitor(Performance.OBJECT_COUNT)),
		"nodes": int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
		"fps": int(Performance.get_monitor(Performance.TIME_FPS)),
		"draws": int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
		"enemies": get_tree().get_nodes_in_group(&"enemy").size(),
		"app": str(GameState.current),
		"wave": 0,
	}
	var ratios := QualitySettings.pixel_ratios()
	var window := get_tree().root
	snap["ratio"] = snappedf(ratios.x, 0.01)
	snap["ratio_drawn"] = snappedf(ratios.y, 0.01)
	snap["canvas_w"] = window.size.x
	snap["canvas_h"] = window.size.y
	snap["view_w"] = roundi(window.size.x * window.scaling_3d_scale)
	snap["view_h"] = roundi(window.size.y * window.scaling_3d_scale)
	snap["runs"] = _runs
	var wm := get_tree().get_first_node_in_group(&"wave_manager") as WaveManager
	if wm != null:
		snap["map"] = str(GameModeData.of_run(get_tree()).id)
		snap["wave"] = wm.current_wave
		snap["state"] = Enums.WaveState.keys()[wm.wave_state]
	if OS.has_feature("web"):
		var js: Variant = JavaScriptBridge.eval("performance.memory ? Math.round(performance.memory.usedJSHeapSize / 1048576) : -1", true)
		snap["js_heap_mb"] = int(js) if js != null else -1
		# The WebAssembly memory the browser gave the engine: it only ever grows, and each growth
		# briefly needs the old block and the new one side by side.
		var wasm: Variant = JavaScriptBridge.eval("(typeof engine !== 'undefined' && engine.rtenv && engine.rtenv.HEAP8) ? Math.round(engine.rtenv.HEAP8.buffer.byteLength / 1048576) : -1", true)
		snap["wasm_mb"] = int(wasm) if wasm != null else -1
		_read_web_stats(snap)
		if bool(JavaScriptBridge.eval("!!window.gr8GlLost", true)):
			_session["gl_lost"] = true
	var hazard := get_tree().get_first_node_in_group(&"hazard_room") as Node3D
	snap["hazard"] = hazard != null and hazard.is_visible_in_tree()
	return snap


## What the page counts outside the WebAssembly memory (window.gr8WebStats in game_web.html):
## decoded audio buffers and WebGL objects. Left out when the page has no counter.
func _read_web_stats(snap: Dictionary) -> void:
	var raw: Variant = JavaScriptBridge.eval("window.gr8WebStats ? window.gr8WebStats() : ''", true)
	if raw == null or str(raw) == "":
		return
	apply_web_stats(snap, str(raw))


## Puts a gr8WebStats line ("made MB,live MB,live count,peak MB,buffers made,programs,programs made,
## shaders,textures,buffers,framebuffers") into a record.
static func apply_web_stats(snap: Dictionary, raw: String) -> void:
	var parts := raw.split(",")
	if parts.size() < 11:
		return
	var keys := ["ab_made_mb", "ab_live_mb", "ab_live", "ab_peak_mb", "ab_calls", "gl_programs",
			"gl_programs_made", "gl_shaders", "gl_textures", "gl_buffers", "gl_framebuffers",
			"an_live", "an_made", "aw_live", "aw_made"]
	for i in mini(keys.size(), parts.size()):
		snap[keys[i]] = float(parts[i]) if i in [0, 1, 3] else int(parts[i])


## The text of the panel for a session record.
static func report(session: Dictionary) -> String:
	var history: Array = session.get("history", [])
	var last: Dictionary = history[-1] if not history.is_empty() else {}
	var peak: Dictionary = session.get("peak", {})
	var gl := "GPU bị mất (WebGL context lost) trước khi trang dừng" if session.get("gl_lost", false) else "GPU không báo mất"
	var lines := PackedStringArray([
		("Lần chơi trước có khựng (%s)" if session.get("reason", "") == "hitch" else "Lần chơi trước dừng đột ngột (%s)") % session.get("started", "?"),
		"Lúc cuối: màn thứ %s (%s), wave %s %s%s, %s quái, %s FPS, sau %s giây" % [_n(last.get("runs")), last.get("map", "ngoài trận"), _n(last.get("wave")), last.get("state", ""),
				" (Hazard)" if last.get("hazard", false) else "", _n(last.get("enemies")), _n(last.get("fps")), last.get("t", "?")],
		"Bộ nhớ WASM %s, GPU %s MB (texture %s MB), %s lượt vẽ" % [_mb(last.get("wasm_mb", -1)),
				_n(last.get("video_mb")), _n(last.get("texture_mb")), _n(last.get("draws"))],
		screen_text(last),
		"Cao nhất: WASM %s (wave %s), GPU %s MB (wave %s), %s quái (wave %s)" % [_mb(peak.get("wasm_mb", -1)),
				_n(peak.get("wasm_mb_wave")), _n(peak.get("video_mb")), _n(peak.get("video_mb_wave")),
				_n(peak.get("enemies")), _n(peak.get("enemies_wave"))],
		gl,
		"Âm thanh trình duyệt: đang giữ %s MB (%s bộ đệm), cao nhất %s MB; đã tạo %s MB qua %s lần" % [
				_n(last.get("ab_live_mb", -1)), _n(last.get("ab_live", -1)), _n(peak.get("ab_live_mb", -1)),
				_n(last.get("ab_made_mb", -1)), _n(last.get("ab_calls", -1))],
		"WebGL: %s chương trình shader (cao nhất %s, đã tạo %s), %s texture, %s buffer" % [
				_n(last.get("gl_programs", -1)), _n(peak.get("gl_programs", -1)), _n(last.get("gl_programs_made", -1)),
				_n(last.get("gl_textures", -1)), _n(last.get("gl_buffers", -1))],
		"Nút âm thanh: %s đang sống (cao nhất %s, đã tạo %s); AudioWorklet: %s đang sống (cao nhất %s, đã tạo %s)" % [
				_n(last.get("an_live", -1)), _n(peak.get("an_live", -1)), _n(last.get("an_made", -1)),
				_n(last.get("aw_live", -1)), _n(peak.get("aw_live", -1)), _n(last.get("aw_made", -1))],
		"Gần cuối (giây: wave/quái/FPS/khung dài nhất ms/WASM MB/GPU MB):",
	])
	var tail := PackedStringArray()
	for snap in history.slice(maxi(0, history.size() - 6)):
		tail.append("%s: %s/%s/%s/%s/%s/%s" % [snap.get("t", "?"), _n(snap.get("wave")), _n(snap.get("enemies")),
				_n(snap.get("fps")), _n(snap.get("worst_ms", 0)), _n(snap.get("wasm_mb")), _n(snap.get("video_mb"))])
	lines.append("  ".join(tail))
	var events := PackedStringArray()
	for e in (session.get("events", []) as Array).slice(-10):
		events.append("%s %s%s" % [e[0], e[1], " x%s" % _n(e[2]) if int(e[2]) > 1 else ""])
	if not events.is_empty():
		lines.append("Sự kiện cuối: " + ", ".join(events))
	var hitches := PackedStringArray()
	for h in (session.get("hitches", []) as Array).slice(0, 6):
		hitches.append("%s ms wave %s%s sau %s (giây %s)" % [_n(h.get("ms")), _n(h.get("wave")),
				" Hazard" if h.get("hazard", false) else "", h.get("after", "?"), h.get("t", "?")])
	if not hitches.is_empty():
		lines.append("Khựng dài nhất: " + "; ".join(hitches))
	return "\n".join(lines)


## A number as written: whole numbers without ".0".
static func _n(value: Variant) -> String:
	if value == null:
		return "?"
	if value is float and is_equal_approx(value, roundf(value)):
		return str(int(value))
	return str(value)


## A memory figure, or a note that the browser does not give it (Godot's own on the web, Safari's JS).
static func _mb(value: Variant) -> String:
	return "%s MB" % _n(value) if value != null and float(value) > 0.0 else "không đo được"


## Marks this session as ended on purpose (also what the page-hide handler does).
func mark_ended() -> void:
	_session["ended"] = true
	_write(SESSION_KEY, JSON.stringify(_session))


func _check_last_session() -> void:
	var raw := _read(SESSION_KEY)
	var previous: Variant = JSON.parse_string(raw) if raw != "" else null
	# A page whose picture was lost stands still until the player loads it again, which ends it as if on purpose.
	if previous is Dictionary and (not bool(previous.get("ended", true)) or bool(previous.get("gl_lost", false))):
		previous["reason"] = "killed"
		_write(CRASH_KEY, JSON.stringify(previous))
	elif previous is Dictionary and _longest_hitch(previous) >= SHOW_HITCH_MS:
		previous["reason"] = "hitch"
		_write(CRASH_KEY, JSON.stringify(previous))
	var kept_raw := _read(CRASH_KEY)
	var kept: Variant = JSON.parse_string(kept_raw) if kept_raw != "" else null
	crashed = kept if kept is Dictionary else {}


## A tab closed or sent away by the player fires pagehide; one the browser kills does not.
func _mark_hide() -> void:
	if not OS.has_feature("web"):
		return
	JavaScriptBridge.eval("""
		window.addEventListener('pagehide', function () {
			try {
				var raw = localStorage.getItem('%s');
				if (raw) { var s = JSON.parse(raw); s.ended = true; localStorage.setItem('%s', JSON.stringify(s)); }
			} catch (e) {}
		});
		// A lost WebGL context is the GPU side giving up, not the page running out of memory.
		var canvas = document.getElementById('canvas');
		if (canvas) {
			canvas.addEventListener('webglcontextlost', function () {
				window.gr8GlLost = true;
				try {
					var raw = localStorage.getItem('%s');
					if (raw) { var s = JSON.parse(raw); s.gl_lost = true; localStorage.setItem('%s', JSON.stringify(s)); }
				} catch (e) {}
			});
		}
	""" % [SESSION_KEY, SESSION_KEY, SESSION_KEY, SESSION_KEY], true)


func _show_panel(text: String) -> void:
	_panel = PanelContainer.new()
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	var box := VBoxContainer.new()
	_panel.add_child(box)
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override(&"font_size", 30)
	box.add_child(label)
	var close := Button.new()
	close.text = "Đóng"
	close.pressed.connect(_close_panel)
	box.add_child(close)
	add_child(_panel)
	_panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)


func _close_panel() -> void:
	crashed = {}
	_write(CRASH_KEY, "")
	if _panel != null:
		_panel.queue_free()
		_panel = null


func _read(key: String) -> String:
	if OS.has_feature("web"):
		var value: Variant = JavaScriptBridge.eval("localStorage.getItem(%s) || ''" % JSON.stringify(key), true)
		return str(value) if value != null else ""
	return str(storage.get(key, ""))


func _write(key: String, value: String) -> void:
	if OS.has_feature("web"):
		JavaScriptBridge.eval("try { localStorage.setItem(%s, %s); } catch (e) {}" % [JSON.stringify(key), JSON.stringify(value)], true)
		return
	storage[key] = value
