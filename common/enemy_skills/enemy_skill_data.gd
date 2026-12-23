class_name EnemySkillData
extends Resource

## What every skill of an arena unit has. Each unit adds its own numbers in a class of its own, kept in
## data/enemies/skills/. Damage is a multiple of the unit's attack damage, metres and game seconds.

## Only an elite of the type has the skill; the normal unit fights as it always did.
@export var elite_only: bool = false
## Seconds from the end of the skill to the next.
@export var cooldown: float = 6.0
## The skill starts with the commander no further than this.
@export var cast_range: float = 5.0
