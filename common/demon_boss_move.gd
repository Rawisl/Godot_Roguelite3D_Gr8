class_name DemonBossMove
extends Resource
## One move of a dark point boss: when it may be picked, how long it winds up, the ground it covers and what it
## does to whoever stands there. DemonBoss plays a plain one from these numbers alone; a move with more to it has
## its own code in the boss's script, and still takes its numbers from here.

## Where the ground of the move lies: round the boss, round the target, a strip or a cone toward the target, or a
## cone behind the boss. NONE: the boss's own code decides.
enum Ground { NONE, SELF, TARGET, LINE, CONE, BEHIND }

@export var id: StringName

@export_group("Choice")
## Stages of the fight it belongs to, first and last.
@export var first_stage: int = 1
@export var last_stage: int = 3
## Only below this share of the boss's HP.
@export_range(0.0, 1.0) var below_hp: float = 1.0
## Once in the whole fight.
@export var once: bool = false
@export var weight: float = 1.0
## Metres to the target it is picked at.
@export var min_range: float = 0.0
@export var max_range: float = 6.0
@export var cooldown: float = 8.0
## Whether the boss uses it on the barrier too.
@export var hits_barrier: bool = true

@export_group("Timing")
## Game seconds of the wind-up, shown in red on the ground, and of the pause after the last hit.
@export var windup: float = 1.0
@export var recover: float = 0.8
## Hits, and the game seconds from one to the next.
@export var hits: int = 1
@export var gap: float = 0.5
## Game seconds a lasting move runs (a flight, a stance, a ritual).
@export var duration: float = 0.0
## The pose the model takes (DemonBossModel.POSES).
@export var pose: StringName = &"strike"

@export_group("Ground")
@export var ground: Ground = Ground.SELF
## Radius of a circle or a cone, length of a strip.
@export var size: float = 4.0
@export var width: float = 2.0
@export var arc_deg: float = 90.0

@export_group("Effect")
## Times the boss's plain hit (BossData.base_damage).
@export var power: float = 1.0
@export var push: float = 0.0
@export var pull: float = 0.0
## Game seconds the commander is stunned, and sees nothing but blur.
@export var stun: float = 0.0
@export var blind: float = 0.0
@export var slows: bool = false
## Game seconds it keeps the commander from casting skills.
@export var lock: float = 0.0
## How many things it calls, throws or lays.
@export var count: int = 0

@export_group("Looks")
## How hard each hit shakes the screen: 0 for a light blow, 0.35 for a heavy one, up to 0.8 for the end of a chain.
@export_range(0.0, 1.0) var shake: float = 0.0
## Real seconds the game holds still as a hit catches the commander (HeavyBlow), at most 0.15. Above 0 the move is a
## heavy one: its shake is then a blow to the camera, not a tremble. 0.04 to 0.06 for a heavy cut, 0.08 to 0.12 for a
## slam or the end of a chain, 0.15 for the one great blow of a fight.
@export_range(0.0, 0.15) var hit_stop: float = 0.0
## The ground takes the blow too: it is felt, for half as long, even when it catches nobody.
@export var slams: bool = false
## How heavy the hit looks (DemonImpact).
@export_range(0.3, 1.6) var strength: float = 1.0

@export_group("Pool")
## Ground it leaves behind (DemonPool); 0 seconds leaves none.
@export var pool_seconds: float = 0.0
@export var pool_interval: float = 0.5
@export var pool_power: float = 0.2
@export var pool_slows: bool = false
