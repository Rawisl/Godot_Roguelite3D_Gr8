class_name DemonLord
extends DemonBoss
## The last boss of the dark point. Three fights in one:
## - the lord in black armour: slow, heavy blows of a greatsword, a chain that drags the commander in, a ring of fire
##   with one way out
## - the rite: it stands on one open spot and calls (LordRitual); each shade comes once a round, and its Dark Seals
##   call that many of them again
## - the true body: no armour, wings, dashes and leaps close to the ground, and the moves of the first stage in a row
## What a move puts down only for itself goes through lend() and is gone with the move, cut short or not.

const SHADES: Array[StringName] = [&"shade_black", &"shade_shadow", &"shade_chained", &"shade_brood"]
const ARMOUR_MOVES: Array[StringName] = [&"great_cleave", &"wide_sweep", &"armour_stomp", &"lord_chain", &"throne_of_fire"]
## What the lord's chain leaves out against the barrier.
const HERO_ONLY: Array[StringName] = [&"lord_chain", &"throne_of_fire"]
const PILLAR_GROUP := &"stone_pillar"
const CAST_BAR := preload("res://entities/enemy/demon/demon_cast_bar.tscn")
const LordDeath := preload("res://entities/enemy/demon/boss/demon_lord/lord_death.gd")
const LINKS := preload("res://entities/enemy/demon/boss/demon_lord/lord_links.tscn")
const SHADOW := preload("res://entities/enemy/demon/boss/demon_lord/lord_shadow.tscn")
const EYE := preload("res://entities/enemy/demon/boss/demon_lord/lord_eye.tscn")
## Parts a blow that runs along a strip is hit in.
const STRIP_PARTS := 5
const CAST_BAR_HEIGHT := 4.6
## The shortest dash worth making, metres.
const LEAST_GLIDE := 5.0
## Metres the lord hovers while it slides to its rite.
const RITE_LIFT := 0.8
## Metres the commander keeps from the lord when the chain has pulled it in.
const PULL_ROOM := 2.6
const ParryRipple := preload("res://entities/enemy/demon/boss/abyss_duelist/parry_ripple.gd")
## How thick the look of the eye is, and the seconds before it opens it has found whom it looks at.
const GAZE_WIDTH := 0.3
const LOCK_LEAD := 0.8

var ritual := LordRitual.new(self)
var fx := LordFx.new(self)
var voice := DemonLordSfx.new()
var feel: LordFeel
## Where the rite is held, once it has begun.
var rite := Vector3.INF
## Shades still to come before the round is over.
var shades_left: Array[StringName] = SHADES.duplicate()

## Called every tick of the running move, with its game seconds.
var _each_tick := Callable()
var _lent: Array[Node] = []
var _seals_round := false
var _cast_bar: DemonCastBar
var _cast_from := 0.0
var _cast_time := 0.0
## Its collision layer and mask while it is off the ground, null when it stands.
var _ground_layers: Variant = null
## Effects that let go when the move is over or cut: lights on its parts and threads.
var _kept: Array[Node] = []
## Blows of its chain still to come: the last lands harder.
var _chain_left := 0
## Landings of the black apocalypse still to come.
var _landings_left := 0
var _model: DemonLordModel


func _ready() -> void:
	_model = find_child("DemonLordModel", true, false) as DemonLordModel
	super()
	add_child(voice)
	voice.listen_to(self)
	feel = LordFeel.new(self, own().feel)
	add_child(feel)
	_model.wings_out.connect(func() -> void:
		fx.wings_are_out()
		feel.strike(&"wings_out", global_position)
		sound(&"wings_out", global_position))


func own() -> DemonLordData:
	var numbers := data as DemonLordData
	return numbers if numbers != null else DemonLordData.new()


#region Choice
func _may_use(m: DemonBossMove, gap: float) -> bool:
	if not super(m, gap):
		return false
	if SHADES.has(m.id):
		return shades_left.has(m.id)
	match m.id:
		&"open_gates":
			return ritual.may_open_gates(m)
		&"soul_drain":
			return ritual.has_spots()
		&"wing_glide":
			return clear_way(_way_to(_target), m.size) >= LEAST_GLIDE
		&"abyss_eye":
			return has_cover_near(_target, m.windup)
	return true


## A pillar the commander can be behind before the eye opens.
func has_cover_near(who: Node3D, seconds: float) -> bool:
	var run: float = who.call(&"get_move_speed") * seconds
	for node in get_tree().get_nodes_in_group(PILLAR_GROUP):
		if _flat_length((node as Node3D).global_position - who.global_position) <= run:
			return true
	return false


## One shade fewer in the round. Once the four have come the Dark Seals call some of them again, then a new round
## begins.
func count_shade(id: StringName) -> void:
	shades_left.erase(id)
	if not shades_left.is_empty():
		return
	_seals_round = not _seals_round
	if _seals_round:
		for i in mini(notches, own().notch_cap):
			shades_left.append(SHADES[roll_index(SHADES.size())])
	if shades_left.is_empty():
		_seals_round = false
		shades_left.assign(SHADES)


func _on_stage(_new_stage: int) -> void:
	if stage < 3:
		feel.strike(&"armour_burst", global_position)
		fx.armour_goes()
		sound(&"armour_burst", global_position)
		return
	feel.strike(&"body_opens", global_position)
	fx.body_opens()
	sound(&"body_opens", global_position)


## Its armour is broken: it is bent double under it until the plates go.
func _start_armor_break_transition() -> void:
	if phase_broken:
		return
	super()
	_model.strain(_transition_timer)
	fx.armour_cracks(_transition_timer)
	feel.strike(&"armour_crack", global_position)


## It does not walk after the commander while it holds the rite.
func _walk_to(target: Node3D) -> void:
	if stage == 2 and rite != Vector3.INF and _is_hero(target):
		_turn_toward_target(get_physics_process_delta_time())
		return
	super(target)
#endregion


#region Moves
func perform(m: DemonBossMove, target: Node3D) -> void:
	if SHADES.has(m.id):
		count_shade(m.id)
	if ritual.perform(m, target):
		return
	match m.id:
		&"wing_glide": _glide(m, target)
		&"pounce": _pounce(m)
		&"lord_combo": _combo(m, target)
		&"abyss_eye": _open_eye(m)
		&"black_apocalypse": _ruin(m)
		_:
			lay_armour_move(0.0, m, target, PI)


## A move of the first stage, from `start` on. gap_spread is how far to either side of the target the way out of the
## fire may lie, in radians.
func lay_armour_move(start: float, m: DemonBossMove, target: Node3D, gap_spread: float) -> void:
	match m.id:
		&"lord_chain":
			strike(start, m, func() -> DemonArea: return _chain_ground(m, target), func(area: DemonArea, bled: bool) -> void:
				_show_chain(area, hero() if bled else null))
		&"throne_of_fire":
			strike(start, m, func() -> DemonArea: return _throne_ground(m, target, gap_spread))
		_:
			strike(start, m, func() -> DemonArea: return ground_of(m, target))


## As far as the first rock or pillar.
func _chain_ground(m: DemonBossMove, target: Node3D) -> DemonArea:
	var area := ground_of(m, target)
	area.reach = maxf(clear_way(area.way, m.size), 3.0)
	return area


## The chain flies out and drags in whoever it caught, drawn tight; with nobody caught it bites the ground.
func _show_chain(area: DemonArea, caught: Node3D) -> void:
	var links := LINKS.instantiate() as LordLinks
	lend(links, area.origin)
	var goal := area.origin + area.way * area.reach + Vector3.UP * 0.3
	links.colour(look_of_fx()).dragging(look_of_fx())
	links.throw_at(self, Vector3.UP * 2.4 + _facing() * 1.6, goal, caught, PULL_TIME)
	sound(&"chain_throw", global_position)
	if caught == null:
		fx.chain_misses(goal)
	else:
		fx.chain_catches(caught)


## All round it but for one way out, on a side that is open ground.
func _throne_ground(m: DemonBossMove, target: Node3D, gap_spread: float) -> DemonArea:
	if is_instance_valid(target):
		face(target.global_position)
	var out := _facing()
	for i in 6:
		out = _facing().rotated(Vector3.UP, (_ai_roll() * 2.0 - 1.0) * gap_spread)
		if clear_way(out, m.size) >= m.size:
			break
	return DemonArea.cone(feet(), -out, m.size, m.arc_deg)


## Hits the parts of a strip one after the other over some seconds, each body once, and leaves the strip's pool.
func run_strip(start: float, seconds: float, m: DemonBossMove, strip: Array[DemonArea]) -> void:
	var blow: Array[DemonStrike] = []
	for i in STRIP_PARTS:
		beat(start + seconds * (i + 0.5) / STRIP_PARTS, func() -> void:
			if blow.is_empty():
				blow.append(strike_of(m.power))
				blow[0].push = m.push
			var whole := strip[0]
			var part := whole.reach / STRIP_PARTS
			hit_once(DemonArea.line(whole.origin + whole.way * part * i, whole.way, part, whole.width), m, blow[0]))
	beat(start + seconds, func() -> void:
		if m.pool_seconds > 0.0:
			lay_pool(strip[0], m))


## One part of a blow that lasts: hits whoever the blow has not hit yet. True when the commander bled.
func hit_once(area: DemonArea, m: DemonBossMove, blow: DemonStrike) -> bool:
	var who := hero()
	var before := _hero_hp(who)
	blow.spared.append_array(blow.land_in(get_tree(), area))
	burst(area)
	var bled := who != null and _hero_hp(who) < before
	if bled:
		_afflict(who, m)
		feel.strike(m.id, who.global_position)
	return bled


func _glide(m: DemonBossMove, target: Node3D) -> void:
	var strip: Array[DemonArea] = []
	beat(0.0, func() -> void:
		face(aim_point(target))
		strip.append(DemonArea.line(feet(), _facing(), maxf(clear_way(_facing(), m.size), 1.0), m.width))
		mark(strip[0], m.windup)
		take_pose(m.pose, m.windup)
		show_windup(m, strip[0]))
	beat(m.windup, func() -> void:
		_marks.erase(strip[0])
		_leave_ground(RITE_LIFT)
		show_blow()
		fx.take_off(true)
		fx.trail_wings(true)
		fx.fire_behind(strip[0], m.duration, m.pool_seconds, fx.WINGS, 2.0)
		feel.strike(&"wing_dash", global_position)
		sound(&"wing_dash", global_position))
	slide(m.windup, m.duration, func() -> Vector3: return floor_spot(strip[0].origin + strip[0].way * strip[0].reach))
	run_strip(m.windup, m.duration, m, strip)
	beat(m.windup + m.duration, func() -> void:
		_come_down()
		fx.trail_wings(false)
		fx.close_wings())
	hold(m.windup + m.duration + m.recover)


## Its body stays under the leaping model, at the shadow, where the sword reaches it.
func _pounce(m: DemonBossMove) -> void:
	beat(0.0, func() -> void:
		_leave_ground(own().leap_lift)
		take_pose(&"soar", m.duration * 0.4)
		var shadow := SHADOW.instantiate() as Node3D
		lend(shadow, feet())
		fx.take_off(false)
		fx.trail_smoke(true)
		sound(&"leap_air", global_position, 1.5 / m.duration)
		_each_tick = func(delta: float) -> void:
			if move_time < m.duration:
				_drift_to_hero(own().leap_speed * delta)
			shadow.global_position = feet() + Vector3.UP * 0.06
			# It draws in and its rim lights up as the fall comes nearer.
			var share := clampf(move_time / maxf(m.duration, 0.01), 0.0, 1.0)
			var wide := m.size * lerpf(2.0, 1.1, share)
			shadow.scale = Vector3(wide, 1.0, wide)
			ShaderParams.set_param(shadow as MeshInstance3D, &"rim_width", lerpf(0.05, 0.22, share)))
	strike(m.duration, m, func() -> DemonArea:
		fx.trail_smoke(false)
		return DemonArea.circle(feet(), m.size))
	# The model takes a moment to come down.
	beat(m.duration + maxf(m.windup - 0.3, 0.0), func() -> void: lift = 0.0)
	beat(m.duration + m.windup, _come_down)


func _drift_to_hero(step: float) -> void:
	var who := hero()
	if who == null:
		return
	var way := (who.global_position - global_position) * Vector3(1.0, 0.0, 1.0)
	face(who.global_position)
	var spot := floor_spot(feet() + way.limit_length(step))
	global_position = Vector3(spot.x, global_position.y, spot.z)


## Three different moves of the first stage in a row, wound up faster, then a rest that is always as long.
func _combo(m: DemonBossMove, target: Node3D) -> void:
	var pool := ARMOUR_MOVES.duplicate()
	_chain_left = 0
	if not _is_hero(target):
		for id in HERO_ONLY:
			pool.erase(id)
	var start := 0.0
	for i in mini(m.hits, pool.size()):
		var id: StringName = pool.pop_at(roll_index(pool.size()))
		var plain := boss().find_move(id)
		if plain == null:
			continue
		var quick := plain.duplicate() as DemonBossMove
		quick.windup *= own().combo_haste
		quick.recover = own().combo_gap
		quick.pool_seconds *= 0.5
		lay_armour_move(start, quick, target, PI * 0.5)
		start += quick.windup + quick.recover
		_chain_left += 1
	beat(start, func() -> void:
		take_pose(&"kneel", 0.3)
		sound(&"kneel", global_position))
	# Its breath while it rests, and nothing else.
	for i in floori(m.recover):
		beat(start + i + 0.5, func() -> void:
			AbyssSparks.throw(get_parent(), AbyssSparks.Kind.SMOKE, breast() + Vector3.DOWN * 1.2, _facing() + Vector3.UP, 4, look_of_fx(), 1.4, 35.0, 0.4)
			sound(&"breath", global_position))
	hold(start + m.recover)


## Whoever looks at the eye as it opens is stunned; a turned back or a pillar between is safe.
func _open_eye(m: DemonBossMove) -> void:
	var eyes: Array[LordEye] = []
	beat(0.0, func() -> void:
		var eye := EYE.instantiate() as LordEye
		eyes.append(eye)
		lend(eye, feet() + _facing() * eye.ahead)
		eye.open(m.windup)
		_show_gaze(eye, m.windup)
		take_pose(m.pose, m.windup)
		sound(&"eye_windup", global_position, 2.0 / m.windup))
	beat(m.windup * LordEye.TORN_BY, func() -> void: sound(&"eye_open", global_position))
	beat(maxf(m.windup - LOCK_LEAD, 0.0), func() -> void: sound(&"eye_lock", global_position))
	beat(m.windup, func() -> void:
		show_blow()
		_each_tick = Callable()
		var who := hero()
		var caught := who != null and is_seen_by_eye(who)
		eyes[0].shut(caught)
		for thread in _kept:
			if is_instance_valid(thread) and thread is DemonBeam:
				(thread as DemonBeam).snap_off()
		sound(&"eye_hit" if caught else &"eye_close", global_position)
		if caught:
			feel.strike(m.id, who.global_position)
			who.call(&"apply_stun", m.stun))
	hold(m.windup + m.recover)


## A thin thread from the eye to the commander for as long as the eye would catch it: gone once it looks away or stands
## behind a pillar.
func _show_gaze(eye: LordEye, seconds: float) -> void:
	var who := hero()
	if who == null:
		return
	var gaze := DemonBeam.link(eye, eye, who, look_of_fx(), seconds + 1.0, 0.0)
	gaze.wind(preload("res://art/materials/abyss_soft_stream.tres"), fx.MAGIC)
	gaze.set_lifts(Vector3.UP * eye.height, Vector3.UP * 1.2)
	keep(gaze)
	_each_tick = func(_delta: float) -> void:
		gaze.width = GAZE_WIDTH if is_seen_by_eye(who) else 0.0


func is_seen_by_eye(who: Node3D) -> bool:
	var way := (global_position - who.global_position) * Vector3(1.0, 0.0, 1.0)
	if (who.call(&"model_facing") as Vector3).dot(way) <= 0.0:
		return false
	var ray := PhysicsRayQueryParameters3D.create(feet() + Vector3.UP, who.global_position * Vector3(1.0, 0.0, 1.0) + Vector3.UP,
			Tower.SHOT_BLOCKER_LAYER)
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


## Waves of circles over the field with safe ground between them. It comes down after each and stays down a while.
func _ruin(m: DemonBossMove) -> void:
	var landing := own().ruin_landing
	var start := go_to_rite()
	_landings_left = m.hits
	beat(start, func() -> void:
		# All it has is lit at once: the sword, the wings, the heart.
		fx.burn_low(0.6)
		fx.sign_under(look_of_fx(), 22.0, 1.4)
		_model.feed_core(0.7)
		sound(&"ruin_start", global_position))
	for i in m.hits:
		beat(start, func() -> void:
			_leave_ground(own().leap_lift)
			take_pose(&"soar", m.windup * 0.4)
			fx.take_off(false)
			fx.trail_smoke(true)
			show_windup(m, null)
			_lay_ruin(m))
		start += m.windup + own().ruin_stagger * 2.0
		strike(start, landing, func() -> DemonArea: return DemonArea.circle(feet(), landing.size))
		beat(start + maxf(landing.windup - 0.3, 0.0), func() -> void: lift = 0.0)
		beat(start + landing.windup, func() -> void:
			fx.trail_smoke(false)
			_come_down())
		start += landing.windup + landing.recover
	beat(start - landing.recover + 0.8, func() -> void:
		fx.burn_low(0.0)
		fx.power_returns(1.2))
	hold(start)


func _lay_ruin(m: DemonBossMove) -> void:
	var now := move_time
	var blow := strike_of(m.power)
	var spots := ruin_spots(m)
	fx.net(spots, m)
	# The circle on the commander: the net is grown out from it.
	var middle := feet()
	for spot in spots:
		if spot[1] == 0:
			middle = spot[0]
	var layers: Array[Array] = [[], [], []]
	for spot in spots:
		var area := DemonArea.circle(spot[0], m.size)
		layers[spot[1]].append(area)
		var from: float = now + own().ruin_stagger * float(spot[1])
		beat(from, func() -> void: mark(area, m.windup))
		beat(from + m.windup, func() -> void:
			_marks.erase(area)
			hit_once(area, m, blow))
	for ring in 3:
		beat(now + own().ruin_stagger * ring + m.windup, func() -> void:
			var areas: Array[DemonArea] = []
			areas.assign(layers[ring])
			fx.ruin_bursts(areas, middle)
			if not areas.is_empty():
				feel.strike(&"ruin_blast", middle, false))


## [middle, ring] of every circle of a wave: a honeycomb round the commander, turned at random, without what falls
## on rock or on the barrier.
func ruin_spots(m: DemonBossMove) -> Array[Array]:
	var spots: Array[Array] = []
	var who := hero()
	var middle := who.global_position * Vector3(1.0, 0.0, 1.0) if who != null else feet()
	var pace := m.size * 2.0 + own().ruin_lane
	var turn := _ai_roll() * TAU
	for q in range(-2, 3):
		for r in range(-2, 3):
			var ring := maxi(absi(q), maxi(absi(r), absi(q + r)))
			if ring > 2:
				continue
			var at := middle + Vector3(q + r * 0.5, 0.0, r * sqrt(3.0) * 0.5).rotated(Vector3.UP, turn) * pace
			if ring == 0 or _is_open_ground(at, m.size):
				spots.append([at, ring])
	return spots


func _is_open_ground(at: Vector3, room: float) -> bool:
	return _flat_length(floor_spot(at) - at) < 1.0 and barrier_gap(at) > room


## A pull stops short of the lord instead of dragging the commander through it.
func _afflict(who: Node3D, m: DemonBossMove) -> void:
	if m.pull <= 0.0:
		super(who, m)
		return
	var way := minf(m.pull, _flat_distance_to(who) - PULL_ROOM)
	if way > 0.0:
		who.call(&"apply_pull", global_position, way * 2.0 / PULL_TIME, PULL_TIME)
#endregion


#region Effects
func show_windup(m: DemonBossMove, area: DemonArea) -> void:
	fx.windup(m, area)


func show_hit(m: DemonBossMove, area: DemonArea) -> void:
	if m.id == &"ruin_landing":
		_landings_left -= 1
		fx.ruin_lands(_landings_left <= 0)
		return
	fx.hit(m, area)


## The ground answers in show_hit, move by move: no spikes of its own accord.
func burst(_area: DemonArea) -> void:
	pass


## Each blow sounds of its own (LordFx) and is felt by its own weight (LordFeel).
func _sound_blow() -> void:
	pass


func land(area: DemonArea, m: DemonBossMove, power: float = 1.0) -> bool:
	var bled := super(area, m, power)
	var harder := 0
	if move != null and move.id == &"lord_combo":
		_chain_left -= 1
		harder = 1 if _chain_left == 0 else 0
	feel.strike(_beat_of(m), _middle_of(area), bled, harder)
	return bled


func _beat_of(m: DemonBossMove) -> StringName:
	match m.id:
		&"cage_bolt":
			return StringName("cage_bolt_%d" % clampi(fx.bolts_fallen(), 1, 3))
		&"ruin_landing":
			return &"ruin_last" if _landings_left <= 0 else &"ruin_landing"
	return m.id


## Where a blow is felt from: out along a strip or a cone, not at its foot.
static func _middle_of(area: DemonArea) -> Vector3:
	return area.origin if area.shape == DemonArea.Shape.CIRCLE else area.origin + area.way * area.reach * 0.5


func lay_pool(area: DemonArea, m: DemonBossMove, seconds: float = -1.0) -> DemonPool:
	var pool := super(area, m, seconds)
	fx.burn(pool, area, m, seconds if seconds >= 0.0 else m.pool_seconds)
	return pool


## Plays one of its sounds at a place. pace fits a wind-up to a shorter or a longer one.
func sound(cue: StringName, at: Vector3, pace: float = 1.0) -> void:
	voice.play(cue, at, pace)


func model() -> DemonLordModel:
	return _model


## The point before its breast souls are drawn into.
func breast() -> Vector3:
	return global_position + Vector3.UP * (lift + 3.9) + _facing() * 0.9


func ripple(at: Vector3, width: float, look: DemonFxLook) -> void:
	var ring := ParryRipple.new()
	get_parent().add_child(ring)
	ring.play(at, look, width)


## An effect that must let go as the move ends: a thread, or anything with put_out() or stop().
func keep(effect: Node) -> void:
	_kept.append(effect)


## It may outlast its move after all.
func let_be(effect: Node) -> void:
	_kept.erase(effect)


func _drop_charges() -> void:
	super()
	fx.let_go()
	for effect: Variant in _kept:
		if not is_instance_valid(effect):
			continue
		for way: StringName in [&"snap_off", &"put_out", &"stop"]:
			if (effect as Node).has_method(way):
				(effect as Node).call(way)
				break
	_kept.clear()
#endregion


#region Helpers for the moves
## Game seconds until the pose that is being wound up is thrown; INF when none is.
func seconds_to_blow() -> float:
	return _pose_to - move_time if _pose_to > _pose_from else INF


func roll_index(count: int) -> int:
	return mini(int(_ai_roll() * count), count - 1)


func _way_to(who: Node3D) -> Vector3:
	var way := (who.global_position - global_position) * Vector3(1.0, 0.0, 1.0)
	return way.normalized() if way.length_squared() > 0.01 else _facing()


## Metres from a point to the barrier's line; INF without one.
func barrier_gap(at: Vector3) -> float:
	var fortress := get_tree().get_first_node_in_group(&"fortress") as Node3D
	return _flat_length(at - fortress.global_position) - _ring_radius(fortress) if fortress != null else INF


## Puts something down for the running move only.
func lend(thing: Node3D, at: Vector3) -> void:
	place(thing, at)
	_lent.append(thing)


## Ends the running move so many seconds from now, whatever was still to come. What it lent goes at once.
func finish_in(seconds: float) -> void:
	for area in _marks:
		area.unmark()
	_marks.clear()
	_beats.clear()
	_each_tick = Callable()
	_drop_charges()
	_take_back()
	_ends_at = move_time + seconds
	take_pose(&"kneel", 0.3)


## A bar over its head that fills for so many seconds from now.
func show_cast(seconds: float) -> void:
	_close_cast()
	_cast_bar = CAST_BAR.instantiate() as DemonCastBar
	add_child(_cast_bar)
	_cast_bar.position.y = CAST_BAR_HEIGHT
	_cast_from = move_time
	_cast_time = maxf(seconds, 0.01)


func _close_cast() -> void:
	if is_instance_valid(_cast_bar):
		_cast_bar.queue_free()
	_cast_bar = null


## Slides to the spot of the rite as the move begins, a new one when the commander has gone too far from it. Returns
## the seconds that takes.
func go_to_rite() -> float:
	var who := hero()
	if rite == Vector3.INF or (who != null and _flat_length(who.global_position - rite) > own().rite_leash):
		rite = _find_rite(who)
	var way := _flat_length(rite - feet())
	if way < 1.0:
		return 0.0
	var seconds := clampf(way / own().rite_speed, 0.3, 1.6)
	beat(0.0, func() -> void: _leave_ground(RITE_LIFT))
	slide(0.0, seconds, func() -> Vector3: return rite)
	beat(seconds, _come_down)
	return seconds


## Open ground in sight of the commander and well away from the barrier.
func _find_rite(who: Node3D) -> Vector3:
	var middle := who.global_position * Vector3(1.0, 0.0, 1.0) if who != null else feet()
	var turn := _ai_roll() * TAU
	for i in 12:
		var way := Vector3.FORWARD.rotated(Vector3.UP, turn + TAU * i / 12.0)
		var at := middle + way * own().rite_gap
		var spot := floor_spot(at)
		if _flat_length(spot - at) > 0.6 or _to_middle(spot) < own().rite_room:
			continue
		var ray := PhysicsRayQueryParameters3D.create(middle + Vector3.UP, spot + Vector3.UP, Tower.SHOT_BLOCKER_LAYER)
		if get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
			return spot
	var out := feet()
	if _to_middle(out) < own().rite_room:
		out = (out.normalized() if out.length_squared() > 0.01 else Vector3.RIGHT) * own().rite_room
	return floor_spot(out)


func _to_middle(at: Vector3) -> float:
	var fortress := get_tree().get_first_node_in_group(&"fortress") as Node3D
	return _flat_length(at - fortress.global_position) if fortress != null else INF


## The model goes up and no body stands in the commander's way; the sword still reaches it.
func _leave_ground(height: float) -> void:
	lift = height
	if _ground_layers != null:
		return
	_ground_layers = Vector2i(collision_layer, collision_mask)
	collision_layer = 0
	collision_mask = 1


func _come_down() -> void:
	lift = 0.0
	if _ground_layers == null:
		return
	collision_layer = _ground_layers.x
	collision_mask = _ground_layers.y
	_ground_layers = null


func _process(delta: float) -> void:
	fx.tick(delta * TimeManager.arena_scale_for(self))


func _tick_move(delta: float) -> void:
	super(delta)
	if move == null:
		return
	if _each_tick.is_valid():
		_each_tick.call(delta)
	if _cast_bar == null:
		return
	var share := (move_time - _cast_from) / _cast_time
	_cast_bar.show_progress(share)
	if share >= 1.0:
		_close_cast()


func take_damage(damage_input: Variant, p_damage_type: Enums.DamageType = Enums.DamageType.PHYSICAL) -> int:
	var dealt := super(damage_input, p_damage_type)
	var info := damage_input as DamageInfo
	if dealt > 0 and move != null and info != null and info.is_from_commander() and not info.is_dot:
		ritual.on_lord_hit()
	return dealt


## Gives back HP to the core, never past its maximum. The armour does not grow again.
func heal_core(amount: int) -> void:
	if is_dead or current_phase != Enums.BossPhase.EXPOSED:
		return
	current_core_hp = mini(max_core_hp, current_core_hp + amount)
	health.hp = current_core_hp
	health.hp_changed.emit(health.hp, health.max_hp)
	EventBus.boss_hp_changed.emit(current_armor_hp, current_core_hp, _get_phase_name())


func _play_death_anim() -> void:
	voice.fall(get_parent())
	if _model == null or not is_inside_tree():
		super()
		return
	_model.fall()
	LordDeath.new().start(self)


func _after_move(_done: DemonBossMove) -> void:
	_tidy()


func _on_cut(_cut: DemonBossMove) -> void:
	voice.let_go()
	ritual.drop_laid()
	_tidy()


func _tidy() -> void:
	_each_tick = Callable()
	_close_cast()
	_come_down()
	_take_back()
	ritual.forget()


func _take_back() -> void:
	for thing: Variant in _lent:
		remove_thing(thing)
	_lent.clear()


func remove_thing(thing: Variant) -> void:
	if not is_instance_valid(thing):
		return
	if thing is Enemy:
		(thing as Enemy).cull(&"MOVE_OVER")
	else:
		(thing as Node).queue_free()
#endregion
