class_name AllySkillRow
extends HBoxContainer
## A skill on the card of an ally hero: its icon, name and what it does, and the level that opens it. A slot that has no
## skill yet says so.

@export var empty_shade := Color(1.0, 1.0, 1.0, 0.45)

@onready var _icon: TextureRect = %Icon
@onready var _name: Label = %SkillName
@onready var _level: Label = %Level
@onready var _about: Label = %About


func show_skill(skill: SkillData, level: int) -> void:
	_level.text = UiFormat.tr_fmt(&"allies.skill_level", {"level": level})
	_icon.texture = skill.icon if skill != null else null
	_name.text = tr(skill.name_key if skill != null else &"allies.skill_empty")
	_about.visible = skill != null
	_about.text = UiFormat.plain(SkillText.description(skill)) if skill != null else ""
	modulate = Color.WHITE if skill != null else empty_shade
