class_name DragonData
extends DemonBossData
## DemonBossData of a dragon that breathes (DragonBoss): how its head follows the commander, and how it breathes from above.
## The length, the width and the power of a breath are in its move.

@export_group("Following breath")
## Metres ahead of its middle its neck begins, and from there to its mouth: the breath runs out from the mouth.
@export var neck_base: float = 2.1
@export var neck_reach: float = 4.2
## Degrees to either side of the way its body faces the head can go.
@export_range(0.0, 170.0) var aim_most: float = 60.0
## Degrees a second its head turns at most, and by how much that grows or falls in a second: it has to slow down before it
## can turn back.
@export var aim_speed: float = 42.0
@export var aim_gain: float = 60.0

@export_group("Breath from above")
## Game seconds it takes to get off the ground, and metres it hangs at.
@export var rise_time: float = 0.7
@export var sky_lift: float = 5.0
## The landing: metres round it, game seconds it is marked for, and times the plain hit.
@export var landing_size: float = 5.0
@export var landing_windup: float = 0.8
@export var landing_power: float = 1.2

@export_group("Feel")
## Hit stops and camera shakes of its blows. The cues every dragon has: breath_start, breath (a rumble), breath_hit, take_off,
## landing.
@export var feel: BossFeel
