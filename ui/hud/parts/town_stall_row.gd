class_name TownStallRow
extends PanelContainer
## One row of a stall panel: the item's tile with its quick key, its name with what it carries or
## a tag, a line of details or a durability bar, and up to two buttons with a reason under each.
## The panel fills it; the row lights up under the pointer.

@export var normal_style: StyleBox
@export var hover_style: StyleBox
## Durability bar fill, and the fill once it is at or under low_share of the max.
@export var bar_color := Color("#F2EFE6")
@export var bar_low_color := Color("#E5484D")
@export var low_share := 0.3
## Durability numbers, normal and low.
@export var amount_color := Color("#A9A79F")
@export var amount_low_color := Color("#FA8C8C")
## What a purchase adds: the number and the name of what grows.
@export var gain_color := Color("#8dff9e")

var id: StringName

@onready var _icon: TextureRect = %Icon
@onready var _key: Control = %Key
@onready var _key_label: Label = %KeyLabel
@onready var _name: Label = %Name
@onready var _pips: StockPips = %Pips
@onready var _count: Label = %Count
@onready var _tag: Control = %Tag
@onready var _tag_label: Label = %TagLabel
@onready var _details: Label = %Details
@onready var _track: LevelTrack = %Track
@onready var _gains: RichTextLabel = %Gains
@onready var _unlock: Control = %Unlock
@onready var _unlock_label: Label = %UnlockLabel
@onready var _durability: Control = %Durability
@onready var _bar: ProgressBar = %Bar
@onready var _amount: Label = %Amount
@onready var _bar_fill: StyleBoxFlat = (_bar.get_theme_stylebox(&"fill") as StyleBoxFlat).duplicate()
@onready var main_button: StallButton = %MainButton
@onready var extra_button: StallButton = %ExtraButton
@onready var _main_note: Label = %MainNote
@onready var _extra_note: Label = %ExtraNote
@onready var _extra_column: Control = %ExtraColumn


func _ready() -> void:
	_bar.add_theme_stylebox_override(&"fill", _bar_fill)
	mouse_entered.connect(_light.bind(true))
	mouse_exited.connect(_light.bind(false))
	_light(false)


## Tile icon and the quick key over its corner; an empty key hides the badge.
func show_item(icon: Texture2D, item_name: String, key: String) -> void:
	_icon.texture = icon
	_name.text = item_name
	_key.visible = key != ""
	_key_label.text = key


## The carried count as diamonds; a max of 0 hides them.
func show_stock(count: int, max_count: int) -> void:
	_pips.visible = max_count > 0
	_count.visible = max_count > 0
	_pips.show_count(count, max_count)
	_count.text = "%d/%d" % [count, max_count]


func show_tag(text: String) -> void:
	_tag.visible = text != ""
	_tag_label.text = text


func show_details(text: String) -> void:
	_gains.visible = false
	_unlock.visible = false
	_details.visible = text != ""
	_details.text = text


## The levels something has of the most there are, with the ones that open a skill marked, under the name.
func show_track(level: int, most: int, marks: PackedInt32Array) -> void:
	_track.visible = true
	_track.show_level(level, most, marks)


## What a purchase adds in place of the details line, with **marked** parts in gain_color, and under it what it opens
## on a bright plate; empty for nothing.
func show_gains(text: String, opens: String) -> void:
	_details.visible = false
	_gains.visible = true
	var written := UiFormat.marked(text, gain_color)
	if _gains.text != written:
		_gains.text = written
	_unlock.visible = opens != ""
	_unlock_label.text = opens


## A durability bar under the name instead of the details line.
func show_durability(value: int, max_value: int) -> void:
	_durability.visible = true
	_details.visible = false
	_bar.max_value = maxi(max_value, 1)
	_bar.value = value
	var low := value <= max_value * low_share
	_bar_fill.bg_color = bar_low_color if low else bar_color
	_amount.text = "%d/%d" % [value, max_value]
	_amount.add_theme_color_override(&"font_color", amount_low_color if low else amount_color)


## Hides the second button and its column, for rows with a single button.
func show_extra(on: bool) -> void:
	_extra_column.visible = on


## The reason under a button; empty hides it.
func show_notes(main_note: String, extra_note: String = "") -> void:
	_main_note.text = main_note
	_main_note.visible = main_note != ""
	_extra_note.text = extra_note
	_extra_note.visible = extra_note != ""


func _light(on: bool) -> void:
	var style := hover_style if on else normal_style
	if style != null:
		add_theme_stylebox_override(&"panel", style)
