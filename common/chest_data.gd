class_name ChestData
extends Resource
## One chest type of the skill collection: the odds of the tier of its card and the shards a card the
## account already owns pays. Hand written (data/config/chests/<id>.tres).

const PATH := "res://data/config/chests/%s.tres"

@export var id: StringName
@export var name_key: StringName
@export var icon: Texture2D
## The 3D model of the chest on the opening screen (a Body and a Lid node); empty = the common chest.
@export var model: PackedScene
## Colour of the chest: its swatch while it has no icon, and the light beam over it in a run.
@export var color := Color(0.64, 0.64, 0.68, 1.0)
## Metal of its tab on the chest screen, and of the other buttons there while it is chosen: "Silver" or
## "Gold" (ChestTab*, ChestOpen* and ChestPlain* of wood_theme_vi.tres).
@export_enum("Silver", "Gold") var button_metal := "Silver"
## Odds of the tier of the card drawn: C, B, A, S.
@export var tier_weights: PackedFloat32Array = PackedFloat32Array([100.0, 0.0, 0.0, 0.0])
## Shards a duplicate of an owned card pays.
@export var shards_per_duplicate: int = 1


static func load_chest(chest_id: StringName) -> ChestData:
	return load(PATH % chest_id) as ChestData
