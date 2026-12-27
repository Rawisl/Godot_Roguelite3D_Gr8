class_name BossWheelCard
extends Control
## One skill card on the strip of the boss wheel: a piece of rough wood in a metal rim of its tier, with the
## icon in the ring of the tier, the name, the tier letter and a bar of the tier colour along the bottom.
## Each part has a z index of its own, so the wood of all the cards is one draw call, and so are the rims, the bars,
## the names and the letters. Only the icons, a picture each, are drawn one by one. A modulate that is not the same on
## all of them would part them again: the rim has its colour in its draw command, and a card is darkened by a shade.

const FACE := preload("res://art/ui/chest/face.png")
const RIM := preload("res://art/ui/chest/wheel_rim.png")

## Colour over the wood of the card: dark, so that the icon and the name stand out.
@export var wood := Color(0.42, 0.38, 0.35)

var card_id: StringName

@onready var _wood: TextureRect = %Wood
@onready var _rim: Control = %Rim
@onready var _icon: TextureRect = %Icon
@onready var _name: Label = %Name
@onready var _tier: Label = %Tier
@onready var _bar: ColorRect = %Bar
@onready var _shade: ColorRect = %Shade


func _ready() -> void:
	_rim.draw.connect(func() -> void:
		_rim.draw_texture_rect(RIM, Rect2(Vector2.ZERO, _rim.size), false, ChestPlate.metal_tint(_bar.color)))


## data is the skill of the card.
func show_card(new_card_id: StringName, data: SkillData) -> void:
	if card_id == new_card_id:
		return
	card_id = new_card_id
	var tier := SkillCard.tier_of(card_id)
	var colour := TierRing.color(tier)
	TierRing.apply(_icon, data, tier)
	_name.text = tr(data.name_key) if data != null else String(card_id)
	_tier.text = String(RewardConfig.Tier.keys()[clampi(tier, 0, RewardConfig.Tier.size() - 1)])
	_tier.add_theme_color_override(&"font_color", colour)
	_bar.color = colour
	_rim.queue_redraw()
	_wood.modulate = wood
	# The same card keeps its piece of wood each time it comes by.
	_wood.texture = _piece_of_wood(absi(hash(card_id)) % 35)


## How bright the card is, 0 to 1.
func set_light(light: float) -> void:
	_shade.color.a = 1.0 - light


## A piece of the wood as large as the card, one of 35.
func _piece_of_wood(pick: int) -> AtlasTexture:
	var size_of := FACE.get_size()
	var used := (_wood.size * ChestPlate.PICTURE_SCALE).min(size_of * 0.9)
	var piece := AtlasTexture.new()
	piece.atlas = FACE
	piece.region = Rect2(size_of * 0.05 + (size_of * 0.9 - used) * Vector2(pick % 7 / 6.0, pick / 7 / 4.0), used)
	return piece
