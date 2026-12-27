extends "res://levels/cave/enemies/cave_enemy.gd"
## Fallen barbarian. Up close it rears back (red circle), whirls the axe all round it and ends the
## whirl with a chop that splits the floor. The whirl is turned here, not played from the spin clip,
## whose turned hips stayed turned and left it walking backwards.
## An elite under half its HP goes berserk: it whirls after the commander for a few seconds, and is dizzy after it.

const Fx := preload("res://levels/cave/enemies/cave_fx.gd")

const SPIN_TURNS := 3.0
const CHOP_CLIP := &"melee/Melee_2H_Attack_Chop"
## Held still through the whirl: the axe stretched out.
const REACH_CLIP := &"melee/Melee_2H_Attack_Slice"
const REACH_AT := 0.42
const EMBER := Color(1.0, 0.68, 0.3)

const BERSERK := &"berserk"
const RAGE := Color(1.0, 0.25, 0.12)
const BERSERK_TURN := 13.0
const DIZZY_CLIP := &"general/Idle_B"

var _berserk_left := 0.0
var _whirling := false
var _dizzy := false
var _next_hit := 0.0
var _rage_ring: MeshInstance3D
var _stars: Node3D
var _hits := 0
var _stage := 0
var _chopped := false


static var _barbarian_data_defaults: FallenBarbarianData

## This unit's numbers, from its data (FallenBarbarianData). The defaults when the data is of another kind,
## as in a preview or a test.
func _barbarian_data() -> FallenBarbarianData:
	if data is FallenBarbarianData:
		return data as FallenBarbarianData
	if _barbarian_data_defaults == null:
		_barbarian_data_defaults = FallenBarbarianData.new()
	return _barbarian_data_defaults


func _physics_process(delta: float) -> void:
	_berserk_left = maxf(0.0, _berserk_left - delta * TimeManager.arena_scale_for(self))
	super(delta)


func _goes_berserk() -> bool:
	return _berserk_left <= 0.0 and health.hp < health.max_hp * _barbarian_data().berserk_below_hp \
			and hero_within(_barbarian_data().berserk_range) != null and may_use_elite_skill(BERSERK, 0.0)


func _start_berserk() -> void:
	start_elite_skill(BERSERK)
	_whirling = false
	_dizzy = false
	_next_hit = 0.0
	warn_circle(&"barbarian_spin", global_position, _barbarian_data().berserk_radius, _barbarian_data().berserk_windup)
	play_anim(CHOP_CLIP, 0.45 / _barbarian_data().berserk_windup)
	Fx.flash(get_parent(), global_position + Vector3.UP * 1.4, RAGE, 4.0, 0.5)
	Fx.ring(get_parent(), global_position, 3.0, RAGE, 0.5)
	_sound_attack(&"brute_raise")


func _tick_berserk(delta: float) -> void:
	var numbers := _barbarian_data()
	var model := get_node(^"Model") as Node3D
	var look := model.get_node(^"Look") as Node3D
	var since := skill_time - numbers.berserk_windup
	if since < 0.0:
		model.rotation.x = -0.3 * smoothstep(0.0, 1.0, skill_time / numbers.berserk_windup)
		return
	if since < numbers.berserk_seconds:
		if not _whirling:
			_start_whirl(model)
		look.rotation.y += BERSERK_TURN * delta
		var hero := _get_valid_commander()
		if hero != null and flat_distance(hero.global_position) > 0.9:
			walk_to(hero.global_position)
		if since >= _next_hit:
			_next_hit += numbers.berserk_tick
			Fx.arc(get_parent(), global_position + Vector3.UP * 1.1, look.rotation.y, numbers.berserk_radius, RAGE,
					330.0, 0.1, 0.45, 0.4)
			Fx.cloud(get_parent(), global_position + Vector3.UP * 0.2, 1.2, 6, 0.6, Color(0.75, 0.8, 0.9))
			_sound_attack(&"enemy_swing")
			strike_hero(global_position, numbers.berserk_radius, numbers.berserk_damage, 0.0)
		return
	if not _dizzy:
		_dizzy = true
		_stand_straight()
		play_anim(DIZZY_CLIP, 1.6)
		# Its own stars: the halo of Enemy is for a unit that is stunned.
		_stars = StunStars.new()
		_stars.add_to_group(HitReactionManager.NO_FLASH_GROUP)
		add_child(_stars)
		_stars.position.y = head_height()
	model.rotation.z = 0.16 * sin(skill_time * 6.0)
	if since >= numbers.berserk_seconds + numbers.dizzy_seconds:
		_stand_straight()
		_berserk_left = numbers.berserk_cooldown
		end_skill(SkillEnemy.OPENING_DELAY)


func _start_whirl(model: Node3D) -> void:
	_whirling = true
	_warnings.clear()
	_pass_through_commander()
	model.rotation.x = 0.12
	play_anim(REACH_CLIP)
	if anim_player != null:
		anim_player.seek(REACH_AT, true)
		anim_player.pause()
	# The ground it can reach, moving with it.
	_rage_ring = MeshInstance3D.new()
	_rage_ring.mesh = Fx._band(0.0, TAU, 0.0, 1.0, false)
	_rage_ring.material_override = Fx.glow_material(Color(RAGE, 0.75))
	_rage_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_rage_ring.add_to_group(HitReactionManager.NO_FLASH_GROUP)
	add_child(_rage_ring)
	_rage_ring.position.y = 0.07
	_rage_ring.scale = Vector3.ONE * _barbarian_data().berserk_radius / scale.x


func _move_speed() -> float:
	return _barbarian_data().berserk_speed * get_slow_factor() if skill == BERSERK else super()


func _try_skill() -> void:
	if _goes_berserk():
		_start_berserk()
		return
	var hero := hero_within(_barbarian_data().spin_range)
	if hero == null:
		return
	start_skill(&"spin")
	face(hero.global_position)
	_hits = 0
	_stage = 0
	_chopped = false
	warn_circle(&"barbarian_spin", global_position, _barbarian_data().spin_radius, _barbarian_data().windup)
	# The clip's first half raises the axe.
	play_anim(CHOP_CLIP, 0.45 / _barbarian_data().windup)


func _tick_skill(delta: float) -> void:
	if skill == BERSERK:
		_tick_berserk(delta)
		return
	var model := get_node(^"Model") as Node3D
	var look := model.get_node(^"Look") as Node3D
	var holder := get_parent()
	if skill_time < _barbarian_data().windup:
		model.rotation.x = -0.3 * smoothstep(0.0, 1.0, skill_time / _barbarian_data().windup)
		return
	var spun := (skill_time - _barbarian_data().windup) / _barbarian_data().spin_seconds
	if spun < 1.0:
		if _stage == 0:
			_stage = 1
			play_anim(REACH_CLIP)
			if anim_player != null:
				anim_player.seek(REACH_AT, true)
				anim_player.pause()
		look.rotation.y = TAU * SPIN_TURNS * spun
		model.rotation.x = 0.12
		if _hits < _barbarian_data().spin_hits and spun >= (_hits + 0.15) / _barbarian_data().spin_hits:
			_hits += 1
			Fx.arc(holder, global_position + Vector3.UP * 1.1, rotation.y, _barbarian_data().spin_radius,
					EMBER, 320.0, 0.12, 0.4, 0.35)
			Fx.cloud(holder, global_position + Vector3.UP * 0.2, _barbarian_data().spin_radius * 0.6, 12, 0.7,
					Color(0.75, 0.8, 0.9))
			strike_hero(global_position, _barbarian_data().spin_radius, _barbarian_data().spin_damage, 0.0)
		return
	if _stage == 1:
		_stage = 2
		look.rotation.y = 0.0
		play_anim(CHOP_CLIP, 1.2)
		if anim_player != null:
			anim_player.seek(0.5, true)
	var after := skill_time - _barbarian_data().windup - _barbarian_data().spin_seconds
	model.rotation.x = -0.2 if after < _barbarian_data().chop_wait * 0.6 else 0.3
	if not _chopped and after >= _barbarian_data().chop_wait:
		_chopped = true
		var ahead := global_position + _facing() * 1.4
		Fx.arc(holder, global_position + Vector3.UP * 1.3, rotation.y, 2.2, EMBER, 120.0, PI / 2.2)
		Fx.cracks(holder, ahead, 2.4)
		Fx.ring(holder, ahead, _barbarian_data().spin_radius, EMBER)
		Fx.shards(holder, ahead + Vector3.UP * 0.3, 10, 2.0, 0.3)
		EventBus.screen_shake_requested.emit(0.2, &"cave_enemy")
		strike_hero(global_position, _barbarian_data().spin_radius, _barbarian_data().chop_damage,
				_barbarian_data().chop_knockback)
	if after >= _barbarian_data().recover:
		_stand_straight()
		end_skill(_barbarian_data().spin_cooldown)


func _stand_straight() -> void:
	(get_node(^"Model") as Node3D).rotation = Vector3.ZERO
	(get_node(^"Model/Look") as Node3D).rotation.y = 0.0
	_pass_through_done()
	if is_instance_valid(_rage_ring):
		_rage_ring.queue_free()
	_rage_ring = null
	if is_instance_valid(_stars):
		_stars.queue_free()
	_stars = null


## Braced for the whirl: the fox's blows neither shove it out of reach nor break it off.
func is_steady() -> bool:
	return skill == &"spin" or skill == BERSERK


func _on_skill_cancelled() -> void:
	if skill == BERSERK:
		_berserk_left = _barbarian_data().berserk_cooldown
	_stand_straight()
