class_name BroodQueen
extends DemonBoss
## The mother dragon: she lays eggs, calls whelps through a portal, and shields, feeds and avenges them. The fight is
## a choice between the mother and her brood. Her own numbers are in BroodQueenData.

const EGG := preload("res://entities/enemy/demon/boss/brood_queen/dragon_egg.tscn")
const WHELP := preload("res://entities/enemy/demon/boss/brood_queen/dragon_whelp.tscn")
const PORTAL := preload("res://entities/enemy/demon/boss/brood_queen/brood_portal.tscn")
const MARK := preload("res://entities/enemy/demon/boss/brood_queen/brood_mark.tscn")
const CLUTCH := &"emergency_clutch"
## Tries at finding room for one egg.
const SPOT_TRIES := 10
## How much faster than her circle she may move to stay on it.
const CATCH_UP := 1.5

## What shows the whelp she covers and the demon she is about to eat.
@export var shelter_material: Material
@export var prey_material: Material

## Whelps of hers that were killed.
var avenged := 0

var _whelps: Array[DragonWhelp] = []
var _portal: BroodPortal
var _mark: BroodMark
var _flying := false
var _fly_centre := Vector3.ZERO
var _fly_radius := 5.0
var _fly_angle := 0.0
## Radians a second, the sign being the way round.
var _fly_turn := 0.0


func _ready() -> void:
	super()
	notches = mini(notches, brood().max_notches)


func brood() -> BroodQueenData:
	var own := data as BroodQueenData
	return own if own != null else BroodQueenData.new()


func damage_factor() -> float:
	return 1.0 + wrath()


## What her dead whelps add to her damage.
func wrath() -> float:
	return minf(avenged * brood().wrath_step, brood().wrath_most)


#region The brood
func whelps() -> Array[DragonWhelp]:
	_whelps = _whelps.filter(func(whelp: Variant) -> bool: return is_instance_valid(whelp) and not (whelp as DragonWhelp).is_dead)
	return _whelps


func eggs() -> Array[DragonEgg]:
	var list: Array[DragonEgg] = []
	for thing in placed():
		if thing is DragonEgg:
			list.append(thing as DragonEgg)
	return list


## Eggs that may still be laid before the field is full.
func egg_room() -> int:
	return mini(brood().max_eggs - eggs().size(), brood().max_whelps - whelps().size() - eggs().size())


func _physics_process(delta: float) -> void:
	super(delta)
	if not is_dead:
		_mind_eggs()


## Eggs past the room for whelps wait, the last laid first.
func _mind_eggs() -> void:
	var room := brood().max_whelps - whelps().size()
	var laid := eggs()
	for i in laid.size():
		laid[i].waits = i >= room


func _adopt(unit: Enemy) -> void:
	var whelp := unit as DragonWhelp
	if whelp == null:
		return
	_whelps.append(whelp)
	whelp.health.died.connect(_on_whelp_died)


func _on_whelp_died() -> void:
	if is_dead:
		return
	avenged += 1
	EventBus.sfx_requested.emit(&"enemy_siege", global_position, -1)


func _on_stage(new_stage: int) -> void:
	if new_stage < 2:
		return
	for egg in eggs():
		egg.haste = brood().late_haste


func _lay_egg(at: Vector3) -> void:
	var egg := EGG.instantiate() as DragonEgg
	egg.layer = self
	egg.life = brood().hatch_seconds
	egg.haste = brood().late_haste if stage >= 2 else 1.0
	egg.hatched.connect(_adopt)
	place(egg, at)


## Up to count places round the target, clear of it and of every other egg.
func _nest_spots(target: Node3D, count: int) -> Array[Vector3]:
	var centre := aim_point(target)
	var spots: Array[Vector3] = []
	for i in count * SPOT_TRIES:
		if spots.size() >= count:
			break
		var way := Vector3.RIGHT.rotated(Vector3.UP, _ai_roll() * TAU)
		var spot := floor_spot(centre + way * lerpf(brood().nest_near, brood().nest_far, _ai_roll()))
		if _is_free(spot, centre, spots):
			spots.append(spot)
	return spots


## A ring of places round the target.
func _ring_spots(target: Node3D, count: int) -> Array[Vector3]:
	var centre := aim_point(target)
	var spots: Array[Vector3] = []
	var turn := _ai_roll() * TAU
	for i in count:
		var spot := floor_spot(centre + Vector3.RIGHT.rotated(Vector3.UP, turn + TAU * i / count) * brood().clutch_radius)
		if _is_free(spot, centre, spots):
			spots.append(spot)
	return spots


func _is_free(spot: Vector3, centre: Vector3, taken: Array[Vector3]) -> bool:
	if _flat_length(spot - centre) < brood().nest_near * 0.7:
		return false
	for other in taken:
		if _flat_length(spot - other) < brood().egg_gap:
			return false
	for egg in eggs():
		if _flat_length(spot - egg.global_position) < brood().egg_gap:
			return false
	return true
#endregion


#region Choosing
## The clutch at the end comes before anything else.
func _choose(gap: float) -> DemonBossMove:
	var clutch := boss().find_move(CLUTCH)
	if clutch != null and _may_use(clutch, gap):
		return clutch
	return super(gap)


func _may_use(m: DemonBossMove, gap: float) -> bool:
	if not super(m, gap):
		return false
	match m.id:
		&"lay_eggs":
			return egg_room() > 0
		&"brood_call":
			return egg_room() > 0 and DemonRules.find(get_tree()) != null
		&"shelter":
			return _whelp_to_cover(m) != null
		&"nest_fire":
			return not eggs().is_empty()
		&"feeding":
			return _has_hurt_whelp() and _prey(m) != null
		&"menace_flight":
			return _passes_barrier(_target)
	return true


## The uncovered whelp nearest to the commander, which is the one in danger.
func _whelp_to_cover(m: DemonBossMove) -> DragonWhelp:
	var near := hero() if hero() != null else self as Node3D
	var best: DragonWhelp = null
	for whelp in whelps():
		if whelp.guard_left > 0.0 or _flat_distance_to(whelp) > m.size:
			continue
		if best == null or whelp._flat_distance_to(near) < best._flat_distance_to(near):
			best = whelp
	return best


func _has_hurt_whelp() -> bool:
	return whelps().any(func(whelp: DragonWhelp) -> bool: return whelp.health.hp < whelp.health.max_hp)


## The nearest ordinary demon of the wave. Never her brood, a boss, a prop or the Living Altar.
func _prey(m: DemonBossMove) -> DemonEnemy:
	var best: DemonEnemy = null
	for node in get_tree().get_nodes_in_group(&"enemy"):
		var unit := node as DemonEnemy
		if unit == null or unit is DragonWhelp or unit is DemonProp or unit.is_dead or unit.spawn_grace:
			continue
		if unit.is_boss() or unit.is_in_group(DemonRules.LIVING_ALTAR) or _flat_distance_to(unit) > m.size:
			continue
		if best == null or _flat_distance_to(unit) < _flat_distance_to(best):
			best = unit
	return best


## False when the straight way to the target runs over the barrier.
func _passes_barrier(target: Node3D) -> bool:
	var fortress := get_tree().get_first_node_in_group(&"fortress") as Node3D
	if fortress == null:
		return true
	var near := Geometry3D.get_closest_point_to_segment(fortress.global_position * Vector3(1.0, 0.0, 1.0), feet(), aim_point(target))
	return _flat_length(near - fortress.global_position) > _ring_radius(fortress) + BARRIER_ROOM
#endregion


#region Moves
func perform(m: DemonBossMove, target: Node3D) -> void:
	match m.id:
		&"lay_eggs":
			_drop_eggs(m, _nest_spots(target, mini(m.count, egg_room())))
		CLUTCH:
			_drop_eggs(m, _ring_spots(target, m.count))
		&"brood_call":
			_call_brood(m)
		&"shelter":
			_cover(m)
		&"nest_fire":
			_burn_nests(m)
		&"feeding":
			_feed(m)
		&"menace_flight":
			_circle(m, target)
		_:
			super(m, target)


## Marks several circles at once and strikes them together. The commander is hit by one of them at most.
func _strike_all(start: float, m: DemonBossMove, areas_maker: Callable, after := Callable()) -> void:
	var areas: Array[DemonArea] = []
	beat(start, func() -> void:
		areas.assign(areas_maker.call())
		for area in areas:
			mark(area, m.windup))
	beat(start + m.windup, func() -> void:
		var blow := strike_of(m.power)
		blow.push = m.push
		for area in areas:
			_marks.erase(area)
			blow.spared.append_array(blow.land_in(get_tree(), area))
			burst(area)
			if m.pool_seconds > 0.0:
				lay_pool(area, m)
		_sound_drops()
		if after.is_valid():
			after.call(areas))


## Drops in flight come one after another: they do not shake the screen.
func _sound_drops() -> void:
	if _flying:
		EventBus.sfx_requested.emit(&"enemy_siege", global_position, -1)
	else:
		_sound_blow()


func _pose_through(m: DemonBossMove) -> void:
	beat(0.0, func() -> void: take_pose(m.pose, m.windup))
	beat(m.windup, show_blow)
	hold(m.windup + m.recover)


## Eggs come down on marked ground and stay there.
func _drop_eggs(m: DemonBossMove, spots: Array[Vector3]) -> void:
	_pose_through(m)
	_strike_all(0.0, m,
			func() -> Array: return spots.map(func(spot: Vector3) -> DemonArea: return DemonArea.circle(spot, m.size)),
			func(areas: Array[DemonArea]) -> void:
				for area in areas:
					_lay_egg(area.origin))


## A portal opens beside her as she roars, then the whelps come out of it one by one.
func _call_brood(m: DemonBossMove) -> void:
	_pose_through(m)
	var side := _facing().cross(Vector3.UP) * (1.0 if _ai_roll() < 0.5 else -1.0)
	var spot := floor_spot(feet() + _facing() * m.size * 0.6 + side * m.size)
	var count := mini(m.count + (1 if _ai_roll() < 0.5 else 0) + notches, egg_room())
	beat(0.0, func() -> void:
		_portal = PORTAL.instantiate() as BroodPortal
		place(_portal, spot)
		_portal.open(m.windup)
		EventBus.sfx_requested.emit(&"film_portal", spot, -1))
	for i in count:
		beat(m.windup + m.gap * i, func() -> void:
			_adopt(raise(WHELP, spot + Vector3.RIGHT.rotated(Vector3.UP, TAU * i / count))))
	beat(m.windup + m.gap * count, _close_portal)
	hold(m.windup + m.gap * count + m.recover)


func _close_portal() -> void:
	if is_instance_valid(_portal):
		_portal.close()
	_portal = null


## Her wings fold round a whelp: nothing hurts it for m.duration.
func _cover(m: DemonBossMove) -> void:
	_pose_through(m)
	var whelp := _whelp_to_cover(m)
	if whelp == null:
		return
	beat(0.0, func() -> void: _ring_round(whelp, 1.2, shelter_material, m.windup))
	beat(m.windup, func() -> void:
		_drop_mark()
		if is_instance_valid(whelp) and not whelp.is_dead:
			whelp.guard(m.duration)
			EventBus.sfx_requested.emit(&"heal_start", whelp.global_position, -1))


## Fire round every egg that still stands.
func _burn_nests(m: DemonBossMove) -> void:
	_pose_through(m)
	_strike_all(0.0, m, func() -> Array:
		return eggs().map(func(egg: DragonEgg) -> DemonArea:
			return DemonArea.circle(egg.global_position * Vector3(1.0, 0.0, 1.0), m.size)))


## She goes for a demon of the wave and eats it, unless it is killed or gets away first.
func _feed(m: DemonBossMove) -> void:
	_pose_through(m)
	var prey := _prey(m)
	if prey == null:
		return
	beat(0.0, func() -> void:
		face(prey.global_position)
		_ring_round(prey, 1.3, prey_material, m.windup))
	slide(0.0, m.windup, func() -> Vector3:
		return feet() + _facing() * clear_way(_facing(), maxf(0.0, _flat_distance_to(prey) - 4.5)))
	beat(m.windup, func() -> void:
		_drop_mark()
		if not is_instance_valid(prey) or prey.is_dead or _flat_distance_to(prey) > brood().bite_reach:
			return
		burst(DemonArea.circle(prey.global_position * Vector3(1.0, 0.0, 1.0), 1.0))
		prey.cull(&"EATEN")
		for whelp in whelps():
			whelp.health.heal(maxi(1, roundi(whelp.health.max_hp * brood().feed_heal)))
		EventBus.sfx_requested.emit(&"heal_start", global_position, -1))


func _ring_round(unit: Node3D, metres: float, look: Material, seconds: float) -> void:
	_mark = MARK.instantiate() as BroodMark
	place(_mark, unit.global_position)
	_mark.follow(unit, metres, look, seconds)


func _drop_mark() -> void:
	if is_instance_valid(_mark):
		_mark.queue_free()
	_mark = null


## One low lap round the place the commander stands on, fire falling from her and from the whelps in her wake.
func _circle(m: DemonBossMove, target: Node3D) -> void:
	var landing := m.windup + m.duration
	_fly_centre = aim_point(target)
	_fly_radius = m.size
	var out := feet() - _fly_centre
	_fly_angle = atan2(out.z, out.x)
	_fly_turn = TAU / maxf(m.duration, 0.1) * (1.0 if _ai_roll() < 0.5 else -1.0)
	beat(0.0, func() -> void:
		take_pose(m.pose, m.windup)
		lift = brood().flight_height)
	slide(0.0, m.windup, func() -> Vector3: return _lap_point(_fly_angle))
	beat(m.windup, func() -> void:
		show_blow()
		_flying = true)
	var drops := floori((m.duration - m.windup) / m.gap)
	for i in drops:
		_strike_all(m.windup + m.gap * i, m, func() -> Array: return _drop_areas(i))
	beat(landing, _come_down)
	hold(landing + m.recover)


func _lap_point(angle: float) -> Vector3:
	return floor_spot(_fly_centre + Vector3(cos(angle), 0.0, sin(angle)) * _fly_radius)


## Under her, and under one of the whelps that follow, in turn.
func _drop_areas(turn: int) -> Array[DemonArea]:
	var areas: Array[DemonArea] = [DemonArea.circle(feet(), brood().drop_radius)]
	var behind := whelps().filter(func(whelp: DragonWhelp) -> bool: return whelp.is_trailing())
	if not behind.is_empty():
		var whelp := behind[turn % behind.size()] as DragonWhelp
		areas.append(DemonArea.circle(whelp.global_position * Vector3(1.0, 0.0, 1.0), brood().whelp_drop_radius))
	return areas


func _tick_move(delta: float) -> void:
	if _flying:
		_fly(delta)
	super(delta)


func _fly(delta: float) -> void:
	_fly_angle += _fly_turn * delta
	var goal := _lap_point(_fly_angle)
	face(goal)
	var at := feet().move_toward(goal, absf(_fly_turn) * _fly_radius * CATCH_UP * delta)
	global_position = Vector3(at.x, global_position.y, at.z)
	var young := whelps()
	for i in young.size():
		young[i].trail(_lap_point(_fly_angle - signf(_fly_turn) * brood().wake_gap * (i + 1) / _fly_radius))


func _come_down() -> void:
	lift = 0.0
	if not _flying:
		return
	_flying = false
	var at := floor_spot(feet())
	global_position = Vector3(at.x, global_position.y, at.z)


func _on_cut(_cut: DemonBossMove) -> void:
	_come_down()
	_drop_mark()
	if is_instance_valid(_portal):
		_portal.queue_free()
	_portal = null
#endregion
