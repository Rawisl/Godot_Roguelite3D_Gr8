class_name CaveAbyssBossData
extends CaveGolemBossData

## Chủ Vực, the cave's wave 30 boss (levels/cave/enemies/boss_abyss.gd): stalactites, the chain lash, the
## maw, the rifts, the dive, the waves and the eclipse. Damage numbers are multiples of the boss's attack damage.
## Reaches measured from the body (sweeps, lash, maw, dive, the rifts' length, the ranges a move is picked
## in) are metres at size 1 and grow with the boss. What is laid over the field (rift_width, drop_*,
## wave_reach, eclipse_*) is plain metres: the field does not grow with it.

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

## At half health (the dark floor) its moves come back this much sooner.
@export var dark_cooldown_mult: float = 0.75
## It lands a plain blow after this many of its big moves in a row, when the commander is close.
@export var specials_in_row: int = 2
## What the dark adds to its moves.
@export var dark_extra_drops: int = 3
@export var dark_extra_rifts: int = 2
@export var dark_extra_dives: int = 1
@export var dark_extra_waves: int = 1

## Seconds into the fight before each big move may first come.
@export var drop_first_wait: float = 1.0
@export var rift_first_wait: float = 4.0
@export var lash_first_wait: float = 6.0
@export var maw_first_wait: float = 8.0
@export var wave_first_wait: float = 10.0
@export var dive_first_wait: float = 12.0

## The rifts: cracks fanned out from its fists that run along the floor. More in the dark.
@export var rift_min: float = 3.0
@export var rift_reach: float = 13.0
@export var rifts: int = 3
@export var rift_fan: float = 26.0
@export var rift_width: float = 1.7
@export var rift_seconds: float = 0.4
@export var rift_damage: float = 1.2
@export var rift_knockback: float = 5.0
@export var rift_cooldown: float = 9.0

## The dive: it sinks, hunts the commander from under the floor, holds still under the warned ring and
## bursts out. Again in the dark.
@export var dive_min: float = 0.0
@export var dive_max: float = 20.0
@export var dive_hunt: float = 1.1
@export var dive_speed: float = 9.5
@export var dive_warning: float = 0.75
@export var dive_radius: float = 3.1
@export var dive_damage: float = 1.5
@export var dive_knockback: float = 7.0
@export var dive_cooldown: float = 15.0

## The waves: walls of dark running out from it, each with one opening. Dash through or find the
## opening. More in the dark.
@export var waves: int = 2
@export var wave_max: float = 10.0
@export var wave_reach: float = 13.0
@export var wave_speed: float = 9.0
@export var wave_opening: float = 80.0
@export var wave_damage: float = 1.1
@export var wave_knockback: float = 5.0
@export var wave_cooldown: float = 14.0

## The eclipse, only in the dark: the whole field is struck but for a few lit circles.
@export var eclipse_radius: float = 15.0
@export var eclipse_lights: int = 3
@export var eclipse_light_radius: float = 2.3
@export var eclipse_nearest: float = 4.5
@export var eclipse_damage: float = 2.2
@export var eclipse_knockback: float = 7.0
@export var eclipse_cooldown: float = 26.0
