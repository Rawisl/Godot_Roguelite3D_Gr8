class_name DemonBossData
extends BossData
## BossData of a dark point boss. base_damage is its plain hit, attack_interval the pause between two moves and
## attack_range how near it walks up. The armour is the first part of its HP: set armor_hp to the share the first
## stage takes, so the armour breaks as the second stage starts.

@export_group("Fight")
## Shares of the whole HP the second, third... stage starts at.
@export var stages: Array[float] = [0.6, 0.3]
@export var moves: Array[DemonBossMove] = []
## A move used last is this much less likely to be picked again at once.
@export_range(0.0, 1.0) var repeat_weight: float = 0.3
## The moves it has when it fights for the commander (HeroAlly): blows that hurt whoever stands in them. The others are
## made for the commander or call its own kind. It stays in its first stage then.
@export var ally_moves: Array[StringName] = []

@export_group("Looks")
## What its blows throw up, and the ground they leave behind.
@export var blow_material: Material
@export var pool_material: Material
## Colours of its effects, drawn from blow_material when empty.
@export var fx_look: DemonFxLook
## How its blows and the turns of its fight are felt: hit stops, camera shakes. Nothing is felt without it.
@export var feel: BossFeel


func find_move(move_id: StringName) -> DemonBossMove:
	for move in moves:
		if move != null and move.id == move_id:
			return move
	return null
