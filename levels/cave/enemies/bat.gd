extends Enemy
## Ice bat. It flies fast and low over the field, veiled so that no tower can shoot it (the sword
## can), and climbs onto a tower of the wall: hanging there it slows the tower, three put it out, and
## an arrow tower can shoot it. The commander's taunt calls it down, off the tower too. It cannot hang
## for long either: tired, it swoops down to the field, at the commander if near, and hovers low a
## while, sooner and longer when no tower can shoot it. So it can always be killed. With no tower
## left it goes for the Fortress. Like the assassin, what towers cannot do the commander can: the
## taunt calls it on its way or off its tower, even late in the wave, and a skill's push or pull
## carries it, off its tower too.

const CaveEnemy := preload("res://levels/cave/enemies/cave_enemy.gd")

enum Flight { SEEK, CLIMB, PERCHED, SWOOP, REST, LURED }

## Bats one tower can carry, and how much a tower is slowed with that many on it: all of them put
## it out.
const PER_TOWER := 3
const SLOW_BY_COUNT: Array[float] = [0.3, 0.6, 0.95]
## Flat distance under a tower at which the climb starts.
const UNDER_TOWER := 1.4
const CLIMB_SECONDS := 0.9
## Where it hangs, above the tower's own origin, one to each side.
const PERCH := Vector3(0.7, 2.0, 0.75)
## Seconds on a tower before it must come down, and how long it then stays low. The second pair is
## for a perch no tower can shoot.
const HANG_SECONDS := 7.0
const REST_SECONDS := 3.5
const UNSHOT_HANG_SECONDS := 4.0
const UNSHOT_REST_SECONDS := 5.0
## The commander this close to the tower draws the swoop to itself.
const SWOOP_AT_HERO := 12.0
## How far out from the tower it rests otherwise.
const REST_OUT := 4.0
## Called by the taunt, it flies this much faster.
const LURED_SPEED := 1.3
const VEIL_COLOR := Color(0.45, 0.2, 0.75, 0.38)

var flight := Flight.SEEK
var prey: Node3D = null
## Biting the Fortress's wall, where it has come into the open.
var _at_wall := false
var _veil: MeshInstance3D

var _ground_height := INF
var _climb_time := 0.0
var _climb_from := Vector3.ZERO
var _bite_left := 0.0
var _seek_left := 0.0
var _hang_time := 0.0
var _rest_left := 0.0
var _rest_spot := Vector3.ZERO

static var _veil_mesh: SphereMesh


func _physics_process(delta: float) -> void:
	if is_dead:
		return
	var time_factor := TimeManager.arena_scale_for(self)
	_apply_arena_time_factor(time_factor)
	delta *= time_factor
	if _ground_height == INF:
		_ground_height = global_position.y
	_update_timers(delta)
	if is_dead:
		return
	if spawn_grace or is_in_spawn_zone:
		_leave_spawn(delta)
	_show_veil(is_veiled())
	if current_state == Enums.EnemyState.STAGGER:
		_tick_pushed(delta)
		return
	if _nudge_timer > 0.0:
		_tick_slide(delta)
		if _pulled:
			return
	var lure: Node3D = _taunt_target() if taunted_by_player or taunted_by_decoy else null
	if lure != null:
		_follow_cry(lure, delta)
		return
	if flight == Flight.LURED:
		_let_go()
	match flight:
		Flight.SEEK:
			_fly(delta)
		Flight.CLIMB:
			_climb(delta)
		Flight.PERCHED:
			_hang(delta)
		Flight.SWOOP:
			_swoop(delta)
		Flight.REST:
			_rest(delta)


## Still on its way to a tower: towers can neither aim at it nor hurt it.
func is_veiled() -> bool:
	if is_dead or taunted_by_player or taunted_by_decoy:
		return false
	return flight == Flight.CLIMB or (flight == Flight.SEEK and not _at_wall)


func is_hidden_from_towers() -> bool:
	return is_veiled() or super()


## A tower's shot already in the air, or its blast, goes through the veil.
func take_damage(damage_input: Variant, p_damage_type: Enums.DamageType = Enums.DamageType.PHYSICAL) -> int:
	if damage_input is DamageInfo and is_veiled() and (damage_input.typeless or damage_input.source is Tower):
		return 0
	return super(damage_input, p_damage_type)


func _show_veil(veiled: bool) -> void:
	if _veil == null:
		if not veiled:
			return
		if _veil_mesh == null:
			var skin := StandardMaterial3D.new()
			skin.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			skin.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			skin.albedo_color = VEIL_COLOR
			skin.cull_mode = BaseMaterial3D.CULL_FRONT
			_veil_mesh = SphereMesh.new()
			_veil_mesh.radius = 0.75
			_veil_mesh.height = 1.3
			_veil_mesh.radial_segments = 16
			_veil_mesh.rings = 8
			_veil_mesh.material = skin
		_veil = MeshInstance3D.new()
		_veil.mesh = _veil_mesh
		_veil.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_veil.position.y = 1.0
		add_child(_veil)
	_veil.visible = veiled


## The taunt holds a bat late in the wave too: the late-wave rush means nothing to its flight.
func apply_commander_taunt(commander_node: Node3D, duration: float) -> void:
	var frenzied := is_frenzied
	is_frenzied = false
	super(commander_node, duration)
	is_frenzied = frenzied


## A skill's push or pull: off its tower first, then carried, low over the floor.
func apply_skill_slide(offset: Vector3, duration: float, pull := false) -> bool:
	if is_dead or spawn_grace or knockback_immune:
		return false
	if flight == Flight.CLIMB or flight == Flight.PERCHED:
		_drop_off()
	return super(offset, duration, pull)


## Pulled off its tower: it comes down and rests where it lands, open to the sword.
func _drop_off() -> void:
	prey = null
	_at_wall = false
	flight = Flight.REST
	_rest_left = REST_SECONDS
	if _ground_height != INF:
		global_position.y = _ground_height
	play_anim(&"Hover")


## The skill's slide, as Enemy runs it, without the floor's collisions: it flies.
func _tick_slide(delta: float) -> void:
	var before := _ease_out(1.0 - _nudge_timer / _nudge_duration)
	_nudge_timer = maxf(0.0, _nudge_timer - delta)
	var step := _nudge_offset * (_ease_out(1.0 - _nudge_timer / _nudge_duration) - before)
	global_position += Vector3(step.x, 0.0, step.z)
	if _nudge_timer <= 0.0:
		_pulled = false


## Called by the taunt: off whatever it was at and down to bite the one who called.
func _follow_cry(lure: Node3D, delta: float) -> void:
	if flight != Flight.LURED:
		flight = Flight.LURED
		prey = null
		_at_wall = false
		play_anim(&"Echo_Scream", 1.6)
	# Down to the caller's own height, not the floor it flew in on: a commander up on the wall or a
	# ledge gets the bat in reach of its sword, so it never hangs out of reach below it.
	var low := lure.global_position.y if _ground_height == INF else maxf(lure.global_position.y, _ground_height)
	global_position.y = move_toward(global_position.y, low, 9.0 * delta)
	var to := lure.global_position - global_position
	to.y = 0.0
	_face_point(lure.global_position)
	if to.length() > _melee_reach():
		global_position += to.normalized() * _move_speed() * LURED_SPEED * delta
		if anim_player != null and (anim_player.current_animation != &"Fly" and anim_player.current_animation != &"Echo_Scream"
				or not anim_player.is_playing()):
			play_anim(&"Fly")
		return
	prey = lure
	_bite(delta)
	prey = null


## The spawn zone's protection, which Enemy would lift as the unit walks out.
func _leave_spawn(delta: float) -> void:
	spawn_grace_timer += delta
	var outside := is_instance_valid(spawn_zone_area) and not WaveManager.is_in_zone(spawn_zone_area, global_position)
	if outside or spawn_grace_timer >= GameConfig.spawn_grace_max_time or not is_instance_valid(spawn_zone_area):
		spawn_grace = false
		is_in_spawn_zone = false
		change_state(Enums.EnemyState.ADVANCE)


## A bat killed on a tower drops to the floor.
func _on_died() -> void:
	_show_veil(false)
	var high := flight != Flight.SEEK
	super()
	if is_dead and high and _ground_height != INF:
		create_tween().tween_property(self, ^"global_position:y", _ground_height, 0.45) \
				.set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)


## Knocked about in low flight: it drifts, then flies on.
func _tick_pushed(delta: float) -> void:
	velocity = velocity.move_toward(Vector3.ZERO, 14.0 * delta)
	global_position += Vector3(velocity.x, 0.0, velocity.z) * delta
	stagger_timer -= delta
	if stagger_timer <= 0.0:
		velocity = Vector3.ZERO
		change_state(Enums.EnemyState.ADVANCE)


func _fly(delta: float) -> void:
	_seek_left -= delta
	if _seek_left <= 0.0 or not _can_prey_on(prey):
		_seek_left = 0.5
		_at_wall = false
		prey = _choose_prey()
	# Down to the low flight first: a bat whose tower fell must not hang in the air.
	global_position.y = move_toward(global_position.y, _ground_height, 6.0 * delta)
	if prey == null:
		return
	# The Fortress is bitten at its wall, where the sword can follow, not at its middle.
	var goal := prey.global_position if prey.is_in_group(&"tower") else _get_attack_point(prey)
	var to := goal - global_position
	to.y = 0.0
	var reach := UNDER_TOWER if prey.is_in_group(&"tower") else _melee_reach() + 1.0
	if to.length() <= reach:
		if prey.is_in_group(&"tower"):
			flight = Flight.CLIMB
			_climb_time = 0.0
			_climb_from = global_position
			play_anim(&"Echo_Scream", 1.8 / CLIMB_SECONDS)
		else:
			_at_wall = true
			_bite(delta)
		return
	var step := to.normalized() * _move_speed()
	global_position += step * delta
	rotation.y = lerp_angle(rotation.y, atan2(step.x, step.z), 0.2)
	if anim_player != null and anim_player.current_animation != &"Fly":
		play_anim(&"Fly")


func _climb(delta: float) -> void:
	if not _can_prey_on(prey):
		_let_go()
		return
	_climb_time += delta
	var done := clampf(_climb_time / CLIMB_SECONDS, 0.0, 1.0)
	global_position = _climb_from.lerp(_perch_of(prey), smoothstep(0.0, 1.0, done))
	_face_point(prey.global_position)
	if done >= 1.0:
		flight = Flight.PERCHED
		_hang_time = 0.0
		_bite_left = 0.4
		play_anim(&"Hover")


func _hang(delta: float) -> void:
	if not _can_prey_on(prey):
		_let_go()
		return
	global_position = _perch_of(prey)
	_face_point(prey.global_position)
	if prey.has_method(&"apply_fire_slow"):
		var hanging := 1 + _riders(prey, true)
		prey.call(&"apply_fire_slow", SLOW_BY_COUNT[mini(hanging, SLOW_BY_COUNT.size()) - 1], 0.3)
	_bite(delta)
	_hang_time += delta
	if _hang_time >= (HANG_SECONDS if _can_be_shot() else UNSHOT_HANG_SECONDS):
		_start_swoop()


## True when a standing tower that hits flyers has this bat in range.
func _can_be_shot() -> bool:
	for node in get_tree().get_nodes_in_group(&"tower"):
		var tower := node as Tower
		if tower == null or tower.data == null or not tower.data.targets_air or not _can_prey_on(tower):
			continue
		if flat_distance_to(tower.global_position) <= float(tower.get(&"_lv").attack_range):
			return true
	return false


func flat_distance_to(point: Vector3) -> float:
	return Vector2(point.x - global_position.x, point.z - global_position.z).length()


func _start_swoop() -> void:
	_rest_left = REST_SECONDS if _can_be_shot() else UNSHOT_REST_SECONDS
	var foot := prey.global_position
	foot.y = _ground_height
	# Back out the way it came, or at the commander when it is near.
	var out := _climb_from - foot
	out.y = 0.0
	out = out.normalized() if out.length_squared() > 0.01 else Vector3.RIGHT
	_rest_spot = foot + out * REST_OUT
	var hero := get_tree().get_first_node_in_group(&"commander") as Node3D
	if hero != null and Vector2(hero.global_position.x - foot.x, hero.global_position.z - foot.z).length() <= SWOOP_AT_HERO:
		var beside := foot - hero.global_position
		beside.y = 0.0
		_rest_spot = hero.global_position + beside.limit_length(1.2)
	if _has_navmesh():
		_rest_spot = NavigationServer3D.map_get_closest_point(get_world_3d().navigation_map, _rest_spot)
	_rest_spot.y = _ground_height
	flight = Flight.SWOOP
	prey = null
	play_anim(&"Echo_Scream", 1.6)


func _swoop(delta: float) -> void:
	_face_point(_rest_spot)
	global_position = global_position.move_toward(_rest_spot, _move_speed() * 2.0 * delta)
	if global_position.distance_to(_rest_spot) < 0.1:
		flight = Flight.REST
		play_anim(&"Hover")


## Catching its breath low over the floor: it snaps at a commander in reach.
func _rest(delta: float) -> void:
	_rest_left -= delta
	if _rest_left <= 0.0:
		_let_go()
		return
	global_position.y = move_toward(global_position.y, _ground_height, 6.0 * delta)
	var hero := get_tree().get_first_node_in_group(&"commander") as Node3D
	if hero == null or flat_distance_to(hero.global_position) > _melee_reach() + 0.6:
		if anim_player != null and not anim_player.is_playing():
			play_anim(&"Hover")
		return
	_face_point(hero.global_position)
	prey = hero
	_bite(delta)
	prey = null


func _bite(delta: float) -> void:
	_bite_left -= delta
	if _bite_left > 0.0:
		if anim_player != null and not anim_player.is_playing():
			play_anim(&"Hover")
		return
	_bite_left = _get_attack_interval()
	play_anim(&"Attack_01", 1.4)
	var damage := scaled_damage if scaled_damage > 0 else data.base_damage
	if prey.has_method(&"take_damage"):
		prey.call(&"take_damage", DamageInfo.new(damage, data.damage_type, self))


func _let_go() -> void:
	_at_wall = false
	prey = null
	flight = Flight.SEEK
	_seek_left = 0.0


func _face_point(point: Vector3) -> void:
	var to := point - global_position
	if Vector2(to.x, to.z).length_squared() > 0.001:
		rotation.y = atan2(to.x, to.z)


func _perch_of(tower: Node3D) -> Vector3:
	# Two bats of one tower hang on opposite sides.
	var side := 1.0 if get_instance_id() % 2 == 0 else -1.0
	for other in get_tree().get_nodes_in_group(&"enemy"):
		if other != self and other.get_script() == get_script() and other.get(&"prey") == tower \
				and other.get(&"flight") != Flight.SEEK:
			side = 1.0 if other.get_instance_id() > get_instance_id() else -1.0
			break
	return tower.global_position + Vector3(PERCH.x, PERCH.y, PERCH.z * side)


## Untyped: what it is given may be a tower already freed.
func _can_prey_on(node: Variant) -> bool:
	if node == null or not is_instance_valid(node) or node.is_queued_for_deletion():
		return false
	var its_health: Variant = node.get(&"health")
	return its_health == null or its_health.hp > 0


func _choose_prey() -> Node3D:
	var best: Node3D = null
	var best_distance := INF
	for node in get_tree().get_nodes_in_group(&"tower_wall"):
		var tower := node as Node3D
		if tower == null or not tower.is_in_group(&"tower") or not _can_prey_on(tower) or _riders(tower) >= PER_TOWER:
			continue
		var distance := global_position.distance_squared_to(tower.global_position)
		if distance < best_distance:
			best = tower
			best_distance = distance
	if best != null:
		return best
	return get_tree().get_first_node_in_group(&"fortress") as Node3D


## The other bats that have this tower, or only those hanging on it.
func _riders(tower: Node3D, hanging := false) -> int:
	var count := 0
	for other in get_tree().get_nodes_in_group(&"enemy"):
		if other != self and other.get_script() == get_script() and other.get(&"prey") == tower \
				and (not hanging or other.get(&"flight") == Flight.PERCHED):
			count += 1
	return count


func is_perched() -> bool:
	return flight == Flight.PERCHED


## Once off the ground nothing pushes it; a tower holds it fast.
func _ignores_knockback() -> bool:
	return flight == Flight.CLIMB or flight == Flight.PERCHED or super()


func apply_stun(duration: float) -> bool:
	return false if flight == Flight.CLIMB or flight == Flight.PERCHED else super(duration)


func can_be_culled() -> bool:
	return flight == Flight.SEEK and super()


func can_be_recycled() -> bool:
	return flight == Flight.SEEK and super()
