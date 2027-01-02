extends Node
## WebDiagnostics outside a browser, with its in-memory storage: a record carries the game state and
## memory, the history keeps the newest HISTORY records, the peaks follow the highest values; a
## session left unmarked shows on the next start and stays until the panel closes, one ended on
## purpose does not. Headless: checks and quits.

var _pass := 0
var _fail := 0


func _ready() -> void:
	_check("off outside a browser", not WebDiagnostics.wanted())

	var first := WebDiagnostics.new()
	first.interval = 1000.0
	add_child(first)
	var session: Dictionary = JSON.parse_string(first.storage[WebDiagnostics.SESSION_KEY])
	var snap: Dictionary = session.history[0]
	_check("a record carries the wave, the units, the frame rate and the memory",
			snap.has("wave") and snap.has("enemies") and snap.has("fps") and float(snap.static_mb) > 0.0 and snap.has("video_mb"))
	_check("a record carries the pixels of the screen and of the 3D", int(snap.canvas_w) == get_tree().root.size.x
			and int(snap.view_h) == roundi(get_tree().root.size.y * get_tree().root.scaling_3d_scale))
	_check("the pixels are told in one line", WebDiagnostics.screen_text({"ratio": 3.0, "ratio_drawn": 2.0, "canvas_w": 1704.0,
			"canvas_h": 786, "view_w": 1278, "view_h": 590}) == "Màn 3x, vẽ 2x: canvas 1704×786, 3D 1278×590")
	_check("a first start finds no session that ended by force", first.crashed.is_empty() and first.get_child_count() == 1)
	for i in WebDiagnostics.HISTORY + 5:
		first._clock += 1.0
		first.record()
	EventBus.next_wave_requested.emit()
	EventBus.next_wave_requested.emit()
	first.record()
	session = JSON.parse_string(first.storage[WebDiagnostics.SESSION_KEY])
	_check("the history keeps the newest records only", (session.history as Array).size() == WebDiagnostics.HISTORY
			and int(session.history[-1].t) > int(session.history[0].t))
	_check("the peaks are kept", session.peak.has("video_mb") and session.peak.has("enemies_wave"))
	var events: Array = session.get("events", [])
	_check("game events are noted, repeats folded into one", not events.is_empty()
			and events[-1][1] == "next_wave_requested" and int(events[-1][2]) == 2)

	# The page was killed: nothing marked the session, so the next start reports it.
	var killed_storage := first.storage.duplicate()
	first.queue_free()
	var second := WebDiagnostics.new()
	second.interval = 1000.0
	second.storage = killed_storage
	add_child(second)
	_check("a session that ended by force shows on the next start", not second.crashed.is_empty()
			and second.find_children("*", "PanelContainer", true, false).size() == 1)
	var text := WebDiagnostics.report(second.crashed)
	_check("the report names the wave, the memory, the peaks and the last events", text.contains("wave") and text.contains("MB")
			and text.contains("Cao nhất") and text.contains("next_wave_requested x2"))

	# Closed panel: the report is gone, and a session ended on purpose is not reported.
	second._close_panel()
	second.mark_ended()
	var kept := second.storage.duplicate()
	second.queue_free()
	# A session that ended on purpose but froze for over a second in a run is shown too.
	var hitched: Dictionary = JSON.parse_string(kept[WebDiagnostics.SESSION_KEY])
	hitched["hitches"] = [{"t": 12.0, "ms": 1800, "wave": 6, "hazard": true, "after": "hazard_trial_entered"}]
	var hitch_storage := {WebDiagnostics.SESSION_KEY: JSON.stringify(hitched)}
	var fourth := WebDiagnostics.new()
	fourth.interval = 1000.0
	fourth.storage = hitch_storage
	add_child(fourth)
	_check("a session with a long hitch shows on the next start", fourth.crashed.get("reason", "") == "hitch"
			and WebDiagnostics.report(fourth.crashed).contains("1800 ms wave 6 Hazard sau hazard_trial_entered"))
	fourth.queue_free()
	# One whose picture was lost was loaded again by the player, which marks it as ended on purpose.
	var lost: Dictionary = JSON.parse_string(kept[WebDiagnostics.SESSION_KEY])
	lost["gl_lost"] = true
	var fifth := WebDiagnostics.new()
	fifth.interval = 1000.0
	fifth.storage = {WebDiagnostics.SESSION_KEY: JSON.stringify(lost)}
	add_child(fifth)
	_check("a session that lost its picture shows on the next start, loaded again by hand", bool(lost.get("ended", false))
			and WebDiagnostics.report(fifth.crashed).contains("WebGL context lost"))
	fifth.queue_free()
	var third := WebDiagnostics.new()
	third.interval = 1000.0
	third.storage = kept
	add_child(third)
	var stats := {}
	WebDiagnostics.apply_web_stats(stats, "812.5,31.2,44,52.8,903,61,74,12,310,180,9,620,4800,210,2400")
	_check("the page's audio and WebGL counts go into a record", is_equal_approx(stats.ab_live_mb, 31.2)
			and stats.ab_calls == 903 and stats.gl_programs == 61 and stats.gl_textures == 310)
	var with_stats := {"history": [stats], "peak": {"ab_live_mb": 52.8, "gl_programs": 64}}
	var stats_text := WebDiagnostics.report(with_stats)
	_check("the report shows the audio held and the shader programs", stats_text.contains("31.2 MB (44 bộ đệm)")
			and stats_text.contains("61 chương trình shader (cao nhất 64, đã tạo 74)")
			and stats_text.contains("Nút âm thanh: 620 đang sống") and stats_text.contains("AudioWorklet: 210 đang sống"))
	_check("a closed report and a session ended on purpose show nothing", third.crashed.is_empty()
			and third.find_children("*", "PanelContainer", true, false).is_empty())
	third.queue_free()
	_test_switch()

	print("[test] done: %d passed, %d failed" % [_pass, _fail])
	get_tree().quit(1 if _fail > 0 else 0)


## Seven quick taps on a title switch the log on and seven more switch it off; slow ones do nothing.
func _test_switch() -> void:
	var host := Node.new()
	add_child(host)
	var title := Control.new()
	add_child(title)
	var taps := WebDiagnostics.TapSwitch.new(title, host)
	var tap := func(times: int, gap: float) -> void:
		for i in times:
			TimeManager.real_time += gap
			for down: bool in [true, false]:
				var click := InputEventMouseButton.new()
				click.button_index = MOUSE_BUTTON_LEFT
				click.pressed = down
				title.gui_input.emit(click)
	tap.call(WebDiagnostics.SWITCH_TAPS, WebDiagnostics.SWITCH_GAP * 2.0)
	_check("slow taps switch nothing", host.get_child_count() == 0)
	TimeManager.real_time += 5.0
	tap.call(WebDiagnostics.SWITCH_TAPS, 0.2)
	var log := host.get_child(0) as WebDiagnostics if host.get_child_count() == 1 else null
	_check("quick taps on the title switch the log on and keep it on", log != null and log.storage[WebDiagnostics.SWITCH_KEY] == "1")
	TimeManager.real_time += 5.0
	tap.call(WebDiagnostics.SWITCH_TAPS, 0.2)
	_check("and off again", log != null and log.is_queued_for_deletion() and log.storage[WebDiagnostics.SWITCH_KEY] == "" and taps.host == host)
	title.queue_free()
	host.queue_free()


func _check(label: String, ok: bool) -> void:
	if ok:
		_pass += 1
		print("[PASS] ", label)
	else:
		_fail += 1
		print("[FAIL] ", label)
