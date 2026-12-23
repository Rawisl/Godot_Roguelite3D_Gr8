extends SkillEnemy
## The Grunt. An elite one has a skill of two blows at the commander: a wide cone slash, then a
## straight stab aimed anew.

const SLASH_CLIP := &"melee/Melee_1H_Attack_Slice_Horizontal"
const STAB_CLIP := &"melee/Melee_1H_Attack_Stab"
const Fx := preload("res://art/vfx/enemy_move_fx.gd")
const SLASH_LOOK := preload("res://art/materials/enemy_slash_grunt.tres")
## Metres over the floor of the blows, and seconds before the stab at which the arc folds to a point.
const BLADE_HEIGHT := 0.95
const FOLD_TIME := 0.09
## Degrees the plain diagonal swing falls from its start on the left to its end on the right.
const SWING_TILT := 23.0

## Second of each clip where the blade passes in front.
const SLASH_HIT := 0.27
const STAB_HIT := 0.42
## How fast the slash plays out before the stab is wound up.
const SLASH_FOLLOW := 2.2

enum Step { SLASH, STAB }

var _step := Step.SLASH
var _step_time := 0.0
var _struck := false
var _way := Vector3.FORWARD
var _glint: Node3D
var _folded := false


## The plain swing: a thin arc close to the blade, nothing more. A cave unit in this scene has its own.
func _execute_melee_strike() -> void:
	super()
	if data == null or data.skill == null:
		return
	Fx.slash(get_parent(), _blow_at(), rotation.y, _melee_reach(), data.attack_arc_deg, SLASH_LOOK, is_elite, 0.16, 0.1, 0.55,
			SWING_TILT)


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
		follow_through(SLASH_FOLLOW)
		Fx.slash(get_parent(), _blow_at(), atan2(_way.x, _way.z), numbers.slash_reach, numbers.slash_arc_deg,
				SLASH_LOOK, true, 0.45)
		_sound_attack(&"grunt_slash")
		_spark(strike_cone(_way, numbers.slash_reach, numbers.slash_arc_deg, numbers.slash_damage, data.knockback_force))
	if _struck and is_clip_done():
		_begin_stab()


func _tick_stab() -> void:
	var numbers := data.skill as GruntSkillData
	if not _folded and _step_time >= numbers.stab_windup - FOLD_TIME:
		_folded = true
		_fold_arc(numbers)
	if not _struck and _step_time >= numbers.stab_windup:
		_struck = true
		_warnings.clear()
		follow_through()
		_show_stab(numbers)
		_sound_attack(&"grunt_stab")
		_spark(strike_line(_way, numbers.stab_reach, numbers.stab_width, numbers.stab_damage, data.knockback_force))
	if _struck and _step_time >= numbers.stab_windup + numbers.recover and is_clip_done():
		end_skill(numbers.cooldown)


func _begin_slash() -> void:
	var numbers := data.skill as GruntSkillData
	_sound_attack(&"grunt_windup")
	_begin_step(Step.SLASH)
	warn_cone(&"grunt_slash", _way, numbers.slash_reach, numbers.slash_arc_deg, numbers.slash_windup)
	act(SLASH_CLIP, SLASH_HIT, numbers.slash_windup)
	_glint = Fx.glint(Fx.weapon_of(get_node_or_null(^"Model")), 0.55, numbers.slash_windup)


func _begin_stab() -> void:
	var numbers := data.skill as GruntSkillData
	if _get_valid_commander() == null:
		end_skill(numbers.cooldown)
		return
	_begin_step(Step.STAB)
	warn_line(&"grunt_stab", _way, numbers.stab_reach, numbers.stab_width, numbers.stab_windup)
	act(STAB_CLIP, STAB_HIT, numbers.stab_windup)


func _begin_step(step: Step) -> void:
	_step = step
	_step_time = 0.0
	_struck = false
	_folded = false
	var hero := _get_valid_commander()
	if hero != null:
		face(hero.global_position)
	_way = _facing()


func _blow_at() -> Vector3:
	return global_position + Vector3.UP * BLADE_HEIGHT * scale.y


## The wide arc closes in on the point of the blade, so the next blow reads as a straight one.
func _fold_arc(numbers: GruntSkillData) -> void:
	var arc := Fx.slash(get_parent(), _blow_at(), atan2(_way.x, _way.z), numbers.stab_reach * 0.5, 100.0, SLASH_LOOK, true,
			0.3, 0.01)
	arc.create_tween().tween_property(arc, "scale", Vector3(0.1, 0.4, numbers.stab_reach * 0.45), FOLD_TIME)


func _show_stab(numbers: GruntSkillData) -> void:
	var holder := get_parent()
	var from := _blow_at()
	Fx.thrust(holder, from, _way, numbers.stab_reach, numbers.stab_width, SLASH_LOOK, true)
	var side := _way.cross(Vector3.UP) * numbers.stab_width * 0.5
	for offset: Vector3 in [side, -side]:
		Fx.cut(holder, from + offset + _way * 0.6, from + offset + _way * numbers.stab_reach * 0.85, 0.1, SLASH_LOOK, 0.07, 0.0)
	var ground := global_position
	Fx.scar(holder, ground + _way * numbers.stab_reach * 0.55, ground + _way * numbers.stab_reach, 0.14)


func _spark(landed: bool) -> void:
	var hero := _get_valid_commander()
	if landed and hero != null:
		Fx.star(get_parent(), hero.global_position + Vector3.UP, 0.9)


func _on_skill_cancelled() -> void:
	if is_instance_valid(_glint):
		_glint.queue_free()


func _exit_tree() -> void:
	cancel_skill()
