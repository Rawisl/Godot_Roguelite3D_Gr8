extends "res://levels/inferno/enemies/inferno_enemy.gd"
## Ash wolf. It howls and bursts into three, two of them ash. They run rings round the commander and
## pounce one after another. Only the real one leaves burning paw prints. A blow on it scatters the
## others and leaves it reeling; a shade that is cut, or that reaches the commander, bursts in its face.

const Blind := preload("res://levels/inferno/enemies/ash_blind.gd")
const HOWL := 0.8
const RING := 4.5
## Radians a second round the ring.
const TURN_RATE := 2.1
const RUN_MOST := 11.0
## Seconds into the run of the first pounce, and between one and the next.
const FIRST := 2.0
const BETWEEN := 0.8
const CROUCH := 0.45
## Seconds into the crouch at which the line of the pounce is set.
const AIMED := 0.15
const LEAP := 0.4
const LAND := 0.5
const REEL := 2.2
const REEL_TAKES := 1.4
const POUNCE_MULT := 1.5
const BLINDS := 2.2
const PRINT_EVERY := 0.85

## One of the two made of ash. Set before it starts its run.
var shade := false

var _pack: Array[Node] = []
var _angle := 0.0
var _spin := 1.0
var _pounce_at := FIRST
var _way := Vector3.FORWARD
var _length := 5.0
var _hit := false
var _last_print := Vector3.ZERO
var _left_paw := false


func _ready() -> void:
	super()
	health.damaged.connect(_on_hurt)


func _hold_ground(_delta: float) -> bool:
	if shade or skill_cooldown > 0.0 or spawn_grace or is_in_spawn_zone:
		return false
	if not is_after_hero() or hero_within(10.0) == null:
		return false
	start_skill(&"howl")
	face(hero().global_position)
	act(&"howl", HOWL)
	sfx(&"inf_wolf_howl")
	return true


func _tick_skill(delta: float) -> void:
	var prey := hero()
	if prey == null:
		if shade:
			_burst(false)
		else:
			cancel_skill(4.0)
		return
	match skill:
		&"howl":
			face(prey.global_position)
			if skill_time >= HOWL:
				_split(prey)
		&"circle":
			var turn := _angle + _spin * TURN_RATE * skill_time
			var to := prey.global_position + Vector3(cos(turn), 0.0, sin(turn)) * RING - global_position
			to.y = 0.0
			velocity = (to / 0.18).limit_length(RUN_MOST)
			if velocity.length_squared() > 1.0:
				face(global_position + velocity)
			keep_clip(&"dash")
			_leave_prints()
			if skill_time >= _pounce_at:
				skill = &"crouch"
				skill_time = 0.0
				velocity = Vector3.ZERO
				face(prey.global_position)
				act(&"crouch", CROUCH)
				sfx(&"inf_wolf_growl")
		&"crouch":
			if skill_time < AIMED:
				face(prey.global_position)
			elif _warnings.is_empty():
				_length = flat_distance(prey.global_position) + 1.2
				_way = Vector3(sin(rotation.y), 0.0, cos(rotation.y))
				warn_line(&"inf_pounce", _way, _length, 1.0, CROUCH - AIMED)
			if skill_time >= CROUCH:
				_warnings.clear()
				_hit = false
				skill = &"leap"
				skill_time = 0.0
				act(&"leap", LEAP)
				sfx(&"inf_wolf_pounce")
		&"leap":
			velocity = _way * (_length / LEAP)
			set_model_height(0.55 * sin(PI * clampf(skill_time / LEAP, 0.0, 1.0)))
			var mouth := global_position + _way * 0.7
			if not _hit:
				if shade:
					if Vector2(prey.global_position.x - mouth.x, prey.global_position.z - mouth.z).length() <= 1.0 \
							and prey.get(&"is_dodging") != true:
						_burst(true)
						return
				else:
					_hit = strike_hero(mouth, 1.1, POUNCE_MULT, 4.0)
					if _hit:
						sfx(&"inf_atk_wolf")
			if skill_time >= LEAP:
				velocity = Vector3.ZERO
				set_model_height(0.0)
				if shade:
					_burst(false)
					return
				skill = &"land"
				skill_time = 0.0
		&"land":
			if skill_time >= LAND:
				end_skill(10.0)
		&"reel":
			if skill_time >= REEL:
				end_skill(10.0)


func _split(prey: Node3D) -> void:
	var out := global_position - prey.global_position
	var base := atan2(out.z, out.x)
	var spin := 1.0 if randf() < 0.5 else -1.0
	var order: Array = [0, 1, 2]
	order.shuffle()
	_pack.clear()
	for k in [1, 2]:
		var other := _make_shade()
		_pack.append(other)
		other._run(base + k * TAU / 3.0, spin, FIRST + order[k] * BETWEEN)
	_run(base, spin, FIRST + order[0] * BETWEEN)
	sfx(&"inf_wolf_split")
	Fx.dust(holder(), global_position + Vector3.UP * 0.5, 1.8, 18, Fx.ASH)


func _run(angle: float, spin: float, pounce_at: float) -> void:
	_angle = angle
	_spin = spin
	_pounce_at = pounce_at
	_last_print = global_position
	start_skill(&"circle")
	act(&"dash")


## A twin that looks in every way like this one, is worth nothing and goes at a touch. Not counted
## into the wave.
func _make_shade() -> Enemy:
	var other := (load(scene_file_path) as PackedScene).instantiate() as Enemy
	other.shade = true
	other.position = position
	other.rotation.y = rotation.y
	other.lane_path = lane_path
	other.in_hazard_room = in_hazard_room
	other.apply_wave_scale(wave_hp_mult, wave_dmg_mult, wave_speed_mult, spawn_wave, scale_config)
	other.spawn_grace = false
	other.is_in_spawn_zone = false
	other.reward_scale = Vector4.ZERO
	holder().add_child(other)
	other.global_position = global_position
	other.scale = scale
	# The same bar as the real one, and no blow can empty it: the first one scatters it.
	other.health.max_hp = health.max_hp
	other.health.hp = health.hp
	other.health.min_hp = maxi(1, health.hp - 1)
	return other


func _on_hurt(_amount: int, info: DamageInfo) -> void:
	var from_hero := info != null and info.is_from_commander()
	if shade:
		_burst(from_hero)
	elif from_hero and skill in [&"circle", &"crouch", &"leap", &"land"]:
		_reel()


## Caught out: the shades go and it loses its feet.
func _reel() -> void:
	for warning in _warnings:
		EventBus.telegraph_cancelled.emit(warning[0], warning[1])
	_warnings.clear()
	_scatter()
	skill = &"reel"
	skill_time = 0.0
	velocity = Vector3.ZERO
	set_model_height(0.0)
	act(&"reel")
	_show_stun_halo(REEL)
	sfx(&"inf_wolf_yelp")


func _scatter() -> void:
	for other in _pack:
		if is_instance_valid(other):
			other._burst(false)
	_pack.clear()


## A shade goes up in ash; thrown in the commander's face it blinds for a moment.
func _burst(blinding: bool) -> void:
	if is_dead:
		return
	is_dead = true
	for warning in _warnings:
		EventBus.telegraph_cancelled.emit(warning[0], warning[1])
	_warnings.clear()
	remove_from_group(&"enemy")
	sfx(&"inf_wolf_fade")
	Fx.dust(holder(), global_position + Vector3.UP * 0.6, 1.3, 14, Fx.ASH)
	Fx.embers(holder(), global_position + Vector3.UP * 0.6, 8, 3.0, Fx.ASH, 0.5)
	if blinding and hero() != null and flat_distance(hero().global_position) <= 4.5:
		Blind.throw(holder(), BLINDS)
	queue_free()


## A burning paw print where it has just stepped, left then right. Ash leaves none.
func _leave_prints() -> void:
	if shade or global_position.distance_to(_last_print) < PRINT_EVERY:
		return
	_last_print = global_position
	_left_paw = not _left_paw
	var mark := Fx.Cave._root(holder(), global_position + Vector3.UP * 0.07)
	mark.rotation.y = rotation.y
	mark.translate_object_local(Vector3(0.2 if _left_paw else -0.2, 0.0, 0.0))
	var material := Fx.Cave.glow_material(Color(1.0, 0.4, 0.04, 0.95), false)
	# A pad and three toes ahead of it.
	for part: Array in [[Vector3.ZERO, 0.11], [Vector3(-0.11, 0.0, 0.15), 0.05], [Vector3(0.0, 0.0, 0.19), 0.05],
			[Vector3(0.11, 0.0, 0.15), 0.05]]:
		var pad := SphereMesh.new()
		pad.radius = part[1]
		pad.height = part[1] * 2.0
		pad.radial_segments = 8
		pad.rings = 3
		var piece := Fx.Cave._mesh(mark, pad, material)
		piece.position = part[0]
		piece.scale = Vector3(1.0, 0.08, 1.15)
	var tween := mark.create_tween()
	tween.tween_interval(0.5)
	tween.tween_property(mark, "scale", Vector3(0.05, 1.0, 0.05), 0.7)
	tween.tween_callback(mark.queue_free)
	Fx.embers(holder(), mark.global_position + Vector3.UP * 0.1, 3, 1.6, Fx.FIRE, 0.45)


func is_steady() -> bool:
	return skill in [&"circle", &"crouch", &"leap", &"land", &"reel"]


func get_untyped_resist() -> float:
	return super() * (REEL_TAKES if skill == &"reel" else 1.0)


func _on_skill_cancelled() -> void:
	set_model_height(0.0)
	if shade:
		_burst.call_deferred(false)
	else:
		_scatter()
