extends Node
## Meta shop with a fake shop service. Press F6: the checks run first and print a summary (the save
## is only changed in memory and put back after), then click the window once and use the keys:
## 1: +100 prestige. 2: 30 prestige (not enough for most items). 3: all items back to level 0.
## 4: max out Commander HP. F: the next purchase fails / succeeds again. Number row or numpad;
## each key prints what it did in Output.

var _passed := 0
var _failed := 0
var _saved_profile: Dictionary
var _saved_meta: Dictionary

@onready var _fake: Node = $"../FakeServices"
@onready var _shop: Control = $"../MetaShop"

func _ready() -> void:
	_saved_profile = SaveManager.get_section(&"profile").duplicate(true)
	_saved_meta = SaveManager.get_section(&"meta").duplicate(true)
	await get_tree().process_frame
	await _run_checks()
	_reset_levels()
	_set_prestige(100)

func _exit_tree() -> void:
	_restore_save()

func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	match _key_of(key):
		KEY_1:
			_set_prestige(_shop.get_balance() + 100)
			print("[key 1] +100 prestige, now ", _shop.get_balance())
		KEY_2:
			_set_prestige(30)
			print("[key 2] prestige set to 30")
		KEY_3:
			_reset_levels()
			print("[key 3] every item back to level 0")
		KEY_4:
			_set_level("CMD_HP", 3)
			print("[key 4] Commander HP at max level")
		KEY_F:
			_fake.purchase_ok = not _fake.purchase_ok
			print("[key F] next purchase ", "succeeds" if _fake.purchase_ok else "fails")

## Numpad digits count as the number row ones.
func _key_of(key: InputEventKey) -> Key:
	if key.keycode >= KEY_KP_0 and key.keycode <= KEY_KP_9:
		return (KEY_0 + (key.keycode - KEY_KP_0)) as Key
	return key.keycode

func _set_prestige(value: int) -> void:
	SaveManager.get_section(&"profile")["prestige_balance"] = value
	_shop.refresh()

func _set_level(id: String, level: int) -> void:
	SaveManager.get_section(&"meta")["levels"][id] = level
	_shop.refresh()

func _reset_levels() -> void:
	for id in ["FORT_HP", "GOLD_PCT", "CMD_HP", "EMG_REPAIR", "CMD_LEVEL_CAP", "START_POTIONS", "FREE_REROLLS",
			"SWAP_COOLDOWN", "FALL_COST", "REVIVE_BUFF"]:
		SaveManager.get_section(&"meta")["levels"][id] = 0
	_shop.refresh()

## Puts back what the save held before the test, so nothing leaks into a later save.
func _restore_save() -> void:
	var profile := SaveManager.get_section(&"profile")
	var meta := SaveManager.get_section(&"meta")
	profile.clear()
	profile.merge(_saved_profile.duplicate(true))
	meta.clear()
	meta.merge(_saved_meta.duplicate(true))

func _row(index: int) -> ShopRow:
	return _shop.get_node("%Rows").get_child(index) as ShopRow

func _buy_button(index: int) -> Button:
	return _row(index).get_node("%BuyButton") as Button


func _run_checks() -> void:
	_reset_levels()
	_set_prestige(100)
	_check(not _shop.get_node("%Panel").visible, "counter starts closed")
	_shop.get_node("%StallButton").pressed.emit()
	_check(_shop.get_node("%Panel").visible, "stall opens counter")
	var rows := _shop.get_node("%Rows").get_children()
	_check(rows.size() == 14 and _row(0).visible and not _row(2).visible, "first two crates on the table")
	_check((_shop.get_node("%Balance") as Label).text.contains("100"), "balance shows")
	_check(not _buy_button(0).disabled and _row(0).get_node("%Price").text.contains("40"), "first upgrade price")
	_check(_row(0).tooltip_text.contains("5%"), "next effect in tooltip")
	_check(_row(0).get_tooltip(Vector2.ZERO) == "", "the engine tooltip never shows: it waits for its delay")
	_check(_row(0)._tip == null or not _row(0)._tip.visible, "no detail panel before the cursor arrives")
	_buy_button(0).mouse_entered.emit()
	_check(_row(0)._tip != null and _row(0)._tip.visible and _row(0)._tip_label.text.contains("5%"),
		"the detail panel shows at once when the cursor lands on the crate")
	_check(_row(0)._tip.top_level and _row(0)._tip.mouse_filter == Control.MOUSE_FILTER_IGNORE, "the panel floats above the table and never takes the mouse")
	_row(0)._hide_tip()
	_check(not _row(0)._tip.visible, "the detail panel hides again")
	_shop.get_node("%Next").pressed.emit()
	_check(_row(3).visible and not _row(0).visible, "next page reveals repair crate")
	_set_level("CMD_HP", 3)
	_check(_buy_button(2).disabled and _row(2).get_node("%Price").text == tr(&"shop.max"), "max level reads MAX")
	_set_level("CMD_HP", 0)
	_shop.get_node("%Prev").pressed.emit()
	_shop.get_node("%Next").pressed.emit()
	_shop.get_node("%Next").pressed.emit()
	await get_tree().process_frame
	_check(_buy_button(4).is_visible_in_tree() and _shop.get_viewport_rect().encloses(_buy_button(4).get_global_rect()), "last page shows the commander cap crate within the viewport")
	_check(_row(4).tooltip_text.contains("50") and _row(4).tooltip_text.contains("51"), "cap shows current and next effect")
	_set_level("CMD_LEVEL_CAP", 2)
	_check(_row(4).tooltip_text.contains(UiFormat.tr_fmt(&"shop.level", {"level": 2, "max": 15})) and _row(4).tooltip_text.contains("52"), "cap crate shows its rank out of 15")
	_check(_row(4).get_node("%Price").text.contains("160") and _row(4).tooltip_text.contains("60"), "cap crate shows price and shortfall")
	_set_level("CMD_LEVEL_CAP", ShopItem.MAX_INT)
	_check(_buy_button(4).disabled and _row(4).get_node("%Price").text == tr(&"shop.max") and not _row(4).tooltip_text.contains(UiFormat.tr_fmt(&"shop.next", {"effect": ""})), "max rank disables purchase and removes next effect")
	_set_level("CMD_LEVEL_CAP", 0)
	_shop.get_node("%Prev").pressed.emit()
	_shop.get_node("%Prev").pressed.emit()
	_set_prestige(30)
	_buy_button(0).pressed.emit()
	_check(_shop.get_node("%ResultBody").text == "Giá của mặt hàng: 40 danh vọng" and _fake.purchases == 0, "quote before purchase")
	_shop.go_back()
	_check(not _shop.get_node("%PurchasePopup").visible and _fake.purchases == 0, "cancel does not purchase")
	_buy_button(0).pressed.emit()
	_shop.get_node("%ConfirmBuy").pressed.emit()
	var popup := _shop.get_node("%PurchasePopup") as Control
	_check(popup.is_visible_in_tree() and _shop.get_node("%ResultBody").text.contains("10"), "shortfall shown in modal")
	_buy_button(1).pressed.emit()
	_check(_fake.purchases == 0 and _shop.get_node("%ResultBody").text.contains("10"), "second click blocked by modal")
	_shop.get_node("%Dismiss").pressed.emit()
	_set_prestige(100)
	_buy_button(0).pressed.emit()
	_shop.get_node("%ConfirmBuy").pressed.emit()
	_buy_button(1).pressed.emit()
	_check(_fake.purchases == 1 and _buy_button(1).disabled, "while one purchase runs, the other Buy buttons wait")
	await get_tree().process_frame
	await get_tree().process_frame
	_check(_shop.get_level(&"FORT_HP") == 1 and _shop.get_balance() == 60, "the purchase raises the level and takes the cost")
	_check(_row(0).tooltip_text.contains( UiFormat.tr_fmt(&"shop.level", {"level": 1, "max": 5})), "the row shows the new level")
	_check(popup.visible and _shop.get_node("%ResultTitle").text == "Mua thành công", "purchase success dialog")
	_shop.go_back()
	_fake.purchase_ok = false
	_buy_button(0).pressed.emit()
	_shop.get_node("%ConfirmBuy").pressed.emit()
	await get_tree().process_frame
	await get_tree().process_frame
	_check(popup.visible and _shop.get_node("%ResultTitle").text == "Mua thất bại" and _shop.get_balance() == 60, "a failed purchase shows the error and keeps the balance")
	_shop.go_back()
	_fake.purchase_ok = true
	_set_prestige(100)
	_buy_button(0).pressed.emit()
	_shop.get_node("%ConfirmBuy").pressed.emit()
	await get_tree().process_frame
	await get_tree().process_frame
	_check(popup.visible and _shop.get_node("%ResultTitle").text == "Mua thành công" and _shop.get_level(&"FORT_HP") == 2, "the next good purchase clears the error")
	_shop.go_back()
	var next := _shop.get_node("%Next") as BaseButton
	for i in 6:
		next.pressed.emit()
	await get_tree().process_frame
	_check(_row(13).get_node("%NameLabel").text == tr("shop.revive_buff.name") and _row(13).is_visible_in_tree()
			and _shop.get_viewport_rect().encloses(_buy_button(13).get_global_rect()), "the last page shows the revive buff crate within the viewport")
	_check(next.disabled, "and there is no page after it")
	print("test_meta_shop: %d passed, %d failed" % [_passed, _failed])

	if DisplayServer.get_name() == "headless":
		get_tree().quit(0 if _failed == 0 else 1)

func _check(ok: bool, label: String) -> void:
	if ok:
		_passed += 1
		print("  [PASS] ", label)
	else:
		_failed += 1
		print("  [FAIL] ", label)
