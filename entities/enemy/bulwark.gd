class_name Bulwark
extends StagedBoss
# TODO(Ender-Via): move the structure pick into BulwarkBrain as a scored action so _find_best_target only reads the result and no longer changes push state or uses the AI roll.

const WALK_ANIM_BASE_SPEED: float = 1.42
const BreakClips := preload("res://entities/enemy/cutscene/break_clips.gd")
## Each style's own armour break (clip and effect), in the order of Style.
const BREAKS := [preload("res://entities/enemy/cutscene/gatebreaker_break.gd"),
		preload("res://entities/enemy/cutscene/iron_wall_break.gd"),
		preload("res://entities/enemy/cutscene/butcher_break.gd")]
const STRIKE_FX := preload("res://art/vfx/bulwark_strike_fx.gd")
var _strike_fx: STRIKE_FX
## A co-op player's copy only.
var _show: BulwarkShow

var stomp_damage: int:
	get:
		var boss_data := data as BossData
		return boss_data.stomp_damage if boss_data != null else 45

var effective_stomp_damage: int:
	get:
		return _scale_attack_damage(stomp_damage)

var stomp_radius: float:
	get:
		var boss_data := data as BossData
		return boss_data.stomp_radius if boss_data != null else 3.0

var stomp_knockback: float:
	get:
		var boss_data := data as BossData
		return boss_data.stomp_knockback if boss_data != null else 3.0

var stomp_stun_duration: float:
	get:
		var boss_data := data as BossData
		return boss_data.stomp_stun_duration if boss_data != null else 0.0

signal attack_step_started(attack_id: int, step_name: StringName, clip: StringName, duration: float)
signal attack_sequence_finished(attack_id: int)
## A hitbox of an attack step resolved; targets holds every node it damaged (empty on a whiff).
signal attack_hit(attack_id: int, step_name: StringName, targets: Array)

const COMBO_SLAM_ID: int = 6
const TRIPLE_STOMP_ID: int = 7
const NORMAL_ATTACK_ID: int = 11

## Turning more than this between moves, the boss walks slowly while it turns.
const TURN_WALK_MIN_DEG: float = 15.0
## Walking speed while turning between moves, as a share of its move speed.
const TURN_WALK_SPEED_MULT: float = 0.35
## How often a boss that is turning to face its target checks again whether it can attack.
const TURN_RECHECK_TIME: float = 0.1
## Facing a structure this closely, the boss stomps even if the ring would miss, so it never turns forever.
const STRUCTURE_FACE_TOLERANCE_DEG: float = 10.0
## Actions the utility AI can pick (see BulwarkBrain).
const MOVE_STOMP: StringName = &"stomp"
const MOVE_NORMAL: StringName = &"normal"
const MOVE_COMBO: StringName = &"combo"
const MOVE_TRIPLE: StringName = &"triple"
const MOVE_CHASE: StringName = &"chase"
const MOVE_FACE: StringName = &"face"
const MOVE_PUSH: StringName = &"push"
const MOVE_AROUND: StringName = &"around"
## Used only when the model has no slam clip (tests without the animation library).
const SLAM_CLIP_FALLBACK_LENGTH: float = 2.83
const CLIP_SLASH_1H: StringName = &"melee/Melee_1H_Slash"
const CLIP_STAB_1H: StringName = &"melee/Melee_1H_Stab"
const CLIP_SLAM_2H: StringName = &"melee/Melee_2H_Slam"
const CLIP_IDLE: StringName = &"general/Idle_A"
## Clip second of the slam where the mace is back in the guard pose: the single stomp blends to
## Idle from here, so the next stomp always starts the clip from its wind-up.
const STOMP_CLIP_RECOVERED: float = 2.37
const STOMP_RECOVER_BLEND: float = 0.15
## Clip second of the slam where the mace hits the ground.
const STOMP_CLIP_IMPACT: float = 0.97
const SLAM_TRAIL_START := 0.8

enum ComboStep { NONE = -1, SLASH = 0, STAB = 1, SLAM = 2 }

## Its three arms, met in this order, one each time, and at random past victory_wave: a hammer with
## stakes (BulwarkStakes), a mace with a shield, a great axe.
enum Style { MACE, SHIELD, BUTCHER }
const MOVE_BASH: StringName = &"bash"
const MOVE_CHARGE: StringName = &"charge"
## The shield's dash and its stand behind the raised shield, the axe's whirl and its throw.
const MOVE_RUSH: StringName = &"rush"
const MOVE_SPIN: StringName = &"spin"
const MOVE_THROW: StringName = &"throw"
const BASH_ID: int = 16
const CHARGE_ID: int = 17
const RUSH_ID: int = 18
const SPIN_ID: int = 20
const THROW_ID: int = 21
## Clip second of the slash with the arm stretched out: the pose the whirl holds.
const SPIN_POSE_TIME := 0.6
## Clip second at which the axe leaves the hand, and the height it flies at.
const THROW_CLIP_RELEASE := 0.55
const AXE_FLY_HEIGHT := 1.1
const AXE_SPIN_SPEED := 18.0
const RUSH_CLIP_SPEED := 2.4
const CLIP_BLOCKING: StringName = &"melee/Melee_Blocking"
const CLIP_BLOCK_HIT: StringName = &"melee/Melee_Block_Hit"
const CLIP_BLOCK_ATTACK: StringName = &"melee/Melee_Block_Attack"
const CLIP_PUNCH: StringName = &"melee/Melee_Unarmed_Punch"
const CLIP_KICK: StringName = &"melee/Melee_Unarmed_Kick"
const CLIP_SMASH: StringName = &"melee/Melee_Unarmed_Smash"
const CLIP_CHARGE_RUN: StringName = &"move/Running_A"
const CLIP_CHARGE_SLASHES: StringName = &"melee/Melee_Dualwield_SlashCombo"
## Clip seconds at which each of those strikes lands: its speed is set so that moment falls on the
## hit time of the step it stands in for.
const BASH_CLIP_IMPACT := 0.36
const PUNCH_CLIP_IMPACT := 0.6
const KICK_CLIP_IMPACT := 0.78
const SMASH_CLIP_IMPACT := 0.93
const CHARGE_SLASH_TIMES: Array[float] = [0.6, 1.02]
const CHARGE_SLASH_LENGTH := 1.6
const BLOCK_SOUND_GAP := 0.12

## A preview or a test sets the style before the boss enters the tree; -1 picks it by the wave.
var forced_style: int = -1
var style: Style = Style.MACE
var _gear: BulwarkGear
var _gear_broken := false
var _blocked_hits := 0
var _block_memory_left := 0.0
var _block_sound_left := 0.0
var _bash_pending := false
var bash_cooldown_left: float = 0.0
var charge_cooldown_left: float = 0.0
var rush_cooldown_left: float = 0.0
var spin_cooldown_left: float = 0.0
var throw_cooldown_left: float = 0.0
## Front attacks since the last whirl.
var _melee_since_spin := 0
## The last of charge and throw, so the two take turns.
var _last_ranged: StringName = &""
## The Gatebreaker's stakes and what he does with them.
var _stakes := BulwarkStakes.new(self)
var _march := BulwarkMarch.new(self)
var _rally := BulwarkRally.new(self)
var _gore := BulwarkGore.new(self)
var _tremor := BulwarkTremor.new(self)
var _spin_center := Vector3.INF
var _model_yaw := NAN
var _axe_from := Vector3.ZERO
var _axe_to := Vector3.ZERO
var _axe_at := Vector3.ZERO
## The style move that is running (one of the MOVE_ names above), empty when none.
var _special: StringName = &""
var _special_time: float = 0.0
var _special_hits_done := 0
var _special_from_ai := false
var _special_forward := Vector3.ZERO
var _special_shapes: Array[ConvexPolygonShape3D] = []
var _charge_from := Vector3.ZERO
var _charge_to := Vector3.ZERO
var _charge_dash_time := 0.0
var _charge_checked: Array[Node3D] = []
var _charge_stopped := false

var is_in_attack_sequence: bool = false
var current_attack_id: int = 0
var _attack_token: int = 0

## Slash-based sequences (normal attack = slash only, combo = slash -> stab -> slam), ticked on
## game time in _process.
var combo_step: ComboStep = ComboStep.NONE
var _combo_last_step: ComboStep = ComboStep.SLAM
var _combo_attack_id: int = COMBO_SLAM_ID
var _combo_step_time: float = 0.0
var _combo_hit_done: bool = false
var _combo_from_ai: bool = false
## Nodes the current swing window already looked at (each is hurt at most once per window), the
## ones it actually damaged, and whether the window ran a query yet.
var _combo_checked: Array[Node3D] = []
var _combo_hits: Array[Node3D] = []
var _combo_window_ticked: bool = false

## What the swings and the stomps can hurt: structure bodies and the commander's hurt box.
const HIT_MASK: int = HitboxQuery.STRUCTURE_LAYER | HitboxQuery.COMMANDER_HURT_LAYER
## The slash and stab areas, the very shapes the ground telegraph draws (a sector prism and a box),
## and where they were fixed: the boss's origin and facing when the telegraph went out.
var _swing_query := HitboxQuery.new(HIT_MASK)
var _slash_shapes: Array[ConvexPolygonShape3D] = []
var _stab_shape := BoxShape3D.new()
var _swing_origin: Vector3 = Vector3.INF
var _swing_forward: Vector3 = Vector3.ZERO
var _stomp_query := HitboxQuery.new(HIT_MASK, 64)
var _stomp_shape := CylinderShape3D.new()

## Where the stomp being wound up will land, fixed when its telegraph appears so the ring and
## the hit always match. Vector3.INF when no stomp is pending.
var _locked_stomp_center: Vector3 = Vector3.INF
## Walking slowly while turning between moves (see _update_turn_walk).
var _turn_walking: bool = false
## Facing at the start of an ATTACK-state update; NAN outside of it.
var _yaw_during_attack_update: float = NAN
## True from a single stomp's impact until its clip reaches STOMP_CLIP_RECOVERED.
var _stomp_recovering: bool = false
var _model_height: float = -1.0

## Triple stomp chain, ticked on game time in _process. -1 when not running.
var _triple_index: int = -1
var _triple_time: float = 0.0
var _triple_hit_done: bool = false
var _triple_from_ai: bool = false
var triple_stomp_cooldown_left: float = 0.0
## Game seconds until the boss may stomp a commander that keeps out of its slash reach.
var commander_stomp_cooldown_left: float = 0.0
## Hazard stun: the fall clip, the pose it ends in, and the share of the fall played backwards to get up.
const CLIP_STUN_FALL: StringName = &"general/Death_A"
const CLIP_STUN_LIE: StringName = &"general/Death_A_Pose"
const STUN_RISE_SHARE := 0.6
var _stun_getting_up := false

## Last move the boss started (a stomp on a structure counts as MOVE_STOMP).
var last_chosen_move: StringName = &""


## A hit rolled a retaliation stomp that has not started yet.
var _retaliate_pending: bool = false
## True from the wind-up to the impact of a retaliation stomp.
var _retaliating: bool = false
var _last_melee: StringName = &""
var _repeats := 0
var _melee_streak := 0


func take_damage(damage_input: Variant, p_damage_type: Enums.DamageType = Enums.DamageType.PHYSICAL) -> int:
	if net_link != null:
		return net_link.send_hit(damage_input as DamageInfo)
	var info: DamageInfo = damage_input if damage_input is DamageInfo else null
	if is_untouchable() and (info == null or not info.is_true):
		if not is_dead and not spawn_grace and not away_in_hazard:
			_refuse_hit(info)
		return 0
	var blocked := info != null and blocks_hit(info)
	var dealt := super.take_damage(damage_input, p_damage_type)
	if info != null and dealt > 0:
		_march.feed(info)
	if blocked and dealt > 0 and has_shield():
		_on_blocked()
	if info != null and not info.is_dot and _is_commander(info.source):
		_roll_retaliation(info.source as Node3D)
	return dealt


## True while no hit gets through: the whirl. Only true damage (a Hazard pillar, a fall) still does.
func is_untouchable() -> bool:
	return is_spinning()


func is_spinning() -> bool:
	var boss_data := data as BossData
	return _special == MOVE_SPIN and _special_time >= boss_data.spin_windup \
			and _special_time < boss_data.spin_windup + boss_data.spin_duration


## A hit that does nothing: one of the commander's says so.
func _refuse_hit(info: DamageInfo) -> void:
	if info == null or not info.is_from_commander():
		return
	_remember_attacker(info)
	if not info.is_dot:
		EventBus.damage_immune.emit(self, info)


func _roll_retaliation(cmd: Node3D) -> void:
	var boss_data := data as BossData
	if boss_data == null or is_dead or _retaliate_pending or commander_stomp_cooldown_left > 0.0:
		return
	# Only on the way to (or at) a structure: facing the commander it has its normal moves.
	if _is_commander(current_target) or current_state == Enums.EnemyState.FRENZY \
			or current_phase == Enums.BossPhase.TRANSITION:
		return
	if _get_distance_to_target(cmd, global_position) > boss_data.retaliate_stomp_radius:
		return
	_retaliate_pending = randf() < boss_data.retaliate_stomp_chance


## Radius of the single stomp that is winding up.
func _single_stomp_radius() -> float:
	var boss_data := data as BossData
	return boss_data.retaliate_stomp_radius if _retaliating and boss_data != null else stomp_radius


func _ready() -> void:
	super._ready()
	get_model_height()  # measure in the spawn pose, before any swing lifts the arms
	# After the measure: the weapons of a style never move where the stomp lands.
	_gear = BulwarkGear.new(get_node_or_null(^"Model") as Node3D)
	_set_style(_pick_style())


## Co-op: what shows of his moves, told by the server's boss and put on by his copy (BulwarkShow).
func pack() -> Array:
	return BulwarkShow.pack(self)


func follow(state: Array) -> void:
	if _show == null:
		_show = BulwarkShow.new(self)
	_show.follow(state)


func roll_along(delta: float) -> void:
	if _show == null:
		return
	if is_dead:
		_show.clear()
		_show = null
		return
	_show.tick(delta)


## Clips he otherwise makes as he needs them. Both sides of a co-op run make them all at once, for a clip travels by its
## place in the list.
func make_all_clips() -> void:
	if anim_player == null or not anim_player.has_animation(CLIP_IDLE):
		return
	_march._walk_clip()
	BulwarkMarch.reel_clip(anim_player, BulwarkMarch.CLIP_KNEEL, BulwarkMarch.KNEEL_AT, &"daze")
	BulwarkMarch.reel_clip(anim_player, CLIP_IDLE, 0.0, &"reel")
	BulwarkMarch.reel_clip(anim_player, CLIP_IDLE, 0.0, &"pant", BulwarkGore.PANT_SWAY, BulwarkGore.PANT_TIME)
	BulwarkMarch.reel_clip(anim_player, CLIP_SLAM_2H, STOMP_CLIP_IMPACT, &"tug", BulwarkTremor.TUG_SWAY, BulwarkTremor.TUG_TIME)


func _exit_tree() -> void:
	super()
	if _show != null:
		_show.clear()
	# A thrown axe is its parent's child, not its own, and would stay when the boss is freed mid-throw.
	if _gear != null:
		_gear.catch_axe()
	_stakes.clear_field(true)
	_march.cut()
	_rally.cut()
	_gore.cut()
	_tremor.cut()
	if _gear != null:
		_gear.drop_lost_axe()


func apply_wave_scale(hp_mult: float, dmg_mult: float, p_speed_mult: float, wave_num: int = 1, p_scale_config: ScaleConfig = null) -> void:
	super.apply_wave_scale(hp_mult, dmg_mult, p_speed_mult, wave_num, p_scale_config)
	if is_node_ready():
		_set_style(_pick_style())


func _pick_style() -> Style:
	if forced_style >= 0:
		return forced_style as Style
	if practice_boss:
		return Style.MACE
	return BossLooks.BULWARKS.find(BossLooks.of(&"bulwark", spawn_wave)) as Style


func get_name_key() -> String:
	return BossLooks.look_name_key(BossLooks.BULWARKS[style])


func _set_style(value: Style) -> void:
	if _gear == null:
		return
	style = value
	# A boss that never had armour keeps its weapon: there is no break to lose it in.
	_gear_broken = style != Style.MACE and phase_broken and not armorless
	_gear.wear(style)
	_stakes.reset()
	_march.reset()
	_rally.reset()
	_gore.reset()
	_tremor.reset()
	if _gear_broken:
		_gear.break_off(self, true)
	if is_enraged:
		_gear.enrage()


func has_shield() -> bool:
	return style == Style.SHIELD and not _gear_broken


func has_axe() -> bool:
	return style == Style.BUTCHER and not _gear_broken


func is_unarmed() -> bool:
	return style == Style.BUTCHER and _gear_broken


func lost_gate() -> bool:
	return style == Style.SHIELD and _gear_broken


## The weapon is lost for good, and what the boss can do changes at once. keep_in_hand leaves it
## there to be seen until the break throws it off (_burst).
func _break_gear(keep_in_hand: bool = false) -> void:
	if _gear_broken or style == Style.MACE or _gear == null:
		return
	_gear_broken = true
	_bash_pending = false
	_blocked_hits = 0
	# The move that comes with the loss waits a breath from here.
	_gore.reset()
	_tremor.reset()
	if keep_in_hand:
		return
	_gear.break_off(self)
	EventBus.bulwark_sfx.emit(get_instance_id(), &"shield_break" if style == Style.SHIELD else &"axe_throw")


func _show_broken(quiet := false) -> void:
	if _gear_broken or style == Style.MACE or _gear == null:
		return
	_gear_broken = true
	_gear.break_off(self, quiet)


func enter_enrage() -> void:
	super.enter_enrage()
	if is_enraged and _gear != null:
		_gear.enrage()


## The shield stays down while any move runs, so a swing is the moment to hit it from the front.
func is_swinging() -> bool:
	return combo_step != ComboStep.NONE or _triple_index >= 0 or _special != &"" \
			or _locked_stomp_center.is_finite() or _stomp_recovering


## True when the shield takes this hit: a direct hit of the commander from the front, between moves.
func blocks_hit(info: DamageInfo) -> bool:
	var boss_data := data as BossData
	if boss_data == null or info == null or not has_shield() or is_dead or hazard_stun_left > 0.0:
		return false
	if info.is_dot or info.is_true or info.typeless or info.guard_break > 0.0 or not info.is_from_commander() or is_swinging():
		return false
	var from := _get_valid_commander()
	if from == null:
		from = info.source as Node3D
	if from == null:
		return false
	var offset := from.global_position - global_position
	offset.y = 0.0
	return offset.length_squared() < 0.01 \
			or rad_to_deg(_combo_forward().angle_to(offset)) <= boss_data.block_front_arc_deg * 0.5


func get_taken_mult(info: DamageInfo = null) -> float:
	var mult := super.get_taken_mult(info)
	# Towers' shots break on the gate while he marches behind it.
	if info != null and info.typeless and _march.is_guarding():
		_march.take_shot()
		return 0.0
	if info != null and blocks_hit(info):
		mult *= (data as BossData).block_damage_mult
	return mult


func _on_blocked() -> void:
	var boss_data := data as BossData
	_blocked_hits += 1
	_block_memory_left = boss_data.block_memory
	if _block_sound_left <= 0.0:
		_block_sound_left = BLOCK_SOUND_GAP
		EventBus.bulwark_sfx.emit(get_instance_id(), &"block")
	if _blocked_hits >= boss_data.bash_after_blocks and bash_cooldown_left <= 0.0:
		_bash_pending = true
		# Answer as soon as the pause between two moves allows.
		if _is_recovering_between_moves():
			attack_recovery_timer = minf(attack_recovery_timer, 0.05)
	if anim_player != null and anim_player.has_animation(CLIP_BLOCK_HIT) \
			and (anim_player.current_animation == CLIP_BLOCKING or anim_player.current_animation == CLIP_IDLE):
		anim_player.speed_scale = 1.0
		anim_player.play(CLIP_BLOCK_HIT, 0.05)
		anim_player.queue(CLIP_BLOCKING)


## Standing pose between moves: the shield is held up while there is one.
func _idle_clip() -> StringName:
	if has_shield() and anim_player != null and anim_player.has_animation(CLIP_BLOCKING):
		return CLIP_BLOCKING
	return CLIP_IDLE


# The combo runs here rather than in _physics_process so it also plays when a showcase scene
# turns physics off. Delta is game time: scaled by the speed buttons and frozen by Pause.
func _process(delta: float) -> void:
	if triple_stomp_cooldown_left > 0.0:
		triple_stomp_cooldown_left = maxf(0.0, triple_stomp_cooldown_left - delta)
	if commander_stomp_cooldown_left > 0.0:
		commander_stomp_cooldown_left = maxf(0.0, commander_stomp_cooldown_left - delta)
	if push_commit_left > 0.0:
		push_commit_left = maxf(0.0, push_commit_left - delta)
	_update_t_away(delta)
	_block_sound_left = maxf(0.0, _block_sound_left - delta)
	bash_cooldown_left = maxf(0.0, bash_cooldown_left - delta)
	charge_cooldown_left = maxf(0.0, charge_cooldown_left - delta)
	rush_cooldown_left = maxf(0.0, rush_cooldown_left - delta)
	spin_cooldown_left = maxf(0.0, spin_cooldown_left - delta)
	throw_cooldown_left = maxf(0.0, throw_cooldown_left - delta)
	_stakes.cool_down(delta)
	_march.cool_down(delta)
	_rally.cool_down(delta)
	_gore.cool_down(delta)
	_tremor.cool_down(delta)
	_stakes.watch(delta)
	_block_memory_left = maxf(0.0, _block_memory_left - delta)
	if _block_memory_left <= 0.0:
		_blocked_hits = 0
		_bash_pending = false
	if _special != &"":
		_tick_special(delta)
	if combo_step != ComboStep.NONE:
		_tick_combo(delta)
	if _triple_index >= 0:
		_tick_triple_stomp(delta)
	elif combo_step == ComboStep.NONE and _locked_stomp_center.is_finite():
		if anim_player != null and anim_player.current_animation == CLIP_SLAM_2H:
			_trace_slam(anim_player.current_animation_position, _get_attack_windup())
		elif is_instance_valid(_strike_fx) and _strike_fx.kind == STRIKE_FX.Kind.SLAM:
			_strike_fx.queue_free()
			_strike_fx = null
	if _stomp_recovering:
		_tick_stomp_recovery()


## Ends the single stomp's clip once the mace is back up. Without this the clip runs on past the
## next stomp's start, and play() on a clip that is still playing does not restart it.
func _tick_stomp_recovery() -> void:
	if anim_player == null or anim_player.current_animation != CLIP_SLAM_2H:
		_stomp_recovering = false
		return
	if anim_player.current_animation_position >= STOMP_CLIP_RECOVERED:
		_stomp_recovering = false
		anim_player.speed_scale = 1.0
		if anim_player.has_animation(_idle_clip()):
			anim_player.play(_idle_clip(), STOMP_RECOVER_BLEND)


## Returns true when the boss is executing an attack or attack sequence (locked from moving or turning).
func is_in_attack_state() -> bool:
	return current_state == Enums.EnemyState.ATTACK or is_in_attack_sequence or combo_step != ComboStep.NONE or _triple_index >= 0 or _special != &""


func _update_state(delta: float) -> void:
	if is_in_attack_state():
		# Committed to attack / attack sequence: stand still and lock rotation completely.
		velocity.x = 0.0
		velocity.z = 0.0
		if combo_step != ComboStep.NONE or _triple_index >= 0 or _special != &"":
			if current_target == null or not is_instance_valid(current_target) or not _is_target_valid(current_target):
				stop_attack_sequence()
				_retarget_now()
			return
		var yaw_before := rotation.y
		# Enemy's ATTACK state eases toward the target before it starts the next move; the move
		# must be chosen and aimed with the real (locked) facing, see _play_attack_anim.
		_yaw_during_attack_update = yaw_before
		super._update_state(delta)
		_yaw_during_attack_update = NAN
		# Facing is locked from the wind-up to the hit. In the pause after a hit the boss turns
		# toward its target at ai_turn_rate_deg, so it never freezes with the commander behind it.
		rotation.y = yaw_before
		velocity.x = 0.0
		velocity.z = 0.0
		if _is_recovering_between_moves():
			_turn_toward_target(delta)
			_update_turn_walk()
		else:
			_turn_walking = false
		return

	_turn_walking = false
	if current_state in [Enums.EnemyState.ADVANCE, Enums.EnemyState.CHASE, Enums.EnemyState.WAIT] \
			and current_phase != Enums.BossPhase.TRANSITION:
		if _retaliate_pending and not _is_commander(current_target):
			change_state(Enums.EnemyState.ATTACK)
			return
		_think_timer -= delta
		var boss_data := data as BossData
		if boss_data != null and _think_timer <= 0.0:
			_think_timer = boss_data.ai_think_interval
			if _act_while_moving():
				return
	super._update_state(delta)


## The pause between two moves of the ATTACK state: the last move is over and no sequence runs.
## A single stomp counts as over only once the mace is back up, not at its impact: the boss stays
## bent over the mace until then and must not turn.
func _is_recovering_between_moves() -> bool:
	return (current_state == Enums.EnemyState.ATTACK and is_attacking_active and not _stomp_recovering
			and not is_in_attack_sequence and combo_step == ComboStep.NONE and _triple_index < 0 and _special == &"")


## While turning a wide angle between moves the boss walks slowly along its facing instead of
## spinning on the spot. Only once the last move's clip is over (Idle), so no swing is cut short.
func _update_turn_walk() -> void:
	var walk := false
	# Only around the commander: at a structure (and the Fortress's melee point) it turns on the spot.
	if _is_commander(current_target) and anim_player != null:
		var look_dir := _get_attack_point(current_target) - global_position
		look_dir.y = 0.0
		var anim_free := anim_player.current_animation == _idle_clip() or anim_player.current_animation == _walk_clip() 				or not anim_player.is_playing()
		walk = anim_free and look_dir.length_squared() > 0.001 				and absf(rad_to_deg(angle_difference(rotation.y, atan2(look_dir.x, look_dir.z)))) > TURN_WALK_MIN_DEG
	if not walk:
		if _turn_walking:
			_turn_walking = false
			if anim_player != null and anim_player.has_animation(_idle_clip()):
				anim_player.speed_scale = 1.0
				anim_player.play(_idle_clip(), 0.25)
		return
	var base_speed: float = data.move_speed if data != null else 1.6
	var speed := base_speed * speed_multiplier * get_slow_factor() * TURN_WALK_SPEED_MULT * weather_mult(&"enemy_speed_mult")
	var fwd := _combo_forward()
	velocity.x = fwd.x * speed
	velocity.z = fwd.z * speed
	if not _turn_walking:
		_turn_walking = true
		var clip := _walk_clip()
		if anim_player.has_animation(clip):
			anim_player.play(clip, 0.25)
	anim_player.speed_scale = speed / WALK_ANIM_BASE_SPEED


func _walk_clip() -> StringName:
	return data.anim_walk if (data != null and not data.anim_walk.is_empty()) else &"move/Walking_A"


func _get_attack_windup() -> float:
	var boss_data := data as BossData
	return boss_data.stomp_windup if boss_data != null else 1.0


func _play_locomotion_anim() -> void:
	if anim_player == null:
		return
	var walk_clip: StringName = data.anim_walk if (data != null and not data.anim_walk.is_empty()) else &"move/Walking_A"
	if anim_player.has_animation(walk_clip):
		var base_speed: float = data.move_speed if data != null else 1.6
		var target_speed: float = base_speed * speed_multiplier * get_slow_factor() * weather_mult(&"enemy_speed_mult")
		anim_player.speed_scale = target_speed / WALK_ANIM_BASE_SPEED
		anim_player.play(walk_clip)


## Called by the ATTACK state at the start of every swing: this is where the boss picks its move.
func _play_attack_anim() -> void:
	if not is_nan(_yaw_during_attack_update):
		rotation.y = _yaw_during_attack_update
	if _retaliate_pending:
		_retaliate_pending = false
		if not _is_commander(current_target):
			var boss_data := data as BossData
			commander_stomp_cooldown_left = boss_data.commander_stomp_cooldown
			_retaliating = true
			_start_move(MOVE_STOMP)
			return
	var special := _pick_special()
	if special != &"":
		_retarget_commander()
		_start_move(special)
		return
	var action := choose_attack()
	match action:
		MOVE_PUSH:
			if _is_commander(current_target):
				_push_on()
				return
			_attack_structure()
			return
		&"":
			# Nothing scores (no commander to fight, nothing to push on to): a commander target is
			# only waited on; anything else gets the stomp as usual.
			if _is_commander(current_target):
				_wait_and_turn()
			else:
				_attack_structure()
			return
		MOVE_FACE:
			_retarget_commander()
			_wait_and_turn()
			return
		MOVE_CHASE:
			_retarget_commander()
			change_state(Enums.EnemyState.CHASE)
			return
	_retarget_commander()
	_start_move(action)


## Plays one of the commander moves the AI picked.
func _start_move(move: StringName) -> void:
	_turn_walking = false
	last_chosen_move = move
	_count_move(move)
	match move:
		MOVE_BASH:
			_begin_bash(true)
		MOVE_CHARGE:
			_begin_charge(true)
		MOVE_RUSH:
			_begin_rush(true)
		MOVE_SPIN:
			_begin_spin(true)
		MOVE_THROW:
			_begin_throw(true)
		BulwarkStakes.THROW, BulwarkStakes.HAMMER:
			_stakes.begin(move, true)
		BulwarkMarch.MARCH:
			_march.begin(true)
		BulwarkRally.RALLY:
			_rally.begin(true)
		BulwarkGore.GORE:
			_gore.begin(true)
		BulwarkTremor.TREMOR:
			_tremor.begin(true)
		MOVE_TRIPLE:
			play_triple_stomp(true)
		MOVE_COMBO:
			_begin_slash_sequence(COMBO_SLAM_ID, ComboStep.SLAM, true)
		MOVE_NORMAL:
			_begin_slash_sequence(NORMAL_ATTACK_ID, ComboStep.SLASH, true)
		_:
			# The stomp around its own feet is the single stomp, centred and sized like the one that
			# answers a hit from behind.
			if move == MOVE_AROUND:
				_retaliating = true
			if _is_commander(current_target):
				var boss_data := data as BossData
				commander_stomp_cooldown_left = boss_data.commander_stomp_cooldown if boss_data != null else 0.0
			attack_step_started.emit(1, &"STOMP_WINDUP", CLIP_SLAM_2H, _get_attack_windup())
			_play_stomp_anim()


## Remembers the run of moves, for the brain's variety rules.
func _count_move(move: StringName) -> void:
	if move == MOVE_TRIPLE:
		_melee_streak = 0
	elif move == MOVE_NORMAL or move == MOVE_COMBO:
		_melee_streak += 1
		_melee_since_spin += 1
		_repeats = _repeats + 1 if move == _last_melee else 1
		_last_melee = move


## Structures only get the stomp. The boss first turns until the ring would reach the target, so
## a structure beside it is not stomped from the side.
func _attack_structure() -> void:
	if current_target != null and is_instance_valid(current_target) and not _stomp_reaches(current_target):
		_wait_and_turn()
		return
	# At boss_melee_point the wide wall is in reach from almost any facing: turn to the Fortress first.
	if (current_target != null and is_instance_valid(current_target) and current_target.is_in_group(&"fortress")
			and not _faces(current_target)):
		_wait_and_turn()
		return
	_start_move(MOVE_STOMP)


## Hold the ATTACK state without a move; the pause turns the boss (see _update_state), then the
## ATTACK state calls _play_attack_anim again.
func _wait_and_turn() -> void:
	is_attacking_active = true
	attack_windup_timer = 0.0
	attack_recovery_timer = TURN_RECHECK_TIME


## True when a stomp started now lands on the target, or the boss already faces it closely enough.
func _stomp_reaches(target: Node3D) -> bool:
	if _get_distance_to_target(target, get_stomp_center()) <= stomp_radius:
		return true
	var to_target := target.global_position - global_position
	to_target.y = 0.0
	if to_target.length_squared() < 0.01:
		return true
	return rad_to_deg(absf(angle_difference(rotation.y, atan2(to_target.x, to_target.z)))) <= STRUCTURE_FACE_TOLERANCE_DEG


## True when the boss faces the target's centre within STRUCTURE_FACE_TOLERANCE_DEG.
func _faces(target: Node3D) -> bool:
	var to_target := target.global_position - global_position
	to_target.y = 0.0
	if to_target.length_squared() < 0.01:
		return true
	return rad_to_deg(absf(angle_difference(rotation.y, atan2(to_target.x, to_target.z)))) <= STRUCTURE_FACE_TOLERANCE_DEG


## Between moves in CHASE, ADVANCE or WAIT: acts on the AI's pick. True when it changed state.
func _act_while_moving() -> bool:
	if _pick_special() != &"":
		_retarget_commander()
		change_state(Enums.EnemyState.ATTACK)  # picks the same move and starts it
		return true
	var action := choose_attack()
	if action == &"":
		return false
	if action == MOVE_PUSH:
		if _is_commander(current_target):
			_push_on()
			return true
		return false
	var cmd := _get_valid_commander()
	if cmd == null:
		return false
	if action == MOVE_AROUND:
		# Circled or caught from behind on its way: stop and clear the ground around it.
		if current_target != cmd:
			set_target(cmd)
		change_state(Enums.EnemyState.ATTACK)
		return true
	if action == MOVE_STOMP and current_state == Enums.EnemyState.CHASE and current_target == cmd:
		# A commander kiting just out of slash reach stands in the ring: stop and stomp.
		change_state(Enums.EnemyState.ATTACK)
		return true
	if current_target != cmd:
		set_target(cmd)
		if current_state != Enums.EnemyState.CHASE:
			change_state(Enums.EnemyState.CHASE)
		return true
	return false


## Every target pick goes through the AI: the commander while it fights it, otherwise the next
## structure by target_rules (without the PLAYER rule) or the Fortress.
func _find_best_target() -> void:
	if current_state == Enums.EnemyState.FRENZY:
		super._find_best_target()
		return
	var action := choose_attack()
	if BulwarkBrain.is_commander_action(action):
		var cmd := _get_valid_commander()
		if cmd != null:
			set_target(cmd)
			return
	var structure := _find_structure_target()
	if structure != null:
		set_target(structure)
	else:
		_find_default_target()


## A structure blocking the way is stomped as soon as the ring reaches it.
func _break_blocking_structure(obstacle: Node3D) -> void:
	if _get_distance_to_target(obstacle, get_stomp_center()) <= stomp_radius:
		execute_stomp()


## The commander stands in front, inside the slash or inside the ring a stomp would land on.
func _commander_in_reach(cmd: Node3D) -> bool:
	var boss_data := data as BossData
	if boss_data == null or not is_in_front(cmd):
		return false
	if _in_slash_hitbox(cmd, boss_data.combo_slash_range, boss_data.combo_slash_arc_deg):
		return true
	return _get_distance_to_target(cmd, get_stomp_center()) <= stomp_radius


## What the boss knows about the fight right now, for BulwarkBrain.
func build_situation() -> BulwarkBrain.Situation:
	var s := BulwarkBrain.Situation.new()
	var boss_data := data as BossData
	s.hp_fraction = get_hp_fraction()
	s.t_away = t_away
	s.pushing = _pushing
	s.push_committed = push_commit_left > 0.0
	s.has_objective = not in_hazard_trial and _find_structure_target() != null
	var appearance := get_moveset_appearance()
	s.combo_unlocked = boss_data != null and (appearance >= boss_data.combo_unlock_appearance
			or (style == Style.SHIELD and _gear_broken))
	s.triple_unlocked = boss_data != null and appearance >= boss_data.triple_stomp_unlock_appearance
	s.triple_ready = triple_stomp_cooldown_left <= 0.0
	s.commander_stomp_ready = commander_stomp_cooldown_left <= 0.0
	s.last_melee = _last_melee
	s.repeats = _repeats
	s.melee_streak = _melee_streak
	var cmd := _get_valid_commander()
	if cmd == null or boss_data == null or is_dead or spawn_grace:
		return s
	s.engaged = _is_engaged(cmd)
	s.in_front = is_in_front(cmd)
	s.in_slash = _in_slash_hitbox(cmd, boss_data.combo_slash_range, boss_data.combo_slash_arc_deg)
	var center := get_stomp_center()
	# Not one up on the Fortress wall: the boss could stand under it for ever.
	s.near = absf(cmd.global_position.y - global_position.y) < boss_data.special_height_reach \
			and _get_distance_to_target(cmd, global_position) <= boss_data.retaliate_stomp_radius
	s.in_ring = _get_distance_to_target(cmd, center) <= stomp_radius
	s.in_triple_reach = _get_distance_to_target(cmd, center) <= get_triple_stomp_radius(get_triple_stomp_count() - 1)
	return s


## The utility AI's pick right now (see BulwarkBrain). Also remembers the scores for debugging.
func choose_attack() -> StringName:
	var boss_data := data as BossData
	if boss_data == null:
		return MOVE_STOMP
	last_scores = BulwarkBrain.score_all(build_situation(), boss_data)
	last_decision = BulwarkBrain.pick(last_scores, boss_data, _ai_roll)
	if last_decision != &"":
		_pushing = last_decision == MOVE_PUSH
		if not _pushing:
			_left_commander = false
	return last_decision


## Back to the ATTACK state after an AI sequence, as if a swing just landed: wait out the
## recovery, then it checks range again and picks the next move.
func _hand_back_to_attack_state(speed: float, heavy: bool) -> void:
	if current_state != Enums.EnemyState.ATTACK:
		return
	var boss_data := data as BossData
	var recovery := boss_data.heavy_attack_recovery if heavy else boss_data.attack_recovery
	if style == Style.SHIELD and _gear_broken:
		recovery *= boss_data.shield_broken_recovery_mult
	is_attacking_active = true
	attack_windup_timer = 0.0
	attack_recovery_timer = recovery / maxf(0.05, speed)


func _trace_slam(time: float, impact: float) -> void:
	if not _locked_stomp_center.is_finite() or time < SLAM_TRAIL_START or not is_inside_tree():
		return
	if not is_instance_valid(_strike_fx):
		_strike_fx = STRIKE_FX.new()
		add_child(_strike_fx)
		_strike_fx.setup(STRIKE_FX.Kind.SLAM, global_position, _combo_forward(), data, is_enraged, scale.x)
		EventBus.bulwark_sfx.emit(get_instance_id(), &"downswing")
	# Retaliation centres the damage on the boss, but the mace still lands in front.
	var landing := get_stomp_center() if _retaliating else _locked_stomp_center
	var end := clampf(impact, SLAM_TRAIL_START + 0.01, STOMP_CLIP_IMPACT)
	var elapsed := inverse_lerp(SLAM_TRAIL_START, end, time)
	_strike_fx.trace_slam(pow(elapsed, 1.55), landing)


func _play_stomp_anim() -> void:
	_locked_stomp_center = global_position if _retaliating else get_stomp_center()
	_stomp_recovering = false
	send_area_warning(&"stomp", _locked_stomp_center, _single_stomp_radius(), _get_attack_windup())
	if anim_player != null and anim_player.has_animation(CLIP_SLAM_2H):
		anim_player.speed_scale = 1.0
		anim_player.play(CLIP_SLAM_2H, 0.05, 1.0)
		# play() keeps going when the clip is already playing; rewind so every stomp has its wind-up.
		anim_player.seek(0.0, true)


func _execute_attack_action() -> void:
	var center := _locked_stomp_center
	_locked_stomp_center = Vector3.INF
	var radius := _single_stomp_radius()
	_retaliating = false
	attack_hit.emit(1, &"STOMP_SLAM", execute_stomp(radius, -1.0, 1.0, center))
	if anim_player == null or anim_player.current_animation != CLIP_SLAM_2H:
		return
	_stomp_recovering = true
	# Phase 2 and Enrage shorten the interval: speed the mace's return up so it is back in guard,
	# and blended to Idle, before the next stomp starts.
	var recovery_time: float = _get_attack_interval() - _get_attack_windup() - STOMP_RECOVER_BLEND
	var recovery_speed: float = (STOMP_CLIP_RECOVERED - STOMP_CLIP_IMPACT) / maxf(0.1, recovery_time)
	anim_player.speed_scale = maxf(1.0, recovery_speed)


## Executes Attack 1 (Stomp): windup telegraph, slam impact, and recovery.
func play_attack_1() -> void:
	if is_dead or anim_player == null:
		return
	stop_attack_sequence()  # also ends any running tick-driven sequence
	var token := _attack_token
	is_in_attack_sequence = true
	current_attack_id = 1

	attack_step_started.emit(1, &"STOMP_WINDUP", &"melee/Melee_2H_Slam", _get_attack_windup())
	_play_stomp_anim()

	await _game_timer(_get_attack_windup()).timeout
	if token != _attack_token or is_dead:
		return

	attack_step_started.emit(1, &"STOMP_SLAM", &"melee/Melee_2H_Slam", 2.83 - _get_attack_windup())
	_execute_attack_action()

	var remaining: float = maxf(0.1, 2.83 - _get_attack_windup())
	if anim_player != null and anim_player.speed_scale > 0.0:
		remaining /= anim_player.speed_scale
	await _game_timer(remaining).timeout
	if token != _attack_token or is_dead:
		return

	is_in_attack_sequence = false
	current_attack_id = 0
	attack_sequence_finished.emit(1)
	if anim_player != null and anim_player.has_animation(&"general/Idle_A"):
		anim_player.play(&"general/Idle_A", 0.2)


## Executes Attack 2: Triple strike combo preceded by a brief blocking posture.
## 1. Guard posture: Melee_Block (0.45s)
## 2. Strike 1: Melee_1H_Slash (1.57s)
## 3. Strike 2: Melee_1H_Stab (1.40s)
## 4. Strike 3: Melee_2H_Attack (1.33s)
func play_attack_2() -> void:
	if is_dead or anim_player == null:
		return
	stop_attack_sequence()  # also ends any running tick-driven sequence
	var token := _attack_token
	is_in_attack_sequence = true
	current_attack_id = 2

	# Step 1: Pre-attack blocking posture
	attack_step_started.emit(2, &"BLOCK_POSE", &"melee/Melee_Block", 0.45)
	anim_player.speed_scale = 1.0
	anim_player.play(&"melee/Melee_Block", 0.15)
	await _game_timer(0.45).timeout
	if token != _attack_token or is_dead:
		return

	# Step 2: Strike 1 - 1H Slash
	attack_step_started.emit(2, &"SLASH", &"melee/Melee_1H_Slash", 1.57)
	anim_player.play(&"melee/Melee_1H_Slash", 0.1)
	await _game_timer(1.57).timeout
	if token != _attack_token or is_dead:
		return

	# Step 3: Strike 2 - 1H Stab
	attack_step_started.emit(2, &"STAB", &"melee/Melee_1H_Stab", 1.40)
	anim_player.play(&"melee/Melee_1H_Stab", 0.1)
	await _game_timer(1.40).timeout
	if token != _attack_token or is_dead:
		return

	# Step 4: Strike 3 - 2H Attack
	attack_step_started.emit(2, &"2H_ATTACK", &"melee/Melee_2H_Attack", 1.33)
	anim_player.play(&"melee/Melee_2H_Attack", 0.12)
	await _game_timer(1.33).timeout
	if token != _attack_token or is_dead:
		return

	is_in_attack_sequence = false
	current_attack_id = 0
	attack_sequence_finished.emit(2)
	if anim_player != null and anim_player.has_animation(&"general/Idle_A"):
		anim_player.play(&"general/Idle_A", 0.2)


## Executes Attack 3: Two-handed slash combo (Two consecutive heavy 2H swings).
## 1. Strike 1: Melee_2H_Attack (1.33s)
## 2. Strike 2: Melee_2H_Attack (1.33s)
func play_attack_3() -> void:
	if is_dead or anim_player == null:
		return
	stop_attack_sequence()  # also ends any running tick-driven sequence
	var token := _attack_token
	is_in_attack_sequence = true
	current_attack_id = 3

	# Step 1: 2H Slash 1
	attack_step_started.emit(3, &"2H_SLASH_1", &"melee/Melee_2H_Attack", 1.33)
	anim_player.speed_scale = 1.0
	anim_player.play(&"melee/Melee_2H_Attack", 0.1)
	await _game_timer(1.33).timeout
	if token != _attack_token or is_dead:
		return

	# Step 2: 2H Slash 2
	attack_step_started.emit(3, &"2H_SLASH_2", &"melee/Melee_2H_Attack", 1.33)
	anim_player.play(&"melee/Melee_2H_Attack", 0.1)
	await _game_timer(1.33).timeout
	if token != _attack_token or is_dead:
		return

	is_in_attack_sequence = false
	current_attack_id = 0
	attack_sequence_finished.emit(3)
	if anim_player != null and anim_player.has_animation(&"general/Idle_A"):
		anim_player.play(&"general/Idle_A", 0.2)


## Executes Attack 4: Dual-wield slash sequence (Dual slash followed by dual slash combo).
## 1. Strike 1: Melee_Dualwield_Slash (1.03s)
## 2. Strike 2: Melee_Dualwield_SlashCombo (1.60s)
func play_attack_4() -> void:
	if is_dead or anim_player == null:
		return
	stop_attack_sequence()  # also ends any running tick-driven sequence
	var token := _attack_token
	is_in_attack_sequence = true
	current_attack_id = 4

	# Step 1: Dualwield cross slash
	attack_step_started.emit(4, &"DUAL_SLASH", &"melee/Melee_Dualwield_Slash", 1.03)
	anim_player.speed_scale = 1.0
	anim_player.play(&"melee/Melee_Dualwield_Slash", 0.1)
	await _game_timer(1.03).timeout
	if token != _attack_token or is_dead:
		return

	# Step 2: Dualwield slash combo
	attack_step_started.emit(4, &"DUAL_COMBO", &"melee/Melee_Dualwield_SlashCombo", 1.60)
	anim_player.play(&"melee/Melee_Dualwield_SlashCombo", 0.1)
	await _game_timer(1.60).timeout
	if token != _attack_token or is_dead:
		return

	is_in_attack_sequence = false
	current_attack_id = 0
	attack_sequence_finished.emit(4)
	if anim_player != null and anim_player.has_animation(&"general/Idle_A"):
		anim_player.play(&"general/Idle_A", 0.2)


## Executes Attack 5: 1H Slash followed by reverse combo strike.
## 1. Strike 1: Melee_1H_Slash (1.57s)
## 2. Strike 2: Melee_Dualwield_SlashCombo (1.60s)
func play_attack_5() -> void:
	if is_dead or anim_player == null:
		return
	stop_attack_sequence()  # also ends any running tick-driven sequence
	var token := _attack_token
	is_in_attack_sequence = true
	current_attack_id = 5

	# Step 1: 1H Forward Slash
	attack_step_started.emit(5, &"SLASH_1H", &"melee/Melee_1H_Slash", 1.57)
	anim_player.speed_scale = 1.0
	anim_player.play(&"melee/Melee_1H_Slash", 0.1)
	await _game_timer(1.57).timeout
	if token != _attack_token or is_dead:
		return

	# Step 2: Reverse / Off-hand Combo Strike
	attack_step_started.emit(5, &"REVERSE_COMBO", &"melee/Melee_Dualwield_SlashCombo", 1.60)
	anim_player.play(&"melee/Melee_Dualwield_SlashCombo", 0.1)
	await _game_timer(1.60).timeout
	if token != _attack_token or is_dead:
		return

	is_in_attack_sequence = false
	current_attack_id = 0
	attack_sequence_finished.emit(5)
	if anim_player != null and anim_player.has_animation(&"general/Idle_A"):
		anim_player.play(&"general/Idle_A", 0.2)


## Plays the slash -> stab -> slam combo on demand (showcase scenes). In a fight choose_attack()
## decides when it is used.
func play_attack_combo_slam() -> void:
	_begin_slash_sequence(COMBO_SLAM_ID, ComboStep.SLAM, false)


## Plays the one-handed normal attack on demand, with its hitbox.
func play_normal_attack() -> void:
	_begin_slash_sequence(NORMAL_ATTACK_ID, ComboStep.SLASH, false)


## Runs the slash steps from SLASH up to last_step under attack_id.
func _begin_slash_sequence(attack_id: int, last_step: ComboStep, from_ai: bool) -> void:
	if is_dead or not (data is BossData):
		return
	stop_attack_sequence()
	is_in_attack_sequence = true
	current_attack_id = attack_id
	_combo_attack_id = attack_id
	_combo_last_step = last_step
	_combo_from_ai = from_ai
	_enter_combo_step(ComboStep.SLASH)


func _combo_step_duration(step: ComboStep) -> float:
	var boss_data := data as BossData
	match step:
		ComboStep.SLASH:
			return boss_data.combo_slash_duration
		ComboStep.STAB:
			return boss_data.combo_stab_duration
		ComboStep.SLAM:
			return boss_data.combo_slam_duration
	return 0.0


func _combo_step_hit_time(step: ComboStep) -> float:
	var boss_data := data as BossData
	match step:
		ComboStep.SLASH:
			return boss_data.combo_slash_hit_time
		ComboStep.STAB:
			return boss_data.combo_stab_hit_time
		ComboStep.SLAM:
			return boss_data.combo_slam_windup
	return 0.0


func _enter_combo_step(step: ComboStep) -> void:
	var boss_data := data as BossData
	combo_step = step
	_combo_step_time = 0.0
	_combo_hit_done = false
	_combo_window_ticked = false
	_combo_checked.clear()
	_combo_hits.clear()
	var speed := _combo_speed()
	var clip: StringName = CLIP_SLASH_1H
	var step_name: StringName = &"SLASH_1H"
	match step:
		ComboStep.SLASH:
			# The slash and the stab show their hitbox on the ground over the wind-up.
			_lock_swing_area()
			send_swing_warning(&"slash", _swing_origin, _swing_forward,
					boss_data.combo_slash_range, boss_data.combo_slash_arc_deg, 0.0,
					_telegraph_lead(step) / speed)
		ComboStep.STAB:
			clip = CLIP_STAB_1H
			step_name = &"STAB_1H"
			_lock_swing_area()
			send_swing_warning(&"stab", _swing_origin, _swing_forward,
					boss_data.combo_stab_range, 0.0, boss_data.combo_stab_width,
					_telegraph_lead(step) / speed)
		ComboStep.SLAM:
			clip = CLIP_SLAM_2H
			step_name = &"2H_GROUND_SLAM"
			_locked_stomp_center = get_stomp_center()
			send_area_warning(&"stomp", _locked_stomp_center,
					stomp_radius * boss_data.combo_slam_radius_mult, boss_data.combo_slam_windup / speed)
	var rate := 1.0
	if is_unarmed():
		match step:
			ComboStep.SLASH:
				clip = CLIP_PUNCH
				rate = PUNCH_CLIP_IMPACT / maxf(0.1, boss_data.combo_slash_hit_time)
			ComboStep.STAB:
				clip = CLIP_KICK
				rate = KICK_CLIP_IMPACT / maxf(0.1, boss_data.combo_stab_hit_time)
			ComboStep.SLAM:
				clip = CLIP_SMASH
				rate = SMASH_CLIP_IMPACT / maxf(0.1, boss_data.combo_slam_windup)
	attack_step_started.emit(_combo_attack_id, step_name, clip, _combo_step_duration(step) / speed)
	if anim_player != null and anim_player.has_animation(clip):
		anim_player.speed_scale = speed * rate
		anim_player.play(clip, 0.1)


func _tick_combo(delta: float) -> void:
	if is_dead:
		stop_attack_sequence()
		return
	# An AI combo belongs to the ATTACK state; anything that pulls the boss out of it ends the combo.
	if _combo_from_ai and current_state != Enums.EnemyState.ATTACK:
		stop_attack_sequence()
		return

	# Step time advances faster in phase 2 and Enrage, so the data timings stay in clip seconds.
	_combo_step_time += delta * _combo_speed()
	if combo_step == ComboStep.SLAM and not _combo_hit_done:
		_trace_slam(_combo_step_time, _combo_step_hit_time(combo_step))
	var window := _combo_step_window(combo_step)
	if window.y > window.x:
		_tick_hit_window(combo_step, window)
		if combo_step == ComboStep.NONE:
			return  # the hit ended the combo (the boss died or broke its armor)
	elif not _combo_hit_done:
		if _combo_step_time >= _combo_step_hit_time(combo_step):
			_combo_hit_done = true
			_strike_combo_step(combo_step)
			if combo_step == ComboStep.NONE:
				return

	if _combo_step_time >= _combo_step_duration(combo_step):
		if combo_step == _combo_last_step:
			_finish_combo()
		else:
			_enter_combo_step((combo_step + 1) as ComboStep)


## Turns toward target; disabled while attacking as facing and movement are locked during attacks.
func _track_combo_target(_delta: float) -> void:
	# Locked during attack state: do not turn toward target while attacking.
	return


## Clip seconds the ground telegraph of a swing step runs: up to the moment its hit window opens,
## so the area never hurts before the countdown is over.
func _telegraph_lead(step: ComboStep) -> float:
	var window := _combo_step_window(step)
	return window.x if window.y > window.x else _combo_step_hit_time(step)


## Clip seconds in which the drawn area hurts during a swing step; an empty range (the slam)
## means the step hits once at its hit time.
func _combo_step_window(step: ComboStep) -> Vector2:
	var boss_data := data as BossData
	match step:
		ComboStep.SLASH:
			return boss_data.combo_slash_hit_window
		ComboStep.STAB:
			return boss_data.combo_stab_hit_window
	return Vector2.ZERO


func _combo_step_name(step: ComboStep) -> StringName:
	match step:
		ComboStep.SLASH:
			return &"SLASH_1H"
		ComboStep.STAB:
			return &"STAB_1H"
		ComboStep.SLAM:
			return &"2H_GROUND_SLAM"
	return &""


## Asks the physics space what the drawn area touches on every tick inside the window (at least once,
## even when one long frame jumps over it), and closes the window with attack_hit once it passes.
func _tick_hit_window(step: ComboStep, window: Vector2) -> void:
	if _combo_hit_done or _combo_step_time < window.x:
		return
	var inside := _combo_step_time <= window.y
	# Every tick inside the window queries the area swept so far; the tick that passes the window
	# queries the whole arc once more, so the far side is never skipped between two frames.
	_combo_window_ticked = true
	_swing_tick(step)
	if combo_step == ComboStep.NONE:
		return
	if not inside:
		_close_hit_window(step)


func _close_hit_window(step: ComboStep) -> void:
	if is_instance_valid(_strike_fx):
		_strike_fx.release_trail()
		_strike_fx = null
	_combo_hit_done = true
	_swing_origin = Vector3.INF
	attack_hit.emit(_combo_attack_id, _combo_step_name(step), _combo_hits.duplicate())


## One query of the drawn area: every valid node it touches and has not met yet in this window takes
## the step's hit.
func _swing_tick(step: ComboStep) -> void:
	var boss_data := data as BossData
	if _swing_origin.is_finite() and is_inside_tree():
		if not is_instance_valid(_strike_fx):
			_strike_fx = STRIKE_FX.new()
			add_child(_strike_fx)
			var mode := STRIKE_FX.Kind.SWEEP if step == ComboStep.SLASH else STRIKE_FX.Kind.THRUST
			_strike_fx.setup(mode, _swing_origin, _swing_forward, boss_data, is_enraged, scale.x)
			EventBus.bulwark_sfx.emit(get_instance_id(), &"slash" if step == ComboStep.SLASH else &"stab")
		var window := _combo_step_window(step)
		var fraction := inverse_lerp(window.x, window.y, _combo_step_time) if window.y > window.x else 1.0
		_strike_fx.trace(_swing_sweep(step) if step == ComboStep.SLASH else fraction)
	var damage := boss_data.combo_stab_damage
	# Only the slam that ends the combo pushes the commander; the slash and the stab do not.
	var knockback := 0.0
	if step == ComboStep.SLASH:
		damage = boss_data.normal_attack_damage if _combo_attack_id == NORMAL_ATTACK_ID else boss_data.combo_slash_damage
	for tgt in _query_swing(step, _swing_sweep(step)):
		if _combo_checked.has(tgt) or not tgt.has_method(&"take_damage") or not _is_target_valid(tgt):
			continue
		_combo_checked.append(tgt)
		if _apply_combo_hit(tgt, damage, knockback):
			_combo_hits.append(tgt)


## Resolves a step right now. A swing is a whole window in one query of the drawn area;
## the slam is the stomp.
func _strike_combo_step(step: ComboStep) -> void:
	var boss_data := data as BossData
	if step == ComboStep.SLAM:
		var hits := execute_stomp(stomp_radius * boss_data.combo_slam_radius_mult, boss_data.combo_slam_screen_shake,
				boss_data.combo_slam_damage_mult, _locked_stomp_center)
		_locked_stomp_center = Vector3.INF
		attack_hit.emit(_combo_attack_id, _combo_step_name(step), hits)
		return
	_combo_checked.clear()
	_combo_hits.clear()
	_swing_tick(step)
	_close_hit_window(step)


## Fixes the swing area where the boss stands and faces now; the telegraph and every query of the
## hit window use these, so the hit area stays where the red shape was drawn if the boss turns.
func _lock_swing_area() -> void:
	_swing_origin = global_position
	_swing_forward = _combo_forward()


func _sized_fields() -> Array[StringName]:
	return [&"bash_range", &"charge_min_distance", &"charge_max_distance", &"charge_width",
		&"rush_min_distance", &"rush_max_distance", &"rush_width", &"spin_radius",
		&"axe_throw_min_distance", &"axe_throw_max_distance", &"axe_throw_width",
		&"stake_throw_min_distance", &"stake_throw_max_distance", &"stake_reach", &"stake_radius",
		&"march_distance", &"march_reach", &"march_shove_reach", &"march_slam_radius", &"rally_distance",
		&"rally_space", &"rally_slide", &"gore_distance", &"gore_length", &"gore_width",
		&"gore_axe_offset", &"gore_axe_reach", &"tremor_distance", &"tremor_inner", &"tremor_outer",
		&"hammer_reach", &"split_length", &"split_width", &"attack_range", &"stomp_radius",
		&"stomp_forward_offset_heights", &"retaliate_stomp_radius", &"stomp_hit_height",
		&"swing_hit_height", &"combo_slash_range", &"combo_stab_range", &"combo_stab_width"]


## Nodes the slash sector or the stab box touches, laid out from the locked origin and facing
## (the boss's own, when no telegraph fixed them).
func _query_swing(step: ComboStep, sweep: float = 1.0) -> Array[Node3D]:
	var boss_data := data as BossData
	if boss_data == null or not is_inside_tree():
		return []
	var origin := _swing_origin if _swing_origin.is_finite() else global_position
	var forward := _swing_forward if _swing_origin.is_finite() else _combo_forward()
	var basis := Basis.looking_at(forward, Vector3.UP)
	var height := boss_data.swing_hit_height
	var space := get_world_3d().direct_space_state
	if step == ComboStep.STAB:
		# The box starts at the origin and runs forward, as the telegraph draws it.
		_stab_shape.size = Vector3(boss_data.combo_stab_width, height, boss_data.combo_stab_range)
		_swing_query.set_shape(_stab_shape)
		var center := origin + forward * (boss_data.combo_stab_range * 0.5) + Vector3.UP * (height * 0.5)
		return _swing_query.hit(space, Transform3D(basis, center))
	# The slash sweeps: only the part of the arc the mace has crossed so far hurts, from the side the
	# swing starts on (combo_slash_sweep_sign) toward the other.
	var arc := boss_data.combo_slash_arc_deg
	var swept_arc := maxf(arc * clampf(sweep, 0.0, 1.0), 1.0)
	var turn := deg_to_rad((arc - swept_arc) * 0.5) * boss_data.combo_slash_sweep_sign
	if _slash_shapes.is_empty():
		_slash_shapes = HitboxQuery.make_sector_prism(boss_data.combo_slash_range, arc, height)
	HitboxQuery.update_sector_prism(_slash_shapes, boss_data.combo_slash_range, swept_arc, height)
	_swing_query.set_shapes(_slash_shapes)
	return _swing_query.hit(space, Transform3D(basis.rotated(Vector3.UP, turn), origin))


## How much of the slash's arc the mace has crossed: 0 when the window opens, 1 when it closes.
## Other steps (and a slash resolved at once) use the whole area.
func _swing_sweep(step: ComboStep) -> float:
	if step != ComboStep.SLASH or not _combo_window_ticked:
		return 1.0
	var window := _combo_step_window(step)
	if window.y <= window.x:
		return 1.0
	return clampf((_combo_step_time - window.x) / (window.y - window.x), 0.0, 1.0)


## Nodes inside a stomp's cylinder: radius around the ground point, standing on the ground.
func _query_stomp(stomp_pos: Vector3, radius: float) -> Array[Node3D]:
	var boss_data := data as BossData
	if not is_inside_tree():
		return []
	var height := boss_data.stomp_hit_height if boss_data != null else 4.0
	_stomp_shape.radius = radius
	_stomp_shape.height = height
	_stomp_query.set_shape(_stomp_shape)
	var center := stomp_pos + Vector3.UP * (height * 0.5)
	return _stomp_query.hit(get_world_3d().direct_space_state, Transform3D(Basis.IDENTITY, center))


func _finish_combo() -> void:
	var from_ai := _combo_from_ai
	var attack_id := _combo_attack_id
	combo_step = ComboStep.NONE
	_combo_from_ai = false
	is_in_attack_sequence = false
	current_attack_id = 0
	attack_sequence_finished.emit(attack_id)
	if anim_player != null and anim_player.has_animation(_idle_clip()):
		anim_player.speed_scale = 1.0
		anim_player.play(_idle_clip(), 0.2)
	if from_ai:
		_hand_back_to_attack_state(_combo_speed(), attack_id != NORMAL_ATTACK_ID)


func _apply_combo_hit(target: Node3D, base_damage: int, knockback: float) -> bool:
	if not is_instance_valid(target):
		return false
	var is_cmd := _is_hero(target)
	if is_cmd and target.get(&"is_dodging") == true:
		return false
	var kb := 0.0
	if is_cmd:
		kb = knockback
	var diff := target.global_position - global_position
	diff.y = 0.0
	var hit_dir := diff.normalized() if diff.length_squared() > 0.001 else _combo_forward()
	var info := DamageInfo.new(_scale_attack_damage(base_damage), Enums.DamageType.PHYSICAL, self, kb, hit_dir)
	target.take_damage(info)
	if is_cmd:
		_on_commander_hit()
	return not info.parried


## Ground point the mace hits: stomp_forward_offset_heights boss heights straight ahead.
func get_stomp_center() -> Vector3:
	var center := global_position + _combo_forward() * get_stomp_forward_offset()
	center.y = global_position.y
	return center


func get_stomp_forward_offset() -> float:
	var boss_data := data as BossData
	if boss_data == null:
		return 0.0
	return boss_data.stomp_forward_offset_heights * get_model_height()


## Height of the boss model (feet to top of the head), measured once from its meshes.
func get_model_height() -> float:
	if _model_height > 0.0:
		return _model_height
	var top := -INF
	var bottom := INF
	var model := get_node_or_null(^"Model")
	if model != null and is_inside_tree():
		var to_local := global_transform.affine_inverse()
		for node in model.find_children("*", "MeshInstance3D", true, false):
			var mesh := node as MeshInstance3D
			# Skip the weapon: it follows the hand, so its height depends on the current pose.
			if mesh.mesh == null or mesh.get_parent() is BoneAttachment3D:
				continue
			var box: AABB = to_local * mesh.global_transform * mesh.get_aabb()
			top = maxf(top, box.end.y)
			bottom = minf(bottom, box.position.y)
	var boss_data := data as BossData
	if top > bottom:
		_model_height = top - minf(bottom, 0.0)
	else:
		_model_height = boss_data.fallback_model_height if boss_data != null else 3.17
	return _model_height


## Three stomps back to back with a growing radius. Each stomp restarts the slam clip and cuts
## it at triple_stomp_clip_cut, so the next stomp always plays its own wind-up and impact.
func play_triple_stomp(from_ai: bool = false) -> void:
	var boss_data := data as BossData
	if is_dead or boss_data == null:
		return
	stop_attack_sequence()
	is_in_attack_sequence = true
	current_attack_id = TRIPLE_STOMP_ID
	_triple_from_ai = from_ai
	if from_ai:
		triple_stomp_cooldown_left = boss_data.triple_stomp_cooldown
	_enter_triple_stomp(0)


func get_triple_stomp_count() -> int:
	var boss_data := data as BossData
	return boss_data.triple_stomp_radius_mults.size() if boss_data != null else 0


func get_triple_stomp_radius(index: int) -> float:
	var boss_data := data as BossData
	if boss_data == null or index < 0 or index >= boss_data.triple_stomp_radius_mults.size():
		return stomp_radius
	return stomp_radius * boss_data.triple_stomp_radius_mults[index]


## Clip seconds one stomp of the chain lasts before the next one starts.
func get_triple_stomp_step_length() -> float:
	var boss_data := data as BossData
	return _slam_clip_length() * boss_data.triple_stomp_clip_cut


func _slam_clip_length() -> float:
	if anim_player != null and anim_player.has_animation(CLIP_SLAM_2H):
		return anim_player.get_animation(CLIP_SLAM_2H).length
	return SLAM_CLIP_FALLBACK_LENGTH


func _triple_stomp_speed() -> float:
	var boss_data := data as BossData
	return maxf(0.05, boss_data.triple_stomp_anim_speed) * _combo_speed()


func _enter_triple_stomp(index: int) -> void:
	var boss_data := data as BossData
	_triple_index = index
	_triple_time = 0.0
	_triple_hit_done = false
	var speed := _triple_stomp_speed()
	var step_name := StringName("TRIPLE_STOMP_%d" % (index + 1))
	attack_step_started.emit(TRIPLE_STOMP_ID, step_name, CLIP_SLAM_2H, get_triple_stomp_step_length() / speed)
	_locked_stomp_center = get_stomp_center()
	send_area_warning(&"stomp", _locked_stomp_center, get_triple_stomp_radius(index),
			boss_data.triple_stomp_hit_time / speed)
	if anim_player != null and anim_player.has_animation(CLIP_SLAM_2H):
		anim_player.speed_scale = speed
		anim_player.play(CLIP_SLAM_2H, 0.08)
		# play() keeps going when the clip is already playing; rewind so every stomp has its wind-up.
		anim_player.seek(0.0, true)


func _tick_triple_stomp(delta: float) -> void:
	if is_dead or (_triple_from_ai and current_state != Enums.EnemyState.ATTACK):
		stop_attack_sequence()
		return
	var boss_data := data as BossData
	_triple_time += delta * _triple_stomp_speed()
	if not _triple_hit_done:
		_trace_slam(_triple_time, boss_data.triple_stomp_hit_time)
	if not _triple_hit_done and _triple_time >= boss_data.triple_stomp_hit_time:
		_triple_hit_done = true
		var shakes := boss_data.triple_stomp_screen_shakes
		var shake: float = shakes[_triple_index] if _triple_index < shakes.size() else -1.0
		var step_name := StringName("TRIPLE_STOMP_%d" % (_triple_index + 1))
		var mults := boss_data.triple_stomp_damage_mults
		var dmg_mult: float = mults[_triple_index] if _triple_index < mults.size() else 1.0
		var center := _locked_stomp_center
		_locked_stomp_center = Vector3.INF
		attack_hit.emit(TRIPLE_STOMP_ID, step_name, execute_stomp(get_triple_stomp_radius(_triple_index), shake, dmg_mult, center))
		if _triple_index < 0:
			return
	# In attack state: facing is locked, do not turn toward target between stomps.
	if _triple_time >= get_triple_stomp_step_length():
		if _triple_index + 1 < get_triple_stomp_count():
			_enter_triple_stomp(_triple_index + 1)
		else:
			var from_ai := _triple_from_ai
			_triple_index = -1
			_triple_from_ai = false
			is_in_attack_sequence = false
			current_attack_id = 0
			attack_sequence_finished.emit(TRIPLE_STOMP_ID)
			if anim_player != null and anim_player.has_animation(_idle_clip()):
				anim_player.speed_scale = 1.0
				anim_player.play(_idle_clip(), 0.2)
			if from_ai:
				_hand_back_to_attack_state(_triple_stomp_speed(), true)


## Hitbox of one attack step, for debug drawing: the same shape the ground telegraph draws.
## shape is &"sector" (reach, arc_deg), &"box" (reach, width) or &"circle" (radius, height,
## forward_offset: a stomp cylinder); empty when the step has no hitbox.
func get_step_hitbox(attack_id: int, step_name: StringName) -> Dictionary:
	var boss_data := data as BossData
	if boss_data == null:
		return {}
	if attack_id == BASH_ID:
		return {"shape": &"sector", "reach": boss_data.bash_range, "arc_deg": boss_data.bash_arc_deg}
	if attack_id == CHARGE_ID:
		if step_name == &"CHARGE_SLASHES":
			return {"shape": &"sector", "reach": boss_data.combo_slash_range, "arc_deg": boss_data.combo_slash_arc_deg}
		return {"shape": &"box", "reach": _charge_from.distance_to(_charge_to), "width": boss_data.charge_width}
	if attack_id == RUSH_ID:
		return {"shape": &"box", "reach": _rush_strip(), "width": boss_data.rush_width}
	if attack_id == SPIN_ID:
		return {"shape": &"circle", "radius": boss_data.spin_radius, "height": boss_data.swing_hit_height, "forward_offset": 0.0}
	if attack_id == THROW_ID:
		return {"shape": &"box", "reach": _throw_strip(), "width": boss_data.axe_throw_width}
	if attack_id == NORMAL_ATTACK_ID and step_name == &"SLASH_1H":
		return {"shape": &"sector", "reach": boss_data.combo_slash_range, "arc_deg": boss_data.combo_slash_arc_deg}
	if attack_id == COMBO_SLAM_ID:
		match step_name:
			&"SLASH_1H":
				return {"shape": &"sector", "reach": boss_data.combo_slash_range, "arc_deg": boss_data.combo_slash_arc_deg}
			&"STAB_1H":
				return {"shape": &"box", "reach": boss_data.combo_stab_range, "width": boss_data.combo_stab_width}
			&"2H_GROUND_SLAM":
				return _stomp_hitbox(stomp_radius * boss_data.combo_slam_radius_mult)
	elif attack_id == TRIPLE_STOMP_ID:
		var index := String(step_name).trim_prefix("TRIPLE_STOMP_").to_int() - 1
		return _stomp_hitbox(get_triple_stomp_radius(index))
	elif attack_id == 1 and step_name == &"STOMP_WINDUP":
		var hitbox := _stomp_hitbox(_single_stomp_radius())
		if _retaliating:
			hitbox["forward_offset"] = 0.0
		return hitbox
	return {}


func _stomp_hitbox(radius: float) -> Dictionary:
	var boss_data := data as BossData
	return {"shape": &"circle", "radius": radius, "height": boss_data.stomp_hit_height, "forward_offset": get_stomp_forward_offset()}


## Executes a single attack animation cleanly.
func play_single_attack(clip: StringName, step_name: StringName = &"SINGLE_ATTACK", duration: float = -1.0, attack_id: int = 10) -> void:
	if is_dead or anim_player == null:
		return
	if not anim_player.has_animation(clip):
		push_warning("Bulwark: animation clip not found: %s" % clip)
		return

	stop_attack_sequence()  # also ends any running tick-driven sequence
	var token := _attack_token
	is_in_attack_sequence = true
	current_attack_id = attack_id

	var anim_dur := duration
	if anim_dur <= 0.0:
		var anim := anim_player.get_animation(clip)
		anim_dur = anim.length if anim != null else 1.0

	attack_step_started.emit(attack_id, step_name, clip, anim_dur)
	anim_player.speed_scale = 1.0
	anim_player.play(clip, 0.1)
	await _game_timer(anim_dur).timeout
	if token != _attack_token or is_dead:
		return

	is_in_attack_sequence = false
	current_attack_id = 0
	attack_sequence_finished.emit(attack_id)
	if anim_player != null and anim_player.has_animation(&"general/Idle_A"):
		anim_player.play(&"general/Idle_A", 0.2)


func play_slash_1h() -> void:
	play_single_attack(&"melee/Melee_1H_Slash", &"SLASH_1H", 1.57, 11)


func play_stab_1h() -> void:
	play_single_attack(&"melee/Melee_1H_Stab", &"STAB_1H", 1.40, 12)


func play_attack_2h() -> void:
	play_single_attack(&"melee/Melee_2H_Attack", &"ATTACK_2H", 1.33, 13)


func play_dualwield_slash() -> void:
	play_single_attack(&"melee/Melee_Dualwield_Slash", &"DUALWIELD_SLASH", 1.03, 14)


func play_offhand_slash() -> void:
	play_single_attack(&"melee/Melee_Dualwield_SlashCombo", &"OFFHAND_REVERSE", 1.60, 15)


## Stunned by the Hazard pillars: falls to the ground, lies there, and plays the fall backwards to
## get up when the stun is about to end.
func _play_hazard_stun_anim() -> void:
	_stun_getting_up = false
	if anim_player == null or not is_instance_valid(anim_player) or not anim_player.has_animation(CLIP_STUN_FALL):
		super._play_hazard_stun_anim()
		return
	anim_player.speed_scale = 1.0
	anim_player.play(CLIP_STUN_FALL, 0.15)
	if anim_player.has_animation(CLIP_STUN_LIE):
		anim_player.queue(CLIP_STUN_LIE)


func _tick_hazard_stun_anim(left: float) -> void:
	if _stun_getting_up or is_dead or anim_player == null or not is_instance_valid(anim_player) 			or not anim_player.has_animation(CLIP_STUN_FALL):
		return
	var rise_time := anim_player.get_animation(CLIP_STUN_FALL).length * STUN_RISE_SHARE
	if left > rise_time:
		return
	_stun_getting_up = true
	anim_player.clear_queue()
	anim_player.speed_scale = 1.0
	anim_player.play_backwards(CLIP_STUN_FALL, 0.1)
	anim_player.seek(anim_player.get_animation(CLIP_STUN_FALL).length * STUN_RISE_SHARE, true)


func _end_hazard_stun_anim() -> void:
	_stun_getting_up = false
	if anim_player != null and is_instance_valid(anim_player):
		anim_player.clear_queue()


## Stops any active attack sequence and transitions to Idle.
func stop_attack_sequence() -> void:
	EventBus.bulwark_sfx.emit(get_instance_id(), &"cancel")
	if is_instance_valid(_strike_fx):
		_strike_fx.hide()
		_strike_fx.queue_free()
		_strike_fx = null
	_attack_token += 1
	_retaliating = false
	combo_step = ComboStep.NONE
	_combo_from_ai = false
	_triple_index = -1
	_triple_from_ai = false
	_end_special_looks()
	_special = &""
	_special_from_ai = false
	_locked_stomp_center = Vector3.INF
	_swing_origin = Vector3.INF
	_stomp_recovering = false
	_turn_walking = false
	is_in_attack_sequence = false
	current_attack_id = 0
	if anim_player != null and is_instance_valid(anim_player):
		anim_player.clear_queue()
		if anim_player.has_animation(_idle_clip()):
			anim_player.speed_scale = 1.0
			anim_player.play(_idle_clip(), 0.2)
		else:
			anim_player.stop()


func _start_armor_break_transition() -> void:
	if phase_broken:
		return
	super._start_armor_break_transition()
	EventBus.bulwark_sfx.emit(get_instance_id(), &"armor_break")
	_break_gear(true)


func _physics_process(delta: float) -> void:
	var scaled := delta * TimeManager.arena_scale_for(self)
	if _tick_enrage_show(delta, scaled):
		return
	super(delta)
	if not is_dead:
		_tick_break(scaled)


# --- The armour break, staged (StagedBoss) -----------------------------------------------------

func break_style() -> StringName:
	return BREAKS[style].STYLE


func break_burst_at() -> float:
	return BREAKS[style].BURST


func _play_break() -> void:
	var skeleton := find_child("Skeleton3D", true, false) as Skeleton3D
	if anim_player == null or skeleton == null:
		return
	var clip := BreakClips.make(anim_player, skeleton, break_style(), BREAKS[style].recipe())
	if clip == &"":
		return
	anim_player.speed_scale = 1.0
	anim_player.play(clip, 0.15)


func _new_break_fx() -> BreakFx:
	return BREAKS[style].new()


func _break_can_start() -> bool:
	return not is_swinging()


func _settle_clip() -> StringName:
	return _idle_clip()


## A co-op player's copy has not been through _start_armor_break_transition: its weapon is still to be lost.
func ready_break(plan := {}) -> void:
	super(plan)
	if not armorless:
		_break_gear(true)


## The weapon it lost leaves its hand as the armour does; the break's own sound carries it.
func _burst() -> void:
	throw_axe_now()


## Lets go of what the break took, if it is still in its hand: Do Te's break throws the axe before
## the armour goes.
func throw_axe_now() -> void:
	if _gear_broken and _gear != null and _gear.held_visible():
		_gear.break_off(self)


## Where the thrown axe is, for the break's camera; INF without one.
func thrown_axe_at() -> Vector3:
	return _gear.lost_axe_at() if _gear != null else Vector3.INF


func _on_transition_finished() -> void:
	super._on_transition_finished()
	if not is_dead:
		_break_gear()  # a room copy or the arena boss coming back already broken


func _cut_style_moves() -> void:
	_stakes.clear_field()
	_march.cut()
	_rally.cut()
	_gore.cut()
	_tremor.cut()


func _cut_moves() -> void:
	_cut_style_moves()
	super()


func join_hero_side() -> void:
	super()
	var mask := BattleSide.hit_mask(HIT_MASK, true)
	_swing_query.set_mask(mask)
	_stomp_query.set_mask(mask)


func _on_died() -> void:
	if not is_dead and is_inside_tree() and data is BossData:
		EventBus.bulwark_sfx.emit(get_instance_id(), &"death")
		var burst := STRIKE_FX.new()
		get_parent().add_child(burst)
		burst.setup(STRIKE_FX.Kind.BREAK, global_position, _combo_forward(), data, is_enraged, scale.x)
		_cut_style_moves()
	super._on_died()


# --- Shield bash and axe charge ------------------------------------------------------------------

## The style move the boss would start now, empty when neither is possible.
func _pick_special() -> StringName:
	var boss_data := data as BossData
	if boss_data == null or practice_boss or is_ally or is_dead or spawn_grace or push_commit_left > 0.0:
		return &""
	var cmd := _get_valid_commander()
	if cmd == null:
		return &""
	if has_shield() and _bash_pending and is_in_front(cmd) \
			and _in_slash_hitbox(cmd, boss_data.bash_range, boss_data.bash_arc_deg):
		return MOVE_BASH
	var offset := cmd.global_position - global_position
	# A commander up on the Fortress wall is not something to run at.
	if absf(offset.y) >= boss_data.special_height_reach:
		return &""
	offset.y = 0.0
	var dist := offset.length()
	# A commander that hit it lately is gone for from farther than the usual leash.
	if not (provoked_by_player or _is_engaged(cmd)):
		return &""
	if style == Style.MACE:
		return _stakes.pick(cmd, dist)
	if is_unarmed():
		return _gore.pick(dist)
	if lost_gate():
		return _tremor.pick(dist)
	if has_shield():
		if _march.pick(dist) != &"":
			return BulwarkMarch.MARCH
		if rush_cooldown_left <= 0.0 and dist >= boss_data.rush_min_distance and dist <= boss_data.rush_max_distance:
			return MOVE_RUSH
	if has_axe():
		if _rally.pick(dist) != &"":
			return BulwarkRally.RALLY
		if spin_cooldown_left <= 0.0 and _melee_since_spin >= boss_data.spin_after_melee \
				and dist <= boss_data.spin_radius:
			return MOVE_SPIN
		var can_charge := charge_cooldown_left <= 0.0 and dist >= boss_data.charge_min_distance \
				and dist <= boss_data.charge_max_distance
		var can_throw := throw_cooldown_left <= 0.0 and dist >= boss_data.axe_throw_min_distance \
				and dist <= boss_data.axe_throw_max_distance
		if can_charge and not (can_throw and _last_ranged == MOVE_CHARGE):
			return MOVE_CHARGE
		if can_throw:
			return MOVE_THROW
	return &""


func _begin_special(move: StringName, attack_id: int, from_ai: bool) -> void:
	stop_attack_sequence()
	_special = move
	_special_time = 0.0
	_special_hits_done = 0
	_special_from_ai = from_ai
	_special_forward = _combo_forward()
	is_in_attack_sequence = true
	current_attack_id = attack_id
	last_chosen_move = move


func _play_special_clip(clip: StringName, speed: float, blend: float = 0.1) -> void:
	if anim_player != null and anim_player.has_animation(clip):
		anim_player.speed_scale = speed
		anim_player.play(clip, blend)
		anim_player.seek(0.0, true)


## Shield bash: a short warning, then a hit in front that throws the commander back.
func play_shield_bash() -> void:
	_begin_bash(false)


func _begin_bash(from_ai: bool) -> void:
	var boss_data := data as BossData
	if is_dead or boss_data == null:
		return
	_begin_special(MOVE_BASH, BASH_ID, from_ai)
	_bash_pending = false
	_blocked_hits = 0
	bash_cooldown_left = boss_data.bash_cooldown
	var speed := _combo_speed()
	send_swing_warning(&"slash", global_position, _special_forward,
			boss_data.bash_range, boss_data.bash_arc_deg, 0.0, boss_data.bash_windup / speed)
	attack_step_started.emit(BASH_ID, &"SHIELD_BASH", CLIP_BLOCK_ATTACK, boss_data.bash_duration / speed)
	_play_special_clip(CLIP_BLOCK_ATTACK, speed * BASH_CLIP_IMPACT / maxf(0.1, boss_data.bash_windup))


## Charge at the commander along a marked strip, then two slashes where it stops.
func play_charge() -> void:
	_begin_charge(false)


func _begin_charge(from_ai: bool) -> void:
	var boss_data := data as BossData
	if is_dead or boss_data == null:
		return
	_begin_special(MOVE_CHARGE, CHARGE_ID, from_ai)
	charge_cooldown_left = boss_data.charge_cooldown
	_last_ranged = MOVE_CHARGE
	_aim_dash(-boss_data.charge_stop_short, boss_data.charge_max_distance, boss_data.charge_speed)
	var speed := _combo_speed()
	send_swing_warning(&"stab", _charge_from, _special_forward,
			_charge_from.distance_to(_charge_to), 0.0, boss_data.charge_width, boss_data.charge_windup / speed)
	attack_step_started.emit(CHARGE_ID, &"CHARGE_WINDUP", CLIP_CHARGE_RUN, boss_data.charge_windup / speed)
	_play_special_clip(CLIP_CHARGE_RUN, 0.35)  # pawing the ground
	EventBus.bulwark_sfx.emit(get_instance_id(), &"charge")


## Turns to the commander and lays the straight line of a dash (or of a throw, which no ledge stops)
## from here to extra metres past it, at most longest.
func _aim_dash(extra: float, longest: float, dash_speed: float, on_foot: bool = true) -> void:
	var length := longest
	var cmd := _get_valid_commander()
	if cmd != null:
		var offset := cmd.global_position - global_position
		offset.y = 0.0
		if offset.length_squared() > 0.01:
			rotation.y = atan2(offset.x, offset.z)
			length = clampf(offset.length() + extra, 1.0, longest)
	_special_forward = _combo_forward()
	_charge_from = global_position
	_charge_to = global_position + _special_forward * length
	if on_foot:
		_charge_to = _clamp_to_navmesh(_charge_to)
	_charge_dash_time = _charge_from.distance_to(_charge_to) / maxf(1.0, dash_speed)
	_charge_checked.clear()
	_charge_stopped = false


## How far the rush and the throw can hit, so how long their strips are drawn: the shield reaches its
## width past where the dash stops, the axe half its own past where it turns back.
func _rush_strip() -> float:
	return _charge_from.distance_to(_charge_to) + (data as BossData).rush_width


func _throw_strip() -> float:
	return _charge_from.distance_to(_charge_to) + (data as BossData).axe_throw_width * 0.5


## Shield rush: a marked strip, then a dash behind the shield that throws the commander off its feet.
func play_shield_rush() -> void:
	_begin_rush(false)


func _begin_rush(from_ai: bool) -> void:
	var boss_data := data as BossData
	if is_dead or boss_data == null:
		return
	_begin_special(MOVE_RUSH, RUSH_ID, from_ai)
	rush_cooldown_left = boss_data.rush_cooldown
	_aim_dash(boss_data.rush_overshoot, boss_data.rush_max_distance, boss_data.rush_speed)
	var speed := _combo_speed()
	send_swing_warning(&"stab", _charge_from, _special_forward,
			_rush_strip(), 0.0, boss_data.rush_width, boss_data.rush_windup / speed)
	attack_step_started.emit(RUSH_ID, &"RUSH_WINDUP", CLIP_BLOCKING, boss_data.rush_windup / speed)
	_play_special_clip(CLIP_BLOCKING, speed)
	EventBus.bulwark_sfx.emit(get_instance_id(), &"charge")


func _tick_rush() -> void:
	var boss_data := data as BossData
	if _special_time < boss_data.rush_windup:
		return
	if _special_hits_done == 0:
		_special_hits_done = 1
		attack_step_started.emit(RUSH_ID, &"SHIELD_RUSH", CLIP_CHARGE_RUN, _charge_dash_time / _combo_speed())
		_play_special_clip(CLIP_CHARGE_RUN, RUSH_CLIP_SPEED * _combo_speed())
	if _special_hits_done == 1:
		var share := clampf((_special_time - boss_data.rush_windup) / maxf(0.01, _charge_dash_time), 0.0, 1.0)
		_dash_to(_charge_from.lerp(_charge_to, share), boss_data.rush_width, boss_data.rush_damage,
				boss_data.rush_knockback, RUSH_ID, &"SHIELD_RUSH")
		if _special != MOVE_RUSH or (share < 1.0 and not _charge_stopped):
			return
		_special_hits_done = 2
		# The recovery starts here, however early a wall stopped the dash.
		_charge_dash_time = _special_time - boss_data.rush_windup
		EventBus.bulwark_sfx.emit(get_instance_id(), &"bash")
		_play_special_clip(CLIP_BLOCK_ATTACK, _combo_speed())
	if _special_time >= boss_data.rush_windup + _charge_dash_time + boss_data.rush_recovery:
		_finish_special()


## Whirl: after a warning it spins with the axe held out and follows the commander.
func play_spin() -> void:
	_begin_spin(false)


func _begin_spin(from_ai: bool) -> void:
	var boss_data := data as BossData
	if is_dead or boss_data == null:
		return
	_begin_special(MOVE_SPIN, SPIN_ID, from_ai)
	_melee_since_spin = 0
	spin_cooldown_left = boss_data.spin_windup + boss_data.spin_duration + boss_data.spin_cooldown
	_mark_spin_hit(boss_data.spin_windup)
	attack_step_started.emit(SPIN_ID, &"SPIN_WINDUP", CLIP_SLASH_1H, boss_data.spin_windup)
	# The wind-up of the slash, held at the moment the arm is stretched out.
	_play_special_clip(CLIP_SLASH_1H, SPIN_POSE_TIME / maxf(0.1, boss_data.spin_windup))


## Fixes where the next hit of the whirl lands and draws it.
func _mark_spin_hit(lead: float) -> void:
	_spin_center = global_position
	send_area_warning(&"stomp", _spin_center, (data as BossData).spin_radius, lead)


func _tick_spin(delta: float) -> void:
	var boss_data := data as BossData
	var into := _special_time - boss_data.spin_windup
	if into < 0.0:
		return
	if into >= boss_data.spin_duration:
		if _spin_center.is_finite():
			_spin_center = Vector3.INF
			_end_special_looks()
			if anim_player != null:
				anim_player.speed_scale = 1.0
		if into >= boss_data.spin_duration + boss_data.spin_recovery:
			_finish_special()
		return
	var model := get_node_or_null(^"Model") as Node3D
	if is_nan(_model_yaw):
		_model_yaw = model.rotation.y if model != null else 0.0
		_gear.set_spin_glow(true)
		attack_step_started.emit(SPIN_ID, &"SPIN", CLIP_SLASH_1H, boss_data.spin_duration)
		if anim_player != null:
			anim_player.speed_scale = 0.0
	if model != null:
		model.rotation.y = wrapf(model.rotation.y + TAU * boss_data.spin_turns_per_second * delta, -PI, PI)
	# The first hit lands as the warning runs out, then one each interval.
	if into >= _special_hits_done * boss_data.spin_hit_interval:
		_special_hits_done += 1
		EventBus.bulwark_sfx.emit(get_instance_id(), &"slash")
		var hits: Array[Node3D] = []
		for target in _query_stomp(_spin_center, boss_data.spin_radius):
			if target.has_method(&"take_damage") and _is_target_valid(target) \
					and _apply_combo_hit(target, boss_data.spin_damage, boss_data.spin_knockback):
				hits.append(target)
		attack_hit.emit(SPIN_ID, &"SPIN", hits)
		if _special != MOVE_SPIN:
			return
		if _special_hits_done * boss_data.spin_hit_interval < boss_data.spin_duration:
			_mark_spin_hit(boss_data.spin_hit_interval)
	_walk_spin(delta * boss_data.spin_move_speed)


## One step of the whirl toward the commander, never off the ground it can walk on.
func _walk_spin(step: float) -> void:
	var cmd := _get_valid_commander()
	if cmd == null:
		return
	var offset := cmd.global_position - global_position
	offset.y = 0.0
	if offset.length() <= _whirl_reach():
		return
	var next := _clamp_to_navmesh(global_position + offset.normalized() * step)
	var motion := next - global_position
	motion.y = 0.0
	# A clamp that throws it far to the side means there is no ground ahead.
	if motion.length() > step * 2.0 or motion.length_squared() < 0.000001:
		return
	var collision := move_and_collide(motion)
	if collision != null:
		move_and_collide(collision.get_remainder().slide(collision.get_normal()))


## Closer than this the whirl stays where it is instead of pushing into the commander.
func _whirl_reach() -> float:
	return data.agent_radius


## Axe throw: the axe flies at the commander along a marked strip and comes back to the hand.
func play_axe_throw() -> void:
	_begin_throw(false)


func _begin_throw(from_ai: bool) -> void:
	var boss_data := data as BossData
	if is_dead or boss_data == null:
		return
	_begin_special(MOVE_THROW, THROW_ID, from_ai)
	throw_cooldown_left = boss_data.axe_throw_cooldown
	_last_ranged = MOVE_THROW
	_aim_dash(boss_data.axe_throw_overshoot, boss_data.axe_throw_max_distance + boss_data.axe_throw_overshoot, boss_data.axe_throw_speed, false)
	var speed := _combo_speed()
	send_swing_warning(&"stab", _charge_from, _special_forward,
			_throw_strip(), 0.0, boss_data.axe_throw_width, boss_data.axe_throw_windup / speed)
	attack_step_started.emit(THROW_ID, &"THROW_WINDUP", CLIP_SLASH_1H, boss_data.axe_throw_windup / speed)
	_play_special_clip(CLIP_SLASH_1H, speed * THROW_CLIP_RELEASE / maxf(0.1, boss_data.axe_throw_windup))


func _tick_throw() -> void:
	var boss_data := data as BossData
	var out := _special_time - boss_data.axe_throw_windup
	if out < 0.0:
		return
	if _special_hits_done == 0:
		_special_hits_done = 1
		_axe_from = _gear.launch_axe(self)
		_axe_to = _charge_to + Vector3.UP * AXE_FLY_HEIGHT * scale.x
		_axe_at = _axe_from
		EventBus.bulwark_sfx.emit(get_instance_id(), &"axe_throw")
	if out >= _charge_dash_time * 2.0:
		_gear.catch_axe()
		_finish_special()
		return
	var outward := out < _charge_dash_time
	var share := out / maxf(0.01, _charge_dash_time)
	var at := _axe_from.lerp(_axe_to, share if outward else 2.0 - share)
	_gear.move_axe(at, rotation.y, out * AXE_SPIN_SPEED)
	# It only cuts on the way out, the strip drawn on the ground.
	if outward:
		_cut_with_axe(_axe_at, at)
	_axe_at = at


## Everything the axe crossed between two points of its flight, each hurt once per throw.
func _cut_with_axe(from: Vector3, to: Vector3) -> void:
	if not is_inside_tree():
		return
	var boss_data := data as BossData
	var height := boss_data.swing_hit_height
	var length := (to - from).dot(_special_forward) + boss_data.axe_throw_width
	_stab_shape.size = Vector3(boss_data.axe_throw_width, height, maxf(length, 0.1))
	_swing_query.set_shape(_stab_shape)
	# On the drawn strip, not at the side of the hand that threw it.
	var along := ((from + to) * 0.5 - _charge_from).dot(_special_forward)
	var center := _charge_from + _special_forward * along + Vector3.UP * (height * 0.5)
	for target in _swing_query.hit(get_world_3d().direct_space_state,
			Transform3D(Basis.looking_at(_special_forward, Vector3.UP), center)):
		if _charge_checked.has(target) or not target.has_method(&"take_damage") or not _is_target_valid(target):
			continue
		_charge_checked.append(target)
		if _apply_combo_hit(target, boss_data.axe_throw_damage, boss_data.axe_throw_knockback):
			attack_hit.emit(THROW_ID, &"AXE_THROW", [target])


## The Gatebreaker throws a stake off his back at the commander.
func play_stake_throw() -> void:
	_stakes.begin(BulwarkStakes.THROW, false)


## The Gatebreaker runs up to a stake and splits the ground with it.
func play_stake_hammer() -> void:
	_stakes.begin(BulwarkStakes.HAMMER, false)


## The Butcher throws his axe at the commander, who sends it back.
func play_axe_rally() -> void:
	_rally.begin(false)


## The Butcher, armour gone: he drives the axe into the ground and charges bare-handed.
func play_axe_gore() -> void:
	_gore.begin(false)


## The Iron Wall, gate gone: a run of blows on the ground.
func play_gate_tremor() -> void:
	_tremor.begin(false)


## The Iron Wall marches on behind his gate.
func play_gate_march() -> void:
	_march.begin(false)


## Patches up a share of his armour, while he still has it.
func regain_armor(share: float) -> void:
	if is_dead or phase_broken or current_phase != Enums.BossPhase.ARMORED:
		return
	current_armor_hp = mini(max_armor_hp, current_armor_hp + roundi(max_armor_hp * share))
	if health != null:
		health.hp = current_core_hp + current_armor_hp
		health.hp_changed.emit(health.hp, health.max_hp)
	_tell_hp(current_armor_hp, current_core_hp, _get_phase_name())


## Puts back what a style move changed on the body, whether it ran out or was cut short.
func _end_special_looks() -> void:
	_spin_center = Vector3.INF
	if _gear == null:
		return
	if not is_nan(_model_yaw):
		var model := get_node_or_null(^"Model") as Node3D
		if model != null:
			model.rotation.y = _model_yaw
		_model_yaw = NAN
		_gear.set_spin_glow(false)
	_gear.catch_axe()
	if _special in [BulwarkStakes.THROW, BulwarkStakes.HAMMER]:
		_stakes.cut()
	elif _special == BulwarkMarch.MARCH:
		_march.cut()
	elif _special == BulwarkRally.RALLY:
		_rally.cut()
	elif _special == BulwarkGore.GORE:
		_gore.cut()
	elif _special == BulwarkTremor.TREMOR:
		_tremor.cut()


func _clamp_to_navmesh(point: Vector3) -> Vector3:
	if not is_inside_tree() or nav == null:
		return point
	var map := nav.get_navigation_map()
	if not map.is_valid() or NavigationServer3D.map_get_regions(map).is_empty():
		return point
	var land := _closest_point_on_own_layers(map, point)
	land.y = point.y
	return land


func _tick_special(delta: float) -> void:
	if is_dead or (_special_from_ai and current_state != Enums.EnemyState.ATTACK):
		stop_attack_sequence()
		return
	# The whirl lasts its seconds in every phase; the strikes speed up with it.
	_special_time += delta * (1.0 if _special == MOVE_SPIN else _combo_speed())
	match _special:
		MOVE_BASH:
			_tick_bash()
		MOVE_RUSH:
			_tick_rush()
		MOVE_SPIN:
			_tick_spin(delta)
		MOVE_THROW:
			_tick_throw()
		BulwarkStakes.THROW, BulwarkStakes.HAMMER:
			_stakes.tick(delta)
		BulwarkMarch.MARCH:
			_march.tick(delta)
		BulwarkRally.RALLY:
			_rally.tick(delta)
		BulwarkGore.GORE:
			_gore.tick(delta)
		BulwarkTremor.TREMOR:
			_tremor.tick(delta)
		_:
			_tick_charge()


func _tick_bash() -> void:
	var boss_data := data as BossData
	if _special_hits_done == 0 and _special_time >= boss_data.bash_windup:
		_special_hits_done = 1
		EventBus.bulwark_sfx.emit(get_instance_id(), &"bash")
		attack_hit.emit(BASH_ID, &"SHIELD_BASH", _hit_sector(boss_data.bash_range, boss_data.bash_arc_deg,
				boss_data.bash_damage, boss_data.bash_knockback))
		if _special != MOVE_BASH:
			return
	if _special_time >= boss_data.bash_duration:
		_finish_special()


## Wind-up, dash, then the two slashes, all on _special_time.
func _tick_charge() -> void:
	var boss_data := data as BossData
	var dash_end := boss_data.charge_windup + _charge_dash_time
	if _special_time < boss_data.charge_windup:
		return
	if _special_hits_done == 0:
		if anim_player != null and anim_player.current_animation == CLIP_CHARGE_RUN:
			anim_player.speed_scale = 2.2 * _combo_speed()
		if not _charge_stopped:
			var share := clampf((_special_time - boss_data.charge_windup) / maxf(0.01, _charge_dash_time), 0.0, 1.0)
			_dash_to(_charge_from.lerp(_charge_to, share), boss_data.charge_width, boss_data.charge_damage,
					boss_data.charge_knockback, CHARGE_ID, &"CHARGE_DASH")
			if _special != MOVE_CHARGE:
				return
		if _special_time < dash_end and not _charge_stopped:
			return
		_start_charge_slashes()
		return
	var into := _special_time - _charge_dash_time - boss_data.charge_windup
	var hit := _special_hits_done - 1
	if hit < CHARGE_SLASH_TIMES.size() and into >= CHARGE_SLASH_TIMES[hit]:
		_special_hits_done += 1
		EventBus.bulwark_sfx.emit(get_instance_id(), &"slash")
		attack_hit.emit(CHARGE_ID, &"CHARGE_SLASHES", _hit_sector(boss_data.combo_slash_range,
				boss_data.combo_slash_arc_deg, boss_data.charge_slash_damage, 0.0))
		if _special != MOVE_CHARGE:
			return
	if into >= CHARGE_SLASH_LENGTH:
		_finish_special()


## One tick of the dash: move, stop at a wall or a structure, and run over what is in the way once.
func _dash_to(point: Vector3, width: float, damage: int, knockback: float, attack_id: int, step_name: StringName) -> void:
	var boss_data := data as BossData
	var motion := point - global_position
	motion.y = 0.0
	if motion.length_squared() > 0.000001:
		var collision := move_and_collide(motion)
		if collision != null:
			if absf(collision.get_normal().y) < 0.5:
				_charge_stopped = true
			else:
				# The floor only brushes it: carry on along the ground.
				move_and_collide(collision.get_remainder().slide(collision.get_normal()))
	if not is_inside_tree():
		return
	var reach := width
	var height := boss_data.swing_hit_height
	_stab_shape.size = Vector3(width, height, reach)
	_swing_query.set_shape(_stab_shape)
	var center := global_position + _special_forward * (reach * 0.5) + Vector3.UP * (height * 0.5)
	for target in _swing_query.hit(get_world_3d().direct_space_state,
			Transform3D(Basis.looking_at(_special_forward, Vector3.UP), center)):
		if _charge_checked.has(target) or not target.has_method(&"take_damage") or not _is_target_valid(target):
			continue
		_charge_checked.append(target)
		if _apply_combo_hit(target, damage, knockback):
			attack_hit.emit(attack_id, step_name, [target])


func _start_charge_slashes() -> void:
	var boss_data := data as BossData
	_special_hits_done = 1
	# Time starts again from the slashes, however early a wall stopped the dash.
	_charge_dash_time = _special_time - boss_data.charge_windup
	var cmd := _get_valid_commander()
	if cmd != null:
		var offset := cmd.global_position - global_position
		offset.y = 0.0
		if offset.length_squared() > 0.01:
			var limit := deg_to_rad(boss_data.charge_aim_deg)
			rotation.y += clampf(angle_difference(rotation.y, atan2(offset.x, offset.z)), -limit, limit)
	_special_forward = _combo_forward()
	var speed := _combo_speed()
	send_swing_warning(&"slash", global_position, _special_forward,
			boss_data.combo_slash_range, boss_data.combo_slash_arc_deg, 0.0, CHARGE_SLASH_TIMES[0] / speed)
	attack_step_started.emit(CHARGE_ID, &"CHARGE_SLASHES", CLIP_CHARGE_SLASHES, CHARGE_SLASH_LENGTH / speed)
	_play_special_clip(CLIP_CHARGE_SLASHES, speed)


## Hurts everything valid in a sector in front of the boss, each once.
func _hit_sector(reach: float, arc_deg: float, damage: int, knockback: float) -> Array[Node3D]:
	var hits: Array[Node3D] = []
	var boss_data := data as BossData
	if not is_inside_tree():
		return hits
	if _special_shapes.is_empty():
		_special_shapes = HitboxQuery.make_sector_prism(reach, arc_deg, boss_data.swing_hit_height)
	HitboxQuery.update_sector_prism(_special_shapes, reach, arc_deg, boss_data.swing_hit_height)
	_swing_query.set_shapes(_special_shapes)
	var targets := _swing_query.hit(get_world_3d().direct_space_state,
			Transform3D(Basis.looking_at(_special_forward, Vector3.UP), global_position))
	for target in targets:
		if target.has_method(&"take_damage") and _is_target_valid(target) and _apply_combo_hit(target, damage, knockback):
			hits.append(target)
	return hits


func _finish_special() -> void:
	var from_ai := _special_from_ai
	var attack_id := current_attack_id
	# The phase-two moves end on an opening of their own: no long pause on top of it.
	var heavy := _special != BulwarkGore.GORE and _special != BulwarkTremor.TREMOR
	_end_special_looks()
	_special = &""
	_special_from_ai = false
	is_in_attack_sequence = false
	current_attack_id = 0
	attack_sequence_finished.emit(attack_id)
	if anim_player != null and anim_player.has_animation(_idle_clip()):
		anim_player.speed_scale = 1.0
		anim_player.play(_idle_clip(), 0.2)
	if from_ai:
		_hand_back_to_attack_state(_combo_speed(), heavy)


## Returns every node the stomp damaged.
## center: where the mace lands; Vector3.INF means "in front of the boss right now".
## The slam shakes the whole ground, so it also reaches towers on the wall, which the swings and
## other ground melee attacks skip. Every other target still goes through the usual target rules.
func _stomp_can_hit(tgt: Node3D) -> bool:
	if not tgt.is_in_group(&"tower"):
		return _is_target_valid(tgt)
	if tgt.is_queued_for_deletion():
		return false
	if "health" in tgt and tgt.health != null and tgt.health.hp <= 0:
		return false
	return true


func execute_stomp(custom_radius: float = -1.0, custom_shake: float = -1.0, damage_mult: float = 1.0,
		center: Vector3 = Vector3.INF) -> Array[Node3D]:
	var hits: Array[Node3D] = []
	if is_dead:
		return hits

	var tree := get_tree()
	if tree == null:
		return hits

	var boss_data := data as BossData
	var shake: float = custom_shake if custom_shake > 0.0 else (boss_data.stomp_screen_shake if boss_data != null else 0.6)
	EventBus.screen_shake_requested.emit(shake, &"stomp")

	var radius: float = custom_radius if custom_radius > 0.0 else stomp_radius
	var stomp_pos := center if center.is_finite() else get_stomp_center()
	if is_instance_valid(_strike_fx) and _strike_fx.kind == STRIKE_FX.Kind.SLAM:
		_strike_fx.trace(1.0)
		_strike_fx.release_trail()
		_strike_fx = null
	EventBus.bulwark_sfx.emit(get_instance_id(), &"impact")
	EventBus.boss_slam_impacted.emit(stomp_pos, radius)
	var targets := _query_stomp(stomp_pos, radius)

	for tgt in targets:
		if not is_instance_valid(tgt) or not tgt.has_method("take_damage"):
			continue
		if not _stomp_can_hit(tgt):
			continue

		var diff := tgt.global_position - stomp_pos
		diff.y = 0.0
		var hit_dir := diff.normalized() if diff.length_squared() > 0.001 else _combo_forward()

		var is_cmd := _is_hero(tgt)
		var is_dodge: bool = tgt.get(&"is_dodging") == true if is_cmd else false
		if is_cmd and is_dodge:
			continue

		var kb: float = 0.0
		if is_cmd:
			kb = stomp_knockback

		var dmg := effective_stomp_damage if is_equal_approx(damage_mult, 1.0) else maxi(1, int(round(effective_stomp_damage * damage_mult)))
		var info := DamageInfo.new(dmg, Enums.DamageType.PHYSICAL, self, kb, hit_dir)
		info.is_area = true
		tgt.take_damage(info)
		if is_cmd:
			_on_commander_hit()
		if info.parried:
			continue
		hits.append(tgt)

		if is_cmd and not is_dodge and tgt.has_method("apply_stun") and stomp_stun_duration > 0.0:
			tgt.apply_stun(stomp_stun_duration)
	return hits
