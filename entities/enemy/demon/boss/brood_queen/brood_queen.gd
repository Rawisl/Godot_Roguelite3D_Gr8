class_name BroodQueen
extends DemonBoss
## The mother dragon: she lays eggs, calls whelps through a portal, and shields, feeds and avenges them. The fight is
## a choice between the mother and her brood. Her own numbers are in BroodQueenData.

const EGG := preload("res://entities/enemy/demon/boss/brood_queen/dragon_egg.tscn")
const WHELP := preload("res://entities/enemy/demon/boss/brood_queen/dragon_whelp.tscn")
const PORTAL := preload("res://entities/enemy/demon/boss/brood_queen/brood_portal.tscn")
const MARK := preload("res://entities/enemy/demon/boss/brood_queen/brood_mark.tscn")
const TOSS := preload("res://entities/enemy/demon/boss/brood_queen/egg_toss.gd")
## Colours of the thread to a whelp she covers, and of what she eats and feeds to them.
const GUARD_LOOK := preload("res://art/vfx/demon/looks/ward.tres")
const FEED_LOOK := preload("res://entities/enemy/demon/boss/brood_queen/feeding_look.tres")
const STREAM := preload("res://art/materials/abyss_stream.tres")
## Game seconds her breath pours, an egg flies from her nest, a thread to a whelp holds, and fire falls from her.
const BREATH_TIME := 0.55
const TOSS_TIME := 0.55
const THREAD_TIME := 0.7
const DROP_TIME := 0.38
## Metres ahead of her the claw marks begin.
const CLAW_FROM := 3.0
const CLUTCH := &"emergency_clutch"
## Tries at finding room for one egg.
const SPOT_TRIES := 10
## How much faster than her circle she may move to stay on it.
const CATCH_UP := 1.5
## The fire of her lap comes down by twos: share of the time between two drops that passes inside a pair.
const PAIR := 0.65
## Three claw marks: metres aside they begin, degrees they splay, share of the reach they go to, metres wide. The middle
## one is the longest, no two are alike.
const RAKES: Array[Vector4] = [Vector4(1.1, 13.0, 0.92, 1.5), Vector4(0.0, -6.0, 1.0, 1.9), Vector4(-1.1, -27.0, 0.9, 1.6)]
## Degrees each of them bends on its way, as the paw comes round, and metres over the ground it begins at.
const RAKE_BEND := 30.0
const RAKE_FALL := 1.9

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
## Pictures that go with the move when it is cut short.
var _shown: Array[Node] = []
## Game seconds her body stays in the blow of the pose she takes next.
var _stay := 0.0
var voice := BroodQueenSfx.new()
var feel := BroodFeel.new(self)

@onready var _body := find_child("BroodQueenModel", true, false) as BroodQueenModel


func _ready() -> void:
	super()
	notches = mini(notches, brood().max_notches)
	add_child(voice)
	voice.listen_to(self)
	add_child(feel)


func body() -> BroodQueenModel:
	return _body


## A sound of hers, from where it happens.
func say(cue: StringName, at := Vector3.INF, pace: float = 1.0) -> void:
	voice.play(cue, at if at.is_finite() else global_position, pace)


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
	whelp.cover_struck.connect(func() -> void: say(&"ward_hit", whelp.global_position))
	whelp.cover_over.connect(func() -> void: say(&"ward_break", whelp.global_position))


func _on_whelp_died() -> void:
	if is_dead:
		return
	avenged += 1
	if is_equal_approx(wrath(), brood().wrath_most) and not is_equal_approx((avenged - 1) * brood().wrath_step, brood().wrath_most):
		say(&"wrath_full")
		feel.play(&"wrath_full")
	else:
		say(&"wrath_up")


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
	egg.hatched.connect(func(whelp: Enemy) -> void:
		say(&"hatch", egg.global_position)
		_adopt(whelp))
	egg.ripened.connect(func(critical: bool) -> void: say(&"egg_break" if critical else &"egg_wake", egg.global_position))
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
	_stay = 0.0
	match m.id:
		&"mother_breath":
			_stay = BREATH_TIME
			super(m, target)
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


func take_pose(pose_name: StringName, windup: float) -> void:
	super(pose_name, windup)
	if _body != null:
		_body.act(pose_name, windup, _stay)


func show_blow() -> void:
	super()
	if _body != null:
		_body.strike()
	if wrath() > 0.0 and is_equal_approx(wrath(), brood().wrath_most):
		say(&"wrath_blow")


## Marks several circles at once and strikes them, all together or gap seconds one after another. The commander is hit by
## one of them at most.
func _strike_all(start: float, m: DemonBossMove, areas_maker: Callable, after := Callable(), gap: float = 0.0) -> void:
	beat(start, func() -> void:
		var areas: Array[DemonArea] = []
		areas.assign(areas_maker.call())
		var blow := strike_of(m.power)
		blow.push = m.push
		for i in areas.size():
			mark(areas[i], m.windup + gap * i)
		if gap <= 0.0:
			beat(start + m.windup, func() -> void:
				var met := false
				for area in areas:
					met = _hit_one(area, m, blow) or met
				_feel_blow(m, met)
				if after.is_valid():
					after.call(areas))
			return
		for i in areas.size():
			beat(start + m.windup + gap * i, func() -> void:
				_feel_blow(m, _hit_one(areas[i], m, blow))
				if after.is_valid():
					after.call([areas[i]] as Array[DemonArea])))
	# Never over before the ground it is about to mark is hit.
	beat(start + m.windup, func() -> void: pass)


## True when the commander bled.
func _hit_one(area: DemonArea, m: DemonBossMove, blow: DemonStrike) -> bool:
	_marks.erase(area)
	var target := get_tree().get_first_node_in_group(&"commander") as Node3D
	var before := _hero_hp(target)
	blow.spared.append_array(blow.land_in(get_tree(), area))
	burst(area)
	if m.pool_seconds > 0.0:
		lay_pool(area, m)
	return _hero_hp(target) < before


func land(area: DemonArea, m: DemonBossMove, power: float = 1.0) -> bool:
	var bled := super(area, m, power)
	_feel_blow(m, bled)
	return bled


func _feel_blow(m: DemonBossMove, met: bool) -> void:
	feel.play(m.id, met)


## Her blows have sounds of their own, and BroodFeel shakes the camera.
func _sound_blow() -> void:
	pass


func _pose_through(m: DemonBossMove) -> void:
	beat(0.0, func() -> void: take_pose(m.pose, m.windup))
	beat(m.windup, show_blow)
	hold(m.windup + m.recover)


## Eggs are thrown one after another, come down on marked ground and stay there. The clutch at the end is a ring: fire
## runs from each egg to the next once they all lie.
func _drop_eggs(m: DemonBossMove, spots: Array[Vector3]) -> void:
	var is_clutch := m.id == CLUTCH
	_stay = m.gap * maxi(0, spots.size() - 1)
	_pose_through(m)
	hold(m.windup + _stay + m.recover)
	beat(0.0, func() -> void:
		say(&"clutch_windup" if is_clutch else &"nest_open")
		_body.light_up("Rim", 1.4 if is_clutch else 1.0, m.windup * 0.8)
		AbyssSparks.gather(get_parent(), _body.mark("NestMark").global_position, 2.4, m.windup, 14, look_of_fx())
		if is_clutch and not spots.is_empty():
			_warn_ring(spots, m))
	for i in spots.size():
		beat(maxf(0.0, m.windup + m.gap * i - TOSS_TIME), func() -> void: _toss_egg(i, spots[i]))
	var laid: Array[Node3D] = []
	_strike_all(0.0, m,
			func() -> Array: return spots.map(func(spot: Vector3) -> DemonArea: return DemonArea.circle(spot, m.size)),
			func(areas: Array[DemonArea]) -> void:
				for area in areas:
					_lay_egg(area.origin)
					laid.append(eggs().back()),
			m.gap)
	beat(m.windup + _stay + 0.12, func() -> void:
		_body.light_up("Rim", 0.0)
		if is_clutch:
			_link_eggs(laid))


## A portal opens beside her as she roars, then the whelps come out of it one by one. She stays up for as long.
func _call_brood(m: DemonBossMove) -> void:
	var side := _facing().cross(Vector3.UP) * (1.0 if _ai_roll() < 0.5 else -1.0)
	var spot := floor_spot(feet() + _facing() * m.size * 0.6 + side * m.size)
	var count := mini(m.count + (1 if _ai_roll() < 0.5 else 0) + notches, egg_room())
	_stay = m.gap * count
	_pose_through(m)
	beat(0.0, func() -> void:
		_portal = PORTAL.instantiate() as BroodPortal
		place(_portal, spot)
		_portal.open(m.windup)
		_body.light_up("Rim", 1.2, m.windup * 0.7)
		_body.open_brood(true)
		say(&"call_roar")
		say(&"portal_open", spot)
		_shown.append(BroodRibbon.along(get_parent(), _way_down(spot), look_of_fx(), 0.6, 0.15).as_line().timed(m.windup * 0.8, 0.2, 0.4)))
	# Her roar, at the top of her rise.
	beat(m.windup * 0.75, func() -> void: feel.play(m.id))
	for i in count:
		var comes := m.windup + m.gap * i
		beat(maxf(0.0, comes - BroodPortal.SWELL_TIME), func() -> void:
			if is_instance_valid(_portal):
				_portal.pulse())
		beat(comes, func() -> void:
			say(&"whelp_out", spot)
			_adopt(raise(WHELP, spot + Vector3.RIGHT.rotated(Vector3.UP, TAU * i / count))))
	beat(m.windup + m.gap * count, func() -> void:
		_body.light_up("Rim", 0.0)
		_body.open_brood(false)
		say(&"portal_close", spot)
		_close_portal())
	hold(m.windup + m.gap * count + m.recover)


## From the lip of her nest down to the ground and along it to a spot.
func _way_down(spot: Vector3) -> PackedVector3Array:
	var from := _body.mark("NestMark").global_position + ((spot - feet()) * Vector3(1.0, 0.0, 1.0)).normalized() * 1.7
	var points := PackedVector3Array()
	for i in 11:
		var t := i / 10.0
		var at := from.lerp(spot, t)
		at.y = lerpf(from.y, 0.1, 1.0 - pow(1.0 - t, 3.0))
		points.append(at)
	return points


func _close_portal() -> void:
	if is_instance_valid(_portal):
		_portal.close()
	_portal = null


## Her wings come round a whelp: nothing hurts it for m.duration. They stay there meanwhile, she does not.
func _cover(m: DemonBossMove) -> void:
	_pose_through(m)
	var whelp := _whelp_to_cover(m)
	if whelp == null:
		return
	beat(0.0, func() -> void:
		say(&"cover_windup")
		_body.light_up("Veins", 1.1, m.windup * 0.8, GUARD_LOOK)
		_ring_round(whelp, 1.2, shelter_material, m.windup))
	beat(m.windup * 0.45, func() -> void: _reach_over(whelp, m.windup * 0.55 + m.duration))
	beat(m.windup, func() -> void:
		_drop_mark()
		if not is_instance_valid(whelp) or whelp.is_dead:
			_body.light_up("Veins", 0.0)
			return
		whelp.guard(m.duration)
		_body.cover(whelp, m.duration)
		_body.light_up("Veins", 0.55, 0.0, GUARD_LOOK)
		AbyssFlash.light(get_parent(), whelp.global_position + Vector3.UP, GUARD_LOOK, 6.0, 2.0, 0.35)
		say(&"ward_up", whelp.global_position)
		# What she shows outlives the move: the cover does.
		_shown.clear())


## Fire out of every egg that still stands. It wakes in one after another while she holds her breath.
func _burn_nests(m: DemonBossMove) -> void:
	_pose_through(m)
	beat(0.0, func() -> void:
		say(&"kindle_windup")
		_gather("Mouth", m.windup, 1.3)
		_body.light_up("Maw", 1.0)
		_body.light_up("Rim", 1.0, m.windup)
		var laid := eggs()
		for i in laid.size():
			laid[i].kindle(m.windup * lerpf(0.35, 0.9, float(i) / maxi(1, laid.size()))))
	_strike_all(0.0, m,
			func() -> Array:
				return eggs().map(func(egg: DragonEgg) -> DemonArea:
					return DemonArea.circle(egg.global_position * Vector3(1.0, 0.0, 1.0), m.size)),
			func(_areas: Array[DemonArea]) -> void:
				_put_out()
				for egg in eggs():
					egg.scorch(m.pool_seconds))


## She goes for a demon of the wave and eats it, unless it is killed or gets away first.
func _feed(m: DemonBossMove) -> void:
	_pose_through(m)
	var prey := _prey(m)
	if prey == null:
		return
	beat(0.0, func() -> void:
		face(prey.global_position)
		say(&"devour_windup")
		_body.light_up("Maw", 1.2, m.windup, FEED_LOOK)
		_ring_round(prey, 1.3, prey_material, m.windup)
		_thread(prey, _body.mark("Throat"), FEED_LOOK, m.windup + 0.1, 0.3))
	slide(0.0, m.windup, func() -> Vector3:
		return feet() + _facing() * clear_way(_facing(), maxf(0.0, _flat_distance_to(prey) - 3.6)))
	beat(m.windup, func() -> void:
		_drop_mark()
		if not is_instance_valid(prey) or prey.is_dead or _flat_distance_to(prey) > brood().bite_reach:
			_put_out()
			return
		var at := prey.global_position * Vector3(1.0, 0.0, 1.0)
		DemonImpact.play(get_parent(), DemonArea.circle(at, 1.2), FEED_LOOK, 0.8)
		AbyssSparks.gather(get_parent(), _body.mark("Mouth").global_position, 2.6, 0.45, 18, FEED_LOOK)
		AbyssSparks.throw(get_parent(), AbyssSparks.Kind.CHIP, at + Vector3.UP, Vector3.UP, 8, FEED_LOOK, 6.0, 60.0, 0.4)
		say(&"bite")
		feel.play(m.id, true)
		prey.cull(&"EATEN")
		for whelp in whelps():
			whelp.health.heal(maxi(1, roundi(whelp.health.max_hp * brood().feed_heal)))
		beat(move_time + 0.4, _feed_brood))
	hold(m.windup + 0.4 + THREAD_TIME)


func _ring_round(unit: Node3D, metres: float, look: Material, seconds: float) -> void:
	_mark = MARK.instantiate() as BroodMark
	place(_mark, unit.global_position)
	_mark.follow(unit, metres, look, seconds)


func _drop_mark() -> void:
	if is_instance_valid(_mark):
		_mark.queue_free()
	_mark = null


## One lap in the air round the place the commander stands on, fire falling in pairs from her and from the whelps in her wake.
func _circle(m: DemonBossMove, target: Node3D) -> void:
	var landing := m.windup + m.duration
	_fly_centre = aim_point(target)
	_fly_radius = m.size
	var out := feet() - _fly_centre
	_fly_angle = atan2(out.z, out.x)
	_fly_turn = TAU / maxf(m.duration, 0.1) * (1.0 if _ai_roll() < 0.5 else -1.0)
	beat(0.0, func() -> void:
		take_pose(m.pose, m.windup)
		say(&"take_off"))
	# Crouched first; she leaves the ground with the beat of her wings.
	beat(m.windup * 0.6, func() -> void:
		lift = brood().flight_height
		feel.play(&"take_off")
		_raise_dust(1.0))
	slide(0.0, m.windup, func() -> Vector3: return _lap_point(_fly_angle))
	beat(m.windup, func() -> void:
		show_blow()
		voice.wind(true)
		_flying = true)
	var drops := floori((m.duration - m.windup) / m.gap)
	for i in drops:
		var comes := m.gap * (floori(i * 0.5) * 2.0 + (i % 2) * PAIR)
		_strike_all(m.windup + comes, m, func() -> Array: return _drop_areas(i))
		beat(m.windup * 2.0 + comes - DROP_TIME, _drop_fire)
	var steps := maxi(1, roundi(m.duration / m.gap))
	for i in steps:
		beat(m.windup + m.duration * i / steps, func() -> void: _trail_fire(m.duration / steps))
	beat(landing, _come_down)
	beat(landing + 0.4, func() -> void:
		say(&"land")
		_raise_dust(1.4)
		feel.play(&"land"))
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
	# A step is too short to face: she looks a stretch ahead along her circle.
	face(feet() + Vector3(-sin(_fly_angle), 0.0, cos(_fly_angle)) * signf(_fly_turn))
	var at := feet().move_toward(goal, absf(_fly_turn) * _fly_radius * CATCH_UP * delta)
	global_position = Vector3(at.x, global_position.y, at.z)
	var young := whelps()
	for i in young.size():
		# None of them keeps exactly to the line.
		var stray := 0.9 * sin(move_time * 2.1 + i * 2.4)
		var place_of := _lap_point(_fly_angle - signf(_fly_turn) * brood().wake_gap * (i + 1) / _fly_radius)
		young[i].trail(floor_spot(place_of + (place_of - _fly_centre).normalized() * stray))


func _come_down() -> void:
	lift = 0.0
	if not _flying:
		return
	_flying = false
	voice.wind(false)
	var at := floor_spot(feet())
	global_position = Vector3(at.x, global_position.y, at.z)


func _on_cut(_cut: DemonBossMove) -> void:
	_come_down()
	_drop_mark()
	if is_instance_valid(_portal):
		_portal.queue_free()
	_portal = null
	for picture: Variant in _shown:
		if is_instance_valid(picture):
			(picture as Node).queue_free()
	_shown.clear()
	voice.let_go()
	feel.let_go()
	if _body != null:
		_body.let_go()
		_body.open_brood(false)


func _after_move(_done: DemonBossMove) -> void:
	_shown.clear()
	_put_out()
#endregion


#region What she shows
func show_windup(m: DemonBossMove, _area: DemonArea) -> void:
	match m.id:
		&"claw":
			say(&"claw_windup")
			_gather("ArmR", m.windup, 1.0)
			_body.light_up("Claws", 1.3, m.windup * 0.8)
		&"tail_lash":
			say(&"tail_windup")
			_gather("Tail", m.windup, 1.3)
			_body.light_up("Spines", 1.2, m.windup * 0.75)
			beat(move_time + m.windup * 0.78, func() -> void: say(&"tail_swing"))
		&"mother_breath":
			say(&"breath_windup")
			_gather("Mouth", m.windup, 1.7, 24)
			_body.light_up("Maw", 1.4, m.windup * 0.6)
			beat(move_time + m.windup * 0.4, func() -> void:
				for side: float in [-1.0, 1.0]:
					AbyssSparks.throw(get_parent(), AbyssSparks.Kind.SMOKE, _body.mark("Throat").global_position, _facing().cross(Vector3.UP) * side + Vector3.UP, 4, look_of_fx(), 2.5, 25.0, 0.2))


func show_hit(m: DemonBossMove, area: DemonArea) -> void:
	beat(move_time + 0.25, _put_out)
	match m.id:
		&"claw":
			_rake(area)
		&"tail_lash":
			_lash(area)
		&"mother_breath":
			_breathe(area)


## What the ground does under a blow of hers. The impact covers just what was hit; the rest has the shape of the move.
func burst(area: DemonArea) -> void:
	var strength := move.strength if move != null else 1.0
	DemonImpact.play(get_parent(), area, look_of_fx(), strength)
	if move == null:
		return
	match move.id:
		&"lay_eggs", CLUTCH:
			AbyssRupture.burst(get_parent(), area.origin, area.reach, 5, look_of_fx(), 0.5).with_stones(3, 4).smoulder(1.6)
			say(&"egg_land", area.origin)
		&"nest_fire":
			_blaze(area)
		&"menace_flight":
			BroodFire.rise(get_parent(), area.origin, 1.5, area.reach * 0.45, look_of_fx(), 0.45)
			say(&"drop_land", area.origin)


func lay_pool(area: DemonArea, m: DemonBossMove, seconds: float = -1.0) -> DemonPool:
	var pool := super(area, m, seconds)
	var burns := seconds if seconds >= 0.0 else m.pool_seconds
	BroodFlames.over(pool, area, burns, look_of_fx(), 2.0 if m.id != &"menace_flight" else 1.5, BREATH_TIME if m.id == &"mother_breath" else 0.2)
	voice.burn(pool)
	return pool


## Three claw marks torn open ahead of her, one a moment after another: they come down with the paw, bend the way it goes
## round, and fire springs up along them.
func _rake(area: DemonArea) -> void:
	say(&"claw_impact")
	var right := area.way.cross(Vector3.UP)
	var spikes := PackedVector3Array()
	for i in RAKES.size():
		var rake := RAKES[i]
		var from := area.origin + area.way * CLAW_FROM - right * rake.x
		# A little over, for what it loses in the bend.
		var reach := (area.reach * rake.z - CLAW_FROM) * 1.15
		var points := PackedVector3Array()
		var thin := PackedVector3Array()
		var at := from
		for k in 15:
			var t := k / 14.0
			var way := area.way.rotated(Vector3.UP, deg_to_rad(rake.y + RAKE_BEND * (t - 0.35)))
			at += way * reach / 14.0 * float(k > 0)
			var high := RAKE_FALL * pow(maxf(0.0, 1.0 - t / 0.35), 2.0)
			points.append(at + Vector3.UP * (0.08 + high))
			thin.append(at + way.cross(Vector3.UP) * (0.75 - 0.35 * t) + Vector3.UP * (0.2 + high * 1.1))
			if k in [6, 9, 12]:
				spikes.append(at)
		var late := 0.028 * i
		BroodRibbon.along(get_parent(), points, look_of_fx(), rake.w, 0.45, 0.24).timed(0.1, 0.12, 0.42).after(late).with_flames(8, 1.9)
		BroodRibbon.along(get_parent(), thin, look_of_fx(), 0.3, 0.1).timed(0.08, 0.04, 0.26).after(late + 0.03)
		AbyssScar.line(get_parent(), points[5] * Vector3(1.0, 0.0, 1.0), ((points[14] - points[5]) * Vector3(1.0, 0.0, 1.0)).normalized(), reach * 0.62, look_of_fx(), rake.w * 0.5, 0.1).smoulder(1.5)
	AbyssRupture.loose(get_parent(), spikes, area.way, look_of_fx(), 0.7).with_stones(0, 6, area.way).with_crystals(9, area.way * 0.5, 1.1).with_embers(12)
	AbyssFlash.light(get_parent(), area.origin + area.way * 4.0 + Vector3.UP, look_of_fx(), 7.0, 2.5, 0.2)
	BroodGlow.flash(get_parent(), area.origin + area.way * 4.5 + Vector3.UP, 6.5, look_of_fx(), 0.28, 0.8)
	AbyssSparks.throw(get_parent(), AbyssSparks.Kind.SMOKE, area.origin + area.way * 5.0 + Vector3.UP * 0.4, area.way + Vector3.UP, 7, look_of_fx(), 4.0, 50.0, 1.6)


## One thick stroke of fire round the way her club goes, thorns up behind it and air pushed out ahead of it.
func _lash(area: DemonArea) -> void:
	say(&"tail_impact")
	var middle := area.origin + Vector3.UP * 0.35
	# The club draws the outer line; the thorns along the tail draw the thinner ones inside it, each a little behind.
	BroodRibbon.arc(get_parent(), middle, area.way, area.reach * 0.92, -area.arc_deg, look_of_fx(), 3.6, 0.8).timed(0.2, 0.06, 0.5).with_flames(24, 2.9)
	BroodRibbon.arc(get_parent(), middle + Vector3.UP * 0.35, area.way, area.reach * 0.66, -area.arc_deg * 0.86, look_of_fx(), 1.2, 0.25).timed(0.19, 0.0, 0.34).after(0.03)
	BroodRibbon.arc(get_parent(), middle + Vector3.UP * 0.5, area.way, area.reach * 0.5, -area.arc_deg * 0.7, look_of_fx(), 0.6, 0.15).timed(0.17, 0.0, 0.26).after(0.05)
	BroodRibbon.arc(get_parent(), middle, area.way, area.reach, -area.arc_deg * 0.94, look_of_fx(), 2.2, 1.0).as_veil(0.72).timed(0.18, 0.06, 0.34).after(0.05)
	var points := PackedVector3Array()
	for i in 15:
		points.append(area.origin + area.way.rotated(Vector3.UP, deg_to_rad(area.arc_deg) * (i / 14.0 - 0.5) * 0.92) * area.reach * 0.86)
	AbyssRupture.loose(get_parent(), points, area.way, look_of_fx(), 1.0).with_stones(0, 12, area.way).with_crystals(15, area.way * 0.4, 1.25).with_embers(16, 4)
	AbyssScar.arc(get_parent(), area.origin, area.way, area.reach * 0.8, -area.arc_deg * 0.9, look_of_fx(), 1.4, 0.2).smoulder(1.8)
	AbyssFlash.light(get_parent(), area.origin + area.way * 4.0 + Vector3.UP, look_of_fx(), 9.0, 3.0, 0.25)
	for i in 5:
		var at := area.origin + area.way.rotated(Vector3.UP, deg_to_rad(area.arc_deg) * (0.42 - 0.21 * i)) * area.reach * 0.85
		beat(move_time + 0.045 * i, func() -> void:
			BroodGlow.flash(get_parent(), at + Vector3.UP * 0.8, 4.5, look_of_fx(), 0.3, 0.6)
			AbyssSparks.throw(get_parent(), AbyssSparks.Kind.SMOKE, at + Vector3.UP * 0.4, Vector3.UP, 3, look_of_fx(), 2.5, 60.0, 1.0))


func _breathe(area: DemonArea) -> void:
	say(&"breath_fire")
	_shown.append(BroodBreath.pour(get_parent(), _body.mark("Mouth"), area, look_of_fx(), BREATH_TIME))
	AbyssFlash.light(get_parent(), area.origin + area.way * area.reach * 0.5 + Vector3.UP * 2.0, look_of_fx(), 13.0, 3.5, BREATH_TIME)
	# The ground breaks once the stream is over it: before that its cracks would shine through the fire.
	beat(move_time + BREATH_TIME, func() -> void:
		AbyssRupture.burst(get_parent(), area.origin + area.way * 4.5, area.reach - 5.0, 5, look_of_fx(), 0.55, area.way, area.arc_deg * 0.8).smoulder(1.8))
	# Fire stands up where it beats on the ground, further out as it goes on.
	for i in 6:
		beat(move_time + 0.1 + 0.07 * i, func() -> void:
			var way := area.way.rotated(Vector3.UP, deg_to_rad(area.arc_deg) * 0.36 * (1.0 if i % 2 == 0 else -1.0) * (0.35 + 0.13 * i))
			BroodFire.rise(get_parent(), area.origin + way * area.reach * (0.45 + 0.08 * i), 1.3 + 0.12 * i, 0.55, look_of_fx(), 0.5))


## A pillar out of an egg that burns, no two alike, thrown wide at its foot.
func _blaze(area: DemonArea) -> void:
	var nth := randf()
	say(&"nest_blast", area.origin, lerpf(0.92, 1.1, nth))
	BroodFire.rise(get_parent(), area.origin, lerpf(4.4, 6.2, nth), lerpf(0.7, 1.0, 1.0 - nth), look_of_fx(), lerpf(0.65, 0.9, nth))
	# Fire winds up round the egg and closes over it.
	var wound := PackedVector3Array()
	for i in 25:
		var t := i / 24.0
		wound.append(area.origin + Vector3.BACK.rotated(Vector3.UP, TAU * (nth + t * 1.7)) * lerpf(area.reach * 0.72, 0.35, pow(t, 0.8)) + Vector3.UP * (0.15 + 4.3 * pow(t, 1.3)))
	BroodRibbon.along(get_parent(), wound, look_of_fx(), 1.0, 0.3, 0.2).timed(0.34, 0.02, 0.4)
	for i in 5:
		var out := Vector3.BACK.rotated(Vector3.UP, TAU * (i + nth) / 5.0)
		BroodFire.rise(get_parent(), area.origin + out * area.reach * 0.62, lerpf(1.0, 1.7, fposmod(nth * 7.0 + i * 0.37, 1.0)), 0.45, look_of_fx(), 0.5)
	AbyssRupture.burst(get_parent(), area.origin, area.reach, 6, look_of_fx(), 0.6).with_crystals(7, Vector3.ZERO, 0.9).smoulder(1.6)
	AbyssFlash.light(get_parent(), area.origin + Vector3.UP * 1.5, look_of_fx(), 6.0, 2.5, 0.35)


func _gather(at: String, seconds: float, metres: float, streaks: int = 14) -> void:
	_shown.append(BroodOrb.gather(_body.mark(at), seconds, look_of_fx(), metres, Vector3.ZERO, streaks))


func _put_out() -> void:
	if _body == null:
		return
	for part in BroodQueenModel.LIGHTS:
		if part != "Veins" or not _body.is_covering():
			_body.light_up(part, 0.0)


func _toss_egg(index: int, spot: Vector3) -> void:
	var egg := TOSS.new()
	get_parent().add_child(egg)
	egg.fly(_body.egg_place(index), spot, TOSS_TIME, 2.6 + 0.5 * (index % 3))
	_body.throw_egg(index)
	AbyssSparks.throw(get_parent(), AbyssSparks.Kind.EMBER, _body.egg_place(index), Vector3.UP, 6, look_of_fx(), 5.0, 35.0, 0.2)
	say(&"egg_throw", feet(), 1.0 + 0.05 * index)
	_shown.append(egg)


## A thin ring wider than where the last clutch comes down, for as long as it winds up.
func _warn_ring(spots: Array[Vector3], m: DemonBossMove) -> void:
	var middle := Vector3.ZERO
	for spot in spots:
		middle += spot / spots.size()
	_shown.append(BroodRibbon.arc(get_parent(), middle + Vector3.UP * 0.05, _facing(), brood().clutch_radius + m.size + 0.7, 360.0, look_of_fx(), 0.5, 0.06, 0.9).as_line()
			.timed(m.windup * 0.75, m.windup * 0.25 + m.gap * spots.size(), 0.5))


## Fire from each egg of the ring to the next, for as long as both stand.
func _link_eggs(laid: Array[Node3D]) -> void:
	say(&"clutch_link")
	feel.play(&"clutch_link")
	if laid.size() < 3:
		return
	for i in laid.size():
		var a := laid[i]
		var b := laid[(i + 1) % laid.size()]
		if not is_instance_valid(a) or not is_instance_valid(b) or a.global_position.distance_to(b.global_position) > brood().clutch_radius * 1.6:
			continue
		var on := (b.global_position - a.global_position).normalized()
		var points := PackedVector3Array()
		for k in 9:
			points.append(a.global_position.lerp(b.global_position, k / 8.0) * Vector3(1.0, 0.0, 1.0) + on * lerpf(0.9, -0.9, k / 8.0) + Vector3.UP * 0.05
					+ on.cross(Vector3.UP) * 0.16 * sin(k * 2.2))
		BroodRibbon.along(get_parent(), points, look_of_fx(), 0.6, 0.14, 0.5, 0.35).timed(0.25, 0.0, 0.4).after(0.05 * i).held_by([a, b] as Array[Node3D])


## The cover runs down from both her wings and holds as long as it does.
func _reach_over(whelp: DragonWhelp, seconds: float) -> void:
	if not is_instance_valid(whelp):
		return
	for wing: String in ["WingL", "WingR"]:
		_thread(_body.mark(wing), whelp, GUARD_LOOK, seconds, 0.17)


## What she ate goes from her mouth to every whelp, which lights up as it gets there.
func _feed_brood() -> void:
	_put_out()
	if whelps().is_empty():
		return
	say(&"feed")
	for whelp in whelps():
		_thread(_body.mark("Mouth"), whelp, FEED_LOOK, THREAD_TIME, 0.2)
		_shown.append(BroodOrb.gather(whelp, 0.5, FEED_LOOK, 0.9, Vector3.UP * 1.1, 6))


func _thread(from: Node3D, to: Node3D, look: DemonFxLook, seconds: float, width: float) -> void:
	if from == null or to == null or not is_instance_valid(to):
		return
	var beam := DemonBeam.link(get_parent(), from, to, look, seconds, width).wind(STREAM, look)
	var from_unit := from is Enemy
	var to_unit := to is Enemy
	beam.set_lifts(Vector3.UP * float(from_unit), Vector3.UP * float(to_unit))
	_shown.append(beam)


## Fire lets go of her and of the whelp behind her toward the marks that are about to be hit.
func _drop_fire() -> void:
	say(&"drop_fall")
	for area in _marks:
		var from := Vector3(area.origin.x, _body.mark("Belly").global_position.y if area.reach >= brood().drop_radius else 1.6, area.origin.z)
		_shown.append(BroodOrb.drop(get_parent(), from, area.origin, DROP_TIME, look_of_fx(), area.reach * 0.75))


## Short stretches of fire along her lap, with gaps between them, and embers that rain from them.
func _trail_fire(seconds: float) -> void:
	var stretch := _fly_turn * seconds
	var middle := _fly_angle + stretch * 0.4
	var way := Vector3(cos(middle), 0.0, sin(middle))
	var height := brood().flight_height * 0.62
	_shown.append(BroodRibbon.arc(get_parent(), _fly_centre + Vector3.UP * height, way, _fly_radius, rad_to_deg(stretch) * 0.62, look_of_fx(), 0.9, 0.18).timed(seconds * 0.6, 0.05, 0.5).with_flames(5, 1.3))
	AbyssSparks.throw(get_parent(), AbyssSparks.Kind.CHIP, _body.mark("Tail").global_position, Vector3.DOWN, 6, look_of_fx(), 2.0, 60.0, 0.5)


func _raise_dust(weight: float) -> void:
	AbyssRupture.burst(get_parent(), feet(), 3.0 * weight, 6, look_of_fx(), 0.6 * weight).with_stones(2, 6)
	AbyssSparks.throw(get_parent(), AbyssSparks.Kind.SMOKE, feet() + Vector3.UP * 0.3, Vector3.UP, 8, look_of_fx(), 4.0, 85.0, 1.8 * weight)


## She does not cave in like the lesser demons: see BroodQueenDeath.
func _play_death_anim() -> void:
	voice.fall(get_parent())
	feel.play(&"killed", true)
	if _body == null or not is_inside_tree():
		super()
		return
	BroodQueenDeath.begin(self).over.connect(queue_free)
#endregion
