class_name WeaponRow
extends Button
## One weapon in the weapon panel: name, range and effect with its numbers, the tag of the one in
## use, or a locked line for a weapon the run does not own yet. An owned weapon shows its durability
## under the icon. Repairs are done at the smithy of the fortress quarter.

## Durability at or below this share of the max is shown in the warning colour.
const LOW_SHARE := 0.3
const COLOR_FINE := Color(0.949, 0.9373, 0.902)
const COLOR_LOW := Color(1.0, 0.62, 0.2)
const COLOR_BROKEN := Color(0.95, 0.3, 0.25)
const NEVER_WEARS_ICON := preload("res://art/icons/ui/infinity_icon.svg")

@onready var _placeholder: Control = %Placeholder
@onready var _icon: TextureRect = %Icon
@onready var _name: Label = %NameLabel
@onready var _tag: Label = %TagLabel
@onready var _range: Label = %RangeLabel
@onready var _effect: Label = %EffectLabel
@onready var _row: Control = $Row
@onready var _durability: Label = %DurabilityLabel

## Shown in place of the numbers on a weapon that never wears out.
var _endless: TextureRect

func _ready() -> void:
	_row.minimum_size_changed.connect(_fit_height)
	_endless = TextureRect.new()
	_endless.name = "Endless"
	_endless.texture = NEVER_WEARS_ICON
	_endless.set_anchors_preset(Control.PRESET_FULL_RECT)
	_endless.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_endless.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_endless.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_endless.hide()
	_durability.add_child(_endless)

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

## max_value 0 is a weapon that never wears out. Call after show_weapon.
func show_durability(owned: bool, value: int, max_value: int) -> void:
	_durability.visible = owned
	_endless.visible = max_value <= 0
	if max_value <= 0:
		_durability.text = ""
		_durability.modulate = COLOR_FINE
		return
	_durability.text = "%d/%d" % [value, max_value]
	if value <= 0:
		_durability.modulate = COLOR_BROKEN
	else:
		_durability.modulate = COLOR_LOW if value <= max_value * LOW_SHARE else COLOR_FINE
