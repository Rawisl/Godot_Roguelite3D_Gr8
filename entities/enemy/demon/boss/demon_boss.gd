class_name DemonBoss
extends StagedBoss
## Base of the dark point's bosses. It walks at the commander, or at the barrier while the commander is inside, and
## between two pauses plays one of the moves in its data (DemonBossMove), picked by range, stage and cooldown with
## the run's seed.
##
## A move is a list of beats: things to do so many game seconds after it began. perform() writes the list as the
## move starts; the base lays out a plain move from its numbers, a boss overrides perform() for the rest:
##     func perform(m: DemonBossMove, target: Node3D) -> void:
##         match m.id:
##             &"pounce": _pounce(m, target)
##             _: super(m, target)
## Beats run on game time, stop with the pause and are dropped when the move is cut short, so a move never needs a
## timer, a tween or an await of its own.
##
## Its armour is made to last as long as its first stage, so the two end together: that is the turn of its fight, which
## a stage films (DemonScene). One that came without armour turns at the same share of its health. With nobody to film it
## the armour breaks as each boss shows it itself, and nothing holds the fight up.

## Metres of room a boss that moves leaves to the barrier, and to a rock or a pillar.
const BODY_ROOM := 1.4
const ROCK_ROOM := 1.6
## Parts a blow that runs along a strip is hit in.
const STRIP_PARTS := 5
const BURST := preload("res://entities/enemy/demon/demon_burst.tscn")
const COLLAPSE_TIME := 0.8
## Game seconds a pull takes the commander.
const PULL_TIME := 0.5
## Metres kept from the barrier's line by anything a move puts down or lands on.
const BARRIER_ROOM := 2.6
## Seconds into the turn of its fight at which what held it in bursts.
const TURN_AT := 1.4

signal move_started(id: StringName)
signal stage_changed(stage: int)

## The running move, null when none, and the game seconds into it.
var move: DemonBossMove
var move_time := 0.0
var stage := 1
## Dark Seals it came with (DemonRules.boss_notches): each makes one thing of its fight stronger.
var notches := 0
## Metres the model floats, for a boss in the air. Its body stays on the ground, where the sword reaches it.
var lift := 0.0
## Holds the game still and shakes the camera at its blows, by DemonBossData.feel. Null until it is in the tree.
var felt: BossFeelPlayer

## What the model shows: a pose, how far it is wound up (0 to 1), and how much of the blow is left (1 to 0).
var pose: StringName = &""
var pose_wind := 0.0
var pose_blow := 0.0

## The commanders its last blow has hurt.
var wounded: Array[Node3D] = []
var _target: Node3D
var _rest := 1.2
var _cooldowns: Dictionary[StringName, float] = {}
var _used: Dictionary[StringName, bool] = {}
var _last_move: StringName = &""
## [game seconds, Callable], in order.
var _beats: Array[Array] = []
var _ends_at := 0.0
var _marks: Array[DemonArea] = []
var _pose_from := 0.0
var _pose_to := 0.0
## Work of the running move still to be done, one piece a tick: see in_turn().
var _turns: Array[Callable] = []
var _slide_from := Vector3.ZERO
var _slide_to := Vector3.ZERO
var _slide_start := 0.0
var _slide_end := -1.0
var _things: Array[Node] = []
var _charges: Array[DemonCharge] = []
## What the running move has put down only for itself: see lend().
var _lent: Array[Node] = []
## Its collision layer and mask while it passes through bodies, null when it stands.
var _solid: Variant = null
## Seconds into the turn of its fight.
var _turn_time := 0.0


func _ready() -> void:
	super()
	var rules := DemonRules.find(get_tree())
	notches = rules.boss_notches() if rules != null and not is_ally else 0
	felt = BossFeelPlayer.new(boss().feel)
	add_child(felt)


## One without plain blows (DemonBossData.ally_moves) could do nothing for the commander.
func can_change_sides() -> bool:
	return not boss().ally_moves.is_empty()


## The numbers of this boss; plain defaults for one built without DemonBossData, as in a test.
func boss() -> DemonBossData:
	var own := data as DemonBossData
	return own if own != null else DemonBossData.new()


#region Thinking
func _update_state(delta: float) -> void:
	if current_state == Enums.EnemyState.SPAWN or current_state == Enums.EnemyState.DEAD:
		super(delta)
		return
	for id in _cooldowns:
		_cooldowns[id] = maxf(0.0, _cooldowns[id] - delta)
	velocity.x = 0.0
	velocity.z = 0.0
	_update_stage()
	if move != null:
		_tick_move(delta)
		return
	pose_blow = move_toward(pose_blow, 0.0, delta * 3.0)
	_target = _pick_target()
	if _target == null:
		return
	if current_target != _target:
		set_target(_target)
	_rest -= delta
	var gap := gap_to(_target)
	if _rest <= 0.0:
		var next := _choose(gap)
		if next != null:
			start_move(next, _target)
			return
	if gap > boss().attack_range:
		_walk_to(_target)
	else:
		_turn_toward_target(delta)


## The commander wherever it is on the field; the barrier while it is inside or down. The nearest wild unit for one
## that fights for the commander.
func _pick_target() -> Node3D:
	var hero := _get_valid_commander()
	return hero if hero != null or is_ally else _get_valid_fortress()


## Metres to a target, to the near side of the barrier when it is that.
func gap_to(target: Node3D) -> float:
	return maxf(0.0, _flat_distance_to(target) - (_ring_radius(target) if target.is_in_group(&"fortress") else 0.0))


func _walk_to(target: Node3D) -> void:
	var goal := target.global_position
	if target.is_in_group(&"fortress"):
		var out := (global_position - goal) * Vector3(1.0, 0.0, 1.0)
		goal += out.normalized() * (_ring_radius(target) + 1.0)
	if nav.target_position.distance_to(goal) > 0.4:
		nav.target_position = goal
	var step := (nav.get_next_path_position() - global_position) * Vector3(1.0, 0.0, 1.0)
	_move_towards_direction(step if step.length_squared() > 0.01 else goal - global_position)


func _choose(gap: float) -> DemonBossMove:
	var open: Array[StringName] = []
	var scores := {}
	for m in boss().moves:
		if not _may_use(m, gap):
			continue
		open.append(m.id)
		scores[m.id] = m.weight * (boss().repeat_weight if m.id == _last_move else 1.0)
	var picked := UtilityBrain.weighted(open, scores, _ai_roll)
	return boss().find_move(picked) if picked != &"" else null


## Whether a move may be picked now. A boss adds its own conditions and calls super.
func _may_use(m: DemonBossMove, gap: float) -> bool:
	if is_ally and not boss().ally_moves.has(m.id):
		return false
	if stage < m.first_stage or stage > m.last_stage or get_hp_fraction() > m.below_hp:
		return false
	if _cooldowns.get(m.id, 0.0) > 0.0 or (m.once and _used.has(m.id)):
		return false
	if gap < m.min_range or gap > m.max_range:
		return false
	return m.hits_barrier or _is_hero(_target)


func _update_stage() -> void:
	if is_ally:
		return
	var now := 1
	for share in boss().stages:
		if get_hp_fraction() <= share:
			now += 1
	# With no armour to break it turns here, once the running move is over.
	if stage == 1 and now > 1 and armorless and is_turn_filmed():
		_enrage_show_due = true
		return
	while stage < now:
		_enter_stage(stage + 1)


func _enter_stage(new_stage: int) -> void:
	stage = new_stage
	stage_changed.emit(stage)
	_on_stage(stage)


## Share of its HP a stage begins at, 1 for the first and for one that begins some other way.
func stage_line(number: int) -> float:
	var lines := boss().stages
	return lines[number - 2] if number >= 2 and lines.size() >= number - 1 else 1.0


## Puts it into a stage that does not begin by its HP, for the lab and the tests. Override.
func put_in_stage(_number: int) -> void:
	pass


## The fight enters a stage. The running move goes on. Override.
func _on_stage(_new_stage: int) -> void:
	pass
#endregion


#region Moves
func is_in_attack_state() -> bool:
	return move != null


## Starts a move at a target. Public for the tests and the previews.
func start_move(m: DemonBossMove, target: Node3D) -> void:
	if move != null:
		stop_attack_sequence()
	move = m
	move_time = 0.0
	_ends_at = 0.0
	_beats.clear()
	_used[m.id] = true
	_last_move = m.id
	_cooldowns[m.id] = m.cooldown
	face(target.global_position)
	perform(m, target)
	move_started.emit(m.id)
	_tick_move(0.0)


## Starts a move by its id; false when the boss has none of that name.
func start_move_id(id: StringName, target: Node3D) -> bool:
	var m := boss().find_move(id)
	if m == null:
		return false
	start_move(m, target)
	return true


## Lays out the beats of a move. The base plays it from its numbers: hits blows, gap apart. Override per move.
func perform(m: DemonBossMove, target: Node3D) -> void:
	for i in maxi(1, m.hits):
		strike(m.gap * i, m, func() -> DemonArea: return ground_of(m, target))


## Something to do so many game seconds after the move began. The move lasts at least until then.
func beat(seconds: float, act: Callable) -> void:
	var at := _beats.size()
	while at > 0 and _beats[at - 1][0] > seconds:
		at -= 1
	_beats.insert(at, [seconds, act])
	_ends_at = maxf(_ends_at, seconds)


## Work that is too much for one tick when a move does it many times over, such as setting up a body: the pieces are done one
## a tick from the next one on, in the order they came. What is left goes with the move.
func in_turn(act: Callable) -> void:
	_turns.append(act)


## The move goes on at least until then.
func hold(seconds: float) -> void:
	_ends_at = maxf(_ends_at, seconds)


## One blow: at `start` the ground area_maker gives is marked in red, m.windup later it is hit. after(area, bled)
## runs then, bled telling whether the commander lost HP to it. The recovery is counted from the hit.
func strike(start: float, m: DemonBossMove, area_maker: Callable, after := Callable()) -> void:
	var marked: Array[DemonArea] = []
	beat(start, func() -> void:
		var area: DemonArea = area_maker.call()
		marked.append(area)
		mark(area, m.windup)
		take_pose(m.pose, m.windup)
		show_windup(m, area))
	beat(start + m.windup, func() -> void:
		_marks.erase(marked[0])
		var bled := land(marked[0], m)
		if after.is_valid():
			after.call(marked[0], bled))
	hold(start + m.windup + m.recover)


## The ground of a plain move as things stand now. It turns the boss to the target first.
func ground_of(m: DemonBossMove, target: Variant) -> DemonArea:
	if is_instance_valid(target) and m.ground != DemonBossMove.Ground.SELF:
		face(target.global_position)
	var here := feet()
	match m.ground:
		DemonBossMove.Ground.TARGET:
			return DemonArea.circle(aim_point(target), m.size)
		DemonBossMove.Ground.LINE:
			return DemonArea.line(here, _facing(), m.size, m.width)
		DemonBossMove.Ground.CONE:
			return DemonArea.cone(here, _facing(), m.size, m.arc_deg)
		DemonBossMove.Ground.BEHIND:
			return DemonArea.cone(here, -_facing(), m.size, m.arc_deg)
	return DemonArea.circle(here, m.size)


## Where a blow at a target comes down: under it, or on the near edge of the barrier.
func aim_point(target: Variant) -> Vector3:
	if not is_instance_valid(target):
		return feet() + _facing() * 3.0
	var body := target as Node3D
	var at := body.global_position * Vector3(1.0, 0.0, 1.0)
	if body.is_in_group(&"fortress"):
		at += ((global_position - at) * Vector3(1.0, 0.0, 1.0)).normalized() * _ring_radius(body)
	return at


func mark(area: DemonArea, seconds: float) -> void:
	_marks.append(area)
	if not is_ally:
		area.mark(seconds)


## Hits an area with the numbers of a move, throws up its burst and leaves its pool. True when the commander bled.
func land(area: DemonArea, m: DemonBossMove, power: float = 1.0) -> bool:
	show_blow()
	var before := Heroes.hp_of_all(get_tree())
	var blow := strike_of(m.power * power)
	blow.push = m.push
	blow.land_in(get_tree(), area)
	wounded = Heroes.wounded_since(before)
	var bled := not wounded.is_empty()
	burst(area)
	show_hit(m, area)
	_sound_blow()
	_feel_blow(m, area, bled)
	if m.pool_seconds > 0.0:
		lay_pool(area, m)
	if not is_ally:
		for who in wounded:
			_afflict(who, m)
	return bled


## Part of a blow that lasts: hits whoever the blow has not hit yet. True when the commander bled. What it shows and how
## it is felt is each boss's own.
func hit_once(area: DemonArea, m: DemonBossMove, blow: DemonStrike) -> bool:
	var before := Heroes.hp_of_all(get_tree())
	blow.spared.append_array(blow.land_in(get_tree(), area))
	wounded = Heroes.wounded_since(before)
	if not is_ally:
		for who in wounded:
			_afflict(who, m)
	return not wounded.is_empty()


## A blow that runs along a strip over some seconds, in equal parts one after the other: act(piece) for each. strip()
## gives the ground when a part is due.
func along_strip(start: float, seconds: float, strip: Callable, act: Callable) -> void:
	for i in STRIP_PARTS:
		beat(start + seconds * (i + 0.5) / STRIP_PARTS, func() -> void:
			act.call((strip.call() as DemonArea).part(i, STRIP_PARTS)))


## Lets a moment of the fight be felt, by its name in DemonBossData.feel. See BossFeelPlayer.play.
func feel(cue: StringName, has_hit: bool = false, at: Vector3 = Vector3.INF, share: float = 1.0, way: Vector3 = Vector3.ZERO) -> void:
	# On a co-op player's machine the shakes come from the server.
	if felt != null and not is_ally and not CoopMode.is_client():
		felt.play(cue, has_hit, at, share, way)


## A blow of a move has landed. Override for one that is felt in more than one way.
func _feel_blow(m: DemonBossMove, area: DemonArea, bled: bool) -> void:
	feel(m.cue if m.cue != &"" else m.id, bled, middle_of(area))


## Where a blow is felt from: out along a strip or a cone, not at its foot.
static func middle_of(area: DemonArea) -> Vector3:
	return area.origin if area.shape == DemonArea.Shape.CIRCLE else area.origin + area.way * minf(area.reach * 0.5, 5.0)


## A blow of this boss with its wave's strength, power times its plain hit.
func strike_of(power: float) -> DemonStrike:
	return DemonStrike.new(self, maxi(1, roundi(_scale_attack_damage(boss().base_damage) * power * damage_factor())))


## What the fight adds to all its damage. Override.
func damage_factor() -> float:
	return 1.0


func _afflict(hero: Node3D, m: DemonBossMove) -> void:
	if m.pull > 0.0:
		hero.call(&"apply_pull", global_position, m.pull * 2.0 / PULL_TIME, PULL_TIME)
	if m.stun > 0.0:
		hero.call(&"apply_stun", m.stun)
	if m.slows:
		hero.call(&"apply_slow_status")
	if m.blind > 0.0:
		if hero.has_method(&"blind"):
			hero.call(&"blind", m.blind)
		else:
			EventBus.commander_blinded.emit(m.blind)
	if m.lock > 0.0:
		lock_skills(m.lock, hero)


## Keeps the commander from casting for a while, and says so. The stand-in of a co-op player passes it on.
func lock_skills(seconds: float, who: Node3D) -> void:
	if who.has_method(&"lock_skills"):
		who.call(&"lock_skills", seconds)
		return
	var runner := get_tree().get_first_node_in_group(&"skill_runner") as SkillRunner
	if runner == null:
		return
	runner.lock_skills(seconds)
	EventBus.alert_requested.emit(int(Enums.AlertTier.T2), &"alert.skills_locked", {"seconds": ceili(seconds)})


func burst(area: DemonArea) -> void:
	var spikes := BURST.instantiate() as DemonBurst
	get_parent().add_child(spikes)
	spikes.burst(area, boss().blow_material, look_of_fx(), move.strength if move != null else 1.0)


func look_of_fx() -> DemonFxLook:
	var own := boss().fx_look
	return own if own != null else DemonFxLook.of_material(boss().blow_material)


## Energy gathering while a blow winds up. strike() calls it; a move that marks its ground itself calls it too.
## The base shows nothing: a boss overrides it with charge_on.
func show_windup(_m: DemonBossMove, _area: DemonArea) -> void:
	pass


## What a hit shows besides its spikes and impact: a claw's or a blade's trail (DemonSweep). land() calls it. Override.
func show_hit(_m: DemonBossMove, _area: DemonArea) -> void:
	pass


## Gathers energy on a part of the model, gone when the move is cut short. See DemonCharge.gather.
func charge_on(part_name: String, seconds: float, size: float = 1.0, offset := Vector3.ZERO) -> void:
	var part := find_child(part_name, true, false) as Node3D
	_charges = _charges.filter(func(charge: Variant) -> bool: return is_instance_valid(charge))
	if part != null:
		_charges.append(DemonCharge.gather(part, seconds, look_of_fx(), size, offset))


func _drop_charges() -> void:
	for charge in _charges:
		if is_instance_valid(charge):
			charge.stop()
	_charges.clear()


## Leaves ground behind, of the area's own shape. seconds below 0 takes the move's.
func lay_pool(area: DemonArea, m: DemonBossMove, seconds: float = -1.0) -> DemonPool:
	var pool := DemonPool.create()
	get_parent().add_child(pool)
	pool.lay(area, seconds if seconds >= 0.0 else m.pool_seconds, m.pool_interval, m.pool_slows, strike_of(m.pool_power),
			boss().pool_material)
	return pool


## Carries the boss to a point between two times of the move. Its model may fly meanwhile: see lift.
func slide(start: float, seconds: float, goal: Callable) -> void:
	beat(start, func() -> void:
		_slide_from = global_position
		_slide_to = goal.call()
		_slide_start = start
		_slide_end = start + maxf(seconds, 0.01))
	hold(start + seconds)


## On its way somewhere with its move (slide).
func is_sliding() -> bool:
	return _slide_end >= 0.0


func take_pose(pose_name: StringName, windup: float) -> void:
	pose = pose_name
	_pose_from = move_time
	_pose_to = move_time + maxf(windup, 0.01)
	pose_wind = 0.0
	pose_blow = 0.0


## The wound-up pose is thrown. land() does it; a move that strikes some other way calls it itself.
func show_blow() -> void:
	pose_wind = 0.0
	pose_blow = 1.0
	_pose_to = _pose_from


func _tick_move(delta: float) -> void:
	move_time += delta
	if _pose_to > _pose_from:
		pose_wind = clampf((move_time - _pose_from) / (_pose_to - _pose_from), 0.0, 1.0)
	pose_blow = move_toward(pose_blow, 0.0, delta * 3.0)
	if _slide_end >= 0.0:
		var share := clampf((move_time - _slide_start) / (_slide_end - _slide_start), 0.0, 1.0)
		var at := _slide_from.lerp(_slide_to, share)
		global_position = Vector3(at.x, global_position.y, at.z)
		if share >= 1.0:
			_slide_end = -1.0
	if not _turns.is_empty():
		(_turns.pop_front() as Callable).call()
	var running := move
	while move == running and not _beats.is_empty() and _beats[0][0] <= move_time:
		var next: Array = _beats.pop_front()
		(next[1] as Callable).call()
	if move == running and _beats.is_empty() and move_time >= _ends_at:
		_end_move()


func _end_move() -> void:
	var done := move
	_forget_move()
	_rest = _get_attack_interval()
	_after_move(done)


## A move ran to its end. Override.
func _after_move(_done: DemonBossMove) -> void:
	pass


## Cuts the running move short: the armour breaks, or the boss dies.
func stop_attack_sequence() -> void:
	if move == null:
		return
	var cut := move
	for area in _marks:
		area.unmark()
	_forget_move()
	_rest = _get_attack_interval()
	_on_cut(cut)


## A move was cut short: put right what it had changed. Override.
func _on_cut(_cut: DemonBossMove) -> void:
	pass


func _forget_move() -> void:
	move = null
	_beats.clear()
	_turns.clear()
	_marks.clear()
	_drop_charges()
	_stand_firm()
	_slide_end = -1.0
	pose_wind = 0.0
	_pose_to = _pose_from
#endregion


#region Helpers for the moves
func feet() -> Vector3:
	return global_position * Vector3(1.0, 0.0, 1.0)


func face(point: Vector3) -> void:
	var way := (point - global_position) * Vector3(1.0, 0.0, 1.0)
	if way.length_squared() > 0.01:
		rotation.y = atan2(way.x, way.z)


## The way to a target over the ground, straight ahead when it stands on the boss.
func _way_to(target: Node3D) -> Vector3:
	var way := (target.global_position - global_position) * Vector3(1.0, 0.0, 1.0)
	return way.normalized() if way.length_squared() > 0.01 else _facing()


## No body stands in the commander's way until _stand_firm(), or the end of the move; the sword still reaches it.
func _pass_through() -> void:
	if _solid != null:
		return
	_solid = Vector2i(collision_layer, collision_mask)
	collision_layer = 0
	collision_mask = 1


func _stand_firm() -> void:
	if _solid == null:
		return
	collision_layer = _solid.x
	collision_mask = _solid.y
	_solid = null


func hero() -> Node3D:
	return _get_valid_commander()


## The nearest point the commander can walk to, outside the barrier. For anything a move puts down or lands on.
func floor_spot(point: Vector3) -> Vector3:
	var at := point * Vector3(1.0, 0.0, 1.0)
	var fortress := get_tree().get_first_node_in_group(&"fortress") as Node3D
	if fortress != null and _ring_radius(fortress) > 0.0:
		var out := (at - fortress.global_position) * Vector3(1.0, 0.0, 1.0)
		var least := _ring_radius(fortress) + BARRIER_ROOM
		if out.length() < least:
			out = out.normalized() if out.length_squared() > 0.01 else Vector3.RIGHT
			at = fortress.global_position + out * least
	var map := get_world_3d().navigation_map
	if NavigationServer3D.map_get_iteration_id(map) > 0:
		at = NavigationServer3D.map_get_closest_point(map, at)
	return Vector3(at.x, 0.0, at.z)


## Metres a dash that way can go before a rock or a pillar, or before the barrier.
func clear_way(way: Vector3, length: float) -> float:
	return open_run(feet(), way, length, BODY_ROOM, ROCK_ROOM)


## Metres open ground runs from a point before a rock, a pillar or the barrier, less the room left to either.
func open_run(from: Vector3, way: Vector3, length: float, barrier_room: float = BODY_ROOM, rock_room: float = 0.0) -> float:
	var eye := from * Vector3(1.0, 0.0, 1.0) + Vector3.UP
	var ray := PhysicsRayQueryParameters3D.create(eye, eye + way * length, Tower.SHOT_BLOCKER_LAYER)
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	var free := length if hit.is_empty() else maxf(0.0, eye.distance_to(hit.position) - rock_room)
	var fortress := get_tree().get_first_node_in_group(&"fortress") as Node3D
	var ring := _ring_radius(fortress)
	if ring <= 0.0:
		return free
	var step := 0.0
	while step < free and _flat_length(from + way * step - fortress.global_position) >= ring + barrier_room:
		step += 0.5
	return minf(free, step)


## Puts a unit of the wave on the field at a point: it fights at once and must be beaten to clear the wave.
func raise(scene: PackedScene, at: Vector3) -> Enemy:
	var rules := DemonRules.find(get_tree())
	if rules == null:
		return null
	var unit := rules.raise_unit(scene, self)
	if unit != null:
		unit.global_position = floor_spot(at)
	return unit


## Puts something of the boss's own down (a DemonProp, a mine): it goes when the boss dies and no wave waits for it.
## One with HP of its own gets the strength of the boss's wave.
func place(thing: Node3D, at: Vector3) -> void:
	thing.position = Vector3(at.x, 0.0, at.z)
	# In the Hazard room it has to be a thing of the room, or the commander cannot hit it.
	if thing is Enemy:
		(thing as Enemy).in_hazard_room = in_hazard_room
	var rules := DemonRules.find(get_tree())
	if thing is DemonProp and rules != null and rules.waves() != null:
		rules.waves().apply_wave_scale_to(thing as DemonProp, spawn_wave)
	get_parent().add_child(thing)
	_things.append(thing)


## Puts something down for the running move only.
func lend(thing: Node3D, at: Vector3) -> void:
	place(thing, at)
	_lent.append(thing)


## Takes away what the running move had put down for itself.
func _take_back() -> void:
	for thing: Variant in _lent:
		remove_thing(thing)
	_lent.clear()


static func remove_thing(thing: Variant, why: StringName = &"MOVE_OVER") -> void:
	if not is_instance_valid(thing):
		return
	if thing is Enemy:
		(thing as Enemy).cull(why)
	else:
		(thing as Node).queue_free()


## Gives back HP to the core, never past its maximum. The armour does not grow again.
func heal_core(amount: int) -> void:
	if is_dead or current_phase != Enums.BossPhase.EXPOSED or current_core_hp >= max_core_hp:
		return
	_set_core(mini(max_core_hp, current_core_hp + amount))


func _set_core(amount: int) -> void:
	current_core_hp = amount
	health.hp = current_core_hp
	health.hp_changed.emit(health.hp, health.max_hp)
	_tell_hp(current_armor_hp, current_core_hp, _get_phase_name())


## What place() put down that is still there.
func placed() -> Array[Node]:
	_things = _things.filter(func(thing: Variant) -> bool:
		return is_instance_valid(thing) and not (thing as Node).is_queued_for_deletion() and (thing as Node).get(&"is_dead") != true)
	return _things


func _hero_hp(who: Node3D) -> int:
	return Heroes.hp_of(who)


static func _flat_length(way: Vector3) -> float:
	return Vector2(way.x, way.z).length()


func _sound_blow() -> void:
	EventBus.sfx_requested.emit(&"enemy_siege", global_position, -1)
#endregion


#region The turn of its fight
func break_style() -> StringName:
	return data.id if data != null else &""


## Which shot of its scene its turn is taken with. Override for one that turns more than once.
func turn_shot() -> StringName:
	return &"TURN_SHOT"


func break_burst_at() -> float:
	return TURN_AT


func break_progress() -> float:
	return clampf(_turn_time / TURN_AT, 0.0, 1.0)


## Whether there is somebody to film it, and something of its own to be filmed.
func is_turn_filmed() -> bool:
	return is_inside_tree() and not TimeManager.is_paused \
			and get_tree().get_first_node_in_group(BREAK_STAGE) != null and DemonScene.has(break_style())


func begin_break() -> void:
	if not is_turn_filmed():
		return
	_turn_time = 0.0
	super()


func ready_break(plan := {}) -> void:
	_turn_time = 0.0
	super(plan)


func _new_break_fx() -> BreakFx:
	return DemonScene.of(break_style())


## Co-op server: the shakes its turn has set for later belong to the shot, which a player's machine films.
func finish_unseen(clip: float) -> void:
	super(clip)
	if felt != null:
		felt.hush()


## The second stage begins with it, whatever share of its health is left.
func _burst() -> void:
	if stage < 2:
		_enter_stage(2)


func _shows_enrage() -> bool:
	return false


func _physics_process(delta: float) -> void:
	var scaled := delta * TimeManager.arena_scale_for(self)
	if _tick_enrage_show(delta, scaled):
		return
	super(delta)
	if not is_dead:
		_tick_break(scaled)


## Where nobody films it after all, it plays where it stands.
func _tick_break(delta: float) -> void:
	super(delta)
	var scene := break_effect() as DemonScene
	if scene != null:
		_turn_time += delta
		scene.run(_turn_time, false)


# --- For a stage

func can_film_break() -> bool:
	return body_model() != null


func break_position() -> float:
	return _turn_time


func pace_break(_speed: float) -> void:
	pass


func run_break(seconds: float) -> void:
	_turn_time += seconds
	var scene := break_effect() as DemonScene
	if scene != null:
		scene.run(_turn_time)


## Its body goes by the stage's time, its voice and what its blows have thrown up go on while the battle stands still, and
## the dark of the map lets go of it.
func be_filmed(on: bool) -> void:
	var mode := Node.PROCESS_MODE_ALWAYS if on else Node.PROCESS_MODE_PAUSABLE
	if body_model() != null:
		body_model().be_filmed(on)
	if speaker() != null:
		speaker().process_mode = mode
	var spent := get_parent().get_node_or_null(AbyssPool.NAME) if is_inside_tree() else null
	if spent != null:
		spent.process_mode = mode
	var dark := DarknessRule.find(get_tree()) if is_inside_tree() else null
	if dark != null:
		dark.show_in_shot(self, on)
	if on:
		return
	pose_wind = 0.0
	pose_blow = 0.0
	_pose_to = _pose_from
	# The stage has shaken its own view: nothing of that comes after it.
	if felt != null:
		felt.hush()


## What its pose does in so many seconds of a stage's time: see take_pose.
func film_pose(seconds: float) -> void:
	move_time += seconds
	if _pose_to > _pose_from:
		pose_wind = clampf((move_time - _pose_from) / (_pose_to - _pose_from), 0.0, 1.0)
	pose_blow = move_toward(pose_blow, 0.0, seconds * 3.0)


## The body that moves by what it does, null for one built without.
func body_model() -> DemonBossModel:
	var holder := get_node_or_null(^"Model")
	if holder != null:
		for child in holder.get_children():
			if child is DemonBossModel:
				return child
	return null


## What plays its own sounds, null when it has none. Override.
func speaker() -> Node:
	return null
#endregion


#region What the base boss does otherwise
## No glowing core on its chest once the armour is gone (BossFxManager): the block bodies have no place for one.
func wants_core_fx() -> bool:
	return false


## Its place in the field is never a stuck one: it stands to strike, and it hunts the commander.
func _update_stuck_detection(_delta: float) -> void:
	pass


func _on_died() -> void:
	super()
	if not is_dead:
		return
	for thing in placed():
		remove_thing(thing, &"BOSS_GONE")
	_things.clear()


## No body stays: the model caves in and is gone, as with every demon.
func _play_death_anim() -> void:
	var model := get_node_or_null(^"Model") as Node3D
	if model == null or not is_inside_tree():
		queue_free()
		return
	var fall := create_tween()
	fall.tween_property(model, ^"scale", Vector3(1.4, 0.04, 1.4), COLLAPSE_TIME).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	fall.tween_callback(queue_free)
#endregion
