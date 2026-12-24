class_name BomberSkillData
extends EnemySkillData

## The leap onto its target that ends in the blast; an elite leaves fire.

## At its target and unable to leap for this long, it lights the fuse where it stands.
@export var fuse_after: float = 0.0
@export var crouch_time: float = 0.0
@export var leap_time: float = 0.0
@export var leap_height: float = 0.0
@export var fire_radius: float = 0.0
@export var fire_seconds: float = 0.0
@export var fire_tick: float = 0.0
## Of the blast, each tick.
@export var fire_damage: float = 0.0
