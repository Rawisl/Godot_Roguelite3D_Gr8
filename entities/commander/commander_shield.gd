class_name CommanderShield
extends RefCounted
## The shield layer of the commander (Spirit Shield). While it is up, every blow that reaches the commander
## is blocked whole: no damage, no knockback, no stun, nothing cut short. Each blocked blow is sent back at
## its source as a skill hit of reflect_base. After hits blows the shield breaks. Blows that go through
## Commander.take_damage as true damage are not blocked. A stun that comes with a blocked blow a moment
## later is still held off (guards_control).

signal blocked(from: Vector3)
signal broken

## Game seconds after the shield breaks in which a stun that came with the last blocked blow is still held off.
const CONTROL_GRACE := 0.1

var active := false
var hits_left := 0
var reflect_base := 0.0
var damage_mult := 1.0
var damage_type: Enums.DamageType = Enums.DamageType.MAGIC
## True when the last shield ended by taking all its blows, false when it ran out of time or was taken away.
var broke := false

var _broken_at := -INF


func start(hits: int, reflect: float, mult: float, type: Enums.DamageType) -> void:
	active = hits > 0
	hits_left = hits
	reflect_base = reflect
	damage_mult = mult
	damage_type = type
	broke = false
	_broken_at = -INF


## Ends the shield without it breaking: time ran out, or the skill was taken away.
func end() -> void:
	active = false
	hits_left = 0


## True when info was blocked whole. owner is the commander, source of the reflected hit.
func absorb(info: DamageInfo, owner: Node3D) -> bool:
	# A burn or poison tick is no blow: it goes through and uses up none of the shield.
	if not active or info == null or info.is_dot:
		return false
	hits_left -= 1
	if is_instance_valid(info.source) and info.source != owner and info.source.has_method(&"take_damage"):
		var from := info.source as Node3D
		var dir := Vector3.FORWARD
		if from != null and is_instance_valid(owner):
			dir = from.global_position - owner.global_position
			dir.y = 0.0
			dir = dir.normalized() if not dir.is_zero_approx() else Vector3.FORWARD
		info.source.call(&"take_damage", DamageInfo.skill_hit(reflect_base, damage_mult, damage_type, owner, dir,
				false, &"spirit_shield"))
	var at := owner.global_position if is_instance_valid(owner) else Vector3.ZERO
	blocked.emit(at)
	EventBus.skill_moment.emit(&"spirit_shield", &"block", at + _toward_source(info, owner))
	if hits_left <= 0:
		active = false
		broke = true
		_broken_at = TimeManager.game_time
		broken.emit()
	return true


## Metres from the commander toward where a blow came from, so the effect can light that side.
func _toward_source(info: DamageInfo, owner: Node3D) -> Vector3:
	if not is_instance_valid(owner) or not is_instance_valid(info.source) or info.source == owner:
		return Vector3.ZERO
	var from := info.source as Node3D
	if from == null:
		return Vector3.ZERO
	var dir := from.global_position - owner.global_position
	dir.y = 0.0
	return dir.normalized() * 1.2 if not dir.is_zero_approx() else Vector3.ZERO


## True while a stun or other control must be held off: the shield is up, or just broke.
func guards_control() -> bool:
	return active or TimeManager.game_time - _broken_at <= CONTROL_GRACE
