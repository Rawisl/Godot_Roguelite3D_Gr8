class_name SpiritTalismanSkill
extends TimedSkill
## Spirit Talisman: the caster carries TALISMAN_COUNT paper talismans fanned out behind it for duration
## seconds. Every plain sword swing that hits (EventBus.commander_sword_hit) sends one of them after the
## nearest enemy that swing hit, LAUNCH_DELAY seconds after the swing; one talisman a swing, however many
## enemies it hit. A talisman flies at FLY_SPEED to where its enemy stands; if the enemy dies or is gone on
## the way it goes on to the last place it was seen. On arrival it blasts: every enemy within radius of that
## spot takes damage. The time running out stops new talismans, but the ones already sent still land, and
## the ones left in the fan do nothing. The cooldown starts when the last talisman has landed or the time is
## up. The skill is carried on the commander: it goes when the commander dies or enters Commander mode.
## It never moves or holds an enemy. Its moments for the sound are "launch", "hit" and, for the last
## blast, "final". A single tier skill.

const TALISMAN_COUNT := 8
## Game seconds from the swing that hit to the talisman leaving the fan.
const LAUNCH_DELAY := 0.15
const FLY_SPEED := 18.0
## Metres above the ground a talisman aims at on its enemy.
const TARGET_HEIGHT := 0.9
## The fan behind the commander: radius round it, height of its centre above the ground, and the angle it
## spreads over, facing away from where the commander looks.
const FAN_RADIUS := 0.85
const FAN_HEIGHT := 1.35
const FAN_ARC_DEG := 150.0
## Metres a swing may be from the caster for the aim preview (the commander's sword reach, with some slack).
const AIM_REACH := 3.0

## A talisman blasted: which one (0 to TALISMAN_COUNT - 1, the order they left in), where, and whether it
## was the last one of this cast (nothing else is on its way and no more can be sent).
signal blast(index: int, point: Vector3, is_last: bool)

## Talismans sent by a swing and not yet away: {at (elapsed seconds), target, spot}.
var _pending: Array[Dictionary] = []
## Talismans in the air: {index, pos, dir, target, spot, clock}.
var _flying: Array[Dictionary] = []
var _launched := 0


## Where fan slot index hangs when the commander is at origin looking along facing.
static func fan_slot(origin: Vector3, facing: Vector3, index: int) -> Vector3:
	var back := Vector3(-facing.x, 0.0, -facing.z)
	back = back.normalized() if not back.is_zero_approx() else Vector3.BACK
	var share := float(index) / float(TALISMAN_COUNT - 1) - 0.5
	var turned := back.rotated(Vector3.UP, deg_to_rad(FAN_ARC_DEG) * share)
	return origin + turned * FAN_RADIUS + Vector3.UP * FAN_HEIGHT


func effect_length() -> float:
	return value(&"duration")


func cooldown_from_end() -> bool:
	return true


func ends_with_commander() -> bool:
	return true


func _ready() -> void:
	super._ready()
	EventBus.commander_sword_hit.connect(_on_sword_hit)


## How many talismans still hang in the fan: the ones a swing has called but that have not left yet
## still show there.
func fan_count() -> int:
	return TALISMAN_COUNT - _launched


## How many have left the fan.
func launched_count() -> int:
	return _launched


## The talismans in the air: {index, pos, dir}. The effect draws them from this.
func flight_states() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for flight in _flying:
		out.append({"index": flight.index, "pos": flight.pos, "dir": flight.dir})
	return out


## True while the cast still takes new swings.
func is_sending() -> bool:
	return elapsed < effect_length() and _launched + _pending.size() < TALISMAN_COUNT


func _on_sword_hit(_combo_step: int, _direction: Vector3, targets: Array) -> void:
	if not is_sending() or targets.is_empty():
		return
	var target: Variant = targets[0]
	if not is_instance_valid(target):
		return
	_pending.append({"at": elapsed + LAUNCH_DELAY, "target": target, "spot": (target as Node3D).global_position})


func _advance(_from: float, to: float) -> bool:
	global_position = caster.global_position
	_launch_due(to)
	for flight in _flying:
		_fly(flight, to)
	_flying = _flying.filter(func(flight: Dictionary) -> bool: return not flight.done)
	return not _pending.is_empty() or not _flying.is_empty() or is_sending()


## Sends the talismans whose time has come, each from the slot of its turn.
func _launch_due(to: float) -> void:
	while not _pending.is_empty() and to >= float(_pending[0].at):
		var sent: Dictionary = _pending.pop_front()
		var start := fan_slot(caster.global_position, _facing(), _launched)
		EventBus.skill_moment.emit(data.id, &"launch", start)
		_flying.append({"index": _launched, "pos": start, "dir": Vector3.FORWARD, "target": sent.target, "spot": sent.spot,
				"clock": float(sent.at), "done": false})
		_launched += 1


## Moves a talisman on to game time to; it blasts when it gets there.
func _fly(flight: Dictionary, to: float) -> void:
	_follow(flight)
	var goal: Vector3 = (flight.spot as Vector3) + Vector3.UP * TARGET_HEIGHT
	var offset := goal - (flight.pos as Vector3)
	var step := FLY_SPEED * maxf(to - float(flight.clock), 0.0)
	flight.clock = to
	if not offset.is_zero_approx():
		flight.dir = offset.normalized()
	if offset.length() > step:
		flight.pos = (flight.pos as Vector3) + (flight.dir as Vector3) * step
		return
	flight.pos = goal
	flight.done = true
	_blast(flight)


## A target still standing keeps the talisman's goal on it; one that is gone leaves the last spot.
func _follow(flight: Dictionary) -> void:
	var target: Variant = flight.target
	if target == null or not is_instance_valid(target):
		return
	var node := target as Node3D
	if node.is_queued_for_deletion() or node.get("is_dead") == true:
		return
	flight.spot = node.global_position


func _blast(flight: Dictionary) -> void:
	var point: Vector3 = flight.spot
	var dir: Vector3 = flight.dir
	var is_last := _pending.is_empty() and not is_sending() and _flying.all(
			func(other: Dictionary) -> bool: return other == flight or other.done)
	EventBus.skill_moment.emit(data.id, &"final" if is_last else &"hit", point)
	blast.emit(int(flight.index), point, is_last)
	for enemy in targets_in_circle(point, value(&"radius")):
		if is_instance_valid(enemy):
			hit(enemy, value(&"damage"), dir)


## The way the commander looks, which the fan hangs behind.
func _facing() -> Vector3:
	var aim: Variant = caster.get("aim_dir")
	return aim if aim is Vector3 and not (aim as Vector3).is_zero_approx() else Vector3.FORWARD
