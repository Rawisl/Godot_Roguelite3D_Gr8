class_name AbyssDuelist
extends DemonBoss
## A swordsman that fights the commander one against one. Its cuts come in chains to be read, it blocks a sword
## that is swung into its guard, and from half its HP on it fights with two blades.
## What outlives the move that made it (the seal of the backstep, the ring of the duel, an echo, the planted
## swords, a blade of force) is put down with place(), and goes when a move is cut or the boss dies.

const WAVE := preload("res://entities/enemy/demon/boss/abyss_duelist/duelist_wave.tscn")
## How the last cut of a chain is felt, and the big one before it (BossFeel).
const CHAIN_END := &"chain_end"
const CHAIN_BIG := &"chain_big"
const TRAP := preload("res://entities/enemy/demon/boss/abyss_duelist/duelist_trap.tscn")
const RING := preload("res://entities/enemy/demon/boss/abyss_duelist/duel_ring.tscn")
const CAST_BAR := preload("res://entities/enemy/demon/demon_cast_bar.tscn")
## Metres above its feet the channel bar hangs, and how much bigger than a demon's it is.
const BAR_HEIGHT := 7.1
const BAR_SCALE := 1.7
const ParryRipple := preload("res://entities/enemy/demon/boss/abyss_duelist/parry_ripple.gd")
const STEEL_GLOW := preload("res://art/materials/abyss_aura_blade.tres")
const STREAM_LOOK := preload("res://art/materials/abyss_stream.tres")
## Of the duel: gold, unlike its cuts.
const DUEL_LOOK := preload("res://entities/enemy/demon/boss/abyss_duelist/duel_look.tres")
const Ghost := preload("res://entities/enemy/demon/boss/abyss_duelist/duelist_ghost.gd")
## Hilt and point of each sword it holds, in the space of that part.
const BLADES: Dictionary[String, Array] = {
	"Weapon": [Vector3(0.1, -0.2, 0.3), Vector3(0.45, -1.5, 3.05)],
	"SecondSword": [Vector3(-0.02, -0.16, 0.27), Vector3(-0.52, -1.28, 2.35)],
}
## Metres over the ground its trails are drawn.
const SWEEP_HEIGHT := 1.6
## Metres over a planted sword its thread starts, and how thick the threads are as the channel starts and ends.
const POMMEL := 2.2
const THREAD_THIN := 0.16
const THREAD_THICK := 0.5
## Metres over its feet the middle of its body is, where the light of the planted swords runs, and that place in the
## space of the body.
const HEART := 3.6
const BREAST := Vector3(0.0, 0.75, 0.3)
## Cuts of the hand that holds the second sword.
const LEFT_HAND: Array[StringName] = [&"left_cut", &"cross_left"]
## A pose taken from the one before without going through its rest: its arms are up already.
const CARRIED_POSES: Array[StringName] = [&"final_cut"]
## The cuts of a chain, each with a shape of its own: degrees it leans, share of the reach its blade goes out to, times the
## arc of the move, how deep the blade is against its radius, and metres over the ground its middle is.
const CUT_SHAPES: Array[Array] = [
	[7.0, 0.95, 1.05, 0.3, 1.4],
	[-24.0, 0.74, 1.0, 0.42, 2.0],
	[16.0, 0.85, 1.35, 0.24, 1.7],
	[-14.0, 0.9, 0.8, 0.46, 1.6],
]
## Degrees the two big cuts that end the flurry lean, one each way, to make a cross.
const CROSS_LEAN := 34.0
## Seconds the first of them hangs whole, until the second is through it.
const CROSS_HOLD := 0.62
## Afterimages of a dash or a leap, and the game seconds each stays.
const GHOSTS := 3
const GHOST_TIME := 0.32
## The swords it plants are those off its back: how much bigger, metres they come down from and seconds they take.
const PLANTED_SCALE := 1.6
const PLANTED_DROP := 5.0
const PLANTED_TIME := 0.12

## True while the guard stands: the model wears its red rim by it.
var guarding := false
## True while it whirls round itself.
var spinning := false
## True during the channel of the final duel.
var channeling := false

var _swords: Array[DemonProp] = []
var _bar: DemonCastBar
## A co-op player's copy: how long the channel it shows is, and how far along.
var _bar_seconds := 0.0
var _bar_age := 0.0
var _channel_from := 0.0
## Blows still to come of a chain, 0 when the move is none.
var _blows_left := 0
var _fires: Dictionary[String, AbyssBladeFire] = {}
## Fire and smoke round it while it is in the air.
var _wake: Array[AbyssSparks] = []
var _cuts_shown := 0
## Planted swords still in the air, and the game seconds each has fallen.
var _falling_steel: Dictionary = {}
var _threads: Dictionary[DemonProp, DemonBeam] = {}
var _ties: Array[DemonBeam] = []
## The ground of the turn it whirls through, which goes along with it, and when that turn was marked.
var _spin_ground: DemonArea
var _spin_marked := 0.0
var _spin_from := 0.0
## Whoever its leap goes over.
var _flown_over: PhysicsBody3D
var _spin_seconds := 1.0
var _pulse_left := 0.0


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


## How far through the channel of the final duel it is, 0 to 1.
func channel_share() -> float:
	return clampf((move_time - _channel_from) / maxf(move.duration, 0.01), 0.0, 1.0) if channeling and move != null else 0.0


## Whether the ring of a duel stands.
func is_dueling() -> bool:
	return placed().any(func(thing: Node) -> bool: return thing is DuelRing)


func perform(m: DemonBossMove, target: Node3D) -> void:
	_blows_left = 0
	_cuts_shown = 0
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
	last.ground = DemonBossMove.Ground.LINE
	last.size *= own().chop_reach
	last.width = own().chop_width
	last.cue = CHAIN_END
	_chain_cut(cuts - 1, m.gap * (cuts - 1), last, target, last.pose)


## One cut on the heels of the other: the first is told in full, the rest only as long as the one before lets them, and
## the last ones reach farther.
func _twin_flurry(m: DemonBossMove, target: Node3D) -> void:
	var cuts := m.hits + extra_cuts()
	_blows_left = cuts
	var lands := m.windup
	for i in cuts:
		var cut := m.duplicate() as DemonBossMove
		var is_big := i >= cuts - own().flurry_big_cuts
		if i > 0:
			cut.windup = own().flurry_windup * (own().big_cut_time if is_big else 1.0)
			lands += m.gap * (own().big_cut_time if is_big else 1.0)
		if is_big:
			cut.size *= own().big_cut_size
			cut.power *= own().big_cut_power
			cut.strength = minf(m.strength * 1.6, 1.6)
			cut.cue = CHAIN_END if i == cuts - 1 else CHAIN_BIG
		_chain_cut(i, lands - cut.windup, cut, target, (&"cross_left" if i == cuts - 1 else &"cross_right") if is_big else &"")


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
	if stage >= 2:
		return &"left_cut"
	return &"rise_cut" if index % 4 == 1 else &"back_cut"


func _step_after(target: Variant) -> Vector3:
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
	beat(own().guard_raise, func() -> void:
		guarding = true
		_burn_low(0.5))
	beat(own().guard_raise + m.duration, _lower_guard)


func _lower_guard() -> void:
	guarding = false
	_burn_low(0.0)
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
	_burn_low(0.0)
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
	# Only the cut after it is felt: there is no such cue.
	dash.cue = &"dash"
	strike(0.0, dash, func() -> DemonArea:
		var way := _way_to(target)
		path.append(DemonArea.line(feet(), way, clear_way(way, gap_to(target) + own().pierce_past), m.width))
		return path[0])
	slide(m.windup, own().dash_time, func() -> Vector3: return floor_spot(path[0].origin + path[0].way * path[0].reach))
	_leave_ghosts(m.windup, own().dash_time)
	var cut := m.duplicate() as DemonBossMove
	cut.ground = DemonBossMove.Ground.CONE
	cut.pose = &"pivot_cut"
	strike(m.windup + own().dash_time, cut, func() -> DemonArea: return ground_of(cut, target))


func _sword_wave(m: DemonBossMove, target: Node3D) -> void:
	_tell(0.0, m, func() -> DemonArea: return _wave_ground(m, target), func(area: DemonArea) -> void:
		var wave := WAVE.instantiate() as DuelistWave
		place(wave, area.origin)
		wave.told_by = self
		var blow := strike_of(m.power)
		blow.push = m.push
		wave.send(area.origin, area.way, own().wave_speed, area.reach, m.width * 0.5, blow, boss().blow_material, look_of_fx(),
				own().wave_depth)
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
		_glow_blade("Weapon", crouch + m.windup, 1.5)
		AbyssSparks.gather(get_parent(), feet() + Vector3.UP * 0.5, 2.8, crouch, 20, look_of_fx()))
	var cleave := m.duplicate() as DemonBossMove
	var seal := _standing_seal()
	var spot: Array[DemonArea] = []
	strike(crouch, cleave, func() -> DemonArea:
		face(target.global_position)
		lift = own().leap_height
		_fly_over(target)
		_trail_fire(true)
		AbyssFire.rise(get_parent(), feet(), 2.6, 1.1, look_of_fx(), 0.45)
		spot.append(DemonArea.circle(_cleave_spot(target, seal), m.size))
		return spot[0])
	slide(crouch + 0.1, m.windup - 0.25, func() -> Vector3:
		var way := spot[0].origin - feet()
		return floor_spot(spot[0].origin - way.limit_length(0.0 if is_instance_valid(seal) else own().leap_short)))
	_leave_ghosts(crouch + 0.05, 0.3)
	beat(crouch + m.windup - 0.15, func() -> void:
		_leave_ghost()
		lift = 0.0
		if is_instance_valid(target):
			face(target.global_position)
			if is_instance_valid(seal):
				# As far as the seal lies from the target now.
				var gap := _flat_length(target.global_position - seal.global_position)
				cleave.push = clampf(gap, own().throw_least, own().throw_most)
		_show_fall(spot[0].origin))
	beat(crouch + m.windup + 0.1, _stop_flying)


## In the air its body goes over whoever stands below instead of shoving it along.
func _fly_over(body: Node3D) -> void:
	_stop_flying()
	_flown_over = body as PhysicsBody3D
	if _flown_over == null:
		return
	add_collision_exception_with(_flown_over)
	_flown_over.add_collision_exception_with(self)


func _stop_flying() -> void:
	_trail_fire(false)
	if is_instance_valid(_flown_over):
		remove_collision_exception_with(_flown_over)
		_flown_over.remove_collision_exception_with(self)
	_flown_over = null


## Its seal, still waiting on the ground. Null when there is none.
func _standing_seal() -> DuelistTrap:
	for thing in placed():
		var trap := thing as DuelistTrap
		if trap != null and not trap.is_set_off():
			return trap
	return null


## Where the leap comes down: on the target, or past it when a seal waits on its other side.
func _cleave_spot(target: Node3D, seal: DuelistTrap) -> Vector3:
	var at := aim_point(target)
	if not is_instance_valid(seal) or not _is_hero(target):
		return floor_spot(at)
	var away := (at - seal.global_position) * Vector3(1.0, 0.0, 1.0)
	away = away.normalized() if away.length_squared() > 0.01 else -_way_to(target)
	var past := floor_spot(at + away * own().leap_past)
	# A rock or the barrier behind the target: then it comes down on it as ever.
	return past if (past - at).dot(away) >= own().leap_past_room else floor_spot(at)


## The mark stays from the first turn to the last. It walks after the target as it whirls, and the mark goes along.
func _spin(m: DemonBossMove, target: Node3D) -> void:
	_blows_left = m.hits
	_spin_seconds = m.gap * (m.hits - 1) + 0.2
	beat(m.windup, func() -> void:
		spinning = true
		_trail_sword(true)
		_spin_from = move_time)
	strike(0.0, m, func() -> DemonArea: return _turn_ground(m, target))
	var turn := m.duplicate() as DemonBossMove
	turn.windup = m.gap
	var last := turn.duplicate() as DemonBossMove
	last.cue = CHAIN_BIG
	for i in m.hits - 1:
		var now := last if i == m.hits - 2 else turn
		strike(m.windup + m.gap * i, now, func() -> DemonArea: return _turn_ground(now, target))
	beat(m.windup + m.gap * (m.hits - 1) + 0.2, func() -> void:
		spinning = false
		_trail_sword(false)
		_spin_ground = null)


func _turn_ground(m: DemonBossMove, target: Node3D) -> DemonArea:
	_spin_ground = ground_of(m, target)
	_spin_marked = move_time
	return _spin_ground


## How far through the whirl it is, 0 to 1.
func spin_share() -> float:
	return clampf((move_time - _spin_from) / maxf(_spin_seconds, 0.01), 0.0, 1.0) if spinning else 0.0


## After the target, faster and faster, its ground with it.
func _whirl_on() -> void:
	if is_instance_valid(_target) and gap_to(_target) > own().spin_stop:
		var way := _way_to(_target)
		var pace := lerpf(own().spin_speed, own().spin_speed_end, spin_share())
		velocity.x = way.x * pace
		velocity.z = way.z * pace
	if _spin_ground == null or not _marks.has(_spin_ground):
		return
	_spin_ground.carry_to(feet(), move_time - _spin_marked)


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
	_leave_ghosts(m.windup, own().backstep_time)
	hold(m.windup + own().backstep_time + m.recover)


## Out of the backstep it leaps at once, whatever the leap's own turn and range say.
func _after_move(done: DemonBossMove) -> void:
	super(done)
	if done.id != &"backstep_trap" or is_dead or not is_instance_valid(_target):
		return
	start_move_id(&"sky_cleave", _target)


## The ring grows while it points its sword, and binds once it has.
func _duel(m: DemonBossMove, target: Node3D) -> void:
	beat(0.0, func() -> void:
		take_pose(m.pose, m.windup)
		_glow_blade("Weapon", m.windup, 0.6)
		var ring := RING.instantiate() as DuelRing
		place(ring, (feet() + target.global_position) * 0.5)
		var sword := find_child("BackSword2", true, false) as MeshInstance3D
		ring.open(m.size, m.windup, m.duration, sword.mesh if sword != null else null)
		_ripple(feet() + Vector3.UP * HEART, 4.0, DUEL_LOOK))
	beat(m.windup, func() -> void:
		show_blow()
		feel(&"duel")
		for body: Node3D in [self, target]:
			if is_instance_valid(body):
				AbyssRupture.burst(get_parent(), body.global_position * Vector3(1.0, 0.0, 1.0), 2.0, 6, DUEL_LOOK, 0.6)
				AbyssSparks.throw(get_parent(), AbyssSparks.Kind.EMBER, body.global_position + Vector3.UP * 0.2, Vector3.UP, 16, DUEL_LOOK, 9.0, 25.0, 0.8))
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
		feel(&"swords_planted")
		_plant_swords()
		_tie_swords(m.duration)
		take_pose(&"gather", own().gather_raise)
		charge_on("Body", m.duration, 3.2, BREAST)
		channeling = true
		_pulse_left = 0.0
		_channel_from = move_time
		_show_bar(m.duration))
	var done := own().plant_windup + m.duration
	beat(done, func() -> void:
		_end_channel()
		_ripple(feet() + Vector3.UP * HEART, 7.0))
	# Its arms stay up between the two: see CARRIED_POSES.
	strike(done, m, func() -> DemonArea: return ground_of(m, target))


## The bar over its head while it channels, so many seconds long.
func _show_bar(seconds: float) -> void:
	CoopMode.act_out(self, &"_show_bar", [seconds])
	_bar_seconds = seconds
	_bar_age = 0.0
	_bar = CAST_BAR.instantiate() as DemonCastBar
	add_child(_bar)
	_bar.position.y = BAR_HEIGHT
	_bar.scale = Vector3.ONE * BAR_SCALE


func _drop_bar() -> void:
	CoopMode.act_out(self, &"_drop_bar", [])
	if is_instance_valid(_bar):
		_bar.queue_free()
	_bar = null


## On a co-op player's machine, which runs no physics of the boss (CoopPuppet): the bar fills, and the planted swords,
## whose copies arrive bare, are given their steel.
func roll_along(delta: float) -> void:
	delta *= TimeManager.arena_scale_for(self)
	if is_instance_valid(_bar):
		_bar_age += delta
		_bar.show_progress(_bar_age / maxf(_bar_seconds, 0.01))
	var index := 0
	for node in get_tree().get_nodes_in_group(&"enemy"):
		var sword := node as DemonProp
		if sword == null or sword.data == null or sword.data.id != &"planted_sword":
			continue
		var stand := sword.get_node_or_null(^"Model")
		if stand != null and not stand.has_node(^"Steel"):
			_forge(sword, index)
		index += 1
	_drop_steel(delta)


func _plant_swords() -> void:
	for i in 3:
		var sword := own().sword_scene.instantiate() as DemonProp
		place(sword, floor_spot(feet() + _facing().rotated(Vector3.UP, TAU * i / 3.0) * own().sword_distance))
		_swords.append(sword)
		_forge(sword, i)
		sword.broken.connect(_on_sword_broken.bind(sword))


## Gives a planted sword the shape of the one that is gone from its back, coming down out of the air.
func _forge(sword: DemonProp, index: int) -> void:
	# The straight one: the other two are made slanted, as they hang.
	var worn := find_child("BackSword2", true, false) as MeshInstance3D
	var stand := sword.get_node_or_null(^"Model") as Node3D
	if worn == null or stand == null:
		return
	for plain: Node3D in stand.get_children():
		plain.hide()
	var steel := MeshInstance3D.new()
	steel.name = "Steel"
	steel.mesh = worn.mesh
	steel.scale = Vector3.ONE * PLANTED_SCALE
	steel.rotation = Vector3(0.14, TAU * index / 3.0, 0.0)
	stand.add_child(steel)
	var glow := MeshInstance3D.new()
	glow.mesh = worn.mesh
	glow.material_override = STEEL_GLOW
	glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	glow.add_to_group(HitReactionManager.NO_FLASH_GROUP)
	steel.add_child(glow)
	look_of_fx().paint(glow)
	_falling_steel[steel] = 0.0
	_drop_steel(0.0)


func _drop_steel(delta: float) -> void:
	for steel: Variant in _falling_steel.keys():
		if not is_instance_valid(steel):
			_falling_steel.erase(steel)
			continue
		_falling_steel[steel] += delta
		var share := minf(_falling_steel[steel] / PLANTED_TIME, 1.0)
		(steel as Node3D).position = Vector3.UP * (PLANTED_DROP * (1.0 - share) - 0.3)
		if share >= 1.0:
			_falling_steel.erase(steel)


func _on_sword_broken(sword: DemonProp) -> void:
	AbyssSparks.throw(get_parent(), AbyssSparks.Kind.CHIP, sword.global_position + Vector3.UP * 1.4, Vector3.UP, 22, look_of_fx(), 9.0, 70.0, 0.4)
	_swords.erase(sword)
	_cut_thread(sword)
	if not channeling:
		return
	if not _swords.is_empty():
		feel(&"sword_broken")
		return
	feel(&"swords_gone")
	# Only the move is lost: it fights on at once.
	_end_channel()
	_drop_pose()
	_drop_charges()
	_beats.clear()
	_ends_at = move_time


func _end_channel() -> void:
	channeling = false
	_drop_bar()
	for sword: Variant in _threads.keys():
		_cut_thread(sword)
	for tie: Variant in _ties:
		if is_instance_valid(tie):
			(tie as DemonBeam).snap_off()
	_ties.clear()
	_burn_low(0.0)
	var standing := _swords.duplicate()
	_swords.clear()
	for sword: DemonProp in standing:
		remove_thing(sword, &"BOSS_GONE")


func get_taken_mult(info: DamageInfo = null) -> float:
	return super(info) * (own().channel_taken if channeling else 1.0)
#endregion


#region Effects
## The fire of the sword that is about to cut.
func show_windup(m: DemonBossMove, area: DemonArea) -> void:
	match m.id:
		&"guard":
			# The blow it caught runs up the blade from the hilt and is thrown back.
			_glow_blade("Weapon", m.windup, 1.2, true)
		&"pierce":
			_glow_blade("Weapon", m.windup, 1.0)
			if area.shape == DemonArea.Shape.LINE:
				AbyssSparks.gather(get_parent(), feet() + Vector3.UP * 0.4, 2.2, m.windup, 16, look_of_fx())
			else:
				_show_pivot()
		&"final_duel":
			_glow_blade("Weapon", m.windup, 1.6)
		_:
			_glow_blade("SecondSword" if LEFT_HAND.has(m.pose) else "Weapon", m.windup, 1.2 if m.pose == &"strike" or _is_big(m) else 0.75)


## The ground answers in show_hit, move by move: no spikes of its own accord.
func burst(_area: DemonArea) -> void:
	pass


func show_hit(m: DemonBossMove, area: DemonArea) -> void:
	_blows_left -= 1
	match m.id:
		&"sky_cleave":
			_show_landing(area)
		&"pierce" when area.shape == DemonArea.Shape.LINE:
			_show_thrust(area)
		&"sword_wave":
			# The blade it sends off is the trail of this cut.
			return
		&"spin":
			_show_turn(area, m.hits - 1 - _blows_left)
		&"final_duel":
			_show_final_cut(area)
		&"three_cuts" when m.pose == &"strike":
			_show_chop(area)
		&"twin_flurry" when _is_big(m):
			_show_cross(area)
		_:
			# Each cut runs the way its arm does, so one chain goes from side to side.
			_show_cut(area, 1.0 if m.pose == &"sweep" else -1.0, m.strength)
	_cuts_shown += 1


func _is_big(m: DemonBossMove) -> bool:
	return m.id == &"twin_flurry" and _blows_left < own().flurry_big_cuts


## One cut of a chain: a blade of its own shape, and the scorched band it leaves at the edge of the ground it covers.
func _show_cut(area: DemonArea, side: float, weight: float) -> void:
	var shape := CUT_SHAPES[_cuts_shown % CUT_SHAPES.size()]
	var radius: float = area.reach * shape[1]
	var arc: float = minf(area.arc_deg * shape[2], 170.0)
	var middle := area.origin + Vector3.UP * (shape[4] as float)
	AbyssBlade.sweep(get_parent(), middle, area.way, radius, arc * side, look_of_fx(), radius * (shape[3] as float), 0.5,
			_kept_up(shape[0] * side, shape[4], radius, arc)).linger(0.24).with_embers(16)
	_score(area, side, 0.45 + 0.2 * weight)


func _score(area: DemonArea, side: float, weight: float) -> void:
	AbyssScar.arc(get_parent(), area.origin, area.way, area.reach * 0.88, area.arc_deg * 0.95 * side, look_of_fx(), 0.6 + weight) \
			.with_dust(roundi(10.0 * weight), roundi(8.0 * weight)).smoulder(0.7)


## A lean no steeper than keeps the low end of a blade over the ground.
func _kept_up(lean: float, height: float, radius: float, arc_deg: float) -> float:
	var aside := radius * sin(minf(deg_to_rad(arc_deg) * 0.5, PI * 0.5))
	var most := rad_to_deg(asin(clampf((height - 0.3) / maxf(aside, 0.1), 0.0, 1.0)))
	return clampf(lean, -most, most)


## Straight down in front of it: the blade comes over its head, and the force of it runs on along the ground to the end of
## the strip.
func _show_chop(area: DemonArea) -> void:
	var radius := area.reach * 0.58
	AbyssBlade.sweep(get_parent(), area.origin + Vector3.UP * 1.6 + area.way * 0.6, area.way, radius, 125.0, look_of_fx(), radius * 0.4, 0.55, 90.0,
			0.12, 42.0).linger(0.3).with_embers(16, 9.0)
	var from := area.origin + area.way * area.reach * 0.3
	AbyssBlade.thrust(get_parent(), from + Vector3.UP * 0.35, area.way, area.reach * 0.7, area.width * 0.55, look_of_fx(), 0.7, 0.14) \
			.after(0.05).linger(0.28).with_embers(16, 12.0)
	AbyssFlash.light(get_parent(), area.origin + area.way * 2.5 + Vector3.UP * 1.5, look_of_fx(), 8.0, 4.0)
	AbyssScar.line(get_parent(), area.origin + area.way * 1.2, area.way, area.reach - 1.2, look_of_fx(), area.width * 0.75).with_dust(10, 14).smoulder(1.3)
	_throw_stones(from, area.way, area.reach * 0.65, 16)


## Stones off the ground on both sides of a cut.
func _throw_stones(from: Vector3, way: Vector3, length: float, count: int) -> void:
	var points := PackedVector3Array()
	for i in 8:
		points.append(from + way * length * i / 7.0)
	AbyssRupture.loose(get_parent(), points, way, look_of_fx(), 0.9).with_stones(0, count, way)


## The two that end the flurry lie across each other. The first hangs until the second is there, and where they meet the
## force flies out.
func _show_cross(area: DemonArea) -> void:
	var is_last := _blows_left == 0
	var side := -1.0 if is_last else 1.0
	var radius := area.reach * 0.62
	var middle := area.origin + Vector3.UP * 2.3 + area.way * area.reach * 0.18
	AbyssBlade.sweep(get_parent(), middle, area.way, radius, 110.0 * side, look_of_fx(), radius * 0.36, 0.7,
			_kept_up(CROSS_LEAN * side, 2.3, radius, 110.0)).linger(0.35).held(0.12 if is_last else CROSS_HOLD).with_embers(20, 9.0)
	_score(area, side, 0.7)
	if not is_last:
		return
	var heart := middle + area.way * radius * 0.95
	_ripple(heart, 4.0)
	AbyssFlash.light(get_parent(), heart, look_of_fx(), 10.0, 5.0)
	AbyssSparks.throw(get_parent(), AbyssSparks.Kind.CHIP, heart, area.way + Vector3.UP * 0.3, 26, look_of_fx(), 13.0, 50.0, 0.4)
	AbyssSparks.throw(get_parent(), AbyssSparks.Kind.EMBER, heart, area.way + Vector3.UP * 0.2, 22, look_of_fx(), 12.0, 60.0, 0.3)


## The dash: a lance of light along it, dust drawn after, sparks where the point goes in.
func _show_thrust(area: DemonArea) -> void:
	AbyssBlade.thrust(get_parent(), area.origin + Vector3.UP * SWEEP_HEIGHT, area.way, area.reach, area.width * 0.8, look_of_fx(), 0.6,
			own().dash_time * 0.8).linger(0.25).with_embers(18, 12.0)
	var points := PackedVector3Array()
	var ways := PackedVector3Array()
	for i in 8:
		points.append(area.point_at((i + 0.5) / 8.0, 0.7 if i % 2 == 0 else -0.7) + Vector3.UP * 0.25)
		ways.append((area.way * 0.9 + Vector3.UP * 0.35).normalized())
	AbyssSparks.throw_from(get_parent(), AbyssSparks.Kind.SMOKE, points, ways, 16, look_of_fx(), 5.0, 15.0)
	AbyssScar.line(get_parent(), area.origin + area.way, area.way, area.reach - 1.0, look_of_fx(), 0.9, own().dash_time * 0.8).with_dust(6)
	var who := hero()
	if who != null and area.touches(who.global_position, 0.5):
		AbyssSparks.throw(get_parent(), AbyssSparks.Kind.EMBER, who.global_position + Vector3.UP * 1.2, area.way, 26, look_of_fx(), 16.0, 22.0)


## It brakes and turns at the end of its dash: a small sickle round its feet.
func _show_pivot() -> void:
	AbyssBlade.sweep(get_parent(), feet() + Vector3.UP * 0.7, _facing(), 2.0, -230.0, look_of_fx(), 0.7, 0.3, 0.0, 0.2).linger(0.25).with_embers(14, 5.0)
	DemonDust.puff_at(get_parent(), feet() + Vector3.UP * 0.2, look_of_fx(), 8, 1.2)


## Afterimages along a dash or a leap.
func _leave_ghosts(start: float, seconds: float) -> void:
	for i in GHOSTS:
		beat(start + seconds * i / GHOSTS, _leave_ghost)


func _leave_ghost() -> void:
	CoopMode.act_out(self, &"_leave_ghost", [])
	var model := get_node_or_null(^"Model") as Node3D
	if model == null or in_dark:
		return
	var ghost := Ghost.new()
	get_parent().add_child(ghost)
	ghost.stand_in_for(model, GHOST_TIME)


## One turn of the whirl. Each starts further round, stands at another height and is deeper than the one before, so it
## winds up like a storm; the last one throws a low wave out over the ground.
func _show_turn(area: DemonArea, index: int) -> void:
	var is_last := _blows_left == 0
	var way := _facing().rotated(Vector3.UP, TAU * index / 3.0)
	var share := spin_share()
	var height := 0.9 + 0.55 * (index % 3)
	var lean := [6.0, -9.0, 3.0][index % 3] as float
	# Hung on the boss: it walks while it turns.
	AbyssBlade.sweep(get_parent(), area.origin + Vector3.UP * height, way, area.reach * (1.0 if is_last else 0.82 + 0.06 * (index % 3)),
			-320.0 if is_last else -230.0, look_of_fx(), lerpf(0.9, 1.7, share), lerpf(0.35, 0.65, share),
			_kept_up(lean, height, area.reach, 180.0), 0.24).linger(0.34 if is_last else 0.16).carried_by(self).with_embers(roundi(lerpf(10.0, 18.0, share)))
	# Dust and embers drawn round its feet the way it turns.
	var points := PackedVector3Array()
	var ways := PackedVector3Array()
	for i in 10:
		var out := way.rotated(Vector3.UP, TAU * i / 10.0)
		points.append(area.origin + out * area.reach * 0.5 + Vector3.UP * 0.2)
		ways.append((out.cross(Vector3.DOWN) + out * 0.3 + Vector3.UP * 0.35).normalized())
	AbyssSparks.throw_from(get_parent(), AbyssSparks.Kind.SMOKE, points, ways, roundi(lerpf(6.0, 12.0, share)), look_of_fx(), 5.0, 12.0)
	if not is_last:
		return
	AbyssShock.roll(get_parent(), area.origin + Vector3.UP * 0.05, area.reach * 1.15, look_of_fx(), 0.8, 0.4)


## Both hands down: the streak of the sword is there before the blow is.
func _show_fall(at: Vector3) -> void:
	var way := _facing()
	AbyssBlade.sweep(get_parent(), at + Vector3.UP * 2.4 - way * 2.2, way, 4.6, 135.0, look_of_fx(), 1.7, 0.6, 90.0, 0.13, 48.0) \
			.linger(0.4).with_embers(20, 12.0)


## The cleave comes down: a low cone of fire under a pillar with a white heart, stones thrown out all round.
func _show_landing(area: DemonArea) -> void:
	var look := look_of_fx()
	var at := area.origin
	var way := _facing()
	AbyssFlash.light(get_parent(), at + Vector3.UP * 2.0, look, 12.0, 6.0, 0.45)
	AbyssFire.rise(get_parent(), at, 1.7, area.reach * 0.62, look, 0.5)
	AbyssFire.rise(get_parent(), at, 7.0, 1.0, look, 0.75)
	AbyssShock.roll(get_parent(), at + Vector3.UP * 0.05, area.reach, look, 0.9, 0.35)
	AbyssScar.arc(get_parent(), at, way, area.reach * 0.5, 358.0, look, area.reach * 0.95, 0.08).with_dust(10, 16).smoulder(1.4)
	var points := PackedVector3Array()
	for i in 9:
		points.append(at + way.rotated(Vector3.UP, i * 2.4) * area.reach * 0.6 * sqrt((i + 0.5) / 9.0))
	AbyssRupture.loose(get_parent(), points, way, look, 1.1).with_stones(0, 26)
	AbyssSparks.throw(get_parent(), AbyssSparks.Kind.EMBER, at + Vector3.UP * 0.4, Vector3.UP, 26, look, 14.0, 55.0, 0.6)


## Fire and black smoke roll off it while it is in the air.
func _trail_fire(on: bool) -> void:
	CoopMode.act_out(self, &"_trail_fire", [on])
	if on and _wake.is_empty():
		for kind: AbyssSparks.Kind in [AbyssSparks.Kind.EMBER, AbyssSparks.Kind.SMOKE]:
			var trail := AbyssSparks.stream(get_node(^"Model"), kind, 26 if kind == AbyssSparks.Kind.EMBER else 14, look_of_fx())
			trail.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
			trail.emission_sphere_radius = 0.9
			trail.position = Vector3.UP * 2.2
			trail.tangential_accel_min = 6.0
			trail.tangential_accel_max = 12.0
			trail.initial_velocity_min = 0.5
			trail.initial_velocity_max = 2.0
			_wake.append(trail)
	for trail in _wake:
		trail.flow(on)


## The cut across the whole ground: fire bursts out of its body, three blades one inside the other sweep past, broken
## swords fly on the way it went, and the ground splits open in a fan with crystal forced out along the push.
func _show_final_cut(area: DemonArea) -> void:
	var look := look_of_fx()
	var over := area.origin + Vector3.UP * SWEEP_HEIGHT
	AbyssFlash.light(get_parent(), feet() + area.way * 2.5 + Vector3.UP * 2.5, look, 18.0, 8.0, 0.6)
	AbyssFire.rise(get_parent(), feet(), 6.0, 1.7, look, 0.7)
	AbyssShock.roll(get_parent(), feet() + Vector3.UP * 0.05, area.reach * 0.75, look, 1.2, 0.45)
	AbyssBlade.sweep(get_parent(), over + Vector3.UP * 0.5, area.way, area.reach, area.arc_deg, look, 4.2, 1.3, 4.0, 0.26) \
			.linger(0.5).with_embers(34, 13.0).with_chips(30, 15.0)
	AbyssBlade.sweep(get_parent(), over + Vector3.UP * 1.2, area.way, area.reach * 0.72, area.arc_deg * 0.9, look, 2.2, 0.8, 11.0, 0.22).linger(0.4).after(0.05)
	AbyssBlade.sweep(get_parent(), over, area.way, area.reach * 0.5, area.arc_deg * 1.1, look, 1.5, 0.6, -6.0, 0.2).linger(0.35).after(0.09)
	AbyssRupture.burst(get_parent(), area.origin + area.way * 1.2, area.reach - 1.2, 7, look, 1.25, area.way, area.arc_deg * 0.9) \
			.with_stones(22, 30, area.way).with_crystals(16, area.way, 2.9).with_embers(34, 10).smoulder(2.4)
	AbyssScar.arc(get_parent(), area.origin, area.way, area.reach * 0.9, area.arc_deg * 0.95, look, 1.7, 0.24).with_dust(12, 10).smoulder(1.8)


## Steel on steel: sparks fly back from where the sword was caught.
func _show_parry() -> void:
	var who := hero()
	var way := _way_to(who) if who != null else _facing()
	var at := feet() + way * 1.5 + Vector3.UP * 2.0
	_ripple(at, 3.2)
	AbyssFlash.light(get_parent(), at, look_of_fx(), 7.0, 5.0, 0.2)
	_model().jolt(1.0)
	feel(&"parry")
	AbyssSparks.throw(get_parent(), AbyssSparks.Kind.EMBER, at, way + Vector3.UP * 0.35, 26, look_of_fx(), 13.0, 48.0)


func _ripple(at: Vector3, width: float, look: DemonFxLook = null) -> void:
	var ring := ParryRipple.new()
	get_parent().add_child(ring)
	ring.play(at, look if look != null else look_of_fx(), width)


## The fire of one of its swords, made the first time it burns.
func _fire_of(part_name: String) -> AbyssBladeFire:
	if _fires.has(part_name):
		return _fires[part_name]
	var part := find_child(part_name, true, false) as Node3D
	if part == null:
		return null
	_fires[part_name] = AbyssBladeFire.hang_on(part, BLADES[part_name][0], BLADES[part_name][1], look_of_fx())
	return _fires[part_name]


func _glow_blade(part_name: String, seconds: float, strength: float, runs_up: bool = false) -> void:
	CoopMode.act_out(self, &"_glow_blade", [part_name, seconds, strength, runs_up])
	var fire := _fire_of(part_name)
	if fire != null:
		fire.charge(seconds, strength, runs_up)


## The same for a staged scene: the fire runs up the blade.
func show_blade_fire(part_name: String, seconds: float, strength: float) -> void:
	_glow_blade(part_name, seconds, strength, true)


func _trail_sword(on: bool) -> void:
	CoopMode.act_out(self, &"_trail_sword", [on])
	var fire := _fire_of("Weapon")
	if fire != null:
		fire.trail_on(on)


func _burn_low(strength: float) -> void:
	CoopMode.act_out(self, &"_burn_low", [strength])
	var fire := _fire_of("Weapon")
	if fire != null:
		fire.burn_low(strength)


func _drop_charges() -> void:
	super()
	for fire: AbyssBladeFire in _fires.values():
		fire.put_out()


## The planted swords crack the ground, are joined to one another, and each feeds a wound stream of power into its breast.
func _tie_swords(seconds: float) -> void:
	_burn_low(0.7)
	for i in _swords.size():
		var sword := _swords[i]
		var next := _swords[(i + 1) % _swords.size()]
		AbyssRupture.burst(get_parent(), sword.global_position, 1.8, 5, look_of_fx(), 0.8).with_stones(5, 8).smoulder(2.0)
		var between := (next.global_position - sword.global_position) * Vector3(1.0, 0.0, 1.0)
		AbyssRupture.along(get_parent(), sword.global_position, between.normalized(), between.length(), look_of_fx(), 0.55, 0.4).smoulder(seconds)
		# Into its body, not the hand that holds the sword.
		_threads[sword] = _stream_between(sword, self, seconds, THREAD_THIN, Vector3.UP * HEART)
		_ties.append(_stream_between(sword, next, seconds, THREAD_THIN * 0.7, Vector3.UP * POMMEL))


func _stream_between(from: Node3D, to: Node3D, seconds: float, thick: float, to_lift: Vector3) -> DemonBeam:
	var stream := DemonBeam.link(get_parent(), from, to, look_of_fx(), seconds, thick).wind(STREAM_LOOK, look_of_fx())
	stream.set_lifts(Vector3.UP * POMMEL, to_lift)
	return stream


func _cut_thread(sword: Variant) -> void:
	var thread: Variant = _threads.get(sword)
	_threads.erase(sword)
	if is_instance_valid(thread):
		(thread as DemonBeam).snap_off()
#endregion


#region Broken armour, the second sword, the fall
func _model() -> AbyssDuelistModel:
	return find_child("AbyssDuelistModel", true, false) as AbyssDuelistModel


## Pieces of its armour fly and it goes down on its sword.
func _start_armor_break_transition() -> void:
	var breaks := not phase_broken
	super()
	if not breaks or is_burst_due():
		return
	_model().stagger(_transition_timer)
	feel(&"armour")
	var chest := feet() + Vector3.UP * HEART
	AbyssSparks.throw(get_parent(), AbyssSparks.Kind.CHIP, chest, Vector3.UP - _facing() * 0.4, 34, look_of_fx(), 11.0, 75.0, 0.9)
	AbyssSparks.throw(get_parent(), AbyssSparks.Kind.EMBER, chest, Vector3.UP, 24, look_of_fx(), 9.0, 80.0, 0.6)
	_ripple(chest, 5.0)
	AbyssFlash.light(get_parent(), chest, look_of_fx(), 10.0, 5.0, 0.35)
	AbyssRupture.burst(get_parent(), feet() + _facing() * 1.2, 2.4, 6, look_of_fx(), 0.7).with_stones(6, 8).smoulder(_transition_timer)


## It is up again, and burns.
func _on_transition_finished() -> void:
	super()
	if is_dead or not _model().is_staggered():
		return
	AbyssFire.rise(get_parent(), feet(), 5.0, 1.5, look_of_fx(), 0.7)
	AbyssShock.roll(get_parent(), feet() + Vector3.UP * 0.05, 5.0, look_of_fx(), 1.0, 0.4)
	AbyssFlash.light(get_parent(), feet() + Vector3.UP * 2.5, look_of_fx(), 12.0, 5.0, 0.5)
	feel(&"rage")


func _on_stage(new_stage: int) -> void:
	super(new_stage)
	if new_stage == 2:
		_glow_blade("SecondSword", AbyssDuelistModel.DRAW_TIME, 1.2, true)


## What comes when is told by DuelistFall, which also frees it.
func _play_death_anim() -> void:
	var model := _model()
	if is_ally or model == null or not is_inside_tree():
		super()
		return
	_drop_charges()
	var fall := DuelistFall.new()
	get_parent().add_child(fall)
	fall.begin(self, model, look_of_fx())
#endregion


#region Each tick and the end
func _update_state(delta: float) -> void:
	super(delta)
	_drop_steel(delta)
	if guarding:
		_turn_toward_target(delta)
	if spinning:
		_whirl_on()
	if channeling and move != null:
		var share := (move_time - _channel_from) / maxf(move.duration, 0.01)
		_bar.show_progress(share)
		_beat_heart(delta, share)
		for thread: Variant in _threads.values():
			if is_instance_valid(thread):
				(thread as DemonBeam).width = lerpf(THREAD_THIN, THREAD_THICK, clampf(share, 0.0, 1.0))


## Rings run out of its body as it fills up, closer together toward the end, never more than two a second.
func _beat_heart(delta: float, share: float) -> void:
	_pulse_left -= delta
	if _pulse_left > 0.0:
		return
	_pulse_left = lerpf(1.5, 0.5, share)
	var heart := feet() + Vector3.UP * HEART
	_ripple(heart, lerpf(2.5, 5.5, share))
	AbyssFlash.light(get_parent(), heart, look_of_fx(), 8.0, lerpf(1.5, 4.5, share), _pulse_left * 0.7)
	# Every beat draws power in and shakes embers off its body.
	AbyssSparks.gather(get_parent(), heart, lerpf(3.0, 4.5, share), _pulse_left, roundi(lerpf(10.0, 22.0, share)), look_of_fx())
	AbyssSparks.throw(get_parent(), AbyssSparks.Kind.MOTE, heart, Vector3.UP, roundi(lerpf(6.0, 16.0, share)), look_of_fx(), 5.0, 80.0, 0.6)
	if share > 0.55:
		AbyssRupture.burst(get_parent(), feet(), lerpf(1.5, 3.2, share), 5, look_of_fx(), share * 0.7).with_stones(3, 6)


func take_pose(pose_name: StringName, windup: float) -> void:
	super(pose_name, windup)
	if CARRIED_POSES.has(pose_name):
		pose_wind = 1.0
		_pose_to = _pose_from


func _drop_pose() -> void:
	pose_wind = 0.0
	_pose_to = _pose_from


func _on_cut(cut: DemonBossMove) -> void:
	super(cut)
	guarding = false
	spinning = false
	_spin_ground = null
	_stop_flying()
	lift = 0.0
	_end_channel()
	for thing in placed():
		remove_thing(thing, &"BOSS_GONE")

#endregion
