extends "res://levels/inferno/enemies/inferno_enemy.gd"
## Basalt golem, in two states.
## Armoured: its stone hide turns all but a fifth of a blow. It smashes, curls into a boulder and rolls
## over the commander, or leaps and comes down on both arms.
## Broken (one stone from a dwarven thrower splits it open, or blows worth its whole health have
## battered at the hide, for when no thrower is left to use): the stone runs red hot and every blow
## counts. It is quicker, hooks twice, whirls its loose stones round itself and flings them, and leaves
## lava where it lands.
## An elite's hide does not just crumble as it splits: it is thrown all round, and burns where it falls.

const Pool := preload("res://levels/inferno/enemies/lava_pool.gd")
const MOLTEN := preload("res://contents/assets/characters/inferno_monsters/basalt_golem_molten.png")
const BROKEN_CLIPS := {&"idle": &"idle_broken", &"walk": &"walk_broken", &"attack": &"swipe"}

const HIDE := 0.2
const CRACK := 2.0
## Raw damage, as a share of its health, that splits the hide without a stone.
const BATTER := 1.0
const SLAM_RADIUS := 1.8

const CURL := 0.9
## Seconds into the curl at which the line of the roll is set.
const AIMED := 0.6
const ROLL_SPEED := 14.0
## Metres round the rolling boulder it runs the commander over.
const ROLL_HIT := 2.4
const ROLL_PAST := 3.0
const ROLL_MULT := 1.3
const UNCURL := 0.9

const LEAP := 1.6
const TAKE_OFF := 0.45
const LAND := 0.88
const LEAP_HEIGHT := 2.4
const LEAP_RADIUS := 3.0
## Seconds into the leap at which the landing spot is locked.
const LEAP_LOCK := 0.3
const LEAP_MULT := 1.5

const STORM := 3.0
const STORM_FROM := 0.7
const STORM_UNTIL := 2.5
const STORM_RADIUS := 3.2
const STORM_TICK := 0.45
const STORM_MULT := 0.45
const FLIGHT := 0.8
const SPLASH := 1.3
## The stones flung at the commander as a storm ends land wider and sooner than the plates it sheds.
const FLING_SPLASH := 2.0
const FLING_FLIGHT := 0.65
## The plates an elite sheds as it splits, and how far off they land.
const SHARDS := 6
const SHARDS_AT := 3.8

const BROKEN_SPEED := 1.6
const BROKEN_WINDUP := 0.55
const BROKEN_INTERVAL := 1.5
## Seconds between the two hooks of a broken golem.
const SECOND_HOOK := 0.2

var cracked := false
var _battered := 0

var _way := Vector3.FORWARD
var _length := 8.0
var _rolled := 0.0
var _hit := false
var _spot := Vector3.ZERO
var _tick := 0.0
var _second := 0.0
var _turn := false
var _orbit: Node3D


func get_untyped_resist() -> float:
	return super() * (1.0 if cracked else HIDE)


func take_damage(damage_input: Variant, damage_type: Enums.DamageType = Enums.DamageType.PHYSICAL) -> int:
	var info := damage_input as DamageInfo
	if not cracked and info != null and is_instance_valid(info.source) and info.source.is_in_group(&"siege_catapult") \
			and not is_dead and not spawn_grace:
		crack()
	# Read first: the blow is turned by the hide inside.
	var raw := info.amount if info != null else 0
	var taken := super(damage_input, damage_type)
	# On a co-op client the hide is the server's to break.
	if net_link != null:
		return taken
	if not cracked and taken > 0 and info != null:
		if not info.is_dot:
			sfx(&"inf_clank")
			Fx.embers(holder(), global_position + Vector3.UP * 2.0, 5, 3.0, Fx.ASH, 0.4)
		_batter(raw)
	return taken


## Blows on the armoured hide add up. Half way there, chips fly off to say it is giving.
func _batter(amount: int) -> void:
	if is_dead:
		return
	var half := health.max_hp * BATTER * 0.5
	var was := _battered
	_battered += amount
	if was < half and _battered >= half:
		sfx(&"inf_crack")
		Fx.rocks(holder(), global_position + Vector3.UP * 2.2, 8, 2.2, 0.3, global_position.y)
	if _battered >= health.max_hp * BATTER:
		crack()


func crack() -> void:
	if cracked:
		return
	cancel_skill(0.0)
	cracked = true
	look().swap(BROKEN_CLIPS)
	start_skill(&"crack")
	play_timed(&"crack", CRACK)
	sfx(&"inf_crack")
	Fx.rocks(holder(), global_position + Vector3.UP * 2.2, 14, 3.0, 0.45, global_position.y, 0.8)
	Fx.blast(holder(), global_position + Vector3.UP * 1.5, 2.2)
	Fx.cracks(holder(), global_position, 3.0, 2.0)
	EventBus.screen_shake_requested.emit(0.4, &"inferno_crack")
	if has_elite_skill():
		for i in SHARDS:
			var turn := rotation.y + TAU * i / SHARDS
			var spot := global_position + Vector3(sin(turn), 0.0, cos(turn)) * SHARDS_AT
			send_area_warning(&"inf_shard", spot, SPLASH, FLIGHT)
			_throw_stone(spot)
	_coat()


## The plates that are left glow red hot.
func _coat() -> void:
	for mesh: MeshInstance3D in look().find_children("*", "MeshInstance3D", true, false):
		for surface in mesh.mesh.get_surface_count():
			var material := mesh.get_active_material(surface) as BaseMaterial3D
			if material == null:
				continue
			var lit := material.duplicate() as BaseMaterial3D
			lit.albedo_texture = MOLTEN
			lit.emission_enabled = true
			lit.emission_energy_multiplier = 1.4
			if lit.emission_texture == null:
				lit.emission = Color(0.55, 0.16, 0.03)
			mesh.set_surface_override_material(surface, lit)
	var seep := Fx.rising(1.0, 14, Fx.FIRE, 1.1, 0.14)
	seep.position.y = 2.0
	add_child(seep)


func _move_speed() -> float:
	return super() * (BROKEN_SPEED if cracked else 1.0)


func _get_attack_windup() -> float:
	return BROKEN_WINDUP if cracked else super()


func _get_attack_interval() -> float:
	return BROKEN_INTERVAL if cracked else super()


func _try_skill() -> void:
	var prey := hero_within(11.0)
	if prey == null or spawn_grace or is_in_spawn_zone:
		return
	var apart := flat_distance(prey.global_position)
	_turn = not _turn
	if cracked:
		if apart <= 4.5 and _turn:
			_start_storm()
		elif apart <= 9.0:
			_start_leap(prey)
	elif apart >= 3.5 and (_turn or apart > 7.0):
		_start_roll(prey)
	elif apart <= 7.0:
		_start_leap(prey)


func _start_roll(prey: Node3D) -> void:
	start_skill(&"curl")
	face(prey.global_position)
	play_timed(&"curl", CURL * 0.75)
	sfx(&"inf_golem_curl")


func _start_leap(prey: Node3D) -> void:
	start_skill(&"leap")
	face(prey.global_position)
	_aim_leap(prey.global_position)
	_hit = false
	play_timed(&"leap", LEAP)
	sfx(&"inf_golem_wind")


## It comes down just short of at, so that its arms land on it.
func _aim_leap(at: Vector3) -> void:
	var away := at - global_position
	away.y = 0.0
	_spot = global_position + away - away.limit_length(0.8)


func _start_storm() -> void:
	start_skill(&"storm")
	_tick = 0.0
	_hit = false
	play_timed(&"storm", STORM)
	sfx(&"inf_golem_storm")
	warn_circle(&"inf_storm", global_position, STORM_RADIUS, STORM_FROM)


func _tick_skill(delta: float) -> void:
	match skill:
		&"crack":
			if skill_time >= CRACK:
				end_skill(1.0)
		&"curl":
			_tick_curl()
		&"roll":
			_tick_roll(delta)
		&"uncurl":
			if skill_time >= UNCURL:
				end_skill(5.0)
		&"leap":
			_tick_leap(delta)
		&"storm":
			_tick_storm(delta)


func _tick_curl() -> void:
	var prey := hero()
	if skill_time < AIMED and prey != null:
		face(prey.global_position)
	elif _warnings.is_empty():
		if prey != null:
			face(lead_hero())
		_way = Vector3(sin(rotation.y), 0.0, cos(rotation.y))
		var far := (flat_distance(prey.global_position) if prey != null else 5.0) + ROLL_PAST
		_length = clear_run(_way, far)[0]
		warn_line(&"inf_roll", _way, _length, ROLL_HIT * 2.0, CURL - AIMED)
	if skill_time >= CURL:
		_warnings.clear()
		_rolled = 0.0
		_hit = false
		_tick = 0.0
		skill = &"roll"
		skill_time = 0.0
		play_timed(&"roll")
		sfx(&"inf_golem_roll")


func _tick_roll(delta: float) -> void:
	keep_clip(&"roll")
	velocity = _way * ROLL_SPEED
	_rolled += ROLL_SPEED * delta
	_tick -= delta
	if _tick <= 0.0:
		_tick = 0.09
		Fx.dust(holder(), global_position, 1.2, 5)
		Fx.rocks(holder(), global_position + Vector3.UP * 0.3, 2, 1.4, 0.2, global_position.y, 0.45)
	if not _hit:
		_hit = strike_hero(global_position + _way * 0.8, ROLL_HIT, ROLL_MULT, 3.5)
	var bumped := false
	for i in get_slide_collision_count():
		var bump := get_slide_collision(i)
		if absf(bump.get_normal().y) < 0.5 and bump.get_normal().dot(_way) < -0.5 and skill_time > delta * 1.5 \
				and not bump.get_collider() is Enemy:
			bumped = true
	if bumped or _rolled >= _length:
		velocity = Vector3.ZERO
		if bumped:
			sfx(&"inf_slam")
			Fx.rocks(holder(), ahead(1.4, 1.2), 9, 2.0, 0.3, global_position.y)
			EventBus.screen_shake_requested.emit(0.3, &"inferno_roll")
		skill = &"uncurl"
		skill_time = 0.0
		play_timed(&"uncurl", UNCURL)


func _tick_leap(delta: float) -> void:
	if skill_time >= LEAP_LOCK and skill_time < LAND and _warnings.is_empty():
		if hero() != null:
			_aim_leap(lead_hero())
			face(_spot)
		warn_circle(&"inf_leap", _spot, LEAP_RADIUS, LAND - LEAP_LOCK)
	if skill_time >= TAKE_OFF and skill_time < LAND:
		glide_to(_spot, LAND - skill_time, delta)
		set_model_height(LEAP_HEIGHT * sin(PI * (skill_time - TAKE_OFF) / (LAND - TAKE_OFF)))
	elif skill_time >= LAND and not _hit:
		_hit = true
		_warnings.clear()
		set_model_height(0.0)
		strike_hero(global_position, LEAP_RADIUS, LEAP_MULT, 3.0)
		sfx(&"inf_slam")
		Fx.ring(holder(), global_position, LEAP_RADIUS, Fx.FIRE if cracked else Fx.ASH, 0.35, 0.5)
		Fx.cracks(holder(), global_position, LEAP_RADIUS)
		Fx.rocks(holder(), global_position + Vector3.UP * 0.3, 10, 2.6, 0.32, global_position.y)
		Fx.dust(holder(), global_position, 2.0, 16)
		# Where the fists land, ahead of it.
		Fx.blast(holder(), ahead(1.7, 0.2), 1.3)
		Fx.rocks(holder(), ahead(1.7, 0.3), 8, 1.6, 0.38, global_position.y)
		EventBus.screen_shake_requested.emit(0.35, &"inferno_leap")
		if cracked:
			Pool.pour(holder(), global_position, LEAP_RADIUS * 0.75, 3.0, self)
	if skill_time >= LEAP:
		end_skill(3.5 if cracked else 6.0)


func _tick_storm(delta: float) -> void:
	if skill_time >= STORM_FROM and _orbit == null and skill_time < STORM_UNTIL:
		_warnings.clear()
		_orbit = _stones()
	if _orbit != null:
		_orbit.rotation.y += delta * 9.0
		_tick -= delta
		if _tick <= 0.0:
			_tick = STORM_TICK
			strike_hero(global_position, STORM_RADIUS, STORM_MULT, 1.5)
			Fx.ring(holder(), global_position, STORM_RADIUS, Fx.FIRE, 0.3, 0.3)
			sfx(&"inf_golem_whirl")
		if skill_time >= STORM_UNTIL:
			_drop_orbit()
			_fling()
	if skill_time >= STORM:
		end_skill(6.0)


## Loose stones going round it.
func _stones() -> Node3D:
	var ring := Node3D.new()
	add_child(ring)
	for i in 6:
		var rock := Fx.Cave._mesh(ring, Fx.rock_mesh(), Fx.stone_material())
		var turn := TAU * i / 6.0
		rock.position = Vector3(cos(turn), 0.0, sin(turn)) * (STORM_RADIUS - 0.5) + Vector3.UP * (1.0 + 0.7 * (i % 2))
		rock.scale = Vector3.ONE * 0.75
		var sparks := Fx.rising(0.3, 5, Fx.FIRE, 0.4, 0.16)
		sparks.local_coords = false
		rock.add_child(sparks)
	return ring


## The storm ends with its stones thrown round the commander.
func _fling() -> void:
	var centre := lead_hero()
	centre.y = global_position.y
	sfx(&"inf_golem_fling")
	var first := randf() * TAU
	for i in 4:
		var turn := first + TAU * i / 3.0
		var spot := centre + (Vector3.ZERO if i == 3 else Vector3(cos(turn), 0.0, sin(turn)) * 3.0)
		warn_circle(&"inf_fling", spot, FLING_SPLASH, FLING_FLIGHT)
		_throw_stone(spot, FLING_SPLASH, FLING_FLIGHT)
	# They fly on their own now: nothing for a stun to call back.
	_warnings.clear()


func _throw_stone(spot: Vector3, splash := SPLASH, flight := FLIGHT) -> void:
	var from := global_position + Vector3.UP * 2.6
	var stone := Fx.Cave._root(holder(), from)
	var rock := Fx.Cave._mesh(stone, Fx.rock_mesh(), Fx.stone_material())
	rock.scale = Vector3.ONE * 0.85
	var tail := Fx.rising(0.3, 10, Fx.FIRE, 0.4, 0.2)
	tail.local_coords = false
	stone.add_child(tail)
	var parent := holder()
	var thrower: Node = self
	var tween := stone.create_tween()
	tween.set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	tween.tween_method(func(u: float) -> void:
		stone.global_position = from.lerp(spot, u) + Vector3.UP * 3.0 * 4.0 * u * (1.0 - u)
		rock.rotation = Vector3(u * 9.0, u * 4.0, 0.0), 0.0, 1.0, flight)
	tween.tween_callback(func() -> void:
		Fx.blast(parent, spot, splash)
		if is_instance_valid(thrower):
			thrower.sfx(&"inf_golem_land", spot)
			if not thrower.is_dead:
				thrower.strike_hero(spot, splash, 0.8, 1.0)
				Pool.pour(parent, spot, splash * 0.85, 2.5, thrower)
		stone.queue_free())


func _drop_orbit() -> void:
	if _orbit != null:
		if not is_leaving:
			Fx.rocks(holder(), global_position + Vector3.UP * 1.4, 6, STORM_RADIUS, 0.3, global_position.y, 0.5)
		_orbit.queue_free()
		_orbit = null


func is_steady() -> bool:
	return skill != &""


func _on_skill_cancelled() -> void:
	set_model_height(0.0)
	_drop_orbit()


func _execute_melee_strike() -> void:
	super()
	var at := ahead(2.0)
	if cracked:
		_second = SECOND_HOOK
		sfx(&"inf_atk_basalt")
		Fx.arc(holder(), global_position + Vector3.UP * 1.6, rotation.y, 2.4, Fx.FIRE, 160.0, 0.25)
		return
	sfx(&"inf_slam")
	Fx.cracks(holder(), at, SLAM_RADIUS)
	Fx.rocks(holder(), at + Vector3.UP * 0.3, 7, 1.8, 0.3, global_position.y)
	Fx.dust(holder(), at, 1.3, 10)


func _physics_process(delta: float) -> void:
	super(delta)
	if _second <= 0.0 or is_dead:
		return
	_second -= delta
	if _second <= 0.0 and current_state == Enums.EnemyState.ATTACK:
		sfx(&"inf_atk_basalt")
		strike_hero(ahead(1.6), 1.7, 0.7, 1.0)
		Fx.arc(holder(), global_position + Vector3.UP * 1.4, rotation.y, 2.4, Fx.GOLD, 160.0, -0.25)
