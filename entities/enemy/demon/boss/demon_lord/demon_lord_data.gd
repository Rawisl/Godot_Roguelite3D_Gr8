class_name DemonLordData
extends DemonBossData
## DemonBossData of the Demon Lord, with the numbers of its rite and of its true body that no plain move has.

@export_group("Eclipse")
## Moves of the second stage between two burnings of the sun, and metres the far ground of it reaches to.
@export var eclipse_every: int = 2
@export var eclipse_reach: float = 22.0
## Metres the pit draws from, and how fast, against the commander's own run.
@export var pit_reach: float = 18.0
@export var pit_pull: float = 3.0
## Game seconds from the burst of the pit to the ring that runs out from it, metres to the edge of that, and its share of
## the strength of the burst.
@export var pit_wave_after: float = 0.9
@export var pit_wave_reach: float = 15.0
@export var pit_wave_power: float = 0.7
## Game seconds it takes to sink into its shadow, the first time and between two blows, and to be with the commander as that.
@export var sink_time: float = 0.5
@export var sink_again: float = 0.24
@export var stalk_time: float = 0.4
## Degrees between the three cuts its sword sends out together, and the share of the wind-up the second blow of it keeps.
@export var dusk_fan: float = 32.0
@export var dusk_haste: float = 0.85
## Metres from the commander it comes up at, round the slam of its claw, and that its sword is thrust out of the shadow.
@export var stalk_gap: float = 3.9
@export var claw_slam: float = 5.5
@export var shadow_thrust: float = 11.0

@export_group("Call")
## Game seconds between two groups of demons it calls, how many come at a time, and how long their portals show before.
@export var call_every: float = 30.0
@export var call_count: int = 3
@export var call_warning: float = 1.6
## Metres from it they come out at, and the most of them alive at once: past that no more come.
@export var call_reach: float = 6.0
@export var call_most: int = 9
@export var call_kinds: Array[StringName] = [&"blade_breaker", &"mana_leech", &"meteor_caller", &"ward_bearer", &"life_trader"]

@export_group("Aftershock")
## Share of its whole HP the barrier loses, once a move, to a move at the commander that touches it, those of the moves
## with a share of their own, and the share of its HP that is always left to it. A blow at the barrier itself is a plain one.
@export_range(0.0, 1.0) var aftershock_share: float = 0.02
@export var aftershock_shares: Dictionary[StringName, float] = {&"black_apocalypse": 0.05, &"abyss_eye": 0.0}
@export_range(0.0, 1.0) var aftershock_floor: float = 0.1

@export_group("Finishers")
## Share of its whole HP the commander loses when it is caught, and the game seconds the lord rests after that.
@export_range(0.0, 1.0) var finisher_share: float = 0.4
@export var finisher_rest: float = 1.0
## Game seconds until the lord is gone into the dark.
@export var reap_gone_after: float = 0.6

@export_group("Armour")
## What the armour lets through of a hit, against the whole of it: with all four plates on, with none, and from a side that
## is open.
@export var closed_share: float = 0.3
@export var bare_share: float = 0.85
@export var open_share: float = 2.0
## Degrees a side takes of the ring, and metres to the ring.
@export var open_arc_deg: float = 94.0
@export var compass_radius: float = 5.2
## Game seconds a side stays open after a blow, those the lord stands there before it fights on, how fast it turns then
## against its own pace, and the seconds all sides are open with its sword in a pillar.
@export var open_seconds: float = 5.0
@export var spent_seconds: float = 1.0
@export_range(0.0, 1.0) var open_turn: float = 0.4
@export var stuck_seconds: float = 3.5
## Share of the armour that must be dealt to an open side to tear its plate off, the share of its HP that goes with the
## plate, and the game seconds it reels then.
@export_range(0.0, 1.0) var plate_worth: float = 0.2
@export_range(0.0, 1.0) var plate_loss: float = 0.2
@export var torn_pause: float = 0.6
## Metres from its feet to the outer edge of each ring its hammer sends out, one after the other.
@export var quake_rings: Array[float] = [5.0, 9.5, 14.0]
## Share of the wind-up the blows after the first keep, of the quake and of hammer and sword in turn.
@export var next_blow: float = 0.8
## Metres round its feet the sweep passes over.
@export var sweep_hole: float = 4.0

@export_group("False death")
## Game seconds it lies as if dead, and rests once it has risen.
@export var down_seconds: float = 3.8
@export var risen_rest: float = 1.6
## Decibels the music sinks by meanwhile.
@export var hush_db: float = 30.0

@export_group("True body")
## Game seconds after a blow its echo does it again, and the echo's share of its strength.
@export var echo_delay: float = 1.2
@export var echo_power: float = 0.6
## Share of the wind-up the dashes after the first one keep, and the cuts of the echo.
@export var next_dash: float = 0.72
@export var echo_haste: float = 0.65
## The shortest dash worth making, metres.
@export var least_glide: float = 5.0
## Metres the model leaps up, and how fast its shadow follows the commander.
@export var leap_lift: float = 4.0
@export var leap_speed: float = 7.5
## Game seconds from its landing to the ring that runs out from it, and metres to the edge of that.
@export var leap_wave_after: float = 1.0
@export var leap_wave_reach: float = 14.0
## Metres a cut at its feet reaches, and from where one far off strikes.
@export var near_slash: float = 5.5
@export var far_slash_from: float = 4.5
## Metres round its feet the black apocalypse leaves alone.
@export var ruin_hole: float = 4.5
