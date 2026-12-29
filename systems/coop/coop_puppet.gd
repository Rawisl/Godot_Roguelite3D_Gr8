class_name CoopPuppet
extends Node
## Runs a client's copy of a unit that lives on the server: a real Enemy scene whose own thinking is
## off. Its place, clip, HP and status come from the server's snapshots, shown a little late. What the local
## commander does to it is sent on; a hit is shown at once with the damage it is expected to do. Only the
## server slows, stuns or kills it.

## Seconds after a hit during which snapshots, which are older, may not raise the HP again.
const HOLD_HP := 0.5
const CLIP_BLEND := 0.1
## A clip this far from where the server has it, as a share of its length, is moved there.
const PHASE_SLACK := 0.2
## Metres a second a demon's model walks at most: a leap or a jump of the line is no walk.
const WALK_MAX := 12.0
## Effects a boss shrugs off.
const HOLDS_OF_REGULARS: Array[CoopProtocol.Effect] = [CoopProtocol.Effect.SLOW, CoopProtocol.Effect.STUN, CoopProtocol.Effect.FREEZE,
	CoopProtocol.Effect.PUSH, CoopProtocol.Effect.SLIDE, CoopProtocol.Effect.PULL, CoopProtocol.Effect.KNOCK, CoopProtocol.Effect.LAUNCH,
	CoopProtocol.Effect.HEAL_CUT, CoopProtocol.Effect.LUNGE, CoopProtocol.Effect.FREEZE_ANEW]
## Seconds between two words of something that holds on to a unit every tick: a whirlwind, a seal on its healing.
const HOLD_EVERY := 0.1
const SEAL_EVERY := 0.4
## Seconds after it came out before the copy trusts that a unit has no dark shell: both put theirs on a little later.
const SHELL_WAIT := 1.0
## Metres up a unit somebody else threw is shown to fly.
const THROWN_UP := 1.6
const CHAIN := "res://levels/cave/enemies/chain_fx.gd"

var id := 0
var enemy: Enemy
var link: Node
var _clips: PackedStringArray = []
var _hold_left := 0.0
var _taunt_left := 0.0
## Seconds until it can be stunned again, as far as this player's own stuns go.
var _stun_rest := 0.0
var _status := 0
## What a whirlwind has dragged it since the last word, and seconds until the next.
var _dragged := Vector3.ZERO
var _drag_left := 0.0
var _seal_left := 0.0
var _shown_for := 0.0
## Speed of the clip as last set here.
var _clip_speed := 1.0
## How the server holds the model of a boss: from where and to where it goes now, [turn, place], and how far it is.
var _pose_from := []
var _pose_to := []
var _pose_age := 0.0
var _links: Array[Node] = []
var _chain_ends: Array[Array] = []
var _chain_age := 0.0
## What the moves of a boss have set up about it: number -> [node, from, to].
var _pieces: Dictionary[int, Array] = {}
var _pieces_age := 0.0


func setup(p_enemy: Enemy, p_id: int, p_link: Node) -> void:
	enemy = p_enemy
	id = p_id
	link = p_link
	name = "CoopPuppet"
	enemy.add_child(self)
	enemy.net_link = self
	enemy.set_physics_process(false)
	enemy.spawn_grace = false
	enemy.is_in_spawn_zone = false
	enemy.current_state = Enums.EnemyState.ADVANCE
	enemy.nav.avoidance_enabled = false
	# A hit shown early never empties the bar: the death comes from the server.
	enemy.health.min_hp = 1
	if enemy.has_method(&"make_all_clips"):
		enemy.call(&"make_all_clips")
	_clips = clip_names(enemy.anim_player)


## Both sides build the same list from the same scene, so a clip travels as its place in it.
static func clip_names(player: AnimationPlayer) -> PackedStringArray:
	var names := player.get_animation_list() if player != null else PackedStringArray()
	names.sort()
	return names


func _physics_process(delta: float) -> void:
	_hold_left = maxf(0.0, _hold_left - delta)
	_stun_rest = maxf(0.0, _stun_rest - delta)
	_seal_left = maxf(0.0, _seal_left - delta)
	enemy._tick_aloft(delta)
	_shown_for += delta
	_move_body(delta)
	if enemy.has_method(&"roll_along"):
		enemy.call(&"roll_along", delta)
	if enemy is DemonBoss and (enemy as DemonBoss).move != null:
		(enemy as DemonBoss).move_time += delta
	if _taunt_left > 0.0:
		_taunt_left -= delta
		if _taunt_left <= 0.0:
			enemy.taunted_by_player = false
			enemy.taunt_anchor = null


## Puts the unit where it was at the shown moment.
func show(pos: Vector3, yaw: float, state: Dictionary) -> void:
	var before := enemy.global_position
	enemy.global_position = pos
	enemy.rotation.y = yaw
	if enemy is DemonBoss:
		var boss := enemy as DemonBoss
		# The body stays on the ground, where the sword reaches it; the model alone flies.
		boss.lift = maxf(0.0, pos.y)
		boss.global_position.y = 0.0
		boss.pose_wind = state["phase"]
		boss.pose_blow = state["speed"]
		_walk(before)
	elif enemy is DemonEnemy:
		_show_act(enemy as DemonEnemy, state["clip"], state["phase"])
		_walk(before)
	else:
		show_clip(enemy.anim_player, _clips, state["clip"], state["phase"])
		_show_clip_speed(state["speed"])
	if int(state["status"]) != _status:
		_show_status(state["status"])
	if enemy.health.shell > 0 and int(state["status"]) & CoopProtocol.UNIT_SHELLED == 0 and _shown_for > SHELL_WAIT:
		enemy.health.break_shell()
	var wanted := maxi(1, roundi(float(state["hp"]) * enemy.health.max_hp))
	if wanted != enemy.health.hp and (_hold_left <= 0.0 or wanted < enemy.health.hp):
		enemy.health.restore_state(wanted, enemy.health.max_hp, 0.0)


## A demon has no clips: its model walks by the unit's speed over the ground...
func _walk(from: Vector3) -> void:
	var delta := get_physics_process_delta_time()
	var way := (enemy.global_position - from) / maxf(delta, 0.001)
	way.y = 0.0
	enemy.velocity = enemy.velocity.lerp(way.limit_length(WALK_MAX), 0.25)


## ...and strikes by the clocks of its blow, its channel and its swing.
func _show_act(demon: DemonEnemy, act: int, share: float) -> void:
	demon.blow_left = (1.0 - share) * maxf(demon.demon().blow_windup, 0.01) if act == CoopProtocol.Act.BLOW else -1.0
	if act == CoopProtocol.Act.CAST:
		if not demon.is_casting():
			demon.show_cast()
		demon.cast_left = (1.0 - share) * maxf(demon.demon().cast_time, 0.01)
		demon._cast_bar.show_progress(share)
	elif demon.is_casting():
		demon._close_cast()
	demon.current_state = Enums.EnemyState.ATTACK if act == CoopProtocol.Act.SWING else Enums.EnemyState.ADVANCE
	demon.is_attacking_active = false
	demon.attack_windup_timer = share * demon._get_attack_windup() if act == CoopProtocol.Act.SWING else 0.0


## What a demon boss is at now, as its model asks for it.
func act(pose: StringName, move_id: StringName, stage: int) -> void:
	var boss := enemy as DemonBoss
	if boss == null:
		return
	boss.pose = pose
	var move := boss.boss().find_move(move_id) if move_id != &"" else null
	if move != boss.move:
		boss.move = move
		boss.move_time = 0.0
		if move != null:
			boss.move_started.emit(move_id)
	if stage != boss.stage:
		boss.stage = stage
		boss.stage_changed.emit(stage)


## A boss that whirls, leans, leaps or dives does so with its model alone (CoopServer._tell_bodies).
func pose(turn: Vector3, place: Vector3, is_seen: bool) -> void:
	var model := enemy.get_node_or_null(^"Model") as Node3D
	if model == null or enemy.is_dead:
		return
	model.visible = is_seen
	_pose_from = [model.rotation, model.position]
	_pose_to = [turn, place]
	_pose_age = 0.0


## The chains it throws: [from, to, whether a hook hangs on it, the glow of an anchor] each.
func chain(told: Array) -> void:
	if told.size() != _links.size():
		for each in _links:
			each.queue_free()
		_links.clear()
		_chain_ends.clear()
		for row: Array in told:
			var node: Node = (load(CHAIN) as GDScript).new()
			node.set(&"with_hook", row[2])
			if row[3] != Color.TRANSPARENT:
				node.call(&"wear_anchor", row[3])
			enemy.add_child(node)
			_links.append(node)
			_chain_ends.append([row[0], row[1], row[0], row[1]])
	for i in told.size():
		_chain_ends[i] = [_chain_ends[i][2], _chain_ends[i][3], told[i][0], told[i][1]]
	_chain_age = 0.0


## What the moves of a boss have set up about it, [number, how it is made, where] each (CaveBoss.pack_pieces).
func set_up(told: Array) -> void:
	var gone := _pieces.keys()
	for row: Array in told:
		gone.erase(row[0])
		if _pieces.has(row[0]):
			_pieces[row[0]] = [_pieces[row[0]][0], _pieces[row[0]][2], row[2]]
			continue
		var piece := enemy.call(&"set_up", row[1]) as Node3D
		if piece != null:
			piece.transform = row[2]
			_pieces[row[0]] = [piece, row[2], row[2]]
	for number: int in gone:
		(_pieces[number][0] as Node).queue_free()
		_pieces.erase(number)
	_pieces_age = 0.0


func _move_body(delta: float) -> void:
	if enemy.is_dead and not _pieces.is_empty():
		set_up([])
	if not _pieces.is_empty() and _pieces_age < 1.0:
		_pieces_age = minf(_pieces_age + delta / BulwarkShow.STEP, 1.0)
		for row: Array in _pieces.values():
			(row[0] as Node3D).transform = (row[1] as Transform3D).interpolate_with(row[2], _pieces_age)
	if enemy.is_dead:
		if not _links.is_empty():
			chain([])
		return
	if not _pose_to.is_empty() and _pose_age < 1.0:
		_pose_age = minf(_pose_age + delta / BulwarkShow.STEP, 1.0)
		var model := enemy.get_node(^"Model") as Node3D
		var from: Vector3 = _pose_from[0]
		var to: Vector3 = _pose_to[0]
		model.rotation = Vector3(lerp_angle(from.x, to.x, _pose_age), lerp_angle(from.y, to.y, _pose_age), lerp_angle(from.z, to.z, _pose_age))
		model.position = (_pose_from[1] as Vector3).lerp(_pose_to[1], _pose_age)
	if not _links.is_empty() and _chain_age < 1.0:
		_chain_age = minf(_chain_age + delta / BulwarkShow.STEP, 1.0)
		for i in _links.size():
			var row := _chain_ends[i]
			_links[i].call(&"span", (row[0] as Vector3).lerp(row[2], _chain_age), (row[1] as Vector3).lerp(row[3], _chain_age))


## What else the server says of a unit with a state of its own (its pack()): the dragon's shapes, a wagon's load.
func follow(state: Array) -> void:
	enemy.call(&"follow", state)
	_clips = clip_names(enemy.anim_player)


## The server holds a clip still at speed 0, as in the wind-up of a dash. A clip that stands still without that is
## the pause of a hit (HitReactionManager), which ends by itself.
func _show_clip_speed(speed: float) -> void:
	var player := enemy.anim_player
	if player == null or (player.speed_scale == 0.0 and _clip_speed != 0.0 and speed != 0.0):
		return
	player.speed_scale = speed
	_clip_speed = speed


## Sets the fields the effects, the bars and the damage numbers read, without the clocks behind them:
## those run on the server.
func _show_status(status: int) -> void:
	var changed := status ^ _status
	_status = status
	enemy.spawn_grace = status & CoopProtocol.UNIT_GUARDED != 0
	enemy.burn_timer = 1.0 if status & CoopProtocol.UNIT_BURNING else 0.0
	enemy.wound_timer = 1.0 if status & CoopProtocol.UNIT_WOUNDED else 0.0
	if status & CoopProtocol.UNIT_SLOWED:
		enemy._slows[&"coop"] = {"pct": 0.01, "left": 1.0}
	else:
		enemy._slows.clear()
	if changed & CoopProtocol.UNIT_FROZEN:
		enemy.frozen_timer = 1.0 if status & CoopProtocol.UNIT_FROZEN else 0.0
		enemy._set_frozen_look(enemy.frozen_timer > 0.0)
	if changed & CoopProtocol.UNIT_STUNNED:
		if status & CoopProtocol.UNIT_STUNNED:
			enemy._show_stun_halo(1.0)
		else:
			enemy._hide_stun_halo()
	if changed & CoopProtocol.UNIT_POISE_BROKEN:
		enemy.poise_break_timer = 1.0 if status & CoopProtocol.UNIT_POISE_BROKEN else 0.0
		enemy._markers.set_poise_broken(enemy.poise_break_timer > 0.0)
	if changed & status & CoopProtocol.UNIT_ALOFT and not enemy.is_thrown_up():
		enemy.fly_up(THROWN_UP)
	if changed & CoopProtocol.UNIT_WARDED:
		enemy.has_ward = status & CoopProtocol.UNIT_WARDED != 0
		if enemy.has_ward:
			CoopScenery.WardBubble.put_on(enemy)
		enemy.ward_changed.emit(enemy.has_ward)


## What a unit on the server shows, for its snapshot.
static func status_of(unit: Enemy) -> int:
	var guarded := unit.spawn_grace or unit.is_reviving or unit.is_invulnerable()
	return int(not unit._slows.is_empty()) * CoopProtocol.UNIT_SLOWED | int(unit.burn_timer > 0.0) * CoopProtocol.UNIT_BURNING \
			| int(unit.frozen_timer > 0.0) * CoopProtocol.UNIT_FROZEN | int(unit.is_long_stunned()) * CoopProtocol.UNIT_STUNNED \
			| int(unit.is_poise_broken()) * CoopProtocol.UNIT_POISE_BROKEN | int(unit.wound_timer > 0.0) * CoopProtocol.UNIT_WOUNDED \
			| int(guarded) * CoopProtocol.UNIT_GUARDED | int(unit.has_ward) * CoopProtocol.UNIT_WARDED \
			| int(unit.is_lunging()) * CoopProtocol.UNIT_LUNGING | int(unit.is_channeling()) * CoopProtocol.UNIT_CHANNELING \
			| int(unit.is_thrown_up()) * CoopProtocol.UNIT_ALOFT | int(unit.health.shell > 0) * CoopProtocol.UNIT_SHELLED


static func show_clip(player: AnimationPlayer, names: PackedStringArray, index: int, phase: float) -> void:
	if player == null or index >= names.size():
		return
	var clip := names[index]
	var length := player.get_animation(clip).length
	var fresh := String(player.assigned_animation) != clip
	if fresh or (phase < 0.99 and not player.is_playing()):
		player.play(clip, CLIP_BLEND)
		if fresh and phase > PHASE_SLACK:
			player.seek(phase * length)
	if not player.is_playing() or length <= 0.0:
		return
	var off := absf(player.current_animation_position / length - phase)
	# The end of a loop is next to its start.
	if player.get_animation(clip).loop_mode != Animation.LOOP_NONE:
		off = minf(off, 1.0 - off)
	if off > PHASE_SLACK:
		player.seek(phase * length)


## Sends the hit on and shows it. Returns the damage expected.
func send_hit(info: DamageInfo) -> int:
	# A skill of the other player, played here for its looks: it goes on as if it had hit.
	if SkillActor.current != null:
		return DamageCalc.resolve(info, enemy) if info != null and not enemy.is_dead and not enemy.spawn_grace else 0
	# A tower's shot here is only for show: the server's own tower does the damage.
	if info == null or enemy.is_dead or enemy.spawn_grace:
		return 0
	# What a unit that fights for this player does counts as the player's.
	info.hit_by_commander = info.hit_by_commander or BattleSide.is_ally(info.source)
	if not info.is_from_commander() or DamageCalc.resolve(info, enemy) <= 0:
		return 0
	link.call(&"send_hit", id, info)
	_hold_left = HOLD_HP
	enemy.remember_blow(info)
	var shown := enemy.health.take_damage(info)
	enemy._notify_weapon_hit(info, shown)
	return shown


## Damage from elsewhere, as the server took it off: the number, the bar, the flash. The HP itself comes with the
## snapshots.
func show_hit(row: Dictionary, by: Node3D) -> void:
	if enemy.is_dead:
		return
	var flags: int = row["flags"]
	var info := DamageInfo.new(row["amount"], row["damage_type"], by)
	info.hit_direction = Vector3(sin(row["yaw"]), 0.0, cos(row["yaw"]))
	CoopProtocol.set_flags(info, flags)
	info.resist = 0.5 if flags & CoopProtocol.HIT_RESISTED != 0 else 1.0
	enemy.remember_blow(info)
	enemy.health.damaged.emit(row["amount"], info)


## Returns whether the server is expected to let it through.
func send_effect(what: CoopProtocol.Effect, x: float, y: float, way := Vector3.ZERO, damage_type := -1, source := &"") -> bool:
	if enemy.is_dead or enemy.spawn_grace or SkillActor.current != null:
		return false
	if what in HOLDS_OF_REGULARS and enemy.is_boss():
		return false
	if what == CoopProtocol.Effect.STUN or what == CoopProtocol.Effect.FREEZE:
		if _stun_rest > 0.0:
			return false
		_stun_rest = minf(x, GameConfig.enemy_stun_max_time) + GameConfig.enemy_stun_immunity_time
	elif what == CoopProtocol.Effect.FREEZE_ANEW:
		_stun_rest = minf(x, GameConfig.enemy_stun_max_time) + GameConfig.enemy_stun_immunity_time
	link.call(&"send_effect", CoopProtocol.effect(id, what, x, y, way, damage_type, source))
	return true


## Whether the server has it in the middle of a charge, or of a cast a blow can break off.
func is_lunging() -> bool:
	return _status & CoopProtocol.UNIT_LUNGING != 0


func is_channeling() -> bool:
	return _status & CoopProtocol.UNIT_CHANNELING != 0


## Thrown up by this player: it flies here at once.
func launch(height: float, stun: float, push: Vector3) -> bool:
	if enemy.is_thrown_up():
		_stun_rest = 0.0
	if _stun_rest > 0.0 or not send_effect(CoopProtocol.Effect.LAUNCH, height, stun, push):
		return false
	_stun_rest = minf(stun, GameConfig.enemy_stun_max_time) + GameConfig.enemy_stun_immunity_time
	if not enemy.knockback_immune:
		enemy.fly_up(height)
	return true


## A whirlwind of this player drags it by step, told anew each tick; the server hears of it now and then.
func drag(step: Vector3, height: float, delta: float) -> void:
	_dragged += step
	_drag_left -= delta
	if _drag_left > 0.0:
		return
	send_effect(CoopProtocol.Effect.PULL, HOLD_EVERY, height, _dragged)
	_dragged = Vector3.ZERO
	_drag_left = HOLD_EVERY


## Told anew each tick as well.
func seal_healing(pct: float, seconds: float, source: StringName) -> bool:
	if _seal_left > 0.0:
		return true
	if not send_effect(CoopProtocol.Effect.HEAL_CUT, pct, maxf(seconds, SEAL_EVERY * 1.5), Vector3.ZERO, -1, source):
		return false
	_seal_left = SEAL_EVERY
	return true


## by: the commander, or the decoy of the Mirror Fox, which the server knows by its place only.
func send_taunt(by: Node3D, seconds: float) -> void:
	if SkillActor.current != null or not is_instance_valid(by):
		return
	var is_lure := not by.is_in_group(Heroes.GROUP)
	# A decoy takes over a unit that this player has cried at.
	if _taunt_left > 0.0 and (not is_lure or enemy.taunt_anchor == by):
		return
	if is_lure and by.has_method(&"time_left"):
		seconds = minf(seconds, by.call(&"time_left"))
	# Battle Cry asks every frame until this is set.
	enemy.taunted_by_player = true
	enemy.taunt_anchor = by if is_lure else null
	_taunt_left = seconds
	link.call(&"send_taunt", id, seconds, by.global_position if is_lure else null)


## The server says it is dead: falls, goes and pays this player what the kill pays in a normal run.
## how is an Enemy.killer_source; by_hero: a player had hit it.
func die(how: StringName, by_ally: bool, by_hero: bool) -> void:
	if enemy.is_dead:
		return
	enemy.killer_source = how
	enemy.killed_by_ally = by_ally
	enemy.hit_by_commander = by_hero
	if how != &"OTHER" and enemy.last_blow() != null:
		EventBus.enemy_slain.emit(enemy, enemy.last_blow())
	if how == &"OTHER":
		enemy._emit_died_without_reward()
	elif enemy.data != null:
		enemy._grant_kill_rewards()
	enemy.is_dead = true
	enemy.health.min_hp = 0
	enemy.health.hp = 0
	enemy.remove_from_group(&"enemy")
	enemy.collision_layer = 0
	enemy.collision_mask = 0
	for shape in enemy._hurt_shapes:
		shape.set_deferred(&"disabled", true)
	enemy._markers.refresh()
	enemy.change_state(Enums.EnemyState.DEAD)
	# A machine or a rock has no clip to fall by.
	if enemy.has_method(&"fall_here"):
		enemy.call(&"fall_here")
