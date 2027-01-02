class_name CoopHeroProxy
extends CharacterBody3D
## Stands for one player on the server: what units see, chase and swing at. It follows what the
## player's client reports. It never decides a hit: a swing or a blow is passed on for the client to judge.

signal swing_landed(unit: Enemy, reach: float, arc_deg: float)
signal struck(info: DamageInfo)
signal controlled(what: CoopProtocol.Grip, seconds: float, toward: Vector3, speed: float, stop: float)
signal fell

const HURT_LAYER := HitboxQuery.COMMANDER_HURT_LAYER
const BODY_LAYER := 2
const CARRY_MAX := 0.1
## Metres a second a commander may cover, dashes and skills included, and how much of it can be saved up.
## A report that goes further is followed at that pace, so nobody jumps across the field.
const PACE_MAX := 16.0
const STRIDE_MAX := 24.0
const HP_MAX := 5000
const CARD_LEVEL_MAX := 20
## The most a card can have gathered. A copy draws one piece for each, so a made-up number must not reach it.
const CARD_STATE_MAX := 20
## Reports in which its player does not show as held before the grip is lost: the first word takes a trip there and back.
const GRIP_PATIENCE := 20
const GRIP_SLIPS := 3

var slot := 0
var player_name := ""
var health := HealthComponent.new()
var clip := 0
var phase := 0.0
var yaw := 0.0
var flags := CoopProtocol.HERO_AWAY
var aim := Vector3.ZERO
var lift := Vector3.ZERO
var weapon := 0
## Seconds since the last report.
var silent := 0.0
## TimeManager.real_time before which its player need not hear again of what weighs on it.
var _weighed_until := 0.0
## Its player has voted for the next wave.
var is_ready := false
## The passive cards its player holds, rows of [card, level, state] as last told (CoopCards).
var cards: Array = []
## The server's time when this player last held the demon sword.
var demon_held_at := -INF
## The dead of this player's blows cannot be used again; read by Enemy as it dies.
var cleanses_dead := false
## Reports that went further than a commander can.
var strayed := 0
var _stride := STRIDE_MAX
var _was_seen := false
var is_dead: bool:
	get: return flags & CoopProtocol.HERO_DEAD != 0
var is_dodging: bool:
	get: return flags & CoopProtocol.HERO_DODGING != 0
var is_stunned := false
var is_attacking: bool:
	get: return flags & CoopProtocol.HERO_SWINGING != 0
var _attack_strike_dir: Vector3:
	get: return Vector3(sin(yaw), 0.0, cos(yaw))
## HP the blows since the last report would have cost.
var _bled := 0
var _is_held := false
var _holder: Node
## Its player has been seen held, and the reports since in which it was not.
var _knows_grip := false
var _slips := 0


func _init() -> void:
	collision_layer = BODY_LAYER
	collision_mask = 0
	health.name = "Health"
	add_child(health)
	add_child(_capsule())
	var hurt := Area3D.new()
	hurt.name = "HurtBox"
	hurt.collision_layer = HURT_LAYER
	hurt.collision_mask = 0
	hurt.monitoring = false
	hurt.add_child(_capsule())
	add_child(hurt)


func _ready() -> void:
	add_to_group(&"commander")


static func _capsule() -> CollisionShape3D:
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.4
	capsule.height = 1.8
	var shape := CollisionShape3D.new()
	shape.shape = capsule
	shape.position.y = 0.9
	return shape


func report(pose: Dictionary) -> void:
	_stride = minf(STRIDE_MAX, _stride + PACE_MAX * silent)
	silent = 0.0
	# Coming out of the quarter is no walk.
	var walks: bool = _was_seen and (flags | int(pose["flags"])) & CoopProtocol.HERO_AWAY == 0
	_was_seen = true
	if _is_held:
		_check_grip(int(pose["flags"]))
	if _is_held:
		# Whoever holds it moves it.
		pass
	elif walks:
		var gap := global_position.distance_to(pose["pos"])
		strayed += int(gap > _stride)
		global_position = global_position.move_toward(pose["pos"], _stride)
		_stride = maxf(0.0, _stride - gap)
	else:
		global_position = pose["pos"]
		_stride = STRIDE_MAX
	velocity = Vector3.ZERO if _is_held else pose["velocity"]
	yaw = pose["yaw"]
	clip = pose["clip"]
	phase = pose["phase"]
	aim = pose["aim"]
	lift = pose["lift"]
	weapon = pose["weapon"]
	var was_up := not is_dead
	flags = pose["flags"]
	if was_up and is_dead:
		fell.emit()
	health.max_hp = clampi(pose["max_hp"], 1, HP_MAX)
	health.hp = clampi(pose["hp"], 0, health.max_hp)
	_bled = 0


## The place is carried on by the time since the report: reports and snapshots do not beat together,
## and without it the other player sees this one speed up and slow down.
func pose() -> Dictionary:
	return {"slot": slot, "pos": global_position + velocity * minf(silent, CARRY_MAX), "velocity": velocity, "yaw": yaw, "clip": clip, "phase": phase,
		"hp": health.hp, "max_hp": health.max_hp, "flags": flags & ~CoopProtocol.HERO_HELD | (CoopProtocol.HERO_AWAY if is_away() else 0) | (CoopProtocol.HERO_HELD if _is_held else 0),
		"aim": aim, "lift": lift, "weapon": weapon}


func hold_cards(rows: Array) -> void:
	cards = rows.map(func(row: Array) -> Array:
		var state: Array = row[2].map(func(value: int) -> int: return clampi(value, 0, CARD_STATE_MAX))
		return [row[0], clampi(row[1], 1, CARD_LEVEL_MAX), state])


## A sword is held when the pose says it is in hand, whatever the list says.
func holds_card(card: StringName) -> bool:
	if CoopCards.SWORDS.has(card):
		return weapon >= 0 and weapon < CoopProtocol.WEAPONS.size() and CoopCards.sword_of(CoopProtocol.WEAPONS[weapon]) == card
	return cards.any(func(row: Array) -> bool: return row[0] == card)


## The list the others get: the row of a sword only while its player holds that sword.
func shown_cards() -> Array:
	return cards.filter(func(row: Array) -> bool: return not CoopCards.SWORDS.has(row[0]) or holds_card(row[0]))


## The way the model faces, as CoopAlly.
func model_facing() -> Vector3:
	return Vector3(sin(yaw), 0.0, cos(yaw))


func is_away() -> bool:
	return flags & CoopProtocol.HERO_AWAY != 0 or silent > CoopServer.SILENT_AFTER


#region What units ask a commander
func judge_swing(unit: Enemy, reach: float, arc_deg: float) -> void:
	swing_landed.emit(unit, reach, arc_deg)


## Shots are flown again on the client (Projectile.spares_commander), so none of them ends here.
func take_damage(damage: Variant) -> void:
	var info: DamageInfo = damage if damage is DamageInfo else DamageInfo.new(int(damage))
	if is_dead or is_untouchable():
		return
	if not is_dodging or info.is_true:
		_bled += maxi(1, info.amount)
	struck.emit(info)


## What units take for its HP right after a blow (Heroes.hp_of): the real one only comes with the player's next report, and
## that player's machine still refuses what follows a blow that missed there (CoopGuestRun.take_control).
func hp_left() -> int:
	return health.hp - _bled


## The client applies its own rules (a dodge, a rest after the last stun); units only hear that it was tried.
func apply_stun(duration := -1.0) -> bool:
	return _control(CoopProtocol.Grip.STUN, duration)


func apply_slow_status() -> bool:
	return _control(CoopProtocol.Grip.SLOW, 0.0)


## Asked anew at every tick by whatever weighs on it: told again halfway through.
func weigh_down(slow: float, attack_slow: float, seconds: float) -> void:
	if TimeManager.real_time < _weighed_until:
		return
	_weighed_until = TimeManager.real_time + seconds * 0.5
	_control(CoopProtocol.Grip.WEIGH, seconds, Vector3.ZERO, slow, attack_slow)


func silence(seconds: float) -> void:
	_control(CoopProtocol.Grip.SILENCE, seconds)


func lock_skills(seconds: float) -> void:
	_control(CoopProtocol.Grip.LOCK, seconds)


func blind(seconds: float) -> void:
	_control(CoopProtocol.Grip.BLIND, seconds)


func delay_cooldowns(seconds: float) -> void:
	_control(CoopProtocol.Grip.DELAY, seconds)


func give_back(amount: int) -> void:
	_control(CoopProtocol.Grip.HEAL, amount)


func apply_pull(toward: Vector3, speed: float, duration: float) -> void:
	_control(CoopProtocol.Grip.PULL, duration, toward, speed)


func apply_strong_pull(toward: Vector3, speed: float, duration: float, stop_distance := 0.0) -> void:
	_control(CoopProtocol.Grip.STRONG_PULL, duration, toward, speed, stop_distance)


## As Commander.grab. Its player's machine lets itself be held, unless it has got away by then (_check_grip).
func grab(by: Node) -> bool:
	if _is_held or is_dodging or not _control(CoopProtocol.Grip.GRAB, 0.0):
		return false
	_is_held = true
	_holder = by
	_knows_grip = false
	_slips = 0
	velocity = Vector3.ZERO
	return true


func is_grabbed() -> bool:
	return _is_held


func release_grab(fling := Vector3.ZERO) -> void:
	if not _is_held:
		return
	_is_held = false
	_holder = null
	_stride = STRIDE_MAX
	controlled.emit(CoopProtocol.Grip.RELEASE, 0.0, fling, 0.0, 0.0)


## Its player tears at what holds it.
func struggle() -> void:
	if _is_held and is_instance_valid(_holder) and _holder.has_method(&"struggle"):
		_holder.call(&"struggle")


func _check_grip(told: int) -> void:
	if told & CoopProtocol.HERO_HELD != 0:
		_knows_grip = true
		_slips = 0
	else:
		_slips += 1
	if not is_instance_valid(_holder) or _slips > (GRIP_SLIPS if _knows_grip else GRIP_PATIENCE):
		release_grab()


## It can fight but not walk or dodge, for so long; 0 ends it.
func pin_down(seconds: float) -> void:
	_control(CoopProtocol.Grip.PIN, seconds)


func _control(what: CoopProtocol.Grip, seconds: float, toward := Vector3.ZERO, speed := 0.0, stop := 0.0) -> bool:
	if is_dead or is_untouchable():
		return false
	controlled.emit(what, seconds, toward, speed, stop)
	return true


## Units leave alone a commander that is in the quarter.
func is_in_town() -> bool:
	return is_away()


func is_in_hazard_room() -> bool:
	return false


func is_untouchable() -> bool:
	return is_away() or flags & CoopProtocol.HERO_UNTOUCHABLE != 0


func is_aura_source() -> bool:
	return not is_dead and not is_away()
#endregion
