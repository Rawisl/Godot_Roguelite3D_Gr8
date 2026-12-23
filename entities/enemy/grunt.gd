extends SkillEnemy
## The Grunt. An elite one has a skill of two blows at the commander: a wide cone slash, then a
## straight stab aimed anew.

const SLASH_CLIP := &"melee/Melee_1H_Attack_Slice_Horizontal"
const STAB_CLIP := &"melee/Melee_1H_Attack_Stab"
## Second of each clip where the blade passes in front.
const SLASH_HIT := 0.27
const STAB_HIT := 0.42
## Seconds the slash carries on before the stab is wound up.
const SLASH_FOLLOW := 0.15

enum Step { SLASH, STAB }

var _step := Step.SLASH
var _step_time := 0.0
var _struck := false
var _way := Vector3.FORWARD


func _try_skill() -> void:
	if not has_skill():
		return
	if hero_within(data.skill.cast_range) == null:
		return
	start_skill(&"blade_combo")
	_begin_slash()


func _tick_skill(delta: float) -> void:
	_step_time += delta
	if _step == Step.SLASH:
		_tick_slash()
		return
	_tick_stab()


func _tick_slash() -> void:
	var numbers := data.skill as GruntSkillData
	if not _struck and _step_time >= numbers.slash_windup:
		_struck = true
		_warnings.clear()
		_play_on()
		strike_cone(_way, numbers.slash_reach, numbers.slash_arc_deg, numbers.slash_damage, data.knockback_force)
	if _struck and _step_time >= numbers.slash_windup + SLASH_FOLLOW:
		_begin_stab()


func _tick_stab() -> void:
	var numbers := data.skill as GruntSkillData
	if not _struck and _step_time >= numbers.stab_windup:
		_struck = true
		_warnings.clear()
		_play_on()
		strike_line(_way, numbers.stab_reach, numbers.stab_width, numbers.stab_damage, data.knockback_force)
	if _struck and _step_time >= numbers.stab_windup + numbers.recover:
		end_skill(numbers.cooldown)


func _begin_slash() -> void:
	var numbers := data.skill as GruntSkillData
	_begin_step(Step.SLASH)
	warn_cone(&"grunt_slash", _way, numbers.slash_reach, numbers.slash_arc_deg, numbers.slash_windup)
	_play_timed(SLASH_CLIP, SLASH_HIT, numbers.slash_windup)


func _begin_stab() -> void:
	var numbers := data.skill as GruntSkillData
	if _get_valid_commander() == null:
		end_skill(numbers.cooldown)
		return
	_begin_step(Step.STAB)
	warn_line(&"grunt_stab", _way, numbers.stab_reach, numbers.stab_width, numbers.stab_windup)
	_play_timed(STAB_CLIP, STAB_HIT, numbers.stab_windup)


func _begin_step(step: Step) -> void:
	_step = step
	_step_time = 0.0
	_struck = false
	var hero := _get_valid_commander()
	if hero != null:
		face(hero.global_position)
	_way = _facing()


## Plays clip from the top so that its hit_time second comes after seconds.
func _play_timed(clip: StringName, hit_time: float, seconds: float) -> void:
	play_anim(clip, hit_time / maxf(seconds, 0.05))
	if anim_player != null and anim_player.current_animation == clip:
		anim_player.seek(0.0, true)


## The rest of the swing goes at its own pace.
func _play_on() -> void:
	_base_anim_speed = 1.0
	_update_anim_speed()


func _exit_tree() -> void:
	cancel_skill()
