class_name WeaponRow
extends Button
## One weapon in the weapon panel: name, range and effect with its numbers, the tag of the one in
## use, or a locked line for a weapon the run does not own yet. An owned weapon shows its durability
## under the icon and, unless it never wears out, a repair button.

signal repair_pressed

## Durability at or below this share of the max is shown in the warning colour.
const LOW_SHARE := 0.3
const COLOR_FINE := Color(0.949, 0.9373, 0.902)
const COLOR_LOW := Color(1.0, 0.62, 0.2)
const COLOR_BROKEN := Color(0.95, 0.3, 0.25)

@onready var _placeholder: Control = %Placeholder
@onready var _icon: TextureRect = %Icon
@onready var _name: Label = %NameLabel
@onready var _tag: Label = %TagLabel
@onready var _range: Label = %RangeLabel
@onready var _effect: Label = %EffectLabel
@onready var _row: Control = $Row
@onready var _durability: Label = %DurabilityLabel
@onready var _repair: Button = %RepairButton

func _ready() -> void:
	_row.minimum_size_changed.connect(_fit_height)
	_repair.text = tr(&"panel.weapon.repair")
	_repair.pressed.connect(repair_pressed.emit)

func _fit_height() -> void:
	custom_minimum_size.y = maxf(92.0, _row.get_combined_minimum_size().y + _row.offset_top - _row.offset_bottom)

## block is RunState.equip_block_reason of this weapon: anything but BLOCK_NONE, or the weapon
## already in hand, makes the row read only.
func show_weapon(data: WeaponData, owned: bool, equipped: bool, block: StringName,
		range_text: String, effect_text: String) -> void:
	var usable := owned and (block == RunState.BLOCK_NONE or block == RunState.BLOCK_EQUIPPED)
	focus_mode = Control.FOCUS_ALL if usable else Control.FOCUS_NONE
	_name.text = tr(data.name_key)
	var icon: Variant = data.get(&"icon")
	_icon.texture = icon as Texture2D
	_icon.visible = _icon.texture != null
	# The drawn sword keeps the spot until the weapon has its own icon.
	_placeholder.visible = not _icon.visible
	set_pressed_no_signal(owned and equipped)
	_range.visible = owned
	if not owned:
		disabled = true
		_tag.text = tr(&"panel.weapon.locked_tag")
		_effect.text = tr(&"panel.weapon.locked")
		tooltip_text = tr(&"panel.weapon.locked")
		return
	disabled = not usable
	_tag.text = tr(&"panel.weapon.equipped") if equipped else ""
	_range.text = range_text
	_effect.text = effect_text
	if block == RunState.BLOCK_BROKEN:
		_tag.text = tr(&"panel.weapon.broken_tag")
		tooltip_text = tr(&"hud.weapon.broken")
	elif block == RunState.BLOCK_COOLDOWN:
		tooltip_text = tr(&"hud.weapon.cooldown_tip")
	elif equipped:
		tooltip_text = tr(&"panel.weapon.equipped")
	else:
		tooltip_text = tr(&"panel.weapon.pick_tip")

## max_value 0 is a weapon that never wears out. block is RunState.repair_block_reason; amount is
## what 1 Mithril gives back. Call after show_weapon.
func show_durability(owned: bool, value: int, max_value: int, block: StringName, amount: int) -> void:
	_durability.visible = owned
	_repair.visible = owned and max_value > 0
	if max_value <= 0:
		_durability.text = "∞"
		_durability.modulate = COLOR_FINE
		return
	_durability.text = "%d/%d" % [value, max_value]
	if value <= 0:
		_durability.modulate = COLOR_BROKEN
	else:
		_durability.modulate = COLOR_LOW if value <= max_value * LOW_SHARE else COLOR_FINE
	_repair.disabled = block != RunState.BLOCK_NONE
	_repair.focus_mode = Control.FOCUS_NONE if _repair.disabled else Control.FOCUS_ALL
	match block:
		RunState.BLOCK_FULL:
			_repair.tooltip_text = tr(&"panel.weapon.repair_full")
		RunState.BLOCK_NO_MITHRIL:
			_repair.tooltip_text = tr(&"panel.weapon.repair_no_mithril")
		RunState.BLOCK_HAZARD:
			_repair.tooltip_text = tr(&"panel.weapon.repair_hazard")
		_:
			_repair.tooltip_text = UiFormat.tr_fmt(&"panel.weapon.repair_tip", {"amount": amount})
