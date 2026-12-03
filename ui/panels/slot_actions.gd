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
## above, then the service's own lock outside PREP while in-combat building is not in yet.
static func transaction_block(service: BuildService) -> StringName:
	var reason := blocked_reason()
	if reason != &"" or service == null:
		return reason
	# TODO(Ender-Via): BuildService.can_transact() (true whenever building is allowed, PREP or combat) replaces this PREP check once the PREP lock is lifted.
	var ready: bool = service.call(&"can_transact") if service.has_method(&"can_transact") else service.is_prep()
	return &"" if ready else &"NOT_PREP"


static func blocked_text(reason: StringName) -> String:
	match reason:
		&"PAUSED":
			return TranslationServer.translate(&"panel.paused_read_only")
		&"HAZARD":
			return TranslationServer.translate(&"panel.in_hazard")
		&"NOT_PREP":
			return TranslationServer.translate(&"panel.prep_only")
	return ""


## Reclaim of the tower on this slot: {available, refund, left} with left the share of the
## window still open (1 just after placing, 0 when it closed). Empty when there is nothing to
## reclaim.
static func reclaim_info(service: BuildService, slot_id: StringName) -> Dictionary:
	# TODO(Ender-Via): BuildService.get_reclaim_info(slot_id) -> {available, refund, left} lands with the in-combat build work; until then Reclaim stays hidden.
	if service == null or not service.has_method(&"get_reclaim_info"):
		return {}
	return service.call(&"get_reclaim_info", slot_id)


static func reclaim(service: BuildService, slot_id: StringName) -> bool:
	if service == null or not service.has_method(&"reclaim"):
		return false
	return service.call(&"reclaim", slot_id)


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
		if blocked_reason() != &"" or service.get_tower_info(slot_id).is_empty():
			return false
		return not reclaiming or bool(reclaim_info(service, slot_id).get("available", false))
	dialog.setup(title, &"dialog.sell.body",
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
