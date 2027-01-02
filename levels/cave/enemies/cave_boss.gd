extends StagedBoss
## The brain the cave's bosses share. It walks and picks targets as the campaign's bosses do
## (BossEnemy), and while it fights it runs moves of its own, each showing its ground before it
## lands. A boss says which move to make (_pick_move), starts it (_begin), ticks it (_tick_move) and
## cleans up after it (_clear_move).

const Fx := preload("res://levels/cave/enemies/cave_fx.gd")
const Twist := preload("res://levels/cave/enemies/boss_twist.gd")
## Each boss's own break.
const BREAK_LOOKS := {
	&"golem": preload("res://levels/cave/enemies/breaks/golem.gd"),
	&"crystal": preload("res://levels/cave/enemies/breaks/crystal.gd"),
	&"abyss": preload("res://levels/cave/enemies/breaks/abyss.gd"),
	&"jailer": preload("res://levels/cave/enemies/breaks/jailer.gd"),
	&"shield": preload("res://levels/cave/enemies/breaks/shield.gd"),
	&"priest": preload("res://levels/cave/enemies/breaks/priest.gd"),
}
## Seconds one clip fades into the next.
const CLIP_BLEND := 0.15
## How fast (per second) the body eases back from a move's pose, and the look catches up with a turn.
const SETTLE_RATE := 14.0
const TURN_CATCH_UP := 11.0
## Standing, it steps round once it turns faster than STEP_FROM, until slower than STEP_UNTIL (rad/s).
const STEP_FROM := 0.45
const STEP_UNTIL := 0.15
const STEP_SPEED := 0.75
## The most its chest and head lead a turn, and how fast they come round (per second).
const LEAD_MOST := 0.9
const LEAD_RATE := 6.0
## Metres clear of its body before it is solid again to a commander that dodged through it.
const PASS_CLEAR := 0.55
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
## True while the body eases back from the last move's pose.
var _settling := false
## Where the look faces: it comes after the body, so a snap round reads as a quick turn.
var _shown_yaw := 0.0
var _last_yaw := 0.0
var _turn_speed := 0.0
var _stepping := false
var _twist: Twist
## The commander dodging through its body, when one is.
var _passing: CharacterBody3D
## True while the blow landing is something it threw (DamageInfo.is_ranged).
var _thrown := false


func _ready() -> void:
	super()
	_shown_yaw = rotation.y
	_last_yaw = rotation.y
	if anim_player != null:
		anim_player.playback_default_blend_time = CLIP_BLEND
	var skeletons := find_children("*", "Skeleton3D", true, false)
	if not skeletons.is_empty():
		_twist = Twist.new()
		skeletons[0].add_child(_twist)


func _exit_tree() -> void:
	_be_solid()
	super()


func _physics_process(delta: float) -> void:
	var scaled := delta * TimeManager.arena_scale_for(self)
	if _tick_enrage_show(delta, scaled):
		return
	_gap = maxf(0.0, _gap - scaled)
	if not is_dead and not hazard_hold:
		_tick_cooldowns(scaled)
	super(delta)
	if not is_dead:
		_tick_break(scaled)
		_let_dodge_through()
		_pose_body(scaled)


## Eases the body after the last move, brings the look round after the body, and lets the chest and
## head lead the feet toward the commander between moves.
func _pose_body(delta: float) -> void:
	if delta <= 0.0:
		return
	var turned := angle_difference(_last_yaw, rotation.y)
	_last_yaw = rotation.y
	_turn_speed = lerpf(_turn_speed, absf(turned) / delta, 0.2)
	var model := get_node_or_null(^"Model") as Node3D
	if model != null and _settling:
		var back := 1.0 - exp(-SETTLE_RATE * delta)
		model.position = model.position.lerp(Vector3.ZERO, back)
		model.rotation = model.rotation.lerp(Vector3.ZERO, back)
		if model.position.length() < 0.005 and model.rotation.length() < 0.005:
			_rest_body()
	_shown_yaw = lerp_angle(_shown_yaw, rotation.y, 1.0 - exp(-TURN_CATCH_UP * delta))
	var look := get_node_or_null(^"Model/Look") as Node3D
	if look != null:
		look.rotation.y = angle_difference(rotation.y, _shown_yaw)
	if _twist == null:
		return
	var lead := 0.0
	if move == &"" and current_phase != Enums.BossPhase.TRANSITION and not is_showing_break() \
			and current_target != null \
			and is_instance_valid(current_target) and _is_hero(current_target):
		var to := (current_target as Node3D).global_position - global_position
		if Vector2(to.x, to.z).length_squared() > 0.01:
			lead = clampf(angle_difference(_shown_yaw, atan2(to.x, to.z)), -LEAD_MOST, LEAD_MOST)
	_twist.lead = lerpf(_twist.lead, lead, 1.0 - exp(-LEAD_RATE * delta))


func _rest_body() -> void:
	_settling = false
	var model := get_node_or_null(^"Model") as Node3D
	if model != null:
		model.position = Vector3.ZERO
		model.rotation = Vector3.ZERO


## Hands the model's own turn over to the body: after a move that spun it, it goes on from where it
## faces.
func _keep_turn() -> void:
	var model := get_node_or_null(^"Model") as Node3D
	if model == null:
		return
	rotation.y = wrapf(rotation.y + model.rotation.y, -PI, PI)
	_shown_yaw = wrapf(_shown_yaw + model.rotation.y, -PI, PI)
	_last_yaw = rotation.y
	model.rotation.y = 0.0


## From one value to another about the second at of the move, eased over seconds: the drive of a blow,
## in place of a jump from one frame to the next.
func _drive(at: float, from: float, to: float, seconds := 0.12) -> float:
	return lerpf(from, to, smoothstep(at - seconds * 0.6, at + seconds * 0.4, move_time))


## The commander dodges through the boss's body, so one pressed into a corner has a way out.
func _let_dodge_through() -> void:
	var cmd := _get_valid_commander() as CharacterBody3D
	if _passing != null and (not is_instance_valid(_passing) or _passing != cmd):
		_be_solid()
	if cmd == null:
		return
	if cmd.get(&"is_dodging") == true:
		if _passing == null:
			_passing = cmd
			cmd.add_collision_exception_with(self)
	elif _passing != null and _flat_distance(cmd.global_position) > data.agent_radius * _size() + PASS_CLEAR:
		_be_solid()


func _be_solid() -> void:
	if _passing != null and is_instance_valid(_passing):
		_passing.remove_collision_exception_with(self)
	_passing = null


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


## At ease; turning on the spot it steps round rather than sliding about.
func _stand() -> void:
	_stepping = _turn_speed > (STEP_UNTIL if _stepping else STEP_FROM)
	var clip := &"move/Walking_A" if _stepping else &"general/Idle_A"
	if anim_player != null and anim_player.current_animation != clip:
		play_anim(clip, STEP_SPEED if _stepping else 1.0)


## The common swing's clip has no place here: entering the attack state only squares it up.
func _play_attack_anim() -> void:
	_stand()


## Begins a move at target. Public so the preview and the tests can call one.
func start_move(id: StringName, target: Node3D) -> void:
	change_state(Enums.EnemyState.ADVANCE)
	move = id
	move_time = 0.0
	_strikes = 0
	_settling = false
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
	_settling = true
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
	_settling = true
	_on_cut(move)
	move = &""
	_gap = _get_attack_interval()


func is_in_attack_state() -> bool:
	return move != &"" or super()


## A charge goes where it was aimed: dodging round others would stop it short.
func _steers_without_avoidance() -> bool:
	return move != &"" or super()


func _cut_moves() -> void:
	super()
	_rest_body()
	_be_solid()
	_on_boss_gone()
	_sound(&"death")


func _on_died() -> void:
	stop_attack_sequence()
	_rest_body()
	_be_solid()
	_on_boss_gone()
	if not is_dead:
		_sound(&"death")
	super()


func _break_can_start() -> bool:
	return move == &""


## Its own moves keep their own state, and the show waits for the running one (_break_can_start).
func _on_show_started() -> void:
	pass


func _tick_show(_delta: float, scaled: float) -> void:
	_let_dodge_through()
	_pose_body(scaled)


func _new_break_fx() -> BreakFx:
	return BREAK_LOOKS.get(break_style(), BREAK_LOOKS[&"golem"]).new()


## Which break it has: its effect, colour and sounds.
func break_style() -> StringName:
	return &"golem"


func shown_yaw() -> float:
	var look := get_node_or_null(^"Model/Look") as Node3D
	return super() + (look.rotation.y if look != null else 0.0)


## For a stage, which runs while the battle, and so the easing in _pose_body, stands still: the body
## stands straight and faces yaw, look and all, at once.
func snap_pose(yaw: float) -> void:
	_rest_body()
	rotation.y = yaw
	_shown_yaw = yaw
	_last_yaw = yaw
	var look := get_node_or_null(^"Model/Look") as Node3D
	if look != null:
		look.rotation.y = 0.0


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


## What its own body shows as the armour bursts.
func _burst() -> void:
	pass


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
	send_area_warning(kind, at, radius, seconds)


## A red sector of arc degrees about forward.
func _warn_arc(kind: StringName, forward: Vector3, reach: float, arc: float, seconds: float) -> void:
	_warnings.append([kind, global_position])
	send_swing_warning(kind, global_position, forward, reach, arc, 0.0, seconds)


## A red strip from here along forward.
func _warn_line(kind: StringName, forward: Vector3, reach: float, width: float, seconds: float) -> void:
	_warnings.append([kind, global_position])
	send_swing_warning(kind, global_position, forward, reach, 0.0, width, seconds)


## Hits the commander, and any ally of it, that stands within radius of centre; a dodge through it is a miss. True when
## it landed or was parried (was_parried). It is thrown away from centre, or along push when one is given.
func _strike_hero(centre: Vector3, radius: float, damage_mult: float, knockback: float,
		push := Vector3.ZERO) -> bool:
	var landed := false
	for foe in BattleSide.foes(get_tree(), is_ally):
		landed = _strike_foe(foe, centre, radius, damage_mult, knockback, push) or landed
	return landed


func _strike_foe(cmd: Node3D, centre: Vector3, radius: float, damage_mult: float, knockback: float, push: Vector3) -> bool:
	if not _is_target_valid(cmd) or not cmd.has_method(&"take_damage"):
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
	var info := DamageInfo.new(roundi(base * damage_mult), data.damage_type, self, _soften(knockback), direction)
	info.is_ranged = _thrown
	cmd.take_damage(info)
	if cmd.is_in_group(&"commander"):
		was_parried = info.parried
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
	var landed := false
	for foe in BattleSide.foes(get_tree(), is_ally):
		var to := foe.global_position - global_position
		to.y = 0.0
		if to.length_squared() > 0.01 and rad_to_deg(forward.angle_to(to)) > arc * 0.5:
			continue
		landed = _strike_foe(foe, global_position, reach, damage_mult, knockback, Vector3.ZERO) or landed
	return landed


## The first boss's cues: the cave's have none of their own yet.
func _sound(action: StringName) -> void:
	EventBus.bulwark_sfx.emit(get_instance_id(), action)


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
	# A map with no mesh on it (a test floor) would answer the world's origin.
	if NavigationServer3D.map_get_iteration_id(map) > 0 and not NavigationServer3D.map_get_regions(map).is_empty():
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
	if NavigationServer3D.map_get_iteration_id(map) == 0 or NavigationServer3D.map_get_regions(map).is_empty():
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


#region What a move sets up about it
## Makes a piece and hangs it on the boss. A co-op server tells the players which stand and where, and their copies make
## the same (CoopPuppet.set_up). how: its kind, then what that kind asks for.
func set_up(how: Array) -> MeshInstance3D:
	var piece := MeshInstance3D.new()
	piece.top_level = how[0] != "shell"
	match how[0]:
		"spike":
			piece.mesh = Fx.spike_mesh()
			piece.material_override = Fx.ice_material()
		"band":  # from and to, as angles; the inner radius; colour
			piece.mesh = Fx._band(how[1], how[2], how[3], 1.0, false)
			piece.material_override = Fx.glow_material(how[4])
		"curtain":  # from and to; colour
			piece.mesh = Fx.curtain(how[1], how[2])
			piece.material_override = Fx.glow_material(how[3])
		"shell":  # radius, sides, rings; colour
			var shell := SphereMesh.new()
			shell.radius = how[1]
			shell.height = how[1] * 2.0
			shell.radial_segments = how[2]
			shell.rings = how[3]
			piece.mesh = shell
			piece.material_override = Fx.glow_material(how[4])
		"gloom":  # size
			var sheet := PlaneMesh.new()
			sheet.size = how[1]
			piece.mesh = sheet
			var shade := StandardMaterial3D.new()
			shade.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			shade.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			shade.albedo_color = Color(0.01, 0.0, 0.04, 0.0)
			# Under the warnings and effects.
			shade.render_priority = -2
			piece.material_override = shade
		_:
			piece.free()
			return null
	if how[0] in ["band", "curtain"] and how[-1] is bool:
		# Over the red warnings and the dark floor.
		(piece.material_override as StandardMaterial3D).render_priority = 3
	if how[0] != "spike":
		piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	piece.set_meta(&"piece", how)
	add_child(piece)
	if how[0] == "gloom":
		piece.create_tween().tween_property(piece.material_override, "albedo_color:a", 0.5, 1.5)
	return piece


## Server: [number, how it is made, where] of each that stands.
func pack_pieces() -> Array:
	var rows := []
	for child in get_children():
		if child.has_meta(&"piece") and (child as Node3D).visible and not child.is_queued_for_deletion():
			var at := (child as Node3D).transform
			rows.append([hash(child.get_instance_id()), child.get_meta(&"piece"),
					Transform3D(at.basis.x.snappedf(0.01), at.basis.y.snappedf(0.01), at.basis.z.snappedf(0.01), at.origin.snappedf(0.01))])
	return rows
#endregion
