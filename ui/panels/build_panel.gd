class_name BuildPanel
extends PanelContainer

signal closed
signal preview_requested(slot_id: StringName, type: StringName, radius: float, blocked: bool, min_radius: float)
signal preview_cleared

const BUTTON_LOCK_TIME := 0.15
const TOWER_ICONS := {
	&"arrow": preload("res://art/icons/arrow_icon.png"),
	&"cannon": preload("res://art/icons/cannon_icon.png"),
}
const OPTION_SCENE := preload("res://ui/panels/build_option.tscn")

var slot_id: StringName = &""
var _locked := false
var _by_type: Dictionary[StringName, BuildOption] = {}

@onready var _title: Label = %Title
@onready var _options: VBoxContainer = %Options
@onready var _close: Button = %CloseButton
@onready var _left: Label = %PlacementsLeft

func _ready() -> void:
	_title.text = tr(&"panel.build.title")
	%TitleIcon.texture = TOWER_ICONS[&"arrow"]

	_close.focus_mode = Control.FOCUS_NONE
	_close.pressed.connect(closed.emit)
	EventBus.tower_placements_changed.connect(_on_state_changed.unbind(1))
	EventBus.pause_changed.connect(_on_state_changed)

func open(id: StringName) -> void:
	slot_id = id
	refresh()

func refresh() -> void:
	preview_cleared.emit()
	_by_type.clear()
	for child in _options.get_children():
		child.queue_free()
	var service := _service()
	if service == null or slot_id == &"":
		return
	_left.text = UiFormat.tr_fmt(&"panel.build.free_left", {"n": service.get_placements_left()})
	for opt in service.get_build_options(slot_id):
		_make_button(opt)

func _make_button(opt: Dictionary) -> BuildOption:
	var data: TowerData = opt.data
	var lv: TowerLevelData = data.levels[opt.level - 1]
	var attack_range := DarknessRule.tower_range(get_tree(), data, opt.level)
	var reason: StringName = opt.locked_reason
	if reason == &"":
		reason = SlotActions.transaction_block(_service())
	var option := OPTION_SCENE.instantiate() as BuildOption
	_options.add_child(option)
	_by_type[data.id] = option
	var stats := UiFormat.tr_fmt(&"panel.stats", {
		"damage": lv.damage, "range": UiFormat.decimal(attack_range),
		"rate": UiFormat.decimal(lv.fire_rate), "hp": lv.max_hp})
	var warning := SlotActions.build_reason_text(reason) if reason != &"" else ""
	option.show_option(TOWER_ICONS.get(data.id), tr(data.display_name), stats, warning)
	option.pressed.connect(_on_build_pressed.bind(data.id))
	option.mouse_entered.connect(func(): preview_requested.emit(slot_id, data.id, attack_range, false, data.min_range))
	option.mouse_exited.connect(preview_cleared.emit)
	return option

## The line of a tower type, null when the panel does not list it. The beginner run points at it.
func get_option(type: StringName) -> BuildOption:
	return _by_type.get(type)

func _on_build_pressed(type: StringName) -> void:
	if _locked:
		return
	_lock()
	var service := _service()
	if service != null:
		service.build(slot_id, type)

func _lock() -> void:
	_locked = true
	await TimeManager.wait_real(BUTTON_LOCK_TIME)
	_locked = false

func _on_state_changed(_value: Variant = null) -> void:
	if visible:
		refresh()

func _service() -> BuildService:
	return get_tree().get_first_node_in_group(&"build_service") as BuildService
