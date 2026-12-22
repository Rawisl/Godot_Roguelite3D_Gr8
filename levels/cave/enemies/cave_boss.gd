extends BossEnemy
## The brain the cave's bosses share. It walks and picks targets as the campaign's bosses do
## (BossEnemy), and while it fights it runs moves of its own, each showing its ground before it
## lands. A boss says which move to make (_pick_move), starts it (_begin), ticks it (_tick_move) and
## cleans up after it (_clear_move).

const Fx := preload("res://levels/cave/enemies/cave_fx.gd")
## How far from the Hazard Trial room's centre a move may put something: inside its round floor
## (HazardRoom.REALM_RADIUS), clear of the rim.
const ROOM_FLOOR_RADIUS := HazardRoom.REALM_RADIUS - 2.5

## The running move, empty when none, and the seconds into it.
var move: StringName = &""
var move_time := 0.0

var _gap := 1.5
var _strikes := 0
var _at_hero := false
var _spot := Vector3.ZERO
## Ground warnings of the running move: [kind, position].
var _warnings: Array[Array] = []

static var _cave_data_defaults: CaveBossData

## This boss's numbers, from its data (CaveBossData). The defaults when the data is of another kind,
## as in a preview or a test.
func _cave_data() -> CaveBossData:
	if data is CaveBossData:
		return data as CaveBossData
	if _cave_data_defaults == null:
		_cave_data_defaults = CaveBossData.new()
	return _cave_data_defaults


func _physics_process(delta: float) -> void:
	var scaled := delta * TimeManager.arena_scale_for(self)
	_gap = maxf(0.0, _gap - scaled)
	if not is_dead and not hazard_hold:
		_tick_cooldowns(scaled)
	super(delta)


func _update_state(delta: float) -> void:
	if move != &"":
		velocity.x = 0.0
		velocity.z = 0.0
		move_time += delta
		_tick_move(delta)
		return
	var fighting := current_state in [Enums.EnemyState.ADVANCE, Enums.EnemyState.CHASE,
			Enums.EnemyState.ATTACK, Enums.EnemyState.WAIT, Enums.EnemyState.FRENZY]
	if fighting and current_phase != Enums.BossPhase.TRANSITION:
		var cmd := _get_valid_commander()
		if cmd != null and _is_engaged(cmd) and _fight(cmd, delta):
			return
		# At a building: its own blow in place of the common swing.
		if current_state == Enums.EnemyState.ATTACK:
			_besiege(delta)
			return
	super(delta)


## Turned on the commander: true when this tick is taken care of.
func _fight(cmd: Node3D, delta: float) -> bool:
	_retarget_commander()
	var distance := _flat_distance(cmd.global_position)
	if _gap <= 0.0:
		var picked := _pick_move(cmd, distance)
		if picked != &"":
			start_move(picked, cmd)
			return true
	# Between moves it closes in, then squares up.
	if distance > _close_reach() * 0.7:
		if current_state != Enums.EnemyState.CHASE:
			change_state(Enums.EnemyState.CHASE)
		return false
	if current_state != Enums.EnemyState.ATTACK:
		change_state(Enums.EnemyState.ATTACK)
	_stand()
	velocity = Vector3(0.0, velocity.y, 0.0)
	_turn_toward_target(delta)
	return true


func _besiege(delta: float) -> void:
	velocity.x = 0.0
	velocity.z = 0.0
	if current_target == null or not is_instance_valid(current_target) or not _is_target_valid(current_target):
		_retarget_now()
		return
	var to := _get_attack_point(current_target) - global_position
	to.y = 0.0
	if to.length() > _melee_reach() + 0.3:
		change_state(Enums.EnemyState.CHASE)
		return
	_turn_toward_target(delta)
	if _gap <= 0.0:
		start_move(_siege_move(), current_target)
	else:
		_stand()


func _stand() -> void:
	if anim_player != null and anim_player.current_animation != &"general/Idle_A":
		play_anim(&"general/Idle_A")


## The common swing's clip has no place here: entering the attack state only squares it up.
func _play_attack_anim() -> void:
	_stand()


## Begins a move at target. Public so the preview and the tests can call one.
func start_move(id: StringName, target: Node3D) -> void:
	change_state(Enums.EnemyState.ADVANCE)
	move = id
	move_time = 0.0
	_strikes = 0
	velocity = Vector3(0.0, velocity.y, 0.0)
	if target != null and is_instance_valid(target):
		var at := target.global_position - global_position
		if Vector2(at.x, at.z).length_squared() > 0.01:
			rotation.y = atan2(at.x, at.z)
	_at_hero = target != null and _is_hero(target)
	_begin(id, target)


func _end_move() -> void:
	move = &""
	_warnings.clear()
	_clear_move()
	# The wait between moves shortens with the second phase and the Enrage, like a swing's.
	_gap = _get_attack_interval()
	if not is_dead:
		change_state(Enums.EnemyState.ADVANCE)
		_play_locomotion_anim()


## Cuts the running move short: armour break, stun or death.
func stop_attack_sequence() -> void:
	if move == &"":
		return
	for warning in _warnings:
		EventBus.telegraph_cancelled.emit(warning[0], warning[1])
	_warnings.clear()
	_clear_move()
	_on_cut(move)
	move = &""
	_gap = _get_attack_interval()


func is_in_attack_state() -> bool:
	return move != &"" or super()


## A charge goes where it was aimed: dodging round others would stop it short.
func _steers_without_avoidance() -> bool:
	return move != &"" or super()


func _on_died() -> void:
	stop_attack_sequence()
	_on_boss_gone()
	if not is_dead:
		_sound(&"death")
	super()


func _start_armor_break_transition() -> void:
	if phase_broken:
		return
	super()
	_sound(&"armor_break")
	_play_break()


func _commander_in_reach(cmd: Node3D) -> bool:
	return cmd != null and _flat_distance(cmd.global_position) <= _close_reach()


func _sized_fields() -> Array[StringName]:
	return [&"attack_range"]


# What each boss says.

## Metres its close blows reach, at its size.
func _close_reach() -> float:
	return 3.6 * _size()


func _tick_cooldowns(_delta: float) -> void:
	pass


## The move to make now, or none.
func _pick_move(_cmd: Node3D, _distance: float) -> StringName:
	return &""


## The blow it brings down on a building.
func _siege_move() -> StringName:
	return &""


func _begin(_id: StringName, _target: Node3D) -> void:
	_end_move()


func _tick_move(_delta: float) -> void:
	pass


## Frees what the running move put in the world.
func _clear_move() -> void:
	pass


## The move was cut short, so its wait still counts.
func _on_cut(_id: StringName) -> void:
	pass


## Takes back what the boss left on the field, as it dies.
func _on_boss_gone() -> void:
	pass


func _play_break() -> void:
	pass


# Helpers.

func _size() -> float:
	return scale.x


func _ahead(distance: float) -> Vector3:
	return global_position + _facing() * distance


func _flat_distance(to: Vector3) -> float:
	return Vector2(to.x - global_position.x, to.z - global_position.z).length()


func _warn_circle(kind: StringName, at: Vector3, radius: float, seconds: float) -> void:
	_warnings.append([kind, at])
	EventBus.telegraph_started.emit(kind, at, radius, seconds)


## A red sector of arc degrees about forward.
func _warn_arc(kind: StringName, forward: Vector3, reach: float, arc: float, seconds: float) -> void:
	_warnings.append([kind, global_position])
	EventBus.melee_telegraph_started.emit(kind, global_position, forward, reach, arc, 0.0, seconds)


## A red strip from here along forward.
func _warn_line(kind: StringName, forward: Vector3, reach: float, width: float, seconds: float) -> void:
	_warnings.append([kind, global_position])
	EventBus.melee_telegraph_started.emit(kind, global_position, forward, reach, 0.0, width, seconds)


## Hits the commander if it stands within radius of centre; a dodge through it is a miss. True when
## it landed. It is thrown away from centre, or along push when one is given.
func _strike_hero(centre: Vector3, radius: float, damage_mult: float, knockback: float,
		push := Vector3.ZERO) -> bool:
	var cmd := _get_valid_commander()
	if cmd == null or not cmd.has_method(&"take_damage"):
		return false
	var away := cmd.global_position - centre
	away.y = 0.0
	if away.length() > radius or (cmd.has_method(&"is_untouchable") and cmd.is_untouchable()):
		return false
	var base := scaled_damage if scaled_damage > 0 else data.base_damage
	var direction := away.normalized() if away.length_squared() > 0.001 else _facing()
	if push.length_squared() > 0.001:
		direction = Vector3(push.x, 0.0, push.z).normalized()
	var dodged: bool = cmd.get(&"is_dodging") == true
	cmd.take_damage(DamageInfo.new(roundi(base * damage_mult), data.damage_type, self, _soften(knockback), direction))
	return not dodged


## A roll between from and to off the boss's seeded RNG (BossEnemy._ai_roll, from run_seed): where
## its strikes and pillars land, so a run replays the same (CONTRIBUTING 4).
func _roll_range(from: float, to: float) -> float:
	return lerpf(from, to, _ai_roll())


## A blow's knockback as the commander feels it: up to KNOCK_FULL it is thrown as hard as asked,
## past that only KNOCK_OVER of the rest, so a big blow still throws it further than a small one but
## not out of the fight (the campaign's bosses throw it about 3 to 5).
const KNOCK_FULL := 4.0
const KNOCK_OVER := 0.3


static func _soften(knockback: float) -> float:
	return knockback if knockback <= KNOCK_FULL else KNOCK_FULL + (knockback - KNOCK_FULL) * KNOCK_OVER


## As _strike_hero, but only within arc degrees of forward.
func _strike_hero_arc(forward: Vector3, reach: float, arc: float, damage_mult: float, knockback: float) -> bool:
	var cmd := _get_valid_commander()
	if cmd == null:
		return false
	var to := cmd.global_position - global_position
	to.y = 0.0
	if to.length_squared() > 0.01 and rad_to_deg(forward.angle_to(to)) > arc * 0.5:
		return false
	return _strike_hero(global_position, reach, damage_mult, knockback)


## The first boss's cues: the cave's have none of their own yet.
func _sound(action: StringName) -> void:
	EventBus.bulwark_sfx.emit(get_instance_id(), action)


func get_taken_mult(info: DamageInfo = null) -> float:
	var mult := super(info)
	if spawn_wave >= _cave_data().tower_shy_from_wave and info != null and is_instance_valid(info.source) \
			and info.source.is_in_group(&"tower"):
		mult *= _cave_data().tower_taken_mult
	return mult


## Where a move may put something on the ground near at (a cocoon, a crystal, a pillar, a
## landing), at height y. On the arena it is held to the floor's mesh. The Hazard Trial room has no
## mesh of its own, so the nearest one would be the arena's, 100 m away: there it is kept on the
## room's floor instead.
func _floor_spot(at: Vector3, y: float) -> Vector3:
	var room := _trial_room()
	if room != null:
		var centre := _room_centre(room)
		var off := Vector2(at.x - centre.x, at.z - centre.z)
		if off.length() > ROOM_FLOOR_RADIUS:
			off = off.normalized() * ROOM_FLOOR_RADIUS
		return Vector3(centre.x + off.x, y, centre.z + off.y)
	var map := get_world_3d().navigation_map
	if NavigationServer3D.map_get_iteration_id(map) > 0:
		at = NavigationServer3D.map_get_closest_point(map, at)
	at.y = y
	return at


## True when at stands on ground a move can use: the floor's mesh, or the Hazard Trial room's floor.
func _on_floor(at: Vector3, slack: float) -> bool:
	var room := _trial_room()
	if room != null:
		var centre := _room_centre(room)
		return Vector2(at.x - centre.x, at.z - centre.z).length() <= ROOM_FLOOR_RADIUS + slack
	var map := get_world_3d().navigation_map
	if NavigationServer3D.map_get_iteration_id(map) == 0:
		return true
	var floor := NavigationServer3D.map_get_closest_point(map, at)
	return Vector2(floor.x - at.x, floor.z - at.z).length() <= slack


func _trial_room() -> HazardRoom:
	if not in_hazard_room or not is_inside_tree():
		return null
	return get_tree().get_first_node_in_group(&"hazard_room") as HazardRoom


static func _room_centre(room: HazardRoom) -> Vector3:
	var spawn := room.get_commander_spawn()
	return spawn.global_position if spawn != null else room.global_position

