class_name BossWheelOrb
extends Control
## The card the boss wheel gave on its way to a slot of the HUD: its frame draws together into a circle round the
## picture of the skill, then the round icon flies to the slot, where it looks the same.

@export var panel_color := Color(0.115, 0.072, 0.045)
@export var border_width := 6.0
@export var corner := 21.0
## Width of the round icon before it flies.
@export var round_size := 210.0

var _card := Rect2()
var _picture := Rect2()
var _frame := StyleBoxFlat.new()

@onready var _shell: Panel = %Shell
@onready var _icon: TextureRect = %Icon


func _ready() -> void:
	visible = false
	_shell.add_theme_stylebox_override(&"panel", _frame)


## card and picture are where the card and the icon on it are on the screen; data is the skill of the card.
func open(card: Rect2, picture: Rect2, card_id: StringName, data: SkillData) -> void:
	_card = card
	_picture = picture
	TierRing.apply(_icon, data, SkillCard.tier_of(card_id))
	_frame.bg_color = panel_color
	_frame.border_color = TierRing.color(SkillCard.tier_of(card_id))
	_frame.set_border_width_all(int(border_width))
	visible = true
	draw_together(0.0)


## From the card (0) to the round icon (1). The frame covers the words of the card before it moves.
func draw_together(share: float) -> void:
	var closed := smoothstep(0.2, 1.0, share)
	var end := _round_rect()
	var area := Rect2(_card.position.lerp(end.position, closed), _card.size.lerp(end.size, closed))
	_shell.visible = share < 1.0
	_shell.modulate.a = smoothstep(0.0, 0.2, share)
	_shell.position = area.position
	_shell.size = area.size
	_frame.set_corner_radius_all(int(lerpf(corner, round_size * 0.5, closed)))
	_place(Rect2(_picture.position.lerp(end.position, closed), _picture.size.lerp(end.size, closed)))


## The round icon on its way to the slot at this place on the screen.
func fly(to: Rect2, share: float) -> void:
	_shell.visible = false
	var from := _round_rect()
	var eased := smoothstep(0.0, 1.0, share)
	_place(Rect2(from.position.lerp(to.position, eased), from.size.lerp(to.size, eased)))


func _round_rect() -> Rect2:
	var area := Vector2.ONE * round_size
	return Rect2(_card.get_center() - area * 0.5, area)


func _place(area: Rect2) -> void:
	_icon.position = area.position
	_icon.scale = Vector2.ONE * (area.size.x / _icon.size.x)
