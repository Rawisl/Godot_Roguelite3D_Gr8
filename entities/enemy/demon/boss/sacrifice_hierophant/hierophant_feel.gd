class_name HierophantFeel
extends RefCounted
## Plays the hit stops and the camera shakes of one boss from its table of BossImpact. Blows that fall together are felt as
## one: the strongest counts, they never add up. The farther a blow is from the commander the less it shakes. "Reduce
## flashing" leaves out the hit stops and halves the shakes; the camera follows the "Screen shake" setting by itself.

## The camera rig gives this source its heavy shake (CameraRig.add_impact_shake).
const HEAVY := &"skill_impact"
const PLAIN := &"boss"
## Game seconds within which two shakes are one.
const TOGETHER := 0.14
const REDUCED := 0.5
## Metres to the commander a blow is felt in full, and beyond which only the least share of it is left.
const NEAR := 9.0
const FAR := 26.0
const LEAST := 0.35

var _boss: DemonBoss
var _table: Dictionary[StringName, BossImpact]
var _last_at := -1.0
var _last_shake := 0.0


func _init(boss: DemonBoss, table: Dictionary[StringName, BossImpact]) -> void:
	_boss = boss
	_table = table


## A blow falls at a point. hit: the commander was hurt by it. share weakens or strengthens the shake.
func play(id: StringName, at: Vector3, hit: bool, share: float = 1.0) -> void:
	var impact: BossImpact = _table.get(id)
	if impact == null or not _boss.is_inside_tree():
		return
	var stop := impact.stop_hit if hit else impact.stop_miss
	var shake := (impact.shake_hit if hit else impact.shake_miss) * share * _nearness(at)
	# On game time: it waits with the blow when the game is slowed or paused. With no delay too, to be out of the physics step
	# the blow falls in: a hit stop that begins there is over after a frame or two (TimeManager reckons that frame's length
	# by the held speed).
	_boss.get_tree().create_timer(impact.delay, false).timeout.connect(_land.bind(stop, shake, impact.heavy))


func _land(stop: float, shake: float, heavy: bool) -> void:
	var calm: bool = GameState.get_setting(&"reduce_flash", false) == true
	if calm:
		shake *= REDUCED
	else:
		TimeManager.hit_stop(stop)
	var now := TimeManager.game_time
	var before := _last_shake if _last_at >= 0.0 and now >= _last_at and now - _last_at < TOGETHER else 0.0
	if shake <= before:
		return
	_last_at = now
	_last_shake = shake
	# The camera adds what it is sent to what it still has: only what is more than the last one goes there.
	EventBus.screen_shake_requested.emit(shake - before, HEAVY if heavy else PLAIN)


func _nearness(at: Vector3) -> float:
	var who := _boss.get_tree().get_first_node_in_group(&"commander") as Node3D
	if who == null:
		return 1.0
	var gap := Vector2(at.x - who.global_position.x, at.z - who.global_position.z).length()
	return lerpf(1.0, LEAST, clampf((gap - NEAR) / (FAR - NEAR), 0.0, 1.0))
