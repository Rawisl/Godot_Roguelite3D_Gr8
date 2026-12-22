class_name ChainedDragon
extends ChainedDragonBase
## The Chained Dragon. It starts on a chain: it fights only round the anchor it hauls along (DragonTether). Each
## stage breaks a chain with a move of its own: with the leg chain gone it runs free, with the wing chain gone it
## flies low by turns. One Dark Seal or more and it comes with the leg chain already broken; more do nothing.

## Loaded when it is needed: its script knows this one.
const TETHER := "res://entities/enemy/demon/boss/chained_dragon/dragon_anchor.tscn"
## The moves that break a chain, by the stage that starts with them. Never picked: they are due.
const BREAKS: Dictionary[int, StringName] = {2: &"break_leg_chain", 3: &"break_wing_chain"}
## Where a chain leaves its collar, in its own space.
const COLLAR := Vector3(0.0, 1.5, 0.9)
## Metres its head reaches past its body, and the game seconds it shoots out in.
const HEAD_REACH := 2.4
const LUNGE_TIME := 0.14
## A strip that starts against a rock is still this long.
const LEAST_STRIP := 2.0
## The shortest rush worth making, metres, and the parts its strip is hit in.
const LEAST_RUSH := 5.0
const RUSH_PARTS := 5
## Metres its chains drag behind it in the rush.
const DRAGGED := 4.0

var legs_free := false
var wings_free := false
var airborne := false
## True while the chain kept it from going where it wanted this tick.
var held_back := false

var _tether: DragonTether
var _due: Array[StringName] = []
## Moves it has played in this stage.
var _shown: Dictionary[StringName, bool] = {}
## Game seconds until it rises or dives.
var _mode_left := 0.0


func _ready() -> void:
	super()
	if notches > 0:
		legs_free = true
		stage = 2


#region The leg chain
func is_tethered() -> bool:
	return not legs_free


func tether() -> DragonTether:
	return _tether if is_instance_valid(_tether) else null


func _update_state(delta: float) -> void:
	held_back = false
	super(delta)
	if is_dead:
		return
	if is_tethered():
		_tend_tether(delta)
	if wings_free and current_state != Enums.EnemyState.SPAWN:
		_mode_left -= delta
		if _mode_left <= 0.0 and move == null and not airborne and _due.is_empty():
			take_off()


func _tend_tether(delta: float) -> void:
	_forge_tether()
	if move != null:
		return
	var hunting := current_state != Enums.EnemyState.SPAWN
	_tether.tend(_target if hunting and is_instance_valid(_target) else null, delta)
	# It leans into the chain while the target is out of reach.
	pose_wind = clampf(_tether.strain / maxf(own().drag_after, 0.01), 0.0, 1.0)
	if pose_wind > 0.0:
		pose = &"strain"


func _forge_tether() -> void:
	if tether() != null:
		return
	_tether = (load(TETHER) as PackedScene).instantiate() as DragonTether
	_tether.setup(self)
	place(_tether, feet() - _facing() * own().trail_length)


func _walk_to(target: Node3D) -> void:
	super(target)
	if not is_tethered() or tether() == null or not _tether.planted:
		return
	var out := (global_position - _tether.global_position) * Vector3(1.0, 0.0, 1.0)
	if out.length() < own().chain_length - 0.05:
		return
	var pulled := velocity.dot(out.normalized())
	if pulled > 0.0:
		held_back = true
		velocity -= out.normalized() * pulled


func _physics_process(delta: float) -> void:
	super(delta)
	# Whatever pushed it, the chain does not give.
	if not is_dead and is_tethered() and tether() != null and _tether.planted:
		var gap := _flat_distance_to(_tether)
		if gap <= own().chain_length + DragonTether.TORN_AWAY:
			global_position = _tether.within(global_position, own().chain_length)


func _move_speed() -> float:
	var hauling := is_tethered() and tether() != null and _tether.was_planted and not _tether.planted
	return super() * (own().drag_speed if hauling else 1.0)
#endregion


#region Stages and choice
## The chain breaks as soon as the running move is over.
func _on_stage(new_stage: int) -> void:
	_shown.clear()
	if not BREAKS.has(new_stage):
		return
	_due.append(BREAKS[new_stage])
	_rest = 0.0


func _is_broken(id: StringName) -> bool:
	return legs_free if id == BREAKS[2] else wings_free


func take_off() -> void:
	airborne = true
	lift = own().hover_lift
	_mode_left = own().air_time


## A chain that is due breaks first; its time in the air ends with a dive; the free roar does not wait for its turn.
func _choose(gap: float) -> DemonBossMove:
	if not _due.is_empty():
		return boss().find_move(_due[0])
	if airborne and _mode_left <= 0.0:
		return boss().find_move(&"dive")
	var roar := boss().find_move(&"free_roar")
	if roar != null and _may_use(roar, gap):
		return roar
	if _ai_roll() < own().fresh_chance:
		var fresh := _choose_fresh(gap)
		if fresh != null:
			return fresh
	return super(gap)


## One of the moves this stage has not shown yet, null when it has shown all it may use now.
func _choose_fresh(gap: float) -> DemonBossMove:
	var open: Array[StringName] = []
	var scores := {}
	for m in boss().moves:
		if not _shown.has(m.id) and _may_use(m, gap):
			open.append(m.id)
			scores[m.id] = m.weight
	var picked := UtilityBrain.weighted(open, scores, _ai_roll)
	return boss().find_move(picked) if picked != &"" else null


func _may_use(m: DemonBossMove, gap: float) -> bool:
	if BREAKS.values().has(m.id) or not super(m, gap):
		return false
	if m.id == &"free_roar":
		return wings_free
	if airborne and not own().air_moves.has(m.id):
		return false
	if is_tethered() and (tether() == null or not _tether.planted or not _tether.reaches(_target)):
		return false
	if cage() != null and not own().cage_moves.has(m.id):
		return false
	match m.id:
		&"demon_chains":
			return bonds() == null and not kin_near(m).is_empty()
		&"rush":
			return clear_way(_way_to(_target), m.size) >= LEAST_RUSH
	return true


## The cage that stands, null when none does.
func cage() -> DragonCage:
	for thing in placed():
		if thing is DragonCage:
			return thing as DragonCage
	return null


## Its chains to other demons, null when there are none.
func bonds() -> DragonBonds:
	for thing in placed():
		if thing is DragonBonds:
			return thing as DragonBonds
	return null


## The demons a move would chain: the nearest ones, as many as it counts.
func kin_near(m: DemonBossMove) -> Array[Enemy]:
	var kin: Array[Enemy] = []
	for node in get_tree().get_nodes_in_group(&"enemy"):
		var unit := node as Enemy
		if unit != null and unit != self and DragonBonds.may_hold(self, unit) and _flat_distance_to(unit) <= m.size:
			kin.append(unit)
	kin.sort_custom(func(a: Enemy, b: Enemy) -> bool: return _flat_distance_to(a) < _flat_distance_to(b))
	return kin.slice(0, m.count)
#endregion


#region Moves
func start_move(m: DemonBossMove, target: Node3D) -> void:
	if is_tethered():
		_forge_tether()
		if not _tether.planted:
			_tether.plant()
	_shown[m.id] = true
	super(m, target)


func perform(m: DemonBossMove, target: Node3D) -> void:
	match m.id:
		&"chain_lunge": _lunge(m, target)
		&"chain_sweep": _sweep(m, target)
		&"chain_stakes": _stakes(m, target)
		&"chain_hook": _hook(m, target)
		&"break_leg_chain": _break_leg(m, target)
		&"rush": _rush(m, target)
		&"break_wing_chain": _break_wing(m, target)
		&"dive": _dive(m, target)
		&"demon_chains": _chain_kin(m)
		&"free_roar": _free_roar(m, target)
		_: super(m, target)


## On the chain nothing it does leaves the circle round the anchor.
func ground_of(m: DemonBossMove, target: Node3D) -> DemonArea:
	var area := super(m, target)
	if area.shape == DemonArea.Shape.LINE:
		area.reach = _strip_reach(area.way, area.reach, target)
	elif is_tethered() and tether() != null and not BREAKS.values().has(m.id):
		if m.ground == DemonBossMove.Ground.SELF:
			area.reach = minf(area.reach, _tether.room(area.origin))
		else:
			area.origin = _tether.within(area.origin, _tether.reach() - area.reach)
	return area


## Metres a strip runs before a rock, a pillar or the end of the chain. At the barrier it reaches it.
func _strip_reach(way: Vector3, length: float, target: Node3D) -> float:
	var reach := length
	if _is_hero(target):
		reach = minf(length, maxf(LEAST_STRIP, clear_way(way, length)))
	if is_tethered() and tether() != null:
		reach = minf(reach, _tether.along(feet(), way, _tether.reach()))
	return reach


## The head shoots to the end of the chain, the body as far after it as the chain and the commander let it.
func _lunge(m: DemonBossMove, target: Node3D) -> void:
	var strip: Array[DemonArea] = []
	strike(0.0, m, func() -> DemonArea:
		strip.append(ground_of(m, target))
		return strip[0])
	slide(m.windup - LUNGE_TIME, LUNGE_TIME, func() -> Vector3:
		var way := strip[0].way
		var length := minf(strip[0].reach - HEAD_REACH, clear_way(way, m.size))
		if is_tethered() and tether() != null:
			length = minf(length, _tether.along(feet(), way, own().chain_length))
		if _is_hero(target) and strip[0].touches(target.global_position, Enemy.HERO_HIT_RADIUS):
			length = minf(length, _flat_distance_to(target) - JAW_ROOM)
		return feet() + way * maxf(length, 0.0))


## Two chains whirl round it as the blow lands.
func _sweep(m: DemonBossMove, target: Node3D) -> void:
	var ring: Array[DemonArea] = []
	strike(0.0, m, func() -> DemonArea:
		ring.append(ground_of(m, target))
		return ring[0])
	beat(m.windup * 0.35, func() -> void:
		var chains := [_lend_links(), _lend_links()]
		_each_tick = func(_delta: float) -> void:
			var share := clampf((move_time - m.windup * 0.35) / (m.windup * 0.65), 0.0, 1.0)
			var turn := move_time * lerpf(4.0, 13.0, share)
			for i in 2:
				var out := Vector3.FORWARD.rotated(Vector3.UP, turn + PI * i)
				(chains[i] as DragonLinks).span(joint(COLLAR), feet() + out * ring[0].reach * share + Vector3.UP * 0.7))
	beat(m.windup + 0.3, _take_back)


func _stakes(m: DemonBossMove, target: Node3D) -> void:
	var ring: Array[DemonArea] = []
	strike(0.0, m, func() -> DemonArea:
		ring.append(ground_of(m, target))
		return ring[0], func(area: DemonArea, _bled: bool) -> void:
			_take_back()
			_shut_cage(area, m))
	beat(m.windup * 0.4, func() -> void:
		var posts := DragonCage.posts(ring[0].origin, ring[0].reach, m.count)
		var chains := posts.map(func(_post: Vector3) -> DragonLinks: return _lend_links())
		_each_tick = func(_delta: float) -> void:
			var share := clampf((move_time - m.windup * 0.4) / (m.windup * 0.6), 0.05, 1.0)
			var from := joint(COLLAR)
			for i in posts.size():
				var tip := from.lerp(posts[i], share) + Vector3.UP * sin(share * PI) * 3.0
				(chains[i] as DragonLinks).span(from, tip))


## Only round a commander who is still in there.
func _shut_cage(area: DemonArea, m: DemonBossMove) -> void:
	var who := hero()
	if who == null or _flat_length(who.global_position - area.origin) > area.reach:
		return
	var bars := DragonCage.new()
	bars.setup(self, area.reach)
	_lay(bars, area.origin)
	bars.shut(m.count)


## Whoever it catches is hauled to its jaws, and those are marked before they shut.
func _hook(m: DemonBossMove, target: Node3D) -> void:
	strike(0.0, m, func() -> DemonArea: return ground_of(m, target), func(area: DemonArea, bled: bool) -> void:
		var chain := _lend_links()
		var caught := hero() if bled else null
		_each_tick = func(_delta: float) -> void:
			var tip := area.origin + area.way * area.reach
			if is_instance_valid(caught):
				tip = caught.global_position
			chain.span(joint(COLLAR), tip + Vector3.UP * 0.9)
		beat(m.windup + PULL_TIME, _take_back)
		if bled and own().hook_bite != null:
			strike(m.windup + PULL_TIME, own().hook_bite, func() -> DemonArea: return ground_of(own().hook_bite, target)))


func _break_leg(m: DemonBossMove, target: Node3D) -> void:
	strike(0.0, m, func() -> DemonArea: return ground_of(m, target), func(_area: DemonArea, _bled: bool) -> void:
		legs_free = true
		_due.erase(m.id)
		if tether() != null:
			_tether.snap())


## It rises as it tears at the chain, and stays up.
func _break_wing(m: DemonBossMove, target: Node3D) -> void:
	beat(m.windup * 0.3, func() -> void: lift = own().hover_lift * 1.6)
	strike(0.0, m, func() -> DemonArea: return ground_of(m, target), func(_area: DemonArea, _bled: bool) -> void:
		wings_free = true
		_due.erase(m.id)
		take_off())


## Straight ahead through whatever stands there; then the chains it drags lash the way it came, wider than it is.
func _rush(m: DemonBossMove, target: Node3D) -> void:
	var over := m.windup + m.duration
	var strip: Array[DemonArea] = []
	beat(0.0, func() -> void:
		face(aim_point(target))
		strip.append(DemonArea.line(feet(), _facing(), maxf(clear_way(_facing(), m.size), LEAST_STRIP), m.width))
		mark(strip[0], m.windup)
		take_pose(m.pose, m.windup))
	beat(m.windup, func() -> void:
		_marks.erase(strip[0])
		_pass_through()
		show_blow()
		_sound_blow()
		_drag_chains())
	slide(m.windup, m.duration, func() -> Vector3: return floor_spot(strip[0].origin + strip[0].way * strip[0].reach))
	var blow: Array[DemonStrike] = []
	for i in RUSH_PARTS:
		beat(m.windup + m.duration * (i + 0.5) / RUSH_PARTS, func() -> void:
			if blow.is_empty():
				blow.append(strike_of(m.power))
				blow[0].push = m.push
			var part := strip[0].reach / RUSH_PARTS
			hit_once(DemonArea.line(strip[0].origin + strip[0].way * part * i, strip[0].way, part, m.width), m, blow[0]))
	beat(over, _stand_firm)
	hold(over + m.recover)
	var lash := own().rush_lash
	if lash != null:
		strike(over + m.gap, lash,
				func() -> DemonArea: return DemonArea.line(strip[0].origin, strip[0].way, strip[0].reach, lash.width),
				func(_area: DemonArea, _bled: bool) -> void: _take_back())


## Two chains slither after it, side to side.
func _drag_chains() -> void:
	var chains := [_lend_links(), _lend_links()]
	var ends := [feet(), feet()]
	_each_tick = func(_delta: float) -> void:
		for i in 2:
			var from := joint(DragonTether.ANKLES[i])
			var behind: Vector3 = ((ends[i] as Vector3) - feet()).limit_length(DRAGGED)
			ends[i] = feet() + behind
			var side := _facing().cross(Vector3.UP) * sin(move_time * 14.0 + PI * i) * 0.5
			(chains[i] as DragonLinks).span(from, (ends[i] as Vector3) + side + Vector3.UP * 0.1, 0.3)


## Up in a leap and down on the circle; a flight ends with it.
func _dive(m: DemonBossMove, target: Node3D) -> void:
	var spot := _dive_spot(target, m.max_range)
	beat(0.0, func() -> void: lift = own().leap_lift)
	slide(m.windup * 0.35, m.windup * 0.55, func() -> Vector3: return spot)
	beat(m.windup * 0.85, func() -> void: lift = 0.0)
	strike(0.0, m, func() -> DemonArea: return DemonArea.circle(spot, m.size), func(_area: DemonArea, _bled: bool) -> void:
		_touch_down())


func _touch_down() -> void:
	airborne = false
	lift = 0.0
	_mode_left = own().foot_time


## Where it can come down on its way to a target: before a rock, a pillar or the barrier, never past them.
func _dive_spot(target: Node3D, furthest: float) -> Vector3:
	var to := aim_point(target) - feet()
	var length := minf(to.length(), furthest)
	if length < 0.1:
		return floor_spot(feet())
	var way := to.normalized()
	return floor_spot(feet() + way * minf(length, clear_way(way, length)))


## The chains crawl out to the demons first; those they reach are spared from then on.
func _chain_kin(m: DemonBossMove) -> void:
	var kin := kin_near(m)
	beat(0.0, func() -> void:
		take_pose(m.pose, m.windup)
		EventBus.sfx_requested.emit(&"war_horn", global_position, -1)
		var chains := kin.map(func(_unit: Enemy) -> DragonLinks: return _lend_links(own().bond_material))
		_each_tick = func(_delta: float) -> void:
			var share := clampf(move_time / m.windup, 0.05, 1.0)
			for i in kin.size():
				var unit: Variant = kin[i]
				(chains[i] as Node3D).visible = is_instance_valid(unit)
				if is_instance_valid(unit):
					var from := joint(COLLAR)
					(chains[i] as DragonLinks).span(from, from.lerp((unit as Node3D).global_position + DragonBonds.CHEST, share), 0.3))
	beat(m.windup, func() -> void:
		show_blow()
		_take_back()
		var links := DragonBonds.new()
		links.setup(self, kin)
		_lay(links, feet()))
	hold(m.windup + m.recover)


## Blow after blow with no pause between, each one marked, then it stands spent.
func _free_roar(m: DemonBossMove, target: Node3D) -> void:
	var blows := own().roar_blows
	beat(0.0, func() -> void:
		_touch_down()
		EventBus.sfx_requested.emit(&"war_horn", global_position, -1))
	for i in (m.hits if not blows.is_empty() else 0):
		var blow := blows[i % blows.size()]
		if i > 0:
			slide(m.gap * i - 0.15, 0.15, func() -> Vector3: return _step_after(target, m.width))
		strike(m.gap * i, blow, func() -> DemonArea: return ground_of(blow, target))
		hold(m.gap * i + blow.windup + m.recover)
	beat(_ends_at - m.recover + 0.3, func() -> void: take_pose(&"spent", 0.4))


func _step_after(target: Node3D, metres: float) -> Vector3:
	if not is_instance_valid(target):
		return feet()
	var length := minf(metres, gap_to(target) - JAW_ROOM)
	var way := _way_to(target)
	return feet() + way * maxf(0.0, minf(length, clear_way(way, metres)))
#endregion


#region Endings
func _forget_move() -> void:
	super()
	lift = own().hover_lift if airborne else 0.0


func _after_move(done: DemonBossMove) -> void:
	super(done)
	if not _due.is_empty():
		_rest = 0.0


## A chain that was about to break still has to.
func _on_cut(cut: DemonBossMove) -> void:
	super(cut)
	if BREAKS.values().has(cut.id) and not _is_broken(cut.id) and not _due.has(cut.id):
		_due.push_front(cut.id)
	if not _due.is_empty():
		_rest = 0.0
#endregion
