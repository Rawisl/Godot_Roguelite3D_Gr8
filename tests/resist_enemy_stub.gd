extends "res://entities/enemy/enemy.gd"
## Test stub: an Enemy with a resistance per damage type and one for hits with no type (towers).

var resist_table: Dictionary = {}
var untyped_resist: float = 1.0

func get_resist(damage_type: Enums.DamageType) -> float:
	return resist_table.get(damage_type, 1.0)

func get_untyped_resist() -> float:
	return untyped_resist
