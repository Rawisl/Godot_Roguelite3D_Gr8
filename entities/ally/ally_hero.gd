class_name AllyHero
extends CharacterBody3D
## A hero that fights beside the commander: a basic attack and three skills. It fights by itself, in its zone or all
## over the map (AllyAutoFighter). Enemies fight it as they fight the commander (BattleSide). Struck down, it comes back
## to its zone after AllyRules.revive_time while it has lives left.
## AllySquad makes it and tells the HUD about it.

signal fell
signal returned
## It took up its rest or gave it up, on its own when it falls on the way.
signal rest_changed(on: bool)

const RULES: AllyRules = preload("res://data/config/ally_rules.tres")
const ANIM_IDLE := &"general/Idle_A"
const ANIM_RUN := &"move/Running_A"
const ANIM_HIT := &"general/Hit_A"
const ANIM_DEATH := &"general/Death_A"
const ANIM_RISE := &"general/Spawn_Ground"
const SKILL_CLIPS: Dictionary[StringName, StringName] = {
	&"whirlwind": &"melee/Melee_2H_Attack_Spinning",
	&"sword_wave": &"melee/Melee_2H_Attack_Slice",
	&"spirit_shield": &"melee/Melee_Block",
}
const BLEND := 0.15
const TURN_RATE := 14.0
const KNOCKBACK_TIME := 0.2
## Game seconds a fallen ally lies there before it is out of sight.
const LIE_TIME := 1.6

var data: AllyData
var level := 1
var is_dead := false
var respawn_left := 0.0
## Lives left on its card. AllySquad takes one as it falls; at 0 it stays down.
var lives := 1
## Spirit Shield works on this, as on the commander's.
var shield := CommanderShield.new()
var aim_dir := Vector3.FORWARD
var aim_point := Vector3.INF
## True during a cast: what looks at the caster reads it.
var is_using_skill := false
var fighter: AllyAutoFighter
## Told to rest: on its way to the fortress quarter or inside (is_inside).
var wants_rest := false
var is_inside := false

var _anim: AnimationPlayer
var _cooldowns: Array[float] = []
var _swing_left := 0.0
var _blow_left := -1.0
var _swing_dir := Vector3.FORWARD
var _swing := 0
var _cast_left := 0.0
var _stun_left := 0.0
var _knock := Vector3.ZERO
var _knock_left := 0.0
var _down_for := 0.0
## Where it lies down in the quarter, and where it went in.
var _bed := Vector3.ZERO
var _went_in := Vector3.ZERO
var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var _query := HitboxQuery.new(HitboxQuery.ENEMY_HURT_LAYER)

@onready var health: HealthComponent = %Health
@onready var _pivot: Node3D = %AimPivot
@onready var _hurt_box: Area3D = %HurtBox


## Call before it goes into the tree. home is where its zone starts out.
func setup(p_data: AllyData, home: Vector3, p_seed: int) -> void:
	data = p_data
	position = home
	fighter = AllyAutoFighter.new(self, home, p_seed)
	_cooldowns.resize(data.skills.size())
	_cooldowns.fill(0.0)


func _ready() -> void:
	_join_side()
	health.max_hp = data.hp_at(level)
	health.hp = health.max_hp
	health.died.connect(_fall)
	_anim = find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	_anim.play(ANIM_IDLE)
	_query.set_shapes(HitboxQuery.make_sector_prism(data.attack_range, data.attack_arc_deg, data.hit_height))


func _exit_tree() -> void:
	_leave_side()


func set_level(value: int) -> void:
	level = value
	health.set_max_hp(data.hp_at(level), true)


## The Attack its damage percents are read against (DamageInfo.attack_of).
func get_attack() -> float:
	return data.attack_at(level)


func cooldown_left(index: int) -> float:
	return _cooldowns[index]


## False for a skill that is not open yet or a slot with none.
func can_cast(index: int) -> bool:
	return data.skill_at(index) != null and data.is_skill_open(index, level)


## Metres from it a target may be for the skill to be worth casting.
func skill_reach(index: int) -> float:
	var skill := data.skills[index]
	match skill.id:
		&"sword_wave":
			return SwordWaveSkill.reach(skill.get_value(&"range", 1)) * RULES.around_share
		&"spirit_shield":
			return skill.get_value(&"burst_radius", 1) * RULES.around_share
	return skill.get_value(&"radius", 1) * RULES.around_share


## True while enemies may go for it.
func can_be_fought() -> bool:
	return not is_dead and not is_inside and is_inside_tree()


func is_untouchable() -> bool:
	return is_dead or is_inside


## Sends it to rest: it walks to door, goes into the quarter there and lies up at bed, out of the fight, getting back
## AllyRules.rest_heal of its HP a second for as long as it is left there.
func go_to_rest(door: Vector3, bed: Vector3) -> void:
	if wants_rest or is_dead:
		return
	wants_rest = true
	_bed = bed
	fighter.shelter = door
	rest_changed.emit(true)


## Back to what it did before, from where it went in.
func end_rest() -> void:
	if not wants_rest:
		return
	wants_rest = false
	fighter.shelter = Vector3.INF
	if is_inside:
		is_inside = false
		global_position = _went_in
		reset_physics_interpolation()
		_join_side()
	fighter.set_home(fighter.home)
	rest_changed.emit(false)


func _go_inside() -> void:
	is_inside = true
	_went_in = global_position
	_leave_side()
	shield.end()
	_blow_left = -1.0
	_swing_left = 0.0
	_cast_left = 0.0
	_stun_left = 0.0
	_knock_left = 0.0
	is_using_skill = false
	velocity = Vector3.ZERO
	global_position = _bed
	reset_physics_interpolation()
	_anim.play(ANIM_IDLE, BLEND)


func _join_side() -> void:
	add_to_group(BattleSide.ALLY_GROUP)
	if not BattleSide.ally_heroes.has(self):
		BattleSide.ally_heroes.append(self)
	_hurt_box.collision_layer = HitboxQuery.COMMANDER_HURT_LAYER


func _leave_side() -> void:
	remove_from_group(BattleSide.ALLY_GROUP)
	BattleSide.ally_heroes.erase(self)
	_hurt_box.set_deferred(&"collision_layer", 0)


func _physics_process(delta: float) -> void:
	var pace := TimeManager.arena_scale_for(self)
	delta *= pace
	if is_dead:
		_lie(delta)
		return
	_tick(delta)
	if is_inside:
		health.heal_fractional(health.max_hp * RULES.rest_heal * delta)
		if not _anim.is_playing():
			_anim.play(ANIM_IDLE)
		return
	if wants_rest and AllyAutoFighter._flat(global_position, fighter.shelter) <= RULES.door_reach:
		_go_inside()
		return
	var way := Vector3.ZERO
	if _stun_left <= 0.0 and _may_act():
		fighter.think(delta)
		_aim()
		_run_command(fighter.next_command(_busy_left))
		if not _is_rooted():
			way = fighter.steer
	var walk := way * data.move_speed + (_knock if _knock_left > 0.0 else Vector3.ZERO)
	velocity.x = walk.x * pace
	velocity.z = walk.z * pace
	velocity.y = 0.0 if is_on_floor() else velocity.y - _gravity * delta
	var before := global_position
	move_and_slide()
	_keep_out_of_spawn_zones(before)
	_turn(way, delta)
	_show_walk(way)


## A cast and a swing hold it where it stands. One that shoots walks on as soon as the shot is off.
func _is_rooted() -> bool:
	return _cast_left > 0.0 or (_swing_left > 0.0 and (data.shot == null or _blow_left >= 0.0))


## The commander's rule: whole battles, the PREP between waves included, and scenes with no waves.
func _may_act() -> bool:
	return GameState.wave_state in [&"", &"PREP", &"COMBAT", &"BOSS_COMBAT", &"HAZARD_TRIAL"]


func _tick(delta: float) -> void:
	for index in _cooldowns.size():
		_cooldowns[index] = maxf(0.0, _cooldowns[index] - delta)
	_stun_left = maxf(0.0, _stun_left - delta)
	_knock_left = maxf(0.0, _knock_left - delta)
	_cast_left = maxf(0.0, _cast_left - delta)
	is_using_skill = _cast_left > 0.0
	_swing_left = maxf(0.0, _swing_left - delta)
	if _blow_left >= 0.0:
		_blow_left -= delta
		if _blow_left < 0.0:
			_strike()


## At the target it fights.
func _aim() -> void:
	aim_point = fighter.aim_point()
	var to := aim_point - global_position if aim_point.is_finite() else Vector3.ZERO
	to.y = 0.0
	if to.length_squared() > 0.0001:
		aim_dir = to.normalized()


func _busy_left(command: StringName) -> float:
	if command == &"attack":
		return maxf(_swing_left, _cast_left)
	var index := SkillRunner.SLOT_IDS.find(command)
	# An ally has no dodge and no Battlecry.
	if not can_cast(index):
		return INF
	# A cast cuts the end of a swing short, but not the swing before its blow.
	return maxf(maxf(_cooldowns[index], _cast_left), _blow_left)


func _run_command(command: StringName) -> void:
	if command == &"attack":
		_start_swing()
	elif command != &"":
		cast(SkillRunner.SLOT_IDS.find(command))


func _start_swing() -> void:
	_swing_dir = aim_dir
	_swing_left = data.attack_interval
	_blow_left = data.attack_windup
	_play(data.attack_clips[_swing], data.attack_interval)
	_swing = (_swing + 1) % data.attack_clips.size()


func _strike() -> void:
	var from := Transform3D(Basis.looking_at(_swing_dir, Vector3.UP), global_position)
	var targets := SkillGeometry.damageable(_query.hit(get_world_3d().direct_space_state, from))
	targets.sort_custom(func(a: Node3D, b: Node3D) -> bool:
		return a.global_position.distance_squared_to(global_position) < b.global_position.distance_squared_to(global_position))
	EventBus.sfx_requested.emit(&"enemy_swing", global_position, -1)
	if data.shot != null:
		_shoot(targets[0] if not targets.is_empty() else null)
		return
	for i in mini(targets.size(), data.attack_max_targets):
		land_blow(targets[i], targets[i].global_position - global_position)


## The basic attack reaches a target, by the weapon or by a shot (AllyShot).
func land_blow(target: Node3D, way: Vector3) -> void:
	way.y = 0.0
	var info := DamageInfo.outgoing(get_attack() * data.attack_pct / 100.0, 1.0, data.damage_type, self, 0.0,
			way.normalized() if not way.is_zero_approx() else _swing_dir)
	info.poise_damage = data.attack_poise
	info.sword_knockback = data.attack_push
	info.is_ranged = data.shot != null
	target.call(&"take_damage", info.caused_by(data.id))


## Shoots at the target it fights, else at the nearest one ahead, else as far as it reaches.
func _shoot(ahead: Node3D) -> void:
	var target := fighter.target if is_instance_valid(fighter.target) else ahead
	var from := global_position + Vector3.UP * data.shot_height
	var to := AllyShot.aim_at(target, from) if target != null else from + _swing_dir * data.attack_range
	var shot := data.shot.instantiate() as AllyShot
	get_parent().add_child(shot)
	shot.launch(from, to, 1, self, data.damage_type, false, 0.0, target, data.shot_speed)


## Casts one of its skills where it aims, whatever is left of the cooldown.
func cast(index: int) -> void:
	var skill := data.skill_at(index)
	if skill == null:
		return
	_cooldowns[index] = data.skill_cooldowns[index]
	_swing_left = 0.0
	_blow_left = -1.0
	_cast_left = data.cast_time
	is_using_skill = true
	_swing_dir = aim_dir
	_play(SKILL_CLIPS.get(skill.id, data.attack_clips[0]), data.cast_time)
	match skill.id:
		&"whirlwind":
			WhirlwindSkill.cast(self, skill, 1)
		&"sword_wave":
			SwordWaveSkill.cast(self, skill, 1, 1.0, aim_dir)
		&"spirit_shield":
			TimedSkill.spawn(SpiritShieldSkill.new(), self, skill, 1, 1.0, global_position)
		_:
			push_warning("AllyHero: no ally can cast %s yet" % skill.id)
	EventBus.ally_skill_cast.emit(self, skill.id, 1, aim_dir)


func take_damage(damage_input: Variant) -> void:
	if is_untouchable() or GameState.wave_state == &"BOSS_INTRO":
		return
	var info := damage_input as DamageInfo if damage_input is DamageInfo else null
	if info == null:
		if not damage_input is int:
			return
		info = DamageInfo.new(damage_input, Enums.DamageType.PHYSICAL)
	if BattleSide.is_hero_side(info.source) or (not info.is_true and shield.absorb(info, self)):
		return
	var amount := GameModeData.scale_hit(info, GameModeData.of_run(get_tree()).commander_hit_mult(info))
	if not info.is_true and amount > 0 and info.source is Enemy:
		amount = maxi(1, roundi(amount * (info.source as Enemy).get_weaken_mult()))
	if info.hp_share > 0.0 and amount > 0:
		amount = maxi(1, roundi(health.max_hp * info.hp_share))
	health.take_damage(DamageInfo.new(amount, info.damage_type, info.source, info.knockback_force, info.hit_direction).caused_by(info.cause))
	if is_dead:
		return
	var push := info.hit_direction
	push.y = 0.0
	if info.knockback_force > 0.0 and not push.is_zero_approx():
		_knock = push.normalized() * info.knockback_force / KNOCKBACK_TIME
		_knock_left = KNOCKBACK_TIME
	if _swing_left <= 0.0 and _cast_left <= 0.0:
		_play(ANIM_HIT, 0.4)


func apply_stun(duration: float = 1.0) -> bool:
	if is_untouchable() or shield.guards_control():
		return false
	_stun_left = maxf(_stun_left, duration)
	_blow_left = -1.0
	return true


## Struck down: out of the fight until respawn_left runs out, for good without a life left.
func _fall() -> void:
	if is_dead:
		return
	is_dead = true
	end_rest()
	respawn_left = RULES.revive_time
	_down_for = 0.0
	shield.end()
	_leave_side()
	_blow_left = -1.0
	_swing_left = 0.0
	_cast_left = 0.0
	_stun_left = 0.0
	_knock_left = 0.0
	is_using_skill = false
	velocity = Vector3.ZERO
	_anim.play(ANIM_DEATH, BLEND)
	fell.emit()


func _lie(delta: float) -> void:
	_down_for += delta
	if _down_for >= LIE_TIME:
		hide()
	if lives <= 0:
		return
	respawn_left = maxf(0.0, respawn_left - delta)
	if respawn_left <= 0.0:
		_come_back()


func _come_back() -> void:
	is_dead = false
	global_position = fighter.home
	reset_physics_interpolation()
	fighter.set_home(fighter.home)
	_cooldowns.fill(0.0)
	_join_side()
	health.restore_state(health.max_hp, health.max_hp, 0.0)
	show()
	_play(ANIM_RISE, 0.8)
	returned.emit()


## The commander's rule for closed spawn zones: a step that would end inside one is undone.
func _keep_out_of_spawn_zones(before: Vector3) -> void:
	for zone: Area3D in get_tree().get_nodes_in_group(&"spawn_zone"):
		if not zone.get_meta(&"commander_may_enter", false) and WaveManager.is_in_zone(zone, global_position) \
				and not WaveManager.is_in_zone(zone, before):
			global_position.x = before.x
			global_position.z = before.z
			return


## Its model looks along +Z of the pivot, as the commander's.
func _turn(way: Vector3, delta: float) -> void:
	var face := _swing_dir if _is_rooted() else way
	if not face.is_zero_approx():
		_pivot.rotation.y = lerp_angle(_pivot.rotation.y, atan2(face.x, face.z), 1.0 - exp(-TURN_RATE * delta))


func _show_walk(way: Vector3) -> void:
	if _is_rooted():
		return
	if not way.is_zero_approx():
		if _anim.current_animation != ANIM_RUN:
			_anim.play(ANIM_RUN, BLEND)
	elif not _anim.is_playing() or _anim.current_animation == ANIM_RUN:
		_anim.play(ANIM_IDLE, BLEND)


## Plays a clip from its start, fitted to seconds.
func _play(clip: StringName, seconds: float) -> void:
	_anim.play(clip, 0.08, _anim.get_animation(clip).length / maxf(seconds, 0.05))
	_anim.seek(0.0, true)
