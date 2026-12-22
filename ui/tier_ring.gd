class_name TierRing
extends RefCounted
## Puts a skill's plain icon on a TextureRect with the ring of a rarity tier under it. The colours and
## the look of the ring live in art/materials/tier_ring.tres; each rect gets its own copy of that
## material, because the tier differs per card and per slot.

const REWARD_CONFIG: RewardConfig = preload("res://data/config/reward_config.tres")
const BASE: ShaderMaterial = preload("res://art/materials/tier_ring.tres")
const TIER_PARAMS: Array[StringName] = [&"tier_c", &"tier_b", &"tier_a", &"tier_s"]

static var _square_cache: Dictionary = {}

## A skill without a plain icon keeps its own icon and no ring.
static func apply(rect: TextureRect, data: SkillData, tier: int) -> void:
	if data == null or data.icon_plain == null:
		rect.texture = data.icon if data != null else null
		rect.material = null
		return
	rect.texture = plain_icon(data, tier)
	rect.material = material_for(rect.material, tier)

## The skill's plain icon at a tier: the higher tier of a pair has one of its own.
static func plain_icon(data: SkillData, tier: int) -> Texture2D:
	if data.icon_high != null and tier > REWARD_CONFIG.tier_of(data.id):
		return data.icon_high
	return data.icon_plain

## The rect's own ring material set to this tier, or a new copy of the base one.
static func material_for(current: Material, tier: int) -> ShaderMaterial:
	var mat := current as ShaderMaterial
	if mat == null or mat.shader != BASE.shader:
		mat = BASE.duplicate() as ShaderMaterial
	mat.set_shader_parameter(&"tier", clampi(tier, 0, TIER_PARAMS.size() - 1))
	return mat

## True for an icon whose corner area is filled (the square tower cards): the ring is then a rounded
## square, as the shader decides from the same spot. Cached per texture.
static func is_square(texture: Texture2D) -> bool:
	if texture == null:
		return false
	if not _square_cache.has(texture):
		var image := texture.get_image()
		_square_cache[texture] = image != null and image.get_pixel(int(image.get_width() * 0.15),
				int(image.get_height() * 0.15)).a > 0.5
	return _square_cache[texture]

## How far the ring reaches from the icon's centre towards a corner, as a share of the half size: 1 for
## a round ring, the rounded corner of the square frame otherwise.
static func corner_reach(texture: Texture2D) -> float:
	if not is_square(texture):
		return 1.0
	var value: Variant = BASE.get_shader_parameter(&"square_corner")
	var corner: float = value if value is float else 0.2
	return (1.0 - corner) * sqrt(2.0) + corner

## The ring colour of a tier, for text that names the tier.
static func color(tier: int) -> Color:
	var value: Variant = BASE.get_shader_parameter(TIER_PARAMS[clampi(tier, 0, TIER_PARAMS.size() - 1)])
	return value if value is Color else Color.WHITE
