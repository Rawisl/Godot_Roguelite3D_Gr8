class_name Brute
extends SkillEnemy

## Brute enemy archetype with high health, high damage, and knockback/stun immunity.
## Charges toward its target and knocks aside obstacles along the way.
## An elite raises a shield whenever the commander comes near, on its way to the Fortress and in its
## opening rush too: it takes one blow from the front whole and answers it with a shock along the ground.

const GuardShield := preload("res://entities/enemy/skills/guard_shield.gd")

const SKILL := &"guard"
const SHOCK := &"brute_shock"
const GUARD_CLIP := &"melee/Melee_Blocking"
const SMASH_CLIP := &"melee/Melee_1H_Attack_Chop"
## Seconds into the smash clip at which the axe is up, where it is held through the wind-up, how long it
## takes to get there, and at which it meets the ground.
const SMASH_UP := 0.42
const RAISE_TIME := 0.5
const SMASH_HIT := 0.55

enum Phase { GUARD, COUNTER, RECOVER }

var _phase := Phase.GUARD
var _shield: Node3D
var _smashing := false


## The commander being near is enough: a Brute is on its way to the Fortress most of the time. An ally has no time to
## stand behind a shield.
func _may_use_skill() -> bool:
	return has_skill() and not is_ally and not in_hazard_room and not _holds_its_siege() and has_cast_room() \
			and hero_within(data.skill.cast_range) != null


func _try_skill() -> void:
	# The Hazard room keeps its plain charge.
	if not has_skill() or in_hazard_room or is_ally:
		return
	var numbers := data.skill as BruteSkillData
	var hero := hero_within(numbers.cast_range)
	if hero == null:
		return
	start_skill(SKILL)
	face(hero.global_position)
	_phase = Phase.GUARD
	_smashing = false
	_shield = GuardShield.new()
	add_child(_shield)
	_shield.build(numbers.guard_arc_deg)
	_sound_attack(&"guard_up")
	_keep_guard_clip()


func _tick_skill(delta: float) -> void:
	var numbers := data.skill as BruteSkillData
	match _phase:
		Phase.GUARD:
			_turn_to_hero(numbers.guard_turn_deg, delta)
			_keep_guard_clip()
			if skill_time >= numbers.guard_time:
				_drop_shield()
				end_skill(numbers.cooldown)
		Phase.COUNTER:
			_tick_counter(numbers)
		Phase.RECOVER:
			if skill_time >= numbers.recover and is_clip_done():
				end_skill(numbers.cooldown)


func _tick_counter(numbers: BruteSkillData) -> void:
	if not _smashing and skill_time >= numbers.counter_windup - (SMASH_HIT - SMASH_UP):
		_smashing = true
		follow_through(1.0)
	if skill_time < numbers.counter_windup:
		return
	var way := _facing()
	strike_line(way, numbers.line_length, numbers.line_width, numbers.line_damage, numbers.line_knockback)
	GuardShield.shock(get_parent(), global_position, way, numbers.line_length, numbers.line_width)
	_sound_attack(&"brute_shock")
	EventBus.screen_shake_requested.emit(0.25, SHOCK)
	_warnings.clear()
	_phase = Phase.RECOVER
	skill_time = 0.0


func _keep_guard_clip() -> void:
	if anim_player != null and anim_player.has_animation(GUARD_CLIP):
		keep_clip(GUARD_CLIP)


func _turn_to_hero(degrees: float, delta: float) -> void:
	var hero := _get_valid_commander()
	if hero == null:
		return
	var to := hero.global_position - global_position
	rotation.y = rotate_toward(rotation.y, atan2(to.x, to.z), deg_to_rad(degrees) * delta)


func take_damage(damage_input: Variant, p_damage_type: Enums.DamageType = Enums.DamageType.PHYSICAL) -> int:
	if net_link != null:
		return net_link.send_hit(damage_input as DamageInfo)
	var info: DamageInfo = damage_input if damage_input is DamageInfo else null
	if not _guard_stops(info):
		return super(damage_input, p_damage_type)
	if info.guard_break > 0.0:
		# Cut through: no shock answers it.
		_shield.shatter()
		_shield = null
		_sound_attack(&"guard_break")
		cancel_skill(skill_rest())
		EventBus.enemy_guard_broken.emit(self)
		return super(damage_input, p_damage_type)
	_on_hit_by_hero()
	EventBus.damage_immune.emit(self, info)
	_shield.shatter()
	_sound_attack(&"guard_break")
	_shield = null
	_counter()
	return 0


## True for a blow of the commander from the side the raised shield covers. Towers, hits from behind
## and burning go past it.
func _guard_stops(info: DamageInfo) -> bool:
	if info == null or skill != SKILL or _phase != Phase.GUARD or is_dead or spawn_grace or is_reviving:
		return false
	if info.is_dot or info.is_true or not info.is_from_commander():
		return false
	var from := info.source as Node3D
	if from == null:
		from = _get_valid_commander()
	if from == null:
		return false
	var to := from.global_position - global_position
	to.y = 0.0
	var arc := (data.skill as BruteSkillData).guard_arc_deg
	return to.length_squared() < 0.0001 or rad_to_deg(_facing().angle_to(to)) <= arc * 0.5


## Aims at where the commander is now and winds up the shock; the line does not turn after this.
func _counter() -> void:
	var numbers := data.skill as BruteSkillData
	var hero := _get_valid_commander()
	if hero == null:
		end_skill(numbers.cooldown)
		return
	face(hero.global_position)
	_phase = Phase.COUNTER
	skill_time = 0.0
	act(SMASH_CLIP, SMASH_UP, RAISE_TIME)
	_sound_attack(&"brute_raise")
	warn_line(SHOCK, _facing(), numbers.line_length, numbers.line_width, numbers.counter_windup)


func is_steady() -> bool:
	return skill == SKILL and _phase != Phase.RECOVER


func end_skill(cooldown: float) -> void:
	_drop_shield()
	super(cooldown)


func _drop_shield() -> void:
	if is_instance_valid(_shield):
		_shield.queue_free()
	_shield = null
