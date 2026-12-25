extends Node
## Run headless: godot --headless res://tests/test_commander_plate_runner.tscn
## The plate over the commander's head: it stands over the commander in the view from above and is gone in the third-
## person view, HP that is lost breaks off in pieces, the strokes fill toward the sword's last blow, each card that gathers
## steps has a row, the rings tell the dragon and Ma Kiếm's units, and the bow beside the body tells a skill being used.
## The panel at the top left of the screen stays.

const HUD := preload("res://ui/hud/hud.tscn")
const PLATE := preload("res://ui/hud/parts/plate/commander_plate.tscn")
const COMMANDER := preload("res://entities/commander/commander.tscn")

var _passed := 0
var _failed := 0
var _commander: CharacterBody3D
var _camera: Camera3D


func _ready() -> void:
	_camera = Camera3D.new()
	add_child(_camera)
	_camera.look_at_from_position(Vector3(0, 14, 12), Vector3.ZERO)
	_commander = COMMANDER.instantiate()
	add_child(_commander)
	_commander.set_physics_process(false)
	await get_tree().process_frame
	await test_hp()
	await test_place_and_view()
	await test_combo()
	await test_cards()
	await test_loud_row()
	await test_calls()
	await test_name()
	await test_level()
	for phone: bool in [false, true]:
		await test_hud(phone)
	print("TEST SUMMARY: %d PASSED, %d FAILED" % [_passed, _failed])
	get_tree().quit(1 if _failed > 0 else 0)


func assert_true(ok: bool, what: String) -> void:
	if ok:
		_passed += 1
		print("  [PASS] ", what)
	else:
		_failed += 1
		printerr("  [FAIL] ", what)


func _plate() -> CommanderPlate:
	var plate := PLATE.instantiate() as CommanderPlate
	add_child(plate)
	await get_tree().process_frame
	return plate


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func test_hp() -> void:
	print("\n[HP]")
	var plate := await _plate()
	var bar := plate._hp
	EventBus.commander_hp_changed.emit(100, 100)
	assert_true(bar.lost_parts() == 0 and is_equal_approx(bar._filled, 1.0), "The first HP shows at once, with nothing breaking")
	EventBus.commander_hp_changed.emit(65, 100)
	assert_true(bar.lost_parts() > 0 and is_equal_approx(bar._filled, 0.65), "A blow takes 35% off and those cells break")
	assert_true(bar._lost.all(func(part: PlateHpBar.Lost) -> bool: return part.from >= 0.65 - 0.001 and part.to <= 1.001), "Only the part that was lost shakes")
	await _wait(1.6)
	assert_true(bar.lost_parts() == 0 and is_equal_approx(bar._filled, 0.65), "Then the pieces are gone")
	EventBus.commander_hp_changed.emit(65, 130)
	assert_true(bar.lost_parts() == 0, "More max HP is not a loss: nothing breaks")
	EventBus.commander_hp_changed.emit(110, 130)
	await _wait(0.7)
	assert_true(bar.lost_parts() == 0 and is_equal_approx(bar._filled, 110.0 / 130.0), "A heal grows back")
	EventBus.commander_hp_changed.emit(5, 130)
	assert_true(bar._low, "Low HP warns")
	assert_true(bar.find_children("*", "Label", true, false).is_empty(), "No number is written on the bar")
	plate.free()


func test_place_and_view() -> void:
	print("\n[place]")
	var plate := await _plate()
	EventBus.commander_hp_changed.emit(100, 100)
	await get_tree().process_frame
	var head := _camera.unproject_position(_commander.global_position + Vector3.UP * plate.head)
	var box := plate._box.get_global_rect()
	assert_true(plate.visible and absf(box.get_center().x - head.x) < 2.0 and box.end.y <= head.y, "It stands over the commander's head")
	_commander.global_position = Vector3(3, 0, 1)
	await get_tree().process_frame
	await get_tree().process_frame
	head = _camera.unproject_position(_commander.global_position + Vector3.UP * plate.head)
	assert_true(absf(plate._box.get_global_rect().get_center().x - head.x) < 2.0, "And goes with the commander")
	EventBus.camera_view_changed.emit(&"THIRD_PERSON")
	await get_tree().process_frame
	assert_true(not plate.visible, "The third-person view has none")
	EventBus.camera_view_changed.emit(&"TOP_DOWN")
	await get_tree().process_frame
	assert_true(plate.visible, "Seen from above it is back")
	EventBus.commander_died.emit()
	await get_tree().process_frame
	assert_true(not plate.visible, "A dead commander has none")
	EventBus.commander_revived.emit()
	await get_tree().process_frame
	assert_true(plate.visible, "Revived, it is back")
	plate.free()


func test_combo() -> void:
	print("\n[last blow]")
	var plate := await _plate()
	EventBus.sword_combo_changed.emit(3, 7, 0.6)
	assert_true(plate._slashes._swings == 3 and plate._slashes._last == 7 and not plate._slashes.is_ready_to_blow(), "Three swings of seven are lit")
	EventBus.sword_combo_changed.emit(6, 7, 0.6)
	assert_true(plate._slashes.is_ready_to_blow(), "After six the last blow is next")
	EventBus.sword_combo_changed.emit(7, 7, 0.0)
	EventBus.sword_combo_changed.emit(0, 7, 0.0)
	assert_true(plate._slashes._swings == 0, "And it starts over")
	await _test_chain_is_felt(plate._slashes)
	# The commander says it itself while it swings.
	var told: Array[int] = []
	var listen := func(swings: int, _last: int, _hold: float) -> void: told.append(swings)
	EventBus.sword_combo_changed.connect(listen)
	_commander._apply_weapon(&"burn")
	_commander.set_physics_process(true)
	_commander._start_attack(1)
	for i in 6:
		await get_tree().physics_frame
	assert_true(1 in told, "A swing of the commander counts (%s)" % [told])
	EventBus.sword_combo_changed.disconnect(listen)
	_commander.set_physics_process(false)
	plate.free()


## The row grows and jolts harder with every swing, trembles before the last blow, and settles once the chain is lost.
func _test_chain_is_felt(row: PlateSlashes) -> void:
	await _wait(1.0)
	assert_true(is_equal_approx(row.row_scale(), 1.0) and is_zero_approx(row.place.get_rotation()), "Without a chain the row stands still")
	var sizes: Array[float] = []
	for swings: int in [1, 3, 6]:
		EventBus.sword_combo_changed.emit(swings, 7, 5.0)
		assert_true(row._jolt == 1.0, "Swing %d jolts it" % swings)
		await _wait(0.6)
		sizes.append(row.row_scale())
	assert_true(sizes[0] > 1.0 and sizes[1] > sizes[0] and sizes[2] > sizes[1] + 0.1, "It grows with the chain %s" % [sizes])
	var before := row.place.origin
	await _wait(0.05)
	assert_true(row.is_ready_to_blow() and row.is_processing() and row.place.origin != before, "With the last blow next it trembles")
	EventBus.sword_combo_changed.emit(7, 7, 0.0)
	await _wait(0.05)
	assert_true(row.row_scale() > sizes[2], "The blow makes it the biggest")
	EventBus.sword_combo_changed.emit(0, 7, 0.0)
	await _wait(1.2)
	assert_true(absf(row.row_scale() - 1.0) < 0.01 and not row.is_processing(), "And it is small and still again")


func test_cards() -> void:
	print("\n[cards]")
	var plate := await _plate()
	assert_true(plate._rows.is_empty(), "No row before a card gathers steps")
	EventBus.card_steps_changed.emit(&"kill_streak", 2, 5, 0.8, Color.ORANGE)
	assert_true(plate._rows.size() == 1 and plate._rows[&"kill_streak"].steps == 2 and not plate._rows[&"kill_streak"].is_full(), "Kill Streak shows two of five")
	EventBus.card_steps_changed.emit(&"spirit_charge", 6, 6, -1.0, Color.CYAN)
	assert_true(plate._rows.size() == 2 and plate._rows[&"spirit_charge"].is_full(), "Spirit Charge has a row of its own and is full")
	EventBus.card_steps_changed.emit(&"kill_streak", 0, 0, 0.0, Color.ORANGE)
	assert_true(not plate._rows.has(&"kill_streak"), "A card that is gone takes its row away")
	plate.free()


func test_loud_row() -> void:
	print("\n[Kill Streak bursts]")
	var plate := await _plate()
	EventBus.card_steps_changed.emit(&"kill_streak", 0, 5, -1.0, Color.ORANGE)
	EventBus.card_steps_changed.emit(&"spirit_charge", 0, 6, -1.0, Color.CYAN)
	var streak: PlateSteps = plate._rows[&"kill_streak"]
	var spirit: PlateSteps = plate._rows[&"spirit_charge"]
	assert_true(streak.cell_height > spirit.cell_height and not streak.is_bursting(), "Its row is the bigger one, and still")
	EventBus.card_steps_changed.emit(&"kill_streak", 1, 5, 1.0, Color.ORANGE)
	EventBus.card_steps_changed.emit(&"spirit_charge", 1, 6, -1.0, Color.CYAN)
	assert_true(streak.is_bursting() and not spirit.is_bursting(), "A kill bursts on it, a step of another card does not")
	assert_true(streak._color == plate.loud_colors[&"kill_streak"] and spirit._color == Color.CYAN, "In a colour of its own that stands off the ground")
	await _wait(0.1)
	assert_true(streak.scale.x > 1.0, "It swells")
	await _wait(0.6)
	assert_true(not streak.is_bursting() and is_equal_approx(streak.scale.x, 1.0), "And calms down")
	EventBus.card_steps_changed.emit(&"kill_streak", 5, 5, 1.0, Color.ORANGE)
	await _wait(0.7)
	EventBus.card_steps_changed.emit(&"kill_streak", 5, 5, 0.5, Color.ORANGE)
	assert_true(not streak.is_bursting(), "Time that runs out is no kill")
	EventBus.card_steps_changed.emit(&"kill_streak", 5, 5, 1.0, Color.ORANGE)
	assert_true(streak.is_bursting() and streak._won_from == 0, "With the row full a kill bursts all of it")
	EventBus.card_steps_changed.emit(&"kill_streak", 0, 5, -1.0, Color.ORANGE)
	assert_true(streak._fall < 1.0, "Lost steps fall")
	plate.free()


## A name a player gives has the row's room to itself: written smaller when it is long, and never over the strokes.
func test_name() -> void:
	print("\n[name]")
	var plate := await _plate()
	EventBus.sword_combo_changed.emit(0, 4, 0.0)
	var before := AuthService.display_name
	var sizes: Array[int] = []
	for given: String in ["Kha", "Nguyễn Văn Khang", "MMMMMMMMMMMMMMMM"]:
		AuthService.display_name = given
		EventBus.run_started.emit()
		await get_tree().process_frame
		await get_tree().process_frame
		sizes.append(plate._name.get_theme_font_size(&"font_size"))
		assert_true(plate._name.text == given and plate._name.get_rect().end.x <= plate._slashes.position.x and is_equal_approx(plate._box.size.x, plate._box.custom_minimum_size.x),
				"%s: beside the strokes, the bars as wide as ever" % given)
	assert_true(sizes[0] == plate._name_size and sizes[1] < sizes[0] and sizes[2] == plate.least_name_size, "The longer, the smaller, down to a size that can be read %s" % [sizes])
	AuthService.display_name = "Kha"
	EventBus.run_started.emit()
	await get_tree().process_frame
	assert_true(plate._name.get_theme_font_size(&"font_size") == plate._name_size, "A short one is big again")
	AuthService.display_name = before
	plate.free()


## The gold diamond with the level, its rim the XP.
func test_level() -> void:
	print("\n[level]")
	var plate := await _plate()
	var level := plate._level
	await get_tree().process_frame
	assert_true(level.get_rect().get_center().distance_to(plate._hp.position + Vector2(plate.level_at, plate._hp.size.y * 0.5)) < 1.0, "The diamond stands on the left end of the HP")
	EventBus.xp_changed.emit(25.0, 2, 50.0, 0)
	await _wait(1.2)
	assert_true(is_equal_approx(level.filled(), 0.5) and level._number.text == "2" and not level.is_celebrating(), "The rim fills with the XP, the number is the level")
	EventBus.level_up.emit(3, 1)
	EventBus.xp_changed.emit(6.0, 3, 60.0, 1)
	await _wait(0.2)
	assert_true(level.is_celebrating() and level._number.scale.x > 1.8 and level._number.text == "3", "A level up shakes it, and the number jumps up big")
	assert_true(level.filled() > 0.5, "The rim runs to its end first")
	await _wait(1.6)
	assert_true(not level.is_celebrating() and is_equal_approx(level.filled(), 0.1) and is_equal_approx(level._number.scale.x, 1.0)
			and is_zero_approx(level.rotation), "Then it stands still with what is left over (%.2f)" % level.filled())
	EventBus.xp_changed.emit(0.0, 9, 0.0, 0)
	await _wait(1.2)
	assert_true(level._number.text == tr(&"hud.xp.max") and is_equal_approx(level.filled(), 1.0), "At the cap the rim is full")
	EventBus.run_started.emit()
	assert_true(level.filled() == 0.0 and level._number.text == "0", "A new run starts from nothing")
	plate.free()


func test_calls() -> void:
	print("\n[rings]")
	var plate := await _plate()
	var dragon := plate.find_child("Dragon", true, false) as Control
	var allies := plate.find_child("Allies", true, false) as Control
	assert_true(not dragon.visible and not allies.visible, "No ring before a call")
	var name_label: Label = plate._name
	var low := plate._box.get_combined_minimum_size().y
	var bar := plate._hp.global_position.y
	EventBus.sword_call_changed.emit(&"DRAGON", &"OUT", 12.0, 12.0, 1)
	assert_true(dragon.visible and not allies.visible and dragon._number.text == "12", "The dragon is out: seconds until it leaves")
	await get_tree().process_frame
	assert_true(dragon.global_position.y + dragon.size.y <= name_label.global_position.y and plate._box.get_combined_minimum_size().y > low, "Its ring stands over the name")
	assert_true(absf(plate._hp.global_position.y - bar) <= 1.0, "The bars stay where they were (%.1f, %.1f)" % [bar, plate._hp.global_position.y])
	EventBus.sword_call_changed.emit(&"DRAGON", &"REST", 20.0, 20.0, 0)
	await _wait(0.3)
	assert_true(dragon.visible and dragon._number.text == "20" and dragon.seconds < 20.0, "It rests: seconds until it can be called again")
	EventBus.sword_call_changed.emit(&"DRAGON", &"GONE", 0.0, 0.0, 0)
	await get_tree().process_frame
	assert_true(dragon.visible, "Ready again, the ring lights up once")
	await _wait(dragon.ready_time + 0.2)
	assert_true(not dragon.visible and not plate._calls.visible and is_equal_approx(plate._hp.global_position.y, bar), "And goes, its row with it, the bars still in place")
	EventBus.sword_call_changed.emit(&"ALLIES", &"OUT", 30.0, 30.0, 4)
	assert_true(allies.visible and allies._many.text == "×4", "Ma Kiếm's units: how many and for how long")
	EventBus.sword_call_changed.emit(&"ALLIES", &"GONE", 0.0, 0.0, 0)
	await get_tree().process_frame
	assert_true(not allies.visible, "Gone with the last of them")
	plate.free()


func test_hud(phone: bool) -> void:
	print("\n[HUD, %s]" % ("phone" if phone else "computer"))
	PhoneInput.enabled = phone
	var hud := HUD.instantiate()
	add_child(hud)
	for i in 3:
		await get_tree().process_frame
	EventBus.commander_hp_changed.emit(80, 100)
	await get_tree().process_frame
	var plates := hud.find_children("*", "CommanderPlate", true, false)
	assert_true(plates.size() == 1 and (plates[0] as Control).visible, "The HUD has one plate")
	assert_true((plates[0] as Control).mouse_filter == Control.MOUSE_FILTER_IGNORE and plates[0].find_children("*", "Control", true, false).all(
			func(part: Control) -> bool: return part.mouse_filter == Control.MOUSE_FILTER_IGNORE), "It never takes a click or a touch")
	var portrait := hud.find_child("CommanderStatus", true, false) as Control
	assert_true(portrait != null and portrait.is_visible_in_tree(), "The panel at the top left stays")
	hud.free()
	PhoneInput.enabled = false
