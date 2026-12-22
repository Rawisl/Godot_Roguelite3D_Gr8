class_name BlackDragon
extends DemonBoss
## The Black Dragon: every move is announced plainly, and its fire leaves the ground burning.
## It fights on foot at first. From the second stage it hovers for a while, comes down with a crash, walks, and rises
## again; in the last one its fire spreads wider and lies longer. Each notch makes burning ground last longer.

const METEOR := preload("res://entities/enemy/demon/meteor.tscn")
## Game seconds a drop of the chase shows in red before it burns.
const DROP_WARNING := 0.4
## Metres behind the dragon the chase drops its fire.
const DROP_BEHIND := 1.6
## Metres from the commander the chase flies on straight at, and turns back at.
const PASS_NEAR := 1.2
const PASS_FAR := 4.0
## A breath that starts against a rock is still this long.
const LEAST_FIRE := 1.5

var airborne := false

## Game seconds until it rises or may land.
var _mode_left := 0.0
var _fires: Array[Node] = []
## How many of the fires were there before the running move, and the meteors of it still in the air.
var _older_fires := 0
var _falling: Array[Node] = []
## Moves the dragon each tick of a flying move: takes the game seconds.
var _flight := Callable()
## The commander it flies over meanwhile without shoving it along, and whether the chase is past it.
var _flown_over: PhysicsBody3D
var _passing := false
var _turn_from := 0.0
var _turn_to := 0.0
var _turn_start := 0.0
var _turn_end := -1.0


func dragon() -> BlackDragonData:
	var own := data as BlackDragonData
	return own if own != null else BlackDragonData.new()


#region On foot and in the air
func _update_state(delta: float) -> void:
	super(delta)
	if stage < 2 or current_state == Enums.EnemyState.SPAWN or is_dead:
		return
	_mode_left -= delta
	if _mode_left <= 0.0 and move == null and not airborne:
		take_off()


func _on_stage(new_stage: int) -> void:
	if new_stage == 2:
		_mode_left = dragon().first_flight


func take_off() -> void:
	airborne = true
	lift = dragon().hover_lift
	_mode_left = dragon().air_time


## Its time in the air is up: whatever it would have done, it lands.
func _choose(gap: float) -> DemonBossMove:
	if airborne and _mode_left <= 0.0:
		return boss().find_move(&"landing")
	return super(gap)


func _may_use(m: DemonBossMove, gap: float) -> bool:
	if airborne and not dragon().air_moves.has(m.id):
		return false
	if not airborne and dragon().air_only.has(m.id):
		return false
	return super(m, gap)
#endregion


#region Moves
func start_move(m: DemonBossMove, target: Node3D) -> void:
	_fires = _still_there(_fires)
	_older_fires = _fires.size()
	super(m, target)


func perform(m: DemonBossMove, target: Node3D) -> void:
	match m.id:
		&"tail": _tail(m, target)
		&"black_breath": strike(0.0, m, func() -> DemonArea: return _breath_strip(m, target))
		&"fire_sweep": _fire_sweep(m)
		&"fire_orbs": _fire_orbs(m, target)
		&"landing": _landing(m, target)
		&"fire_rain": _fire_rain(m, target)
		&"chase_fire": _chase_fire(m, target)
		_: super(m, target)


## Turns its back on the target, then the tail sweeps the ground behind it.
func _tail(m: DemonBossMove, target: Node3D) -> void:
	var way := _way_to(target)
	turn(0.0, m.windup * 0.7, -way)
	strike(0.0, m, func() -> DemonArea: return DemonArea.cone(feet(), way, m.size, m.arc_deg))


func _breath_strip(m: DemonBossMove, target: Node3D) -> DemonArea:
	face(target.global_position if is_instance_valid(target) else feet() + _facing())
	var length := m.size * spread()
	# At the barrier the breath reaches it; the fire it leaves stops short (lay_pool).
	if _is_hero(target):
		length = _fire_reach(_facing(), length)
	return DemonArea.line(feet(), _facing(), length, m.width * spread())


## Slice by slice from one edge of the fan to the other: the red runs ahead, the fire follows. A body burns once.
func _fire_sweep(m: DemonBossMove) -> void:
	var slices := maxi(2, m.count)
	var side := 1.0 if _ai_roll() < 0.5 else -1.0
	var slice_deg := m.arc_deg / slices
	var ways: Array[Vector3] = []
	for i in slices:
		ways.append(_facing().rotated(Vector3.UP, deg_to_rad((slice_deg * (i + 0.5) - m.arc_deg * 0.5) * side)))
	turn(0.0, m.windup * 0.4, ways[0])
	turn(m.windup, m.gap * (slices - 1), ways[-1])
	beat(0.0, func() -> void: take_pose(m.pose, m.windup))
	var burnt: Array[Node3D] = []
	for i in slices:
		var area := DemonArea.cone(feet(), ways[i], _fire_reach(ways[i], m.size * spread()), slice_deg)
		beat(m.gap * i, func() -> void: mark(area, m.windup))
		beat(m.windup + m.gap * i, func() -> void:
			_marks.erase(area)
			show_blow()
			var blow := strike_of(m.power)
			blow.spared = burnt
			burnt.append_array(blow.land_in(get_tree(), area))
			burst(area)
			lay_pool(area, m)
			if i == 0:
				_sound_blow())
	hold(m.windup + m.gap * (slices - 1) + m.recover)


## The first on the target, the others round it.
func _fire_orbs(m: DemonBossMove, target: Node3D) -> void:
	var middle := aim_point(target)
	var turned := _ai_roll() * TAU
	var others := maxi(1, m.count - 1)
	beat(0.0, func() -> void: take_pose(m.pose, m.windup * 0.6))
	beat(m.windup * 0.6, show_blow)
	for i in m.count:
		var out := Vector3.ZERO if i == 0 else Vector3.FORWARD.rotated(Vector3.UP, turned + TAU * i / others) * m.size
		drop(m.gap * i, m, middle + out)
	hold(m.windup + m.gap * (m.count - 1) + m.recover)


## Its shadow comes first: the red circle where it will land, then the dragon.
func _landing(m: DemonBossMove, target: Node3D) -> void:
	var spot := landing_spot(target, m.max_range)
	beat(0.0, func() -> void: lift = dragon().landing_lift)
	slide(m.windup * 0.35, m.windup * 0.6, func() -> Vector3: return spot)
	beat(m.windup * 0.9, func() -> void: lift = 0.0)
	strike(0.0, m, func() -> DemonArea: return DemonArea.circle(spot, m.size), func(_area: DemonArea, _bled: bool) -> void:
		airborne = false
		_mode_left = dragon().foot_time)


## Circles over the commander while fire falls round it; every third drop is aimed at where it stands.
func _fire_rain(m: DemonBossMove, target: Node3D) -> void:
	var middle: Array[Vector3] = [aim_point(target)]
	beat(0.0, func() -> void:
		take_pose(m.pose, 0.5)
		lift = dragon().rain_lift
		_fly_by(func(delta: float) -> void:
			var prey := hero()
			if prey != null:
				middle[0] = prey.global_position * Vector3(1.0, 0.0, 1.0)
			_circle(middle[0], delta)))
	for i in m.count:
		beat(m.gap * i, func() -> void:
			var out := Vector3.ZERO
			if i % 3 != 0:
				out = Vector3.FORWARD.rotated(Vector3.UP, _ai_roll() * TAU) * lerpf(m.width * 1.5, m.size, _ai_roll())
			_drop_now(m, middle[0] + out))
	hold(m.gap * (m.count - 1) + m.windup + m.recover)


## A gout of fire under itself, then it glides after the commander and leaves fire behind it.
func _chase_fire(m: DemonBossMove, target: Node3D) -> void:
	var ahead: Array[Vector3] = [aim_point(target)]
	strike(0.0, m, func() -> DemonArea: return DemonArea.circle(feet(), m.size * spread()),
			func(_area: DemonArea, _bled: bool) -> void:
				take_pose(m.pose, 0.3)
				_fly_by(func(delta: float) -> void:
					var prey := hero()
					if prey != null:
						ahead[0] = prey.global_position
					_chase(ahead[0], delta)))
	var over := m.windup + m.duration
	for i in floori(m.duration / m.gap):
		var at := m.windup + m.gap * (i + 1)
		var marked: Array[DemonArea] = []
		beat(at, func() -> void:
			marked.append(DemonArea.circle(floor_spot(feet() - _facing() * DROP_BEHIND), m.width * spread()))
			mark(marked[0], DROP_WARNING))
		beat(at + DROP_WARNING, func() -> void:
			_marks.erase(marked[0])
			lay_pool(marked[0], m))
	beat(over, _stop_flying)
	hold(over + m.recover)


## A meteor called at a time of the move; m.windup later it lands.
func drop(start: float, m: DemonBossMove, at: Vector3) -> void:
	beat(start, func() -> void: _drop_now(m, at))


func _drop_now(m: DemonBossMove, at: Vector3) -> void:
	var meteor := METEOR.instantiate() as DemonMeteor
	get_parent().add_child(meteor)
	_falling.append(meteor)
	meteor.fall(floor_spot(at), m.width * spread(), m.windup, strike_of(m.power))
#endregion


#region Flying
## Where it can come down on its way to a target: before a rock, a pillar or the barrier, never past them.
func landing_spot(target: Node3D, furthest: float) -> Vector3:
	var to := aim_point(target) - feet()
	var length := minf(to.length(), furthest)
	if length < 0.1:
		return floor_spot(feet())
	var way := to.normalized()
	return floor_spot(feet() + way * minf(length, clear_way(way, length)))


## Flies by itself from now on, over the commander too.
func _fly_by(each_tick: Callable) -> void:
	_stop_flying()
	_flight = each_tick
	_passing = false
	_flown_over = hero() as PhysicsBody3D
	if _flown_over != null:
		add_collision_exception_with(_flown_over)


func _stop_flying() -> void:
	_flight = Callable()
	if is_instance_valid(_flown_over):
		remove_collision_exception_with(_flown_over)
	_flown_over = null


## One tick of flight. The step ends on the nearest ground the commander can walk on, so it slides along the walls
## and round the barrier.
func _fly(way: Vector3, metres: float) -> void:
	var at := floor_spot(feet() + way * metres)
	global_position = Vector3(at.x, global_position.y, at.z)
	face(global_position + way)


func _circle(middle: Vector3, delta: float) -> void:
	var out := feet() - middle
	out = out.normalized() if out.length_squared() > 0.01 else -_facing()
	var on_ring := middle + out.rotated(Vector3.UP, 0.6) * dragon().rain_circle
	_fly((on_ring - feet()).normalized(), dragon().rain_speed * get_slow_factor() * delta)


## Passes right over the commander and comes round again.
func _chase(point: Vector3, delta: float) -> void:
	var to := (point - global_position) * Vector3(1.0, 0.0, 1.0)
	_passing = to.length() < (PASS_FAR if _passing else PASS_NEAR)
	if not _passing:
		rotation.y = rotate_toward(rotation.y, atan2(to.x, to.z), deg_to_rad(dragon().chase_turn_deg) * delta)
	_fly(_facing(), dragon().chase_speed * get_slow_factor() * delta)


## Turns the dragon to face a way between two times of the move.
func turn(start: float, seconds: float, way: Vector3) -> void:
	beat(start, func() -> void:
		_turn_from = rotation.y
		_turn_to = atan2(way.x, way.z)
		_turn_start = start
		_turn_end = start + maxf(seconds, 0.01))


func _tick_move(delta: float) -> void:
	super(delta)
	if move == null:
		return
	if _flight.is_valid():
		_flight.call(delta)
	if _turn_end >= 0.0:
		var share := clampf((move_time - _turn_start) / (_turn_end - _turn_start), 0.0, 1.0)
		rotation.y = lerp_angle(_turn_from, _turn_to, share)
		if share >= 1.0:
			_turn_end = -1.0
#endregion


#region Fire
func spread() -> float:
	return dragon().last_stage_spread if stage >= 3 else 1.0


## Times the plain length burning ground lies for.
func linger() -> float:
	var longer := 1.0 + dragon().notch_linger * mini(notches, dragon().most_notches)
	return longer * (dragon().last_stage_linger if stage >= 3 else 1.0)


## Burning ground of its own: longer with the fight, and never under the barrier.
func lay_pool(area: DemonArea, m: DemonBossMove, seconds: float = -1.0) -> DemonPool:
	var ground := area
	if area.shape == DemonArea.Shape.LINE:
		ground = DemonArea.line(area.origin, area.way, minf(area.reach, _fire_reach(area.way, area.reach)), area.width)
	var pool := super(ground, m, (seconds if seconds >= 0.0 else m.pool_seconds) * linger())
	_fires.append(pool)
	return pool


## Metres a fire runs that way before a rock, a pillar or the barrier.
func _fire_reach(way: Vector3, length: float) -> float:
	return minf(length, maxf(LEAST_FIRE, clear_way(way, length)))


func _way_to(target: Node3D) -> Vector3:
	var way := (target.global_position - global_position) * Vector3(1.0, 0.0, 1.0)
	return way.normalized() if way.length_squared() > 0.01 else _facing()
#endregion


#region Endings
func _forget_move() -> void:
	super()
	_stop_flying()
	_turn_end = -1.0
	lift = dragon().hover_lift if airborne else 0.0


## The fire of a move that was cut short goes with it; what earlier moves left burns on.
func _on_cut(_cut: DemonBossMove) -> void:
	for meteor in _still_there(_falling):
		EventBus.telegraph_cancelled.emit(&"demon_meteor", (meteor as Node3D).global_position)
		meteor.queue_free()
	_falling.clear()
	_put_out(_older_fires)


func _after_move(_done: DemonBossMove) -> void:
	_falling.clear()


func _on_died() -> void:
	super()
	if is_dead:
		_put_out(0)


## Puts out its fires from that one on.
func _put_out(first: int) -> void:
	for i in range(first, _fires.size()):
		if is_instance_valid(_fires[i]):
			_fires[i].queue_free()
	_fires.resize(mini(first, _fires.size()))


static func _still_there(nodes: Array[Node]) -> Array[Node]:
	return nodes.filter(func(node: Variant) -> bool: return is_instance_valid(node) and not (node as Node).is_queued_for_deletion())
#endregion
