class_name IceLotusSkill
extends TimedSkill
## Ice Lotus: an ice trap planted at the aim point (clamped to cast_range from the caster) that waits on the
## field until an enemy steps within trigger_radius of it. Then the lotus grows and, fuse seconds later,
## bursts: every enemy within radius of it takes damage and is frozen for freeze seconds (a stun, so a unit
## still under its stun cool-down is not frozen; its animation paused and an ice tint on it; a boss is hurt but never frozen). While it
## grows the ring on the ground widens from trigger_radius to radius. There are at most MAX_TRAPS traps on
## the field: planting one more takes the oldest one that has not been stepped on away. The skill keeps up to
## MAX_STACKS charges (SkillRunner), one used a cast and one given back each cooldown. The trap is left on
## the field: it plays on when the commander dies, dodges or enters Commander mode. Its moments for the sound
## are "plant", "bloom" (stepped on) and "shatter". A single tier skill.

## Traps on the field at once.
const MAX_TRAPS := 10
## Charges the skill keeps (SkillRunner reads this).
const MAX_STACKS := 3
## Game seconds between two looks for an enemy on the trap.
const WATCH_GAP := 0.1
const TRAP_GROUP := &"ice_lotus_trap"
## Metres the outermost petals of the lotus reach; the lotus is small, the ground rings show the areas.
const LOTUS_REACH := 1.0
## Share of LOTUS_REACH each ring of petals reaches, innermost first.
const LAYER_SHARES: Array[float] = [0.5, 0.75, 1.0]

## An enemy stepped on the trap: the lotus starts to grow.
signal primed(point: Vector3)
## The lotus burst: where, how far it reached and how many enemies it froze.
signal exploded(point: Vector3, reach: float, frozen: int)

static var _next_serial := 0

var serial := 0
var _primed_at := -1.0
var _done := false
var _planted := false
var _watch_left := 0.0


func effect_length() -> float:
	return 0.0


func _ready() -> void:
	super._ready()
	serial = _next_serial
	_next_serial += 1
	add_to_group(TRAP_GROUP)
	_trim_traps()


## True once an enemy stepped on the trap.
func is_primed() -> bool:
	return _primed_at >= 0.0


## True once the lotus has burst.
func is_done() -> bool:
	return _done


## How far the fuse has burned, 0 while the trap waits to 1 at the burst.
func progress() -> float:
	if _primed_at < 0.0:
		return 0.0
	return clampf((elapsed - _primed_at) / maxf(value(&"fuse"), 0.001), 0.0, 1.0)


## Metres the ring on the ground reaches now: the trigger radius while waiting, growing to the burst radius.
func ring_radius() -> float:
	return lerpf(value(&"trigger_radius"), value(&"radius"), progress())


## Metres layer index (0 based) of the petals reaches round the trap when it is fully open.
func layer_reach(index: int) -> float:
	return LOTUS_REACH * LAYER_SHARES[clampi(index, 0, LAYER_SHARES.size() - 1)]


func _advance(from: float, to: float) -> bool:
	if not _planted:
		_planted = true
		EventBus.skill_moment.emit(data.id, &"plant", global_position)
	if _primed_at < 0.0:
		_watch_left -= maxf(to - from, 0.0)
		if _watch_left <= 0.0:
			_watch_left = WATCH_GAP
			_look_for_enemy(to)
		return true
	if to - _primed_at < value(&"fuse"):
		return true
	_burst()
	return false


func _look_for_enemy(now: float) -> void:
	if targets_in_circle(global_position, value(&"trigger_radius")).is_empty():
		return
	_primed_at = now
	EventBus.skill_moment.emit(data.id, &"bloom", global_position)
	primed.emit(global_position)


func _burst() -> void:
	_done = true
	var reach := value(&"radius")
	var frozen := 0
	EventBus.skill_moment.emit(data.id, &"shatter", global_position)
	for enemy in targets_in_circle(global_position, reach):
		if not is_instance_valid(enemy):
			continue
		hit(enemy, value(&"damage"), flat_dir(global_position, enemy), true)
		if is_instance_valid(enemy) and enemy.has_method(&"apply_freeze") and enemy.call(&"apply_freeze", value(&"freeze")):
			frozen += 1
	exploded.emit(global_position, reach, frozen)


## More than MAX_TRAPS on the field: the oldest one that has not been stepped on goes.
func _trim_traps() -> void:
	var traps := get_tree().get_nodes_in_group(TRAP_GROUP).filter(func(node: Node) -> bool:
		return node is IceLotusSkill and not node.is_queued_for_deletion())
	while traps.size() > MAX_TRAPS:
		var oldest: IceLotusSkill = null
		for trap: IceLotusSkill in traps:
			if trap == self or trap.is_primed():
				continue
			if oldest == null or trap.serial < oldest.serial:
				oldest = trap
		if oldest == null:
			return
		traps.erase(oldest)
		oldest.queue_free()
