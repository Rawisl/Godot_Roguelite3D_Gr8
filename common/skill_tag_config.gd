class_name SkillTagConfig
extends Resource
## The tags of the reward cards: short words for what a card leans to (burst damage, area, stun, ...). Every card's tags
## are in this one table. A tag's name is the locale key "skill.tag.<tag>". Physical and magic are not tags: the card
## reads them from SkillData.damage_type.

const GROUPS: Array[StringName] = [&"damage", &"control", &"defence", &"support"]

## The tags of each group, in the order a card shows them. The groups show in the order of GROUPS.
## defence holds what keeps the commander alive or makes the sword stronger.
@export var damage: Array[StringName] = []
@export var control: Array[StringName] = []
@export var defence: Array[StringName] = []
@export var support: Array[StringName] = []
## Card id -> its tags, in any order. Stat cards and tower upgrades have none.
@export var cards: Dictionary[StringName, PackedStringArray] = {}
## The same for the higher tier of a skill with a tier pair. A skill that is not here has the tags of cards at both tiers.
@export var cards_high: Dictionary[StringName, PackedStringArray] = {}


## The tags of a card, in the order they show.
func tags_of(card_id: StringName, high: bool) -> Array[StringName]:
	var own: PackedStringArray = cards.get(card_id, PackedStringArray())
	if high:
		own = cards_high.get(card_id, own)
	var out: Array[StringName] = []
	for group in GROUPS:
		for tag: StringName in get(group):
			if own.has(tag):
				out.append(tag)
	return out


## The group a tag is in; empty for a tag no group has.
func group_of(tag: StringName) -> StringName:
	for group in GROUPS:
		if (get(group) as Array[StringName]).has(tag):
			return group
	return &""


static func name_key(tag: StringName) -> StringName:
	return StringName("skill.tag.%s" % tag)
