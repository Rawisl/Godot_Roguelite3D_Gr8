class_name BroodQueenData
extends DemonBossData
## DemonBossData of the Brood Queen with the numbers of her brood; what one move does stands in its DemonBossMove.

@export_group("Brood")
## Eggs she keeps on the field, and whelps alive at once: an egg that is due waits while there are as many.
@export var max_eggs: int = 6
@export var max_whelps: int = 8
## Dark Seals that count: each brings one more whelp with every call.
@export var max_notches: int = 5
## Game seconds an egg takes, and how much faster from the second stage on.
@export var hatch_seconds: float = 10.0
@export var late_haste: float = 2.0
## How near and how far from the target she lays, and the metres between two eggs.
@export var nest_near: float = 4.5
@export var nest_far: float = 9.0
@export var egg_gap: float = 3.0
## Radius of the ring of eggs laid at the end.
@export var clutch_radius: float = 5.5

@export_group("Feeding")
## Share of its whole HP every whelp gets back.
@export_range(0.0, 1.0) var feed_heal: float = 0.6
## How near the demon must still be when her jaws close.
@export var bite_reach: float = 6.5

@export_group("Vengeance")
## What each dead whelp adds to all her damage, and the most of it.
@export var wrath_step: float = 0.05
@export var wrath_most: float = 0.4

@export_group("Feel")
## What the camera and the clock do at a blow: by the id of its move, or by the name of a moment of it (BroodFeel).
@export var feel: Dictionary[StringName, BroodImpact] = {}

@export_group("Menace flight")
## Metres her picture flies at. Her body stays on the ground, where a sword reaches it.
@export var flight_height: float = 3.2
## Radius of the fire she drops, and of the fire a whelp behind her drops.
@export var drop_radius: float = 1.7
@export var whelp_drop_radius: float = 1.2
## Metres between two whelps in her wake.
@export var wake_gap: float = 2.2
