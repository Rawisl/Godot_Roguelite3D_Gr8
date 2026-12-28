extends Resource
## Every number of how the first-person shot feels (siege_sight.gd, siege_bolt.gd): siege_sight.tres
## holds them, so they are tuned without touching code.

@export_group("Winch")
## Game seconds of holding the attack key for a full draw.
@export var draw_seconds := 0.9
## A draw let go short of this share looses nothing: a stray click does not spend a stone.
@export_range(0.0, 1.0) var least_draw := 0.2
## Metres a second of a stone at no draw and at a full one.
@export var speed_least := 14.0
@export var speed_most := 34.0
@export var gravity := 14.0

@export_group("View")
## The eye, over the thrower and behind it along the way it looks.
@export var eye_height := 4.6
@export var eye_back := 1.2
## Degrees up and down it can look.
@export var pitch_least := -10.0
@export var pitch_most := 65.0
@export var pitch_start := 22.0
@export var fov_rest := 68.0
@export var fov_drawn := 55.0
## Seconds of the glide onto the arm.
@export var glide_seconds := 0.35

@export_group("Stone")
## Where it leaves: metres ahead of the eye, under it and to its right. Off the eye's line, so the way
## it will go is seen as a curve and not as an upright stroke.
@export var muzzle_ahead := 2.2
@export var muzzle_under := 1.3
@export var muzzle_side := 1.7
## Degrees the eye looks under the way the stone leaves, so where it passes the target, dropped by
## its own weight, is near the middle of the screen.
@export var view_under := 8.0
## How much wider than the dragon's own parts a hit may be: the only help in aiming.
@export var hit_scale := 1.35
## Seconds the view stays on after its target is gone, to watch it fall.
@export var linger_seconds := 1.2

@export_group("Dragon in the sky")
## For a player who can look up it flies a ring over the field (on a phone it hangs low, for the lock).
@export var ring_radius := 9.0
@export var ring_height := 10.0
@export var ring_speed := 5.5
## Seconds on the ring between two of its moves, and how much less for each stone it has taken.
@export var ring_rest := 6.0
@export var ring_rest_less := 0.5
