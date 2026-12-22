class_name IceGiantData
extends EnemyData

## The two-headed ice giant (levels/cave/enemies/ice_giant.gd): its post, its slam, its breath and
## what losing a head does. Damage is a multiple of its attack damage.

## The commander this close draws it off its post.
@export var leave_post: float = 10.0
## How far from the source it stands.
@export var post_distance: float = 3.2
@export var slam_range: float = 3.6
@export var slam_radius: float = 4.2
@export var slam_warning: float = 1.1
@export var slam_damage: float = 1.8
@export var slam_knockback: float = 6.0
@export var slam_cooldown: float = 6.0
## Quiet time after either skill, with only its swings, so one is over before the next is called.
@export var skill_gap: float = 3.0
@export var breath_reach: float = 9.0
## Nearer than this it does not breathe: that is the slam's ground.
@export var breath_min: float = 4.0
## A short first wait, so it breathes while the commander is still far off.
@export var first_skill: float = 0.4
@export var breath_width: float = 2.8
@export var breath_warning: float = 1.0
## Times the breath bites, breath_step apart.
@export var breath_bites: int = 3
@export var breath_step: float = 0.35
@export var breath_damage: float = 0.4
@export var breath_slow: float = 0.45
@export var breath_slow_seconds: float = 1.5
@export var breath_cooldown: float = 7.0
@export var shatter_seconds: float = 1.0
## Share of its health at which a head shatters.
@export var shatter_at_hp: float = 0.5
@export var enrage_speed: float = 1.4
@export var enrage_interval: float = 0.7
