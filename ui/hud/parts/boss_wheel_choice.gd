class_name BossWheelChoice
extends Button
## A held skill the won one can take the place of: its icon out of the HUD, large, in a moving gold border, going up and
## down a little. It grows under the pointer or the focus of the keyboard.
## The border lies under the icons of all the choices, so the borders are one draw call (gold_choice_ring.gdshader).

## Size while the pointer or the focus is on it, and how fast it comes.
@export var lit_scale := 1.1
@export var lit_time := 0.1
## How much the border swells and how many times a second.
@export var ring_swell := 0.03
@export var ring_beats := 1.2
## How far the icon goes up and down, and the seconds of one time up and down.
@export var bob_height := 13.0
@export var bob_time := 1.7

var skill_name := ""

var _tween: Tween
var _flown := 1.0
var _swell := 1.0

@onready var _body: Control = %Body
@onready var _lit: Control = %Lit
@onready var _icon: TextureRect = %Icon
@onready var _ring: ColorRect = %Ring


func _ready() -> void:
	for change in [mouse_entered, mouse_exited, focus_entered, focus_exited]:
		change.connect(_show_lit)


## data is the skill of the card.
func show_skill(card_id: StringName, data: SkillData) -> void:
	TierRing.apply(_icon, data, SkillCard.tier_of(card_id))
	skill_name = tr(data.name_key) if data != null else ""


## The icon on its way from its place in the HUD (share 0) to its own here (share 1).
func fly(from: Rect2, share: float) -> void:
	var start := get_global_transform().affine_inverse() * from.get_center()
	var home := Vector2(size.x * 0.5, _body.size.y * 0.5)
	_body.position = start.lerp(home, share) - _body.size * 0.5
	# The icon is what the slot shows; the body has the border round it.
	_flown = lerpf(from.size.x / _icon.size.x, 1.0, share)
	# What it had swelled to is gone by the time it is back in its slot.
	_scale_body(share)


## Width of the icon, 1 to 0 and back: it turns over.
func turn(share: float) -> void:
	_icon.scale.x = share


## Size of the icon with its border, 1 for its own.
func swell(factor: float) -> void:
	_swell = factor
	_scale_body()


## Middle of the icon on the screen.
func icon_centre() -> Vector2:
	return _lit.get_global_transform() * (_lit.size * 0.5)


## How far the border is there, and where the icon is on its way up and down: at is in seconds, and stands still
## (0) with reduced motion.
func show_waiting(share: float, at: float) -> void:
	_ring.modulate.a = share
	_ring.scale = Vector2.ONE * (1.0 + ring_swell * sin(TAU * ring_beats * at))
	_lit.position.y = -bob_height * share * sin(TAU * at / bob_time)


func _show_lit() -> void:
	var on := not disabled and (is_hovered() or has_focus(true))
	if _tween != null:
		_tween.kill()
	_tween = create_tween().set_ignore_time_scale()
	_tween.tween_property(_lit, ^"scale", Vector2.ONE * (lit_scale if on else 1.0), lit_time)


func _scale_body(swelled := 1.0) -> void:
	_body.scale = Vector2.ONE * _flown * lerpf(1.0, _swell, swelled)
