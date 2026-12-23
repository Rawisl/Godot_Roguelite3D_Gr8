class_name CaveJailerBossData
extends CaveTwoHeadBossData

## Cai Ngục, the cave's wave 5 boss (levels/cave/enemies/boss_jailer.gd): chain cast, stomp, cleave and whirl.
## Damage numbers are multiples of the boss's attack damage.

@export var cast_min: float = 4.5
@export var cast_reach: float = 16.0
@export var cast_width: float = 1.8

## Seconds of whirling before the throw, and the last of them with the aim fixed and shown.
@export var cast_warning: float = 0.95
@export var cast_lock: float = 0.42
@export var cast_flight: float = 0.11
@export var cast_damage: float = 0.6
@export var cast_cooldown: float = 6.5
@export var cast_cooldown_broken: float = 4.5

## Radians a second it turns after the commander while it whirls, and how far ahead of a running
## commander it throws (share of where it will be when the hook lands).
@export var cast_turn: float = 5.0
@export var cast_lead: float = 0.75
@export var pull_seconds: float = 0.45

## The chain lets go this far from the jailer.
@export var pull_stop: float = 2.4

## The stamp after the pull, sized against a commander let go at pull_stop: running (6 m/s) it does not
## make the edge in the warning, dashing (4 m) it does. Not scaled with the boss, so that holds.
@export var jailer_stomp_radius: float = 6.6
@export var jailer_stomp_warning: float = 0.7
@export var jailer_stomp_damage: float = 1.5
@export var cleave_ahead: float = 2.4
@export var cleave_radius: float = 2.6
@export var cleave_warning: float = 1.1
@export var cleave_damage: float = 1.5

## The whirl: metres it picks it from, the chain's reach, seconds wound up and turning, turns a
## second, its walk, and the least time between two hits of it.
@export var whirl_pick: float = 7.0
@export var whirl_reach: float = 4.0
@export var whirl_warning: float = 0.7
@export var whirl_seconds: float = 2.4
@export var whirl_turns: float = 1.6
@export var whirl_walk: float = 2.4
@export var whirl_hit_gap: float = 0.55
@export var whirl_damage: float = 0.7
@export var whirl_knockback: float = 5.0
@export var whirl_cooldown: float = 12.0
