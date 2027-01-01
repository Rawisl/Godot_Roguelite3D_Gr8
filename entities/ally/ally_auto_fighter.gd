class_name AllyAutoFighter
extends RefCounted
## Plays an ally hero. It keeps to a zone round its home, goes for the nearest enemy in it, and lets go and walks back
## when a chase takes it too far. While it hunts (Auto on its portrait) there is no zone: it goes for the nearest enemy
## anywhere on the map, one no other ally fights if there is any, and waits at its home when there is none.

const RULES: AllyRules = preload("res://data/config/ally_rules.tres")
## Seconds a path is kept before it is asked for again.
const REPATH := 0.3
## A corner of the path this near counts as reached.
const CORNER := 0.45
## It stops at this share of its reach from an enemy.
const STAND_SHARE := 0.85
const ARRIVED := 0.5
## Metres a second a hero on its way back makes at the least.
const SLOWEST := 2.0

var body: AllyHero
## Middle of the zone.
var home := Vector3.ZERO
var target: Enemy
var is_returning := false
var is_hunting := false
## The way in to rest: while set it fights nobody and only walks there. INF for none.
var shelter := Vector3.INF
## The way it walks now, flat and one metre long; zero while it stands.
var steer := Vector3.ZERO

var _back_to := 0.0
var _back_left := 0.0
var _rng := RandomNumberGenerator.new()
var _look_left := 0.0
var _path := PackedVector3Array()
var _corner := 0
var _path_left := 0.0
var _path_to := Vector3.INF
var _stroll_to := Vector3.INF
var _rest_left := 0.0
## A hunt that gets nowhere: where it last got on, and for how long it has not since.
var _got_to := Vector3.INF
var _stuck_for := 0.0
## Enemies it could not get to, by instance id, with the seconds they are still left alone.
var _out_of_reach: Dictionary[int, float] = {}


func _init(p_body: AllyHero, p_home: Vector3, p_seed: int = 0) -> void:
	body = p_body
	home = p_home
	_rng.seed = p_seed


## Gives it another zone, and it goes to the middle of it before it fights on.
func set_home(at: Vector3) -> void:
	home = at
	_go_back(ARRIVED)


## Lets it hunt all over the map, or calls it back to its zone.
func set_hunting(on: bool) -> void:
	is_hunting = on
	is_returning = false
	_look_left = 0.0
	_stuck_for = 0.0
	_out_of_reach.clear()
	if not on:
		_go_back(RULES.zone_radius * RULES.back_share)


## One tick of game time: whom to fight and which way to walk.
func think(delta: float) -> void:
	steer = Vector3.ZERO
	if not is_instance_valid(body) or not body.is_inside_tree():
		return
	_path_left -= delta
	_look_left -= delta
	if not is_fair_game(target):
		target = null
	if shelter.is_finite():
		target = null
		is_returning = false
		steer = _way_to(shelter)
		return
	if is_hunting:
		_watch_the_way(delta)
	var out := _flat(body.global_position, home)
	if is_returning:
		_back_left -= delta
		is_returning = out > _back_to and _back_left > 0.0
	elif (out > RULES.leash_radius and not is_hunting) or (target == null and out > RULES.zone_radius):
		_go_back(RULES.zone_radius * RULES.back_share)
	if is_returning and not is_hunting:
		steer = _way_to(home)
		return
	if _look_left <= 0.0:
		_look_left = RULES.look_interval
		target = _prey() if is_hunting else _nearest()
	if target != null:
		is_returning = false
		var at := target.get_flat_hit_point(body.global_position)
		var distance := _flat(body.global_position, at)
		if distance > _reach() * STAND_SHARE:
			steer = _way_to(at)
		elif distance < body.data.keep_away:
			steer = _way_back_from(at)
		return
	if is_returning:
		steer = _way_to(home)
		return
	_stroll(delta)


## The command it wants this tick, empty for none. busy_left takes a command and returns how many game seconds until
## the hero can start it (0 when ready).
func next_command(busy_left: Callable) -> StringName:
	# On its way to rest it only walks.
	if shelter.is_finite():
		return &""
	var foe := target if is_fair_game(target) else null
	var distance := _flat(body.global_position, foe.get_flat_hit_point(body.global_position)) if foe != null else INF
	for index: int in body.skill_order():
		var command := SkillRunner.SLOT_IDS[index]
		if body.can_cast(index) and float(busy_left.call(command)) <= 0.0 and body.is_worth_casting(index, foe, distance):
			return command
	if foe != null and distance <= _reach() and float(busy_left.call(&"attack")) <= 0.0:
		return &"attack"
	return &""


## Where it aims: its target, INF without one.
func aim_point() -> Vector3:
	if not is_fair_game(target):
		return Vector3.INF
	return Vector3(target.global_position.x, body.global_position.y, target.global_position.z)


## Metres its basic attack reaches.
func _reach() -> float:
	return body.data.attack_range


## Straight away from an enemy, or round it along the edge of the zone; it stands where neither leads on.
func _way_back_from(enemy: Vector3) -> Vector3:
	var away := body.global_position - enemy
	away.y = 0.0
	if away.is_zero_approx():
		away = Vector3.FORWARD
	away = away.normalized()
	var side := away.cross(Vector3.UP)
	if side.dot(home - body.global_position) < 0.0:
		side = -side
	for way: Vector3 in [away, (away + side).normalized(), side]:
		var next := body.global_position + way
		if (is_hunting or _flat(next, home) <= RULES.zone_radius) and is_walkable(next):
			return way
	return Vector3.ZERO


func is_walkable(at: Vector3) -> bool:
	var map := body.get_world_3d().navigation_map
	if NavigationServer3D.map_get_iteration_id(map) == 0 or NavigationServer3D.map_get_regions(map).is_empty():
		return true
	return _flat(NavigationServer3D.map_get_closest_point(map, at), at) <= CORNER


## Walks to within so many metres of its home, and gives up after more than long enough for the way: something may
## stand on the spot.
func _go_back(within: float) -> void:
	_back_to = within
	_back_left = _flat(body.global_position, home) / SLOWEST + 1.0
	is_returning = true
	target = null
	_stroll_to = Vector3.INF


func _nearest() -> Enemy:
	var best: Enemy = null
	var best_distance := INF
	for node in body.get_tree().get_nodes_in_group(&"enemy"):
		if not is_fair_game(node) or _flat(node.global_position, home) > RULES.zone_radius + _reach():
			continue
		var distance := _flat(node.global_position, body.global_position)
		if distance < best_distance:
			best_distance = distance
			best = node
	# The one it already fights outside its zone is kept until the leash ends the chase.
	return best if best != null else target


## The nearest enemy on the map that no other ally fights; one another ally fights only when there is no other. The one
## it already goes for is kept until another is nearer by hunt_switch, so it does not run to and fro.
func _prey() -> Enemy:
	var taken := _targets_of_others()
	var best: Enemy = null
	var best_score := INF
	for node in body.get_tree().get_nodes_in_group(&"enemy"):
		if not is_fair_game(node) or _out_of_reach.has(node.get_instance_id()):
			continue
		var score := _flat(node.global_position, body.global_position)
		if node == target:
			score -= RULES.hunt_switch
		if taken.has(node):
			score += RULES.hunt_share_cost
		if score < best_score:
			best_score = score
			best = node
	return best


func _targets_of_others() -> Array[Enemy]:
	var taken: Array[Enemy] = []
	for other in BattleSide.ally_heroes:
		if is_instance_valid(other) and other != body and other is AllyHero and is_fair_game((other as AllyHero).fighter.target):
			taken.append((other as AllyHero).fighter.target)
	return taken


## An enemy the hunt gets no nearer to (over a chasm, behind a wall) is left alone for a while.
func _watch_the_way(delta: float) -> void:
	for id: int in _out_of_reach.keys():
		_out_of_reach[id] -= delta
		if _out_of_reach[id] <= 0.0:
			_out_of_reach.erase(id)
	var in_reach := target == null \
			or _flat(body.global_position, target.get_flat_hit_point(body.global_position)) <= _reach()
	if in_reach or not _got_to.is_finite() or _flat(_got_to, body.global_position) > ARRIVED:
		_got_to = body.global_position
		_stuck_for = 0.0
		return
	_stuck_for += delta
	if _stuck_for >= RULES.hunt_patience:
		_stuck_for = 0.0
		_out_of_reach[target.get_instance_id()] = RULES.hunt_forget
		target = null
		_look_left = 0.0


## Left without a type on purpose: it may have been freed.
static func is_fair_game(node: Variant) -> bool:
	if not is_instance_valid(node) or not node is Enemy:
		return false
	var unit := node as Enemy
	return unit.is_inside_tree() and not unit.is_dead and not unit.is_ally and not unit.spawn_grace \
			and not unit.is_in_spawn_zone and not unit.in_hazard_room and unit.can_be_targeted()


func _stroll(delta: float) -> void:
	if _stroll_to.is_finite():
		if _flat(body.global_position, _stroll_to) > ARRIVED and _rest_left > 0.0:
			_rest_left -= delta
			steer = _way_to(_stroll_to)
			return
		_stroll_to = Vector3.INF
		_rest_left = _rng.randf_range(RULES.stroll_rest_min, RULES.stroll_rest_max)
		return
	_rest_left -= delta
	if _rest_left > 0.0:
		return
	var away := Vector3.FORWARD.rotated(Vector3.UP, _rng.randf() * TAU)
	_stroll_to = home + away * RULES.zone_radius * RULES.stroll_share * sqrt(_rng.randf())
	# The longest it walks before it gives up on a place it cannot get to.
	_rest_left = RULES.stroll_rest_max


## The way to dest over the navigation mesh, straight when there is none.
func _way_to(dest: Vector3) -> Vector3:
	if _path_left <= 0.0 or not _path_to.is_finite() or _flat(_path_to, dest) > 1.0:
		_path_left = REPATH
		_path_to = dest
		_corner = 0
		var map := body.get_world_3d().navigation_map
		_path = NavigationServer3D.map_get_path(map, body.global_position, dest, true) \
				if NavigationServer3D.map_get_iteration_id(map) > 0 else PackedVector3Array()
	while _corner < _path.size() and _flat(_path[_corner], body.global_position) <= CORNER:
		_corner += 1
	var next := _path[_corner] if _corner < _path.size() else dest
	var way := next - body.global_position
	way.y = 0.0
	return way.normalized() if way.length() > 0.05 else Vector3.ZERO


static func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()
