class_name DemonLordData
extends DemonBossData
## DemonBossData of the Demon Lord, with the numbers of its rite and of its true body that no plain move has.

@export_group("Rite")
## Metres from the commander it opens the rite at, and how far the commander may go before it moves the rite.
@export var rite_gap: float = 9.0
@export var rite_leash: float = 18.0
## Metres from the middle of the barrier the rite keeps, and how fast the lord slides there.
@export var rite_room: float = 15.0
@export var rite_speed: float = 14.0
## Most shades the Dark Seals call again after each round of the four.
@export var notch_cap: int = 5
## Kinds that come out of the gate, how far along the lane it opens (0 to 1) and the most of them alive at once.
@export var gate_units: Array[StringName] = []
@export_range(0.0, 1.0) var gate_lane_share: float = 0.2
@export var gate_most: int = 6
## Metres round the commander the lord and its doubles stand, and the blow of a double.
@export var double_ring: float = 6.5
@export var double_blow: DemonBossMove
## What comes down inside the cage, how far past it the commander must be for it to let go, and the game seconds
## between two blows for being outside.
@export var cage_bolt: DemonBossMove
@export var cage_slack: float = 4.0
@export var cage_interval: float = 0.8
@export var chain_hits: int = 3
## Metres from the commander the eggs come down, and the most of them on the field.
@export var egg_ring: float = 3.4
@export var egg_most: int = 8
## Share of its core one soul gives back, how far off it draws them from, and how near the commander must walk to put
## a spot out while it does.
@export_range(0.0, 1.0) var soul_heal: float = 0.012
@export var soul_reach: float = 45.0
@export var soul_sweep: float = 1.6
## Game seconds a soul flies.
@export var soul_flight: float = 0.9

@export_group("Armour")
## Metres the commander keeps from the lord when the chain has pulled it in.
@export var pull_room: float = 2.6

@export_group("True body")
## The shortest dash worth making, metres.
@export var least_glide: float = 5.0
## Metres the model leaps up, and how fast its shadow follows the commander.
@export var leap_lift: float = 4.0
@export var leap_speed: float = 7.5
## Share of the wind-up a move keeps in the lord's chain, and the game seconds between two of them.
@export var combo_haste: float = 0.75
@export var combo_gap: float = 0.4
## The black apocalypse: metres of safe ground between two circles, game seconds from one ring of them to the next,
## and the landing after each wave.
@export var ruin_lane: float = 2.4
@export var ruin_stagger: float = 0.2
@export var ruin_landing: DemonBossMove
