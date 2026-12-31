class_name ChestData
extends Resource
## One chest type of the skill collection: the odds of the tier of its card and the shards a card the
## account already owns pays, and the cards it holds: each map of the campaign has a chest with A and S cards of its
## own, and shares its C and B cards with one other map. Hand written (data/config/chests/<id>.tres).

const PATH := "res://data/config/chests/%s.tres"

@export var id: StringName
@export var name_key: StringName
## The name on its tab of the chest screen.
@export var tab_key: StringName
## The name of the mode whose bosses drop it, for the line that says where to get more.
@export var mode_key: StringName
@export var icon: Texture2D
## The 3D model of the chest on the opening screen (a Body and a Lid node); empty = the common chest.
@export var model: PackedScene
## Multiplied into the wood and the metal of the model, so chests that share a model look different.
@export var wood_tint := Color.WHITE
@export var metal_tint := Color.WHITE
## Colour of the chest: the light beam over it in a run.
@export var color := Color(0.64, 0.64, 0.68, 1.0)
## Odds of the tier of the card drawn: C, B, A, S.
@export var tier_weights: PackedFloat32Array = PackedFloat32Array([100.0, 0.0, 0.0, 0.0])
## Shards a duplicate of an owned card pays.
@export var shards_per_duplicate: int = 1
## The cards that can come (SkillCard ids); empty = every card.
@export var cards: Array[StringName] = []


static func load_chest(chest_id: StringName) -> ChestData:
	return load(PATH % chest_id) as ChestData


## Those of all the cards that can come out of this chest, in the same order.
func cards_from(all: Array[StringName]) -> Array[StringName]:
	if cards.is_empty():
		return all
	return all.filter(func(card: StringName) -> bool: return card in cards)
