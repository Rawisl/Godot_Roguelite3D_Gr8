class_name AllyRules
extends Resource
## Rules every ally hero shares, and how it fights by itself (AllyAutoFighter). Edited by hand in data/config/ally_rules.tres.

## Allies that come along in one run.
@export var max_per_run: int = 2
## Game seconds a fallen ally takes to come back, while its card has lives left.
@export var revive_time: float = 60.0
## Share of its full HP an ally that rests in the fortress quarter gets back each game second.
@export_range(0.0, 1.0) var rest_heal: float = 0.01
## Metres from the way in at which an ally goes inside to rest.
@export var door_reach: float = 2.0

@export_group("Recruiting")
## Prestige for one roll, and the lives it puts on the card of the hero it brings.
@export var roll_price: int = 300
@export var roll_lives: int = 3

@export_group("Fighting by itself")
## Radius of the ground a hero keeps to, round the spot the player chose for it: it picks its targets there.
@export var zone_radius: float = 6.0
## A hero after an enemy lets go of it and walks back once this far from its spot.
@export var leash_radius: float = 9.0
## Share of zone_radius from its spot at which a hero that walks back takes up the fight again.
@export_range(0.1, 1.0) var back_share: float = 0.5
## Seconds between two looks for the nearest enemy.
@export var look_interval: float = 0.25
## With nobody to fight it strolls to another place within this share of its zone, resting between these seconds.
@export_range(0.0, 1.0) var stroll_share: float = 0.6
@export var stroll_rest_min: float = 2.0
@export var stroll_rest_max: float = 4.5
## A skill that works round the hero goes off with an enemy within this share of its radius.
@export_range(0.1, 1.0) var around_share: float = 0.75

@export_group("Hunting")
## A hunting ally leaves the enemy it goes for when another is nearer by this many metres.
@export var hunt_switch: float = 2.0
## An enemy another ally already fights counts as this many metres further away, so two allies part.
@export var hunt_share_cost: float = 1000.0
## Seconds without getting on before it gives an enemy up, and seconds that enemy is then left alone.
@export var hunt_patience: float = 2.5
@export var hunt_forget: float = 8.0
