class_name DemonRulesData
extends Resource
## Numbers of the dark point's sacrifice rules, read from data/config/demon_rules.tres.

@export_group("Dark Seals")
## Each time the counter reaches a multiple of this, the running wave surges.
@export var seals_per_surge: int = 6
@export var surge_hp_mult: float = 1.3
@export var surge_speed_mult: float = 1.15

@export_group("Black spots")
## Game seconds the spot of a dead demon stays, and the most on the ground at once.
@export var spot_seconds: float = 14.0
@export var max_spots: int = 40

@export_group("Portals")
## Share of the next wave's groups that come out of an open portal instead of the spawn zone.
@export_range(0.0, 1.0) var portal_share: float = 0.5

@export_group("Living Altar")
## First wave one rises in, then one every living_altar_every waves; never on a boss wave.
@export var living_altar_from: int = 4
@export var living_altar_every: int = 3
## How far along a lane of the wave (0 to 1) it stands, and metres to the side of the lane.
@export_range(0.0, 1.0) var living_altar_lane_share: float = 0.55
@export var living_altar_side: float = 1.8
