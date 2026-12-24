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

@export_group("Weight of its blows")
## What each weight does, from none to its last fall: the shake sent to the camera, and the real seconds the game holds still.
@export var weight_shakes: Array[float] = [0.0, 0.25, 0.4, 0.55, 0.72, 0.8]
@export var weight_stops: Array[float] = [0.0, 0.0, 0.04, 0.07, 0.11, 0.15]
## The weight of a blow or beat that meets only the ground, and of one that hits somebody: 1 light, 2 middling, 3 heavy,
## 4 great, 5 its last. One that hits is never lighter than on the ground.
@export var ground_weights: Dictionary[StringName, int] = {
	&"chain_lunge": 1, &"chain_sweep": 2, &"binding_breath": 1, &"chain_stakes": 2, &"hook_bite": 2, &"demon_chains": 1,
	&"rush": 1, &"rush_halt": 1, &"rush_lash": 2, &"dive_leap": 1, &"dive": 3, &"flap": 1,
	&"roar_slam": 2, &"roar_bite": 1, &"roar_sweep": 1,
	&"anchor_planted": 1, &"anchor_gives": 1, &"strap_gives": 1, &"break_leg_chain": 4, &"break_wing_chain": 4,
	&"death_irons": 3, &"death_knees": 1, &"death_body": 5, &"death_head": 1, &"death_ball": 2,
}
@export var hit_weights: Dictionary[StringName, int] = {
	&"chain_lunge": 3, &"chain_sweep": 3, &"binding_breath": 2, &"chain_stakes": 3, &"chain_hook": 2, &"hook_bite": 3,
	&"rush": 3, &"rush_lash": 3, &"dive": 4, &"roar_slam": 3, &"roar_bite": 2, &"roar_sweep": 2, &"stake_broken": 2,
}
## A blow on the ground alone holds the game from this weight on, with the commander no farther than so many metres.
@export var ground_stop_from: int = 3
@export var ground_stop_reach: float = 16.0
## Share of the shake kept with "Reduce flashing", which also turns the stops off.
@export_range(0.0, 1.0) var calm_shake: float = 0.5


## The weight of a blow or beat, 0 for one that is not felt.
func weight_of(cue: StringName, hit: bool) -> int:
	var on_ground: int = ground_weights.get(cue, 0)
	return maxi(on_ground, hit_weights.get(cue, 0)) if hit else on_ground
