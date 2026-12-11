extends MarginContainer
## Meta shop: the prestige balance and permanent upgrades. Levels and the balance are
## read from the save; buying is left to the shop service, which checks the balance, raises the
## level and saves in one step. One purchase at a time: every Buy button waits for the answer.

## Sent instead of leaving for the main menu when the shop sits on the board in the menu room.
signal closed

const PROFILE := &"profile"
const META := &"meta"

## The items the shop shows, in order. Items not built yet stay out of this list.
@export var items: Array[ShopItem] = []

## Set before the shop enters the tree: it then sits on the board behind the bar in the menu
## room, with no street, no frame and no table of its own, and Back closes it in place.
var in_room := false
## In the room: returns the board's rect on screen, so the crates follow it at any window shape.
var board_rect := Callable()
## Back button in the room: from the left and bottom screen edges, as on the settings screen.
@export var room_back_margin := Vector2(112, 68)

var _focus_tween: Tween
var _table_tween: Tween
var _closing := false
const TABLE_FADE_TIME := 0.44
var _page := 0
var _busy := false
var _pending_index := -1
var _quoted_cost := 0

@onready var _title: Label = %Title
@onready var _balance: Label = %Balance
@onready var _rows: HBoxContainer = %Rows
@onready var _popup: Control = %PurchasePopup
var _return_button: Button
@onready var _back: Button = %Back

func _ready() -> void:
	BookDiscovery.currency("menu.meta_shop")
	%StallButton.pressed.connect(_toggle_stall)
	%CloseStall.pressed.connect(go_back)
	%Panel.item_rect_changed.connect(_center_signs)
	%Header.sort_children.connect(_center_signs, CONNECT_DEFERRED)
	%Prev.pressed.connect(_turn_page.bind(-1))
	%Next.pressed.connect(_turn_page.bind(1))
	_title.text = tr(&"menu.meta_shop")
	_back.text = tr(&"menu.back")
	%ConfirmBuy.pressed.connect(_confirm_purchase)
	%Dismiss.pressed.connect(_dismiss_result)
	%StallButton.accessibility_name = tr(&"shop.fox_stall")
	%Prev.accessibility_name = tr(&"shop.prev_stall")
	%Next.accessibility_name = tr(&"shop.next_stall")
	%CloseStall.accessibility_name = tr(&"shop.close_stall")
	%CloseStall.tooltip_text = tr(&"shop.close_stall")
	_back.pressed.connect(go_back)
	var rows := _rows.get_children()
	for i in rows.size():
		(rows[i] as ShopRow).buy_pressed.connect(_ask_to_buy.bind(i))
	EventBus.prestige_balance_changed.connect(_on_balance_changed)
	EventBus.meta_item_purchased.connect(_on_item_purchased)
	SaveManager.save_loaded.connect(refresh)
	refresh()
	if in_room:
		_set_up_room()
	_back.grab_focus()

## No street to click: the crates come straight onto the board.
func _set_up_room() -> void:
	%Street.hide()
	%Background.self_modulate.a = 0.0
	%Stall.hide()
	%Panel.draw_table = false
	%CloseStall.hide()
	# Back sits where the settings screen keeps it: bottom left of the screen, not on the board.
	_back.reparent(%Background)
	_back.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	var back_size := _back.custom_minimum_size
	_back.offset_left = room_back_margin.x
	_back.offset_right = room_back_margin.x + back_size.x
	_back.offset_bottom = -room_back_margin.y
	_back.offset_top = -room_back_margin.y - back_size.y
	_fit_to_board()
	get_viewport().size_changed.connect(_fit_to_board)
	_toggle_stall()

## Sets the crate margins from the board's corners as the room camera sees them.
func _fit_to_board() -> void:
	if not board_rect.is_valid():
		return
	var board: Rect2 = board_rect.call()
	var screen := get_viewport_rect().size
	var margin: MarginContainer = %Margin
	margin.add_theme_constant_override(&"margin_left", roundi(board.position.x))
	margin.add_theme_constant_override(&"margin_top", roundi(board.position.y))
	margin.add_theme_constant_override(&"margin_right", roundi(screen.x - board.end.x))
	margin.add_theme_constant_override(&"margin_bottom", roundi(screen.y - board.end.y))

func _center_signs() -> void:
	if not %Header.visible:
		return
	var panel: Control = %Panel
	var header: Control = %Header
	var plaques_center := (_title.position.x + _balance.position.x + _balance.size.x) * 0.5
	header.global_position.x = panel.global_position.x + panel.size.x * 0.5 - plaques_center

func _toggle_stall() -> void:
	if _closing or _popup.visible:
		return
	var opening: bool = not %Panel.visible
	if _table_tween:
		_table_tween.kill()
	if _focus_tween:
		_focus_tween.kill()
	_focus_tween = create_tween().set_ignore_time_scale(true)
	_focus_tween.tween_property(%Street.material, "shader_parameter/shop_focus",
			1.0 if opening else 0.0, 0.16 if opening else 0.62)
	_table_tween = create_tween().set_ignore_time_scale(true)
	if not opening:
		_collapse_stall()
		return
	%Panel.show()
	%Header.show()
	_center_signs()
	%CloseStall.disabled = false
	%Header.mount_signs()
	%ClosedSpace.hide()
	%Panel.modulate.a = 0.0
	AudioManager.play(&"table_chisel")
	_table_tween.tween_property(%Panel, "modulate:a", 1, TABLE_FADE_TIME).set_trans(Tween.TRANS_SINE)
	var delay := TABLE_FADE_TIME
	for row: ShopRow in _rows.get_children():
		if row.visible:
			row.drop_after(delay)
			delay += 0.12

func _collapse_stall() -> void:
	_closing = true
	%CloseStall.disabled = true
	var removal_time: float = %Header.remove_signs()
	var panel: Control = %Panel
	panel.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
	panel.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
	%StallButton.grab_focus()
	var delay := removal_time + 0.14
	var direction := -1.0
	for row: ShopRow in _rows.get_children():
		if row.visible:
			row.topple(delay, direction)
			delay += 0.08
			direction = -direction
	_table_tween.tween_interval(removal_time)
	_table_tween.tween_property(panel, "collapse", 0.22, 0.14).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	_table_tween.tween_property(panel, "collapse", 1.0, 0.29).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_table_tween.parallel().tween_callback(AudioManager.play.bind(&"table_collapse"))
	_table_tween.tween_property(panel, "modulate:a", 0.0, 0.21)
	_table_tween.tween_callback(_finish_collapse)

func _finish_collapse() -> void:
	%Panel.hide()
	%Header.hide()
	%ClosedSpace.show()
	%Panel.collapse = 0.0
	%Panel.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED
	%Panel.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_INHERITED
	for row: ShopRow in _rows.get_children():
		row.reset_arrival()
	_closing = false

func go_back() -> void:
	if _popup.visible:
		_dismiss_result()
		return
	if in_room:
		closed.emit()
		return
	if %Panel.visible:
		_toggle_stall()
		%StallButton.grab_focus()
		return
	GameState.change_state(GameState.AppState.MAIN_MENU)

func _turn_page(direction: int) -> void:
	if _closing:
		return
	if _table_tween:
		_table_tween.kill()
	%Panel.modulate.a = 1.0
	for row: ShopRow in _rows.get_children():
		row.reset_arrival()
	_page += direction
	refresh()
	(%Next if direction < 0 else %Prev).grab_focus()

func refresh() -> void:
	var balance := get_balance()
	_balance.text = UiFormat.tr_fmt(&"shop.balance", {"value": balance})
	%Prev.disabled = _page == 0
	%Next.disabled = (_page + 1) * 2 >= items.size()
	var rows := _rows.get_children()
	for i in rows.size():
		var row := rows[i] as ShopRow
		row.visible = i < items.size() and i / 2 == _page
		if row.visible:
			row.show_item(items[i], get_level(items[i].id), balance, _busy)

func get_balance() -> int:
	return int(SaveManager.get_section(PROFILE).get("prestige_balance", 0))

func get_level(id: StringName) -> int:
	var levels: Dictionary = SaveManager.get_section(META).get("levels", {})
	return int(levels.get(String(id), 0))

func _service() -> Node:
	return get_tree().get_first_node_in_group(&"meta_shop_service")

## Explain the shortfall immediately. The service validates the actual transaction.
func _ask_to_buy(index: int) -> void:
	if _closing or _popup.visible or _busy or index >= items.size():
		return
	_return_button = _rows.get_child(index).get_node("%BuyButton")
	var item := items[index]
	var cost := item.get_next_cost(get_level(item.id))
	if cost < 0:
		return
	_pending_index = index
	_quoted_cost = cost
	%ConfirmBuy.show()
	%Dismiss.custom_minimum_size.x = 0.0
	%Dismiss.text = tr(&"dialog.cancel")
	%ResultTitle.text = UiFormat.tr_fmt(&"shop.confirm.title", {"name": tr(item.name_key)})
	%ResultBody.text = UiFormat.tr_fmt(&"shop.confirm.body", {"price": UiFormat.tr_fmt(&"shop.price", {"cost": cost})})
	_open_popup()

func _confirm_purchase() -> void:
	if _pending_index < 0 or _busy:
		return
	var item := items[_pending_index]
	_pending_index = -1
	var cost := item.get_next_cost(get_level(item.id))
	if cost != _quoted_cost:
		_show_result(false, tr(&"shop.changed"))
		return
	var shortfall := cost - get_balance()
	if shortfall > 0:
		_show_result(false, UiFormat.tr_fmt(&"shop.need", {"value": shortfall}))
		return
	var service := _service()
	if service == null or not service.has_method(&"purchase"):
		_show_result(false, tr(&"shop.error"))
		return
	_busy = true
	%ConfirmBuy.disabled = true
	%Dismiss.disabled = true
	refresh()
	var ok: bool = await service.call(&"purchase", item.id)
	_busy = false
	%ConfirmBuy.disabled = false
	%Dismiss.disabled = false
	if ok:
		_show_result(true, "%s · %s" % [tr(item.name_key), UiFormat.tr_fmt(&"shop.level", {"level": get_level(item.id), "max": item.get_max_level()})])
	else:
		_show_result(false, tr(&"shop.error"))
	refresh()

func _on_balance_changed(_value: int) -> void:
	refresh()

func _on_item_purchased(_item_id: StringName, _new_level: int) -> void:
	refresh()

func _show_result(success: bool, message: String) -> void:
	%ResultTitle.text = tr(&"shop.result.ok") if success else tr(&"shop.result.fail")
	%ResultBody.text = message
	# Close alone spans what Buy and Cancel took together, so the card keeps its shape.
	if %ConfirmBuy.visible:
		var gap := float((%ConfirmBuy.get_parent() as BoxContainer).get_theme_constant(&"separation"))
		%Dismiss.custom_minimum_size.x = %ConfirmBuy.get_combined_minimum_size().x + gap + %Dismiss.get_combined_minimum_size().x
	%ConfirmBuy.hide()
	%Dismiss.text = tr(&"dialog.close")
	_open_popup()

func _open_popup() -> void:
	%CloseStall.disabled = true
	$Margin.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
	%StallButton.focus_mode = Control.FOCUS_NONE
	_popup.show()
	%Dismiss.grab_focus()

func _dismiss_result() -> void:
	if _busy:
		return
	_pending_index = -1
	_popup.hide()
	%CloseStall.disabled = false
	$Margin.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED
	%StallButton.focus_mode = Control.FOCUS_ALL
	if _return_button.is_visible_in_tree() and not _return_button.disabled:
		_return_button.grab_focus()
	else:
		_back.grab_focus()
