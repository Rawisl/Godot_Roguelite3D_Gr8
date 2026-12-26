class_name BossWheelCard
extends PanelContainer
## One skill card on the strip of the boss wheel: a piece of rough wood in a metal rim of its tier, with the
## icon in the ring of the tier, the name, the tier letter and a bar of the tier colour along the bottom.

## Colour over the wood of the card: dark, so that the icon and the name stand out.
@export var wood := Color(0.42, 0.38, 0.35)
@export var rim_width := 5.0

@onready var _icon: TextureRect = %Icon
@onready var _name: Label = %Name
@onready var _tier: Label = %Tier
@onready var _bar: ColorRect = %Bar

var card_id: StringName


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
	var frame := ChestTile.new()
	frame.wood = wood
	frame.rim = colour
	frame.rim_width = rim_width
	# The same card keeps its piece of wood each time it comes by.
	frame.pick = absi(hash(card_id)) % 35
	frame.set_content_margin_all(12.0)
	add_theme_stylebox_override(&"panel", frame)
