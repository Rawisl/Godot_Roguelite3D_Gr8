class_name JadeGuardData
extends EnemyData

## The jade guard (levels/cave/enemies/jade_guard.gd). Its light is invuln_hp_threshold and invuln_duration.

@export_group("Elite: ice")
## Under this share of its max HP it shuts itself in ice, once.
@export var ice_hp_threshold: float = 0.25
@export var ice_seconds: float = 4.0
## The last of ice_seconds, in which the ice shakes and cracks and the ring of its blast shows.
@export var blast_warning: float = 1.5
@export var blast_radius: float = 4.0
## A multiple of its attack damage.
@export var blast_damage: float = 2.5
@export var blast_knockback: float = 4.0
