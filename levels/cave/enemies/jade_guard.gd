extends "res://levels/cave/enemies/cave_enemy.gd"
## Jade guard. A Knight in all it does. An elite about to fall turns into a block of ice, once: it does
## nothing in there and nothing hurts or moves it, its HP fills up again, and then the block blows up around it.

const Fx := preload("res://levels/cave/enemies/cave_fx.gd")
const ICE := &"ice"
const ICE_GROW := 0.2
## The ice round the body, in metres of a unit of normal size: it grows with an elite.
const ICE_HALF_WIDTH := 1.3
const ICE_ABOVE := 0.65
## Solid: the guard is only a shadow in it.
const ICE_ALPHA := 0.93
const SHAKE := 0.05
const CRACK_FLASHES := 3

var ice_used := false
var _shell: MeshInstance3D
var _ice_from := 0
var _cracks := 0
var _blast_warned := false
var _leaving := false

static var _guard_data_defaults: JadeGuardData


## This unit's numbers, from its data (JadeGuardData). The defaults when the data is of another kind,
## as in a preview or a test.
func _guard_data() -> JadeGuardData:
	if data is JadeGuardData:
		return data as JadeGuardData
	if _guard_data_defaults == null:
		_guard_data_defaults = JadeGuardData.new()
	return _guard_data_defaults


func is_in_ice() -> bool:
	return skill == ICE


func _has_ice_left() -> bool:
	return not ice_used and not is_dead and has_elite_skill()


## No blow kills it before it had its ice; true damage is scripted and does.
func take_damage(damage_input: Variant, p_damage_type: Enums.DamageType = Enums.DamageType.PHYSICAL) -> int:
	var info := damage_input as DamageInfo if damage_input is DamageInfo else null
	if not _has_ice_left() or (info != null and info.is_true):
		return super(damage_input, p_damage_type)
	var floor_hp := health.min_hp
	health.min_hp = maxi(floor_hp, 1)
	var done := super(damage_input, p_damage_type)
	health.min_hp = floor_hp
	return done


func _check_invuln_trigger() -> void:
	if _has_ice_left() and health.hp > 0 \
			and float(health.hp) < _guard_data().ice_hp_threshold * float(health.max_hp):
		_freeze_itself()
		return
	super()


func _freeze_itself() -> void:
	ice_used = true
	# A blow that took it past its light as well: the ice stands for both.
	invuln_used = true
	_thaw()
	_hide_stun_halo()
	stagger_timer = 0.0
	_nudge_timer = 0.0
	_pulled = false
	_end_aloft()
	_cancel_swing_mark()
	start_skill(ICE)
	_ice_from = health.hp
	_cracks = 0
	_blast_warned = false
	_base_anim_speed = 0.0
	_update_anim_speed()
	_add_shell()
	_sound_attack(&"knight_ward")
	Fx.ring(get_parent(), global_position, 2.6, Fx.FROST, 0.35)
	Fx.spikes(get_parent(), global_position, 1.5, 7, 0.9, 0.0, 0.5)


func _tick_skill(_delta: float) -> void:
	var seconds := _guard_data().ice_seconds
	var hp := roundi(lerpf(_ice_from, health.max_hp, clampf(skill_time / seconds, 0.0, 1.0)))
	if hp > health.hp:
		health.hp = hp
		health.hp_changed.emit(health.hp, health.max_hp)
	var left := seconds - skill_time
	if not _blast_warned and left <= _guard_data().blast_warning:
		_blast_warned = true
		warn_circle(&"explode", global_position, sized(_guard_data().blast_radius), left)
	_shake_shell(left)
	if left <= 0.0:
		_blow_up()


func _shake_shell(left: float) -> void:
	var crack := _guard_data().blast_warning
	if _shell == null or left > crack:
		return
	var share := 1.0 - left / maxf(crack, 0.01)
	_shell.position = Vector3(sin(skill_time * 71.0), 0.0, cos(skill_time * 83.0)) * SHAKE * share
	if _cracks < CRACK_FLASHES and share >= float(_cracks) / CRACK_FLASHES:
		_cracks += 1
		Fx.shards(get_parent(), global_position + Vector3.UP * head_height() * scale.y * 0.6, 4, 1.4, 0.25, 0.45)


func _blow_up() -> void:
	var numbers := _guard_data()
	var radius := sized(numbers.blast_radius)
	health.dot_remainder = 0.0
	_remove_shell()
	var middle := global_position + Vector3.UP * head_height() * scale.y * 0.5
	Fx.flash(get_parent(), middle, Fx.PALE, radius * 1.6, 0.25)
	Fx.shards(get_parent(), middle, 30, radius * 1.2, 0.8, 0.7)
	Fx.cloud(get_parent(), middle, radius * 0.6, 24, 1.8, Fx.PALE)
	Fx.ring(get_parent(), global_position, radius, Fx.PALE, 0.35)
	Fx.cracks(get_parent(), global_position, radius)
	Fx.spikes(get_parent(), global_position, radius * 0.75, 12, 1.3)
	_sound_attack(&"guard_break")
	EventBus.screen_shake_requested.emit(0.25, &"cave_enemy")
	strike_hero(global_position, radius, numbers.blast_damage, numbers.blast_knockback)
	end_skill(0.0)


func _add_shell() -> void:
	_shell = MeshInstance3D.new()
	_shell.mesh = IceBlock.shape()
	_shell.material_override = Fx.ice_material(ICE_ALPHA)
	_shell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var full := Vector3(ICE_HALF_WIDTH, head_height() + ICE_ABOVE, ICE_HALF_WIDTH)
	add_child(_shell)
	_shell.scale = Vector3(full.x, 0.01, full.z)
	_shell.create_tween().tween_property(_shell, "scale", full, ICE_GROW) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _remove_shell() -> void:
	if _shell != null:
		_shell.queue_free()
		_shell = null


func is_invulnerable() -> bool:
	return is_in_ice() or super()


func is_steady() -> bool:
	return is_in_ice()


func apply_stun(duration: float) -> bool:
	return false if is_in_ice() else super(duration)


func break_guard(seconds: float) -> bool:
	return false if is_in_ice() else super(seconds)


## Taken off the map in its ice, its warning goes with it.
func _exit_tree() -> void:
	_leaving = true
	super()
	_leaving = false


## Nothing but its end cuts the ice short.
func cancel_skill(cooldown: float = OPENING_DELAY) -> void:
	if is_in_ice() and not is_dead and not _leaving:
		return
	super(cooldown)


func _on_skill_cancelled() -> void:
	_remove_shell()


## It starts its ice on a blow, never by itself.
func _may_use_skill() -> bool:
	return false
