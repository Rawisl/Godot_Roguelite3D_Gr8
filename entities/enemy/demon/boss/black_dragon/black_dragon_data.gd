class_name BlackDragonData
extends DemonBossData
## DemonBossData of the Black Dragon: when it takes to the air, how it flies there, and how far its fire goes.

@export_group("Air")
## Moves it may use in the air, and those it uses nowhere else.
@export var air_moves: Array[StringName] = [&"black_breath", &"fire_orbs", &"wing_beat", &"fire_rain", &"chase_fire"]
@export var air_only: Array[StringName] = [&"landing", &"fire_rain", &"chase_fire"]
## Metres its model floats: while it hovers, over the fire rain, and at the top of its landing.
@export var hover_lift: float = 1.2
@export var rain_lift: float = 2.2
@export var landing_lift: float = 2.8
## Game seconds from the second stage to its first flight, in the air before it lands, and on foot before it rises again.
@export var first_flight: float = 2.5
@export var air_time: float = 10.0
@export var foot_time: float = 9.0
## Metres round the commander and metres a second it circles at during the fire rain.
@export var rain_circle: float = 5.0
@export var rain_speed: float = 7.0
## Metres a second of the chase, under the commander's own, and how fast it turns.
@export var chase_speed: float = 4.6
@export var chase_turn_deg: float = 130.0

@export_group("Fire")
## What the last stage does to its fire: how much wider it spreads and how much longer it lies.
@export var last_stage_spread: float = 1.25
@export var last_stage_linger: float = 1.4
## Share of its time burning ground gains for each notch, and the notches that count.
@export var notch_linger: float = 0.2
@export var most_notches: int = 5
