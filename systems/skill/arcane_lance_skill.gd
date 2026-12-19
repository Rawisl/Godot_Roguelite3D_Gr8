class_name ArcaneLanceSkill
extends TimedSkill
## Arcane Lance: the caster gathers magic for CHARGE seconds, then sends LANCES lances of it along the aim it cast
## with, in pairs: the two lances of a pair leave LANCE_GAP apart, and a pair starts PAIR_GAP after the one before.
## Each lance leaves the caster's palm where the caster stands at that moment, moved sideways by a random
## distance of up to lateral (LATERAL) metres either way (drawn when the skill is cast, from the run's seed; the two
## lances of a pair are at least PAIR_SPACING apart sideways), and
## flies at SPEED m/s for the flight length (flight_length: as far as the cursor was at the cast, at least
## MIN_RANGE and at most range metres) and goes through every enemy on the way: each one it touches (its hurt box
## within width metres of the lance) takes damage once from that lance and slides back PUSH metres. At the end of
## its flight a lance bursts: every enemy within burst_radius of that point takes burst_damage. A single tier skill.

## Game seconds the caster gathers magic before the first lance leaves.
const CHARGE := 0.3
const LANCES := 8
## Game seconds between the two lances of a pair, and between the start of one pair and the next.
const LANCE_GAP := 0.05
const PAIR_GAP := 0.15
## Most a lance starts to the side of the caster, in metres.
const LATERAL := 1.5
## The two lances of a pair start at least this far apart sideways, in metres.
const PAIR_SPACING := 0.5
const SPEED := 40.0
## Metres in front of the caster the lance starts from.
const START_OFFSET := 1.0
## Shortest flight, when the cursor is closer than this to the caster.
const MIN_RANGE := 4.0
## The light slide an enemy takes from a hit, in metres over PUSH_TIME game seconds.
const PUSH := 0.6
const PUSH_TIME := 0.15

## Most a lance starts to the side (a test sets it to 0 to pin the lances on one line).
var lateral := LATERAL
var _dir := Vector3.FORWARD
var _length := 0.0
## One entry per lance: {at (game seconds after the cast), side (-1..1, times lateral metres), head, flown, started, done, struck (instance ids)}.
var _lances: Array[Dictionary] = []


func _ready() -> void:
	super._ready()
	var aim: Variant = caster.get(&"aim_dir")
	var flat := Vector3(aim.x, 0.0, aim.z) if aim is Vector3 else Vector3.ZERO
	_dir = flat.normalized() if not flat.is_zero_approx() else Vector3.FORWARD
	var point: Variant = caster.get(&"aim_point")
	_length = flight_length(caster.global_position, point if point is Vector3 else Vector3.INF, value(&"range"))
	var rng := RandomNumberGenerator.new()
	var run: Variant = get_tree().get_first_node_in_group(&"run_state")
	rng.seed = hash([int(run.get(&"run_seed")) if run != null else 0, Engine.get_physics_frames(), "arcane_lance"])
	var min_gap := PAIR_SPACING / LATERAL
	var partner := 0.0
	for i in LANCES:
		var at := CHARGE + floori(i / 2.0) * PAIR_GAP + (i % 2) * LANCE_GAP
		var side := rng.randf_range(-1.0, 1.0)
		if i % 2 == 1 and absf(side - partner) < min_gap:
			# Too close to its partner: step to the side that has the room, never past the edge.
			var away := 1.0 if partner < 0.0 else -1.0
			side = clampf(partner + away * min_gap, -1.0, 1.0)
		partner = side
		_lances.append({"at": at, "side": side, "head": Vector3.ZERO, "flown": 0.0, "started": false, "done": false, "struck": {}})


## Metres from the caster that the lances end, for a caster at caster_at whose cursor is on aim_point (INF when it
## has none): the way to the cursor, kept between MIN_RANGE and max_range.
static func reach_distance(caster_at: Vector3, aim_point: Vector3, max_range: float) -> float:
	if not aim_point.is_finite():
		return max_range
	var to := aim_point - caster_at
	to.y = 0.0
	return clampf(to.length(), minf(MIN_RANGE, max_range), max_range)


## Metres a lance flies from where it starts (START_OFFSET ahead of the caster), so that it ends reach_distance away.
static func flight_length(caster_at: Vector3, aim_point: Vector3, max_range: float) -> float:
	return maxf(reach_distance(caster_at, aim_point, max_range) - START_OFFSET, 0.0)


## Where a lance starts for a caster at caster_at aiming along dir.
static func start_point(caster_at: Vector3, dir: Vector3) -> Vector3:
	return caster_at + dir * START_OFFSET


func _advance(from: float, to: float) -> bool:
	var open := false
	for lance in _lances:
		if lance.done:
			continue
		open = true
		var begin := from
		if not lance.started:
			if to < float(lance.at):
				continue
			lance.started = true
			lance.head = start_point(caster.global_position, _dir) + _dir.cross(Vector3.UP) * float(lance.side) * lateral
			EventBus.skill_moment.emit(data.id, &"launch", lance.head)
			begin = float(lance.at)
		_fly(lance, SPEED * (to - maxf(begin, float(lance.at))))
	return open


## Moves a lance on by distance metres (less when its flight ends), touching what it passes.
func _fly(lance: Dictionary, distance: float) -> void:
	var length := _length
	var width := value(&"width")
	var left := minf(distance, length - float(lance.flown))
	# Small steps, so a fast lance cannot jump over an enemy.
	while left > 0.0:
		var step := minf(left, width * 0.5)
		lance.head += _dir * step
		lance.flown += step
		left -= step
		_touch(lance, width)
	if float(lance.flown) >= length:
		lance.done = true
		_burst(lance.head)


func _touch(lance: Dictionary, width: float) -> void:
	for enemy in targets_in_circle(lance.head, width):
		if not is_instance_valid(enemy) or lance.struck.has(enemy.get_instance_id()):
			continue
		lance.struck[enemy.get_instance_id()] = true
		EventBus.skill_moment.emit(data.id, &"hit", enemy.global_position)
		hit(enemy, value(&"damage"), _dir)
		if is_instance_valid(enemy) and enemy.has_method(&"apply_skill_slide"):
			enemy.call(&"apply_skill_slide", _dir * PUSH, PUSH_TIME)


## The burst at the end of a lance's flight.
func _burst(point: Vector3) -> void:
	EventBus.skill_moment.emit(data.id, &"end", point)
	for enemy in targets_in_circle(point, value(&"burst_radius")):
		if is_instance_valid(enemy):
			hit(enemy, value(&"burst_damage"), TimedSkill.flat_dir(point, enemy))
