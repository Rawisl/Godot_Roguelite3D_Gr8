extends "res://levels/inferno/enemies/inferno_enemy.gd"
## Ash wolf. It howls and bursts into three, two of them ash. They run rings round the commander,
## pounce one after another and stand panting where they land. Only the real one leaves burning paw
## prints, and only the commander can cut a shade down. A shade that is cut gathers itself again
## unless the other is cut within a few seconds: cut both and the real one is thrown off its feet.
## An elite makes no shades. Its howl is a cry of its own: demons the commander has taunted break off and
## come to it, and two ordinary wolves join it.

const Blind := preload("res://levels/inferno/enemies/ash_blind.gd")
const HOWL := 0.8
const RING := 4.0
## Radians a second round the ring.
const TURN_RATE := 1.7
const RUN_MOST := 11.0
## Seconds into the first run of the first pounce, between one wolf and the next, and into every
## later run.
const FIRST := 2.0
const BETWEEN := 0.8
const AGAIN := 1.6
const CROUCH := 0.45
## Seconds into the crouch at which the line of the pounce is set.
const AIMED := 0.15
const LEAP := 0.4
## Seconds to get back onto its feet, then to stand panting. The model ends the leap SLIDE metres
## ahead of the unit: the unit catches up while the "recover" clip brings the model home.
const RECOVER := 0.5
const SLIDE := 0.48
const PANT := 0.7
## Seconds a pack lasts if nobody breaks it.
const HUNT := 11.0
## Seconds after one shade is cut in which the other must be.
const BOTH_WITHIN := 3.0
## Thrown off its feet: seconds going down, lying there and getting up.
const DAZE := 0.55
const REEL := 2.4
const SHAKE := 0.7
const REEL_TAKES := 1.4
const POUNCE_MULT := 1.5
const BLINDS := 1.5
const PRINT_EVERY := 0.85
const HUNTING: Array[StringName] = [&"circle", &"crouch", &"leap", &"land"]

## The elite's howl: metres it is heard over, wolves it keeps by it, and the most called ones on the map.
const HEARD := 12.0
const CALLS := 2
const MOST_CALLED := 6
const CALLED := &"called_wolf"

## One of the two made of ash, and the wolf that made it. Set before it starts its run.
var shade := false
var maker: Node

var _pack: Array[Node] = []
## The wolves this elite has called.
var _called: Array[Node] = []
var _angle := 0.0
var _spin := 1.0
var _pounce_at := FIRST
var _way := Vector3.FORWARD
var _length := 5.0
var _hit := false
var _last_print := Vector3.ZERO
var _left_paw := false
## Seconds this pack has hunted, seconds left to cut the second shade, where the first one was cut.
var _hunted := 0.0
var _window := 0.0
var _cut_at := Vector3.ZERO
var _blinded := false

## The pad and a toe of a paw print, and their glow, made once: a running wolf stamps several a second.
static var _paw: Array[SphereMesh] = []
static var _paw_glow: StandardMaterial3D


func _hold_ground(_delta: float) -> bool:
	if shade or skill_cooldown > 0.0 or spawn_grace or is_in_spawn_zone:
		return false
	if hero() == null or not (is_after_hero() and hero_within(10.0) != null) and not _hears_taunted():
		return false
	start_skill(&"howl")
	face(hero().global_position)
	play_timed(&"howl", HOWL)
	sfx(&"inf_wolf_howl")
	return true


func _tick_skill(delta: float) -> void:
	var prey := hero()
	if shade and (prey == null or not is_instance_valid(maker) or maker.is_dead):
		_burst()
		return
	if prey == null:
		cancel_skill(4.0)
		return
	if not shade and skill in HUNTING:
		_hunted += delta
		if _window > 0.0:
			_window -= delta
			if _window <= 0.0:
				_reform(prey)
	match skill:
		&"howl":
			face(prey.global_position)
			if skill_time >= HOWL:
				if _calls():
					_call_pack(prey)
				else:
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
				play_timed(&"crouch", CROUCH)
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
				play_timed(&"leap", LEAP)
				sfx(&"inf_wolf_pounce")
		&"leap":
			velocity = _way * (_length / LEAP)
			set_model_height(0.55 * sin(PI * clampf(skill_time / LEAP, 0.0, 1.0)))
			var mouth := global_position + _way * 0.7
			if not _hit:
				if shade:
					if Vector2(prey.global_position.x - mouth.x, prey.global_position.z - mouth.z).length() <= 1.0 \
							and prey.get(&"is_dodging") != true:
						_hit = true
						maker.throw_ash(mouth)
				else:
					_hit = strike_hero(mouth, 1.1, POUNCE_MULT, 1.2)
					if _hit:
						sfx(&"inf_atk_wolf")
			if skill_time >= LEAP:
				set_model_height(0.0)
				# The shades rake the same air, or the claws would tell them apart.
				Blow.claw(holder(), global_position + _way * 0.9 + Vector3.UP * 0.7, rotation.y, 1.3,
						Blow.COLOURS[&"claw"])
				skill = &"land"
				skill_time = 0.0
				play_timed(&"recover", RECOVER)
		&"land":
			if skill_time < RECOVER:
				velocity = _way * (SLIDE / RECOVER)
				return
			keep_clip(&"idle")
			if skill_time < RECOVER + PANT:
				return
			if not shade and _hunted >= HUNT:
				_scatter()
				end_skill(10.0)
				return
			var out := global_position - prey.global_position
			_run(atan2(out.z, out.x), _spin, AGAIN)
		&"daze":
			if skill_time >= DAZE:
				skill = &"reel"
				skill_time = 0.0
				play_timed(&"reel")
		&"reel":
			if skill_time >= REEL:
				skill = &"shake"
				skill_time = 0.0
				play_timed(&"shake", SHAKE)
				sfx(&"inf_wolf_growl")
		&"shake":
			if skill_time >= SHAKE:
				end_skill(10.0)


func _split(prey: Node3D) -> void:
	var out := global_position - prey.global_position
	var base := atan2(out.z, out.x)
	var spin := 1.0 if randf() < 0.5 else -1.0
	var order: Array = [0, 1, 2]
	order.shuffle()
	_pack.clear()
	_hunted = 0.0
	_window = 0.0
	_blinded = false
	for k in [1, 2]:
		var other := _make_shade()
		_pack.append(other)
		other._run(base + k * TAU / 3.0, spin, FIRST + order[k] * BETWEEN)
	_run(base, spin, FIRST + order[0] * BETWEEN)
	sfx(&"inf_wolf_split")
	Fx.dust(holder(), global_position + Vector3.UP * 0.5, 1.8, 18, Fx.ASH)


## An elite calls real wolves. One that fights for the commander has nobody to call.
func _calls() -> bool:
	return has_elite_skill() and not is_ally


## True for an elite that has a demon to win back from the commander.
func _hears_taunted() -> bool:
	return _calls() and others_within(HEARD).any(func(other: Enemy) -> bool:
		return other.taunted_by_player and other.has_method(&"answer_howl"))


func _call_pack(prey: Node3D) -> void:
	_hunted = 0.0
	_window = 0.0
	Fx.ring(holder(), global_position, HEARD, Fx.RED, 0.6, 0.07)
	Fx.ring(holder(), global_position, HEARD * 0.5, Fx.GOLD, 0.45, 0.08)
	EventBus.screen_shake_requested.emit(0.2, &"inferno_howl")
	for other in others_within(HEARD):
		if other.has_method(&"answer_howl") and other.answer_howl(global_position):
			Fx.flash(holder(), other.global_position + Vector3.UP * 1.2, Fx.RED, 1.2)
	_called = _called.filter(func(other: Variant) -> bool: return is_instance_valid(other) and not other.is_dead)
	var side := Vector3(cos(rotation.y), 0.0, -sin(rotation.y))
	for way: float in [1.0, -1.0]:
		if _called.size() >= CALLS or get_tree().get_node_count_in_group(CALLED) >= MOST_CALLED:
			break
		var other := call_up(global_position + side * way * 1.8, 2.5 if way > 0.0 else 4.5)
		other.add_to_group(CALLED)
		_called.append(other)
		sfx(&"inf_wolf_split", other.position)
	var out := global_position - prey.global_position
	_run(atan2(out.z, out.x), 1.0 if randf() < 0.5 else -1.0, FIRST)


func _run(angle: float, spin: float, pounce_at: float) -> void:
	_angle = angle
	_spin = spin
	_pounce_at = pounce_at
	_last_print = global_position
	start_skill(&"circle")
	play_timed(&"dash")


## A twin that looks in every way like this one, is worth nothing and goes at a touch. Not counted
## into the wave.
func _make_shade() -> Enemy:
	var other := (load(scene_file_path) as PackedScene).instantiate() as Enemy
	other.shade = true
	other.maker = self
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


## A shade has no life to wear down: a blow of the commander's cuts it, anything else goes through.
func take_damage(damage_input: Variant, p_damage_type: Enums.DamageType = Enums.DamageType.PHYSICAL) -> int:
	if not shade or net_link != null:
		return super(damage_input, p_damage_type)
	if is_dead or not (damage_input is DamageInfo) or not (damage_input as DamageInfo).is_from_commander():
		return 0
	if is_instance_valid(maker) and not maker.is_dead:
		maker.shade_cut(self)
	_burst()
	return 1


func apply_stun(duration: float) -> bool:
	return false if shade else super(duration)


## The commander has cut down one of its shades.
func shade_cut(cut: Node3D) -> void:
	_pack.erase(cut)
	if not skill in HUNTING:
		return
	if _pack.is_empty() and _window > 0.0:
		_caught_out()
		return
	_window = BOTH_WITHIN
	_cut_at = cut.global_position


## The other shade was not cut in time: the ash gathers where the first one fell and it stands again.
func _reform(prey: Node3D) -> void:
	_window = 0.0
	var other := _make_shade()
	other.global_position = _cut_at
	var out := _cut_at - prey.global_position
	other._run(atan2(out.z, out.x), _spin, AGAIN)
	_pack.append(other)
	sfx(&"inf_wolf_split", _cut_at)
	Fx.dust(holder(), _cut_at + Vector3.UP * 0.5, 1.4, 16, Fx.ASH)
	Fx.ring(holder(), _cut_at, 1.2)


## Both shades cut: it loses its feet.
func _caught_out() -> void:
	for warning in _warnings:
		EventBus.telegraph_cancelled.emit(warning[0], warning[1])
	_warnings.clear()
	_window = 0.0
	_scatter()
	skill = &"daze"
	skill_time = 0.0
	velocity = Vector3.ZERO
	set_model_height(0.0)
	play_timed(&"daze", DAZE)
	_show_stun_halo(DAZE + REEL)
	sfx(&"inf_wolf_yelp")
	Fx.ring(holder(), global_position, 2.0)
	Fx.embers(holder(), global_position + Vector3.UP * 0.6, 18, 4.5, Fx.ASH, 0.6)


## A shade has reached the commander: ash in the eyes, once a hunt.
func throw_ash(at: Vector3) -> void:
	Fx.dust(holder(), at + Vector3.UP * 0.6, 1.1, 12, Fx.ASH)
	if _blinded:
		return
	_blinded = true
	Blind.throw(holder(), BLINDS)


func _scatter() -> void:
	for other in _pack:
		if is_instance_valid(other):
			other._burst()
	_pack.clear()


## A shade goes up in ash.
func _burst() -> void:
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
	if _paw.is_empty():
		_paw_glow = Fx.Cave.glow_material(Color(1.0, 0.4, 0.04, 0.95), false)
		for radius: float in [0.11, 0.05]:
			var pad := SphereMesh.new()
			pad.radius = radius
			pad.height = radius * 2.0
			pad.radial_segments = 8
			pad.rings = 3
			_paw.append(pad)
	# A pad and three toes ahead of it: [place, which mesh].
	for part: Array in [[Vector3.ZERO, 0], [Vector3(-0.11, 0.0, 0.15), 1], [Vector3(0.0, 0.0, 0.19), 1],
			[Vector3(0.11, 0.0, 0.15), 1]]:
		var piece := Fx.Cave._mesh(mark, _paw[part[1]], _paw_glow)
		piece.position = part[0]
		piece.scale = Vector3(1.0, 0.08, 1.15)
	var tween := mark.create_tween()
	tween.tween_interval(0.5)
	tween.tween_property(mark, "scale", Vector3(0.05, 1.0, 0.05), 0.7)
	tween.tween_callback(mark.queue_free)
	Fx.embers(holder(), mark.global_position + Vector3.UP * 0.1, 3, 1.6, Fx.FIRE, 0.45)


func is_steady() -> bool:
	return skill in HUNTING or skill in [&"daze", &"reel", &"shake"]


func get_untyped_resist() -> float:
	return super() * (REEL_TAKES if skill in [&"daze", &"reel"] else 1.0)


func _on_skill_cancelled() -> void:
	set_model_height(0.0)
	if is_leaving:
		for other in _pack:
			if is_instance_valid(other):
				other.queue_free()
		_pack.clear()
	elif shade:
		_burst.call_deferred()
	else:
		_scatter()
