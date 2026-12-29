class_name LordEclipse
extends RefCounted
## The second stage of the Demon Lord, out of its armour under a black sun. After every few moves the sun burns the ground
## near the lord or the ground far from it, beat after beat, and the commander has to go out or come in by its colour. In
## between: its sword, cut after cut; its claw and its sword, out of its own shadow right by the commander; chains that drag whoever they catch under his sword (LordFinisher), a look that only a pillar stops, a pit that draws in and bursts, and cracks that run out all round.
## All of it is for the commander alone: towers are not touched, and the barrier only feels the aftershock of its blows.

const LordSeal := preload("res://entities/enemy/demon/boss/demon_lord/lord_seal.gd")
const SHADOW := preload("res://entities/enemy/demon/boss/demon_lord/lord_shadow.tscn")
const EYE := preload("res://entities/enemy/demon/boss/demon_lord/lord_eye.tscn")
## How much shorter each beat of the sun is than the one before, and the most the Dark Seals add.
const QUICKER := 0.86
const SEALS_A_BEAT := 3
const MOST_EXTRA := 2
## Chance that a beat burns the other ground than the one before.
const TURNS := 0.7
## Where the lord raises a stone round the commander: degrees off the way from it, and metres.
const STONE_ANGLES: Array[float] = [70.0, -70.0, 110.0, -110.0, 40.0, -40.0]
const STONE_GAP := 3.8
## Metres round the commander in which the ground behind a pillar is shown.
const SHELTERS_WITHIN := 16.0
## Game seconds between two pulls of the pit, and how long each lasts.
const PULL_EVERY := 0.1
const PULL_LASTS := 0.35
## Blow by blow: how it strikes out of its shadow, and the degrees round the commander it comes up at from where it was.
const COMES_UP: Array[StringName] = [&"rake", &"sword_swing", &"claw_slam", &"lunge"]
const COMES_ROUND: Array[float] = [150.0, -130.0, 180.0, 120.0]
## Metres its shadow is wide, and before its feet its claw comes down.
const SHADOW_WIDE := 4.0
const CLAW_AHEAD := 2.8
## Part of the length of a crack at which it starts to hurt: the lord stands on the first of it.
const RIFT_FROM := 1.4

var lord: DemonLord
var sun: LordSun
## Moves played since the sun last burned.
var _since := 0
var _next_pull := 0.0


func _init(p_lord: DemonLord) -> void:
	lord = p_lord


#region The sun
func is_due() -> bool:
	return _since >= lord.own().eclipse_every


## The rite begins with it.
func begin() -> void:
	_since = lord.own().eclipse_every


func count(done: DemonBossMove) -> void:
	_since = 0 if done.id == &"eclipse" else _since + 1


func beats_of(m: DemonBossMove) -> int:
	return m.hits + mini(floori(lord.notches / float(SEALS_A_BEAT)), MOST_EXTRA)


## It stands over the lord for as long as the rite lasts.
func show() -> void:
	if lord.stage == 2 and not lord.is_down() and not lord.is_dead:
		raise_sun()
	elif is_instance_valid(sun):
		sun.set_down()
		sun = null


func raise_sun() -> LordSun:
	if not is_instance_valid(sun):
		sun = LordSun.new()
		lord.add_child(sun)
	return sun


## Its picture goes on while a stage films the lord.
func film(on: bool) -> void:
	if is_instance_valid(sun):
		sun.process_mode = Node.PROCESS_MODE_ALWAYS if on else Node.PROCESS_MODE_INHERIT


func calm() -> void:
	if is_instance_valid(sun):
		sun.calm()
#endregion


## Lays out a move of this stage. False when it is not one.
func perform(m: DemonBossMove, target: Node3D) -> bool:
	match m.id:
		&"eclipse": _eclipse(m)
		&"abyss_eye": _look(m)
		&"abyss_pit": _pit(m)
		&"abyss_rifts": _rifts(m, target)
		&"execution": _execute(m)
		&"shadow_claws": _stalk(m)
		&"dusk_blades": _cut_down(m)
		_:
			return false
	return true


#region Eclipse
func _eclipse(m: DemonBossMove) -> void:
	var start := 0.0
	var is_outer := lord._ai_roll() < 0.5
	var windup := m.windup
	for i in beats_of(m):
		if i > 0 and lord._ai_roll() < TURNS:
			is_outer = not is_outer
		_beat_of_sun(start, windup, m, is_outer)
		start += windup + m.gap
		windup *= QUICKER
	lord.hold(start + m.recover)


func ground_of_sun(m: DemonBossMove, is_outer: bool) -> DemonArea:
	return DemonArea.ring(lord.feet(), m.size, lord.own().eclipse_reach) if is_outer else DemonArea.circle(lord.feet(), m.size)


func _beat_of_sun(start: float, windup: float, m: DemonBossMove, is_outer: bool) -> void:
	var ground: Array[DemonArea] = []
	var colours := LordFx.MAGIC if is_outer else lord.look_of_fx()
	lord.beat(start, func() -> void:
		ground.append(ground_of_sun(m, is_outer))
		lord.mark(ground[0], windup)
		lord.take_pose(&"sun_out" if is_outer else &"sun_in", windup)
		lord.fx.claw_fire(windup, 1.3, colours)
		raise_sun().burn(is_outer, windup)
		var seal := LordSeal.new()
		lord.lend(seal, lord.feet())
		seal.position.y = 0.09
		seal.open(colours, m.size * 2.0, windup + 0.2)
		lord.keep(seal)
		if is_outer:
			_show_shelters(windup)
		lord.sound(&"sun_far" if is_outer else &"sun_near", lord.feet(), 1.8 / windup))
	lord.beat(start + windup, func() -> void:
		lord._marks.erase(ground[0])
		var who := lord.hero()
		var stone := StonePillars.between(lord.get_tree(), lord.feet(), who.global_position) if is_outer and who != null else null
		lord.strike_hero([ground[0]], m, stone != null)
		if stone != null:
			lord.break_pillar(stone, stone.global_position - lord.feet())
		if is_outer:
			lord.fx.sun_burns_far(ground[0])
		else:
			lord.fx.sun_burns_near(ground[0]))
#endregion


#region Shelter
## Whether something solid stands between the lord and somebody.
func is_hidden(who: Node3D) -> bool:
	if StonePillars.between(lord.get_tree(), lord.feet(), who.global_position) != null:
		return true
	var ray := PhysicsRayQueryParameters3D.create(lord.feet() + Vector3.UP, who.global_position * Vector3(1.0, 0.0, 1.0) + Vector3.UP,
			Tower.SHOT_BLOCKER_LAYER)
	return not lord.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


func _show_shelters(seconds: float) -> void:
	var who := lord.hero()
	for node in lord.get_tree().get_nodes_in_group(StonePillars.GROUP):
		var pillar := node as Node3D
		if who == null or lord._flat_length(pillar.global_position - who.global_position) > SHELTERS_WITHIN:
			continue
		var shelter := LordShelter.new()
		lord.lend(shelter, pillar.global_position)
		shelter.show_behind(pillar, lord.feet(), seconds)
		lord.keep(shelter)


## Two stones come up near the commander, off to either side of the way to the lord, on open ground.
func raise_stones(count: int) -> Array[RaisedPillar]:
	var stones: Array[RaisedPillar] = []
	var who := lord.hero()
	if who == null:
		return stones
	var middle := who.global_position * Vector3(1.0, 0.0, 1.0)
	var out := lord._way_to(who)
	for angle in STONE_ANGLES:
		if stones.size() >= count:
			break
		var spot := middle + out.rotated(Vector3.UP, deg_to_rad(angle)) * STONE_GAP - out * 1.4
		if not _is_room(spot, out) or stones.any(func(other: RaisedPillar) -> bool: return lord._flat_length(other.position - spot) < 4.0):
			continue
		var stone := RaisedPillar.new().dress(LordFx.MAGIC)
		lord.lend(stone, spot)
		lord.sound(&"stone_rise", spot)
		stones.append(stone)
	return stones


## Room for a stone, for the commander behind it, and for the lord before it.
func _is_room(spot: Vector3, out: Vector3) -> bool:
	for at: Vector3 in [spot, spot + out * 2.4]:
		if lord._flat_length(lord.floor_spot(at) - at) > 0.5 or lord.barrier_gap(at) < 2.0:
			return false
	return lord._flat_length(spot - lord.feet()) > 4.0
#endregion


#region The look
func _look(m: DemonBossMove) -> void:
	var eyes: Array[LordEye] = []
	var stones: Array[RaisedPillar] = []
	lord.beat(0.0, func() -> void:
		stones.append_array(raise_stones(m.count))
		var eye := EYE.instantiate() as LordEye
		eyes.append(eye)
		lord.lend(eye, lord.feet() + lord._facing() * eye.ahead)
		eye.open(m.windup)
		lord._show_gaze(eye, m.windup)
		lord.take_pose(m.pose, m.windup)
		lord.fx.claw_fire(m.windup, 1.2, LordFx.MAGIC)
		_show_shelters(m.windup)
		lord.sound(&"eye_windup", lord.global_position, 2.0 / m.windup))
	lord.beat(m.windup * LordEye.TORN_BY, func() -> void: lord.sound(&"eye_open", lord.global_position))
	lord.beat(maxf(m.windup - lord.LOCK_LEAD, 0.0), func() -> void: lord.sound(&"eye_lock", lord.global_position))
	lord.beat(m.windup, func() -> void:
		lord._each_tick = Callable()
		var who := lord.hero()
		var stone := StonePillars.between(lord.get_tree(), lord.feet(), who.global_position) if who != null else null
		var caught := lord.strike_hero([DemonArea.circle(lord.feet(), m.size)], m, who == null or is_hidden(who))
		eyes[0].shut(caught)
		lord.snap_threads()
		lord.sound(&"eye_hit" if caught else &"eye_close", lord.global_position)
		lord.fx.look_goes_out(m.size)
		if stone != null:
			lord.break_pillar(stone, stone.global_position - lord.feet())
		for other: Variant in stones:
			if is_instance_valid(other) and not (other as Node).is_queued_for_deletion():
				lord.outlast(other)
				(other as RaisedPillar).crumble())
	lord.hold(m.windup + m.recover)
#endregion


#region The pit
func _pit(m: DemonBossMove) -> void:
	var ground: Array[DemonArea] = []
	lord.beat(0.0, func() -> void:
		ground.append(DemonArea.circle(lord.feet(), m.size))
		lord.mark(ground[0], m.windup)
		lord.take_pose(m.pose, m.windup)
		lord.fx.claw_fire(m.windup, 1.4, LordFx.WINGS)
		_next_pull = 0.0
		lord._each_tick = func(delta: float) -> void: _draw_in(delta, m)
		lord.fx.sign_under(LordFx.MAGIC, m.size * 2.0, m.windup + 0.2).turn_speed = 5.0
		lord.feel(&"pit_draws", true, lord.global_position)
		lord.sound(&"pit_draw", lord.feet(), 2.5 / m.windup))
	for i in floori(m.windup / 0.4):
		lord.beat(0.4 * i, func() -> void: lord.fx.pit_draws(lord.own().pit_reach, m.size))
	lord.beat(m.windup, func() -> void:
		lord._each_tick = Callable()
		lord._marks.erase(ground[0])
		lord.strike_hero([ground[0]], m, false)
		lord.fx.pit_bursts(ground[0])
		# Out beyond what it has burst: the way back in is the way out of this one.
		ground.append(DemonArea.ring(ground[0].origin, m.size, lord.own().pit_wave_reach))
		lord.mark(ground[1], lord.own().pit_wave_after))
	var wave := m.windup + lord.own().pit_wave_after
	lord.beat(wave, func() -> void:
		lord._marks.erase(ground[1])
		var after := m.duplicate() as DemonBossMove
		after.power *= lord.own().pit_wave_power
		after.cue = &"pit_wave"
		lord.strike_hero([ground[1]], after, false)
		lord.fx.wave_runs_out(ground[1]))
	lord.hold(wave + m.recover)


## Slower than the commander runs: it gets away by running, not by standing.
func _draw_in(delta: float, m: DemonBossMove) -> void:
	_next_pull -= delta
	if lord.move_time >= m.windup or _next_pull > 0.0:
		return
	_next_pull = PULL_EVERY
	var who := lord.hero()
	if who == null:
		return
	var gap := lord._flat_distance_to(who)
	if gap <= lord.own().pit_reach and gap > 1.5:
		who.call(&"apply_pull", lord.global_position, lord.own().pit_pull, PULL_LASTS)
#endregion


#region Cracks
func _rifts(m: DemonBossMove, target: Node3D) -> void:
	var first: Array[Vector3] = []
	for volley in m.hits:
		var start := volley * m.gap
		var strips: Array[DemonArea] = []
		lord.beat(start, func() -> void:
			if first.is_empty():
				lord.face(lord.aim_point(target))
				first.append(lord._facing())
			strips.append_array(rift_strips(m, first[0].rotated(Vector3.UP, PI / m.count * volley)))
			for strip in strips:
				lord.mark(strip, m.windup)
			# Its claw is in the ground after the first: it tears it up from there.
			lord.take_pose(m.pose if volley == 0 else &"rend", m.windup)
			lord.fx.claw_fire(m.windup, 1.3, LordFx.MAGIC)
			lord.sound(&"rift_windup", lord.feet(), 1.15 / m.windup))
		lord.beat(start + m.windup, func() -> void:
			for strip in strips:
				lord._marks.erase(strip)
			lord.strike_hero(strips, m, false)
			lord.fx.rifts_open(strips)
			_break_at_ends(strips))
	lord.hold((m.hits - 1) * m.gap + m.windup + m.recover)


## Evenly out all round, each as far as the first pillar in its way.
func rift_strips(m: DemonBossMove, way: Vector3) -> Array[DemonArea]:
	var strips: Array[DemonArea] = []
	for i in m.count:
		var out := way.rotated(Vector3.UP, TAU * i / m.count)
		var strip := DemonArea.line(lord.feet() + out * RIFT_FROM, out, m.size, m.width)
		strips.append(_as_far_as_stone(strip))
	return strips


func _as_far_as_stone(strip: DemonArea) -> DemonArea:
	var stones := StonePillars.struck_by(lord.get_tree(), DemonArea.line(strip.origin, strip.way, strip.reach, strip.width * 0.5))
	if not stones.is_empty():
		strip.reach = maxf((stones[0].global_position - strip.origin).dot(strip.way) - StonePillars.radius_of(stones[0]), 1.0)
	return strip


## The pillars that strips have stopped at fall.
func _break_at_ends(strips: Array[DemonArea]) -> void:
	for strip in strips:
		var beyond := DemonArea.line(strip.origin, strip.way, strip.reach + 1.0, strip.width)
		for pillar in StonePillars.struck_by(lord.get_tree(), beyond):
			lord.break_pillar(pillar, strip.way)
#endregion


#region Its sword
## Three cuts, each at where the commander is by then: the sword torn up out of the ground behind it along one line, all
## round before it, and down with both hands, which sends out three lines with room between them.
func _cut_down(m: DemonBossMove) -> void:
	var start := 0.0
	for i in m.hits:
		var windup := m.windup * (lord.own().dusk_haste if i == 1 else 1.0)
		_one_cut(start, windup, m, i)
		start += windup + m.gap
	lord.hold(start - m.gap + m.recover)


func _one_cut(start: float, windup: float, m: DemonBossMove, index: int) -> void:
	var ground: Array[DemonArea] = []
	lord.beat(start, func() -> void:
		var who := lord.hero()
		if who != null:
			lord.face(who.global_position)
		ground.append_array(cuts_of(m, index))
		for area in ground:
			lord.mark(area, windup)
		lord.take_pose([&"drag_cut", &"sword_swing", &"strike"][index % 3], windup)
		lord.fx.sword_in(LordFx.WINGS, windup)
		lord.sound(&"sword_windup" if index != 1 else &"sword_windup_light", lord.feet(), 1.0 / windup))
	lord.beat(start + windup, func() -> void:
		for area in ground:
			lord._marks.erase(area)
		lord.strike_hero(ground, m, false)
		lord.fx.dusk_cut(ground, index)
		if index != 1:
			_break_at_ends(ground))


func cuts_of(m: DemonBossMove, index: int) -> Array[DemonArea]:
	var ahead := lord._facing()
	if index == 1:
		return [DemonArea.cone(lord.feet(), ahead, m.size * 0.6, m.arc_deg)]
	var cuts: Array[DemonArea] = []
	for turn: float in ([0.0] if index == 0 else [-1.0, 0.0, 1.0]):
		var way := ahead.rotated(Vector3.UP, deg_to_rad(turn * lord.own().dusk_fan))
		cuts.append(_as_far_as_stone(DemonArea.line(lord.feet() + way, way, m.size, m.width)))
	return cuts
#endregion


#region Out of its shadow
## It sinks into its shadow, which runs to the commander over the ground, and is up again right by it, claw and sword by
## turns: a rake, a cut from the other side, the flat of its claw, and a thrust. The ground of each is marked once it stands there.
func _stalk(m: DemonBossMove) -> void:
	var own := lord.own()
	var start := 0.0
	for i in m.hits:
		var sinks := own.sink_time if i == 0 else own.sink_again
		var windup := m.windup * (1.25 if COMES_UP[i % COMES_UP.size()] == &"claw_slam" else 1.0)
		_go_under(start, sinks, i)
		_come_up(start + sinks + own.stalk_time, windup, m, i)
		start += sinks + own.stalk_time + windup + m.gap
	lord.hold(start - m.gap + m.recover)


func _go_under(start: float, sinks: float, index: int) -> void:
	lord.beat(start, func() -> void:
		lord.take_pose(&"sink", sinks)
		if index == 0:
			AbyssSparks.gather(lord.get_parent(), lord.feet() + Vector3.UP * 0.8, 4.0, sinks, 20, LordFx.WINGS)
		lord.sound(&"reap_gone", lord.feet(), 0.6 / sinks))
	lord.beat(start + sinks, func() -> void:
		lord.fx.into_shadow()
		lord.vanish(true)
		var shadow := SHADOW.instantiate() as MeshInstance3D
		lord.lend(shadow, lord.feet())
		shadow.scale = Vector3(SHADOW_WIDE, 1.0, SHADOW_WIDE)
		ShaderParams.set_param(shadow, &"rim_width", 0.16)
		var from := lord.feet()
		var who := lord.hero()
		var out := lord._way_to(who) * -1.0 if who != null else lord._facing()
		var way := out.rotated(Vector3.UP, deg_to_rad(COMES_ROUND[mini(index, COMES_ROUND.size() - 1)]))
		lord._each_tick = func(_delta: float) -> void: _run_as_shadow(shadow, from, way, start + sinks))


## It goes after the commander until it is about to come up.
func _run_as_shadow(shadow: Node3D, from: Vector3, way: Vector3, since: float) -> void:
	var who := lord.hero()
	if who == null or not is_instance_valid(shadow):
		return
	var share := clampf((lord.move_time - since) / lord.own().stalk_time, 0.0, 1.0)
	var spot := from.lerp(lord.spot_near(who, way, lord.own().stalk_gap), smoothstep(0.0, 0.85, share))
	lord.global_position = Vector3(spot.x, lord.global_position.y, spot.z)
	lord.face(who.global_position)
	shadow.global_position = spot + Vector3.UP * 0.06


func _come_up(at: float, windup: float, m: DemonBossMove, index: int) -> void:
	var blow := COMES_UP[index % COMES_UP.size()]
	var ground: Array[DemonArea] = []
	lord.beat(at, func() -> void:
		lord._each_tick = Callable()
		lord._take_back()
		lord.vanish(false)
		lord._stand_firm()
		lord.model().stand_here()
		match blow:
			&"claw_slam": ground.append(DemonArea.circle(lord.feet() + lord._facing() * CLAW_AHEAD * lord.big(), lord.own().claw_slam))
			&"lunge": ground.append(DemonArea.line(lord.feet(), lord._facing(), lord.own().shadow_thrust, m.width))
			_: ground.append(DemonArea.cone(lord.feet(), lord._facing(), m.size, m.arc_deg))
		lord.mark(ground[0], windup)
		lord.take_pose(blow, windup)
		lord.fx.out_of_shadow()
		if blow in [&"sword_swing", &"lunge"]:
			lord.fx.sword_in(LordFx.WINGS, windup)
		else:
			lord.fx.claw_fire(windup, 1.6, LordFx.WINGS))
	lord.beat(at + windup, func() -> void:
		lord._marks.erase(ground[0])
		var hard := m
		if blow == &"claw_slam":
			hard = m.duplicate() as DemonBossMove
			hard.power *= 1.3
			hard.cue = &"claw_slam"
		lord.strike_hero([ground[0]], hard, false)
		_show_blow_of(blow, ground))


func _show_blow_of(blow: StringName, ground: Array[DemonArea]) -> void:
	match blow:
		&"rake": lord.fx.claw_rakes(ground[0])
		&"sword_swing": lord.fx.dusk_cut(ground, 1)
		&"claw_slam": lord.fx.claw_falls(ground[0])
		&"lunge": lord.fx.lunges(ground[0], 0.2, LordFx.WINGS)
#endregion


#region Chains
## Chains out over a wide fan before it. Behind a pillar they do not reach, behind the lord neither.
func _execute(m: DemonBossMove) -> void:
	var ground: Array[DemonArea] = []
	lord.beat(0.0, func() -> void:
		var who := lord.hero()
		if who != null:
			lord.face(who.global_position)
		ground.append(DemonArea.cone(lord.feet(), lord._facing(), m.size, m.arc_deg))
		lord.mark(ground[0], m.windup)
		lord.take_pose(m.pose, m.windup)
		_show_shelters(m.windup)
		lord.fx.claw_fire(m.windup, 1.5, lord.look_of_fx())
		lord.fx.sign_under(lord.look_of_fx(), 9.0, m.windup + 0.3)
		lord.sound(&"chains_windup", lord.feet(), 1.9 / m.windup))
	lord.beat(m.windup, func() -> void:
		lord._marks.erase(ground[0])
		lord.show_blow()
		lord.fx.chains_fan(ground[0])
		lord.feel(&"execution", true, lord.global_position)
		var who := lord.hero()
		var stone := StonePillars.between(lord.get_tree(), lord.feet(), who.global_position) if who != null else null
		var is_caught := who != null and ground[0].touches(who.global_position, Enemy.HERO_HIT_RADIUS) and not is_hidden(who)
		if stone != null and ground[0].touches(stone.global_position, StonePillars.radius_of(stone)):
			lord.break_pillar(stone, lord.feet() - stone.global_position)
		if is_caught:
			ground[0].unmark()
		if is_caught:
			lord.finish_off(who, true))
	lord.hold(m.windup + m.recover)
#endregion
