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

## True while the guard stands: the model wears its red rim by it.
var guarding := false
## True while it whirls round itself.
var spinning := false
## True during the channel of the final duel.
var channeling := false

var _swords: Array[DemonProp] = []
var _bar: DemonCastBar
var _channel_from := 0.0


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
	for i in cuts - 1:
		_chain_cut(i, m.gap * i, m, target)
	var last := m.duplicate() as DemonBossMove
	last.windup *= own().last_cut_windup
	last.power *= own().last_cut_power
	last.pose = &"strike"
	_chain_cut(cuts - 1, m.gap * (cuts - 1), last, target, last.pose)


func _twin_flurry(m: DemonBossMove, target: Node3D) -> void:
	var cuts := m.hits + extra_cuts()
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
		wave.send(area.origin, area.way, own().wave_speed, area.reach, m.width * 0.5, blow, boss().blow_material)
		_sound_blow())


## Up to the first rock; the barrier is where it ends when that is the target.
func _wave_ground(m: DemonBossMove, target: Node3D) -> DemonArea:
	var area := ground_of(m, target)
	if _is_hero(target):
		area.reach = clear_way(area.way, m.size)
	return area


func _sky_cleave(m: DemonBossMove, target: Node3D) -> void:
	var crouch := own().leap_crouch
	beat(0.0, func() -> void: take_pose(&"crouch", crouch))
	var spot: Array[DemonArea] = []
	strike(crouch, m, func() -> DemonArea:
		face(target.global_position)
		lift = own().leap_height
		spot.append(DemonArea.circle(floor_spot(aim_point(target)), m.size))
		return spot[0])
	slide(crouch + 0.1, m.windup - 0.25, func() -> Vector3:
		var way := spot[0].origin - feet()
		return floor_spot(spot[0].origin - way.limit_length(own().leap_short)))
	beat(crouch + m.windup - 0.15, func() -> void: lift = 0.0)


## The mark stays from the first turn to the last.
func _spin(m: DemonBossMove, target: Node3D) -> void:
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
		take_pose(m.pose, m.windup))
	beat(start + m.windup, func() -> void:
		_marks.erase(marked[0])
		show_blow()
		act.call(marked[0]))
	hold(start + m.windup + m.recover)
#endregion


#region What stays behind
func _backstep_trap(m: DemonBossMove) -> void:
	beat(0.0, func() -> void: take_pose(m.pose, m.windup))
	beat(m.windup, func() -> void:
		show_blow()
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
	beat(0.0, func() -> void: take_pose(&"plant", own().plant_windup))
	beat(own().plant_windup, func() -> void:
		show_blow()
		_sound_blow()
		_plant_swords()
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
	var standing := _swords.duplicate()
	_swords.clear()
	for sword: DemonProp in standing:
		_remove(sword)


func get_taken_mult(info: DamageInfo = null) -> float:
	return super(info) * (own().channel_taken if channeling else 1.0)
#endregion


#region Each tick and the end
func _update_state(delta: float) -> void:
	super(delta)
	if guarding:
		_turn_toward_target(delta)
	if channeling and move != null:
		_bar.show_progress((move_time - _channel_from) / maxf(move.duration, 0.01))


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
