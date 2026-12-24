class_name ShadowDragonData
extends DragonData
## DragonData of the Shadow Dragon: how it hides in the ground, its false copies and what its darkness does.

@export_group("Shadow")
## Game seconds it takes to go into the ground.
@export var melt_time: float = 0.6
## Metres from the commander it rises again.
@export var rise_ring: float = 2.4
## Radius of the stain on the ground where it hides or will rise.
@export var stain_radius: float = 2.2
## The shortest dash worth making, metres.
@export var least_dash: float = 5.0

@export_group("False copies")
## The bite of a copy, and the game seconds a copy stays unless it is broken first.
@export var double_bite: DemonBossMove
@export var double_life: float = 20.0
## Metres from the commander the dragon and its copies stand after a split, nearer or further where the ground asks for it.
@export var double_ring: float = 7.0
## Metres from one of them to the next that are enough: closer and their bodies lie over each other.
@export var double_room: float = 13.0
## Game seconds the copies stand where they appeared.
@export var double_settle: float = 0.7
## Times its own speed the dragon walks at while copies of it stand, and they with it: the true one must not be told by its
## pace.
@export var pack_speed: float = 1.5
## Game seconds ahead a copy may reckon where the commander runs to, and the speed in metres a second that counts as running.
@export var pack_lead_time: float = 2.0
@export var pack_heeds_speed: float = 1.5
## Degrees between the sides of the commander two of them hold, and metres between their bodies below which they part.
@export_range(0.0, 180.0) var pack_apart_deg: float = 60.0
@export var pack_room: float = 7.0
## How hard they part, against 1 for the way they are going.
@export var pack_push: float = 1.4
## Metres of way another side must save each of them before they change, and the game seconds between two such thoughts.
@export var pack_loyalty: float = 2.5
@export var pack_think: float = 0.3
## A copy the commander has run away from slips through the ground, as the dragon does, and comes up ahead: game seconds
## before the same one may do so again (0 for never), and between two of them; metres ahead of the commander it comes up, and
## the game seconds the stain shows there first.
@export var slip_cooldown: float = 6.0
@export var slip_gap: float = 1.6
@export var slip_ahead: float = 9.0
@export var slip_warning: float = 0.8
## Most copies the notches add to the plain number.
@export var most_notches: int = 3
## Metres to a copy that make changing places worth it.
@export var swap_least: float = 2.5
## Pause after a split or a change of places, so its next blow comes from the new place.
@export var quick_rest: float = 0.6

@export_group("Darkness")
## Share of its speed the commander loses in the veil of night, and the game seconds that lasts past its edge.
@export_range(0.0, 1.0) var night_slow: float = 0.4
@export var night_linger: float = 0.5
## Share of its speed the commander loses in the grip of a shadow hand, and for how long.
@export_range(0.0, 1.0) var grip_slow: float = 0.95
@export var grip_time: float = 0.9
## Metres from the first hand to those round it.
@export var hand_ring: float = 3.1
## Metres of light the eclipse leaves the commander.
@export var eclipse_light: float = 4.0
