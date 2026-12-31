class_name AllyRow
extends Button
## One hero in the list of the ally screen: its face, name and role, and the lives on its card or that there is none.
## The one whose card is open is lit, and one that is picked for the party wears a gold tag.

@export var none_shade := Color(0.55, 0.52, 0.5)

var id: StringName

@onready var _face: TextureRect = %Face
@onready var _name: Label = %HeroName
@onready var _role: Label = %Role
@onready var _lives: Label = %Lives
@onready var _heart: Control = %Heart
@onready var _picked: Control = %Picked


func show_hero(hero: AllyData, lives: int, picked: bool, open: bool) -> void:
	id = hero.id
	_face.texture = hero.avatar
	_name.text = tr(hero.name_key)
	_role.text = tr(AllyData.ROLE_KEYS[hero.role])
	_heart.visible = lives > 0
	_lives.text = str(lives) if lives > 0 else tr(&"allies.none")
	_picked.visible = picked
	(%Body as Control).modulate = Color.WHITE if lives > 0 else none_shade
	set_pressed_no_signal(open)
