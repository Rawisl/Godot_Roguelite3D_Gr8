extends Node
## The weapon wheel, the swap cell and the dropped weapon card, on the real HUD with a real RunState.

const HUD := preload("res://ui/hud/hud.tscn")

var _passed := 0
var _failed := 0
var _alerts: Array = []
var _hud: CanvasLayer
var _rs: RunState
var _wheel: WeaponWheel
var _cell: WeaponSwapCell

func _ready() -> void:
	EventBus.alert_requested.connect(func(tier: int, key: StringName, _params: Dictionary) -> void:
		if key == &"alert.weapon_gained":
			_alerts.append(tier))
	_rs = RunState.new()
	add_child(_rs)
	_hud = HUD.instantiate()
	add_child(_hud)
	await get_tree().process_frame
	_wheel = _hud.find_child("WeaponWheel", true, false) as WeaponWheel
	_cell = _hud.find_child("WeaponSwapCell", true, false) as WeaponSwapCell
	test_wheel_sectors_and_cursor()
	test_wheel_picks()
	await test_cell()
	await test_cell_fit()
	await test_card()
	print("TEST SUMMARY: %d passed, %d failed" % [_passed, _failed])
	get_tree().quit(0 if _failed == 0 else 1)

func _new_run(ids: Array[StringName]) -> void:
	EventBus.run_started.emit()
	var owned: Array[StringName] = [RunState.BASE_WEAPON]
	owned.append_array(ids)
	_rs.owned_weapons = owned
	_rs.equipped_weapon = RunState.BASE_WEAPON
	_rs.weapon_durability.clear()
	_rs.weapon_swap_cd = 0.0
	_alerts.clear()

func _cursor_free() -> int:
	return get_tree().get_nodes_in_group(&"frees_cursor").size()

func test_wheel_sectors_and_cursor() -> void:
	_new_run([&"frost", &"swift"])
	_check(not _wheel.visible and _cursor_free() == 0, "a closed wheel asks for no cursor")
	EventBus.weapon_wheel_requested.emit(true, false)
	_check(_wheel.visible and _wheel.ids.size() == 3, "three weapons make three sectors")
	_check(_cursor_free() == 1, "an open wheel asks for the cursor")
	var matches := true
	for i in 3:
		matches = matches and _wheel.index_at(_wheel.sector_center(i)) == i
	_check(matches, "each sector centre maps to its own sector")
	_check(_wheel.index_at(_wheel.size * 0.5) == -1 and _wheel.index_at(Vector2.ZERO) == -1, "the hub and the outside are no sector")
	EventBus.weapon_wheel_requested.emit(false, false)
	_check(not _wheel.visible and _cursor_free() == 0, "closing gives the cursor back")

func _release_on(index: int) -> void:
	EventBus.weapon_wheel_requested.emit(true, false)
	var point := _wheel.sector_center(index) if index >= 0 else Vector2.ZERO
	# No motion event: the release alone has to read the cursor.
	_wheel.pointer = func() -> Vector2: return point
	EventBus.weapon_wheel_requested.emit(false, true)

func test_wheel_picks() -> void:
	_new_run([&"frost", &"swift"])
	_release_on(-1)
	_check(_rs.equipped_weapon == RunState.BASE_WEAPON and _rs.weapon_swap_cd == 0.0, "releasing outside the ring changes nothing")
	_release_on(0)
	_check(_rs.weapon_swap_cd == 0.0, "releasing on the weapon in hand changes nothing")
	_rs.weapon_durability[&"swift"] = 0
	_release_on(2)
	_check(_rs.equipped_weapon == RunState.BASE_WEAPON, "a broken weapon cannot be picked")
	_release_on(1)
	_check(_rs.equipped_weapon == &"frost" and _rs.weapon_swap_cd > 0.0, "releasing on the second sector equips it")

func test_cell() -> void:
	_new_run([&"frost", &"swift"])
	_check(_cell.tooltip_text == tr(&"weapon.sword_base.name") and _cell._wear_share < 0.0, "the base sword has no durability frame")
	_rs.equip_weapon(&"frost")
	_check(_cell.tooltip_text == tr(&"weapon.frost.name"), "the cell follows the held weapon")
	EventBus.weapon_durability_changed.emit(&"frost", 10, 40)
	_check(is_equal_approx(_cell._wear_share, 0.25), "the frame shows the held weapon's durability")
	await get_tree().process_frame
	await get_tree().process_frame
	_check((_cell.get_node("%Sweep") as CooldownSweep).ratio > 0.9, "the change cooldown runs on the cell")
	# A real hold of the key during the cooldown, through the same signal the commander sends.
	EventBus.weapon_swap_denied.emit(RunState.BLOCK_COOLDOWN, 20.0)
	_check(_cell.is_shaking() and _rs.equipped_weapon == &"frost", "a refused change shakes and keeps the weapon")

func test_cell_fit() -> void:
	_check(_cell.find_child("NameLabel", true, false) == null, "the cell writes no weapon name")
	await get_tree().create_timer(_cell.slide_time + 0.2, true, false, true).timeout
	var icon := _cell.get_node("%Icon") as TextureRect
	var key_cap := _cell.get_node("KeyCap") as Control
	var holder := icon.get_parent() as Control
	_check(is_zero_approx(icon.rotation) and icon.size.is_equal_approx(holder.size) and icon.texture == _cell.pictures[_cell._equipped],
			"the sword stands upright, all of it on the disc")
	_check(_cell.weapons.all(func(data: WeaponData) -> bool: return _cell.pictures.has(data.id)), "every weapon has a picture for the disc")
	_check(not (_cell.get_node("%OldIcon") as Control).visible, "after the fade one icon is left")

func test_card() -> void:
	_new_run([])
	var card := _cell.get_node("%Card") as Button
	var spark := _cell.get_node("%Spark") as Control
	_rs.grant_weapon(&"burn")
	_check(card.visible and _cell.is_card_shown(), "a gained weapon shows its card")
	_check(_alerts == [int(Enums.AlertTier.T3)], "one tier 3 alert")
	_check(not get_tree().paused, "the card does not pause")
	await get_tree().create_timer(_cell.flip_time + _cell.card_hold - 0.4, true, false, true).timeout
	_check(card.visible, "the card holds")
	await get_tree().create_timer(0.4 + _cell.fly_time + 0.4, true, false, true).timeout
	_check(not _cell.is_card_shown(), "then it flies into the cell and is gone")
	_rs.grant_weapon(&"frost")
	card.pressed.emit()
	_check(not card.visible and spark.visible, "a click skips straight to the flight")
	await get_tree().create_timer(_cell.fly_time + 0.4, true, false, true).timeout
	_check(not _cell.is_card_shown(), "the spark lands")

func _check(ok: bool, what: String) -> void:
	if ok:
		_passed += 1
		print("[PASS] " + what)
	else:
		_failed += 1
		print("[FAIL] " + what)
