class_name SlotActions
extends RefCounted
## What the player may do with one slot right now, shared by the Build and Tower panels
## (Commander) and the slot wheel (Frontline), so both always agree. BuildService still checks
## every transaction again when it runs; this only decides what the UI greys out and why.

const CONFIRM_DIALOG := preload("res://ui/screens/confirm_dialog.tscn")

## Why every transaction button is grey, or &"" when they follow the service. Paused (the pause
## menu or the boss intro) shows panels read only; inside the Hazard Trial no slot can be touched.
static func blocked_reason() -> StringName:
	if TimeManager.is_paused:
		return &"PAUSED"
	if GameState.wave_state == &"HAZARD_TRIAL":
		return &"HAZARD"
	return &""


## Why transactions on slots are refused right now, &"" when they may go ahead: the UI reasons
## above, then the service's own rule (it also refuses during the boss intro).
static func transaction_block(service: BuildService) -> StringName:
	var reason := blocked_reason()
	if reason != &"" or service == null:
		return reason
	match service.get_operate_block_reason():
		BuildService.PAUSED:
			return &"PAUSED"
		BuildService.IN_HAZARD:
			return &"HAZARD"
		BuildService.NO_MANAGE:
			return &"NO_MANAGE"
	return &""


static func blocked_text(reason: StringName) -> String:
	match reason:
		&"PAUSED":
			return TranslationServer.translate(&"panel.paused_read_only")
		&"HAZARD", &"IN_HAZARD":
			return TranslationServer.translate(&"panel.in_hazard")
		&"NO_MANAGE":
			return TranslationServer.translate(&"panel.no_manage")
	return ""


## Why a tower cannot be built, for each reason of BuildService.get_build_options() and the
## transaction blocks. Unknown reasons give no text.
static func build_reason_text(reason: StringName) -> String:
	match reason:
		&"GROUND_FULL":
			return UiFormat.tr_fmt(&"panel.build.ground_full", {"max": GameConfig.max_ground_buildings})
		&"HEAL_LIMIT":
			return UiFormat.tr_fmt(&"panel.build.heal_limit", {"max": GameConfig.heal_tower_max_count})
		&"BLOCKS_PATH":
			return TranslationServer.translate(&"panel.build.blocks_path")
		&"TUTORIAL":
			return TranslationServer.translate(&"panel.build.tutorial")
		&"ENEMY_IN_CELL":
			return TranslationServer.translate(&"panel.build.enemy_in_cell")
	return blocked_text(reason)


## Reclaim of the tower on this slot: {available, refund, left} with left the share of the
## window still open (1 just after placing, 0 when it closed). Empty when there is no tower or the
## tower never had a window (starter towers).
static func reclaim_info(service: BuildService, slot_id: StringName) -> Dictionary:
	if service == null:
		return {}
	var info := service.get_tower_info(slot_id)
	if info.is_empty():
		return {}
	var time_left := float(info.get("reclaim_time_left", 0.0))
	var window := GameConfig.reclaim_window
	return {
		"available": bool(info.get("can_reclaim", false)) and transaction_block(service) == &"",
		"refund": int(info.get("reclaim_value", 0)),
		"left": clampf(time_left / window, 0.0, 1.0) if window > 0.0 else 0.0,
	}


## Reclaim button with the thin bar under it that shows the share of the window still open.
## The Tower and Heal station panels add the returned box next to Sell.
static func make_reclaim_box(on_pressed: Callable) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override(&"separation", 2)
	var button := PanelButton.new()
	button.name = &"Reclaim"
	button.glyph = preload("res://art/icons/ui/reclaim_icon.svg")
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(on_pressed)
	box.add_child(button)
	var bar := ProgressBar.new()
	bar.name = &"Window"
	bar.max_value = 1.0
	bar.step = 0.0
	bar.show_percentage = false
	bar.custom_minimum_size.y = 4
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(bar)
	return box


## Shows the box from make_reclaim_box while the window is open, hides it once it closed or for a
## tower that never had one. A tower that already fired or lost HP keeps the button greyed.
static func show_reclaim(box: Control, service: BuildService, slot_id: StringName) -> void:
	var info := reclaim_info(service, slot_id)
	var left := float(info.get("left", 0.0))
	box.visible = left > 0.0
	if not box.visible:
		return
	var button := box.get_node(^"Reclaim") as PanelButton
	button.disabled = not bool(info.get("available", false))
	button.set_lines(UiFormat.tr_fmt(&"panel.tower.reclaim", {"gold": int(info.get("refund", 0))}))
	(box.get_node(^"Window") as ProgressBar).value = left


static func reclaim(service: BuildService, slot_id: StringName) -> bool:
	return service != null and service.reclaim(slot_id)


## Sell or Reclaim confirmation in the dock. The game keeps running while it is open; confirming
## checks the tower again, so a tower destroyed meanwhile (or a closed reclaim window) cancels.
## Returns the dialog, or null when another dialog is already open.
static func confirm_sale(service: BuildService, slot_id: StringName, reclaiming: bool) -> Control:
	var info := service.get_tower_info(slot_id)
	if info.is_empty():
		return null
	var refund: int = info.sell_value
	if reclaiming:
		refund = int(reclaim_info(service, slot_id).get("refund", 0))
	var dialog := CONFIRM_DIALOG.instantiate()
	var title := &"dialog.reclaim.title" if reclaiming else &"dialog.sell.title"
	var still_valid := func() -> bool:
		if transaction_block(service) != &"" or service.get_tower_info(slot_id).is_empty():
			return false
		return not reclaiming or bool(reclaim_info(service, slot_id).get("available", false))
	var body := &"dialog.reclaim.body" if reclaiming else &"dialog.sell.body"
	dialog.setup(title, body,
		{"name": TranslationServer.translate((info.data as TowerData).display_name), "level": info.level, "gold": refund},
		true, still_valid)
	dialog.confirmed.connect(func() -> void:
		if reclaiming:
			reclaim(service, slot_id)
		else:
			service.sell(slot_id))
	if not ScreenManager.open_dialog(dialog):
		return null
	return dialog
