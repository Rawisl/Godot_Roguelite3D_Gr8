class_name ChainedDragon
extends ChainedDragonBase
## The Chained Dragon. It starts on a chain: it fights only round the anchor it hauls along (DragonTether). Each
## stage breaks a chain with a move of its own: with the leg chain gone it runs free, with the wing chain gone it
## flies low by turns. One Dark Seal or more and it comes with the leg chain already broken; more do nothing.
# TODO(kiezroth): when the breath logic of the dragons is shared (follow_breath and sky_breath, first written for the
# Shadow Dragon), split binding_breath into two moves on it: far from the commander a strip that starts at the mouth and
# pours for 5 s while the head follows them, clamped to 60 degrees either side, speeding up and slowing down as it turns
# back; near them a breath from the air over a circle of 7 m, ended by a landing that strikes a circle of 5 m. Replace
# IronBreath's fixed strip and the data of Move_binding_breath then.

## Loaded when it is needed: its script knows this one.
const TETHER := "res://entities/enemy/demon/boss/chained_dragon/dragon_anchor.tscn"
## The moves that break a chain, by the stage that starts with them. Never picked: they are due.
const BREAKS: Dictionary[int, StringName] = {2: &"break_leg_chain", 3: &"break_wing_chain"}
## Metres its head reaches past its body, and the game seconds it shoots out in.
const HEAD_REACH := 5.2
const LUNGE_TIME := 0.14
## A strip that starts against a rock is still this long.
const LEAST_STRIP := 2.0
## The shortest rush worth making, metres.
const LEAST_RUSH := 5.0
const POST_MARK := preload("res://art/materials/chained_dragon_post.tres")
const HOLD_MARK := preload("res://art/materials/chained_dragon_bond_ring.tres")
const DIVE_SHADOW := preload("res://art/materials/chained_dragon_dive_shadow.tres")
## Where the chain goes round its wings, for the links that fly off: half its width and height, the height of its middle,
## and how far ahead its two rounds lie. The links that break off, and in how many clusters.
const STRAP := Vector3(2.7, 2.1, 2.6)
const STRAP_AHEAD: Array[float] = [-0.2, -1.05]
const STRAP_LINKS := 18
const STRAP_CLUSTERS := 6
## Game seconds after the wings are free of their first stroke, and how far its wind reaches in metres.
const FIRST_FLAP := 0.3
const FLAP_REACH := 8.5
## Game seconds the hooks take to fly out, and the share of the strip's half width each flies off its middle.
const HOOK_TIME := 0.12
const HOOK_APART := 0.55
## Metres high and aside the six chains of the cage are thrown.
const TOSS_HIGH := 4.2
const TOSS_LEAN := 2.2
## The motion of the second round of its whirl.
const SWEEP_BACK := &"sweep_back"
## Its blows in the free roar, one out of the other, and the game seconds each lets the one before it land in.
const ROAR_ROUND: Array[StringName] = [&"slam_right", &"snap_out", &"tail_left", &"slam_left", &"snap_down", &"tail_right", &"slam_both"]
const ROAR_LAG := 0.11
## Breaths it draws after the free roar, and the game seconds from one to the next.
const BREATHS := 3
const BREATH_GAP := 0.95
## Loaded when it is needed: its script knows this one.
const DEATH_SCENE := "res://entities/enemy/demon/boss/chained_dragon/dragon_death.gd"
## Least and most game seconds between two sounds it makes by itself.
const IDLE_SOUNDS := Vector2(2.6, 5.0)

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
## The breath that still pours.
var _breath: IronBreath
## The line its hook is aimed along.
var _aim: DemonBeam
var _next_sound := 1.0
var _wind: DemonFxLook


func _ready() -> void:
	super()
	VOICE.read_all()
	var model := body()
	if model != null:
		model.stepped.connect(_on_stepped)
		model.chains.scraped.connect(_on_scraped)
		model.chains.landed.connect(_on_chain_landed)
	if notches > 0:
		legs_free = true
		stage = 2
	elif is_ally:
		# No stake holds one that was called up: it goes where its foes are.
		legs_free = true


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
	_breathe(delta)


## What is heard of it between its moves: breath, a growl, iron dragged along.
func _breathe(delta: float) -> void:
	_next_sound -= delta
	if _next_sound > 0.0 or move != null or current_state == Enums.EnemyState.SPAWN:
		return
	_next_sound = randf_range(IDLE_SOUNDS.x, IDLE_SOUNDS.y)
	if randf() < 0.55:
		sound(&"idle_growl", randf_range(0.92, 1.08))
		if body() != null and not airborne and not held_back:
			body().fidget()
	else:
		sound(&"idle_breath", randf_range(0.92, 1.05))


func _on_stepped(at: Vector3) -> void:
	sound(&"footstep", randf_range(0.9, 1.08))
	IronDust.puff(get_parent(), IronDust.Kind.LOW, at, 0.5, 5, look_of_fx(), 2.2)
	if is_tethered() and randf() < 0.5:
		sound(&"chain_drag", randf_range(0.9, 1.1))


func _on_scraped(at: Vector3, way: Vector3) -> void:
	scrape(at, way)


func _on_chain_landed(at: Vector3) -> void:
	sound(&"chain_impact", randf_range(0.8, 1.05))
	IronDust.puff(get_parent(), IronDust.Kind.LOW, at, 0.5, 6, look_of_fx(), 2.6)
	AbyssSparks.throw(get_parent(), AbyssSparks.Kind.EMBER, at, Vector3.UP, 5, look_of_fx(), 5.0, 70.0)


func _tend_tether(delta: float) -> void:
	_forge_tether()
	if move != null:
		_strain_at_it(0.0)
		return
	var hunting := current_state != Enums.EnemyState.SPAWN
	_tether.tend(_target if hunting and is_instance_valid(_target) else null, delta)
	# It leans into the chain while the target is out of reach.
	_strain_at_it(clampf(_tether.strain / maxf(own().drag_after, 0.01), 0.0, 1.0))


func _strain_at_it(share: float) -> void:
	if body() == null:
		return
	body().strain(share)
	body().heat("CuffL", share * 0.6)
	body().heat("CuffR", share * 0.6)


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
	return super() * (own().drag_speed if hauling else 1.0) * own().stage_pace[clampi(stage, 1, own().stage_pace.size()) - 1]
#endregion


#region Stages and choice
## The chain breaks as soon as the running move is over.
func _on_stage(new_stage: int) -> void:
	_shown.clear()
	if not BREAKS.has(new_stage) or _is_broken(BREAKS[new_stage]):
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


#region What the moves show
func show_windup(m: DemonBossMove, area: DemonArea) -> void:
	var model := body()
	if model == null:
		return
	match m.id:
		&"chain_lunge":
			_gather("Mouth", m.windup, 3.4, 8)
			model.light_up("CracksFace", 1.1)
			sound(&"energy_charge_small")
		&"hook_bite":
			_gather("Mouth", m.windup, 3.2, 6)
			model.light_up("CracksFace", 1.1)
			sound(&"chain_tension")
		&"binding_breath":
			_gather("Mouth", m.windup, 5.4, 16)
			model.light_up("CracksFace", 1.7)
			model.light_up("CracksBody", 0.8)
			sound(&"energy_charge_large")
		&"chain_stakes":
			charge_on("ArmR", m.windup * 0.42, 2.4)
			model.light_up("CracksBody", 0.6)
		&"chain_hook":
			model.heat("Collar", 0.7)
			sound(&"chain_tension")
		&"chain_sweep":
			model.heat("Collar", 1.0)
			model.light_up("CracksBody", 0.7)
		&"break_leg_chain":
			charge_on("CuffEyeL", m.windup, 3.0)
			charge_on("CuffEyeR", m.windup, 3.0)
			model.heat("CuffL", 1.0)
			model.heat("CuffR", 1.0)
			model.light_up("CracksBody", 1.0)
			sound(&"chain_tension", 0.8)
			sound(&"chain_heat")
		&"break_wing_chain":
			model.heat("WingChain", 1.0)
			model.light_up("CracksBody", 1.6)
			model.light_up("CracksFace", 0.8)
			charge_on("Back", m.windup, 4.2)
			sound(&"chain_tension", 0.9)
			sound(&"chain_heat", 0.85)
		&"dive":
			model.light_up("CracksBody", 1.0)
			_lend_mark(DIVE_SHADOW, area.origin, area.reach * 0.62, m.windup)
		&"rush_lash":
			model.heat("Mace", 0.9)
		&"roar_bite":
			_gather("Mouth", m.windup, 2.8, 4)
		&"roar_sweep":
			charge_on("Tail", m.windup, 2.8)


## Energy on a part of it, drawn in from round about.
func _gather(at: String, seconds: float, size: float, motes: int) -> void:
	charge_on(at, seconds, size)
	AbyssSparks.gather(get_parent(), spot(at), 2.6, seconds, motes, look_of_fx())


func show_hit(m: DemonBossMove, area: DemonArea) -> void:
	var look := look_of_fx()
	var level := get_parent()
	match m.id:
		&"chain_lunge":
			_shear(area, 1.5)
			sound(&"neck_thrust")
		&"roar_bite":
			_shear(area, 1.0)
			sound(&"rampage_02", randf_range(0.94, 1.06))
		&"hook_bite":
			_shear(area, 1.3)
			sound(&"rampage_02", 0.85)
		&"chain_sweep":
			_throw_along(area, 18)
			sound(&"chain_whirl_hit")
		&"roar_sweep":
			_throw_along(area, 10)
			sound(&"rampage_03", randf_range(0.94, 1.06))
		&"roar_slam":
			sound(&"rampage_01", randf_range(0.92, 1.06))
		&"rush_lash":
			_throw_along(area, 8)
			sound(&"chain_whirl_hit", 0.9)
		&"binding_breath":
			_breath = IronBreath.new()
			level.add_child(_breath)
			_breath.pour(body().mark("Mouth") if body() != null else self, area, look)
			for i in 3:
				IronDust.puff(level, IronDust.Kind.HIGH, area.point_at(0.35 + 0.3 * i, 0.0), area.width * 0.7, 6, look, 5.0, area.way)
			AbyssFlash.light(level, area.origin + area.way * area.reach * 0.5 + Vector3.UP * 1.5, look, area.reach, 3.5, 0.5)
			sound(&"binding_breath")


## The air the head has torn through: fire off its jaws, sparks and dust drawn along the way it went.
func _shear(area: DemonArea, weight: float) -> void:
	var look := look_of_fx()
	var level := get_parent()
	var points := PackedVector3Array()
	var ways := PackedVector3Array()
	for i in 9:
		points.append(area.point_at(0.3 + 0.08 * i, randf_range(-0.7, 0.7)) + Vector3.UP * randf_range(0.5, 1.8))
		ways.append((area.way + Vector3.UP * 0.1).normalized())
	AbyssSparks.throw_from(level, AbyssSparks.Kind.EMBER, points, ways, roundi(16.0 * weight), look, 17.0, 8.0)
	for share: float in [0.45, 0.65, 0.85]:
		IronDust.puff(level, IronDust.Kind.FIRE, area.point_at(share, 0.0) + Vector3.UP * 0.9, 0.8, roundi(5.0 * weight), look, 13.0, area.way)
	IronDust.puff(level, IronDust.Kind.HAZE, area.point_at(0.8, 0.0), 1.2, roundi(6.0 * weight), look, 7.0, area.way)
	IronWave.flash_at(level, spot("Mouth"), look, 1.5 * weight)


## Sparks and dust thrown round the way a sweep went, off the edge of its ground.
func _throw_along(area: DemonArea, count: int) -> void:
	var points := PackedVector3Array()
	var ways := PackedVector3Array()
	for i in 12:
		var out := Vector3.BACK.rotated(Vector3.UP, TAU * i / 12.0)
		if area.shape == DemonArea.Shape.LINE:
			points.append(area.point_at((i + 0.5) / 12.0, 0.6) + Vector3.UP * 0.4)
			ways.append(area.way.cross(Vector3.UP))
		else:
			points.append(area.origin + out * area.reach * 0.9 + Vector3.UP * 0.4)
			ways.append((out.cross(Vector3.UP) + out * 0.5).normalized())
	AbyssSparks.throw_from(get_parent(), AbyssSparks.Kind.EMBER, points, ways, count, look_of_fx(), 13.0)
	for i in range(0, 12, 3):
		IronDust.puff(get_parent(), IronDust.Kind.LOW, points[i] * Vector3(1.0, 0.0, 1.0), 0.8, 4, look_of_fx(), 4.5, ways[i])


## The lunge that catches nobody only ploughs up a little earth where the head stops.
func burst(area: DemonArea) -> void:
	if _landing == null or _landing.id != &"chain_lunge" or not _misses(area):
		super(area)
		return
	var at := area.origin + area.way * area.reach * 0.9
	IronDust.burst(get_parent(), at, 1.0, 0.6, look_of_fx(), area.way)
	AbyssRupture.loose(get_parent(), PackedVector3Array([at, at + area.way * 0.5]), area.way, look_of_fx(), 0.6) \
			.made_of(IronImpact.STONE, IronImpact.SPIKE, IronImpact.RIFT).with_stones(0, 5, area.way)


func _misses(area: DemonArea) -> bool:
	var who := hero()
	return who != null and not area.touches(who.global_position, Enemy.HERO_HIT_RADIUS)


## Grey smoke out of its mouth with each breath, hardly an ember left in it.
func _breathe_out() -> void:
	sound(&"exhausted_breath")
	var look := look_of_fx()
	var out := (_facing() + Vector3.DOWN * 0.35).normalized()
	IronDust.puff(get_parent(), IronDust.Kind.RISING, spot("Mouth") + Vector3.DOWN * 0.2, 0.5, 9, look, 2.4, out)
	AbyssSparks.throw(get_parent(), AbyssSparks.Kind.SMOKE, spot("Mouth"), out, 5, look, 2.6, 20.0, 0.2)
	AbyssSparks.throw(get_parent(), AbyssSparks.Kind.MOTE, spot("Mouth"), out, 2, look, 2.0, 25.0, 0.1)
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
func ground_of(m: DemonBossMove, target: Variant) -> DemonArea:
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
func _strip_reach(way: Vector3, length: float, target: Variant) -> float:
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


## Two chains whirl round it, faster and faster, and strike; then the body is thrown round the other way and they come back
## harder. Each round is marked from the moment the one before it has struck.
func _sweep(m: DemonBossMove, target: Node3D) -> void:
	for i in maxi(m.hits, 1):
		var blow := m
		if i > 0:
			blow = m.duplicate() as DemonBossMove
			blow.windup = m.gap
			blow.pose = SWEEP_BACK if i % 2 == 1 else m.pose
			blow.strength = m.strength + 0.25
		var start := m.windup + m.gap * (i - 1) if i > 0 else 0.0
		var ring: Array[DemonArea] = []
		strike(start, blow, func() -> DemonArea:
			ring.append(ground_of(blow, target))
			return ring[0], func(_area: DemonArea, _bled: bool) -> void:
			if i == m.hits - 1 and body() != null:
				body().chains.throw_back())
		beat(start + blow.windup * (0.2 if i == 0 else 0.05), func() -> void:
			if body() != null:
				body().chains.whirl(blow.windup * (0.8 if i == 0 else 0.95), ring[0].reach, 1.0 if i % 2 == 0 else -1.0)
				body().chains.tremble(0.03)
			sound(&"chain_whirl", 1.0 + 0.12 * i))


## Six chains leave its paw over a high bow, each to a sign of its own, and are driven into the ground.
func _stakes(m: DemonBossMove, target: Node3D) -> void:
	var ring: Array[DemonArea] = []
	var posts: Array[Vector3] = []
	strike(0.0, m, func() -> DemonArea:
		ring.append(ground_of(m, target))
		posts.assign(DragonCage.posts(ring[0].origin, ring[0].reach, m.count))
		for post in posts:
			_lend_mark(POST_MARK, post, 0.75, m.windup)
		sound(&"stake_mark")
		return ring[0], func(area: DemonArea, _bled: bool) -> void:
		_take_back()
		for post in posts:
			in_turn(_break_ground_at.bind(post))
		sound(&"stake_drive")
		_shut_cage(area, m))
	beat(m.windup * 0.42, func() -> void:
		sound(&"chain_cage")
		var chains := posts.map(func(_post: Vector3) -> DragonLinks: return _lend_links())
		var from := spot("ArmR")
		_each_tick = func(_delta: float) -> void:
			var share := clampf((move_time - m.windup * 0.42) / (m.windup * 0.58), 0.04, 1.0)
			for i in posts.size():
				# One a little after the other, all down at once.
				var own_share := clampf((share - 0.05 * i) / (1.0 - 0.05 * i), 0.04, 1.0)
				var lean := TOSS_LEAN * (1.0 if i % 2 == 0 else -1.0) * (0.6 + 0.15 * i)
				(chains[i] as DragonLinks).toss(from, posts[i], own_share * own_share * (3.0 - 2.0 * own_share), TOSS_HIGH + 0.4 * (i % 3), lean)
				(chains[i] as DragonLinks).glow(0.5 + 0.5 * share))


func _break_ground_at(post: Vector3) -> void:
	IronWave.flash_at(get_parent(), post, look_of_fx(), 1.1)
	AbyssRupture.burst(get_parent(), post, 1.0, 5, look_of_fx(), 0.5).made_of(IronImpact.STONE, IronImpact.SPIKE, IronImpact.RIFT).with_stones(1, 2).smoulder(0.9)
	AbyssSparks.throw(get_parent(), AbyssSparks.Kind.EMBER, post + Vector3.UP * 0.2, Vector3.UP, 4, look_of_fx(), 7.0, 55.0)


## Only round a commander who is still in there.
func _shut_cage(area: DemonArea, m: DemonBossMove) -> void:
	var who := hero()
	if who == null or _flat_length(who.global_position - area.origin) > area.reach:
		return
	var bars := DragonCage.new()
	bars.setup(self, area.reach)
	_lay(bars, area.origin)
	bars.shut(m.count)
	sound(&"cage_shut")


## It draws both its chains back and throws them side by side. Whoever it catches is hauled to its jaws, and those are marked before
## they shut.
func _hook(m: DemonBossMove, target: Node3D) -> void:
	strike(0.0, m, func() -> DemonArea:
		var strip := ground_of(m, target)
		_aim_hook(strip, m.windup)
		if body() != null:
			body().chains.draw_back(_hook_ends(strip, 0.8))
		return strip, func(area: DemonArea, bled: bool) -> void:
		var caught := wounded[0] if bled else null
		sound(&"chain_harpoon")
		if caught != null:
			_lend_mark(HOLD_MARK, caught.global_position, 1.15, PULL_TIME + (own().hook_bite.windup if own().hook_bite != null else 0.0)).follows = caught
			IronWave.flash_at(get_parent(), caught.global_position + Vector3.UP, look_of_fx(), 1.3)
			AbyssSparks.throw(get_parent(), AbyssSparks.Kind.EMBER, caught.global_position + Vector3.UP, -area.way, 10, look_of_fx(), 9.0, 45.0)
		if body() != null:
			var ends := _hook_ends(area, 0.3)
			body().chains.throw_out(func(side: int) -> Vector3:
				if not is_instance_valid(caught):
					return ends[side]
				return caught.global_position + Vector3.UP * (0.75 + 0.45 * side), HOOK_TIME)
		if bled and own().hook_bite != null:
			_haul(m.windup)
			strike(m.windup + PULL_TIME, own().hook_bite, func() -> DemonArea: return ground_of(own().hook_bite, target),
					func(_bitten: DemonArea, _bled: bool) -> void: _let_chain_go())
		else:
			beat(m.windup + PULL_TIME, _let_chain_go))


## Where the two hooks come down, on both sides of the middle of the strip.
func _hook_ends(strip: DemonArea, height: float) -> Array[Vector3]:
	var end := strip.origin + strip.way * strip.reach + Vector3.UP * height
	# The first chain hangs on its left.
	var left := strip.way.cross(Vector3.UP) * -strip.width * 0.5 * HOOK_APART
	return [end + left, end - left]


## The chain between them shakes the harder the longer it pulls, and sparks where it holds.
func _haul(from: float) -> void:
	var seconds := PULL_TIME + own().hook_bite.windup
	var next := [0.0]
	_each_tick = func(delta: float) -> void:
		var share := clampf((move_time - from - HOOK_TIME) / seconds, 0.0, 1.0)
		if body() != null:
			body().chains.tremble(lerpf(0.05, 0.2, share))
		next[0] -= delta
		if next[0] <= 0.0 and body() != null:
			next[0] = 0.12
			AbyssSparks.throw(get_parent(), AbyssSparks.Kind.EMBER, body().chains.rope(randi() % 2).end(), Vector3.UP, 3, look_of_fx(), 5.0, 80.0)


func _let_chain_go() -> void:
	_each_tick = Callable()
	if body() != null:
		body().chains.rest()


## A thin line of light over the ground the hook will fly along, a sign at the end of it.
func _aim_hook(strip: DemonArea, seconds: float) -> void:
	var end := Node3D.new()
	place(end, strip.origin + strip.way * strip.reach)
	_lent.append(end)
	for hook in _hook_ends(strip, 0.0):
		_lend_mark(POST_MARK, hook, 0.55, seconds)
	_aim = DemonBeam.link(get_parent(), self, end, look_of_fx(), seconds, 0.14)
	_aim.set_lifts(strip.way * 3.2 + Vector3.UP * 0.12, Vector3.UP * 0.12)


## It hauls its hind legs out of the irons; all that force has nothing left to hold it as the chain goes.
func _break_leg(m: DemonBossMove, target: Node3D) -> void:
	beat(0.0, func() -> void:
		_each_tick = func(_delta: float) -> void:
			if tether() != null:
				_tether.wrench = clampf(move_time / m.windup, 0.0, 1.0))
	beat(m.windup * 0.55, func() -> void:
		IronDust.puff(get_parent(), IronDust.Kind.RISING, spot("LegL"), 1.0, 6, look_of_fx(), 2.0)
		IronDust.puff(get_parent(), IronDust.Kind.RISING, spot("LegR"), 1.0, 6, look_of_fx(), 2.0))
	strike(0.0, m, func() -> DemonArea: return ground_of(m, target), func(_area: DemonArea, _bled: bool) -> void:
		legs_free = true
		_due.erase(m.id)
		if tether() != null:
			_tether.snap()
		for at: String in ["CuffEyeL", "CuffEyeR"]:
			IronWave.flash_at(get_parent(), spot(at), look_of_fx(), 1.6)
		sound(&"leg_break"))
	beat(m.windup + 0.32, func() -> void: sound(&"roar"))


## It rises as it tears at the chain, link after link goes, the wings fly open, and their first stroke holds it up.
func _break_wing(m: DemonBossMove, target: Node3D) -> void:
	beat(m.windup * 0.3, func() -> void: lift = own().hover_lift * 0.7)
	for i in 3:
		beat(m.windup * (0.45 + 0.17 * i), func() -> void:
			var at := _on_strap(randf(), i % 2)
			AbyssSparks.throw(get_parent(), AbyssSparks.Kind.EMBER, at, Vector3.UP, 7, look_of_fx(), 7.0, 65.0, 0.4)
			feel(&"strap_gives", false, Vector3.INF, 0.8 + 0.2 * i))
	strike(0.0, m, func() -> DemonArea: return ground_of(m, target), func(_area: DemonArea, _bled: bool) -> void:
		wings_free = true
		_due.erase(m.id)
		var spots: Array[Vector3] = []
		for i in STRAP_LINKS:
			spots.append(_on_strap(float(i) / STRAP_LINKS, i % 2))
		fling_links(spots, Vector3.UP * 4.5, 9.0, LINK_LOOK, 1.55, STRAP_CLUSTERS)
		IronWave.flash_at(get_parent(), spot("Back"), look_of_fx(), 3.4)
		IronWave.roll(get_parent(), spot("Back"), 9.0, _wind_look(), 0.7, 0.5, 0.0).cold()
		sound(&"wing_break")
		take_off())
	beat(m.windup + FIRST_FLAP, _flap.bind(1.0))


## The leg chain goes in a staged scene: it has no need to break it in the fight any more.
func shed_leg_chain() -> void:
	_due.erase(BREAKS[2])
	if legs_free:
		return
	legs_free = true
	if tether() != null:
		_tether.snap()


## A place on the chain round its wings, share of the way round.
func _on_strap(share: float, round_of: int) -> Vector3:
	var turn := TAU * share
	var local := Vector3(cos(turn) * STRAP.x, STRAP.z + maxf(sin(turn), -0.6) * STRAP.y, STRAP_AHEAD[round_of])
	return global_transform * local + Vector3.UP * lift


## A stroke of the wings: the dust is blown out from under it to both sides.
func _flap(strength: float) -> void:
	sound(&"wing_flap_heavy", randf_range(0.92, 1.06))
	feel(&"flap", false, Vector3.INF, strength)
	IronWave.roll(get_parent(), feet() + Vector3.UP * 0.08, FLAP_REACH * strength, _wind_look(), 0.35, 0.5, 0.0).cold()
	var aside := _facing().cross(Vector3.UP)
	for way: Vector3 in [aside, -aside, -_facing()]:
		IronDust.puff(get_parent(), IronDust.Kind.LOW, feet() + way * 1.8, 1.4, roundi(9.0 * strength), look_of_fx(), 7.5 * strength, way)


## Wind has no fire in it: only the colour of the dust.
func _wind_look() -> DemonFxLook:
	if _wind == null:
		_wind = DemonFxLook.new()
		var look := look_of_fx()
		_wind.core = Color(look.dust.lightened(0.45), 1.0)
		_wind.glow = Color(look.dust, 1.0)
		_wind.ink = Color(look.dust.darkened(0.4), 1.0)
	return _wind


## Straight ahead through whatever stands there, spikes coming up behind it; then its chains lash the way it came, wider
## than it is.
func _rush(m: DemonBossMove, target: Node3D) -> void:
	var over := m.windup + m.duration
	var strip: Array[DemonArea] = []
	beat(0.0, func() -> void:
		face(aim_point(target))
		strip.append(DemonArea.line(feet(), _facing(), maxf(clear_way(_facing(), m.size), LEAST_STRIP), m.width))
		mark(strip[0], m.windup)
		take_pose(m.pose, m.windup)
		_gather("Brow", m.windup, 3.4, 8)
		if body() != null:
			body().light_up("HornGlow", 1.4)
			body().light_up("CracksFace", 1.3)
		sound(&"charge_growl"))
	# A paw rakes the ground, twice.
	for share: float in [0.4, 0.68]:
		beat(m.windup * share, func() -> void:
			IronDust.puff(get_parent(), IronDust.Kind.LOW, spot("ArmR"), 0.5, 6, look_of_fx(), 4.0, -_facing())
			sound(&"footstep", 1.25))
	beat(m.windup, func() -> void:
		_marks.erase(strip[0])
		_pass_through()
		show_blow()
		_sound_blow()
		sound(&"charge")
		feel(&"rush")
		IronDust.burst(get_parent(), feet() - _facing() * 1.5, 1.6, 1.1, look_of_fx(), -_facing())
		if body() != null:
			body().chains.heat_up(0.7)
			body().gallop(m.duration)
			body().chains.drag(m.duration))
	slide(m.windup, m.duration, func() -> Vector3: return floor_spot(strip[0].origin + strip[0].way * strip[0].reach))
	var blow: Array[DemonStrike] = []
	along_strip(m.windup, m.duration, func() -> DemonArea: return strip[0], func(piece: DemonArea) -> void:
		if blow.is_empty():
			blow.append(strike_of(m.power))
			blow[0].push = m.push
		hit_once(piece, m, blow[0])
		sound(&"footstep", 0.85))
	beat(over, func() -> void:
		_stand_firm()
		# Both front feet stop it.
		feel(&"rush_halt")
		for at: String in ["ArmL", "ArmR"]:
			IronDust.puff(get_parent(), IronDust.Kind.LOW, spot(at) * Vector3(1.0, 0.0, 1.0), 0.6, 7, look_of_fx(), 5.0, strip[0].way))
	hold(over + m.recover)
	var lash := own().rush_lash
	if lash != null:
		strike(over + m.gap, lash, func() -> DemonArea:
			if body() != null:
				body().chains.lash(-strip[0].way, strip[0].reach, lash.width, lash.windup)
			sound(&"tail_swing", 0.9)
			return DemonArea.line(strip[0].origin, strip[0].way, strip[0].reach, lash.width))


## Up in a leap and down on the circle with both front feet; a flight ends with it.
func _dive(m: DemonBossMove, target: Node3D) -> void:
	var goal := _dive_spot(target, m.max_range)
	beat(0.0, func() -> void:
		lift = own().leap_lift
		IronWave.roll(get_parent(), feet() + Vector3.UP * 0.05, 3.2, look_of_fx(), 0.45, 0.28, 0.0)
		AbyssRupture.loose(get_parent(), PackedVector3Array([spot("LegL"), spot("LegR")]), Vector3.UP, look_of_fx(), 0.9) \
				.made_of(IronImpact.STONE, IronImpact.SPIKE, IronImpact.RIFT).with_stones(0, 9)
		IronDust.burst(get_parent(), feet(), 1.8, 0.9, look_of_fx())
		sound(&"dive_takeoff")
		feel(&"dive_leap"))
	beat(m.windup * 0.26, _flap.bind(0.8))
	slide(m.windup * 0.35, m.windup * 0.55, func() -> Vector3: return goal)
	beat(m.windup * 0.8, func() -> void: lift = 0.0)
	strike(0.0, m, func() -> DemonArea: return DemonArea.circle(goal, m.size), func(area: DemonArea, _bled: bool) -> void:
		# A wave from under each of the two feet it came down on.
		var aside := _facing().cross(Vector3.UP) * 1.8
		for way: Vector3 in [aside, -aside]:
			IronWave.roll(get_parent(), area.origin + _facing() * 1.6 + way + Vector3.UP * 0.05, area.reach * 0.75, look_of_fx(), 0.9, 0.34, 2.2)
		sound(&"dive_impact")
		_touch_down())
	beat(m.windup + 0.55, func() -> void:
		IronDust.puff(get_parent(), IronDust.Kind.RISING, feet(), 3.0, 12, look_of_fx(), 1.4)
		sound(&"exhausted_breath", 1.15))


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
		_gather("Throat", m.windup, 2.6, 6)
		if body() != null:
			body().light_up("CracksFace", 0.8)
		sound(&"roar")
		sound(&"demonic_link")
		var chains := kin.map(func(_unit: Enemy) -> DragonLinks: return _lend_links(own().bond_material))
		for unit in kin:
			_lend_mark(HOLD_MARK, unit.global_position, DragonBonds.RING_SIZE, m.windup).follows = unit
		_each_tick = func(_delta: float) -> void:
			var share := clampf(move_time / m.windup, 0.05, 1.0)
			for i in kin.size():
				var unit: Variant = kin[i]
				(chains[i] as Node3D).visible = is_instance_valid(unit)
				if is_instance_valid(unit):
					(chains[i] as DragonLinks).crawl(spot("ChainL"), (unit as Node3D).global_position + DragonBonds.CHEST, share, move_time))
	beat(m.windup, func() -> void:
		show_blow()
		_take_back()
		var links := DragonBonds.new()
		links.setup(self, kin)
		_lay(links, feet())
		sound(&"link_connect")
		feel(m.id))
	hold(m.windup + m.recover)


## Blow after blow with no pause between, each one marked, then it stands spent.
func _free_roar(m: DemonBossMove, target: Node3D) -> void:
	var blows := own().roar_blows
	beat(0.0, func() -> void:
		_touch_down()
		if body() != null:
			body().light_up("CracksFace", 1.4)
			body().light_up("CracksBody", 1.4)
		sound(&"roar"))
	for i in (m.hits if not blows.is_empty() else 0):
		var blow := blows[i % blows.size()]
		if i > 0:
			slide(m.gap * i - 0.15, 0.15, func() -> Vector3: return _step_after(target, m.width))
		strike(m.gap * i, blow, func() -> DemonArea: return ground_of(blow, target))
		# Its body goes from blow to blow: the next begins once the one before has landed.
		var lag := ROAR_LAG if i > 0 else 0.0
		beat(m.gap * i + lag, func() -> void:
			if body() != null:
				var motion := ROAR_ROUND[i % ROAR_ROUND.size()]
				body().act(motion, blow.windup - lag)
				body().heat("Mace", 1.0 if ChainedDragonModel.TAIL_BLOWS.has(motion) else 0.0))
		hold(m.gap * i + blow.windup + m.recover)
	var spent_at := _ends_at - m.recover + 0.3
	beat(spent_at, func() -> void:
		take_pose(&"spent", 0.8)
		if body() != null:
			body().cool_down()
		sound(&"roar_cut"))
	for i in BREATHS:
		beat(spent_at + 0.5 + BREATH_GAP * i, _breathe_out)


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
	if is_instance_valid(_breath):
		_breath.stop()
	if is_instance_valid(_aim):
		_aim.snap_off()
	if tether() != null:
		_tether.wrench = 0.0


func _on_died() -> void:
	super()
	if is_dead:
		sound(&"death")


func _play_death_anim() -> void:
	if is_ally or body() == null or not is_inside_tree():
		super()
		return
	var last := (load(DEATH_SCENE) as GDScript).new() as Node
	add_child(last)
	last.call(&"begin", self)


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
