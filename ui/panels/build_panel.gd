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
const LOCK_ICON := preload("res://art/icons/lock_icon.png")

var slot_id: StringName = &""
var _locked := false

@onready var _title: Label = %Title
@onready var _options: VBoxContainer = %Options
@onready var _close: Button = %CloseButton
@onready var _left: Label = %PlacementsLeft

func _ready() -> void:
	_title.text = tr(&"panel.build.title")

	_close.focus_mode = Control.FOCUS_NONE
	_close.pressed.connect(closed.emit)
	EventBus.tower_placements_changed.connect(_on_state_changed.unbind(1))
	EventBus.pause_changed.connect(_on_state_changed)
	_options.add_theme_constant_override(&"separation", 6)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_title.add_theme_font_size_override(&"font_size", 30)

func open(id: StringName) -> void:
	slot_id = id
	refresh()

func refresh() -> void:
	preview_cleared.emit()
	for child in _options.get_children():
		child.queue_free()
	var service := _service()
	if service == null or slot_id == &"":
		return
	_left.text = UiFormat.tr_fmt(&"panel.build.free_left", {"n": service.get_placements_left()})
	for opt in service.get_build_options(slot_id):
		_options.add_child(_make_button(opt))

func _make_button(opt: Dictionary) -> Button:
	var data: TowerData = opt.data
	var lv: TowerLevelData = data.levels[opt.level - 1]

	var reason: StringName = opt.locked_reason
	if reason == &"":
		reason = SlotActions.transaction_block(_service())
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size.y = 52
	b.disabled = reason != &""
	var warning := ""
	if reason != &"":
		warning = SlotActions.build_reason_text(reason)
	var row := HBoxContainer.new()
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 12
	row.offset_right = -12
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override(&"separation", 10)
	b.add_child(row)
	_add_icon(row, TOWER_ICONS.get(data.id), 38)
	var name_label := Label.new()
	name_label.text = tr(data.display_name)
	name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(name_label)
	if b.disabled:
		_add_icon(row, LOCK_ICON, 20)
	for label: Label in [name_label]:
		label.add_theme_font_size_override(&"font_size", 22)
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.add_theme_color_override(&"font_color", Color("#e2dfd8") if b.disabled else b.get_theme_color(&"font_color", &"Button"))
	row.minimum_size_changed.connect(func(): b.custom_minimum_size.y = maxf(52, row.get_combined_minimum_size().y + 6))
	b.tooltip_text = warning if not warning.is_empty() else UiFormat.tr_fmt(&"panel.stats", {
		"damage": lv.damage, "range": UiFormat.decimal(lv.attack_range),
		"rate": UiFormat.decimal(lv.fire_rate), "hp": lv.max_hp})
	b.pressed.connect(_on_build_pressed.bind(data.id))
	b.mouse_entered.connect(func(): preview_requested.emit(slot_id, data.id, lv.attack_range, false, data.min_range))
	b.mouse_exited.connect(preview_cleared.emit)
	return b

func _add_icon(row: HBoxContainer, texture: Texture2D, width: int) -> void:
	var image := TextureRect.new()
	image.texture = texture
	image.custom_minimum_size.x = width
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(image)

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
