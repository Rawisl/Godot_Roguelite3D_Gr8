extends SkillEnemy
## The Rider. It aims, charges straight through the commander, turns round and comes back with a fan
## slash; halfway through an elite's charge a phantom appears where it began and rides after it.

enum Phase { AIM, CHARGE, TURN, SLASH }

const Phantom := preload("res://entities/enemy/skills/rider_phantom.gd")
const Fx := preload("res://art/vfx/enemy_move_fx.gd")
const SLASH_LOOK := preload("res://art/materials/enemy_slash_rider.tres")
const WIND_LOOK := preload("res://art/materials/enemy_wind_rider.tres")
const DUST_LOOK := preload("res://art/materials/enemy_dust_earth.tres")
const BREATH_LOOK := preload("res://art/materials/enemy_breath.tres")
## The sword drawn back while it aims and levelled through the charge: seconds of the stab clip.
const LANCE_CLIP := &"melee/Melee_1H_Attack_Stab"
const LANCE_BACK := 0.32
const LANCE_OUT := 0.7
const LANCE_SPEED := 3.0
## Degrees the horse rears up as it aims.
const REAR_DEGREES := 16.0
## Seconds between two strokes of the hoof while it aims.
const PAW_EVERY := 0.22
## Metres: height of the saddle, of the horse's chest and mouth, and how far ahead those two are.
const SADDLE_HEIGHT := 1.35
const CHEST_HEIGHT := 0.8
const MOUTH_HEIGHT := 1.35
const CHEST_AHEAD := 1.5
## Metres of wind behind the nose of a charge, and how wide it is.
const WIND_LENGTH := 5.0
const WIND_WIDTH := 1.7
const HOOF_SPREAD := 0.28
## Degrees it leans into the turn after a charge.
const TURN_LEAN := 9.0

const CHARGE_WARNING := &"enemy_charge"
const SLASH_WARNING := &"enemy_slash"
## How finely the charge line is checked against the floor, and how far off it counts as leaving.
const FLOOR_STEP := 0.5
const FLOOR_TOLERANCE := 0.3

## Degrees the model pitches forward while charging, and degrees a second it comes round after it.
@export var lean_degrees := 12.0
@export var turn_rate_degrees := 220.0

var _phase := Phase.AIM
var _phase_time := 0.0
var _from := Vector3.ZERO
var _end := Vector3.ZERO
var _way := Vector3.FORWARD
var _travelled := 0.0
var _hit := false
var _struck := false
var _next_paw := 0.0
var _wind: MeshInstance3D
var _phantom_called := false
var _streams: Array[CPUParticles3D] = []


func _exit_tree() -> void:
	cancel_skill()


func cull(reason: StringName) -> bool:
	if not is_dead and can_be_culled():
		cancel_skill()
	return super(reason)


func is_steady() -> bool:
	return skill == &"charge" and _phase == Phase.CHARGE


func apply_stun(duration: float) -> bool:
	return false if is_steady() else super(duration)


func apply_skill_slide(offset: Vector3, duration: float, pull := false) -> bool:
	return false if is_steady() else super(offset, duration, pull)


func _try_skill() -> void:
	if not has_skill():
		return
	var numbers := data.skill as RiderSkillData
	var hero := hero_within(numbers.cast_range)
	if hero == null or flat_distance(hero.global_position) < numbers.min_range:
		return
	start_skill(&"charge")
	_enter(Phase.AIM)
	_from = global_position
	_way = _way_to(hero.global_position)
	_end = _line_end(_from, _way, numbers.charge_length)
	face(hero.global_position)
	_next_paw = 0.0
	_sound_attack(&"rider_rear")
	act(LANCE_CLIP, LANCE_BACK, numbers.aim_time * 0.6)
	warn_line(CHARGE_WARNING, _way, flat_distance(_end), sized(numbers.charge_width), numbers.aim_time)


func _tick_skill(delta: float) -> void:
	_phase_time += delta
	match _phase:
		Phase.AIM:
			_tick_aim()
		Phase.CHARGE:
			_tick_charge()
		Phase.TURN:
			_tick_turn(delta)
		Phase.SLASH:
			_tick_slash()


func _enter(phase: Phase) -> void:
	_phase = phase
	_phase_time = 0.0


func _tick_aim() -> void:
	if _phase_time >= _next_paw:
		_next_paw += PAW_EVERY
		_paw_ground()
	var aim_time := (data.skill as RiderSkillData).aim_time
	# Up on its hind legs, and down again into the charge.
	_lean(-REAR_DEGREES * sin(PI * clampf(_phase_time / maxf(aim_time, 0.01), 0.0, 1.0)))
	if _phase_time < aim_time:
		return
	_enter(Phase.CHARGE)
	_travelled = 0.0
	_hit = false
	_phantom_called = false
	rotation.y = atan2(_way.x, _way.z)
	_lean(lean_degrees)
	follow_through(LANCE_SPEED, LANCE_OUT)
	_sound_attack(&"rider_charge")
	_start_charge_look()
	_pass_through_commander()


func _tick_charge() -> void:
	var numbers := data.skill as RiderSkillData
	var length := Vector2(_end.x - _from.x, _end.z - _from.z).length()
	var next := minf(_phase_time * numbers.charge_speed, length)
	_trample(next - _travelled)
	_travelled = next
	Fx.blow(_wind, next)
	if not _phantom_called and next >= length * numbers.phantom_at:
		_phantom_called = true
		if has_elite_skill():
			_call_phantom()
	# Placed rather than walked, so it passes through the commander.
	global_position.x = _from.x + _way.x * next
	global_position.z = _from.z + _way.z * next
	if next >= length:
		_lean(0.0)
		_stop_charge_look()
		_pass_through_done()
		follow_through()
		_enter(Phase.TURN)
		_streams.append(Fx.stream(self, Vector3(0.0, 0.15, -0.5), Vector3.UP, 0.22, DUST_LOOK))


## Hits the commander once if this step of the charge passes over it.
func _trample(step: float) -> void:
	if _hit:
		return
	var hero := _get_valid_commander()
	if hero == null:
		return
	var numbers := data.skill as RiderSkillData
	var offset := hero.global_position - (_from + _way * _travelled)
	var width := sized(numbers.charge_width)
	if not in_strip(offset, _way, step + width * 0.5, width):
		return
	_hit = true
	if hurt_commander(hero, roundi(hit_damage() * numbers.charge_damage), data.damage_type, self,
			numbers.charge_knockback, _way):
		Fx.star(get_parent(), hero.global_position + Vector3.UP * CHEST_HEIGHT, 2.0)
		_sound_attack(&"rider_hit")
		EventBus.screen_shake_requested.emit(0.15, &"enemy_charge")


## Comes round in a curve and rides back at the commander until it is in reach and in front.
func _tick_turn(delta: float) -> void:
	var numbers := data.skill as RiderSkillData
	var hero := _get_valid_commander()
	if hero == null or _phase_time >= numbers.turn_time_max:
		end_skill(numbers.cooldown)
		return
	var heading := _facing()
	if is_clip_done() and in_cone(hero.global_position - global_position, heading, sized(numbers.slash_reach), numbers.slash_arc_deg):
		_start_slash(hero)
		return
	var wanted := _way_to(_next_step_to(hero.global_position))
	var limit := deg_to_rad(turn_rate_degrees) * delta
	var bend := clampf(heading.signed_angle_to(wanted, Vector3.UP), -limit, limit)
	heading = heading.rotated(Vector3.UP, bend)
	_lean_into_turn(bend / maxf(limit, 0.0001), delta)
	# Where the curve would run off the floor it comes round at once.
	if not _on_floor_at(global_position + heading):
		heading = wanted
	rotation.y = atan2(heading.x, heading.z)
	velocity.x = heading.x * _move_speed()
	velocity.z = heading.z * _move_speed()
	if is_clip_done():
		keep_clip(data.anim_walk)


func _start_slash(hero: Node3D) -> void:
	var numbers := data.skill as RiderSkillData
	_enter(Phase.SLASH)
	_struck = false
	_lean(0.0)
	_stop_charge_look()
	face(hero.global_position)
	warn_cone(SLASH_WARNING, _facing(), sized(numbers.slash_reach), numbers.slash_arc_deg, numbers.slash_windup)
	act(data.anim_attack, data.anim_attack_hit_time, numbers.slash_windup)


## Sends a phantom from where the charge began to where the commander is now.
func _call_phantom() -> void:
	var hero := _get_valid_commander()
	if hero == null:
		return
	var at := hero.global_position
	var numbers := data.skill as RiderSkillData
	var phantom := Phantom.new()
	phantom.setup(self, _from, _line_end(_from, _way_from(_from, at), numbers.charge_length), numbers.phantom_windup,
			numbers.charge_speed, sized(numbers.charge_width))
	phantom.damage = roundi(hit_damage() * numbers.phantom_damage)
	phantom.damage_type = data.damage_type
	phantom.knockback = numbers.charge_knockback
	get_parent().add_child(phantom)


func _tick_slash() -> void:
	var numbers := data.skill as RiderSkillData
	if not _struck and _phase_time >= numbers.slash_windup:
		_struck = true
		follow_through()
		Fx.slash(get_parent(), global_position + Vector3.UP * SADDLE_HEIGHT * scale.y, rotation.y, sized(numbers.slash_reach),
				numbers.slash_arc_deg, SLASH_LOOK, has_elite_skill(), 0.55, 0.12)
		_sound_attack(&"rider_slash")
		if strike_cone(_facing(), sized(numbers.slash_reach), numbers.slash_arc_deg, numbers.slash_damage, 0.0):
			Fx.star(get_parent(), _get_valid_commander().global_position + Vector3.UP, 1.0)
	if _phase_time >= numbers.slash_windup + numbers.recover and is_clip_done():
		end_skill(numbers.cooldown)


func end_skill(cooldown: float) -> void:
	_lean(0.0)
	_stop_charge_look()
	super(cooldown)


## Pitches the model forward, upright from side to side.
func _lean(degrees: float) -> void:
	var model := get_node_or_null(^"Model") as Node3D
	if model != null:
		model.rotation.x = deg_to_rad(degrees)
		model.rotation.z = 0.0


## Tips the model into the bend and throws the dust out the other way. bend is -1 to 1, to the left above 0.
func _lean_into_turn(bend: float, delta: float) -> void:
	var model := get_node_or_null(^"Model") as Node3D
	if model != null:
		model.rotation.z = lerpf(model.rotation.z, -deg_to_rad(TURN_LEAN) * bend, minf(1.0, delta * 8.0))
	for puffs in _streams:
		if is_instance_valid(puffs):
			puffs.direction = Vector3(-bend, 0.4, -0.3)


## Dust from the front hoof and packed behind the hind ones, and a breath from the mouth.
func _paw_ground() -> void:
	var ahead := _way * scale.z
	var floor_at := global_position + Vector3.UP * 0.1
	Fx.dust(get_parent(), floor_at + ahead * 0.8, -_way, 4, 0.22, 2.0, DUST_LOOK)
	Fx.dust(get_parent(), floor_at - ahead * 0.8, -_way, 4, 0.3, 1.2, DUST_LOOK)
	Fx.dust(get_parent(), global_position + ahead * 1.3 + Vector3.UP * MOUTH_HEIGHT * scale.y, _way, 3, 0.16, 1.6, BREATH_LOOK)


func _start_charge_look() -> void:
	var numbers := data.skill as RiderSkillData
	var seconds := flat_distance(_end) / maxf(numbers.charge_speed, 0.1)
	_wind = Fx.wind(self, Vector3(0.0, CHEST_HEIGHT, CHEST_AHEAD), WIND_WIDTH, WIND_LENGTH, WIND_LOOK, has_elite_skill())
	for side: float in [-1.0, 1.0]:
		_streams.append(Fx.stream(self, Vector3(side * 0.4, 0.15, -0.3), Vector3(side * 0.4, 0.2, -1.0), 0.16, DUST_LOOK))
		var hoof := _way.cross(Vector3.UP) * side * HOOF_SPREAD * scale.x
		Fx.scar(get_parent(), _from + hoof, _end + hoof, 0.2, 0.25, 0.45, seconds)


func _stop_charge_look() -> void:
	Fx.release_wind(_wind, get_parent())
	_wind = null
	for puffs in _streams:
		Fx.stop_stream(puffs)
	_streams.clear()


func _way_to(point: Vector3) -> Vector3:
	return _way_from(global_position, point)


## Flat direction from one point to another; the way it faces when they are the same.
func _way_from(from: Vector3, to: Vector3) -> Vector3:
	var way := Vector3(to.x - from.x, 0.0, to.z - from.z)
	return way.normalized() if way.length_squared() > 0.001 else _facing()


## The next point of the path to goal, or goal itself where there is no navmesh.
func _next_step_to(goal: Vector3) -> Vector3:
	if not _has_navmesh():
		return goal
	if nav.target_position.distance_to(goal) > 0.5:
		nav.target_position = goal
	var next := nav.get_next_path_position()
	return next if Vector2(next.x - global_position.x, next.z - global_position.z).length_squared() > 0.04 else goal


func _on_floor_at(point: Vector3) -> bool:
	if not _has_navmesh():
		return true
	var floor_at := NavigationServer3D.map_get_closest_point(nav.get_navigation_map(), point)
	return Vector2(floor_at.x - point.x, floor_at.z - point.z).length() <= FLOOR_TOLERANCE


## How far along way a straight ride from start gets: reach, or less where the floor ends.
func _line_end(start: Vector3, way: Vector3, reach: float) -> Vector3:
	if not _has_navmesh():
		return start + way * reach
	var last := start
	var along := 0.0
	while along < reach:
		along = minf(reach, along + FLOOR_STEP)
		if not _on_floor_at(start + way * along):
			break
		last = start + way * along
	return last
