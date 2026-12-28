extends "res://levels/cave/enemies/cave_enemy.gd"
## Fallen barbarian. Near the commander it rears back (red circle), bores in on them whirling the axe all round it,
## and ends the whirl with a chop whose split runs on through the floor (axe_split.gd): get out of the circle, then
## out of the strip. The whirl is turned here, not played from the spin clip, whose turned hips stayed turned and
## left it walking backwards.
## An elite under half its HP goes berserk: it whirls after the commander for a few seconds, and is dizzy after it.

const Fx := preload("res://levels/cave/enemies/cave_fx.gd")
const AxeSplit := preload("res://levels/cave/enemies/axe_split.gd")

const SPIN_TURNS := 4.0
## The whirl stops closing in this near the commander.
const SPIN_CLOSE := 1.1
## The blade's trail: how high it hangs, the angle each of its two crescents covers and how deep they are.
const TRAIL_HEIGHT := 1.1
const TRAIL_ARC := 2.2
const TRAIL_DEPTH := 0.42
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
## The ground the whirl reaches and the trail of the blade, while it whirls.
var _whirl_look: Node3D
var _split_way := Vector3.FORWARD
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
	warn_circle(&"barbarian_spin", global_position, sized(_barbarian_data().berserk_radius),
			_barbarian_data().berserk_windup)
	play_anim(CHOP_CLIP, 0.45 / _barbarian_data().berserk_windup)
	Fx.flash(get_parent(), global_position + Vector3.UP * 1.4, RAGE, 4.0, 0.5)
	Fx.ring(get_parent(), global_position, 3.0, RAGE, 0.5)
	_sound_attack(&"brute_raise")


func _tick_berserk(delta: float) -> void:
	var numbers := _barbarian_data()
	var model := get_node(^"Model") as Node3D
	var look := model.get_node(^"Look") as Node3D
	var since := skill_time - numbers.berserk_windup
	var radius := sized(numbers.berserk_radius)
	if since < 0.0:
		model.rotation.x = -0.3 * smoothstep(0.0, 1.0, skill_time / numbers.berserk_windup)
		return
	if since < numbers.berserk_seconds:
		if not _whirling:
			_start_whirl(model, radius, RAGE)
		look.rotation.y += BERSERK_TURN * delta
		_turn_whirl_look(look.rotation.y)
		_bore_in(0.9)
		if since >= _next_hit:
			_next_hit += numbers.berserk_tick
			Fx.arc(get_parent(), global_position + Vector3.UP * 1.1, look.rotation.y, radius, RAGE, 330.0, 0.1, 0.45,
					0.4)
			Fx.cloud(get_parent(), global_position + Vector3.UP * 0.2, 1.2, 6, 0.6, Color(0.75, 0.8, 0.9))
			_sound_attack(&"enemy_swing")
			strike_hero(global_position, radius, numbers.berserk_damage, 0.0)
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


func _start_whirl(model: Node3D, radius: float, color: Color) -> void:
	_whirling = true
	_warnings.clear()
	_pass_through_commander()
	model.rotation.x = 0.12
	play_anim(REACH_CLIP)
	if anim_player != null:
		anim_player.seek(REACH_AT, true)
		anim_player.pause()
	_whirl_look = Node3D.new()
	add_child(_whirl_look)
	# Both move with it: the ground it can reach, and two crescents chasing the axe head.
	var ring := _add_band(Fx._band(0.0, TAU, 0.0, 1.0, false), Color(color, 0.6), radius)
	ring.position.y = 0.07
	var blade := Fx._band(0.0, TRAIL_ARC, 1.0 - TRAIL_DEPTH, 1.0, true)
	for side in 2:
		var trail := _add_band(blade, Color(color, 0.9), radius * 0.8)
		trail.position.y = TRAIL_HEIGHT
		trail.rotation.y = PI * side


## A flat band of the whirl's, metres across whatever the unit's own size.
func _add_band(mesh: Mesh, color: Color, metres: float) -> MeshInstance3D:
	var band := MeshInstance3D.new()
	band.mesh = mesh
	band.material_override = Fx.glow_material(color)
	band.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	band.add_to_group(HitReactionManager.NO_FLASH_GROUP)
	_whirl_look.add_child(band)
	band.scale = Vector3.ONE * metres / scale.x
	return band


func _turn_whirl_look(yaw: float) -> void:
	if is_instance_valid(_whirl_look):
		# The trail follows the body round, whichever way the unit walks.
		_whirl_look.rotation.y = yaw


## Walks at the commander until it is close.
func _bore_in(close: float) -> void:
	var hero := _get_valid_commander()
	if hero != null and flat_distance(hero.global_position) > close:
		walk_to(hero.global_position)


func _move_speed() -> float:
	if skill == BERSERK:
		return _barbarian_data().berserk_speed * get_slow_factor()
	return _barbarian_data().spin_advance * get_slow_factor() if _whirling else super()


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
	_whirling = false
	warn_circle(&"barbarian_spin", global_position, sized(_barbarian_data().spin_radius), _barbarian_data().windup)
	# The clip's first half raises the axe.
	play_anim(CHOP_CLIP, 0.45 / _barbarian_data().windup)


func _tick_skill(delta: float) -> void:
	if skill == BERSERK:
		_tick_berserk(delta)
		return
	var numbers := _barbarian_data()
	var model := get_node(^"Model") as Node3D
	if skill_time < numbers.windup:
		model.rotation.x = -0.3 * smoothstep(0.0, 1.0, skill_time / numbers.windup)
		return
	var spun := (skill_time - numbers.windup) / numbers.spin_seconds
	if spun < 1.0:
		_tick_whirl(model, spun)
		return
	if _stage == 1:
		_raise_for_chop()
	var after := skill_time - numbers.windup - numbers.spin_seconds
	model.rotation.x = -0.35 * smoothstep(0.0, 1.0, after / numbers.chop_wait) if not _chopped else 0.3
	if not _chopped and after >= numbers.chop_wait:
		_chop()
	if after >= numbers.chop_wait + numbers.recover:
		_stand_straight()
		end_skill(numbers.spin_cooldown)


func _tick_whirl(model: Node3D, spun: float) -> void:
	var numbers := _barbarian_data()
	var radius := sized(numbers.spin_radius)
	if _stage == 0:
		_stage = 1
		_start_whirl(model, radius, EMBER)
	var look := model.get_node(^"Look") as Node3D
	look.rotation.y = TAU * SPIN_TURNS * spun
	_turn_whirl_look(look.rotation.y)
	model.rotation.x = 0.12
	_bore_in(SPIN_CLOSE)
	if _hits < numbers.spin_hits and spun >= (_hits + 0.15) / numbers.spin_hits:
		_hits += 1
		Fx.arc(get_parent(), global_position + Vector3.UP * 1.1, rotation.y, radius, EMBER, 320.0, 0.12, 0.4, 0.35)
		Fx.cloud(get_parent(), global_position + Vector3.UP * 0.2, radius * 0.6, 8, 0.7, Color(0.75, 0.8, 0.9))
		_sound_attack(&"enemy_swing")
		strike_hero(global_position, radius, numbers.spin_damage, 0.0)


## The whirl ends facing the commander, the axe going up: the circle it will hit and the strip its split will run.
func _raise_for_chop() -> void:
	var numbers := _barbarian_data()
	_stage = 2
	_end_whirl()
	var hero := _get_valid_commander()
	if hero != null:
		face(hero.global_position)
	_split_way = _facing()
	var radius := sized(numbers.spin_radius)
	warn_circle(&"barbarian_spin", global_position, radius, numbers.chop_wait)
	warn_line(&"barbarian_split", _split_way, radius + numbers.split_reach, sized(numbers.split_width),
			numbers.chop_wait)
	_sound_attack(&"brute_raise")
	play_anim(CHOP_CLIP, 0.55 / numbers.chop_wait)


func _chop() -> void:
	var numbers := _barbarian_data()
	var radius := sized(numbers.spin_radius)
	_chopped = true
	_warnings.clear()
	var holder := get_parent()
	var ahead := global_position + _split_way * 1.4
	Fx.arc(holder, global_position + Vector3.UP * 1.3, rotation.y, 2.4, EMBER, 120.0, PI / 2.2)
	Fx.cracks(holder, ahead, radius)
	Fx.ring(holder, ahead, radius, EMBER)
	Fx.shards(holder, ahead + Vector3.UP * 0.3, 14, 2.4, 0.32)
	EventBus.screen_shake_requested.emit(0.3, &"cave_enemy")
	_sound_attack(&"brute_shock")
	var split := AxeSplit.new()
	split.setup(self, numbers, _blow_from + _split_way * (radius + AxeSplit.BODY), _split_way,
			maxi(1, roundi(hit_damage() * numbers.split_damage)), skill_size_mult())
	holder.add_child(split)
	strike_hero(global_position, radius, numbers.chop_damage, numbers.chop_knockback)


## The axe out of its spin: the body held straight again and the trail gone.
func _end_whirl() -> void:
	_whirling = false
	velocity.x = 0.0
	velocity.z = 0.0
	(get_node(^"Model/Look") as Node3D).rotation.y = 0.0
	_pass_through_done()
	if is_instance_valid(_whirl_look):
		_whirl_look.queue_free()
	_whirl_look = null


func _stand_straight() -> void:
	(get_node(^"Model") as Node3D).rotation = Vector3.ZERO
	_end_whirl()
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
