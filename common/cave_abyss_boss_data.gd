class_name CaveAbyssBossData
extends CaveGolemBossData

## Chủ Vực, the cave's wave 30 boss (levels/cave/enemies/boss_abyss.gd): stalactites, the chain lash and
## the maw. Damage numbers are multiples of the boss's attack damage.

@export var drops: int = 6
@export var drop_radius: float = 2.1
@export var drop_spread: float = 9.0
@export var drop_warning: float = 1.35
@export var drop_fall: float = 0.3
@export var drop_damage: float = 1.2
@export var drop_cooldown: float = 9.0
@export var lash_reach: float = 7.5
@export var lash_arc: float = 300.0
@export var lash_warning: float = 1.3
@export var lash_spin: float = 0.38
@export var lash_damage: float = 1.4
@export var lash_cooldown: float = 10.0
@export var lash_knockback: float = 8.0

## The flail's whirl over its head: metres from the hand, and radians a second at the start and at
## the throw (the throw goes on at that speed round the warned ground).
@export var whirl_radius: float = 1.7
@export var whirl_speed_start: float = 6.0
@export var whirl_speed_end: float = 14.0

## The abyss under its feet: it draws the commander in while it roars, then pounds the ring.
@export var maw_pick_min: float = 3.5
@export var maw_pick_max: float = 12.0
@export var maw_radius: float = 4.2
@export var maw_pull_speed: float = 3.6
@export var maw_damage: float = 1.4
@export var maw_knockback: float = 6.0
@export var maw_cooldown: float = 14.0
