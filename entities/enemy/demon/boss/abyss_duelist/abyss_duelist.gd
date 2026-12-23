class_name AbyssDuelist
extends DemonBoss
## A swordsman that fights the commander one against one. Its cuts come in chains to be read, it blocks a sword
## that is swung into its guard, and from half its HP on it fights with two blades.
## What outlives the move that made it (the seal of the backstep, the ring of the duel, an echo, the planted
## swords, a blade of force) is put down with place(), and goes when a move is cut or the boss dies.

const WAVE := preload("res://entities/enemy/demon/boss/demon_wave.tscn")
const TRAP := preload("res://entities/enemy/demon/boss/abyss_duelist/duelist_trap.tscn")
const RING := preload("res://entities/enemy/demon/boss/abyss_duelist/duel_ring.tscn")
const CAST_BAR := preload("res://entities/enemy/demon/demon_cast_bar.tscn")
## Metres above its feet the channel bar hangs, and how much bigger than a demon's it is.
const BAR_HEIGHT := 6.0
const BAR_SCALE := 1.7
const BladeGlow := preload("res://entities/enemy/demon/boss/abyss_duelist/blade_glow.gd")
const ParryRipple := preload("res://entities/enemy/demon/boss/abyss_duelist/parry_ripple.gd")
## Hilt and point of each sword it holds, in the space of that part.
const BLADES: Dictionary[String, Array] = {
	"Weapon": [Vector3(0.1, -0.2, 0.3), Vector3(0.45, -1.5, 3.05)],
	"SecondSword": [Vector3(-0.1, -0.15, 0.2), Vector3(-0.38, -1.15, 2.3)],
}
## Its hands, in the space of the arms.
const HAND_L := Vector3(-0.32, -1.63, 0.16)
const HAND_R := Vector3(0.32, -1.38, 0.11)
## Metres over the ground its trails are drawn.
const SWEEP_HEIGHT := 1.4
## Metres the trail of the cut that sends the blade of force reaches.
const WAVE_SWEEP := 3.6
## Metres over a planted sword its thread starts, and how thick the threads are as the channel starts and ends.
const POMMEL := 2.2
const THREAD_THIN := 0.16
const THREAD_THICK := 0.5

## True while the guard stands: the model wears its red rim by it.
var guarding := false
## True while it whirls round itself.
var spinning := false
## True during the channel of the final duel.
var channeling := false

var _swords: Array[DemonProp] = []
var _bar: DemonCastBar
var _channel_from := 0.0
## Blows still to come of a chain, 0 when the move is none.
var _blows_left := 0
var _glows: Array[Node] = []
var _threads: Dictionary[DemonProp, DemonBeam] = {}


## The numbers of its own; plain defaults for one built without them.
func own() -> AbyssDuelistData:
	var mine := data as AbyssDuelistData
	return mine if mine != null else AbyssDuelistData.new()


#region Choice
func _choose(gap: float) -> DemonBossMove:
	# The final duel does not wait for its turn.
	var last := boss().find_move(&"final_duel")
	if last != null and _may_use(last, gap):
		return last
	return super(gap)


func _may_use(m: DemonBossMove, gap: float) -> bool:
	if not super(m, gap):
		return false
	match m.id:
		&"pierce":
			return clear_way(_way_to(_target), gap + 1.0) >= gap
		&"backstep_trap":
			return not is_dueling() and clear_way(-_way_to(_target), own().backstep_length) >= own().backstep_room
		&"duel":
			return not is_dueling()
	return true


## Whether the ring of a duel stands.
func is_dueling() -> bool:
	return placed().any(func(thing: Node) -> bool: return thing is DuelRing)


func perform(m: DemonBossMove, target: Node3D) -> void:
	_blows_left = 0
	match m.id:
		&"three_cuts": _three_cuts(m, target)
		&"guard": _guard(m)
		&"pierce": _pierce(m, target)
		&"sword_wave": _sword_wave(m, target)
		&"backstep_trap": _backstep_trap(m)
		&"duel": _duel(m, target)
		&"sky_cleave": _sky_cleave(m, target)
		&"spin": _spin(m, target)
		&"echo": _echo(m, target)
		&"twin_flurry": _twin_flurry(m, target)
		&"final_duel": _final_duel(m, target)
		_: super(m, target)
#endregion


#region Chains
## Cuts the Dark Seals add to each chain.
func extra_cuts() -> int:
	return clampi(notches, 0, own().most_extra_cuts)


func _three_cuts(m: DemonBossMove, target: Node3D) -> void:
	var cuts := m.hits + extra_cuts() + (own().second_sword_cuts if stage >= 2 else 0)
	_blows_left = cuts
	for i in cuts - 1:
		_chain_cut(i, m.gap * i, m, target)
	var last := m.duplicate() as DemonBossMove
	last.windup *= own().last_cut_windup
	last.power *= own().last_cut_power
	last.pose = &"strike"
	_chain_cut(cuts - 1, m.gap * (cuts - 1), last, target, last.pose)


func _twin_flurry(m: DemonBossMove, target: Node3D) -> void:
	var cuts := m.hits + extra_cuts()
	_blows_left = cuts
	var before_pause := ceili(cuts * 0.5)
	for i in cuts:
		_chain_cut(i, m.gap * i + (own().flurry_pause if i >= before_pause else 0.0), m, target)


## One cut of a chain. It steps after the target first, and changes hands when it holds two swords.
func _chain_cut(index: int, start: float, m: DemonBossMove, target: Node3D, wanted_pose: StringName = &"") -> void:
	if index > 0:
		var pace := minf(0.12, m.gap * 0.2)
		slide(start - pace, pace, func() -> Vector3: return _step_after(target))
	var cut := m.duplicate() as DemonBossMove
	cut.pose = wanted_pose if wanted_pose != &"" else _hand_pose(index)
	strike(start, cut, func() -> DemonArea: return ground_of(cut, target))


func _hand_pose(index: int) -> StringName:
	if index % 2 == 0:
		return &"sweep"
	return &"left_cut" if stage >= 2 else &"back_cut"


func _step_after(target: Node3D) -> Vector3:
	if not is_instance_valid(target):
		return global_position
	var way := _way_to(target)
	var length := clampf(gap_to(target) - own().step_stop, 0.0, own().step_length)
	return floor_spot(feet() + way * clear_way(way, length))
#endregion


#region Guard
## The sword goes up, then for the length of the move a sword of the commander is caught and answered.
func _guard(m: DemonBossMove) -> void:
	beat(0.0, func() -> void: take_pose(m.pose, own().guard_raise))
	beat(own().guard_raise, func() -> void: guarding = true)
	beat(own().guard_raise + m.duration, _lower_guard)


func _lower_guard() -> void:
	guarding = false
	_drop_pose()


func take_damage(damage_input: Variant, p_damage_type: Enums.DamageType = Enums.DamageType.PHYSICAL) -> int:
	var info := damage_input as DamageInfo
	if not guarding or is_dead or away_in_hazard or not _is_sword_hit(info):
		return super(damage_input, p_damage_type)
	EventBus.damage_immune.emit(self, info)
	_show_parry()
	_counter()
	return 0


func _is_sword_hit(info: DamageInfo) -> bool:
	if info == null or not info.is_from_commander():
		return false
	return not info.is_skill and not info.is_dot and not info.is_weapon_effect


## The guard is over: one marked cut at whoever swung into it.
func _counter() -> void:
	guarding = false
	_beats.clear()
	_ends_at = move_time
	var cut := move.duplicate() as DemonBossMove
	cut.pose = &"back_cut"
	strike(move_time, cut, func() -> DemonArea: return ground_of(cut, hero()))
#endregion


#region Single blows
## Along a strip through the target and out behind it, then a cut back at it.
func _pierce(m: DemonBossMove, target: Node3D) -> void:
	var path: Array[DemonArea] = []
	var dash := m.duplicate() as DemonBossMove
	dash.power *= own().dash_power
	strike(0.0, dash, func() -> DemonArea:
		var way := _way_to(target)
		path.append(DemonArea.line(feet(), way, clear_way(way, gap_to(target) + own().pierce_past), m.width))
		return path[0])
	slide(m.windup, own().dash_time, func() -> Vector3: return floor_spot(path[0].origin + path[0].way * path[0].reach))
	var cut := m.duplicate() as DemonBossMove
	cut.ground = DemonBossMove.Ground.CONE
	cut.pose = &"back_cut"
	strike(m.windup + own().dash_time, cut, func() -> DemonArea: return ground_of(cut, target))


func _sword_wave(m: DemonBossMove, target: Node3D) -> void:
	_tell(0.0, m, func() -> DemonArea: return _wave_ground(m, target), func(area: DemonArea) -> void:
		var wave := WAVE.instantiate() as DemonWave
		place(wave, area.origin)
		var blow := strike_of(m.power)
		blow.push = m.push
		wave.send(area.origin, area.way, own().wave_speed, area.reach, m.width * 0.5, blow, boss().blow_material, look_of_fx())
		show_hit(m, area)
		_sound_blow())


## Up to the first rock; the barrier is where it ends when that is the target.
func _wave_ground(m: DemonBossMove, target: Node3D) -> DemonArea:
	var area := ground_of(m, target)
	if _is_hero(target):
		area.reach = clear_way(area.way, m.size)
	return area


func _sky_cleave(m: DemonBossMove, target: Node3D) -> void:
	var crouch := own().leap_crouch
	beat(0.0, func() -> void:
		take_pose(&"crouch", crouch)
		charge_on("ArmL", crouch + m.windup, 1.2, HAND_L)
		charge_on("ArmR", crouch + m.windup, 1.2, HAND_R))
	var spot: Array[DemonArea] = []
	strike(crouch, m, func() -> DemonArea:
		face(target.global_position)
		lift = own().leap_height
		spot.append(DemonArea.circle(floor_spot(aim_point(target)), m.size))
		return spot[0])
	slide(crouch + 0.1, m.windup - 0.25, func() -> Vector3:
		var way := spot[0].origin - feet()
		return floor_spot(spot[0].origin - way.limit_length(own().leap_short)))
	beat(crouch + m.windup - 0.15, func() -> void:
		lift = 0.0
		_show_fall())


## The mark stays from the first turn to the last.
func _spin(m: DemonBossMove, target: Node3D) -> void:
	_blows_left = m.hits
	beat(m.windup, func() -> void: spinning = true)
	strike(0.0, m, func() -> DemonArea: return ground_of(m, target))
	var turn := m.duplicate() as DemonBossMove
	turn.windup = m.gap
	for i in m.hits - 1:
		strike(m.windup + m.gap * i, turn, func() -> DemonArea: return ground_of(turn, target))
	beat(m.windup + m.gap * (m.hits - 1) + 0.2, func() -> void: spinning = false)


## A blow that sends something off instead of hitting the marked ground at once.
func _tell(start: float, m: DemonBossMove, area_maker: Callable, act: Callable) -> void:
	var marked: Array[DemonArea] = []
	beat(start, func() -> void:
		marked.append(area_maker.call())
		mark(marked[0], m.windup)
		take_pose(m.pose, m.windup)
		show_windup(m, marked[0]))
	beat(start + m.windup, func() -> void:
		_marks.erase(marked[0])
		show_blow()
		act.call(marked[0]))
	hold(start + m.windup + m.recover)
#endregion


#region What stays behind
func _backstep_trap(m: DemonBossMove) -> void:
	beat(0.0, func() -> void:
		take_pose(m.pose, m.windup)
		_glow_blade("Weapon", m.windup, 0.5))
	beat(m.windup, func() -> void:
		show_blow()
		DemonDust.puff_at(get_parent(), feet() + Vector3.UP * 0.2, look_of_fx(), 8, 0.8)
		var trap := TRAP.instantiate() as DuelistTrap
		place(trap, feet())
		trap.lay(self, m, own()))
	slide(m.windup, own().backstep_time, func() -> Vector3:
		var way := -_facing()
		return floor_spot(feet() + way * clear_way(way, own().backstep_length)))
	hold(m.windup + own().backstep_time + m.recover)


## The ring grows while it points its sword, and binds once it has.
func _duel(m: DemonBossMove, target: Node3D) -> void:
	beat(0.0, func() -> void:
		take_pose(m.pose, m.windup)
		_glow_blade("Weapon", m.windup, 0.6)
		var ring := RING.instantiate() as DuelRing
		place(ring, (feet() + target.global_position) * 0.5)
		ring.open(m.size, m.windup, m.duration))
	hold(m.windup + m.recover)


## A cut whose copy stands where it was made and makes it again.
func _echo(m: DemonBossMove, target: Node3D) -> void:
	strike(0.0, m, func() -> DemonArea: return ground_of(m, target), func(area: DemonArea, _bled: bool) -> void:
		var copy := DuelistEcho.new()
		place(copy, feet())
		copy.repeat(self, area, m, own().echo_delay))
	slide(m.windup + 0.15, own().backstep_time, func() -> Vector3:
		var way := -_facing()
		return floor_spot(feet() + way * clear_way(way, own().echo_step_back)))
#endregion


#region Final duel
## Three swords in the ground, a channel nearly nothing hurts it in, and one huge cut unless all three are broken.
func _final_duel(m: DemonBossMove, target: Node3D) -> void:
	beat(0.0, func() -> void:
		take_pose(&"plant", own().plant_windup)
		_glow_blade("Weapon", own().plant_windup, 0.6))
	beat(own().plant_windup, func() -> void:
		show_blow()
		_sound_blow()
		_plant_swords()
		_tie_swords(m.duration)
		take_pose(&"gather", m.duration)
		channeling = true
		_channel_from = move_time
		_bar = CAST_BAR.instantiate() as DemonCastBar
		add_child(_bar)
		_bar.position.y = BAR_HEIGHT
		_bar.scale = Vector3.ONE * BAR_SCALE)
	var done := own().plant_windup + m.duration
	beat(done, _end_channel)
	strike(done, m, func() -> DemonArea: return ground_of(m, target))


func _plant_swords() -> void:
	for i in 3:
		var sword := own().sword_scene.instantiate() as DemonProp
		place(sword, floor_spot(feet() + _facing().rotated(Vector3.UP, TAU * i / 3.0) * own().sword_distance))
		_swords.append(sword)
		sword.broken.connect(_on_sword_broken.bind(sword))


func _on_sword_broken(sword: DemonProp) -> void:
	_swords.erase(sword)
	_cut_thread(sword)
	if not channeling or not _swords.is_empty():
		return
	# Only the move is lost: it fights on at once.
	_end_channel()
	_beats.clear()
	_ends_at = move_time


func _end_channel() -> void:
	channeling = false
	_drop_pose()
	if is_instance_valid(_bar):
		_bar.queue_free()
	_bar = null
	for sword: Variant in _threads.keys():
		_cut_thread(sword)
	var standing := _swords.duplicate()
	_swords.clear()
	for sword: DemonProp in standing:
		_remove(sword)


func get_taken_mult(info: DamageInfo = null) -> float:
	return super(info) * (own().channel_taken if channeling else 1.0)
#endregion


#region Effects
## The light runs up the sword that is about to cut.
func show_windup(m: DemonBossMove, area: DemonArea) -> void:
	match m.id:
		&"guard":
			# The answer to a caught sword gathers at the point.
			charge_on("Weapon", m.windup, 1.3, BLADES["Weapon"][1])
		&"pierce":
			_glow_blade("Weapon", m.windup, 0.6)
			if area.shape == DemonArea.Shape.LINE:
				charge_on("LegL", m.windup, 0.8, Vector3(0.0, -1.7, 0.0))
				charge_on("LegR", m.windup, 0.8, Vector3(0.0, -1.7, 0.0))
			else:
				# It turns at the end of its dash.
				_ripple(feet() + Vector3.UP * SWEEP_HEIGHT, 1.8)
		&"final_duel":
			_glow_blade("Weapon", m.windup, 1.5)
			charge_on("Weapon", m.windup, 2.4, BLADES["Weapon"][1])
		_:
			_glow_blade("SecondSword" if m.pose == &"left_cut" else "Weapon", m.windup, 0.9 if m.pose == &"strike" else 0.55)


func show_hit(m: DemonBossMove, area: DemonArea) -> void:
	_blows_left -= 1
	var over := area.origin + Vector3.UP * SWEEP_HEIGHT
	match m.id:
		&"sky_cleave":
			return
		&"pierce" when area.shape == DemonArea.Shape.LINE:
			DemonSweep.cut(get_parent(), over, area.way, area.reach, area.width * 0.7, look_of_fx(), own().dash_time)
		&"sword_wave":
			DemonSweep.arc(get_parent(), over, area.way, WAVE_SWEEP, 130.0, look_of_fx())
		&"spin":
			_show_turn(area, m.hits - 1 - _blows_left)
		&"final_duel":
			_show_final_cut(area)
		&"three_cuts" when m.pose == &"strike":
			DemonSweep.cut(get_parent(), over, area.way, area.reach, 1.3, look_of_fx())
		_:
			# Each cut runs the way its arm does, so one chain goes from side to side.
			var side := 1.0 if m.pose == &"sweep" else -1.0
			DemonSweep.arc(get_parent(), over, area.way, area.reach, area.arc_deg * side, look_of_fx())
	if _blows_left == 0:
		EventBus.screen_shake_requested.emit(own().ender_shake, &"boss")


## One turn of the whirl: an arc of its own, each starting further round, the last one the widest.
func _show_turn(area: DemonArea, index: int) -> void:
	var last := _blows_left == 0
	var way := _facing().rotated(Vector3.UP, TAU * index / 3.0)
	DemonSweep.arc(get_parent(), area.origin + Vector3.UP * SWEEP_HEIGHT, way, area.reach, -320.0 if last else -210.0,
			look_of_fx(), 0.2, 1.5 if last else 0.8)


## Both hands down: one upright streak where the blade falls.
func _show_fall() -> void:
	var streak := DemonBeam.link(get_parent(), self, self, look_of_fx(), 0.35, 0.8)
	var ahead := _facing() * own().leap_short
	streak.set_lifts(ahead + Vector3.UP * (own().leap_height + 2.0), ahead + Vector3.UP * 0.1)


## The cut across the whole ground, and the scar it leaves down its middle for a moment.
func _show_final_cut(area: DemonArea) -> void:
	DemonSweep.arc(get_parent(), area.origin + Vector3.UP * SWEEP_HEIGHT, area.way, area.reach, area.arc_deg, look_of_fx(), 0.25, 3.5).linger(0.4)
	var scar := DemonSweep.cut(get_parent(), area.origin + Vector3.UP * 0.1, area.way, area.reach, 0.8, look_of_fx(), 0.2).linger(1.3)
	ShaderParams.set_param(scar, &"tail", 1.5)
	EventBus.screen_shake_requested.emit(own().final_shake, &"boss")


func _show_parry() -> void:
	var who := hero()
	var way := _way_to(who) if who != null else _facing()
	_ripple(feet() + way * 1.4 + Vector3.UP * 2.0, 2.6)


func _ripple(at: Vector3, width: float) -> void:
	var ring := ParryRipple.new()
	get_parent().add_child(ring)
	ring.play(at, look_of_fx(), width)


func _glow_blade(part_name: String, seconds: float, thickness: float) -> void:
	var part := find_child(part_name, true, false) as Node3D
	if part == null:
		return
	var glow := BladeGlow.new()
	part.add_child(glow)
	glow.run(BLADES[part_name][0], BLADES[part_name][1], seconds, look_of_fx(), thickness)
	_glows.append(glow)


func _drop_charges() -> void:
	super()
	for glow: Variant in _glows:
		if is_instance_valid(glow):
			(glow as BladeGlow).stop()
	_glows.clear()


## A crack under each planted sword and a thread from it to the sword held up, which fills with light meanwhile.
func _tie_swords(seconds: float) -> void:
	_glow_blade("Weapon", seconds, 1.1)
	var held := find_child("Weapon", true, false) as Node3D
	for sword in _swords:
		DemonImpact.play(get_parent(), DemonArea.circle(sword.global_position, 1.2), look_of_fx(), 0.5)
		var thread := DemonBeam.link(get_parent(), sword, held if held != null else self, look_of_fx(), seconds, THREAD_THIN)
		thread.set_lifts(Vector3.UP * POMMEL, Vector3.ZERO)
		_threads[sword] = thread


func _cut_thread(sword: Variant) -> void:
	var thread: Variant = _threads.get(sword)
	_threads.erase(sword)
	if is_instance_valid(thread):
		(thread as DemonBeam).snap_off()
#endregion


#region Each tick and the end
func _update_state(delta: float) -> void:
	super(delta)
	if guarding:
		_turn_toward_target(delta)
	if channeling and move != null:
		var share := (move_time - _channel_from) / maxf(move.duration, 0.01)
		_bar.show_progress(share)
		for thread: Variant in _threads.values():
			if is_instance_valid(thread):
				(thread as DemonBeam).width = lerpf(THREAD_THIN, THREAD_THICK, clampf(share, 0.0, 1.0))


func _drop_pose() -> void:
	pose_wind = 0.0
	_pose_to = _pose_from


func _on_cut(cut: DemonBossMove) -> void:
	super(cut)
	guarding = false
	spinning = false
	lift = 0.0
	_end_channel()
	for thing in placed():
		_remove(thing)


func _remove(thing: Node) -> void:
	if thing is Enemy:
		(thing as Enemy).cull(&"BOSS_GONE")
	elif is_instance_valid(thing):
		thing.queue_free()


func _way_to(target: Node3D) -> Vector3:
	var way := (target.global_position - global_position) * Vector3(1.0, 0.0, 1.0)
	return way.normalized() if way.length_squared() > 0.01 else _facing()
#endregion
