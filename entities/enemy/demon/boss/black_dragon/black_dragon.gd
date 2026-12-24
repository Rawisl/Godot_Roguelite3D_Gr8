class_name BlackDragon
extends DemonBoss
## The Black Dragon: every move is announced plainly, and its fire leaves the ground burning.
## It fights on foot at first. From the second stage it hovers for a while, comes down with a crash, walks, and rises
## again; in the last one its fire spreads wider and lies longer. Each notch makes burning ground last longer.

const METEOR := preload("res://entities/enemy/demon/boss/black_dragon/dragon_meteor.tscn")
const METEOR_SCRIPT := preload("res://entities/enemy/demon/boss/black_dragon/dragon_meteor.gd")
const Sfx := preload("res://audio/black_dragon_sfx.gd")
## Colours of its fire with no heat in it, for claws, tail and wings, and of the darkness it roars out.
const CLAW_LOOK := preload("res://art/vfx/demon/looks/dragon_claw.tres")
const DARK_LOOK := preload("res://art/vfx/demon/looks/dragon_void.tres")
## Game seconds a drop of the chase shows in red before it burns.
const DROP_WARNING := 0.4
## Metres its fire comes down ahead of it while it chases, its head hanging, and how far from there to the end of the fire.
const FIRE_AHEAD := 3.6
const FIRE_RUN := 1.8
## Metres from the commander the chase flies on straight at, and turns back at.
const PASS_NEAR := 1.2
const PASS_FAR := 4.0
## A breath that starts against a rock is still this long.
const LEAST_FIRE := 1.5
## Share of the breath that follows at which it comes down on the ground.
const BREATH_TOUCH := 0.26
## Game seconds one slice of the sweep pours.
const SLICE_TIME := 0.2
## Degrees to its side the sweep all the way round begins at.
const ROUND_FROM := 75.0
## Where along the breath the trail it burns lies, and the metres that jumps by before a new one is begun.
const TRAIL_AT := 0.72
const TRAIL_BREAK := 2.5
## Metres it hangs back from the middle of the circle it breathes on.
const NOVA_BACK := 2.6
## Seconds before it comes down out of the circle of fire that the ground is marked.
const NOVA_WARNING := 0.9
## Game seconds a drop of the rain waits in its gate.
const GATE_WAIT := 0.25
## Share of a slice its fire fills, so the six can be told apart.
const SLICE_FILL := 0.8
## Game seconds its body goes on in the roar.
const ROAR_TIME := 0.8
## Share of the wait of the fire orbs at which they leave its mouth.
const ORB_LAUNCH := 0.45
## Seconds after its landing the ground is heard to settle.
const AFTERSHOCK := 0.28
## Metres a cut of the commander's must be able to push a unit to count as a heavy one, and the seconds between two flinches.
const HEAVY_CUT := 1.5
const FLINCH_GAP := 0.14
## Game seconds of its death: until it is down, and until it has burnt away.
const DEATH_FALL := 1.35
const DEATH_BURN := 2.1
## Game seconds it reels when its armour breaks.
const BROKEN_TIME := 1.9
## The light along its edges in the last stage.
const RAGE_RIM := 2.6

var airborne := false

## Game seconds until it rises or may land.
var _mode_left := 0.0
var _fires: Array[Node] = []
## How many of the fires were there before the running move, and the meteors of it still in the air.
var _older_fires := 0
var _falling: Array[Node] = []
## Moves the dragon each tick of a flying move: takes the game seconds.
var _flight := Callable()
## The commander it flies over meanwhile without shoving it along, and whether the chase is past it.
var _flown_over: PhysicsBody3D
var _passing := false
var _blocked := false
var _turn_from := 0.0
var _turn_to := 0.0
var _turn_start := 0.0
var _turn_end := -1.0
## Pictures that go with the move when it is cut short.
var _shown: Array[Node] = []
var _breath: DragonBreath
var _body: BlackDragonModel
var _sfx: Sfx
var _aura: DragonAura
## Seconds its body goes on in the next blow, and the side its head sweeps from meanwhile.
var _goes_on := 0.0
var _sweeps_from := 0.0
var _last_flinch := -1.0
## What a breath that lasts does each tick: takes the game seconds.
var _beam := Callable()
## Radians the breath points to a side of the body, and radians a second it turns.
var _aim := 0.0
var _aim_pace := 0.0
var _sear: DragonSear
var _trails: Array[Node] = []
var _portals: Array[DragonPortal] = []


func _ready() -> void:
	super()
	_body = find_child("BlackDragonModel", true, false) as BlackDragonModel
	_sfx = Sfx.new()
	add_child(_sfx)
	if _body == null:
		return
	_body.stepped.connect(_on_step)
	_body.flapped.connect(_sfx.play.bind(&"flap"))
	_body.breathed.connect(_sfx.play.bind(&"idle_breath"))
	health.damaged.connect(_on_struck)


func dragon() -> BlackDragonData:
	var own := data as BlackDragonData
	return own if own != null else BlackDragonData.new()


#region On foot and in the air
func _update_state(delta: float) -> void:
	super(delta)
	if stage < 2 or current_state == Enums.EnemyState.SPAWN or is_dead:
		return
	_mode_left -= delta
	if _mode_left <= 0.0 and move == null and not airborne:
		take_off()


func _on_stage(new_stage: int) -> void:
	if new_stage == 2:
		_mode_left = dragon().first_flight
	if new_stage == 3:
		_rage()


## The last stage: smoke and embers hang about it, its edges and its spines burn, its voice is deeper.
func _rage() -> void:
	_sfx.rage()
	_aura = DragonAura.rise(self, CLAW_LOOK)
	AbyssFlash.light(get_parent(), feet() + Vector3.UP * 2.5, CLAW_LOOK, 12.0, 5.0, 0.6)
	DragonRing.roll(get_parent(), feet() + Vector3.UP * 0.05, 7.0, CLAW_LOOK, 1.2, 0.7)
	if _body != null:
		_body.set_rim(RAGE_RIM)
		_douse()


func take_off() -> void:
	airborne = true
	lift = dragon().hover_lift
	_mode_left = dragon().air_time
	if _body != null:
		_body.act(&"rise", 0.5)
	_leave_ground()


## Dust, stones and dark smoke thrown up from where it stood.
func _leave_ground() -> void:
	_sfx.play(&"takeoff")
	DragonSmoke.puff(get_parent(), feet() + Vector3.UP * 0.4, Vector3.UP, _more(9), look_of_fx(), 5.0, 1.6, 1.2)
	AbyssSparks.throw(get_parent(), AbyssSparks.Kind.CHIP, feet() + Vector3.UP * 0.2, Vector3.UP, 8, CLAW_LOOK, 7.0, 55.0, 1.4)
	DragonRing.roll(get_parent(), feet() + Vector3.UP * 0.05, 4.5, CLAW_LOOK, 0.4, 0.4)


## Its time in the air is up: whatever it would have done, it lands.
func _choose(gap: float) -> DemonBossMove:
	if airborne and _mode_left <= 0.0:
		return boss().find_move(&"landing")
	return super(gap)


func _may_use(m: DemonBossMove, gap: float) -> bool:
	if airborne and not dragon().air_moves.has(m.id):
		return false
	if not airborne and dragon().air_only.has(m.id):
		return false
	return super(m, gap)
#endregion


#region Moves
func start_move(m: DemonBossMove, target: Node3D) -> void:
	_fires = _still_there(_fires)
	_older_fires = _fires.size()
	super(m, target)


func perform(m: DemonBossMove, target: Node3D) -> void:
	match m.id:
		&"tail": _tail(m, target)
		&"black_breath": _follow_breath(m, target)
		&"fire_nova": _fire_nova(m, target)
		&"fire_sweep": _fire_sweep(m)
		&"fire_orbs": _fire_orbs(m, target)
		&"landing": _landing(m, target)
		&"fire_rain": _fire_rain(m, target)
		&"chase_fire": _chase_fire(m, target)
		_: super(m, target)


## Turns its back on the target, then the tail sweeps the ground behind it.
func _tail(m: DemonBossMove, target: Node3D) -> void:
	var way := _way_to(target)
	turn(0.0, m.windup * 0.7, -way)
	strike(0.0, m, func() -> DemonArea: return DemonArea.cone(feet(), way, m.size, m.arc_deg))


#region The breath that follows
## A strip from under its mouth. For as long as it pours the head goes after the target, slow to turn and slow to turn
## back, no farther than its neck allows: whoever is quick, near or beside it gets away.
func _follow_breath(m: DemonBossMove, target: Node3D) -> void:
	var warned: Array[DemonArea] = []
	beat(0.0, func() -> void:
		if is_instance_valid(target):
			face(target.global_position)
		_aim = 0.0
		_aim_pace = 0.0
		_goes_on = m.duration
		take_pose(m.pose, m.windup)
		_sfx.play(&"black_breath_charge")
		_fill_with_fire(m.windup, 2.3)
		warned.append(_breath_line(m, target))
		mark(warned[0], m.windup))
	beat(m.windup, func() -> void:
		_marks.erase(warned[0])
		show_blow()
		_douse_all_but_maw()
		_sfx.play(&"black_breath_hit")
		_sfx.pour(m.duration)
		_feel(&"black_breath", warned[0].origin, warned[0].way, false)
		_pour(warned[0], m.duration, 1.0)
		_sear = DragonSear.lay(get_parent(), warned[0])
		_shown.append(_sear)
		var ticks := {"hit": 0.0, "burn": _burning(_lay_trail(m, dragon().trail_width, 0.05, m.pool_seconds), m, dragon().trail_width, m.pool_seconds)}
		_beam = func(delta: float) -> void: _tick_breath(m, target, ticks, delta))
	beat(m.windup + m.duration, _end_beam)
	hold(m.windup + m.duration + m.recover)


## The ground under the breath as it points now.
func _breath_line(m: DemonBossMove, target: Node3D) -> DemonArea:
	var way := _facing().rotated(Vector3.UP, _aim)
	var from := _neck() + way * dragon().mouth_ahead
	var length := m.size * spread()
	# At the barrier the breath reaches it.
	if _is_hero(target):
		length = minf(length, maxf(LEAST_FIRE, _clear_from(from, way, length)))
	return DemonArea.line(from, way, length, m.width * spread())


func _neck() -> Vector3:
	return feet() + _facing() * dragon().neck_ahead


func _tick_breath(m: DemonBossMove, target: Node3D, ticks: Dictionary, delta: float) -> void:
	_turn_breath(target, delta)
	var area := _breath_line(m, target)
	if _breath != null and _breath.visible:
		_breath.aim(area.origin, area.way, area.reach, BREATH_TOUCH)
	if is_instance_valid(_sear):
		_sear.move_to(area)
	if _body != null:
		_body.aim(rad_to_deg(_aim))
	ticks.hit -= delta
	if ticks.hit <= 0.0:
		ticks.hit += m.gap
		# Tick after tick: only its first moment is felt.
		var blow := strike_of(m.power)
		blow.is_dot = true
		blow.land_in(get_tree(), area)
	_burn_along(ticks.burn, area.origin + area.way * area.reach * TRAIL_AT, delta)


## The head gathers speed toward the target and loses it again as it comes round to it or has to turn back.
func _turn_breath(target: Node3D, delta: float) -> void:
	var limit := deg_to_rad(dragon().aim_limit_deg)
	var most := deg_to_rad(dragon().aim_speed_deg) * get_slow_factor()
	var goal := _aim
	if is_instance_valid(target):
		var to := (target.global_position - _neck()) * Vector3(1.0, 0.0, 1.0)
		if to.length_squared() > 0.01:
			goal = clampf(angle_difference(rotation.y, atan2(to.x, to.z)), -limit, limit)
	var rise := deg_to_rad(dragon().aim_rise_deg)
	var off := goal - _aim
	# No faster than it can still stop by the time it is there.
	var wanted := signf(off) * minf(most, sqrt(1.4 * rise * absf(off)))
	_aim_pace = move_toward(_aim_pace, wanted, rise * delta)
	_aim = clampf(_aim + _aim_pace * delta, -limit, limit)
	if absf(_aim) >= limit and signf(_aim_pace) == signf(_aim):
		_aim_pace = 0.0


func _end_beam() -> void:
	_beam = Callable()
	for trail in _still_there(_trails):
		(trail as DragonTrail).close()
	if _breath != null and _breath.visible:
		_breath.stop()
	if is_instance_valid(_sear):
		_sear.queue_free()
	_sear = null
	if _body != null:
		_body.aim(INF)
		_body.light_up("Maw", 0.0)


## Metres clear that way from a point on the ground, before a rock, a pillar or the barrier.
func _clear_from(from: Vector3, way: Vector3, length: float) -> float:
	var eye := from + Vector3.UP
	var ray := PhysicsRayQueryParameters3D.create(eye, eye + way * length, Tower.SHOT_BLOCKER_LAYER)
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	var free := length if hit.is_empty() else eye.distance_to(hit.position)
	var fortress := get_tree().get_first_node_in_group(&"fortress") as Node3D
	var ring := _ring_radius(fortress) + 0.6 if fortress != null else 0.0
	if ring <= 0.6:
		return free
	var step := 0.0
	while step < free and _flat_length(from + way * step - fortress.global_position) >= ring:
		step += 0.5
	return minf(free, step)
#endregion


## It rises over whoever stands within its reach, pours its fire straight down on them, and drops on where they are by
## then. With nobody in reach it does both where it stands.
func _fire_nova(m: DemonBossMove, target: Node3D) -> void:
	var over := m.windup + m.gap
	var centre: Array[Vector3] = [feet()]
	strike(0.0, m, func() -> DemonArea:
		centre[0] = _under(target, m.max_range)
		if centre[0].distance_to(feet()) > 1.0:
			face(centre[0])
		return DemonArea.circle(centre[0], m.size * spread()))
	beat(m.windup * 0.18, func() -> void:
		lift = dragon().nova_lift
		_leave_ground()
		_fly_by(func(_delta: float) -> void: pass))
	# Its head hangs ahead of it: that is what must be over the middle.
	slide(m.windup * 0.2, m.windup * 0.75, func() -> Vector3: return floor_spot(centre[0] - _facing() * NOVA_BACK))
	var warned: Array[DemonArea] = []
	beat(over - NOVA_WARNING, func() -> void:
		warned.append(DemonArea.circle(_under(target, m.max_range), m.width))
		mark(warned[0], NOVA_WARNING)
		_shown.append(DragonOmen.warn(get_parent(), warned[0].origin, m.width, NOVA_WARNING, true)))
	beat(over - 0.5, func() -> void:
		take_pose(&"slam", 0.5)
		_sfx.play(&"dive"))
	slide(over - 0.55, 0.45, func() -> Vector3: return warned[0].origin)
	beat(over - 0.2, func() -> void: lift = 0.0)
	beat(over, func() -> void:
		_marks.erase(warned[0])
		show_blow()
		if airborne:
			airborne = false
			_mode_left = dragon().foot_time
		var blow := strike_of(dragon().nova_landing_power)
		blow.push = dragon().nova_landing_push
		var hurt := _hurts_hero(blow, warned[0])
		_sfx.play(&"landing_hit")
		_feel(&"nova_landing", warned[0].origin, Vector3.ZERO, hurt)
		_crash(warned[0]))
	beat(over + AFTERSHOCK, func() -> void: _sfx.play(&"aftershock"))
	hold(over + m.recover)


## The ground under a target it can get over, its own when that is farther away than furthest metres.
func _under(target: Node3D, furthest: float) -> Vector3:
	if not is_instance_valid(target) or not _is_hero(target) or gap_to(target) > furthest:
		return feet()
	return landing_spot(target, furthest)


## Slice by slice from one edge of the fan to the other: the red runs ahead, the fire follows. A body burns once.
## In the last stage it goes all the way round, and that ground burns out soon.
func _fire_sweep(m: DemonBossMove) -> void:
	var whole := stage >= 3
	var slice_deg := m.arc_deg / maxi(2, m.count)
	var arc := dragon().last_sweep_deg if whole else m.arc_deg
	var slices := roundi(arc / slice_deg)
	var side := 1.0 if _ai_roll() < 0.5 else -1.0
	var from := -ROUND_FROM if whole else -arc * 0.5
	var reach := m.size if whole else m.size * spread()
	var ways: Array[Vector3] = []
	for i in slices:
		ways.append(_facing().rotated(Vector3.UP, deg_to_rad((from + slice_deg * (i + 0.5)) * side)))
	turn(0.0, m.windup * 0.4, ways[0])
	spin(m.windup, m.gap * (slices - 1), slice_deg * (slices - 1) * side)
	beat(0.0, func() -> void:
		_goes_on = m.gap * (slices - 1) + SLICE_TIME
		_sweeps_from = -side
		take_pose(m.pose, m.windup)
		_sfx.play(&"fire_sweep_charge")
		_fill_with_fire(m.windup, 2.0))
	beat(m.windup, _douse_all_but_maw)
	var burnt: Array[Node3D] = []
	for i in slices:
		var area := DemonArea.cone(feet(), ways[i], _fire_reach(ways[i], reach), slice_deg)
		beat(m.gap * i, func() -> void: mark(area, m.windup))
		beat(m.windup + m.gap * i, func() -> void:
			_marks.erase(area)
			show_blow()
			var blow := strike_of(m.power)
			blow.spared = burnt
			var hp := _hero_hp(hero())
			burnt.append_array(blow.land_in(get_tree(), area))
			_feel(&"fire_sweep" if i == 0 else &"slice", area.origin + area.way * 5.0, area.way, _hero_hp(hero()) < hp)
			_pour(area, SLICE_TIME, SLICE_FILL)
			DragonFlame.burst(get_parent(), area.origin + area.way * area.reach * 0.72, 2.2, 0.8, look_of_fx(), 0.5)
			lay_pool(area, m, dragon().last_sweep_pool if whole else -1.0)
			_sfx.play(&"slice")
			if i == slices - 1:
				_sfx.play(&"breath_end"))
	hold(m.windup + m.gap * (slices - 1) + m.recover)


## The first on the target, the others round it. Their circles show at once; it tosses them up out of its mouth.
func _fire_orbs(m: DemonBossMove, target: Node3D) -> void:
	var middle := aim_point(target)
	var turned := _ai_roll() * TAU
	var others := maxi(1, m.count - 1)
	var launch := m.windup * ORB_LAUNCH
	beat(0.0, func() -> void:
		take_pose(m.pose, launch)
		_sfx.play(&"orb_warning")
		_fill_with_fire(launch, 1.8))
	beat(launch, func() -> void:
		show_blow()
		_sfx.play(&"orb_launch")
		AbyssFlash.light(get_parent(), mouth().global_position, look_of_fx(), 8.0, 4.0, 0.25)
		AbyssSparks.throw(get_parent(), AbyssSparks.Kind.EMBER, mouth().global_position, Vector3.UP + _facing() * 0.4, 14, look_of_fx(), 12.0, 24.0))
	for i in m.count:
		var out := Vector3.ZERO if i == 0 else Vector3.FORWARD.rotated(Vector3.UP, turned + TAU * i / others) * m.size
		drop(m.gap * i, m, middle + out, launch, 7.0 + 1.6 * i)
	hold(m.windup + m.gap * (m.count - 1) + m.recover)


## Its sign comes first: the red circle with its cracks where it will land, then the dragon.
func _landing(m: DemonBossMove, target: Node3D) -> void:
	var spot := landing_spot(target, m.max_range)
	beat(0.0, func() -> void:
		_shown.append(DragonOmen.warn(get_parent(), spot, m.size, m.windup, true)))
	beat(m.windup * 0.12, func() -> void:
		lift = dragon().landing_lift
		_leave_ground()
		_trail_smoke())
	beat(m.windup * 0.6, func() -> void: _sfx.play(&"dive"))
	slide(m.windup * 0.35, m.windup * 0.6, func() -> Vector3: return spot)
	beat(m.windup * 0.9, func() -> void: lift = 0.0)
	strike(0.0, m, func() -> DemonArea: return DemonArea.circle(spot, m.size), func(_area: DemonArea, _bled: bool) -> void:
		airborne = false
		_mode_left = dragon().foot_time)
	beat(m.windup + AFTERSHOCK, func() -> void: _sfx.play(&"aftershock"))


## Circles over the commander while fire comes out of gates that hang round them; every third drop is aimed at where they
## stand.
func _fire_rain(m: DemonBossMove, target: Node3D) -> void:
	var middle: Array[Vector3] = [aim_point(target)]
	var lasts := m.gap * (m.count - 1) + GATE_WAIT + 0.5
	var turned := _ai_roll() * TAU
	beat(0.0, func() -> void:
		take_pose(m.pose, 0.5)
		_portals.clear()
		if _body != null:
			_body.light_up("Veins", 1.0)
			_body.light_up("Ridge", 1.0)
		lift = dragon().rain_lift
		_fly_by(func(delta: float) -> void:
			var prey := hero()
			if prey != null:
				middle[0] = prey.global_position * Vector3(1.0, 0.0, 1.0)
			_circle(middle[0], delta)
			_hang_portals(middle[0], turned, delta)))
	for i in dragon().portals:
		beat(0.07 * i, func() -> void:
			_portals.append(DragonPortal.open(get_parent(), _portal_spot(middle[0], turned, i), middle[0], dragon().portal_width, look_of_fx(), lasts))
			_shown.append(_portals[-1])
			_sfx.play(&"portal_open"))
	for i in m.count:
		beat(m.gap * i, func() -> void:
			var out := Vector3.ZERO
			if i % 3 != 0:
				out = Vector3.FORWARD.rotated(Vector3.UP, _ai_roll() * TAU) * lerpf(m.width * 1.5, m.size, _ai_roll())
			# Not the one next to the last: they flare all round.
			_drop_now(m, middle[0] + out, GATE_WAIT, 0.8, _portals[(i * 2) % _portals.size()]))
		beat(m.gap * i + GATE_WAIT, func() -> void:
			_sfx.play(&"spit_aimed" if i % 3 == 0 else &"spit")
			var gate: DragonPortal = _portals[(i * 2) % _portals.size()]
			if is_instance_valid(gate):
				gate.flare())
	hold(m.gap * (m.count - 1) + m.windup + m.recover)


func _portal_spot(middle: Vector3, turned: float, index: int) -> Vector3:
	var out := Vector3.FORWARD.rotated(Vector3.UP, turned + TAU * index / dragon().portals)
	return middle + out * dragon().portal_ring + Vector3.UP * dragon().portal_height


## The gates drift after the commander.
func _hang_portals(middle: Vector3, turned: float, delta: float) -> void:
	for i in _portals.size():
		if is_instance_valid(_portals[i]):
			var at := _portals[i].global_position.lerp(_portal_spot(middle, turned, i), minf(1.0, delta * 2.5))
			_portals[i].hang(at, middle)


## High over the ground with its head hanging, it breathes down and follows the commander with the fire ahead of it.
func _chase_fire(m: DemonBossMove, target: Node3D) -> void:
	var ahead: Array[Vector3] = [aim_point(target)]
	beat(m.windup * 0.15, func() -> void: lift = dragon().chase_lift)
	strike(0.0, m, func() -> DemonArea: return DemonArea.circle(floor_spot(_fire_spot()), m.size * spread()),
			func(_area: DemonArea, _bled: bool) -> void:
				_pour_down(m)
				_fly_by(func(delta: float) -> void:
					var prey := hero()
					if prey != null:
						ahead[0] = prey.global_position
					_chase(ahead[0], delta)))
	var over := m.windup + m.duration
	beat(m.windup + 0.35, func() -> void:
		if _body != null:
			_body.act(&"glide", 0.25))
	beat(over, func() -> void:
		_stop_flying()
		_end_beam()
		_sfx.end_loop()
		_sfx.play(&"brake")
		lift = dragon().hover_lift
		if _body != null:
			_body.act(&"brake", 0.3)
		DragonSmoke.puff(get_parent(), mouth().global_position, Vector3.UP, _more(6), look_of_fx(), 2.5, 0.6)
		AbyssSparks.throw(get_parent(), AbyssSparks.Kind.CHIP, feet() + Vector3.UP, Vector3.UP - _facing(), 6, CLAW_LOOK, 7.0, 35.0, 0.6))
	hold(over + m.recover)


## Where its breath meets the ground while its head hangs.
func _fire_spot() -> Vector3:
	return feet() + _facing() * FIRE_AHEAD


## The breath of the chase: down out of its mouth onto the trail it burns. The trail shows red a little ahead of it, and
## the fire follows that line whichever way the dragon turns.
func _pour_down(m: DemonBossMove) -> void:
	_sfx.loop(&"jet")
	var wide := m.width * 2.0 * spread()
	var run := DemonArea.line(_fire_spot() - _facing() * FIRE_RUN, _facing(), FIRE_RUN * 2.0, wide)
	_breath = DragonBreath.pour(get_parent(), mouth(), run, look_of_fx(), m.duration, 1.0, 0.45)
	_breath._fill(48)
	if _body != null:
		_body.paint_light("Maw", look_of_fx())
		_body.light_up("Maw", 1.3)
	var trail := _lay_trail(m, wide, DROP_WARNING, dragon().chase_burn)
	trail.lead_to(floor_spot(_fire_spot()))
	var burn := _burning(trail, m, wide, dragon().chase_burn)
	_beam = func(delta: float) -> void:
		_burn_along(burn, floor_spot(_fire_spot() + _facing() * dragon().chase_speed * DROP_WARNING), delta)
		if _breath == null or not _breath.visible or not is_instance_valid(burn.trail):
			return
		var fire := (burn.trail as DragonTrail).fire_at()
		# A new trail has not caught yet: the fire is where the head hangs.
		var at := fire if fire.is_finite() and fire.distance_to(_fire_spot()) < TRAIL_BREAK else _fire_spot()
		_breath.aim(at - _facing() * FIRE_RUN, _facing(), FIRE_RUN * 2.0, 0.7)


#region Trails
func _lay_trail(_m: DemonBossMove, wide: float, warned: float, seconds: float) -> DragonTrail:
	var trail := DragonTrail.start(get_parent(), wide, warned, seconds * linger(), look_of_fx())
	_trails = _still_there(_trails)
	_trails.append(trail)
	return trail


## What _burn_along keeps in mind of a trail.
func _burning(trail: DragonTrail, m: DemonBossMove, wide: float, seconds: float) -> Dictionary:
	return {"trail": trail, "move": m, "wide": wide, "seconds": seconds, "last": Vector3.INF, "led": Vector3.INF, "wait": m.gap}


## Leads a trail on to a point, and lays the ground that hurts from where its fire was to where it is, piece by piece.
func _burn_along(burn: Dictionary, lead: Vector3, delta: float) -> void:
	var trail: DragonTrail = burn.trail
	if not is_instance_valid(trail):
		return
	# Over a rock or a wall it cannot run on: another begins beyond.
	if (burn.led as Vector3).is_finite() and lead.distance_to(burn.led) > TRAIL_BREAK:
		trail.close()
		trail = _lay_trail(burn.move, burn.wide, trail._warned, burn.seconds)
		burn.trail = trail
		burn.last = Vector3.INF
	burn.led = lead
	if floor_spot(lead).distance_to(lead * Vector3(1.0, 0.0, 1.0)) < 0.5:
		trail.lead_to(lead)
	burn.wait -= delta
	if burn.wait > 0.0:
		return
	burn.wait += (burn.move as DemonBossMove).gap
	var now := trail.fire_at()
	if not now.is_finite():
		return
	if (burn.last as Vector3).is_finite() and now.distance_to(burn.last) > 0.3:
		var way := (now - (burn.last as Vector3)).normalized()
		# Each laps over the one before by a little.
		var area := DemonArea.line((burn.last as Vector3) - way * 0.4, way, now.distance_to(burn.last) + 0.4, burn.wide)
		var pool := super.lay_pool(area, burn.move, burn.seconds * linger())
		# The trail is what is seen of it.
		pool.visible = false
		_fires.append(pool)
		_sfx.play(&"drop")
	burn.last = now
#endregion


## A meteor called at a time of the move; m.windup later it lands. It leaves the mouth after flies_after seconds and goes
## arch metres over the straight way.
func drop(start: float, m: DemonBossMove, at: Vector3, flies_after: float = 0.0, arch: float = 6.0) -> void:
	beat(start, func() -> void: _drop_now(m, at, flies_after, arch))


func _drop_now(m: DemonBossMove, at: Vector3, flies_after: float, arch: float, out_of: Node3D = null) -> void:
	var meteor := METEOR.instantiate() as METEOR_SCRIPT
	meteor.look = look_of_fx()
	meteor.strength = m.strength
	meteor.sounds = _sfx
	meteor.landed = _on_meteor
	meteor.come_from(out_of if out_of != null else mouth(), flies_after, arch)
	get_parent().add_child(meteor)
	_falling.append(meteor)
	meteor.fall(floor_spot(at), m.width * spread(), m.windup, strike_of(m.power))
#endregion


#region What it takes
## It gives under the commander's cuts: a little for each, more for the last of a chain, which the game stops for. It
## never loses its move to one.
func _on_struck(_amount: int, info: DamageInfo) -> void:
	if info == null or info.is_dot or is_dead or not info.is_from_commander():
		return
	var now := TimeManager.game_time
	var heavy := not info.is_skill and info.sword_knockback >= HEAVY_CUT
	if now - _last_flinch < FLINCH_GAP and not heavy:
		return
	_last_flinch = now
	var way := info.hit_direction * Vector3(1.0, 0.0, 1.0)
	way = way.normalized() if way.length_squared() > 0.01 else -_facing()
	if _body != null:
		_body.flinch(way, 1.0 if heavy or info.heavy_number else 0.45)
	if heavy and move_is_open():
		_feel(&"struck", feet(), way, false)


## Whether a stop now takes nothing from a blow of its own that is about to fall.
func move_is_open() -> bool:
	return pose_wind < 0.8 or pose_blow > 0.0


## Its armour bursts: it is thrown back on its haunches and shakes itself before it goes on.
func _start_armor_break_transition() -> void:
	var broken_before := phase_broken
	super()
	if broken_before or not phase_broken or _body == null:
		return
	_body.act(&"broken", BROKEN_TIME)
	_sfx.play(&"rage")
	_feel(&"armour", feet(), _facing(), false)
	AbyssSparks.throw(get_parent(), AbyssSparks.Kind.CHIP, _body.mark("Heart").global_position, _facing() + Vector3.UP, _more(18), CLAW_LOOK, 12.0, 70.0, 1.0)
	DragonRing.roll(get_parent(), feet() + Vector3.UP * 0.05, 6.0, CLAW_LOOK, 1.0, 0.5)
#endregion


#region Its body
## The body of the dragon goes with the pose. See BlackDragonModel.act.
func take_pose(pose_name: StringName, windup: float) -> void:
	super(pose_name, windup)
	if _body != null:
		_body.act(pose_name, windup, _goes_on, _sweeps_from)
	_goes_on = 0.0
	_sweeps_from = 0.0


func show_blow() -> void:
	super()
	if _body != null:
		_body.strike()


## Where its fire comes from.
func mouth() -> Node3D:
	return _body.mark("Mouth") if _body != null else self


func _on_step(at: Vector3) -> void:
	_sfx.step()
	DemonDust.puff_at(get_parent(), at + Vector3.UP * 0.1, look_of_fx(), 3, 0.4)


## Its lights go out, but for the spines in the last stage.
func _douse() -> void:
	if _body == null:
		return
	for part: String in ["Veins", "Claws", "Maw"]:
		_body.light_up(part, 0.0)
	_body.light_up("Ridge", 0.55 if stage >= 3 else 0.0)


## Only its throat goes on burning.
func _douse_all_but_maw() -> void:
	_douse()
	if _body != null:
		_body.light_up("Maw", 1.4)


## More of the extras in the last stage.
func _more(count: int) -> int:
	return roundi(count * (1.4 if stage >= 3 else 1.0))
#endregion


#region What it shows
## Its roar has no heat in it.
func look_of_fx() -> DemonFxLook:
	return DARK_LOOK if move != null and move.id == &"dark_roar" else super()


## Each of its blows has a shape of its own on the ground: see show_hit. No spikes.
func burst(_area: DemonArea) -> void:
	pass


## What a blow sounds like is with its picture, how it is felt in _feel().
func _sound_blow() -> void:
	pass


## A blow of its own: felt once, however many it hits, the harder when the commander is hurt.
func land(area: DemonArea, m: DemonBossMove, power: float = 1.0) -> bool:
	var bled := super(area, m, power)
	_feel(m.id, area.origin + (Vector3.ZERO if area.shape == DemonArea.Shape.CIRCLE else area.way * minf(area.reach * 0.5, 5.0)), _way_of_blow(m, area), bled)
	return bled


## Where a blow shoves whoever sees it: claws and tail along their stroke, the rest straight ahead.
func _way_of_blow(m: DemonBossMove, area: DemonArea) -> Vector3:
	match m.id:
		&"claw":
			return (area.way + area.way.cross(Vector3.UP) * -1.6).normalized()
		&"tail":
			return (area.way * 0.5 + area.way.cross(Vector3.UP)).normalized()
	return area.way if area.shape != DemonArea.Shape.CIRCLE else _facing()


## Plays how a blow is felt: the shove and the shake now, the stop an instant later when its picture stands, the rest of
## the beats after that. See BlackDragonData.feel.
func _feel(blow: StringName, at: Vector3, way: Vector3, hurt: bool) -> void:
	var felt: BlowFeel = dragon().feel.get(blow)
	if felt == null:
		return
	felt.strike(at, way, hero())
	var share := BlowFeel.share_at(at, hero())
	if move == null:
		_feel_later(felt, share, hurt)
		return
	beat(move_time + felt.stop_after, func() -> void: felt.hold(hurt))
	for later in felt.beats:
		beat(move_time + later.x, func() -> void: felt.shake_by(later.y * share * BlowFeel.calm()))


## The same with no move to keep the time: its death, its armour.
func _feel_later(felt: BlowFeel, share: float, hurt: bool) -> void:
	var clock := create_tween()
	clock.tween_interval(felt.stop_after)
	clock.tween_callback(felt.hold.bind(hurt))
	for later in felt.beats:
		create_tween().tween_callback(felt.shake_by.bind(later.y * share * BlowFeel.calm())).set_delay(later.x)


func _on_meteor(at: Vector3, large: bool, hurt: bool) -> void:
	_feel(&"meteor" if large else &"meteor_small", at, Vector3.ZERO, hurt)


func _hurts_hero(blow: DemonStrike, area: DemonArea) -> bool:
	var before := _hero_hp(hero())
	blow.land_in(get_tree(), area)
	return _hero_hp(hero()) < before


## Energy gathering on a place of its body (BlackDragonModel.MARKS), and threads of it drawn in from radius metres.
func _gather(at: String, seconds: float, size: float, look: DemonFxLook, radius: float = 0.0, threads: int = 14) -> void:
	if _body == null:
		return
	var part := _body.mark(at)
	_shown.append(DragonHalo.gather(part, seconds, size * 2.2, look, 1.1))
	if radius > 0.0:
		_shown.append(DragonStreams.draw_in(part, seconds, look, radius, _more(threads)))


## Fire gathers in its throat and light runs down its spines to it.
func _fill_with_fire(seconds: float, size: float) -> void:
	_gather("Mouth", seconds, size, look_of_fx())
	_shown.append(DragonStreams.draw_in(mouth(), seconds, CLAW_LOOK, size * 1.8, _more(20)))
	_gather("Throat", seconds, size * 0.5, look_of_fx())
	if _body != null:
		_body.paint_light("Maw", look_of_fx())
		_body.light_up("Maw", 1.3)
		_body.light_up("Ridge", 1.1)
	if seconds < 2.0:
		DragonHaze.heat(mouth(), 3.4, seconds + 0.2)


func show_windup(m: DemonBossMove, area: DemonArea) -> void:
	_sfx.play(StringName(String(m.id) + "_charge"))
	if _body == null:
		return
	match m.id:
		&"claw":
			_body.light_up("Claws", 1.3)
			_gather("ArmR", m.windup, 1.3, CLAW_LOOK, 1.8, 12)
		&"tail":
			_body.light_up("Ridge", 1.2)
			_gather("Tail", m.windup, 1.5, CLAW_LOOK, 2.2, 14)
		&"fire_nova":
			_body.act(m.pose, m.windup, m.duration)
			_fill_with_fire(m.windup, 2.3)
		&"bite":
			_body.paint_light("Maw", look_of_fx())
			_body.light_up("Maw", 1.0)
			_gather("Throat", m.windup, 0.9, look_of_fx())
			_shown.append(DragonStreams.draw_in(mouth(), m.windup, CLAW_LOOK, 5.0, _more(26), Vector3(0.0, -0.35, 1.0), 48.0))
		&"dark_roar":
			_body.act(m.pose, m.windup, ROAR_TIME)
			_body.paint_light("Maw", DARK_LOOK)
			_body.light_up("Maw", 1.3)
			_body.light_up("Veins", 0.7)
			_gather("Mouth", m.windup, 2.6, DARK_LOOK, 6.5, 36)
		&"wing_beat":
			_body.light_up("Veins", 1.4)
			_gather("TipL", m.windup, 1.5, CLAW_LOOK, 2.0, 10)
			_gather("TipR", m.windup, 1.5, CLAW_LOOK, 2.0, 10)
		&"landing":
			_body.light_up("Claws", 1.0)
			_body.light_up("Veins", 0.6)
		&"chase_fire":
			_fill_with_fire(m.windup, 2.0)


func show_hit(m: DemonBossMove, area: DemonArea) -> void:
	_sfx.play(StringName(String(m.id) + "_hit"))
	_douse()
	match m.id:
		&"claw":
			_rake(area)
		&"tail":
			_sweep_tail(area)
		&"fire_nova":
			_pour_round(area, m.duration)
		&"bite":
			_snap_shut(area)
		&"wing_beat":
			_blow_gusts(area)
		&"dark_roar":
			_roar_out(area)
		&"chase_fire":
			_light_ground(area)
		&"landing":
			_crash(area)


## Three cuts one inside the other, from its right to its left, their marks burning on, and force let out where they end.
func _rake(area: DemonArea) -> void:
	var level := get_parent()
	var ends := PackedVector3Array()
	for i in 3:
		var radius := area.reach - 0.3 - 1.5 * i
		var arc := -area.arc_deg * (0.92 - 0.08 * i)
		DragonSlash.sweep(level, area.origin + Vector3.UP * (0.5 + 0.45 * i), area.way, radius, arc, CLAW_LOOK, 2.6, 8.0 + 6.0 * i, 0.13, 0.7).after(0.022 * i).linger(0.34)
		AbyssScar.arc(level, area.origin, area.way, radius, arc, CLAW_LOOK, 0.85, 0.15).smoulder(0.8).with_dust(2, 6)
		ends.append(area.origin + area.way.rotated(Vector3.UP, deg_to_rad(-arc) * 0.46) * radius)
		DragonFlame.burst(level, ends[i], 2.2, 0.45, CLAW_LOOK, 0.45)
		# On the way the claw was going.
		var on := area.way.rotated(Vector3.UP, deg_to_rad(-arc) * 0.46 + PI * 0.4) + Vector3.UP * 0.35
		AbyssSparks.throw(level, AbyssSparks.Kind.EMBER, ends[i] + Vector3.UP * 0.4, on, _more(6), CLAW_LOOK, 13.0, 20.0, 0.3)
	AbyssRupture.loose(level, ends, area.way, CLAW_LOOK, 0.6).with_stones(0, 7, area.way.rotated(Vector3.UP, 0.9))


## One low sickle all the way round behind it, stones and dust along the ground.
func _sweep_tail(area: DemonArea) -> void:
	var level := get_parent()
	DragonSlash.sweep(level, area.origin + Vector3.UP * 0.45, area.way, area.reach, area.arc_deg, CLAW_LOOK, 4.2, 0.0, 0.2, 0.9).linger(0.4)
	for i in 4:
		var out := area.way.rotated(Vector3.UP, deg_to_rad(area.arc_deg) * (0.36 - 0.24 * i))
		DragonSmoke.puff(level, area.origin + out * area.reach * 0.75 + Vector3.UP * 0.3, out + Vector3.UP * 0.3, 2, look_of_fx(), 4.0, 0.7, 0.9)
		AbyssSparks.throw(level, AbyssSparks.Kind.EMBER, area.origin + out * area.reach * 0.9 + Vector3.UP * 0.4, out + Vector3.UP * 0.4, 5, CLAW_LOOK, 9.0, 30.0, 0.4)
	AbyssScar.arc(level, area.origin, area.way, area.reach * 0.84, area.arc_deg, CLAW_LOOK, 1.0, 0.2).smoulder(0.4).with_dust(6, 5)
	var points := PackedVector3Array()
	for i in 5:
		points.append(area.origin + area.way.rotated(Vector3.UP, deg_to_rad(area.arc_deg) * (0.4 - 0.2 * i)) * area.reach * 0.8)
	AbyssRupture.loose(level, points, area.way, CLAW_LOOK, 0.6).with_stones(3, 9, area.way)


func _pour(area: DemonArea, seconds: float, fill: float) -> void:
	if _breath != null and _breath.visible:
		_breath.stop()
	_breath = DragonBreath.pour(get_parent(), mouth(), area, look_of_fx(), seconds, fill)
	AbyssFlash.light(get_parent(), mouth().global_position, look_of_fx(), 7.0, 3.5, 0.25)


## Two jaws of force that shut where its teeth do, a dent in the air and a short push after it. No fire.
func _snap_shut(area: DemonArea) -> void:
	var level := get_parent()
	var at := area.origin + area.way * minf(area.reach * 0.62, 5.6) + Vector3.UP * 1.3
	var over := area.way.cross(Vector3.UP)
	for side: float in [-1.0, 1.0]:
		DragonSlash.sweep(level, at - area.way * 1.9, area.way, 3.9, 120.0 * side, CLAW_LOOK, 2.4, 90.0, 0.08, 0.6).linger(0.26)
		AbyssSparks.throw(level, AbyssSparks.Kind.CHIP, at, over * side + Vector3.UP * 0.4, _more(6), CLAW_LOOK, 9.0, 28.0)
	AbyssSparks.throw(level, AbyssSparks.Kind.EMBER, at, area.way + Vector3.UP * 0.5, 8, look_of_fx(), 8.0, 50.0)
	DragonHaze.ring(level, at, 7.0, 0.32, 0.03)
	DragonGust.blow(level, area.origin + area.way * 3.4, area.way, maxf(area.reach - 3.0, 1.5), 42.0, CLAW_LOOK, 0.9, 0.34)


## A wide front ahead and a lesser one to each side; dust driven along the ground.
func _blow_gusts(area: DemonArea) -> void:
	var level := get_parent()
	var from := area.origin + Vector3.UP * 0.1
	DragonGust.blow(level, from, area.way, area.reach, 58.0, CLAW_LOOK, 2.6, 0.75)
	for side: float in [-1.0, 1.0]:
		var way := area.way.rotated(Vector3.UP, deg_to_rad(area.arc_deg) * 0.34 * side)
		DragonGust.blow(level, from, way, area.reach * 0.88, 42.0, CLAW_LOOK, 1.6, 0.68)
		DragonSmoke.puff(level, area.origin + way * 3.0 + Vector3.UP * 0.4, way + Vector3.UP * 0.12, _more(6), look_of_fx(), 13.0, 0.9, 0.9)
	DragonRing.roll(level, from, area.reach * 0.5, CLAW_LOOK, 0.16, 0.35)


## Crooked fronts of the dark one behind the other, shards off the first, then dust that winds back in to it.
func _roar_out(area: DemonArea) -> void:
	var level := get_parent()
	for i in 3:
		DragonRing.roll(level, area.origin + Vector3.UP * 0.05, area.reach * (1.0 - 0.14 * i), DARK_LOOK, 2.5 - 0.7 * i, 0.62 + 0.1 * i, 0.13 * i)
	var points := PackedVector3Array()
	var ways := PackedVector3Array()
	for i in 14:
		var out := Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 14.0)
		points.append(area.origin + out * 2.6 + Vector3.UP * 0.6)
		ways.append((out + Vector3.UP * 0.3).normalized())
	AbyssSparks.throw_from(level, AbyssSparks.Kind.CHIP, points, ways, _more(18), DARK_LOOK, 17.0, 14.0)
	AbyssSparks.throw_from(level, AbyssSparks.Kind.SMOKE, points, ways, 8, DARK_LOOK, 9.0, 20.0)
	AbyssFlash.light(level, mouth().global_position, DARK_LOOK, 13.0, 4.5, 0.5)
	DragonHaze.ring(level, area.origin + Vector3.UP * 2.0, area.reach * 2.1, 0.6, 0.028)
	_shown.append(DragonStreams.let_out(mouth(), ROAR_TIME, DARK_LOOK, 4.5, 24, Vector3(0.0, 0.2, 1.0), 50.0))
	if _body != null:
		_shown.append(DragonStreams.draw_in(_body.mark("Body"), 1.2, DARK_LOOK, area.reach * 0.7, 26))


## Fire straight down out of its mouth that runs out to the edge of the circle on all sides.
func _pour_round(area: DemonArea, seconds: float) -> void:
	var level := get_parent()
	_sfx.pour(seconds)
	_breath = DragonBreath.bloom(level, mouth(), area.origin, area.reach, look_of_fx(), seconds)
	if _body != null:
		_body.light_up("Maw", 1.4)
	DragonRing.roll(level, area.origin + Vector3.UP * 0.05, area.reach, look_of_fx(), 1.0, 0.5)
	AbyssFlash.light(level, area.origin + Vector3.UP * 2.0, look_of_fx(), area.reach + 5.0, 5.0, 0.4)
	for i in 8:
		var out := Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 8.0)
		DragonFlame.burst(level, area.origin + out * area.reach * 0.9, 2.0, 0.6, look_of_fx() if i % 4 == 0 else CLAW_LOOK, 0.6)
		DragonSmoke.puff(level, area.origin + out * area.reach * 0.95 + Vector3.UP * 0.4, out + Vector3.UP * 0.8, 2, look_of_fx(), 3.5, 0.5)


## The first gout of its breath hits the ground.
func _light_ground(area: DemonArea) -> void:
	var level := get_parent()
	DragonFlame.burst(level, area.origin, 2.6, area.reach * 0.55, look_of_fx(), 0.5)
	DragonRing.roll(level, area.origin + Vector3.UP * 0.05, area.reach * 1.1, CLAW_LOOK, 0.6, 0.35)
	DragonSmoke.puff(level, area.origin + Vector3.UP * 0.4, Vector3.UP, _more(7), look_of_fx(), 5.0, 1.2)
	AbyssFlash.light(level, area.origin + Vector3.UP, look_of_fx(), 8.0, 4.0, 0.3)


## Smoke after it and flakes off its wings while it is on its way down.
func _trail_smoke() -> void:
	if _body == null:
		return
	_shown.append(DragonSmoke.trail(_body.mark("Body"), _more(14), look_of_fx(), 0.7, 1.3))
	for wing: String in ["WingL", "WingR"]:
		AbyssSparks.throw(get_parent(), AbyssSparks.Kind.CHIP, _body.mark(wing).global_position, Vector3.DOWN, 4, CLAW_LOOK, 3.0, 60.0, 0.8)


## The heaviest thing it does: the ground bursts, a pillar of fire and smoke stands over it, force runs out on all sides.
func _crash(area: DemonArea) -> void:
	var level := get_parent()
	DragonRift.burst(level, area.origin, area.reach, 10, CLAW_LOOK, 1.5).with_stones(16, _more(16)) \
			.smoulder(1.5).with_embers(14, 4)
	DragonRing.roll(level, area.origin + Vector3.UP * 0.05, area.reach * 1.05, CLAW_LOOK, 2.2, 0.5)
	DragonRing.roll(level, area.origin + Vector3.UP * 0.05, area.reach * 0.75, look_of_fx(), 0.8, 0.6)
	DragonFlame.burst(level, area.origin, 7.5, 1.6, CLAW_LOOK, 0.8)
	# Its body hides the middle: fire and smoke stand up all round the edge too.
	for i in 9:
		var out := Vector3.FORWARD.rotated(Vector3.UP, TAU * (i + 0.5) / 9.0)
		DragonFlame.burst(level, area.origin + out * area.reach * 0.82, 3.8 if i % 2 == 0 else 2.7, 0.8, CLAW_LOOK if i % 3 != 0 else look_of_fx(), 0.6 + 0.05 * (i % 3))
		if i % 2 == 0:
			DragonSmoke.puff(level, area.origin + out * area.reach * 0.7 + Vector3.UP * 0.4, out + Vector3.UP * 0.5, 2, look_of_fx(), 5.0, 0.6, 1.1)
	DragonSmoke.puff(level, area.origin + Vector3.UP * 0.6, Vector3.UP, _more(15), look_of_fx(), 10.0, 1.0, 1.9)
	AbyssSparks.throw(level, AbyssSparks.Kind.MOTE, area.origin + Vector3.UP * 0.5, Vector3.UP, _more(14), CLAW_LOOK, 9.0, 26.0, 1.6)
	AbyssFlash.light(level, area.origin + Vector3.UP * 1.5, CLAW_LOOK, 14.0, 7.0, 0.45)
	DragonHaze.ring(level, area.origin + Vector3.UP * 1.0, area.reach * 2.2, 0.4, 0.03)


## Who it bit reels: a ring of threads winds round their head for as long as they are stunned.
func _afflict(hero: Node3D, m: DemonBossMove) -> void:
	super(hero, m)
	if m.stun > 0.0:
		var daze := DragonStreams.draw_in(hero, m.stun, CLAW_LOOK, 1.5, 12)
		daze.position = Vector3.UP * 1.5
#endregion


#region Flying
## Where it can come down on its way to a target: before a rock, a pillar or the barrier, never past them.
func landing_spot(target: Node3D, furthest: float) -> Vector3:
	var to := aim_point(target) - feet()
	var length := minf(to.length(), furthest)
	if length < 0.1:
		return floor_spot(feet())
	var way := to.normalized()
	return floor_spot(feet() + way * minf(length, clear_way(way, length)))


## Flies by itself from now on, over the commander too.
func _fly_by(each_tick: Callable) -> void:
	_stop_flying()
	_flight = each_tick
	_passing = false
	_blocked = false
	_flown_over = hero() as PhysicsBody3D
	if _flown_over != null:
		add_collision_exception_with(_flown_over)


func _stop_flying() -> void:
	_flight = Callable()
	if is_instance_valid(_flown_over):
		remove_collision_exception_with(_flown_over)
	_flown_over = null


## One tick of flight. The step ends on the nearest ground the commander can walk on, so it slides along the walls
## and round the barrier.
func _fly(way: Vector3, metres: float) -> void:
	var at := floor_spot(feet() + way * metres)
	global_position = Vector3(at.x, global_position.y, at.z)
	face(global_position + way)


func _circle(middle: Vector3, delta: float) -> void:
	var out := feet() - middle
	out = out.normalized() if out.length_squared() > 0.01 else -_facing()
	var on_ring := middle + out.rotated(Vector3.UP, 0.6) * dragon().rain_circle
	_fly((on_ring - feet()).normalized(), dragon().rain_speed * get_slow_factor() * delta)


## Passes right over the commander and comes round again.
func _chase(point: Vector3, delta: float) -> void:
	var to := (point - global_position) * Vector3(1.0, 0.0, 1.0)
	_passing = to.length() < (PASS_FAR if _passing else PASS_NEAR) and not _blocked
	if not _passing:
		rotation.y = rotate_toward(rotation.y, atan2(to.x, to.z), deg_to_rad(dragon().chase_turn_deg) * delta)
	var before := feet()
	var step := dragon().chase_speed * get_slow_factor() * delta
	_fly(_facing(), step)
	# Up against a wall it comes round at once instead of pushing on.
	_blocked = feet().distance_to(before) < step * 0.4


## Turns the dragon to face a way between two times of the move.
func turn(start: float, seconds: float, way: Vector3) -> void:
	beat(start, func() -> void:
		_turn_from = rotation.y
		_turn_to = _turn_from + angle_difference(_turn_from, atan2(way.x, way.z))
		_turn_start = start
		_turn_end = start + maxf(seconds, 0.01))


## Turns it by so many degrees at an even pace, more than half round too.
func spin(start: float, seconds: float, degrees: float) -> void:
	beat(start, func() -> void:
		_turn_from = rotation.y
		_turn_to = _turn_from + deg_to_rad(degrees)
		_turn_start = start
		_turn_end = start + maxf(seconds, 0.01))


func _tick_move(delta: float) -> void:
	super(delta)
	if move == null:
		return
	if _flight.is_valid():
		_flight.call(delta)
	if _beam.is_valid():
		_beam.call(delta)
	if _turn_end >= 0.0:
		var share := clampf((move_time - _turn_start) / (_turn_end - _turn_start), 0.0, 1.0)
		rotation.y = lerpf(_turn_from, _turn_to, share)
		if share >= 1.0:
			_turn_end = -1.0
#endregion


#region Fire
func spread() -> float:
	return dragon().last_stage_spread if stage >= 3 else 1.0


## Times the plain length burning ground lies for.
func linger() -> float:
	var longer := 1.0 + dragon().notch_linger * mini(notches, dragon().most_notches)
	return longer * (dragon().last_stage_linger if stage >= 3 else 1.0)


## Burning ground of its own: longer with the fight.
func lay_pool(area: DemonArea, m: DemonBossMove, seconds: float = -1.0) -> DemonPool:
	var pool := super(area, m, (seconds if seconds >= 0.0 else m.pool_seconds) * linger())
	_fires.append(pool)
	DragonBlaze.light(get_parent(), area, look_of_fx(), pool._left, pool, 1.15 if stage >= 3 else 1.0)
	return pool


## Metres a fire runs that way before a rock, a pillar or the barrier.
func _fire_reach(way: Vector3, length: float) -> float:
	return minf(length, maxf(LEAST_FIRE, clear_way(way, length)))


func _way_to(target: Node3D) -> Vector3:
	var way := (target.global_position - global_position) * Vector3(1.0, 0.0, 1.0)
	return way.normalized() if way.length_squared() > 0.01 else _facing()
#endregion


#region Endings
func _forget_move() -> void:
	super()
	_stop_flying()
	_end_beam()
	_portals.clear()
	_turn_end = -1.0
	lift = dragon().hover_lift if airborne else 0.0
	_douse()
	_sfx.end_loop()
	if _body != null:
		_body.let_go()


## The fire of a move that was cut short goes with it; what earlier moves left burns on.
func _on_cut(_cut: DemonBossMove) -> void:
	for meteor in _still_there(_falling):
		EventBus.telegraph_cancelled.emit(&"demon_meteor", (meteor as Node3D).global_position)
		meteor.queue_free()
	_falling.clear()
	_drop_pictures()
	if _breath != null and _breath.visible:
		_breath.stop()
	_sfx.hush()
	_put_out_trails()
	_put_out(_older_fires)


func _after_move(_done: DemonBossMove) -> void:
	_falling.clear()
	_drop_pictures()


func _drop_pictures() -> void:
	for picture in _still_there(_shown):
		picture.queue_free()
	_shown.clear()


func _on_died() -> void:
	super()
	if is_dead:
		_put_out(0)
		_put_out_trails()
		if _aura != null:
			_aura.queue_free()


## Its end: it rears as the fire breaks out of it, comes down with all its weight, burns away from the ends of its body
## to the heart, and the heart draws in what is left and bursts.
func _play_death_anim() -> void:
	if _body == null or not is_inside_tree():
		super()
		return
	lift = 0.0
	_body.fall(DEATH_FALL)
	_sfx.play(&"death_cry")
	for part: String in ["Veins", "Ridge", "Claws", "Maw"]:
		_body.light_up(part, 1.5)
	_body.paint_light("Maw", dragon().fx_look)
	_shown.append(DragonStreams.let_out(mouth(), DEATH_FALL * 0.75, CLAW_LOOK, 5.5, 26, Vector3(0.0, 0.1, 1.0), 26.0).as_jet(0.3))
	var end := create_tween()
	for wound: String in ["Back", "WingL", "Tail", "WingR", "Throat"]:
		end.tween_callback(_break_open.bind(wound))
		end.tween_interval(DEATH_FALL * 0.96 / 5.0)
	end.tween_callback(_hit_the_ground)
	end.tween_interval(0.75)
	end.tween_callback(_sfx.play.bind(&"death_burn"))
	end.tween_method(_burn_away, 0.0, 1.0, DEATH_BURN)
	end.parallel().tween_callback(_draw_in_heart).set_delay(DEATH_BURN - 0.7)
	end.tween_callback(_burst_heart)
	end.tween_interval(0.25)
	end.tween_callback(queue_free)


## Fire breaks out of a place on its body.
func _break_open(at: String) -> void:
	var spot := _body.mark(at).global_position
	AbyssFlash.light(get_parent(), spot, CLAW_LOOK, 8.0, 4.0, 0.25)
	DragonFlame.burst(get_parent(), spot - Vector3.UP * 0.4, 2.4, 0.5, dragon().fx_look, 0.45)
	AbyssSparks.throw(get_parent(), AbyssSparks.Kind.CHIP, spot, Vector3.UP, 7, CLAW_LOOK, 9.0, 60.0, 0.4)
	AbyssSparks.throw(get_parent(), AbyssSparks.Kind.EMBER, spot, Vector3.UP, 7, dragon().fx_look, 9.0, 70.0, 0.3)


func _hit_the_ground() -> void:
	var level := get_parent()
	_sfx.play(&"death_fall")
	_feel(&"death_fall", feet(), Vector3.ZERO, false)
	DragonRift.burst(level, feet() + _facing() * 1.0, 6.0, 9, CLAW_LOOK, 1.2).with_stones(10, 14).smoulder(DEATH_BURN + 0.6)
	DragonRing.roll(level, feet() + Vector3.UP * 0.05, 8.0, CLAW_LOOK, 1.0, 0.5)
	for i in 6:
		var out := Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 6.0)
		DragonSmoke.puff(level, feet() + out * 2.8 + Vector3.UP * 0.3, out + Vector3.UP * 0.35, 3, CLAW_LOOK, 6.0, 0.8, 1.2)


## Embers and black flakes fly off where the fire has come to, toward the heart and up.
func _burn_away(share: float) -> void:
	var heart := _body.mark("Back").global_position
	for spot in _body.burn(share):
		var way := (heart - spot).normalized() * 0.6 + Vector3.UP
		AbyssSparks.throw(get_parent(), AbyssSparks.Kind.MOTE, spot, way, 4, CLAW_LOOK, 5.0, 30.0, 0.5)
		AbyssSparks.throw(get_parent(), AbyssSparks.Kind.CHIP, spot, way, 2, DARK_LOOK, 5.0, 40.0, 0.4)
	for part: String in ["Veins", "Ridge", "Claws", "Maw"]:
		_body.light_up(part, 0.0)


func _draw_in_heart() -> void:
	_sfx.play(&"death_burst")
	DragonHalo.gather(_body.mark("Heart"), 0.7, 8.0, CLAW_LOOK, 1.6)
	DragonStreams.draw_in(_body.mark("Heart"), 0.7, CLAW_LOOK, 7.0, 40)


func _burst_heart() -> void:
	var level := get_parent()
	var at := _body.mark("Heart").global_position
	var ground := at * Vector3(1.0, 0.0, 1.0)
	_feel(&"death_burst", ground, Vector3.ZERO, false)
	AbyssFlash.light(level, at, CLAW_LOOK, 16.0, 8.0, 0.6)
	DragonHaze.ring(level, at, 16.0, 0.5, 0.03)
	for i in 2:
		DragonRing.roll(level, ground + Vector3.UP * 0.05, 9.0 - 2.5 * i, CLAW_LOOK, 2.2 - 0.8 * i, 0.7, 0.1 * i)
	DragonFlame.burst(level, ground, 9.0, 1.3, CLAW_LOOK, 0.9)
	AbyssSparks.throw(level, AbyssSparks.Kind.CHIP, at, Vector3.UP, 20, DARK_LOOK, 15.0, 80.0, 0.6)
	AbyssSparks.throw(level, AbyssSparks.Kind.MOTE, at, Vector3.UP, 24, CLAW_LOOK, 9.0, 50.0, 1.2)
	DragonSmoke.puff(level, ground + Vector3.UP, Vector3.UP, 14, DARK_LOOK, 8.0, 1.2, 1.7)


func _put_out_trails() -> void:
	for trail in _still_there(_trails):
		(trail as DragonTrail).put_out()
	_trails.clear()


## Puts out its fires from that one on.
func _put_out(first: int) -> void:
	for i in range(first, _fires.size()):
		if is_instance_valid(_fires[i]):
			_fires[i].queue_free()
	_fires.resize(mini(first, _fires.size()))


static func _still_there(nodes: Array[Node]) -> Array[Node]:
	return nodes.filter(func(node: Variant) -> bool: return is_instance_valid(node) and not (node as Node).is_queued_for_deletion())
#endregion
