class_name SkillHitFeel
extends Resource
## How the hits of one skill are felt as they land (SkillFeelFx, from EventBus.commander_hit_landed), as shares of the
## strength of the skill's rarity tier in SkillFeelConfig. A skill that strikes many times in a row is felt in beats:
## a hit that comes beat_gap after the last beat is a beat of its own, and the hits in between only tremble.
## A heavy hit (DamageInfo.heavy_number) is always a whole beat at full strength.

## Share of the tier's camera shake and light flash on a beat, and of the shake on a hit between two beats.
@export_range(0.0, 2.0) var shake_share: float = 1.0
@export_range(0.0, 1.0) var between_share: float = 0.35
## Game seconds from one beat to the next.
@export var beat_gap: float = 0.3
## Share of the tier's hit stop on a beat, and the fewest game seconds from one hit stop of the skill to the next: long
## for a skill that rains blows, so only the first of them holds the game.
@export_range(0.0, 2.0) var stop_share: float = 1.0
@export var stop_gap: float = 0.3
## The large slow shake of a heavy blow, which holds through its hit stop.
@export var impact: bool = false
