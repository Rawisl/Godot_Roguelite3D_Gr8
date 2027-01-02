class_name SpiritTalismanSkill
extends TimedSkill
## Spirit Talisman: the caster carries TALISMAN_COUNT paper talismans fanned out behind it for duration
## seconds. Every plain sword swing that hits (EventBus.commander_sword_hit) sends one of them after the
## nearest enemy that swing hit, LAUNCH_DELAY seconds after the swing; one talisman a swing, however many
## enemies it hit. A talisman flies at FLY_SPEED to where its enemy stands; if the enemy dies or is gone on
## the way it goes on to the last place it was seen. On arrival it lands: every enemy within touch_radius of
## that spot takes damage. It then bounces: it flies on to the nearest enemy within bounce_range of the spot that
## none of its blasts has hit yet and lands on it the same way, up to bounces times. Each talisman has one of four
## colours, drawn at random for the cast: red blasts (every
## enemy within radius takes red_mult times the damage), yellow stuns the enemies it hits for stun seconds, blue
## slows them by slow for slow_time seconds and white throws them push metres away from the talisman. The time running out stops new talismans, but the ones already sent still land, and
## the ones left in the fan do nothing. The fan hangs behind the fox model, not behind the aim: it swings round
## to the model's back with a short delay. The cooldown starts when the last talisman has landed or the time is
## up. The skill is carried on the commander: it goes when the commander dies or enters Commander mode.
## They leave from the two ends of the fan in turn (PLACES), so what is left stays balanced; the last of the
## eight flies faster. Its moments for the sound are "launch", "hit_" and the
## colour of the blast and, for the last blast, "final". A single tier skill.

const TALISMAN_COUNT := 8
## The colours of a talisman.
enum Kind { RED, YELLOW, BLUE, WHITE }
## Game seconds a white talisman's push takes.
const PUSH_TIME := 0.2
## Game seconds from the swing that hit to the talisman leaving the fan.
const LAUNCH_DELAY := 0.15
const FLY_SPEED := 18.0
## The last of the eight flies this much faster.
const LAST_SPEED_MULT := 1.15
## The place in the fan of each talisman, in the order they leave: the two ends first, then inwards.
const PLACES: Array[int] = [0, 7, 1, 6, 2, 5, 3, 4]
## Metres above the ground a talisman aims at on its enemy.
const TARGET_HEIGHT := 0.9
## The fan behind the commander: radius round it, height of its centre above the ground, and the angle it
## spreads over, facing away from where the commander looks.
const FAN_RADIUS := 0.85
const FAN_HEIGHT := 1.35
const FAN_ARC_DEG := 150.0
## Metres a swing may be from the caster for the aim preview (the commander's sword reach, with some slack).
const AIM_REACH := 3.0
## How fast the fan swings round behind the model: the share of the gap closed a second is 1 - exp(-FAN_TURN).
const FAN_TURN := 7.0

## A talisman blasted: which one (0 to TALISMAN_COUNT - 1, the order they left in), where, and whether it
## was the last one of this cast (nothing else is on its way and no more can be sent).
signal blast(index: int, point: Vector3, is_last: bool)

## Talismans sent by a swing and not yet away: {at (elapsed seconds), target, spot}.
var _pending: Array[Dictionary] = []
## Talismans in the air: {index, pos, dir, target, spot, clock, hit (enemy ids its blasts have hit), bounces (left)}.
var _flying: Array[Dictionary] = []
var _launched := 0
## The colour of each talisman, by its place in the fan.
var _kinds: Array[int] = []
## Picks the colours; a test may seed it.
var rng := RandomNumberGenerator.new()
## The way the fan is turned: it follows the model's facing with a lag.
var _fan_facing := Vector3.ZERO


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
	rng.randomize()
	for i in TALISMAN_COUNT:
		_kinds.append(rng.randi_range(0, Kind.size() - 1))
	if not SkillActor.is_shown_only(caster):
		EventBus.commander_sword_hit.connect(_on_sword_hit)


## The colour (Kind) of the talisman in fan place index.
func kind_of(index: int) -> int:
	return _kinds[clampi(index, 0, _kinds.size() - 1)]


## The talismans a swing has called that have not left yet: {index, share}, share running 0 to 1 until
## it leaves. The effect curls their paper with it.
func winding_states() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for i in _pending.size():
		var share := 1.0 - (float(_pending[i].at) - elapsed) / LAUNCH_DELAY
		out.append({"index": _launched + i, "share": clampf(share, 0.0, 1.0)})
	return out


## How many talismans still hang in the fan: the ones a swing has called but that have not left yet
## still show there.
func fan_count() -> int:
	return TALISMAN_COUNT - _launched


## How many have left the fan.
func launched_count() -> int:
	return _launched


## The talismans in the air: {index, pos, dir, left}, left being the metres still to fly. The effect draws them from this.
func flight_states() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for flight in _flying:
		var goal: Vector3 = (flight.spot as Vector3) + Vector3.UP * TARGET_HEIGHT
		out.append({"index": flight.index, "pos": flight.pos, "dir": flight.dir, "left": goal.distance_to(flight.pos)})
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


## The direction the fan hangs away from: the model's facing, smoothed.
func fan_facing() -> Vector3:
	if _fan_facing.is_zero_approx():
		_fan_facing = model_facing()
	return _fan_facing


func _advance(from: float, to: float) -> bool:
	global_position = caster.global_position
	_turn_fan(maxf(to - from, 0.0))
	_launch_due(to)
	for flight in _flying:
		_fly(flight, to)
	_flying = _flying.filter(func(flight: Dictionary) -> bool: return not flight.done)
	return not _pending.is_empty() or not _flying.is_empty() or is_sending()


## Sends the talismans whose time has come, each from the slot of its turn.
func _launch_due(to: float) -> void:
	while not _pending.is_empty() and to >= float(_pending[0].at):
		var sent: Dictionary = _pending.pop_front()
		var start := fan_slot(caster.global_position, fan_facing(), PLACES[_launched])
		EventBus.skill_moment.emit(data.id, &"launch", start)
		_flying.append({"index": _launched, "pos": start, "dir": Vector3.FORWARD, "target": sent.target, "spot": sent.spot,
				"clock": float(sent.at), "done": false, "hit": {}, "bounces": int(value(&"bounces"))})
		_launched += 1


## Moves a talisman on to game time to; it blasts when it gets there.
func _fly(flight: Dictionary, to: float) -> void:
	_follow(flight)
	var goal: Vector3 = (flight.spot as Vector3) + Vector3.UP * TARGET_HEIGHT
	var offset := goal - (flight.pos as Vector3)
	var speed := FLY_SPEED * (LAST_SPEED_MULT if int(flight.index) == TALISMAN_COUNT - 1 else 1.0)
	var step := speed * maxf(to - float(flight.clock), 0.0)
	flight.clock = to
	if not offset.is_zero_approx():
		flight.dir = offset.normalized()
	if offset.length() > step:
		flight.pos = (flight.pos as Vector3) + (flight.dir as Vector3) * step
		return
	flight.pos = goal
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


## Blasts the talisman where it landed, then sends it on to its next enemy or ends it.
func _blast(flight: Dictionary) -> void:
	var point: Vector3 = flight.spot
	var dir: Vector3 = flight.dir
	var kind := kind_of(int(flight.index))
	var reach := value(&"radius") if kind == Kind.RED else value(&"touch_radius")
	var struck := targets_in_circle(point, reach)
	for enemy in struck:
		flight.hit[enemy.get_instance_id()] = true
	var next: Node3D = _bounce_target(flight, point) if int(flight.bounces) > 0 else null
	flight.done = next == null
	var is_last: bool = flight.done and _pending.is_empty() and not is_sending() and _flying.all(
			func(other: Dictionary) -> bool: return other == flight or other.done)
	var moment: StringName = &"final" if is_last else StringName("hit_" + String(Kind.keys()[kind]).to_lower())
	EventBus.skill_moment.emit(data.id, moment, point)
	blast.emit(int(flight.index), point, is_last)
	var damage := value(&"damage") * (value(&"red_mult") if kind == Kind.RED else 1.0)
	for enemy in struck:
		if not is_instance_valid(enemy):
			continue
		hit(enemy, damage, dir)
		if is_instance_valid(enemy):
			_apply_colour(kind, enemy, point)
	if next != null:
		flight.bounces = int(flight.bounces) - 1
		flight.target = next
		flight.spot = next.global_position


## The nearest live enemy within bounce_range of point that none of the talisman's blasts has hit, null when there is none.
func _bounce_target(flight: Dictionary, point: Vector3) -> Node3D:
	var best: Node3D = null
	var best_distance := 0.0
	for enemy in targets_in_circle(point, value(&"bounce_range")):
		if (flight.hit as Dictionary).has(enemy.get_instance_id()) or enemy.is_queued_for_deletion() or enemy.get("is_dead") == true:
			continue
		var distance := (enemy.global_position - point).length()
		if best == null or distance < best_distance:
			best = enemy
			best_distance = distance
	return best


## What a talisman of this colour does to an enemy it hit, besides the damage.
func _apply_colour(kind: int, enemy: Node3D, point: Vector3) -> void:
	match kind:
		Kind.YELLOW:
			if enemy.has_method(&"apply_stun"):
				enemy.call(&"apply_stun", value(&"stun"))
		Kind.BLUE:
			if enemy.has_method(&"apply_slow"):
				enemy.call(&"apply_slow", value(&"slow"), value(&"slow_time"), data.damage_type, data.id)
		Kind.WHITE:
			if enemy.has_method(&"apply_skill_slide"):
				enemy.call(&"apply_skill_slide", flat_dir(point, enemy) * value(&"push"), PUSH_TIME)


## Swings the fan round toward the model's facing.
func _turn_fan(delta: float) -> void:
	_fan_facing = eased_facing(fan_facing(), model_facing(), FAN_TURN, delta)
