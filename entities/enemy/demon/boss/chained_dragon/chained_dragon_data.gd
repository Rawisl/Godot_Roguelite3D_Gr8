class_name ChainedDragonData
extends DemonBossData
## DemonBossData of the Chained Dragon: its anchor, the cage of stakes, the chains to its kin and its flight. What a
## move itself does stands in its DemonBossMove.

## Share of its choices that go to a move the stage has not shown yet.
@export_range(0.0, 1.0) var fresh_chance: float = 0.5

@export_group("Anchor")
## Metres it may walk from the anchor, and how much farther its head and its chains strike.
@export var chain_length: float = 8.0
@export var strike_reach: float = 6.5
## Metres to the target it drives the anchor in at.
@export var plant_gap: float = 7.6
## Game seconds the target stays out of reach before it tears the anchor out, and its pace while it hauls it along.
@export var drag_after: float = 2.5
@export var drag_speed: float = 0.7
## Metres behind it the anchor is hauled.
@export var trail_length: float = 5.5

@export_group("Cage")
## Game seconds the cage stands, and the blows one stake takes.
@export var cage_seconds: float = 4.5
@export var stake_hits: int = 2
## What pushing through the chains costs, how often, and the metres outside at which the commander is let go.
@export var cage_power: float = 0.3
@export var cage_interval: float = 0.9
@export var cage_slack: float = 3.0
## The only moves it uses on a caged commander: those that can be stepped out of in there.
@export var cage_moves: Array[StringName] = [&"chain_lunge", &"binding_breath", &"demon_chains"]

@export_group("Demon chains")
## Share of the damage a chained demon is spared, for how long, and how far from the dragon a chain holds.
@export_range(0.0, 0.9) var bond_share: float = 0.4
@export var bond_seconds: float = 12.0
@export var bond_reach: float = 13.0
@export var bond_material: Material

@export_group("Follow-ups")
## The bite on whoever the hook brought, the lash of the chains behind the rush, and the blows of the free roar in turn.
@export var hook_bite: DemonBossMove
@export var rush_lash: DemonBossMove
@export var roar_blows: Array[DemonBossMove] = []

@export_group("Air")
## Moves it may use in the air.
@export var air_moves: Array[StringName] = [&"dive", &"chain_sweep", &"binding_breath", &"chain_stakes", &"chain_hook", &"demon_chains"]
## Metres its model floats: hovering, and at the top of a leap.
@export var hover_lift: float = 1.1
@export var leap_lift: float = 3.0
## Game seconds in the air before it dives, and on foot before it rises again.
@export var air_time: float = 9.0
@export var foot_time: float = 8.0

@export_group("Pace")
## Times its walking speed in each stage: every chain that goes makes it quicker.
@export var stage_pace: Array[float] = [1.0, 1.15, 1.25]
