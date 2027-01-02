class_name SkillCell
extends Control
## One skill slot on the HUD: key and icon, plus a cooldown ring with the seconds
## left for active skills. An empty slot has a dashed frame. Locked shows grey under a large
## padlock, with the reason in the tooltip, so nothing relies on colour alone. A skill with a plain icon shows it
## with the ring of its rarity tier (TierRing). The tooltip holds the name; a row that sets opens_details
## asks for the rest on a click.

## Sent when a filled cell is clicked, for a row that shows more about its skills (opens_details).
signal details_requested(cell: SkillCell)

## Active slots run cooldowns; passive slots never show the ring.
@export var show_cooldown := true
@export var empty_color := Color(0.1098, 0.1216, 0.149, 0.6)
@export var dash_color := Color(0.6627, 0.6549, 0.6235)
@export var dash_length := 8.0
@export var dash_width := 2.0
@export var locked_modulate := Color(1, 1, 1, 0.45)
## Icon tint while the skill is on cooldown, so the ring and the seconds stand out on it.
@export var cooldown_icon_modulate := Color(0.35, 0.35, 0.35)
## Charges a skill keeps ready (the stars of Star Chart), drawn as small dots along the top of the slot: a dot
## for each of the most, filled for each one ready. A skill with none to show draws nothing.
@export var charge_dot_radius := 4.0
@export var charge_dot_gap := 5.0
@export var charge_dot_top := 12.0
@export var charge_full_color := Color(0.6, 0.78, 1.0)
@export var charge_empty_color := Color(0.1, 0.12, 0.2, 0.75)
@export var charge_rim_color := Color(0.05, 0.06, 0.12, 0.9)
const BADGE_FONT := preload("res://ui/theme/fonts/BeVietnamPro-Bold.ttf")
@export var badge_radius := 10.0
@export var badge_inset := 3.0
@export var badge_font_size := 13
@export var badge_fill_color := Color(0.06, 0.1, 0.18, 0.92)
@export var badge_ring_color := Color(0.6, 0.78, 1.0)
@export var badge_ring_width := 2.0
@export var badge_empty_color := Color(0.62, 0.66, 0.72)
@export var badge_text_color := Color(1, 1, 1)
## A skill with no icon yet shows its name over the cell instead, in this look.
@export var name_font_size := 11
@export var name_color := Color(1, 1, 1)
@export var name_outline_color := Color(0, 0, 0, 0.85)
@export var name_outline_size := 4
## Flash of the slot when a passive card (Soul Harvest) cuts its cooldown: colour and seconds.
@export var cut_flash_color := Color(0.55, 1.6, 1.45)
@export var cut_flash_time := 0.35

## Whether a click on a filled cell asks for its details.
var opens_details := false
var _pressed_here := false
var skill: SkillData
var level := 0
## Rarity tier of the skill in the slot (RewardConfig.Tier), for the ring colour.
var tier := 0
var locked := false
## What the tooltip of a locked slot says.
var lock_tip := &"hud.skill.locked_tip"
## Charges ready now and the most there can be, from EventBus.skill_charges_changed; 0 of 0 for a skill with none.
var charges := 0
var charge_most := 0
var _cd_end := 0.0
var _cd_total := 0.0
var _name_label: Label
var _charge_layer: Control

@onready var _frame: Panel = %Frame
@onready var _body: Control = %Body
@onready var _icon: TextureRect = %Icon
@onready var _sweep: CooldownSweep = %Sweep
@onready var _cooldown: Label = %CooldownLabel
@onready var _key_cap: Control = %KeyCap
@onready var _key: Label = %KeyLabel
@onready var _lock_mark: Control = %LockMark

func _ready() -> void:
	_make_name_label()
	_make_charge_layer()
	_show()

## The name shown over a skill with no icon, just above the icon so the cooldown stays on top.
func _make_name_label() -> void:
	_name_label = Label.new()
	_name_label.name = "NameLabel"
	_name_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_name_label.add_theme_font_size_override(&"font_size", name_font_size)
	_name_label.add_theme_color_override(&"font_color", name_color)
	_name_label.add_theme_color_override(&"font_outline_color", name_outline_color)
	_name_label.add_theme_constant_override(&"outline_size", name_outline_size)
	_icon.get_parent().add_child(_name_label)
	_icon.get_parent().move_child(_name_label, _icon.get_index() + 1)

## Empty text hides the key cap (passive slots have no key).
func set_key(text: String) -> void:
	_key_cap.visible = text != ""
	_key.text = text

func set_skill(data: SkillData, new_level: int) -> void:
	skill = data
	level = new_level
	_show()

func set_tier(value: int) -> void:
	if value == tier:
		return
	tier = value
	_show()

## Sets the dots of the charges the skill has ready: count of most. Zero most hides them.
func set_charges(count: int, most: int) -> void:
	if count == charges and most == charge_most:
		return
	charges = count
	charge_most = most
	if _charge_layer != null:
		_charge_layer.queue_redraw()

func set_locked(value: bool) -> void:
	locked = value
	_show()

## Game time, so the seconds hold on Pause and follow x2 and x3.
func start_cooldown(remaining: float, total: float) -> void:
	_cd_end = TimeManager.game_time + remaining
	_cd_total = maxf(total, remaining)

## Flashes the slot once (its cooldown was cut by a passive card).
func flash_cut() -> void:
	if _body == null:
		return
	_body.modulate = cut_flash_color
	create_tween().tween_property(_body, ^"modulate", Color.WHITE, cut_flash_time)

func clear_cooldown() -> void:
	_cd_end = 0.0
	_cd_total = 0.0

func cooldown_left() -> float:
	return maxf(_cd_end - TimeManager.game_time, 0.0)

var _shown_seconds := -1

func _process(_delta: float) -> void:
	var left := cooldown_left() if skill != null and show_cooldown else 0.0
	var spare := has_spare_charge()
	_sweep.ratio = left / _cd_total if _cd_total > 0.0 else 0.0
	_sweep.faint = spare
	# The padlock stands where the seconds would; the ring still tells of them.
	_cooldown.visible = left > 0.0 and not spare and not locked
	# The text changes once a second, so it is set only when the whole seconds change.
	var seconds := ceili(left)
	if seconds != _shown_seconds:
		_shown_seconds = seconds
		_cooldown.text = str(seconds)
	if _icon.visible:
		_icon.modulate = cooldown_icon_modulate if left > 0.0 and not spare else Color.WHITE

func _show() -> void:
	var filled := skill != null
	_frame.visible = filled
	_icon.visible = filled
	TierRing.apply(_icon, skill, tier)
	if _name_label != null:
		_name_label.visible = filled and skill.icon == null
		_name_label.text = tr(skill.name_key) if filled else ""
	_sweep.visible = filled and show_cooldown
	_lock_mark.visible = locked
	if _charge_layer != null:
		_charge_layer.queue_redraw()
	_body.modulate = locked_modulate if locked else Color.WHITE
	tooltip_text = _tooltip()
	mouse_default_cursor_shape = CURSOR_POINTING_HAND if opens_details and filled else CURSOR_ARROW
	queue_redraw()

## The details come on the release inside the cell: on a phone a swipe that scrolls the drawer starts with a press too.
func _gui_input(event: InputEvent) -> void:
	if not opens_details or skill == null:
		return
	var button := event as InputEventMouseButton
	if button == null or button.button_index != MOUSE_BUTTON_LEFT:
		return
	if button.pressed:
		_pressed_here = true
		return
	if not _pressed_here or not Rect2(Vector2.ZERO, size).has_point(button.position):
		_pressed_here = false
		return
	_pressed_here = false
	accept_event()
	# Deferred: on a phone the emulated mouse is released before the finger, and a dialog opened in between would
	# swallow that release.
	details_requested.emit.call_deferred(self)

## Turns the click for details on, with the hand cursor over a filled cell.
func enable_details() -> void:
	opens_details = true
	_show()

func _tooltip() -> String:
	if skill == null:
		return tr(&"hud.skill.empty")
	var lines := PackedStringArray([tr(skill.name_key)])
	if locked:
		lines.append(tr(lock_tip))
	return "\n".join(lines)

## The layer the charge dots are drawn on, over the icon and the cooldown.
func _make_charge_layer() -> void:
	_charge_layer = Control.new()
	_charge_layer.name = "Charges"
	_charge_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_charge_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_charge_layer.draw.connect(_draw_charges)
	add_child(_charge_layer)

## True while a skill that keeps charges has one ready: the cooldown then only counts the next one back.
func has_spare_charge() -> bool:
	return _shows_number() and charges > 0


## True when the charges of the skill in the slot show as a number.
func _shows_number() -> bool:
	return skill != null and SkillRunner.STACKED_SKILLS.has(skill.id)


## The number of charges ready in a round badge at the right corner of the icon.
func _draw_badge() -> void:
	var centre := Vector2(_charge_layer.size.x - badge_radius - badge_inset, badge_radius + badge_inset)
	var empty := charges <= 0
	var mesh := WoodMesh.new(_charge_layer.get_canvas_item())
	mesh.disc(centre, badge_radius, badge_fill_color, 32)
	mesh.arc(centre, badge_radius - badge_ring_width * 0.5, 0.0, TAU, badge_ring_width, badge_empty_color if empty else badge_ring_color, 32)
	mesh.flush()
	var text := str(charges)
	var width := BADGE_FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, badge_font_size).x
	var ascent := BADGE_FONT.get_ascent(badge_font_size)
	var descent := BADGE_FONT.get_descent(badge_font_size)
	var at := Vector2(centre.x - width * 0.5, centre.y + (ascent - descent) * 0.5)
	_charge_layer.draw_string(BADGE_FONT, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, badge_font_size, badge_empty_color if empty else badge_text_color)


## The charge dots: a row along the top of the slot, filled for each charge ready.
func _draw_charges() -> void:
	if skill == null or charge_most <= 0:
		return
	if _shows_number():
		_draw_badge()
		return
	var step := charge_dot_radius * 2.0 + charge_dot_gap
	var left := (_charge_layer.size.x - step * float(charge_most - 1)) * 0.5
	var mesh := WoodMesh.new(_charge_layer.get_canvas_item())
	for i in charge_most:
		var centre := Vector2(left + step * float(i), charge_dot_top)
		mesh.disc(centre, charge_dot_radius + 1.5, charge_rim_color, 24)
		mesh.disc(centre, charge_dot_radius, charge_full_color if i < charges else charge_empty_color, 24)
	mesh.flush()

## An empty slot draws its own dim fill and a dashed frame; a filled one uses the Frame panel.
func _draw() -> void:
	if skill != null:
		return
	draw_rect(Rect2(Vector2.ZERO, size), empty_color)
	var inset := dash_width * 0.5
	var a := Vector2(inset, inset)
	var b := Vector2(size.x - inset, inset)
	var c := Vector2(size.x - inset, size.y - inset)
	var d := Vector2(inset, size.y - inset)
	for edge in [[a, b], [b, c], [c, d], [d, a]]:
		draw_dashed_line(edge[0], edge[1], dash_color, dash_width, dash_length)
