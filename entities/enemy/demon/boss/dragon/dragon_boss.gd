class_name DragonBoss
extends DemonBoss
## Base of the dragons that breathe, whatever they breathe. It has two ways to:
## - follow_breath(): a strip that starts at its mouth and goes on for the move's duration. The head follows the commander, up
##   to so many degrees off the way the body faces, and gathers speed and slows down as it turns, so whoever changes
##   direction in time gets away from it.
## - sky_breath(): it rises where it stands and breathes on the ground under it, then lands with a second, smaller blow.
## Both hurt on every beat of the move's gap. Here is what they do; what they look like is in the show_... calls, which a
## dragon overrides. Its numbers are in DragonData and in the move.

## Poses its model needs for the breath from above: getting off the ground, breathing down, coming down.
const RISE_POSE := &"rise"
const RAIN_POSE := &"rain"
const LAND_POSE := &"land"
## Share of the marked time of a landing it is still in the air for.
const FALLS_AT := 0.55
## Share of the time it rises in it is still pressed to the ground for.
const LEAVES_AT := 0.45
## A breath that starts against a rock is still this long.
const LEAST_BREATH := 1.5
## Share of how fast the head can slow down it counts on when it turns toward something.
const STOPS_EARLY := 0.7

## Degrees its head is turned off the way its body faces, to its left with a positive one, and degrees a second it turns.
var aim_deg := 0.0
var aim_pace := 0.0

## Whom the head follows, null while it follows nobody.
var _aims_at: Node3D
var _aiming := false
var _stream: DemonArea
## Blows of the running breath have locked, slowed... the commander already.
var _has_afflicted := false
var _feel := BossFeelPlayer.new()


func _ready() -> void:
	super()
	_feel.feel = dragon().feel
	add_child(_feel)


func dragon() -> DragonData:
	var numbers := data as DragonData
	return numbers if numbers != null else DragonData.new()


#region The breath that follows
## Lays out the beats of the breath along a strip.
func follow_breath(m: DemonBossMove, target: Node3D) -> void:
	var marked: Array[DemonArea] = []
	beat(0.0, func() -> void:
		_has_afflicted = false
		_aims_at = target
		aim_deg = 0.0
		aim_pace = 0.0
		var line := stream_line(m)
		marked.append(line)
		mark(line, m.windup)
		take_pose(m.pose, m.windup)
		show_windup(m, line))
	beat(m.windup, func() -> void:
		_marks.erase(marked[0])
		_aiming = true
		_stream = stream_line(m)
		show_blow()
		_sound_blow()
		show_stream(m, _stream)
		_feel.play(&"breath_start")
		_feel.rumble(&"breath"))
	for i in _beats_of(m):
		beat(m.windup + m.gap * i, func() -> void:
			breathe_on(_stream, m)
			show_stream_beat(m, _stream))
	beat(m.windup + m.duration, func() -> void: _end_stream())
	hold(m.windup + m.duration + m.recover)


## The ground the breath covers as the head is turned now: from under its mouth to its end, or to the rock in its way.
func stream_line(m: DemonBossMove) -> DemonArea:
	var way := _facing().rotated(Vector3.UP, deg_to_rad(aim_deg))
	var from := neck_foot() + way * dragon().neck_reach
	var long := m.size
	# At the barrier the breath reaches it.
	if _is_hero(_aims_at):
		long = maxf(open_run(from, way, m.size), LEAST_BREATH)
	return DemonArea.line(from, way, long, m.width)


## The ground under the root of its neck, which its head turns round.
func neck_foot() -> Vector3:
	return feet() + _facing() * dragon().neck_base


## Degrees from the way it faces to its target, no more than its neck gives.
func wanted_aim() -> float:
	if not is_instance_valid(_aims_at):
		return aim_deg
	var to := aim_point(_aims_at) - neck_foot()
	if Vector2(to.x, to.z).length() < 0.5:
		return aim_deg
	return clampf(rad_to_deg(angle_difference(rotation.y, atan2(to.x, to.z))), -dragon().aim_most, dragon().aim_most)


## Turns the head on: faster and faster toward where it wants to be, slower again in time to stop there.
func _turn_head(delta: float) -> void:
	var off := wanted_aim() - aim_deg
	# A little slower than it could stop from, so it never swings past.
	var fastest := minf(dragon().aim_speed, sqrt(2.0 * dragon().aim_gain * STOPS_EARLY * absf(off)))
	aim_pace = move_toward(aim_pace, signf(off) * fastest, dragon().aim_gain * delta)
	aim_deg += aim_pace * delta
	if absf(aim_deg) >= dragon().aim_most:
		aim_deg = clampf(aim_deg, -dragon().aim_most, dragon().aim_most)
		aim_pace = 0.0


func _tick_move(delta: float) -> void:
	if _aiming and move != null:
		_turn_head(delta)
		var line := stream_line(move)
		_stream.origin = line.origin
		_stream.way = line.way
		_stream.reach = line.reach
		move_stream(_stream)
	super(delta)


func _end_stream() -> void:
	if not _aiming:
		return
	_aiming = false
	_aims_at = null
	_feel.calm()
	end_stream()
#endregion


#region The breath from above
## Lays out the beats of the breath on the ground under it and of its landing.
func sky_breath(m: DemonBossMove) -> void:
	var numbers := dragon()
	var fall_at := m.windup + m.duration
	var marked: Array[DemonArea] = []
	beat(0.0, func() -> void:
		_has_afflicted = false
		marked.append(DemonArea.circle(feet(), m.size))
		marked.append(DemonArea.circle(feet(), numbers.landing_size))
		mark(marked[0], m.windup)
		take_pose(RISE_POSE, numbers.rise_time)
		show_rise(m))
	beat(numbers.rise_time * LEAVES_AT, func() -> void:
		lift = numbers.sky_lift
		_feel.play(&"take_off"))
	beat(minf(numbers.rise_time, m.windup), func() -> void:
		take_pose(RAIN_POSE, maxf(m.windup - numbers.rise_time, 0.05))
		show_windup(m, marked[0]))
	beat(m.windup, func() -> void:
		_marks.erase(marked[0])
		show_blow()
		_sound_blow()
		show_rain(m, marked[0])
		_feel.play(&"breath_start")
		_feel.rumble(&"breath"))
	for i in _beats_of(m):
		beat(m.windup + m.gap * i, func() -> void:
			breathe_on(marked[0], m)
			show_rain_beat(m, marked[0]))
	beat(fall_at, func() -> void:
		end_rain()
		_feel.calm()
		mark(marked[1], numbers.landing_windup)
		take_pose(LAND_POSE, numbers.landing_windup))
	beat(fall_at + numbers.landing_windup * FALLS_AT, func() -> void: lift = ground_lift())
	beat(fall_at + numbers.landing_windup, func() -> void:
		_marks.erase(marked[1])
		show_blow()
		var before := _hero_hp(hero())
		strike_of(numbers.landing_power).land_in(get_tree(), marked[1])
		var has_hit := _hero_hp(hero()) < before
		burst(marked[1])
		show_landing(marked[1])
		_feel.play(&"landing", has_hit))
	hold(fall_at + numbers.landing_windup + m.recover)


## Metres it is up between its moves. Override for one that also fights from the air.
func ground_lift() -> float:
	return 0.0
#endregion


## Times a breath hurts: at once, then on every gap while it lasts.
func _beats_of(m: DemonBossMove) -> int:
	return maxi(1, ceili(m.duration / maxf(m.gap, 0.05) - 0.001))


## One beat of a breath. What the move does besides hurting comes once for the whole of it.
func breathe_on(area: DemonArea, m: DemonBossMove) -> void:
	var who := hero()
	var before := _hero_hp(who)
	var blow := strike_of(m.power)
	blow.is_dot = true
	blow.land_in(get_tree(), area)
	if who == null or _hero_hp(who) >= before or _has_afflicted:
		return
	# Only the first of its beats that hits is felt, or the game would stutter through the whole of it.
	_has_afflicted = true
	_afflict(who, m)
	_feel.play(&"breath_hit", true)


## Metres open ground runs from a point before a rock, a pillar or the barrier.
func open_run(from: Vector3, way: Vector3, length: float) -> float:
	var eye := from * Vector3(1.0, 0.0, 1.0) + Vector3.UP
	var ray := PhysicsRayQueryParameters3D.create(eye, eye + way * length, Tower.SHOT_BLOCKER_LAYER)
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	var free := length if hit.is_empty() else eye.distance_to(hit.position)
	var fortress := get_tree().get_first_node_in_group(&"fortress") as Node3D
	if fortress == null:
		return free
	var ring := _ring_radius(fortress) + 1.4
	var step := 0.0
	while step < free and _flat_length(from + way * step - fortress.global_position) >= ring:
		step += 0.5
	return minf(free, step)


func _forget_move() -> void:
	super()
	_end_stream()
	end_rain()
	_feel.calm()
	lift = ground_lift()


#region What a dragon shows of them. Override.
## The breath begins to pour along a strip.
func show_stream(_m: DemonBossMove, _line: DemonArea) -> void:
	pass


## The strip has turned with the head. Every frame while it pours.
func move_stream(_line: DemonArea) -> void:
	pass


## A beat of it hurts.
func show_stream_beat(_m: DemonBossMove, _line: DemonArea) -> void:
	pass


## It is over, or was cut short.
func end_stream() -> void:
	pass


## It gets off the ground.
func show_rise(_m: DemonBossMove) -> void:
	pass


## It breathes on the ground under it.
func show_rain(_m: DemonBossMove, _area: DemonArea) -> void:
	pass


func show_rain_beat(_m: DemonBossMove, _area: DemonArea) -> void:
	pass


## It is over, or the move was; called more than once.
func end_rain() -> void:
	pass


func show_landing(_area: DemonArea) -> void:
	pass
#endregion
