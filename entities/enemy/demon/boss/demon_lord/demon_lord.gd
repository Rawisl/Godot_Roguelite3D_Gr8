class_name DemonLord
extends DemonBoss
## The last boss of the dark point. Three fights in one:
## - the lord in black armour (LordArmour): slow, heavy blows, after each of which one side of it can be broken open
## - the rite (LordEclipse): out of its armour under a black sun, which burns the ground near it or far from it in turn
## Its HP ends there, and it falls as if it were dead; a while later it rises with all of it back:
## - the true body (LordTrueBody): wings, dashes and leaps close to the ground, and an echo that does its blows again
## Every so often it calls a few demons to its side (LordCall).
## What a move puts down only for itself goes through lend() and is gone with the move, cut short or not.

const PILLAR_GROUP := StonePillars.GROUP
## Game seconds at least between two rings of the barrier in one move.
const SHAKE_GAP := 0.3
const PillarFall := preload("res://levels/dark_point/pillar_fall.gd")
const LordDeath := preload("res://entities/enemy/demon/boss/demon_lord/lord_death.gd")
const EYE := preload("res://entities/enemy/demon/boss/demon_lord/lord_eye.tscn")
## After these the commander gets a rest from what cannot be survived many times.
const GREAT: Array[StringName] = [&"eclipse", &"abyss_eye", &"black_apocalypse", &"pounce"]
const ParryRipple := preload("res://entities/enemy/demon/boss/abyss_duelist/parry_ripple.gd")
## How thick the look of the eye is, and the seconds before it opens it has found whom it looks at.
const GAZE_WIDTH := 0.3
const LOCK_LEAD := 0.8

var armour := LordArmour.new(self)
var eclipse := LordEclipse.new(self)
var true_body := LordTrueBody.new(self)
var fx := LordFx.new(self)
var call_up := LordCall.new(self)
var voice: DemonLordSfx
## The running move has taken its share of the barrier's HP.
var _has_shaken := false
## When in the move the barrier last rang.
var _shaken_at := 0.0

## Called every tick of the running move, with its game seconds.
var _each_tick := Callable()
## Effects that let go when the move is over or cut: lights on its parts and threads.
var _kept: Array[Node] = []
var _model: DemonLordModel
## It lies there as if dead, and the game seconds until it rises.
var _is_down := false
var _down_left := 0.0
## It comes back, before whoever films it or by itself.
var _is_rising := false
var _false_death: LordDeath
var _pools: Array[DemonPool] = []
## Gone into the dark: nothing reaches it.
var _is_gone := false
var _finisher: LordFinisher
## Game seconds until the pillar it broke lies on the ground, below 0 for none, and where that is. Many that fall together
## are felt as one.
var _pillar_lands_in := -1.0
var _pillar_at := Vector3.ZERO


func _ready() -> void:
	_model = find_child("DemonLordModel", true, false) as DemonLordModel
	voice = DemonLordSfx.new()
	super()
	add_child(voice)
	voice.listen_to(self)
	_model.wings_out.connect(func() -> void:
		fx.wings_are_out()
		feel(&"wings_out", true, global_position)
		sound(&"wings_out", global_position))


func own() -> DemonLordData:
	var numbers := data as DemonLordData
	return numbers if numbers != null else DemonLordData.new()


func speaker() -> Node:
	return voice


#region Choice
func _may_use(m: DemonBossMove, gap: float) -> bool:
	if not super(m, gap):
		return false
	# The sword is for the barrier once the rite has begun.
	if stage >= 2 and LordArmour.OPENS.has(m.id):
		return not _is_hero(_target)
	match m.id:
		&"wing_glide":
			return clear_way(_way_to(_target), m.size) >= own().least_glide
		&"eclipse":
			return eclipse.is_due()
		&"execution", &"soul_reap":
			return not GREAT.has(_last_move) and _target.get(&"is_stunned") != true
	return true


## The sun burns as soon as it is due.
func _choose(gap: float) -> DemonBossMove:
	var sun := boss().find_move(&"eclipse")
	if sun != null and _may_use(sun, gap):
		return sun
	return super(gap)


func _on_stage(_new_stage: int) -> void:
	if stage < 3:
		eclipse.begin()
		feel(&"armour_burst", true, global_position)
		fx.armour_goes()
		sound(&"armour_burst", global_position)
		return
	feel(&"body_opens", true, global_position)
	fx.body_opens()
	sound(&"body_opens", global_position)


## Its armour is broken: it is bent double under it until the plates go.
func _start_armor_break_transition() -> void:
	if phase_broken:
		return
	super()
	if is_burst_due():
		return
	_model.strain(_transition_timer)
	fx.armour_cracks(_transition_timer)
	feel(&"armour_crack", true, global_position)
#endregion


#region Moves
func perform(m: DemonBossMove, target: Node3D) -> void:
	_has_shaken = false
	if armour.perform(m, target) or eclipse.perform(m, target):
		return
	if not true_body.perform(m):
		super(m, target)


## Hits the parts of a strip one after the other over some seconds, each body once, and leaves the strip's pool.
func run_strip(start: float, seconds: float, m: DemonBossMove, strip: Array[DemonArea]) -> void:
	var blow: Array[DemonStrike] = []
	along_strip(start, seconds, func() -> DemonArea: return strip[0], func(piece: DemonArea) -> void:
		if blow.is_empty():
			blow.append(strike_of(m.power))
			blow[0].push = m.push
		hit_once(piece, m, blow[0]))
	beat(start + seconds, func() -> void:
		if m.pool_seconds > 0.0:
			lay_pool(strip[0], m))


func land(area: DemonArea, m: DemonBossMove, power: float = 1.0) -> bool:
	shake_barrier(area, m)
	return super(area, m, power)


## Its blows at the commander leave the barrier to shake_barrier().
func strike_of(power: float) -> DemonStrike:
	var blow := super(power)
	var barrier := _get_valid_fortress()
	if hero() != null and not is_ally and barrier != null:
		blow.spared.append(barrier)
	return blow


## What a blow at the commander does to the barrier when it reaches that far: a little of its HP once a move, a ring of
## light every time.
func shake_barrier(area: DemonArea, m: DemonBossMove) -> void:
	var barrier := _get_valid_fortress() as Fortress
	if barrier == null or is_ally or hero() == null or not area.touches(barrier.global_position, _ring_radius(barrier)):
		return
	# A beam that lies on it does not ring every tick.
	if _has_shaken and move_time - _shaken_at < SHAKE_GAP:
		return
	_shaken_at = move_time
	var share: float = own().aftershock_shares.get(m.id, own().aftershock_share)
	# From where the lord stands: the ground of a blow may lie anywhere.
	barrier.take_aftershock(0.0 if _has_shaken else share, own().aftershock_floor, barrier.global_position - global_position, data.id)
	_has_shaken = true


func hit_once(area: DemonArea, m: DemonBossMove, blow: DemonStrike) -> bool:
	shake_barrier(area, m)
	# Asked before the blow: one that fell to it is no longer the hero.
	var who := hero()
	var bled := super(area, m, blow)
	burst(area)
	if bled:
		feel(m.id, true, who.global_position)
	return bled


## So many metres nearer to the commander, no nearer than stay. Up in the air it goes over what stands on the floor, a lamp
## or a pillar, but never over the barrier; land_on_floor() finds it its footing.
func _drift_to_hero(step: float, stay: float = 0.0) -> void:
	var who := hero()
	if who == null:
		return
	var way := (who.global_position - global_position) * Vector3(1.0, 0.0, 1.0)
	face(who.global_position)
	way = way.limit_length(maxf(way.length() - stay, 0.0))
	var spot := feet() + way.limit_length(step)
	if lift <= 0.0 or barrier_gap(spot) < BARRIER_ROOM:
		spot = floor_spot(spot)
	global_position = Vector3(spot.x, global_position.y, spot.z)


func land_on_floor() -> void:
	var spot := floor_spot(feet())
	global_position = Vector3(spot.x, global_position.y, spot.z)


## Without its hammer it strikes with its fists.
func take_pose(pose_name: StringName, windup: float) -> void:
	super(&"slam" if pose_name == &"hammer" and stage > 1 else pose_name, windup)


## A thin thread from the eye to the commander for as long as the eye would catch it: gone once it stands behind
## a pillar.
func _show_gaze(eye: LordEye, seconds: float) -> void:
	var who := hero()
	if who == null:
		return
	var gaze := DemonBeam.link(eye, eye, who, look_of_fx(), seconds + 1.0, 0.0)
	gaze.wind(preload("res://art/materials/abyss_soft_stream.tres"), fx.MAGIC)
	gaze.set_lifts(Vector3.UP * eye.height, Vector3.UP * 1.2)
	keep(gaze)
	_each_tick = func(_delta: float) -> void:
		gaze.width = 0.0 if eclipse.is_hidden(who) else GAZE_WIDTH
#endregion


#region Effects
func show_windup(m: DemonBossMove, area: DemonArea) -> void:
	fx.windup(m, area)


func show_hit(m: DemonBossMove, area: DemonArea) -> void:
	fx.hit(m, area)


## The ground answers in show_hit, move by move: no spikes of its own accord.
func burst(_area: DemonArea) -> void:
	pass


## Each blow sounds of its own (LordFx) and is felt by its own weight (demon_lord_feel.tres).
func _sound_blow() -> void:
	pass


func lay_pool(area: DemonArea, m: DemonBossMove, seconds: float = -1.0) -> DemonPool:
	var pool := super(area, m, seconds)
	_pools.append(pool)
	fx.burn(pool, area, m, seconds if seconds >= 0.0 else m.pool_seconds)
	return pool


## Plays one of its sounds at a place. pace fits a wind-up to a shorter or a longer one.
func sound(cue: StringName, at: Vector3, pace: float = 1.0) -> void:
	voice.play(cue, at, pace)


func model() -> DemonLordModel:
	return _model


## How large it stands, against the size its body was made in. What is measured on that body goes by it.
func big() -> float:
	return (get_node(^"Model") as Node3D).scale.y


## The point before its breast souls are drawn into.
func breast() -> Vector3:
	return global_position + Vector3.UP * (lift + 3.9 * big()) + _facing() * 0.9 * big()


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


#region Its false death
func is_down() -> bool:
	return _is_down


func is_gone() -> bool:
	return _is_gone


## The blow that empties it before its last stage is no kill. One that fights for the commander has only the one life.
func _will_revive() -> bool:
	return (stage < 3 and not is_ally) or super()


func can_be_targeted() -> bool:
	return not _is_down and not _is_gone and super()


func is_hidden_from_towers() -> bool:
	return _is_down or _is_gone or super()


func _on_died() -> void:
	if is_dead:
		return
	if stage < 3 and not is_ally:
		_fall_down()
		return
	super()


## Everything looks and sounds as if it were over, but nothing of a kill is paid.
func _fall_down() -> void:
	if _is_down:
		return
	stop_attack_sequence()
	_is_down = true
	_down_left = own().down_seconds
	# Quiet, as after a last blow.
	AudioManager.duck(own().hush_db, own().down_seconds)
	phase_broken = true
	current_phase = Enums.BossPhase.EXPOSED
	current_armor_hp = 0
	velocity = Vector3.ZERO
	_pass_through()
	_clear_ground()
	sound(&"fall", global_position)
	_model.fall()
	_false_death = LordDeath.new()
	_false_death.start(self, true)
	_tell_hp(0, 0, _get_phase_name())


## What it has put down and what burns goes with it.
func _clear_ground() -> void:
	for thing in placed():
		remove_thing(thing)
	_things.clear()
	for pool: Variant in _pools:
		if is_instance_valid(pool):
			(pool as Node).queue_free()
	_pools.clear()


func is_rising() -> bool:
	return _is_rising


## It stirs. Whoever films the turns of its fight films this one too, and it is up at the burst of it (_burst).
func _come_back() -> void:
	_is_rising = true
	if is_instance_valid(_false_death):
		_false_death.hand_over()
	if is_turn_filmed():
		begin_break()
	else:
		_rise()


## The ash on it goes back to flesh: 1 all of it, 0 none.
func ash_left(share: float) -> void:
	if is_instance_valid(_false_death):
		_false_death.show_ash(share)


func turn_shot() -> StringName:
	return &"RISE_SHOT" if _is_rising else super()


func _burst() -> void:
	if _is_rising:
		_rise()
		return
	super()


## All of its HP comes back, flesh now, and the last stage begins.
func _rise() -> void:
	_is_down = false
	_is_rising = false
	_stand_firm()
	phase_broken = true
	current_phase = Enums.BossPhase.EXPOSED
	max_core_hp += max_armor_hp
	max_armor_hp = 0
	current_armor_hp = 0
	current_core_hp = max_core_hp
	health.max_hp = max_core_hp
	health.hp = max_core_hp
	health.hp_changed.emit(health.hp, health.max_hp)
	if is_instance_valid(_false_death):
		_false_death.undo()
	_false_death = null
	_model.rise()
	_enter_stage(3)
	_rest = own().risen_rest
	_tell_phase(_get_phase_name())
	_tell_hp(0, current_core_hp, _get_phase_name())


## Straight to a stage, for the lab and the tests.
func put_in_stage(number: int) -> void:
	if number < 3 or stage >= 3:
		return
	stop_attack_sequence()
	_clear_ground()
	if stage < 2:
		_enter_stage(2)
	_rise()


func _get_phase_name() -> StringName:
	return &"STAGE_3" if stage >= 3 else super()


func _update_state(delta: float) -> void:
	armour.tick(delta)
	if not _is_down:
		super(delta)
		return
	velocity = Vector3.ZERO
	_down_left -= delta
	if _down_left <= 0.0 and not _is_rising:
		_come_back()


func be_filmed(on: bool) -> void:
	super(on)
	armour.film(on)
	eclipse.film(on)
#endregion


#region Helpers for the moves
## A blow for the commander alone, over one ground or more: nobody else is struck. True when the commander bled.
func strike_hero(areas: Array[DemonArea], m: DemonBossMove, is_sheltered: bool) -> bool:
	show_blow()
	var who := hero()
	var blow := strike_of(m.power)
	blow.is_duel = true
	if who == null or areas.is_empty():
		return false
	if is_sheltered:
		blow.spared.append(who)
	var before := _hero_hp(who)
	for area in areas:
		shake_barrier(area, m)
		blow.spared.append_array(blow.land_in(get_tree(), area))
	var bled := _hero_hp(who) < before
	if bled:
		_afflict(who, m)
	_feel_blow(m, areas[0], bled)
	return bled


## It has hold of the commander, and the rest is shown (LordFinisher). False when the commander cannot be held: it dodges,
## it is down, or it is in town. Whatever the move still had to come is dropped.
func finish_off(who: Node3D, in_chains: bool) -> bool:
	if not who.call(&"grab", self):
		return false
	finish_in(own().finisher_rest)
	pose = &""
	_come_down()
	fx.let_go()
	_finisher = LordFinisher.new()
	get_parent().add_child(_finisher)
	_finisher.take(self, who, in_chains)
	return true


func finisher() -> LordFinisher:
	return _finisher if is_instance_valid(_finisher) else null


## Into the dark, or out of it. Its body stands in nobody's way there.
func vanish(is_gone: bool) -> void:
	if is_gone == _is_gone:
		return
	_is_gone = is_gone
	_model.visible = not is_gone
	if is_gone:
		_pass_through()


## What was put down for the running move stays after all, to go by itself.
func outlast(thing: Node) -> void:
	_lent.erase(thing)
	_things.erase(thing)


## It stays down on its knee while something else strikes for it.
func show_rest() -> void:
	pose_blow = 0.0


## The threads it holds let go.
func snap_threads() -> void:
	for thread: Variant in _kept:
		if is_instance_valid(thread) and thread is DemonBeam:
			(thread as DemonBeam).snap_off()


## Brings a stone pillar down along a blow. False when it had fallen already.
func break_pillar(pillar: Node3D, way: Vector3) -> bool:
	if pillar.get_parent() is RaisedPillar:
		if not pillar.is_in_group(PILLAR_GROUP):
			return false
		outlast(pillar.get_parent())
		(pillar.get_parent() as RaisedPillar).fall(way)
	else:
		var field := StonePillars.find(get_tree())
		if field == null or not field.topple(pillar, way, look_of_fx()):
			return false
	sound(&"pillar_fall", pillar.global_position)
	feel(&"pillar_breaks", true, pillar.global_position)
	if _pillar_lands_in < 0.0:
		_pillar_lands_in = PillarFall.FALL_TIME
		_pillar_at = pillar.global_position
	return true


## Game seconds until the pose that is being wound up is thrown; INF when none is.
func seconds_to_blow() -> float:
	return _pose_to - move_time if _pose_to > _pose_from else INF


func roll_index(count: int) -> int:
	return mini(int(_ai_roll() * count), count - 1)


## Metres from a point to the barrier's line; INF without one.
func barrier_gap(at: Vector3) -> float:
	var fortress := get_tree().get_first_node_in_group(&"fortress") as Node3D
	return _flat_length(at - fortress.global_position) - _ring_radius(fortress) if fortress != null else INF


## Open ground so many metres from somebody, that way or as near to it as there is room; where the lord stands when there is
## none.
func spot_near(who: Node3D, way: Vector3, gap: float) -> Vector3:
	for i in 8:
		var at := who.global_position * Vector3(1.0, 0.0, 1.0) + way.rotated(Vector3.UP, PI * 0.25 * ceilf(i * 0.5) * (1.0 if i % 2 == 0 else -1.0)) * gap
		var spot := floor_spot(at)
		if _flat_length(spot - at) < 0.8:
			return spot
	return feet()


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
	pose = &""


## The model goes up and no body stands in the commander's way; the sword still reaches it.
func _leave_ground(height: float) -> void:
	lift = height
	_pass_through()


func _come_down() -> void:
	lift = 0.0
	_stand_firm()


func _process(delta: float) -> void:
	delta *= TimeManager.arena_scale_for(self)
	fx.tick(delta)
	armour.show(delta)
	eclipse.show()
	call_up.tick(delta)
	if _pillar_lands_in < 0.0:
		return
	_pillar_lands_in -= delta
	if _pillar_lands_in < 0.0:
		feel(&"pillar_lands", true, _pillar_at)


func _tick_move(delta: float) -> void:
	super(delta)
	if move == null:
		return
	if _each_tick.is_valid():
		_each_tick.call(delta)


func take_damage(damage_input: Variant, p_damage_type: Enums.DamageType = Enums.DamageType.PHYSICAL) -> int:
	# Nothing reaches it while its armour bursts, nor as it lies there.
	if _is_down or _is_gone or current_phase == Enums.BossPhase.TRANSITION:
		return 0
	var dealt := super(damage_input, p_damage_type)
	var info := damage_input as DamageInfo
	armour.note_hit(dealt, info)
	return dealt


## A blow on an open side goes into its plate: the HP go with that, all at once.
func _armor_cost(dealt: int, info: DamageInfo) -> int:
	return 0 if armour.is_on_open_side(info) else dealt


func get_taken_mult(info: DamageInfo = null) -> float:
	return super(info) * armour.share_of(info)


func _play_death_anim() -> void:
	if is_ally:
		super()
		return
	voice.fall(get_parent())
	if _model == null or not is_inside_tree():
		super()
		return
	_model.fall()
	LordDeath.new().start(self)


func _after_move(done: DemonBossMove) -> void:
	if stage == 2:
		eclipse.count(done)
	_tidy()


func _on_cut(_cut: DemonBossMove) -> void:
	voice.let_go()
	armour.close()
	if felt != null:
		felt.calm()
	_tidy()


## Slower while a side of its armour is open, so that one can get round it.
func _turn_toward_target(delta: float) -> void:
	super(delta * (own().open_turn if armour.is_open() else 1.0))


func _tidy() -> void:
	vanish(false)
	eclipse.calm()
	_each_tick = Callable()
	_come_down()
	_take_back()
#endregion
