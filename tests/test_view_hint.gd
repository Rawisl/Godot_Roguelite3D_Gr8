extends Node
## Checks the reminder of the view key shown when a run starts: it names the camera rig's key,
## fades out after its time, and does not come back on later waves of the same run.

const HintScene := preload("res://ui/hud/parts/view_hint.tscn")

var passes := 0
var fails := 0


func _ready() -> void:
	var rig := CameraRig.new()
	rig.add_child(Camera3D.new())
	add_child(rig)
	var hint := HintScene.instantiate() as ViewHint
	hint.show_time = 0.3
	hint.fade_time = 0.2
	add_child(hint)
	await _wait(0.1)
	_check(hint.visible and hint.modulate.a > 0.9 and hint.text.contains(OS.get_keycode_string(rig.view_toggle_key)),
			"hint_shows_on_run_start: visible at once and names the key (%s)" % hint.text)
	await _wait(0.6)
	_check(not hint.visible, "hint_fades_out: gone after show_time + fade_time")
	for state in [&"PREP", &"COMBAT", &"PREP", &"COMBAT"]:
		EventBus.state_changed.emit(state)
	await _wait(0.1)
	_check(not hint.visible, "hint_once_per_run: later waves do not bring it back")
	await _test_hint_clears_hazard_hint()
	print("TEST SUMMARY: %d PASSED, %d FAILED" % [passes, fails])
	get_tree().quit(0 if fails == 0 else 1)


func _check(ok: bool, label: String) -> void:
	if ok:
		passes += 1
		print("[PASS] %s" % label)
	else:
		fails += 1
		printerr("[FAIL] %s" % label)


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, true, false, true).timeout


## In the real HUD the reminder sits above the "not in the Hazard Trial yet" line over Start Wave.
func _test_hint_clears_hazard_hint() -> void:
	var hud := (load("res://ui/hud/hud.tscn") as PackedScene).instantiate()
	add_child(hud)
	var hint := hud.find_child("ViewHint", true, false) as Control
	var hazard := hud.find_child("HazardHint", true, false) as Control
	hazard.visible = true
	await get_tree().process_frame
	await get_tree().process_frame
	var ok := hint != null and hazard != null and hint.visible 			and not hint.get_global_rect().intersects(hazard.get_global_rect()) 			and hint.get_global_rect().end.y <= hazard.get_global_rect().position.y + 0.5
	_check(ok, "hint_clears_hazard_hint: reminder above the Hazard Trial line (%s vs %s)"
			% [hint.get_global_rect() if hint else null, hazard.get_global_rect() if hazard else null])
	hud.queue_free()
