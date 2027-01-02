extends "res://levels/inferno/bosses/boss_stage.gd"
## The moves of one Inferno boss on the ground (inferno_boss.gd), one script each beside this one. A move
## is a function that waits on the clock and strikes: start() runs it, cut() drops it where it stands.
## They are the moves approved on the bench (tools/inferno/boss_preview.gd), at its times and distances.
## Harm is written as there, in percent of the commander's health as a share of FULL_BLOW; what it costs
## in a run goes by the boss's base_damage and the wave.

## How much faster than written these bosses fight: their warnings are that much shorter.
const PACE := 1.2
## Seconds of the commander's run a move turns ahead by, and the fastest run it allows for.
const LEAD := 0.3
const LEAD_SPEED := 7.0
## A blow of this many percent deals the boss's plain damage (EnemyData.base_damage).
const FULL_BLOW := 30.0
## Seconds the effects of a move burn on after it.
const LINGER := 6.0
## Seconds between two burns of the ground.
const BURN_EVERY := 0.5
## Half the body of the commander, added to what a blow reaches.
const BODY := 0.35

var boss: CharacterBody3D
## What it stands against: the commander, or the Fortress in a siege blow.
var target: Node3D
## Metres a second the running move carries the body at.
var push := Vector3.ZERO
var running := false
## Spent after a big move: blows on it cost it more (inferno_boss.gd).
var open := false
## Everything of its fight goes this much faster.
var tempo := PACE

var _fires: Array[Dictionary] = []
var _burn_left := 0.0
## Seconds of its fight that _next() has just let go by.
var _step := 0.0
## What stays on the boss from one move to the next: [node, bone, offset], as _glows.
var _worn: Array = []


func setup(of: CharacterBody3D, skeleton: Skeleton3D) -> void:
	boss = of
	_boss = of
	_bones = skeleton
	_boss_anim = of.anim_player
	top_level = true
	# Godot keeps where it stood, the gate the boss came in by; the effects are placed from the map's middle.
	global_transform = Transform3D.IDENTITY
	_camera = Camera3D.new()  # never in the tree: the effects push it, and the push becomes a shake
	_new_stage(0.0)


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and is_instance_valid(_camera):
		_camera.free()


# ---------------------------------------------------------------- what each boss says

## Weight of each move it could make at a commander this far off; none closes in.
func options(_distance: float) -> Dictionary:
	return {}


## A move that comes before any other now, &"" for none.
func must(_distance: float) -> StringName:
	return &""


## Seconds before it makes the move again.
func rest_of(_move: StringName) -> float:
	return 0.0


## The blow it brings down on the Fortress.
func siege() -> StringName:
	return &""


## Metres its close blows reach.
func close_reach() -> float:
	return 4.0


## Once a tick, moving or not.
func _live(_delta: float) -> void:
	pass


# ---------------------------------------------------------------- co-op

## The act, and what of the boss stays from one move to the next.
func pack() -> Array:
	return _pack_act() + [_pack_own()]


func follow(state: Array) -> void:
	_follow_own(state[5], _act_number < 0)
	if not _follow_act(state):
		return
	cut()
	if _act_name != &"" and has_method("_" + _act_name):
		start(_act_name, _hero)


func _pack_own() -> Variant:
	return null


func _follow_own(_state: Variant, _is_first: bool) -> void:
	pass


## A commander without status effects of its own stands for a co-op player.
func _slow_hero(share: float, seconds: float) -> void:
	if _hero is CoopHeroProxy:
		(_hero as CoopHeroProxy).weigh_down(share, 0.0, seconds)
	else:
		_hero.status.apply(StatusComponent.SLOW, share, seconds, seconds)


# ---------------------------------------------------------------- the clock

func start(move: StringName, at: Node3D) -> void:
	target = at
	if not is_copy:
		_hero = boss._get_valid_commander()
	_new_stage()
	push = Vector3.ZERO
	open = false
	running = true
	_token += 1
	var token := _token
	_time = 0.0
	_begin_act(move)
	await call(StringName("_" + move))
	if token == _token:
		running = false
		push = Vector3.ZERO


## Drops the running move. What it lit goes out by itself.
func cut() -> void:
	_token += 1
	if not is_copy and _act_name != &"":
		_begin_act(&"")
	running = false
	open = false
	push = Vector3.ZERO
	_glows.clear()
	_free_borrowed()


func tick(delta: float) -> void:
	_time += delta * tempo
	if is_copy and running and not is_instance_valid(_hero):
		cut()
	for glow: Array in _glows + _worn:
		if is_instance_valid(glow[0]):
			(glow[0] as Node3D).global_position = _on_bone(glow[1], glow[2])
	if _camera.position.length() > 0.05:
		if not is_copy:
			EventBus.screen_shake_requested.emit(clampf(_camera.position.length() * 0.35, 0.05, 0.5), &"inferno_boss")
		_camera.position = Vector3.ZERO
	_burn(delta)
	_live(delta)


func _wait(seconds: float) -> bool:
	return await _until(_time + seconds)


## On to the next tick.
func _next() -> bool:
	var was := _time
	if not await _wait(0.001):
		return false
	_step = _time - was
	return true


func _free_borrowed() -> void:
	for node in _borrowed:
		if is_instance_valid(node):
			node.queue_free()
	_borrowed.clear()


## Each move hangs its effects on a stage of its own.
func _new_stage(linger := LINGER) -> void:
	var old := _stage
	_stage = Node3D.new()
	add_child(_stage)
	if old != null:
		if linger <= 0.0:
			old.queue_free()
		else:
			old.create_tween().tween_callback(old.queue_free).set_delay(linger)


func _boss_play(clip: String, _then := "") -> void:
	if is_copy:
		return
	if _boss_anim.current_animation == clip:
		_boss_anim.stop(true)
	boss.play_anim(StringName(clip), tempo)


# ---------------------------------------------------------------- where things are

func _here() -> Vector3:
	return boss.global_position


func _ahead() -> Vector3:
	return Vector3(sin(boss.rotation.y), 0, cos(boss.rotation.y))


## A spot on the ground, to its side and ahead of it.
func _spot(side: float, ahead: float) -> Vector3:
	return _here() + Vector3(side, 0, ahead).rotated(Vector3.UP, boss.rotation.y)


## From it to the commander, over the ground.
func _away() -> Vector3:
	return (_hero.global_position - _here()) * Vector3(1, 0, 1) if _hero != null else _ahead() * 3.0


func _on_ground(at: Vector3) -> Vector3:
	return Vector3(at.x, _here().y, at.z)


## Turns after what it fights until a moment, at rate radians a second.
func _aim_until(till: float, rate := 5.0) -> bool:
	while _time < till:
		var at := target if target != null and is_instance_valid(target) and not boss._is_hero(target) else _hero
		if at != null and is_instance_valid(at):
			var way := (at.global_position - _here()) * Vector3(1, 0, 1)
			# It turns to where the commander is running to, so running on does not carry them out of the blow.
			var runner := at as CharacterBody3D
			if at == _hero and runner != null:
				way += Vector3(runner.velocity.x, 0.0, runner.velocity.z).limit_length(LEAD_SPEED) * LEAD
			if way.length() > 0.3:
				_turn(rotate_toward(boss.rotation.y, atan2(way.x, way.z), rate * _step))
		if not await _next():
			return false
	return true


# ---------------------------------------------------------------- warnings

func _warned(at: Vector3) -> void:
	if not is_copy:
		boss._warnings.append([KIND, at])


func _warn_ring(at: Vector3, radius: float, seconds: float) -> void:
	_warned(at)
	super(at, radius, seconds / tempo)


func _warn_sector(at: Vector3, yaw: float, reach: float, arc: float, seconds: float) -> void:
	_warned(at)
	super(at, yaw, reach, arc, seconds / tempo)


func _warn_box(at: Vector3, yaw: float, length: float, width: float, seconds: float) -> void:
	_warned(at)
	super(at, yaw, length, width, seconds / tempo)


# ---------------------------------------------------------------- blows

func _mult(percent: float) -> float:
	return percent / FULL_BLOW


## Hits whoever stands within radius of at. At the Fortress the blow is on its wall instead.
func _strike_ring(at: Vector3, radius: float, percent: float, knock := 3.0, way := Vector3.ZERO) -> bool:
	if is_copy:
		return false
	if target != null and is_instance_valid(target) and not boss._is_hero(target):
		boss.strike_building()
	return boss._strike_hero(at, radius + BODY, _mult(percent), knock, way)


## Hits the commander in the sector of arc degrees round yaw.
func _strike_sector(at: Vector3, yaw: float, reach: float, arc: float, percent: float, knock := 3.0) -> bool:
	if is_copy:
		return false
	if target != null and is_instance_valid(target) and not boss._is_hero(target):
		boss.strike_building()
	return _in_sector(at, yaw, reach, arc) and _strike_them(percent, knock, (_hero.global_position - at) * Vector3(1, 0, 1))


## Hits the commander in the strip from at along yaw.
func _strike_box(at: Vector3, yaw: float, length: float, width: float, percent: float, knock := 3.0) -> bool:
	return _in_box(at, yaw, length, width) and _strike_them(percent, knock, Vector3(sin(yaw), 0, cos(yaw)))


func _strike_them(percent: float, knock: float, way := Vector3.ZERO) -> bool:
	return not is_copy and _hero != null and boss._strike_foe(_hero, _hero.global_position, 1.0, _mult(percent), knock, way)


func _in_sector(at: Vector3, yaw: float, reach: float, arc: float) -> bool:
	if _hero == null:
		return false
	var way := (_hero.global_position - at) * Vector3(1, 0, 1)
	return way.length() < reach + BODY and (way.length() < 0.8
			or rad_to_deg(Vector3(sin(yaw), 0, cos(yaw)).angle_to(way)) < arc * 0.5)


func _in_box(at: Vector3, yaw: float, length: float, width: float) -> bool:
	if _hero == null:
		return false
	var way := (_hero.global_position - at).rotated(Vector3.UP, -yaw)
	return way.z > -BODY and way.z < length + BODY and absf(way.x) < width * 0.5 + BODY


## Burning ground that costs whoever stands on it.
func _burning(at: Vector3, radius: float, seconds: float, percent := 4.0) -> void:
	Fx.fire_floor(_stage, at, radius, seconds)
	if not is_copy:
		_fires.append({"at": at, "radius": radius, "left": seconds - 0.3, "percent": percent})


## One burn at a time, however many patches lie over each other.
func _burn(delta: float) -> void:
	_burn_left -= delta
	var worst := 0.0
	var hero: Node3D = boss._get_valid_commander()
	for i in range(_fires.size() - 1, -1, -1):
		var fire := _fires[i]
		fire.left -= delta
		if fire.left <= 0.0:
			_fires.remove_at(i)
		elif hero != null and Vector2(hero.global_position.x - fire.at.x, hero.global_position.z - fire.at.z).length() < fire.radius:
			worst = maxf(worst, fire.percent)
	if worst > 0.0 and _burn_left <= 0.0:
		_burn_left = BURN_EVERY
		_scorch(hero, worst)


## Fire that is no blow: it does not throw the commander, and is not one to parry.
func _scorch(hero: Node3D, percent: float) -> void:
	if is_copy:
		return
	var info := DamageInfo.new(maxi(1, roundi(boss.hit_damage() * _mult(percent))), boss.data.damage_type, boss)
	info.is_dot = true
	hero.take_damage(info)


func _sfx(id: StringName, at := Vector3.INF) -> void:
	if not is_copy:
		EventBus.sfx_requested.emit(id, at if at.is_finite() else _here(), -1)


## Ground broken by a heavy blow.
func _crash(at: Vector3, radius: float, sound := &"inf_slam") -> void:
	Fx.cracks(_stage, at, radius, 2.0)
	Fx.dust(_stage, at, radius * 0.75, 12)
	Fx.rocks(_stage, at, 10, radius, 0.22, at.y)
	_camera.position += Vector3.UP * minf(radius * 0.4, 1.2)
	_sfx(sound, at)


# ---------------------------------------------------------------- whom it calls up

## Puts a unit of the running wave on the ground at a spot, fighting at once. It pays nothing. A copy calls nobody.
func _call_up(scene: PackedScene, at: Vector3) -> Enemy:
	if is_copy:
		return null
	var unit := scene.instantiate() as Enemy
	unit.reward_scale = Vector4.ZERO
	unit.in_hazard_room = boss.in_hazard_room
	var waves := get_tree().get_first_node_in_group(&"wave_manager") as WaveManager
	if waves != null:
		waves.apply_wave_scale_to(unit, maxi(1, boss.spawn_wave))
	boss.get_parent().add_child(unit)
	unit.global_position = boss._floor_spot(at, _here().y)
	unit.spawn_grace = false
	unit.is_in_spawn_zone = false
	unit.change_state(Enums.EnemyState.ADVANCE)
	if waves != null and not boss.in_hazard_room:
		waves.register_wave_unit(unit)
		EventBus.enemy_count_changed.emit(waves.enemies_alive, waves.spawn_queue.size(), waves.total_wave_enemies)
	EventBus.enemy_spawned.emit(unit)
	return unit
