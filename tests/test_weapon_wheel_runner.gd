extends Node
## The weapon wheel, the swap cell and a new weapon in it, on the real HUD with a real RunState.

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
	await test_new_weapon()
	await test_repair_button_rests()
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
	var icon := _cell.get_node("%Icon") as RoundPicture
	var key_cap := _cell.get_node("KeyCap") as Control
	var holder := icon.get_parent() as Control
	_check(is_zero_approx(icon.rotation) and icon.size.is_equal_approx(holder.size) and icon.texture == _cell.pictures[_cell._equipped],
			"the sword stands upright, all of it on the disc")
	_check(_cell.weapons.all(func(data: WeaponData) -> bool: return _cell.pictures.has(data.id)), "every weapon has a picture for the disc")
	_check(not (_cell.get_node("%OldIcon") as Control).visible, "after the fade one icon is left")
	_check(holder.clip_children == CanvasItem.CLIP_CHILDREN_DISABLED, "the disc is cut without a layer of its own")

## The scene of pulling a sword out has told of it, so the HUD only flashes the cell and says its name.
func test_new_weapon() -> void:
	_new_run([])
	_rs.grant_weapon(&"burn")
	var content := _cell.get_node("%Content") as Control
	_check(content.modulate.r > 1.0, "a gained weapon makes the cell flash")
	_check(_cell.find_children("Card*", "", true, false).is_empty(), "with no card over the battle")
	_check(_alerts == [int(Enums.AlertTier.T3)], "one tier 3 alert")
	_check(not get_tree().paused, "nothing pauses")
	await get_tree().create_timer(_cell.flash_time + 0.2, true, false, true).timeout
	_check(content.modulate == Color.WHITE, "then it is as before")

## The repair button is drawn again when something on it changes, not every frame.
func test_repair_button_rests() -> void:
	var button := _hud.find_child("EmergencyRepair", true, false) as Control
	var drawn := [0]
	for part: String in ["%Fan", "%Marks"]:
		(button.get_node(part) as Control).draw.connect(func() -> void: drawn[0] += 1)
	for i in 5:
		await get_tree().process_frame
	drawn[0] = 0
	for i in 10:
		await get_tree().process_frame
	_check(drawn[0] == 0, "a repair button that stands still is not drawn again")
	EventBus.emergency_repair_charge_granted.emit(1)
	for i in 3:
		await get_tree().process_frame
	_check(drawn[0] > 0, "a new charge draws it again")
	drawn[0] = 0
	EventBus.skill_cooldown_changed.emit(button.SKILL_ID, 5.0, 5.0)
	for i in 3:
		await get_tree().process_frame
	_check(drawn[0] > 0, "and so does its wait")

func _check(ok: bool, what: String) -> void:
	if ok:
		_passed += 1
		print("[PASS] " + what)
	else:
		_failed += 1
		print("[FAIL] " + what)
