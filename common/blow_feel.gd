class_name BlowFeel
extends Resource
## How one heavy blow of a boss is felt: the game holds still for an instant, the camera is shoved the way the blow went
## and springs back, and a shake follows, with weaker ones after it for a rhythm. One event for each blow, whoever it
## hits. land() plays all of it but the later beats, which the boss sets on its own clock.

## Metres from the commander up to which a blow is felt in full, and from where on only FAR_SHARE of it is.
const NEAR := 9.0
const FAR := 24.0
const FAR_SHARE := 0.35
const SKILLS: SkillFeelConfig = preload("res://data/config/skill_feel.tres")

## Real seconds the game holds still when the commander is hurt by it, and when it only meets the ground.
@export_range(0.0, 0.15) var stop_hit: float = 0.0
@export_range(0.0, 0.15) var stop_ground: float = 0.0
## Game seconds after the blow the game holds still: its fire and the claw are to be seen by then.
@export var stop_after: float = 0.045
## Trauma of the shake, 0 to 1. A heavy one swings wider and slower and waits out the stop.
@export_range(0.0, 1.0) var shake: float = 0.0
@export var heavy: bool = false
## Metres the camera is shoved along the way of the blow, and up (below 0 down).
@export var push: float = 0.0
@export var lift: float = 0.0
## Weaker shakes that follow: x game seconds after the blow, y trauma.
@export var beats: PackedVector2Array = PackedVector2Array()


## The shove and the shake at a point. way is where the blow went, share how much of it is left.
func strike(at: Vector3, way: Vector3, listener: Node3D, share: float = 1.0) -> void:
	var felt := share * share_at(at, listener) * calm()
	if push != 0.0 or lift != 0.0:
		EventBus.camera_kick_requested.emit((way.normalized() * push + Vector3.UP * lift) * felt)
	shake_by(shake * felt)


func shake_by(trauma: float) -> void:
	if trauma > 0.0:
		EventBus.screen_shake_requested.emit(trauma, &"boss_impact" if heavy else &"boss")


## Holds the game still. Left out with "Reduce flashing", as the hit stops of skills are.
func hold(hurt: bool) -> void:
	if not _is_reduced():
		TimeManager.hit_stop(stop_hit if hurt else stop_ground)


## How much of a blow at a point is felt where the commander stands.
static func share_at(at: Vector3, listener: Node3D) -> float:
	if not is_instance_valid(listener) or not listener.is_inside_tree():
		return 1.0
	var gap := Vector2(at.x - listener.global_position.x, at.z - listener.global_position.z).length()
	return lerpf(1.0, FAR_SHARE, smoothstep(NEAR, FAR, gap))


static func _is_reduced() -> bool:
	return GameState.get_setting(&"reduce_flash", false) == true


static func calm() -> float:
	return SKILLS.reduced_shake_scale if _is_reduced() else 1.0
