class_name BlackDragonData
extends DemonBossData
## DemonBossData of the Black Dragon: when it takes to the air, how it flies there, and how far its fire goes.

@export_group("Air")
## Moves it may use in the air, and those it uses nowhere else.
@export var air_moves: Array[StringName] = [&"black_breath", &"fire_nova", &"fire_orbs", &"wing_beat", &"fire_rain", &"chase_fire"]
@export var air_only: Array[StringName] = [&"landing", &"fire_rain", &"chase_fire"]
## Metres its model floats: while it hovers, over the fire rain, and at the top of its landing.
@export var hover_lift: float = 1.2
@export var rain_lift: float = 2.2
@export var landing_lift: float = 2.8
## Game seconds from the second stage to its first flight, in the air before it lands, and on foot before it rises again.
@export var first_flight: float = 2.5
@export var air_time: float = 10.0
@export var foot_time: float = 9.0
## The same over the circle it burns under itself, and while it chases.
@export var nova_lift: float = 3.4
@export var chase_lift: float = 4.2
## Times its plain hit the blow is that it drops back with into the circle it burnt.
@export var nova_landing_power: float = 1.2
@export var nova_landing_push: float = 4.0
## Metres round the commander and metres a second it circles at during the fire rain.
@export var rain_circle: float = 5.0
@export var rain_speed: float = 7.0
## Metres a second of the chase, under the commander's own, and how fast it turns.
@export var chase_speed: float = 4.6
@export var chase_turn_deg: float = 130.0

@export_group("Feel")
## Blow -> how it is felt. By the id of its move, or: nova_landing, slice (each part of the sweep), meteor, meteor_small,
## armour (its armour breaks), death_fall, death_burst, and struck for a heavy cut of the commander's own that it takes.
@export var feel: Dictionary[StringName, BlowFeel] = {}

@export_group("Breath")
## Degrees its head follows the commander to each side, how fast it turns at most, and how fast it gets up to that and
## down from it, in degrees a second each second.
@export var aim_limit_deg: float = 60.0
@export var aim_speed_deg: float = 38.0
@export var aim_rise_deg: float = 70.0
## Metres ahead of its feet its neck turns round, and from there to its mouth: the breath starts under it.
@export var neck_ahead: float = 2.2
@export var mouth_ahead: float = 3.6
## Metres the trail it burns on the ground is wide.
@export var trail_width: float = 2.8

@export_group("Rain")
## Gates in the air its fire comes out of, how far round the commander and how high they hang, and how wide they are.
@export var portals: int = 5
@export var portal_ring: float = 7.5
@export var portal_height: float = 6.8
@export var portal_width: float = 3.6

@export_group("Fire")
## Game seconds the trail of the chase burns.
@export var chase_burn: float = 3.0
## Degrees the fan of fire turns through in the last stage, and the game seconds its ground burns then.
@export var last_sweep_deg: float = 360.0
@export var last_sweep_pool: float = 1.2
## What the last stage does to its fire: how much wider it spreads and how much longer it lies.
@export var last_stage_spread: float = 1.25
@export var last_stage_linger: float = 1.4
## Share of its time burning ground gains for each notch, and the notches that count.
@export var notch_linger: float = 0.2
@export var most_notches: int = 5
