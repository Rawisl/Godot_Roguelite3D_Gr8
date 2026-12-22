class_name CavePriestBossData
extends CaveTwoHeadBossData

## Chủ Tế, the cave's wave 25 boss (levels/cave/enemies/boss_priest.gd): ice and soul-fire tides, the
## cocoon ward and the row of pillars. Damage numbers are multiples of the boss's attack damage.

@export var tide_reach: float = 10.0
@export var tide_warning: float = 1.15

## Seconds from one half going off to the next.
@export var tide_beat: float = 1.35
@export var tide_beats: int = 3
@export var ice_damage: float = 0.9
@export var ice_slow: float = 0.45
@export var ice_slow_seconds: float = 2.0
@export var fire_damage: float = 1.3
@export var tide_cooldown: float = 9.0
@export var call_cooldown: float = 18.0
@export var call_seconds: float = 1.4
@export var cocoons: int = 3
@export var cocoon_ring: float = 6.5

## A cocoon's health, as a share of the boss's.
@export var cocoon_hp: float = 0.06
@export var ward_taken_mult: float = 0.15

## The row of pillars: how many, metres apart and wide, the warning on each and the seconds
## between one going off and the next.
@export var row_min: float = 5.0
@export var row_max: float = 18.0
@export var row_pillars: int = 7
@export var row_step: float = 2.3
@export var row_radius: float = 1.35
@export var row_warning: float = 0.75
@export var row_gap: float = 0.16
@export var row_damage: float = 1.1
@export var row_cooldown: float = 8.0
