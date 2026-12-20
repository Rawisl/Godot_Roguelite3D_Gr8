class_name MoonStrideSkill
extends TimedSkill
## Moon Stride: a moon waxes behind the caster's back for as many metres as the caster walks, runs or dodges by
## its own movement: FULL_DISTANCE metres fill it. A knockback, the step of a sword swing, a pull or a teleport
## adds nothing (Commander.is_moving_by_itself; a step far longer than the caster's own speed allows, such as a
## teleport, is dropped as well), and neither does standing against a wall, since only the real displacement
## counts. Once the moon is full, the next plain sword swing sends it along the swing's direction at the moment
## the blade strikes (EventBus.commander_swing_started), also when that swing hits nobody. A swing that was
## already running when the moon filled does not send it. If the swing is cut by a dodge before it strikes, the
## moon is kept for the next one. When duration seconds are up a full moon is sent along the caster's aim, and a
## moon that is not full fades without damage.
## The moon flies range metres at FLY_SPEED, widening from START_WIDTH_SHARE of its width to the full width
## across its first GROW_DISTANCE metres, and hits every enemy whose hurt box it passes over once. A wall
## shortens its flight like Sword Wave's. Once it flies it no longer depends on the caster: the commander dying
## or entering the town frees it only before the launch. The cooldown starts when the effect ends, that is when
## the moon has finished its flight, or when it has faded. It never moves or holds an enemy. Its moments for the
## sound are "full", "launch" and "hit" (the first enemy the moon touches). A single tier skill.

## Metres of own walking that fill the moon.
const FULL_DISTANCE := 20.0
const FLY_SPEED := 18.0
## Metres from the launch point to the front of the moon when it leaves.
const START_OFFSET := 0.5
## The width the moon leaves with, as a share of its full width, and the metres its front takes to reach it.
const START_WIDTH_SHARE := 0.3
const GROW_DISTANCE := 1.5
## A step longer than this many times what the caster's own speed covers in the step is no walk (a teleport).
const STEP_SLACK := 1.5
## Own speeds used when the caster says none: the run speed and the dodge's distance and length in seconds.
const FALLBACK_RUN_SPEED := 6.0
const FALLBACK_DODGE_DISTANCE := 4.0
const FALLBACK_DODGE_TIME := 0.3
## A full moon is told apart from a nearly full one by this many metres, so summed float steps still fill it.
const FILL_EPSILON := 0.0001

enum Phase { CHARGING, FULL, FLYING }

## The moon reached FULL_DISTANCE.
signal filled
## The moon left: from where, along which flat direction.
signal launched(origin: Vector3, dir: Vector3)
## The moon passed over an enemy at point. main_beat is true for the first enemy of the flight: the only one that
## shakes the camera and stops the game for a moment.
signal moon_hit(point: Vector3, main_beat: bool)

var _phase := Phase.CHARGING
var _charge := 0.0
var _last_position := Vector3.ZERO
## The direction of the cast's own aim, used when the moon is sent by the time running out with no live aim.
var _press_dir := Vector3.FORWARD
## The swing that will send the moon: {at (elapsed seconds), dir}. Empty when none.
var _pending: Dictionary = {}
var _origin := Vector3.ZERO
var _dir := Vector3.FORWARD
## Elapsed seconds of the launch, the distance its front flies to, and how far the front was last swept.
var _launch_at := 0.0
var _end := 0.0
var _front := START_OFFSET
var _hit_once: Dictionary = {}
var _beat_given := false
var _box := BoxShape3D.new()
var _blade_query: HitboxQuery


func effect_length() -> float:
	return value(&"duration")


func cooldown_from_end() -> bool:
	return true


func ends_with_commander() -> bool:
	return true


func _ready() -> void:
	super._ready()
	_last_position = caster.global_position
	_press_dir = _flat(caster.get(&"aim_dir"), Vector3.FORWARD)
	EventBus.commander_swing_started.connect(_on_swing_started)
	EventBus.commander_dodged.connect(_on_dodged)


## Metres walked so far, up to FULL_DISTANCE.
func charge_metres() -> float:
	return _charge


## The share of the moon that is full, 0 to 1.
func charge_share() -> float:
	return clampf(_charge / FULL_DISTANCE, 0.0, 1.0)


func is_full() -> bool:
	return _phase == Phase.FULL


func is_flying() -> bool:
	return _phase == Phase.FLYING


## True while a swing is on its way to send the moon.
func has_pending_launch() -> bool:
	return not _pending.is_empty()


## Where the moon was sent from and the flat direction it flies.
func flight_origin() -> Vector3:
	return _origin


func flight_dir() -> Vector3:
	return _dir


## Metres from the launch point to the front of the moon, and the farthest it gets (a wall may stop it short).
func flight_front() -> float:
	return _front


func flight_end() -> float:
	return _end


## Width of the moon when its front is front metres out: the width the hit uses and the picture takes.
func width_at(front: float) -> float:
	var full := value(&"width")
	return lerpf(full * START_WIDTH_SHARE, full, clampf((front - START_OFFSET) / GROW_DISTANCE, 0.0, 1.0))


func _advance(from: float, to: float) -> bool:
	if _phase != Phase.FLYING:
		global_position = caster.global_position
		if _phase == Phase.CHARGING:
			_gather(to - from)
		_send_if_due(to)
	if _phase == Phase.FLYING:
		return _fly(to)
	return to < effect_length()


## Adds the metres the caster covered since the last step when its own movement covered them.
func _gather(delta: float) -> void:
	var here := caster.global_position
	var step := Vector2(here.x - _last_position.x, here.z - _last_position.z).length()
	_last_position = here
	if delta <= 0.0 or step <= 0.0 or not _moves_by_itself():
		return
	var allowed := _own_speed() * delta
	if step > allowed * STEP_SLACK:
		return
	_charge = minf(_charge + minf(step, allowed), FULL_DISTANCE)
	if _charge < FULL_DISTANCE - FILL_EPSILON:
		return
	_charge = FULL_DISTANCE
	_phase = Phase.FULL
	EventBus.skill_moment.emit(data.id, &"full", caster.global_position)
	filled.emit()


func _moves_by_itself() -> bool:
	return caster.has_method(&"is_moving_by_itself") and caster.call(&"is_moving_by_itself")


## The speed the caster covers ground at by its own movement: a run, or a dodge when it is dodging.
func _own_speed() -> float:
	var speed := FALLBACK_RUN_SPEED
	if caster.has_method(&"get_move_speed"):
		speed = caster.call(&"get_move_speed")
	if caster.get(&"is_dodging") != true:
		return speed
	var stats: Variant = caster.get(&"stats")
	var distance := FALLBACK_DODGE_DISTANCE
	var time := FALLBACK_DODGE_TIME
	if stats is CharacterStats:
		distance = (stats as CharacterStats).dodge_distance
		time = (stats as CharacterStats).dodge_iframe
	return maxf(speed, distance / maxf(time, 0.01))


## Sends the moon when the swing that was to send it strikes, or when the time is up.
func _send_if_due(to: float) -> void:
	if _phase != Phase.FULL:
		return
	if not _pending.is_empty() and to >= float(_pending.at):
		var swing: Dictionary = _pending
		_pending = {}
		if _swing_still_on():
			_launch(swing.dir, float(swing.at))
			return
	if to >= effect_length():
		var dir := _pending.dir as Vector3 if not _pending.is_empty() else _flat(caster.get(&"aim_dir"), _press_dir)
		_pending = {}
		_launch(dir, effect_length())


## False when the caster's swing was cut before it struck (a caster with no swing flag counts as swinging).
func _swing_still_on() -> bool:
	var attacking: Variant = caster.get(&"is_attacking")
	return attacking == null or attacking == true


func _launch(dir: Vector3, at: float) -> void:
	_phase = Phase.FLYING
	_dir = dir
	_origin = caster.global_position
	_launch_at = at
	_front = START_OFFSET
	_end = SwordWaveSkill.clear_distance(caster, _dir, START_OFFSET + value(&"range"))
	global_position = _origin
	EventBus.skill_moment.emit(data.id, &"launch", _origin)
	launched.emit(_origin, _dir)


## Moves the front on to game second to and hits what it passed over; false when the flight is over.
func _fly(to: float) -> bool:
	var reached := START_OFFSET + FLY_SPEED * maxf(to - _launch_at, 0.0)
	var front := minf(reached, _end)
	var back := maxf(START_OFFSET, _front - SwordWaveSkill.BLADE_DEPTH)
	if front > back:
		_strike_between(back, front)
	_front = maxf(front, _front)
	return reached < _end


func _strike_between(back: float, front: float) -> void:
	var world := get_world_3d()
	if world == null:
		return
	if _blade_query == null:
		_blade_query = SkillGeometry.make_query(_box, data.id)
	_box.size = Vector3(width_at(front), data.hit_height, front - back)
	var centre := _origin + _dir * (back + (front - back) * 0.5)
	var xform := SkillGeometry.standing_transform(centre, data.hit_height, Basis.looking_at(_dir, Vector3.UP))
	var found := _blade_query.hit(world.direct_space_state, xform)
	for enemy in SkillGeometry.damageable(SkillHitOrder.order(found, caster, _dir)):
		var key := enemy.get_instance_id()
		if _hit_once.has(key):
			continue
		_hit_once[key] = true
		var point := enemy.global_position
		hit(enemy, value(&"damage"), _dir)
		var main_beat := not _beat_given
		_beat_given = true
		if main_beat:
			EventBus.skill_moment.emit(data.id, &"hit", point)
		moon_hit.emit(point, main_beat)


## A plain swing begins: a full moon is sent when its blade strikes. A swing that begins while another waits
## takes its place, since the first one must have been cut.
func _on_swing_started(swing: Dictionary) -> void:
	if _phase != Phase.FULL:
		return
	var dir := _flat(swing.get("direction", Vector3.ZERO), _press_dir)
	_pending = {"at": elapsed + float(swing.get("strike_in", 0.0)), "dir": dir}


## A dodge cuts the swing that was to send the moon; the moon stays full for the next swing.
func _on_dodged(_origin_point: Vector3, _direction: Vector3) -> void:
	_pending = {}


## Death and the town end the moon only while it is carried.
func _on_commander_cut() -> void:
	if _phase != Phase.FLYING:
		queue_free()


func _on_town_state_changed(inside: bool) -> void:
	if inside:
		_on_commander_cut()


static func _flat(vector: Variant, fallback: Vector3) -> Vector3:
	if not vector is Vector3:
		return fallback
	var flat := Vector3((vector as Vector3).x, 0.0, (vector as Vector3).z)
	return flat.normalized() if flat.length_squared() > 0.0001 else fallback
