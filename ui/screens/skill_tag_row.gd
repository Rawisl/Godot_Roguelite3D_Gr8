class_name SkillTagRow
extends VBoxContainer
## What a reward card leans to, under its name: the kind of damage of an active skill with its icon, and below it the
## card's tags as filled chips, one colour per group (theme variations RewardTag*). Both lines keep their height when
## they are empty, so the parts of every card stand at the same place.

const CONFIG: SkillTagConfig = preload("res://data/config/skill_tags.tres")
const FONT: Font = preload("res://ui/theme/fonts/BeVietnamPro-SemiBold.ttf")
const BOLD: Font = preload("res://ui/theme/fonts/BeVietnamPro-Bold.ttf")
## Panel variation of a chip per tag group.
const CHIP_STYLES := {
	&"damage": &"RewardTagDamage",
	&"control": &"RewardTagControl",
	&"defence": &"RewardTagDefence",
	&"support": &"RewardTagSupport",
}
## Icon and label variation per kind of damage; the icon takes the label's colour.
const DAMAGE_STYLES := {
	Enums.DamageType.PHYSICAL: [preload("res://art/icons/ui/damage_physical.svg"), &"RewardDamagePhysical"],
	Enums.DamageType.MAGIC: [preload("res://art/icons/ui/damage_magic.svg"), &"RewardDamageMagic"],
}

@export var damage_size := 18
@export var tag_size := 14
## Height of the line of the damage kind and of the line of the tags.
@export var line_heights := Vector2(24, 24)
## Side of the damage icon, and its gap to the text.
@export var damage_icon_side := 22.0
@export var damage_icon_gap := 6
@export var chip_gap := 4

var _damage_line: HBoxContainer
var _tag_line: HBoxContainer


func _ready() -> void:
	_damage_line = _make_line(&"Damage", line_heights.x, damage_icon_gap)
	_tag_line = _make_line(&"Chips", line_heights.y, chip_gap)


func show_skill(data: SkillData, high: bool) -> void:
	for line: HBoxContainer in [_damage_line, _tag_line]:
		for child in line.get_children():
			line.remove_child(child)
			child.queue_free()
	if data == null:
		return
	_add_damage(data)
	for tag in CONFIG.tags_of(data.id, high):
		_tag_line.add_child(_chip(tag))


func _add_damage(data: SkillData) -> void:
	if data.kind != SkillData.Kind.ACTIVE:
		return
	var style: Array = DAMAGE_STYLES[data.damage_type]
	var label := _label(tr("damage." + Enums.damage_type_key(data.damage_type).to_lower()), BOLD, damage_size)
	label.theme_type_variation = style[1]
	var icon := TextureRect.new()
	icon.texture = style[0]
	icon.custom_minimum_size = Vector2.ONE * damage_icon_side
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.size_flags_vertical = SIZE_SHRINK_CENTER
	icon.mouse_filter = MOUSE_FILTER_IGNORE
	_damage_line.add_child(icon)
	_damage_line.add_child(label)
	icon.self_modulate = label.get_theme_color(&"font_color")


func _chip(tag: StringName) -> PanelContainer:
	var chip := PanelContainer.new()
	chip.theme_type_variation = CHIP_STYLES[CONFIG.group_of(tag)]
	chip.size_flags_vertical = SIZE_SHRINK_CENTER
	chip.mouse_filter = MOUSE_FILTER_IGNORE
	var label := _label(tr(SkillTagConfig.name_key(tag)), FONT, tag_size)
	label.theme_type_variation = &"RewardTagLabel"
	chip.add_child(label)
	return chip


func _label(text: String, font: Font, font_size: int) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_override(&"font", font)
	label.add_theme_font_size_override(&"font_size", font_size)
	label.mouse_filter = MOUSE_FILTER_IGNORE
	return label


func _make_line(line_name: StringName, height: float, gap: int) -> HBoxContainer:
	var line := HBoxContainer.new()
	line.name = line_name
	line.custom_minimum_size.y = height
	line.alignment = BoxContainer.ALIGNMENT_CENTER
	line.add_theme_constant_override(&"separation", gap)
	line.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(line)
	return line
