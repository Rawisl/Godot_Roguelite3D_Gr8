class_name SupplySlot
extends Button
## One carried shop item on the HUD: a round button with its icon, how many are left, and the key
## that uses it in a badge. Grey while none are carried or the item is locked. While the
## scroll is read, a dark wedge runs over it with the seconds left. Pressing it does what the key
## does; SuppliesBar connects it.

## The input action that uses the item; its current key goes on the badge.
@export var action: StringName = &""
## Locale key of the item's name, for the tooltip.
@export var name_key: StringName = &""
## The item's picture. Set on the slot itself rather than on its Icon child: an exported build drops
## a property set on a child of an instanced scene that is not marked editable.
@export var icon_texture: Texture2D

## Greys the slot whatever it holds: the item cannot be used where the commander is.
var locked := false:
	set(value):
		locked = value
		_show_usable()

var _carried := 0

@onready var _icon: TextureRect = %Icon
@onready var _count: Label = %Count
@onready var _key: Label = %KeyLabel
@onready var _sweep: CooldownSweep = %Sweep
@onready var _seconds: Label = %Seconds


func _ready() -> void:
	focus_mode = Control.FOCUS_NONE
	if icon_texture != null:
		_icon.texture = icon_texture
	_key.text = TownStallPanel.key_text(action)
	tooltip_text = "%s (%s)" % [tr(name_key), _key.text]
	show_cast(0.0, 0.0)


func _has_point(point: Vector2) -> bool:
	return point.distance_to(size * 0.5) <= minf(size.x, size.y) * 0.5


func show_count(count: int) -> void:
	_carried = count
	_count.text = "×%d" % count
	_show_usable()


func _show_usable() -> void:
	disabled = locked or _carried <= 0
	# On a phone the slot is small and has no key badge, so an empty one keeps its picture clear.
	_icon.modulate = Color(1, 1, 1, empty_alpha()) if disabled else Color.WHITE


## How much of the icon a grey slot shows.
static func empty_alpha() -> float:
	return 0.8 if PhoneInput.enabled else 0.35


## ratio is the share of the cast still to run; 0 hides the wedge.
func show_cast(ratio: float, seconds_left: float) -> void:
	_sweep.ratio = ratio
	_seconds.visible = ratio > 0.0
	_seconds.text = "%.1f" % seconds_left
