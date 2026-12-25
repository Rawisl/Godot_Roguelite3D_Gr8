class_name DemonData
extends EnemyData
## EnemyData of a dark point demon with the numbers of its own trick. Each kind reads only its group;
## the rest stay at their defaults.

## Comes out of the dark in a shell that takes damage before its HP does (DarknessData.shell_share).
@export var dark_shell: bool = false

@export_group("Channel")
## Game seconds a channelled act takes (kneeling at an altar, opening a portal, raising the dead).
@export var cast_time: float = 0.0
## Game seconds before it starts again after being cut short.
@export var cast_rest: float = 2.0

@export_group("Blow")
## The special attack between the plain swings, marked in red on the ground while it winds up:
## SELF a circle round the demon, TARGET a circle where the target stands, LINE a strip and CONE a cone from the
## demon toward it.
enum BlowShape { SELF, TARGET, LINE, CONE }
@export var blow_shape: BlowShape = BlowShape.SELF
## How near and how far a target may be for it. A range of 0: this kind has none.
@export var blow_range: float = 0.0
@export var blow_min_range: float = 0.0
## Radius of a circle or a cone, length of a strip; then the strip's width and the cone's angle.
@export var blow_size: float = 2.0
@export var blow_width: float = 1.2
@export var blow_arc_deg: float = 70.0
## Game seconds of the wind-up, and until the next one.
@export var blow_windup: float = 0.8
@export var blow_rest: float = 7.0
## Times a plain hit.
@export var blow_power: float = 1.3
## Metres it pushes the commander away, or pulls it toward the demon.
@export var blow_push: float = 0.0
@export var blow_pull: float = 0.0

@export_group("Pool")
## Ground the blow leaves behind: how long (0 for none), how wide, how often it hurts and by what share of a
## plain hit, and whether it slows the commander. A cone leaves its own shape, whatever the radius here.
@export var pool_seconds: float = 0.0
@export var pool_radius: float = 1.8
@export var pool_interval: float = 0.5
@export var pool_power: float = 0.25
@export var pool_slows: bool = false

@export_group("Aura")
## Metres round the unit its aura reaches: the furnace's breath, the bearer's ward.
@export var aura_radius: float = 0.0
## Damage of one beat of the breath, before the wave's factor, and the game seconds between beats.
@export var aura_damage: int = 0
@export var aura_interval: float = 1.0

@export_group("Life Trader")
## How far the unit that takes its life may stand, and the share of its max HP that goes over.
@export var trade_radius: float = 8.0
@export var trade_share: float = 1.0
## Share of what its blow deals that heals the worst hurt demon within trade_radius.
@export var drain_share: float = 2.0

@export_group("Meteor Caller")
@export var meteor_radius: float = 2.2
## Game seconds from the red circle to the impact.
@export var meteor_delay: float = 1.5
## Every barrage_every-th cast calls this many meteors instead of one: the first on the target, the rest that
## many metres round it, one after the other.
@export var barrage_every: int = 3
@export var barrage_count: int = 3
@export var barrage_spread: float = 3.2
@export var barrage_gap: float = 0.35

@export_group("Portal Warden")
## How far along its lane (0 to 1) it opens the portal.
@export_range(0.0, 1.0) var portal_lane_share: float = 0.5

@export_group("Corpse Pile")
## Black spots that make one raised demon, how far off it notices one, and how near it takes it.
@export var spots_needed: int = 4
@export var spot_sense: float = 9.0
@export var spot_reach: float = 1.2

@export_group("Mana Leech")
## Game seconds a hit adds to the cooldown of every active skill, up to a full cooldown.
@export var cooldown_added: float = 1.5

@export_group("Blade Breaker")
## Durability the equipped weapon loses for each sword hit on it.
@export var weapon_wear: int = 1
## And for its own blow that draws blood.
@export var blow_wear: int = 3

@export_group("Pillar Stalker")
@export var climb_time: float = 1.0
## Every volley_every-th shot from a pillar is this many thorns, one after the other, each a share of a hit.
@export var volley_every: int = 3
@export var volley_count: int = 3
@export var volley_gap: float = 0.18
@export var volley_power: float = 0.5
## Metres outside every tower's range the pillar should stand; nearer ones are a second choice.
@export var tower_clearance: float = 8.5
## Game seconds it lies stunned after being cut down, and before it climbs again.
@export var fall_stun: float = 2.0
@export var climb_rest: float = 3.0

@export_group("Living Altar")
## Metres from its middle a demon is taken at, and the game seconds between two of them.
@export var altar_touch: float = 1.4
@export var altar_gap: float = 1.5
## The commander's bargain: how near it must stand, the share of its current HP it pays, and the
## damage bonus it gets for how long.
@export var offer_reach: float = 2.8
@export var offer_hp_share: float = 0.25
@export var offer_damage_bonus: float = 0.3
@export var offer_seconds: float = 20.0
