class_name HeavyBlow
extends RefCounted
## What a heavy blow of a boss does to the game itself: it strikes the camera and holds everything still for an instant.
## Called once for a blow, however many it catches, and only for heavy ones, so that light cuts keep a chain quick and
## its end lands. "Reduce flashing" takes the hold away and half of the shake.

## The camera rig gives this source its heavy shake, which holds through a hit stop (CameraRig.IMPACT_SOURCES).
const SOURCE := &"boss_impact"
## Game seconds after the blow that it is felt: its blade is out by then, so what is held still is the hit itself.
const LAG := 0.05
## Metres from the commander within which a blow is felt in full, and beyond which not at all.
const NEAR := 14.0
const FAR := 26.0
## Share of the hold left of a blow that comes down on the ground and catches nobody.
const MISSED := 0.5
const REDUCED_SHAKE := 0.5
## Trauma such a shake loses in a real second (CameraRig.impact_decay).
const SETTLES := 1.2

## The last shake, and the real second it was sent at.
static var _sent := 0.0
static var _sent_at := 0.0


## A blow of a move: caught tells whether the commander was hurt by it.
static func of_move(m: DemonBossMove, from: Node3D, caught: bool) -> void:
	if m.hit_stop <= 0.0:
		return
	strike(from, m.shake, m.hit_stop if caught else (m.hit_stop * MISSED if m.slams else 0.0))


## shake as in EventBus.screen_shake_requested, hold in real seconds (TimeManager.hit_stop).
static func strike(from: Node3D, shake: float, hold: float = 0.0) -> void:
	var tree := from.get_tree()
	var felt := _felt(tree, from.global_position)
	if felt <= 0.0:
		return
	tree.create_timer(LAG, false).timeout.connect(_press.bind(shake * felt, hold if felt >= 1.0 else 0.0))


static func _press(shake: float, hold: float) -> void:
	var is_calm: bool = GameState.get_setting(&"reduce_flash", false) == true
	_shake(shake * (REDUCED_SHAKE if is_calm else 1.0))
	if not is_calm:
		TimeManager.hit_stop(hold)


## The camera adds up what it is sent, so it gets only what this shake has over what is left of the last: the strongest
## counts, never the sum.
static func _shake(wanted: float) -> void:
	var since := TimeManager.real_time - _sent_at
	var left := maxf(0.0, _sent - since * SETTLES) if since >= 0.0 else 0.0
	if wanted <= left:
		return
	_sent = wanted
	_sent_at = TimeManager.real_time
	EventBus.screen_shake_requested.emit(wanted - left, SOURCE)


## 1 near the commander, 0 far from it.
static func _felt(tree: SceneTree, at: Vector3) -> float:
	var hero := tree.get_first_node_in_group(&"commander") as Node3D
	if hero == null:
		return 0.0
	return 1.0 - smoothstep(NEAR, FAR, Vector2(hero.global_position.x - at.x, hero.global_position.z - at.z).length())


static func hero_hp(tree: SceneTree) -> int:
	var hero := tree.get_first_node_in_group(&"commander")
	var health := hero.get(&"health") as HealthComponent if hero != null else null
	return health.hp if health != null else 0
