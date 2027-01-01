extends Node
## The weather chip: hidden in clear weather, names the weather, lists each effect with the right
## sign and good/bad colour, shows its panel at once on hover, hides in the Hazard Trial room, and
## the weather change raises no alert: the beginner run points at the chip instead. Press F6 or run
## headless.

var passes := 0
var fails := 0
var _alerts: Array = []

func _ready() -> void:
	var chip := WeatherChip.new()
	var root := Control.new()
	add_child(root)
	root.add_child(chip)
	chip.size = Vector2(150, 40)
	var sources := AlertSources.new()
	add_child(sources)
	EventBus.alert_requested.connect(func(tier, key, params): _alerts.append([tier, key, params]))
	await get_tree().process_frame

	check(not chip.visible, "hidden in clear weather")
	EventBus.weather_changed.emit(&"blood_moon", 6)
	check(chip.visible, "shown once the weather changes")
	check(chip.accessibility_name == tr(&"weather.blood_moon") and chip.get_child(0).texture != null, "round icon set, weather named for readers")
	var moon := WeatherChip.effects(load("res://data/weather/blood_moon.tres"))
	check(moon.size() == 2 and moon[0].bad and moon[0].text.begins_with("▲") and moon[0].text.contains("+25"), "blood moon: faster enemies, up and bad")
	var sand := WeatherChip.effects(load("res://data/weather/sandstorm.tres"))
	var slow: Dictionary = sand.filter(func(e): return e.text.begins_with("▼") and not e.bad).front() if not sand.filter(func(e): return not e.bad).is_empty() else {}
	check(sand.size() == 2 and sand.any(func(e): return e.bad) and not slow.is_empty(), "sandstorm: slower enemies are good, the tornado is bad")
	check(WeatherChip.effects(load("res://data/weather/rain.tres")).size() == 2, "rain: the burn and the lightning")
	check(_alerts.is_empty(), "no alert: the chip itself tells the weather")
	check(chip.is_in_group(WeatherChip.GROUP) and not chip.is_tip_shown(), "the beginner run can find the chip, its list shut")

	chip.mouse_entered.emit()
	check(chip.is_tip_shown() and chip._tip_rows.get_child_count() == 4, "panel shows at once: title, two effects, scope note")
	check(chip._tip.mouse_filter == Control.MOUSE_FILTER_IGNORE and chip._tip.top_level, "panel floats and never takes the mouse")
	await get_tree().process_frame
	check(chip._tip.size.y < 200.0, "panel is sized to its text, not stretched")
	chip.mouse_exited.emit()
	check(not chip._tip.visible, "panel hides when the cursor leaves")

	EventBus.hazard_trial_entered.emit(5, [])
	check(not chip.visible, "hidden inside the Hazard Trial room")
	EventBus.hazard_trial_exited.emit(&"BOSS_DIED", 0, 0, 0.0, 0)
	check(chip.visible, "back after leaving the room")
	EventBus.run_started.emit()
	check(not chip.visible, "a new run starts in clear weather")

	var before := _alerts.size()
	EventBus.weather_changed.emit(&"", 11)
	check(_alerts.size() == before, "clear weather raises no alert")
	print("TEST SUMMARY: %d PASSED, %d FAILED" % [passes, fails])
	get_tree().quit(0 if fails == 0 else 1)

func check(condition: bool, label: String) -> void:
	if condition:
		passes += 1
		print("[PASS] %s" % label)
	else:
		fails += 1
		printerr("[FAIL] %s" % label)
