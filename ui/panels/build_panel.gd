class_name BuildPanel
extends PanelContainer

signal closed
signal preview_requested(slot_id: StringName, type: StringName, radius: float, blocked: bool, min_radius: float)
signal preview_cleared

const BUTTON_LOCK_TIME := 0.15
const TOWER_ICONS := {
	&"arrow": preload("res://art/icons/arrow_icon.png"),
	&"cannon": preload("res://art/icons/cannon_icon.png"),
	&"barricade": preload("res://art/icons/barricade_icon.png"),
	&"heal_station": preload("res://art/icons/heal_station_icon.png"),
}
const OPTION_SCENE := preload("res://ui/panels/build_option.tscn")
const BLOCKS_PATH := &"BLOCKS_PATH"

var slot_id: StringName = &""
var _locked := false

@onready var _title: Label = %Title
@onready var _options: VBoxContainer = %Options
@onready var _close: Button = %CloseButton
@onready var _clear: PanelButton = %ClearRubble

func _ready() -> void:
	_title.text = tr(&"panel.build.title")
	%TitleIcon.texture = TOWER_ICONS[&"arrow"]

	_close.focus_mode = Control.FOCUS_NONE
	_close.pressed.connect(closed.emit)
	_clear.pressed.connect(_on_clear_pressed)
	EventBus.gold_changed.connect(_on_gold_changed)
	EventBus.pause_changed.connect(_on_gold_changed)

func open(id: StringName) -> void:
	slot_id = id
	refresh()

## Offer the old tower first on ruined ground.
func refresh() -> void:
	preview_cleared.emit()
	for child in _options.get_children():
		child.queue_free()
	_clear.visible = false
	var service := _service()
	if service == null or slot_id == &"":
		return
	var fresh: Array[Dictionary] = []
	var rebuild: Array[Dictionary] = []
	for opt in service.get_build_options(slot_id):
		if opt.rebuild:
			rebuild.append(opt)
		else:
			fresh.append(opt)
	for opt in rebuild + fresh:
		_make_button(opt)
	# Clearing the rubble of a destroyed tower is free and sits at the end of the menu.
	_clear.visible = _is_ruined(service)
	if _clear.visible:
		_clear.set_lines(tr(&"panel.build.clear_rubble"))
		var block := SlotActions.transaction_block(service)
		_clear.disabled = block != &""
		_clear.tooltip_text = SlotActions.blocked_text(block)

func _is_ruined(service: BuildService) -> bool:
	var slot := service.find_slot(slot_id)
	return slot != null and slot.state == Enums.SlotState.RUINED

func _on_clear_pressed() -> void:
	if _locked:
		return
	_lock()
	var service := _service()
	if service != null:
		service.clear_rubble(slot_id)
	refresh()

func _make_button(opt: Dictionary) -> BuildOption:
	var data: TowerData = opt.data
	var lv: TowerLevelData = data.levels[opt.level - 1]
	var reason: StringName = opt.locked_reason
	if reason == &"":
		reason = SlotActions.transaction_block(_service())
	var warning := ""
	if reason != &"":
		warning = SlotActions.build_reason_text(reason)
	elif opt.shortfall > 0:
		warning = UiFormat.tr_fmt(&"panel.need_gold", {"gold": opt.shortfall})
	var title := UiFormat.tr_fmt(&"panel.build.rebuild_name", {"name": tr(data.display_name), "level": opt.level}) if opt.rebuild else tr(data.display_name)
	var stats := UiFormat.tr_fmt(&"panel.stats", {
		"damage": lv.damage, "range": UiFormat.decimal(lv.attack_range),
		"rate": UiFormat.decimal(lv.fire_rate), "hp": lv.max_hp})
	var option := OPTION_SCENE.instantiate() as BuildOption
	_options.add_child(option)
	option.show_option(TOWER_ICONS.get(data.id), title, stats, warning, opt.cost)
	option.pressed.connect(_on_build_pressed.bind(data.id, opt.level))
	option.mouse_entered.connect(func(): preview_requested.emit(slot_id, data.id, lv.attack_range, reason == BLOCKS_PATH, data.min_range))
	option.mouse_exited.connect(preview_cleared.emit)
	return option

func _on_build_pressed(type: StringName, level: int) -> void:
	if _locked:
		return
	_lock()
	var service := _service()
	if service != null:
		service.build(slot_id, type, level)

func _lock() -> void:
	_locked = true
	await TimeManager.wait_real(BUTTON_LOCK_TIME)
	_locked = false

func _on_gold_changed(_value: Variant) -> void:
	if visible:
		refresh()

func _service() -> BuildService:
	return get_tree().get_first_node_in_group(&"build_service") as BuildService
