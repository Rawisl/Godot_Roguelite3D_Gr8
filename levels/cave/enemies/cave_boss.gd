extends BossEnemy
## The brain the cave's bosses share. It walks and picks targets as the campaign's bosses do
## (BossEnemy), and while it fights it runs moves of its own, each showing its ground before it
## lands. A boss says which move to make (_pick_move), starts it (_begin), ticks it (_tick_move) and
## cleans up after it (_clear_move).

const Fx := preload("res://levels/cave/enemies/cave_fx.gd")
const Twist := preload("res://levels/cave/enemies/boss_twist.gd")
const BreakFx := preload("res://levels/cave/enemies/break_fx.gd")
## Whoever stages a break for the camera joins this group and takes play(boss); with nobody in it
## the break plays where it is.
const BREAK_STAGE := &"boss_break_stage"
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
## The armour's crack and, later, its burst, still to come.
var _crack_due := false
var _burst_due := false
## Seconds of fight until the burst.
var _burst_left := 0.0
var _break_fx: BreakFx
## A boss that came without armour has no second phase, so its break would never be seen: it goes
## through it at its Enrage instead, for show. Waiting for the running move to end; then the seconds
## of it left.
var _enrage_show_due := false
var _enrage_show_left := 0.0

static var _cave_data_defaults: CaveBossData

## This boss's numbers, from its data (CaveBossData). The defaults when the data is of another kind,
## as in a preview or a test.
func _cave_data() -> CaveBossData:
	if data is CaveBossData:
		return data as CaveBossData
	if _cave_data_defaults == null:
		_cave_data_defaults = CaveBossData.new()
	return _cave_data_defaults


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
	if _enrage_show_due or _enrage_show_left > 0.0:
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
	if move == &"" and current_phase != Enums.BossPhase.TRANSITION and _enrage_show_left <= 0.0 \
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


func _on_died() -> void:
	stop_attack_sequence()
	_rest_body()
	_be_solid()
	_on_boss_gone()
	if not is_dead:
		_sound(&"death")
	super()


func _start_armor_break_transition() -> void:
	if phase_broken:
		return
	super()
	_play_break()
	_crack_due = true
	_burst_due = true
	_burst_left = break_burst_at()
	_stage_break()


## At the end of the frame: the blow that broke it is still being dealt.
func _stage_break() -> void:
	get_tree().call_group_flags(SceneTree.GROUP_CALL_DEFERRED, BREAK_STAGE, &"play", self)


func _on_transition_finished() -> void:
	# A break cut short still ends burst.
	if not is_dead:
		crack_break()
		burst_break()
	super()


func _tick_break(delta: float) -> void:
	crack_break()
	if not _burst_due:
		return
	_burst_left -= delta
	if _burst_left <= 0.0:
		burst_break()


func enter_enrage() -> void:
	var first := not is_enraged and not is_dead
	super()
	if not first or not armorless:
		return
	# Left on the arena while the fight is in the Hazard room, its stand-in there has the show: it only
	# takes on what the break leaves, so the same break is not staged again on the way back.
	if away_in_hazard:
		_burst()
	else:
		_enrage_show_due = true


## Plays the break out for an Enrage: the boss stands where it is, open to blows as ever, and nothing
## about its armour, phase or numbers changes. True while it holds the boss. A hazard or a stun takes
## the boss over, and ends it burst.
func _tick_enrage_show(delta: float, scaled: float) -> bool:
	if is_dead:
		_enrage_show_due = false
		_enrage_show_left = 0.0
		return false
	var taken := hazard_hold or hazard_stun_left > 0.0 or away_in_hazard
	if _enrage_show_due:
		# The move it is in lands first.
		if taken or move != &"":
			return false
		_enrage_show_due = false
		var boss_data := data as BossData
		_enrage_show_left = boss_data.transition_duration if boss_data != null else 2.5
		_play_break()
		_crack_due = true
		_burst_due = true
		_burst_left = break_burst_at()
		_stage_break()
	_enrage_show_left = 0.0 if taken else _enrage_show_left - scaled
	if _enrage_show_left <= 0.0:
		crack_break()
		burst_break()
		if not taken:
			_play_locomotion_anim()
		return false
	velocity = Vector3.ZERO
	_update_hurt_parts()
	_tick_status(delta)
	_tick_break(scaled)
	_let_dodge_through()
	_pose_body(scaled)
	return true


## The blow that empties the armour: its sound, and the gathering that leads to the burst. Once a
## break.
func crack_break() -> void:
	if not _crack_due or not is_inside_tree():
		return
	_crack_due = false
	_sound(StringName("break_charge_%s" % break_style()))
	EventBus.screen_shake_requested.emit(0.25, &"cave_enemy")
	_break_fx = BREAK_LOOKS.get(break_style(), BREAK_LOOKS[&"golem"]).new()
	_break_fx.setup(self, break_style())
	get_parent().add_child(_break_fx)
	# Under the effect, so whatever keeps that running keeps the flash running too.
	Fx.flash(_break_fx, global_position + Vector3.UP * 2.3 * _size(), Color.WHITE, 3.0 * _size(), 0.18)


## The armour bursts off, as the boss comes up out of its break. Once a break.
func burst_break() -> void:
	if not _burst_due or not is_inside_tree():
		return
	_burst_due = false
	_sound(StringName("break_%s" % break_style()))
	if is_instance_valid(_break_fx):
		_break_fx.burst()
	EventBus.screen_shake_requested.emit(0.6, &"cave_enemy")
	_burst()


## Whether the armour has cracked and not yet burst.
func is_burst_due() -> bool:
	return _burst_due


## Seconds into its break clip at which the armour bursts.
func break_burst_at() -> float:
	return 0.0


## How far its break clip is on the way to the burst, 0 to 1.
func break_progress() -> float:
	if anim_player == null or not String(anim_player.current_animation).ends_with("/Break"):
		return 1.0
	return clampf(anim_player.current_animation_position / maxf(break_burst_at(), 0.01), 0.0, 1.0)


## The effect of the break under way; null before the armour cracks and once it has played out.
func break_effect() -> Node3D:
	return _break_fx if is_instance_valid(_break_fx) else null


## Which break it has: its effect, colour and sounds.
func break_style() -> StringName:
	return &"golem"


# For a cutscene, which runs while the battle, and so the easing in _pose_body, stands still.

## Stands the body straight and faces it to yaw, look and all, at once.
func snap_pose(yaw: float) -> void:
	_rest_body()
	rotation.y = yaw
	_shown_yaw = yaw
	_last_yaw = yaw
	var look := get_node_or_null(^"Model/Look") as Node3D
	if look != null:
		look.rotation.y = 0.0
	if _twist != null:
		_twist.lead = 0.0


## What is left of the armour break takes no more than seconds.
func end_break_within(seconds: float) -> void:
	_transition_timer = minf(_transition_timer, seconds)
	_enrage_show_left = minf(_enrage_show_left, seconds)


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

