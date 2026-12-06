class_name SlotWheel
extends Control
## Frontline slot wheel. Standing within GameConfig.slot_wheel_range of a slot, one press of
## slot_wheel opens it: in the third-person view as a ring of four cells split like a +: Build,
## Upgrade, Sell, Reclaim; in the top-down view as the slot's dock panel. Build turns the ring into
## the list of towers; the centre goes back. With more than four towers the left cell turns the
## page. The wheel closes on a second press, when the commander walks out of range, is stunned or
## dies, the mode switches, the game pauses, the commander enters the Hazard Trial, or Esc. A Sell or
## Reclaim confirmation it opened stays open after the wheel closes. The game never pauses for it.

signal opened(slot_id: StringName)
signal closed

enum Page { MAIN, BUILD }
## Cell order around the ring: top, right, bottom, left.
enum Cell { BUILD, UPGRADE, SELL, RECLAIM }

const GOLD_ICON := preload("res://art/icons/gold_icon.png")
const LOCK_ICON := preload("res://art/icons/lock_icon.png")
const REFRESH_INTERVAL := 0.1
## Layout on the 1920 x 1080 reference screen; scaled with the viewport height.
const REFERENCE_HEIGHT := 1080.0
const CENTRE := Vector2(960, 520)
const RADIUS := 320.0
const INNER_RADIUS := 104.0

@export_group("Colours")
@export var cell_fill := Color(0.11, 0.12, 0.15, 0.86)
@export var cell_hover := Color(0.27, 0.22, 0.13, 0.92)
@export var cell_locked := Color(0.07, 0.08, 0.10, 0.62)
## A locked cell under the mouse: lighter, so the reason line is easy to read.
@export var cell_locked_hover := Color(0.17, 0.18, 0.22, 0.75)
@export var rim := Color("#474d5a")
@export var rim_hover := Color("#e8c25a")
@export var centre_fill := Color(0.07, 0.08, 0.1, 0.92)
@export var text_colour := Color("#f2efe6")
@export var gold_colour := Color("#e8c25a")
@export var muted_colour := Color(0.95, 0.94, 0.9, 0.4)
## Line under a locked cell that says why it is locked.
@export var reason_colour := Color(0.95, 0.72, 0.62, 0.9)
## Reclaim countdown: darker than the cell, swept from the rim inwards.
@export var sweep_colour := Color(0, 0, 0, 0.38)

var slot_id: StringName = &""
var page := Page.MAIN
var hovered := -1  # cell index, 4 for the centre, -1 for none
var cells: Array[Dictionary] = []
var centre_lines: PackedStringArray = []

var _next_refresh := 0.0
var _mode: StringName = &"FRONTLINE"
var _build_options: Array[Dictionary] = []
var _build_page := 0
## Slot whose dock panel the key opened, closed again when the commander walks away.
var _dock_slot: StringName = &""
## Slot carrying the focus ring.
var _focused: Slot = null

@onready var _ring: RangeRing = get_node_or_null("%RangeRing")


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group(&"slot_wheel")
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	hide()
	EventBus.commander_mode_changed.connect(_on_mode_changed)
	EventBus.hazard_trial_entered.connect(close.unbind(2))
	EventBus.pause_changed.connect(_on_pause_changed)
	EventBus.gold_changed.connect(func(_gold: int) -> void: _refresh())


func is_open() -> bool:
	return visible


## The slot the wheel has open, or the one it would open now; null when it cannot open.
func focus_slot() -> Slot:
	if is_open():
		var service := _service()
		return service.find_slot(slot_id) if service != null else null
	return nearest_slot() if _can_open() else null


func _process(_delta: float) -> void:
	_step_wheel()
	_update_focus()


## Moves the focus ring when the slot in focus changes.
func _update_focus() -> void:
	var slot := focus_slot()
	var previous: Slot = _focused if is_instance_valid(_focused) else null
	if slot == previous:
		return
	if previous != null:
		previous.set_ring_focus(false)
	_focused = slot
	if slot != null:
		slot.set_ring_focus(true)


func _step_wheel() -> void:
	_watch_dock()
	if not is_open():
		return
	if not _can_stay():
		close()
		return
	if TimeManager.real_time >= _next_refresh:
		_refresh()
	_update_hover(get_local_mouse_position())


## The key: closes an open wheel, otherwise opens the nearest slot, as the wheel in third person
## and as its dock panel in the top-down view.
func press_key() -> void:
	if is_open():
		close()
		return
	if not _can_open():
		return
	var slot := nearest_slot()
	var rig := get_tree().get_first_node_in_group(&"camera_rig") as CameraRig
	if rig != null and rig.is_third_person():
		open(slot.slot_id)
		return
	var selection := _selection()
	if selection == null:
		return
	selection.open_slot_panel(slot)
	_dock_slot = selection.selected_slot


## A dock panel opened by the key is a Frontline panel: it closes under the same rules as the wheel.
func _watch_dock() -> void:
	if _dock_slot == &"":
		return
	var selection := _selection()
	if selection == null or selection.selected_slot != _dock_slot:
		_dock_slot = &""
		return
	if _mode == &"FRONTLINE" and not _stays_by(_dock_slot):
		_dock_slot = &""
		selection.clear_selection()


func open(id: StringName) -> void:
	slot_id = id
	page = Page.MAIN
	hovered = -1
	show()
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_to_group(&"frees_cursor")
	_refresh()
	opened.emit(id)


func close() -> void:
	if not is_open():
		return
	hide()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	remove_from_group(&"frees_cursor")
	_hide_preview()
	slot_id = &""
	hovered = -1
	closed.emit()


## The slot whose centre is closest to the commander, within range; the smaller slot_id wins a
## tie. Null when none is in range.
func nearest_slot() -> Slot:
	var commander := _commander()
	if commander == null:
		return null
	var reach := GameConfig.slot_wheel_range
	var best: Slot = null
	var best_distance := reach
	for slot: Slot in get_tree().get_nodes_in_group(&"slot"):
		if not slot.is_visible_in_tree():
			continue
		var distance := _flat_distance(commander.global_position, slot.global_position)
		var tied := best != null and is_equal_approx(distance, best_distance)
		if tied and String(slot.slot_id) > String(best.slot_id):
			continue
		if distance <= best_distance or tied:
			best_distance = distance
			best = slot
	return best


func _can_open() -> bool:
	if _mode != &"FRONTLINE" or ScreenManager.has_dialog():
		return false
	if SlotActions.blocked_reason() != &"":
		return false
	var commander := _commander()
	if commander == null or commander.get(&"is_dead") == true or commander.get(&"is_stunned") == true:
		return false
	if _is_in_town(commander):
		return false
	return nearest_slot() != null


## The wall slots are within reach of the quarter behind the wall; the wheel does not open from there.
func _is_in_town(commander: Node) -> bool:
	return commander.has_method(&"is_in_town") and commander.is_in_town()


func _can_stay() -> bool:
	if _mode != &"FRONTLINE" or SlotActions.blocked_reason() != &"" or ScreenManager.has_dialog():
		return false
	return _stays_by(slot_id)


## The commander is alive, not stunned and still in reach of the slot.
func _stays_by(id: StringName) -> bool:
	var commander := _commander()
	var service := _service()
	if commander == null or service == null or commander.get(&"is_dead") == true or commander.get(&"is_stunned") == true \
			or _is_in_town(commander):
		return false
	var slot := service.find_slot(id)
	return slot != null and _flat_distance(commander.global_position, slot.global_position) <= GameConfig.slot_wheel_range


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"slot_wheel") and not event.is_echo():
		press_key()
		get_viewport().set_input_as_handled()
		return
	if is_open() and event.is_action_pressed(&"ui_cancel"):
		close()
		get_viewport().set_input_as_handled()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_update_hover(event.position)
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_update_hover(event.position)
		press(hovered)
		accept_event()


## Acts on one cell (0..3) or the centre (4), as a click does.
func press(index: int) -> void:
	if index == 4:
		if page == Page.BUILD:
			show_page(Page.MAIN)
		return
	if index < 0 or index >= cells.size() or cells[index].locked:
		return
	var service := _service()
	if service == null:
		return
	if page == Page.BUILD:
		if cells[index].get("next_page", false):
			_build_page += 1
			hovered = -1
			_hide_preview()
			_refresh()
			return
		var option: Dictionary = cells[index].option
		service.build(slot_id, (option.data as TowerData).id, option.level)
		show_page(Page.MAIN)
		return
	match index:
		Cell.BUILD:
			show_page(Page.BUILD)
		Cell.UPGRADE:
			service.upgrade(slot_id)
			_refresh()
		Cell.SELL:
			if cells[index].get("ruined", false):
				service.clear_rubble(slot_id)
				_refresh()
			else:
				_confirm(service, false)
		Cell.RECLAIM:
			_confirm(service, true)


func show_page(new_page: Page) -> void:
	page = new_page
	_build_page = 0
	hovered = -1
	_hide_preview()
	_refresh()


## The confirmation lives on the dialog layer, so the wheel can close without taking it along.
func _confirm(service: BuildService, reclaiming: bool) -> void:
	var id := slot_id
	close()
	SlotActions.confirm_sale(service, id, reclaiming)


func _refresh() -> void:
	_next_refresh = TimeManager.real_time + REFRESH_INTERVAL
	if not is_open():
		return
	var service := _service()
	if service == null:
		return
	if page == Page.BUILD:
		_fill_build_page(service)
	else:
		_fill_main_page(service)
	queue_redraw()


func _fill_main_page(service: BuildService) -> void:
	var slot := service.find_slot(slot_id)
	var info := service.get_tower_info(slot_id)
	var block := SlotActions.transaction_block(service)
	var occupied := not info.is_empty()
	var ruined := slot != null and slot.state == Enums.SlotState.RUINED
	cells.clear()
	cells.append({"label": tr(&"wheel.build"), "gold": -1, "locked": occupied or block != &"",
		"reason": _cell_reason(block, tr(&"wheel.lock.occupied") if occupied else "")})
	var upgrade := {"label": tr(&"wheel.upgrade"), "gold": -1, "locked": true,
		"reason": _cell_reason(block, _upgrade_reason(info, ruined))}
	if occupied and not info.is_max and not info.upgrade_locked and info.upgrade_shortfall <= 0 and block == &"":
		upgrade.gold = info.upgrade_cost
		upgrade.locked = false
		upgrade.reason = ""
	cells.append(upgrade)
	var sell_wave := service.get_sell_locked_until_wave(slot_id) if occupied else 0
	var sell := {"label": tr(&"wheel.sell"), "gold": -1, "locked": true,
		"reason": _cell_reason(block, _sell_reason(occupied, sell_wave))}
	if ruined:
		sell = {"label": tr(&"panel.build.clear_rubble"), "note": tr(&"wheel.free"), "gold": -1,
			"locked": block != &"", "ruined": true, "reason": _cell_reason(block, "")}
	elif occupied and sell_wave <= 0 and block == &"":
		sell.gold = info.sell_value
		sell.locked = false
		sell.reason = ""
	cells.append(sell)
	var reclaim := {"label": tr(&"wheel.reclaim"), "gold": -1, "locked": true,
		"reason": _cell_reason(block, _reclaim_reason(info, ruined))}
	var reclaim_info := SlotActions.reclaim_info(service, slot_id) if occupied else {}
	if reclaim_info.get("available", false) and block == &"":
		reclaim.gold = int(reclaim_info.get("refund", 0))
		reclaim.locked = false
		reclaim.reason = ""
		reclaim.sweep = 1.0 - clampf(float(reclaim_info.get("left", 0.0)), 0.0, 1.0)
	cells.append(reclaim)
	centre_lines = PackedStringArray([tr(&"wheel.slot")])
	if occupied:
		var data: TowerData = info.data
		centre_lines.append(UiFormat.tr_fmt(&"wheel.tower_level", {"name": tr(data.display_name), "level": info.level}))
	elif ruined and slot.last_data != null:
		centre_lines.append(UiFormat.tr_fmt(&"wheel.ruined", {"name": tr(slot.last_data.display_name),
			"tier": roman(UiFormat.model_tier(slot.last_level))}))
	else:
		centre_lines.append(tr(&"wheel.empty"))


## A refused transaction outranks whatever else keeps the cell locked.
func _cell_reason(block: StringName, own_reason: String) -> String:
	return SlotActions.blocked_text(block) if block != &"" else own_reason


func _upgrade_reason(info: Dictionary, ruined: bool) -> String:
	if ruined:
		return tr(&"wheel.lock.ruined")
	if info.is_empty():
		return tr(&"wheel.lock.empty")
	if info.is_max:
		return tr(&"panel.max")
	if info.upgrade_locked:
		return UiFormat.tr_fmt(&"panel.need_commander_level", {"level": info.upgrade_required_level})
	if info.upgrade_shortfall > 0:
		return UiFormat.tr_fmt(&"panel.need_gold", {"gold": info.upgrade_shortfall})
	return ""


func _sell_reason(occupied: bool, sell_wave: int) -> String:
	if not occupied:
		return tr(&"wheel.lock.empty")
	if sell_wave > 0:
		return UiFormat.tr_fmt(&"panel.tower.sell_locked", {"wave": sell_wave})
	return ""


## Only shown while the reclaim is refused: past the starter and used cases the window has closed.
func _reclaim_reason(info: Dictionary, ruined: bool) -> String:
	if ruined:
		return tr(&"wheel.lock.ruined")
	if info.is_empty():
		return tr(&"wheel.lock.empty")
	if info.get("is_starter", false):
		return tr(&"wheel.lock.reclaim_starter")
	if info.get("has_been_used", false):
		return tr(&"wheel.lock.reclaim_used")
	return tr(&"wheel.lock.reclaim_expired")


## Old tower first on ruined ground, then the others; always four cells, missing ones locked.
## More than four towers: three per page and the last cell turns the page, back to the first after the last.
func _fill_build_page(service: BuildService) -> void:
	var block := SlotActions.transaction_block(service)
	var rebuild: Array[Dictionary] = []
	var fresh: Array[Dictionary] = []
	for option in service.get_build_options(slot_id):
		(rebuild if option.rebuild else fresh).append(option)
	_build_options = rebuild + fresh
	var paged := _build_options.size() > 4
	var per_page := 3 if paged else 4
	var page_count := ceili(_build_options.size() / float(per_page)) if paged else 1
	_build_page = posmod(_build_page, page_count)
	cells.clear()
	for i in per_page:
		var index := _build_page * per_page + i
		if index >= _build_options.size():
			cells.append({"label": "", "gold": -1, "locked": true, "reason": ""})
			continue
		var option := _build_options[index]
		var data: TowerData = option.data
		var label := tr(data.display_name)
		if option.rebuild:
			label = UiFormat.tr_fmt(&"wheel.tower_tier", {"name": label, "tier": roman(UiFormat.model_tier(option.level))})
		var locked: bool = option.locked_reason != &"" or option.shortfall > 0 or block != &""
		var own_reason := ""
		if option.locked_reason != &"":
			own_reason = SlotActions.build_reason_text(option.locked_reason)
		elif option.shortfall > 0:
			own_reason = UiFormat.tr_fmt(&"panel.need_gold", {"gold": option.shortfall})
		cells.append({"label": label, "gold": -1 if locked else int(option.cost), "locked": locked,
			"reason": _cell_reason(block, own_reason),
			"icon": BuildPanel.TOWER_ICONS.get(data.id), "option": option})
	if paged:
		cells.append({"label": tr(&"wheel.more"), "note": "%d/%d" % [_build_page + 1, page_count],
			"gold": -1, "locked": false, "next_page": true, "reason": ""})
	var gold := get_tree().get_first_node_in_group(&"gold_manager") as GoldManager
	centre_lines = PackedStringArray([tr(&"wheel.build_title")])
	if gold != null:
		centre_lines.append(str(gold.gold))


func _update_hover(point: Vector2) -> void:
	var index := cell_at(point)
	if index == hovered:
		return
	hovered = index
	_show_preview()
	queue_redraw()


## Cell under a point: 0 top, 1 right, 2 bottom, 3 left, 4 centre, -1 outside the ring.
func cell_at(point: Vector2) -> int:
	var offset := point - _centre()
	var distance := offset.length()
	if distance <= INNER_RADIUS * _scale():
		return 4
	if distance > RADIUS * _scale():
		return -1
	if absf(offset.y) >= absf(offset.x):
		return Cell.BUILD if offset.y < 0.0 else Cell.SELL
	return Cell.UPGRADE if offset.x > 0.0 else Cell.RECLAIM


## Hovering a tower on the Build page shows its ghost and range at the slot.
func _show_preview() -> void:
	_hide_preview()
	if page != Page.BUILD or hovered < 0 or hovered > 3 or _ring == null:
		return
	var option: Dictionary = cells[hovered].get("option", {})
	var service := _service()
	if option.is_empty() or service == null:
		return
	var data: TowerData = option.data
	var level: TowerLevelData = data.levels[option.level - 1]
	_ring.show_at(service.get_slot_position(slot_id), level.attack_range, option.locked_reason == &"BLOCKS_PATH",
		service.tower_scenes.get(data.id) as PackedScene, data.min_range)


func _hide_preview() -> void:
	if _ring != null:
		_ring.hide_ring()


## Background of one of the four cells for its lock and hover state.
func cell_colour(index: int) -> Color:
	if cells[index].locked:
		return cell_locked_hover if index == hovered else cell_locked
	return cell_hover if index == hovered else cell_fill


func _draw() -> void:
	if not is_open() or cells.size() < 4:
		return
	var centre := _centre()
	var scale_factor := _scale()
	var radius := RADIUS * scale_factor
	var inner := INNER_RADIUS * scale_factor
	var font := get_theme_default_font()
	for i in 4:
		var cell: Dictionary = cells[i]
		var start := -PI * 0.75 + i * PI * 0.5
		_draw_sector(centre, inner, radius, start, start + PI * 0.5, cell_colour(i))
		var sweep: float = cell.get("sweep", 0.0)
		if sweep > 0.0:
			_draw_sector(centre, radius - (radius - inner) * sweep, radius, start, start + PI * 0.5, sweep_colour)
		_draw_cell_text(centre, (inner + radius) * 0.5, start + PI * 0.25, cell, font, scale_factor)
	for i in 4:
		var angle := -PI * 0.75 + i * PI * 0.5
		draw_line(centre + Vector2.from_angle(angle) * inner, centre + Vector2.from_angle(angle) * radius, rim, 3.0 * scale_factor, true)
	draw_arc(centre, radius, 0.0, TAU, 96, rim, 3.0 * scale_factor, true)
	if hovered >= 0 and hovered < 4 and not cells[hovered].locked:
		var start := -PI * 0.75 + hovered * PI * 0.5
		draw_arc(centre, radius, start, start + PI * 0.5, 24, rim_hover, 4.0 * scale_factor, true)
	draw_circle(centre, inner, centre_fill)
	draw_arc(centre, inner, 0.0, TAU, 64, rim_hover if hovered == 4 and page == Page.BUILD else rim, 3.0 * scale_factor, true)
	var line_height := 30.0 * scale_factor
	var top := centre.y - line_height * (centre_lines.size() - 1) * 0.5
	for j in centre_lines.size():
		var font_size := int((26 if j == 0 else 22) * scale_factor)
		var colour := text_colour if j == 0 else gold_colour if page == Page.BUILD else text_colour
		_draw_centred(font, Vector2(centre.x, top + j * line_height), centre_lines[j], font_size, colour, inner * 1.8)


func _draw_cell_text(centre: Vector2, distance: float, angle: float, cell: Dictionary, font: Font, scale_factor: float) -> void:
	var anchor := centre + Vector2.from_angle(angle) * distance
	var colour := muted_colour if cell.locked else text_colour
	var y := anchor.y - 34.0 * scale_factor
	var icon: Texture2D = cell.get("icon")
	if icon != null:
		var side := 56.0 * scale_factor
		draw_texture_rect(icon, Rect2(Vector2(anchor.x - side * 0.5, y - side * 0.7), Vector2(side, side)), false, Color(1, 1, 1, 0.45 if cell.locked else 1.0))
		y += side * 0.95
	_draw_centred(font, Vector2(anchor.x, y), cell.label, int(28 * scale_factor), colour, 220.0 * scale_factor)
	y += 38.0 * scale_factor
	var icon_side := 26.0 * scale_factor
	if cell.locked:
		draw_texture_rect(LOCK_ICON, Rect2(Vector2(anchor.x - icon_side * 0.5, y - icon_side * 0.75), Vector2(icon_side, icon_side)), false, Color(1, 1, 1, 0.7))
		_draw_reason(font, Vector2(anchor.x, y + 28.0 * scale_factor), cell.get("reason", ""), scale_factor)
	elif cell.get("note", "") != "":
		_draw_centred(font, Vector2(anchor.x, y), cell.note, int(22 * scale_factor), gold_colour, 200.0 * scale_factor)
	elif cell.gold >= 0:
		var text := str(cell.gold)
		var font_size := int(26 * scale_factor)
		var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		var left := anchor.x - (width + icon_side + 6.0) * 0.5
		draw_texture_rect(GOLD_ICON, Rect2(Vector2(left, y - icon_side * 0.8), Vector2(icon_side, icon_side)), false)
		draw_string_outline(font, Vector2(left + icon_side + 6.0, y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 4, Color(0, 0, 0, 0.8))
		draw_string(font, Vector2(left + icon_side + 6.0, y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, gold_colour)


## Wraps onto a second line and cuts the rest, so a long reason stays inside its cell.
func _draw_reason(font: Font, baseline: Vector2, text: String, scale_factor: float) -> void:
	if text.is_empty():
		return
	var width := 220.0 * scale_factor
	var font_size := int(19 * scale_factor)
	var start := Vector2(baseline.x - width * 0.5, baseline.y)
	draw_multiline_string_outline(font, start, text, HORIZONTAL_ALIGNMENT_CENTER, width, font_size, 2, 4, Color(0, 0, 0, 0.8))
	draw_multiline_string(font, start, text, HORIZONTAL_ALIGNMENT_CENTER, width, font_size, 2, reason_colour)


func _draw_centred(font: Font, baseline: Vector2, text: String, font_size: int, colour: Color, width: float) -> void:
	var left := baseline.x - width * 0.5
	draw_string_outline(font, Vector2(left, baseline.y), text, HORIZONTAL_ALIGNMENT_CENTER, width, font_size, 4, Color(0, 0, 0, 0.8))
	draw_string(font, Vector2(left, baseline.y), text, HORIZONTAL_ALIGNMENT_CENTER, width, font_size, colour)


func _draw_sector(centre: Vector2, inner: float, outer: float, from: float, to: float, colour: Color) -> void:
	var points := PackedVector2Array()
	var steps := 24
	for k in steps + 1:
		points.append(centre + Vector2.from_angle(lerpf(from, to, float(k) / steps)) * outer)
	for k in range(steps, -1, -1):
		points.append(centre + Vector2.from_angle(lerpf(from, to, float(k) / steps)) * inner)
	draw_colored_polygon(points, colour)


func _centre() -> Vector2:
	return CENTRE * _scale() + (size - Vector2(1920, 1080) * _scale()) * 0.5


func _scale() -> float:
	return size.y / REFERENCE_HEIGHT if size.y > 0.0 else 1.0


static func roman(value: int) -> String:
	return ["", "I", "II", "III", "IV", "V"][clampi(value, 0, 5)]


func _flat_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _commander() -> Node3D:
	return get_tree().get_first_node_in_group(&"commander") as Node3D


func _selection() -> SelectionController:
	return get_tree().get_first_node_in_group(&"selection_controller") as SelectionController


func _service() -> BuildService:
	return get_tree().get_first_node_in_group(&"build_service") as BuildService


func _on_mode_changed(mode: StringName) -> void:
	_mode = mode
	if mode != &"FRONTLINE":
		close()


func _on_pause_changed(is_paused: bool) -> void:
	if is_paused:
		close()
