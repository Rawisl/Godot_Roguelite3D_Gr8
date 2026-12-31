extends Node
## Run headless: godot --headless res://tests/test_rage_bar_runner.tscn
## The bars under the run clock: only a sword with rage shows the rage bar, it fills with the count, lights up when it is
## full and empties after the call; only one that is charged shows the thunder bar, which then runs back with the time left. On a phone too it hangs under the clock and nothing of the HUD lies on it.

const HUD := preload("res://ui/hud/hud.tscn")

var _passed := 0
var _failed := 0


func _ready() -> void:
	await test_fills_and_empties()
	await test_charges_and_runs_out()
	for phone: bool in [false, true]:
		await test_place(phone)
	print("TEST SUMMARY: %d PASSED, %d FAILED" % [_passed, _failed])
	get_tree().quit(1 if _failed > 0 else 0)


func assert_true(ok: bool, what: String) -> void:
	if ok:
		_passed += 1
		print("  [PASS] ", what)
	else:
		_failed += 1
		printerr("  [FAIL] ", what)


func test_fills_and_empties() -> void:
	print("\n[count]")
	var bar := (load("res://ui/hud/parts/rage_bar.tscn") as PackedScene).instantiate() as RageBar
	add_child(bar)
	assert_true(not bar.visible, "Nothing shows before a sword says it has rage")
	EventBus.sword_rage_changed.emit(0, 50)
	assert_true(bar.visible and bar._count.text == "0" and is_zero_approx(bar._fill.size.x), "A sword with rage shows an empty bar")
	EventBus.sword_rage_changed.emit(20, 50)
	await get_tree().create_timer(bar.fill_time + 0.1).timeout
	assert_true(bar._count.text == "20" and absf(bar._fill.size.x / bar._track.size.x - 0.4) < 0.01, "20 of 50 lights 40% of it")
	assert_true(not bar.is_full() and bar._face.texture == bar.skull_cold, "The skull stays dark")
	EventBus.sword_rage_changed.emit(50, 50)
	await get_tree().create_timer(0.4).timeout
	assert_true(bar.is_full() and bar._face.texture == bar.skull_lit and bar._glow.modulate.a > 0.3, "Full, the skull lights up and the bar glows")
	EventBus.sword_rage_changed.emit(0, 50)
	await get_tree().create_timer(bar.spend_time + 0.3).timeout
	assert_true(is_zero_approx(bar._fill.size.x) and is_zero_approx(bar._glow.modulate.a) and bar._face.texture == bar.skull_cold, "After the call it is empty and dark")
	EventBus.sword_rage_changed.emit(0, 0)
	assert_true(not bar.visible, "Another sword takes the bar away")
	bar.free()


func test_charges_and_runs_out() -> void:
	print("\n[charge]")
	var bar := (load("res://ui/hud/parts/thunder_bar.tscn") as PackedScene).instantiate() as ThunderBar
	add_child(bar)
	assert_true(not bar.visible, "Nothing shows before a sword says it is charged")
	EventBus.sword_charge_changed.emit(0, 2, 0.0, 22.0)
	assert_true(bar.visible and is_zero_approx(bar._fill.size.x), "A sword that is charged shows an empty bar")
	assert_true(bar.find_children("*", "Label", true, false).is_empty(), "with no number on it")
	EventBus.sword_charge_changed.emit(1, 2, 0.0, 22.0)
	await get_tree().create_timer(bar.climb_time * 0.25).timeout
	assert_true(bar._lit > 0.1 and bar._lit < 0.45, "The light climbs little by little (%.2f)" % bar._lit)
	await get_tree().create_timer(bar.climb_time * 0.35).timeout
	assert_true(absf(bar._fill.size.x / bar._track.size.x - 0.5) < 0.01 and not bar.is_on(), "One last blow lights half of it")
	EventBus.sword_charge_changed.emit(0, 2, 22.0, 22.0)
	await get_tree().create_timer(bar.climb_time * 0.25).timeout
	assert_true(bar._lit > 0.6 and bar._lit < 0.95, "The second climbs on from there (%.2f)" % bar._lit)
	await get_tree().create_timer(bar.climb_time * 0.4).timeout
	assert_true(bar.is_on() and bar._lit > 0.94, "to the end")
	EventBus.sword_charge_changed.emit(0, 2, 11.0, 22.0)
	await get_tree().create_timer(0.3).timeout
	assert_true(absf(bar._lit - 0.49) < 0.02, "It runs back with the time (%.2f)" % bar._lit)
	assert_true(not bar.is_low() and bar._light.region.position.y == bar._light_top, "in its own colour")
	EventBus.sword_charge_changed.emit(0, 2, 5.4, 22.0)
	await get_tree().create_timer(0.1).timeout
	assert_true(bar.is_low() and bar._light.region.position.y > bar._light_top, "and turns red over the last quarter")
	EventBus.sword_charge_changed.emit(0, 2, 0.0, 22.0)
	await get_tree().create_timer(0.15).timeout
	assert_true(is_zero_approx(bar._fill.size.x) and bar.modulate == Color.WHITE and not bar.is_low(), "Over, it is empty, and nothing else")
	EventBus.sword_charge_changed.emit(0, 0, 0.0, 0.0)
	assert_true(not bar.visible, "Another sword takes the bar away")
	bar.free()


func test_place(phone: bool) -> void:
	print("\n[%s]" % ("phone" if phone else "computer"))
	PhoneInput.enabled = phone
	var hud := HUD.instantiate()
	add_child(hud)
	await get_tree().process_frame
	EventBus.sword_rage_changed.emit(30, 50)
	await get_tree().process_frame
	await get_tree().process_frame
	var bar := hud.find_child("RageBar", true, false) as RageBar
	var own := bar.get_global_rect()
	var screen := bar.get_viewport_rect()
	assert_true(bar.is_visible_in_tree() and screen.encloses(own), "The bar is on the screen %s" % own)
	assert_true(absf(own.get_center().x - screen.get_center().x) < 2.0, "in the middle of it")
	assert_true(own.position.y > 0.0 and own.end.y < screen.size.y * 0.45, "in its upper part, under the clock")
	EventBus.sword_rage_changed.emit(0, 0)
	EventBus.sword_charge_changed.emit(1, 2, 0.0, 22.0)
	await get_tree().process_frame
	var charge := hud.find_child("ThunderBar", true, false) as ThunderBar
	assert_true(charge.is_visible_in_tree() and not bar.visible and charge.get_global_rect().is_equal_approx(own), "The thunder bar takes its place")
	hud.free()
	PhoneInput.enabled = false
