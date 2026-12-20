class_name SkillCard
extends RefCounted
## A skill card of the collection: one skill at one rarity tier. A two tier skill gives two cards,
## a single tier skill one. The id is "<skill id>:<tier letter>", for example "whirlwind:C".

static func make_id(skill_id: StringName, tier: int) -> StringName:
	return StringName("%s:%s" % [skill_id, RewardConfig.Tier.keys()[clampi(tier, 0, RewardConfig.Tier.size() - 1)]])


static func skill_of(card_id: StringName) -> StringName:
	return StringName(String(card_id).get_slice(":", 0))


## The tier of the card, -1 for an id that is not a card id.
static func tier_of(card_id: StringName) -> int:
	return RewardConfig.Tier.keys().find(String(card_id).get_slice(":", 1))


## Every card of the active skills, in the order of the skills: the low tier first, then the high tier.
static func all_cards(skills: Array[SkillData], config: RewardConfig) -> Array[StringName]:
	var cards: Array[StringName] = []
	for data in skills:
		if data == null or data.kind != SkillData.Kind.ACTIVE:
			continue
		var low := config.tier_of(data.id)
		cards.append(make_id(data.id, low))
		if not data.single_tier:
			cards.append(make_id(data.id, low + 1))
	return cards
