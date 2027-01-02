class_name LordTrueBody
extends RefCounted
## The last stage of the Demon Lord. Its dashes, its leap and its cuts leave an echo where it stood (LordEcho), which does
## the same blow there once more: the ground that was struck is struck again. Besides them a breath that sweeps half the
## field, outrun only close to it, the black apocalypse, which nothing but its own feet is safe from, and a grasp out of
## the dark that only a dodge at the right moment escapes (LordFinisher).
## All of it is for the commander alone.

const LordGaze := preload("res://entities/enemy/demon/boss/demon_lord/lord_gaze.gd")
const SHADOW := preload("res://entities/enemy/demon/boss/demon_lord/lord_shadow.tscn")
## Metres over the ground it dashes at, and past the commander it goes.
const DASH_LIFT := 0.8
const PAST := 5.0
## Metres a dash goes at the least.
const LEAST_DASH := 5.0
## Metres from its feet its breath starts to burn.
const BREATH_FROM := 1.4
## Seconds after its breath first strikes a pillar until that falls.
const STONE_HOLDS := 0.35
## Metres from the commander its eyes are seen at, flash by flash, and degrees round it between two of them.
const EYES_AT: Array[float] = [11.0, 9.0, 7.5]
const EYES_TURN := 105.0

var lord: DemonLord


func _init(p_lord: DemonLord) -> void:
	lord = p_lord


## Lays out a move of this stage. False when it is not one.
func perform(m: DemonBossMove) -> bool:
	match m.id:
		&"wing_glide": _dashes(m)
		&"pounce": _leap(m)
		&"lord_slashes": _slashes(m)
		&"abyss_breath": _breath(m)
		&"black_apocalypse": _apocalypse(m)
		&"soul_reap": _reap(m)
		_:
			return false
	return true


func _echo(seconds: float) -> LordEcho:
	var echo := LordEcho.new()
	lord.lend(echo, lord.feet())
	echo.take_shape(lord, LordFx.WINGS, seconds)
	lord.sound(&"echo_left", lord.feet())
	return echo


## The same move as its echo does it.
func _faint(m: DemonBossMove) -> DemonBossMove:
	var faint := m.duplicate() as DemonBossMove
	faint.power *= lord.own().echo_power
	faint.push = 0.0
	faint.cue = &"echo"
	return faint


#region Dashes
func _dashes(m: DemonBossMove) -> void:
	var count := maxi(m.hits - lord.roll_index(2), 1)
	var start := 0.0
	var windup := m.windup
	for i in count:
		_dash(start, windup, m)
		start += windup + m.duration + m.gap
		windup = m.windup * lord.own().next_dash
	# The last echo is still to come while it catches its breath.
	lord.hold(start - m.gap + m.recover)


func _dash(start: float, windup: float, m: DemonBossMove) -> void:
	var strip: Array[DemonArea] = []
	var stone: Array[Node3D] = []
	var ghost: Array[LordEcho] = []
	var delay := lord.own().echo_delay
	lord.beat(start, func() -> void:
		var who := lord.hero()
		if who != null:
			lord.face(who.global_position)
		strip.append(dash_strip(m, who, stone))
		lord.mark(strip[0], windup)
		lord.take_pose(m.pose, windup)
		lord.fx.windup(m, strip[0]))
	lord.beat(start + windup, func() -> void:
		lord._marks.erase(strip[0])
		ghost.append(_echo(delay))
		lord._leave_ground(DASH_LIFT)
		lord.show_blow()
		lord.fx.take_off(true)
		lord.fx.trail_wings(true)
		lord.fx.fire_behind(strip[0], m.duration, 0.4, LordFx.WINGS, 1.6)
		lord.feel(&"wing_dash", true, lord.global_position)
		lord.sound(&"wing_dash", lord.global_position)
		# Marked again right away: its echo goes the same way.
		lord.mark(strip[0], delay))
	lord.slide(start + windup, m.duration, func() -> Vector3: return lord.floor_spot(strip[0].origin + strip[0].way * strip[0].reach))
	_run_along(start + windup, strip, m)
	lord.beat(start + windup + m.duration, func() -> void:
		lord._come_down()
		lord.fx.trail_wings(false)
		if not stone.is_empty():
			lord.break_pillar(stone[0], strip[0].way))
	lord.beat(start + windup + delay, func() -> void:
		lord._marks.erase(strip[0])
		ghost[0].slide(strip[0].way * strip[0].reach, m.duration)
		lord.fx.echo_dashes(strip[0])
		lord.sound(&"echo_dash", strip[0].origin + strip[0].way * strip[0].reach * 0.5))
	_run_along(start + windup + delay, strip, _faint(m))
	lord.beat(start + windup + delay + m.duration, func() -> void: ghost[0].let_go())


## At the commander and some way past it, up to rock, or up to a pillar, which is put into stone.
func dash_strip(m: DemonBossMove, who: Node3D, stone: Array[Node3D]) -> DemonArea:
	var strip := lord.armour._charge_strip(m, stone)
	if who == null:
		return strip
	var wanted := maxf(lord._flat_distance_to(who) + PAST, LEAST_DASH)
	if strip.reach > wanted:
		strip.reach = wanted
		stone.clear()
	return strip


## One blow that runs along the strip.
func _run_along(start: float, strip: Array[DemonArea], m: DemonBossMove) -> void:
	var blow: Array[DemonStrike] = []
	lord.along_strip(start, m.duration, func() -> DemonArea: return strip[0], func(piece: DemonArea) -> void:
		if blow.is_empty():
			blow.append(lord.strike_of(m.power))
			blow[0].is_duel = true
			blow[0].push = m.push
		_touch(piece, m, blow[0]))


## Part of a blow that lasts: it strikes the commander once.
func _touch(area: DemonArea, m: DemonBossMove, blow: DemonStrike) -> bool:
	lord.shake_barrier(area, m)
	var who := lord.hero()
	if who == null or blow.spared.has(who):
		return false
	var before := lord._hero_hp(who)
	blow.spared.append_array(blow.land_in(lord.get_tree(), area))
	if lord._hero_hp(who) >= before:
		return false
	lord.feel(m.cue if m.cue != &"" else m.id, true, who.global_position)
	return true
#endregion


#region The leap
## Up, down on the commander, and a ring runs out from there: out of the circle first, then in over the ring. The echo comes
## down on the circle once more.
func _leap(m: DemonBossMove) -> void:
	var own := lord.own()
	var spot: Array[DemonArea] = []
	var ghost: Array[LordEcho] = []
	lord.beat(0.0, func() -> void:
		lord._leave_ground(own.leap_lift)
		# Higher than anything that stands on the floor. _come_down() gives its body back.
		lord.collision_mask = 0
		lord.take_pose(&"soar", m.duration * 0.4)
		var shadow := SHADOW.instantiate() as Node3D
		lord.lend(shadow, lord.feet())
		lord.fx.take_off(false)
		lord.fx.trail_smoke(true)
		lord.sound(&"leap_air", lord.global_position, 1.5 / m.duration)
		lord._each_tick = func(delta: float) -> void: _hunt(delta, m, shadow))
	var land := m.duration + m.windup
	lord.beat(m.duration, func() -> void:
		lord.fx.trail_smoke(false)
		lord.land_on_floor()
		spot.append(DemonArea.circle(lord.feet(), m.size))
		lord.mark(spot[0], m.windup)
		lord.take_pose(m.pose, m.windup)
		lord.fx.windup(m, spot[0]))
	# The model takes a moment to come down.
	lord.beat(land - 0.3, func() -> void: lord.lift = 0.0)
	lord.beat(land, func() -> void:
		lord._each_tick = Callable()
		lord._marks.erase(spot[0])
		lord._come_down()
		lord.strike_hero([spot[0]], m, false)
		lord.fx.hit(m, spot[0]))
	var wave := land + own.leap_wave_after
	var ring: Array[DemonArea] = []
	lord.beat(land + 0.05, func() -> void:
		ring.append(DemonArea.ring(spot[0].origin, m.size, own.leap_wave_reach))
		lord.mark(ring[0], own.leap_wave_after - 0.05))
	lord.beat(wave, func() -> void:
		lord._marks.erase(ring[0])
		var ripple := _faint(m)
		ripple.cue = &"leap_wave"
		lord.strike_hero([ring[0]], ripple, false)
		lord.fx.wave_runs_out(ring[0])
		ghost.append(_echo(own.echo_delay))
		lord.mark(spot[0], own.echo_delay))
	lord.beat(wave + own.echo_delay, func() -> void:
		lord._marks.erase(spot[0])
		ghost[0].let_go()
		lord.strike_hero([spot[0]], _faint(m), false)
		lord.fx.echo_strikes(spot[0]))
	lord.hold(wave + own.echo_delay + m.recover)


## Its shadow goes after the commander, draws in and lights up as the fall comes nearer.
func _hunt(delta: float, m: DemonBossMove, shadow: Node3D) -> void:
	# Nothing holds its body up while it goes over what stands on the floor: it sank through the ground, out of sight and
	# out of reach, and was below it when it had its body back.
	lord.velocity.y = 0.0
	if lord.move_time < m.duration:
		lord._drift_to_hero(lord.own().leap_speed * delta)
	shadow.global_position = lord.feet() + Vector3.UP * 0.06
	var share := clampf(lord.move_time / maxf(m.duration, 0.01), 0.0, 1.0)
	var wide := m.size * lerpf(2.0, 1.1, share)
	shadow.scale = Vector3(wide, 1.0, wide)
	ShaderParams.set_param(shadow as MeshInstance3D, &"rim_width", lerpf(0.05, 0.22, share))
#endregion


#region Cuts
## Cuts near by or far off, told by the fire of its sword: red strikes at its feet, violet all but there. When it is spent
## its echo does the same cuts in the same order where it stood, with less warning, while the lord walks after the commander.
func _slashes(m: DemonBossMove) -> void:
	var order: Array[bool] = []
	for i in m.hits:
		# Never the same three times.
		var is_far := lord._ai_roll() < 0.5
		if i >= 2 and order[i - 1] == order[i - 2]:
			is_far = not order[i - 1]
		order.append(is_far)
	var start := 0.0
	for is_far in order:
		_slash(start, m.windup, m, is_far, [])
		start += m.windup + m.gap
	var ghost: Array[LordEcho] = []
	var quick := m.windup * lord.own().echo_haste
	lord.beat(start, func() -> void:
		ghost.append(_echo(quick))
		var pace := lord.own().move_speed
		lord._each_tick = func(delta: float) -> void: lord._drift_to_hero(pace * delta, lord.own().attack_range))
	var faint := _faint(m)
	for is_far in order:
		_slash(start, quick, faint, is_far, ghost)
		start += quick + m.gap
	lord.beat(start, func() -> void: ghost[0].let_go())
	lord.hold(start + m.recover)


func ground_of_slash(m: DemonBossMove, is_far: bool, at: Vector3) -> DemonArea:
	return DemonArea.ring(at, lord.own().far_slash_from, m.size) if is_far else DemonArea.circle(at, lord.own().near_slash)


func _slash(start: float, windup: float, m: DemonBossMove, is_far: bool, ghost: Array[LordEcho]) -> void:
	var ground: Array[DemonArea] = []
	var colours := LordFx.WINGS if is_far else lord.look_of_fx()
	lord.beat(start, func() -> void:
		ground.append(ground_of_slash(m, is_far, lord.feet() if ghost.is_empty() else lord.floor_spot(ghost[0].global_position)))
		lord.mark(ground[0], windup)
		if not ghost.is_empty():
			ghost[0].wait(windup)
			return
		var who := lord.hero()
		if who != null:
			lord.face(who.global_position)
		lord.take_pose(&"sweep" if is_far else &"plant", windup)
		lord.fx.sword_in(colours, windup)
		lord.sound(&"sword_windup" if is_far else &"plant_windup", lord.feet(), 1.1 / windup))
	lord.beat(start + windup, func() -> void:
		lord._marks.erase(ground[0])
		lord.strike_hero([ground[0]], m, false)
		if ghost.is_empty():
			lord.fx.slash(ground[0], is_far, colours)
			lord.sound(&"sweep_swing" if is_far else &"plant_impact", ground[0].origin)
		else:
			lord.show_rest()
			lord.fx.slash(ground[0], is_far, LordFx.WINGS)
			lord.sound(&"echo_strike", ground[0].origin))
#endregion


#region Breath
## A beam that turns through half a circle, from one side of the commander to the other.
func _breath(m: DemonBossMove) -> void:
	var side := 1.0 if lord._ai_roll() < 0.5 else -1.0
	var ahead: Array[Vector3] = []
	var ground: Array[DemonArea] = []
	var touched: Dictionary[Node3D, float] = {}
	var blow: Array[DemonStrike] = []
	var tips: Array[Node3D] = []
	var turn := deg_to_rad(m.arc_deg)
	lord.beat(0.0, func() -> void:
		var who := lord.hero()
		if who != null:
			lord.face(who.global_position)
		ahead.append(lord._facing())
		ground.append(DemonArea.cone(lord.feet(), ahead[0], m.size, m.arc_deg))
		lord.mark(ground[0], m.windup + m.duration)
		lord.take_pose(m.pose, m.windup)
		lord.charge_on("Body", m.windup, 2.4, LordFx.BREAST)
		lord.eclipse._show_shelters(m.windup + m.duration * 0.5)
		lord.sound(&"breath_draw", lord.breast(), 1.5 / m.windup))
	# It turns to where the beam will start.
	lord.beat(m.windup * 0.6, func() -> void: lord.face(lord.feet() + ahead[0].rotated(Vector3.UP, side * turn * 0.5)))
	lord.beat(m.windup, func() -> void:
		blow.append(lord.strike_of(m.power))
		blow[0].is_duel = true
		blow[0].push = m.push
		tips.append(Node3D.new())
		lord.lend(tips[0], lord.feet())
		lord.show_blow()
		lord.fx.breath_starts(tips[0], m.duration, m.width)
		lord.feel(&"breath_beam", true, lord.global_position)
		lord.sound(&"breath_beam", lord.breast(), 2.6 / m.duration)
		lord._each_tick = func(delta: float) -> void:
			var share := clampf((lord.move_time - m.windup) / m.duration, 0.0, 1.0)
			_sweep_beam(delta, m, ahead[0].rotated(Vector3.UP, side * turn * (0.5 - share)), blow[0], touched, tips[0]))
	lord.beat(m.windup + m.duration, func() -> void:
		lord._each_tick = Callable()
		lord._marks.erase(ground[0])
		lord.sound(&"breath_end", lord.breast())
		for stone in touched:
			lord.break_pillar(stone, stone.global_position - lord.feet()))
	lord.hold(m.windup + m.duration + m.recover)


## The beam as it lies now: as far as the first pillar in its way, which holds for a moment and falls.
func beam_ground(m: DemonBossMove, way: Vector3, touched: Dictionary[Node3D, float]) -> DemonArea:
	var beam := DemonArea.line(lord.feet() + way * BREATH_FROM, way, m.size - BREATH_FROM, m.width)
	var stones := StonePillars.struck_by(lord.get_tree(), DemonArea.line(beam.origin, way, beam.reach, 0.2))
	if not stones.is_empty():
		beam.reach = maxf((stones[0].global_position - beam.origin).dot(way), 1.0)
		if not touched.has(stones[0]):
			touched[stones[0]] = 0.0
	return beam


func _sweep_beam(delta: float, m: DemonBossMove, way: Vector3, blow: DemonStrike, touched: Dictionary[Node3D, float], tip: Node3D) -> void:
	lord.face(lord.feet() + way)
	# Its breast stays open for as long as it breathes.
	lord.pose_blow = 1.0
	var beam := beam_ground(m, way, touched)
	tip.global_position = beam.origin + way * beam.reach
	lord.fx.breath_burns(beam, delta)
	var who := lord.hero()
	if who != null and StonePillars.between(lord.get_tree(), lord.feet(), who.global_position) == null:
		_touch(beam, m, blow)
	for stone: Node3D in touched.keys():
		touched[stone] += delta
		if touched[stone] >= STONE_HOLDS:
			touched.erase(stone)
			lord.break_pillar(stone, stone.global_position - lord.feet())
#endregion


#region The end of all
## The whole field burns but for the ground at its feet, and every pillar in reach falls. It is worn out after that.
func _apocalypse(m: DemonBossMove) -> void:
	var ground: Array[DemonArea] = []
	lord.beat(0.0, func() -> void:
		ground.append(DemonArea.ring(lord.feet(), lord.own().ruin_hole, m.size))
		lord.mark(ground[0], m.windup)
		lord.take_pose(m.pose, m.windup)
		lord.fx.burn_low(0.8)
		lord.fx.sign_under(LordFx.MAGIC, lord.own().ruin_hole * 2.0, m.windup + 0.2)
		lord.fx.windup(m, ground[0])
		lord.model().feed_core(0.7)
		lord.feel(&"ruin_gathers", true, lord.global_position)
		lord.sound(&"ruin_start", lord.global_position)
		lord.sound(&"ruin_gather", lord.breast(), 3.5 / m.windup))
	for i in floori(m.windup / 0.6):
		lord.beat(0.6 * i, func() -> void: lord.fx.ruin_gathers(i / (m.windup / 0.6)))
	lord.beat(m.windup, func() -> void:
		lord._marks.erase(ground[0])
		lord.fx.burn_low(0.0)
		lord.strike_hero([ground[0]], m, false)
		lord.fx.ruin_breaks(ground[0])
		for pillar in StonePillars.struck_by(lord.get_tree(), DemonArea.circle(lord.feet(), m.size)):
			lord.break_pillar(pillar, pillar.global_position - lord.feet()))
	lord.beat(m.windup + 0.6, func() -> void:
		lord.take_pose(&"kneel", 0.4)
		lord.sound(&"kneel", lord.global_position))
	# Its breath while it rests, and nothing else.
	for i in floori(m.recover - 0.6):
		lord.beat(m.windup + 1.1 + i, func() -> void: lord.fx.pants())
	lord.hold(m.windup + m.recover)
#endregion


#region Out of the dark
## It is gone but for its eyes. They flash three times, nearer each time; a moment after the third it is on the commander,
## who is taken wherever it has run to unless it dodges just then.
func _reap(m: DemonBossMove) -> void:
	var own := lord.own()
	# Made as they are needed: a move that is cut before leaves none behind.
	var eyes: Array[LordGaze] = []
	var turn := [lord._ai_roll() * TAU]
	lord.beat(0.0, func() -> void:
		lord.take_pose(&"shroud", own.reap_gone_after)
		lord.sound(&"reap_gone", lord.feet(), 0.6 / own.reap_gone_after)
		AbyssSparks.gather(lord.get_parent(), lord.breast(), 4.0, own.reap_gone_after, 24, LordFx.WINGS))
	lord.beat(own.reap_gone_after, func() -> void:
		lord.vanish(true)
		lord.fx.goes_dark()
		eyes.append(LordGaze.new())
		lord.lend(eyes[0], lord.feet())
		eyes[0].open(lord.look_of_fx())
		eyes[0].scale = Vector3.ONE * lord.big())
	for i in m.hits:
		lord.beat(own.reap_gone_after + m.gap * (i + 0.55), func() -> void:
			turn[0] += deg_to_rad(EYES_TURN)
			_come_near(eyes[0], turn[0], EYES_AT[mini(i, EYES_AT.size() - 1)]))
		lord.beat(own.reap_gone_after + m.gap * (i + 1), func() -> void:
			eyes[0].flare()
			lord.fx.eyes_flash(eyes[0].global_position + Vector3.UP * LordGaze.HEIGHT * lord.big(), i == m.hits - 1)
			var flash := &"eyes_flash" if i < m.hits - 1 else &"eyes_last"
			lord.feel(flash, true, lord.global_position)
			# Each nearer, so each a little higher.
			lord.sound(flash, eyes[0].global_position, 1.0 + 0.12 * i if i < m.hits - 1 else 1.0))
	var grasp := own.reap_gone_after + m.gap * m.hits + m.windup
	var strip: Array[DemonArea] = []
	lord.beat(grasp - m.windup, func() -> void:
		var who := lord.hero()
		var way := lord._way_to(who) if who != null else lord._facing()
		strip.append(DemonArea.line(lord.feet(), way, (lord._flat_distance_to(who) if who != null else 6.0) + PAST, m.width))
		lord.mark(strip[0], m.windup))
	lord.beat(grasp - 0.12, func() -> void:
		var who := lord.hero()
		if who != null:
			lord.face(who.global_position)
		lord.vanish(false)
		lord.take_pose(&"snatch", 0.1)
		lord.fx.trail_wings(true)
		lord.sound(&"wing_dash", lord.global_position))
	lord.beat(grasp, func() -> void:
		lord._marks.erase(strip[0])
		strip[0].unmark()
		eyes[0].hide()
		lord.show_blow()
		var who := lord.hero()
		# It goes after whoever runs. Only a body that slips through its hand gets away.
		if who != null:
			lord.global_position = Vector3(who.global_position.x, lord.global_position.y, who.global_position.z) - lord._facing() * 2.2 * lord.big()
			if lord.finish_off(who, false):
				return
		lord.fx.close_wings()
		lord.feel(&"reap_miss", false, lord.global_position)
		lord.sound(&"reap_miss", lord.global_position))
	lord.slide(grasp + 0.01, 0.25, func() -> Vector3: return lord.floor_spot(lord.feet() + lord._facing() * PAST))
	lord.beat(grasp + 0.3, func() -> void:
		lord.fx.trail_wings(false)
		lord._stand_firm())
	lord.hold(grasp + m.recover)


## Somewhere round the commander on open ground, its eyes on it.
func _come_near(eyes: Node3D, turn: float, gap: float) -> void:
	var who := lord.hero()
	if who == null:
		return
	var best := lord.spot_near(who, Vector3.FORWARD.rotated(Vector3.UP, turn), gap)
	lord.global_position = Vector3(best.x, lord.global_position.y, best.z)
	lord.face(who.global_position)
	eyes.global_position = best
	eyes.global_rotation.y = lord.rotation.y
#endregion
