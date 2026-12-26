class_name EnemySkillData
extends Resource

## What every skill of an arena unit has. Each unit adds its own numbers in a class of its own, kept in
## data/enemies/skills/. Every number is set there; the defaults here are empty on purpose.
## Damage is a multiple of the unit's attack damage, metres and game seconds.

## Only an elite of the type has the skill; the normal unit fights as it always did.
@export var elite_only: bool = false
## Seconds from the end of the skill to the next.
@export var cooldown: float = 0.0
## The skill starts with the commander no further than this.
@export var cast_range: float = 0.0
## And no nearer than this: closer, the unit fights with its blade.
@export var min_range: float = 0.0
