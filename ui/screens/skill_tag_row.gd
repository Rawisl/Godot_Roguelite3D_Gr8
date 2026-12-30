class_name SkillTagRow
extends VBoxContainer
## What a reward card leans to, under its name: the kind of damage of an active skill with its icon, and below it the
## card's tags as filled chips, one colour per group (theme variations RewardTag*). Both lines keep their height when
## they are empty, so the parts of every card stand at the same place. On phones the tags are larger and take up to two
## rows.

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
## The size of the tags on phones, and the height kept there for their two rows.
@export var phone_tag_size := 19
@export var phone_tags_height := 62.0

var _damage_line: HBoxContainer
var _tag_line: HFlowContainer


func _ready() -> void:
	_damage_line = HBoxContainer.new()
	_damage_line.alignment = BoxContainer.ALIGNMENT_CENTER
	_damage_line.add_theme_constant_override(&"separation", damage_icon_gap)
	_add_line(_damage_line, &"Damage", line_heights.x)
	_tag_line = HFlowContainer.new()
	_tag_line.alignment = FlowContainer.ALIGNMENT_CENTER
	_tag_line.add_theme_constant_override(&"h_separation", chip_gap)
	_tag_line.add_theme_constant_override(&"v_separation", chip_gap)
	_add_line(_tag_line, &"Chips", phone_tags_height if PhoneInput.enabled else line_heights.y)


func show_skill(data: SkillData, high: bool) -> void:
	for line: Container in [_damage_line, _tag_line]:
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
	var label := _label(tr(SkillTagConfig.name_key(tag)), FONT, phone_tag_size if PhoneInput.enabled else tag_size)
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


func _add_line(line: Container, line_name: StringName, height: float) -> void:
	line.name = line_name
	line.custom_minimum_size.y = height
	line.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(line)
