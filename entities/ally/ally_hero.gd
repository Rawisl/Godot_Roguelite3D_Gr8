class_name AllyHero
extends CharacterBody3D
## A hero that fights beside the commander: a basic attack and three skills. It fights by itself, in its zone or all
## over the map (AllyAutoFighter). Enemies fight it as they fight the commander (BattleSide). Struck down, it comes back
## to its zone after AllyRules.revive_time while it has lives left.
## AllySquad makes it and tells the HUD about it.

signal fell
signal returned
## The Healer gave it a life (lend_life).
signal life_lent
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
	&"ally_heal_field": &"ranged/Ranged_Magic_Raise",
	&"ally_blessing": &"ranged/Ranged_Magic_Summon",
	&"ally_war_taunt": &"melee/Melee_Block_Attack",
	&"ally_leap_slam": &"melee/Melee_1H_Attack_Jump_Chop",
	&"ally_revival": &"ranged/Ranged_Magic_Spellcasting_Long",
	&"ally_maelstrom": &"melee/Melee_Blocking",
	&"ally_blizzard": &"ranged/Ranged_Magic_Raise",
	&"ally_element_ball": &"ranged/Ranged_Magic_Shoot",
	&"ally_element_meteor": &"ranged/Ranged_Magic_Summon",
	&"ally_arrow_rain": &"ranged/Ranged_Bow_Release_Up",
	&"ally_pierce_arrow": &"ranged/Ranged_Bow_Draw",
	&"ally_hawk_eye": &"ranged/Ranged_Bow_Draw_Up",
}
const BLEND := 0.15
const TURN_RATE := 14.0
const KNOCKBACK_TIME := 0.2
## Game seconds a fallen ally lies there before it is out of sight.
const LIE_TIME := 1.6
## Metres its model rises in the middle of a leap, and between two looks at the ground under its way.
const LEAP_HEIGHT := 2.4
const LEAP_STEP := 0.5
## Game seconds of their walk a blizzard or an arrow rain comes down ahead of a crowd.
const ZONE_LEAD := 0.9
## Game seconds it lies there before it rises with a life the Healer lent.
const LENT_RISE_TIME := 1.5

var data: AllyData
var level := 1
var is_dead := false
var respawn_left := 0.0
## Lives left on its card. AllySquad takes one as it falls; at 0 it stays down.
var lives := 1
## One of its lives came from the Healer (lend_life): the next fall takes that one and none of its card.
var has_lent_life := false
## What the Healer's blessing does for it.
var blessing := Blessing.new()
## Share of a blow it takes while it is braced (MaelstromSkill), 1 when it is not. Braced it cannot be pushed or stunned.
var braced := 1.0
## What the hawk eye gives it (HawkEyeSkill): how much harder it hits, how much faster its skills are ready again, and the
## share of the damage it deals that it gets back as HP.
var power := 1.0
var recharge := 1.0
var lifesteal := 0.0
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
## Casts so far of each skill that has only so many in a run.
var _used: Dictionary[StringName, int] = {}
var _swing_left := 0.0
var _blow_left := -1.0
var _swing_dir := Vector3.FORWARD
var _swing := 0
var _cast_left := 0.0
var _stun_left := 0.0
var _knock := Vector3.ZERO
var _knock_left := 0.0
var _down_for := 0.0
## Where it rises with a lent life; INF when it comes back to its zone.
var _rise_at := Vector3.INF
var _leap_left := 0.0
var _leap_time := 0.0
var _leap_to := Vector3.ZERO
var _taunt_zone: BattleCryZone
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


## Factor of the Healer's blessing and of the hawk eye on its damage, read by DamageCalc.
func get_buff_dealt_mult(_is_boss: bool) -> float:
	return blessing.dealt_mult() * power


## The Attack its damage percents are read against (DamageInfo.attack_of).
func get_attack() -> float:
	return data.attack_at(level)


func cooldown_left(index: int) -> float:
	return _cooldowns[index]


## False for a skill that is not open yet, a slot with none, and one that is used up for this run.
func can_cast(index: int) -> bool:
	return data.skill_at(index) != null and data.is_skill_open(index, level) and uses_left(index) != 0


## Casts left in this run, -1 for a skill without a limit.
func uses_left(index: int) -> int:
	var skill := data.skill_at(index)
	if skill == null or not skill.values.has(&"uses"):
		return -1
	return maxi(0, int(skill.get_value(&"uses", 1)) - int(_used.get(skill.id, 0)))


func use_up(id: StringName) -> void:
	_used[id] = int(_used.get(id, 0)) + 1


## Metres from it a target may be for the skill to be worth casting.
func skill_reach(index: int) -> float:
	var skill := data.skills[index]
	match skill.id:
		&"sword_wave":
			return SwordWaveSkill.reach(skill.get_value(&"range", 1)) * RULES.around_share
		&"spirit_shield":
			return skill.get_value(&"burst_radius", 1) * RULES.around_share
	if skill.values.has(&"range"):
		return skill.get_value(&"range", 1)
	return skill.get_value(&"radius", 1) * RULES.around_share


## True when casting the skill now does some good. target is the enemy it fights, distance metres away; null for none.
func is_worth_casting(index: int, target: Enemy, distance: float) -> bool:
	var skill := data.skills[index]
	match skill.id:
		&"ally_revival":
			return true
		&"ally_blessing", &"ally_hawk_eye":
			return target != null and distance <= data.attack_range
		&"ally_maelstrom":
			return get_tree().get_nodes_in_group(&"enemy").filter(func(unit: Node3D) -> bool:
				return _is_on_ground(unit) and AllyAutoFighter._flat(unit.global_position, global_position) <= skill_reach(index)
						).size() >= int(skill.get_value(&"crowd", 1))
		&"ally_heal_field":
			return HealFieldSkill.is_needed(get_tree(), global_position, skill.get_value(&"radius", 1))
		&"ally_war_taunt":
			return get_tree().get_nodes_in_group(&"enemy").any(func(unit: Node3D) -> bool:
				return AllyAutoFighter.is_fair_game(unit) and not (unit as Enemy).is_boss() and not (unit as Enemy).taunted_by_player \
						and AllyAutoFighter._flat(unit.global_position, global_position) <= skill_reach(index))
		&"ally_blizzard", &"ally_element_ball", &"ally_element_meteor", &"ally_arrow_rain":
			return target != null and crowded_enemy(skill_reach(index), skill.get_value(&"radius", 1)) != null
		&"ally_pierce_arrow":
			return target != null and _longest_line(skill).is_finite()
	return target != null and distance <= skill_reach(index)


## Its skills in the order it looks at them: the hawk eye first, so the other two gain by it.
func skill_order() -> Array:
	var order := range(data.skills.size())
	for index in data.skills.size():
		var skill := data.skill_at(index)
		if skill != null and skill.id == &"ally_hawk_eye":
			order.erase(index)
			order.push_front(index)
	return order


## The way in which a piercing arrow hits the most enemies on the ground, where they will be once the bow is drawn; of ways
## with as many, the one at the nearest enemy. INF with nobody in range.
func _longest_line(skill: SkillData) -> Vector3:
	var reach := skill.get_value(&"range", 1)
	var width := skill.get_value(&"width", 1)
	var spots: Array[Vector3] = []
	for node in get_tree().get_nodes_in_group(&"enemy"):
		if not _is_on_ground(node):
			continue
		var at: Vector3 = node.global_position - global_position + node.velocity * PierceArrowSkill.DRAW_TIME
		at.y = 0.0
		if at.length() <= reach and not at.is_zero_approx():
			spots.append(at)
	var best := Vector3.INF
	var best_score := -INF
	for spot in spots:
		var way := spot.normalized()
		var on_line := spots.filter(func(at: Vector3) -> bool: return at.dot(way) > 0.0 and absf(at.cross(way).y) <= width).size()
		var score := on_line - spot.length() / (reach + 1.0)
		if score > best_score:
			best_score = score
			best = way
	return best


## The enemy on the ground within reach with the most others within radius of it, the nearest of those with as many; null
## for none.
func crowded_enemy(reach: float, radius: float) -> Enemy:
	var near: Array[Enemy] = []
	for node in get_tree().get_nodes_in_group(&"enemy"):
		if _is_on_ground(node) and AllyAutoFighter._flat(node.global_position, global_position) <= reach:
			near.append(node)
	var best: Enemy = null
	var best_score := -INF
	for unit in near:
		var others := near.filter(func(other: Enemy) -> bool:
			return AllyAutoFighter._flat(other.global_position, unit.global_position) <= radius).size()
		var score := others - AllyAutoFighter._flat(unit.global_position, global_position) / (reach + 1.0)
		if score > best_score:
			best_score = score
			best = unit
	return best


## True for an enemy a throw can hit: what goes off on the ground does not reach those that fly.
func _is_on_ground(node: Node) -> bool:
	return AllyAutoFighter.is_fair_game(node) and not (node as Enemy).data.is_flying


## Where a skill cast at a spot comes down: in the middle of the crowd, ahead of it by the flight of what is thrown or by
## ZONE_LEAD. With nobody in reach it is half its reach ahead.
func _spot_for(skill: SkillData) -> Vector3:
	var reach := skill.get_value(&"range", 1)
	var radius := skill.get_value(&"radius", 1)
	var unit := crowded_enemy(reach, radius)
	if unit == null:
		return global_position + aim_dir * reach * 0.5
	var at := Vector3.ZERO
	var walk := Vector3.ZERO
	var crowd := 0
	for node in get_tree().get_nodes_in_group(&"enemy"):
		if _is_on_ground(node) and AllyAutoFighter._flat(node.global_position, unit.global_position) <= radius:
			at += node.global_position
			walk += Vector3(node.velocity.x, 0.0, node.velocity.z)
			crowd += 1
	at /= crowd
	var lead := ZONE_LEAD
	if ThrownBombSkill.LOOKS.has(skill.id):
		lead = ThrownBombSkill.time_to(skill.id, AllyAutoFighter._flat(at, global_position))
	at += walk / crowd * lead
	at.y = unit.global_position.y
	return global_position + (at - global_position).limit_length(reach)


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
	_end_taunt()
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
	if is_leaping():
		_fly(delta, pace)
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
		# The hawk eye itself is not ready any sooner.
		var skill := data.skill_at(index)
		var faster := recharge if skill != null and not skill.values.has(&"cooldown_speed") else 1.0
		_cooldowns[index] = maxf(0.0, _cooldowns[index] - delta * faster)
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
	var dealt: Variant = target.call(&"take_damage", info.caused_by(data.id))
	drain(dealt if dealt is int else 0)


## Gets back its lifesteal of damage it dealt.
func drain(dealt: int) -> void:
	if lifesteal > 0.0 and dealt > 0 and not is_dead:
		health.heal_fractional(dealt * lifesteal)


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
	if skill == null or uses_left(index) == 0:
		return
	_cooldowns[index] = data.skill_cooldowns[index]
	_swing_left = 0.0
	_blow_left = -1.0
	_cast_left = data.cast_time
	if skill.id == &"ally_leap_slam":
		_cast_left = LeapSlamSkill.AIR_TIME + LeapSlamSkill.LAND_TIME
	elif skill.id == &"ally_revival":
		_cast_left = RevivalSkill.CHANNEL
	elif skill.id == &"ally_maelstrom":
		_cast_left = skill.get_value(&"duration", 1)
	elif skill.id == &"ally_pierce_arrow":
		_cast_left = PierceArrowSkill.DRAW_TIME
		var line := _longest_line(skill)
		if line.is_finite():
			aim_dir = line
	is_using_skill = true
	var spot := _spot_for(skill) if skill.values.has(&"range") and skill.id not in [&"sword_wave", &"ally_leap_slam", &"ally_pierce_arrow"] else Vector3.INF
	if spot.is_finite() and AllyAutoFighter._flat(spot, global_position) > 0.1:
		aim_dir = Vector3(spot.x - global_position.x, 0.0, spot.z - global_position.z).normalized()
	_swing_dir = aim_dir
	_play(SKILL_CLIPS.get(skill.id, data.attack_clips[0]), _cast_left)
	match skill.id:
		&"whirlwind":
			WhirlwindSkill.cast(self, skill, 1)
		&"sword_wave":
			SwordWaveSkill.cast(self, skill, 1, 1.0, aim_dir)
		&"spirit_shield":
			TimedSkill.spawn(SpiritShieldSkill.new(), self, skill, 1, 1.0, global_position)
		&"ally_heal_field":
			TimedSkill.spawn(HealFieldSkill.new(), self, skill, 1, 1.0, global_position)
		&"ally_blessing":
			TimedSkill.spawn(BlessingSkill.new(), self, skill, 1, 1.0, global_position)
		&"ally_war_taunt":
			_taunt(skill)
		&"ally_leap_slam":
			leap(aim_point if aim_point.is_finite() else global_position, LeapSlamSkill.AIR_TIME)
			TimedSkill.spawn(LeapSlamSkill.new(), self, skill, 1, 1.0, global_position)
		&"ally_revival":
			TimedSkill.spawn(RevivalSkill.new(), self, skill, 1, 1.0, global_position)
		&"ally_maelstrom":
			TimedSkill.spawn(MaelstromSkill.new(), self, skill, 1, 1.0, global_position)
		&"ally_hawk_eye":
			TimedSkill.spawn(HawkEyeSkill.new(), self, skill, 1, 1.0, global_position)
		&"ally_blizzard":
			TimedSkill.spawn(BlizzardSkill.new(), self, skill, 1, 1.0, spot)
		&"ally_arrow_rain":
			TimedSkill.spawn(ArrowRainSkill.new(), self, skill, 1, 1.0, spot)
		&"ally_element_ball", &"ally_element_meteor":
			# Fire or ice, as it comes.
			TimedSkill.spawn(ThrownBombSkill.new(randf() < 0.5), self, skill, 1, 1.0, spot)
		&"ally_pierce_arrow":
			TimedSkill.spawn(PierceArrowSkill.new(aim_dir), self, skill, 1, 1.0, global_position)
		_:
			push_warning("AllyHero: no ally can cast %s yet" % skill.id)
	EventBus.ally_skill_cast.emit(self, skill.id, 1, aim_dir)


## The red circle of the commander's Battle Cry, round this hero: the units inside go for it.
func _taunt(skill: SkillData) -> void:
	_end_taunt()
	_taunt_zone = BattleCryZone.new()
	_taunt_zone.setup(self, skill.get_value(&"radius", 1), skill.get_value(&"zone_time", 1), skill.get_value(&"taunt_time", 1))
	add_child(_taunt_zone)


func _end_taunt() -> void:
	if is_instance_valid(_taunt_zone):
		_taunt_zone.end()
	_taunt_zone = null


## Jumps at a spot and comes down a little short of it after seconds. It goes no further than there is ground under its way.
func leap(at: Vector3, seconds: float) -> void:
	var way := at - global_position
	way.y = 0.0
	var room := way.length() - LeapSlamSkill.SHORT_OF
	way = way.normalized()
	var reached := 0.0
	while reached < room:
		var next := minf(reached + LEAP_STEP, room)
		if not fighter.is_walkable(global_position + way * next) or _in_closed_zone(global_position + way * next):
			break
		reached = next
	_leap_to = global_position + way * reached
	_leap_time = seconds
	_leap_left = seconds


## In the air it cannot be stunned or pushed.
func is_leaping() -> bool:
	return _leap_left > 0.0


func _fly(delta: float, pace: float) -> void:
	var way := (_leap_to - global_position) / maxf(_leap_left, delta) * pace
	velocity = Vector3(way.x, 0.0 if is_on_floor() else velocity.y - _gravity * delta, way.z)
	_leap_left = maxf(0.0, _leap_left - delta)
	var share := 1.0 - _leap_left / _leap_time
	_pivot.position.y = LEAP_HEIGHT * 4.0 * share * (1.0 - share)
	move_and_slide()
	_turn(Vector3.ZERO, delta)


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
	if not info.is_true and amount > 0:
		amount = maxi(1, roundi(amount * braced))
		amount = blessing.soak(amount, self)
		if amount <= 0:
			return
	health.take_damage(DamageInfo.new(amount, info.damage_type, info.source, info.knockback_force, info.hit_direction).caused_by(info.cause))
	if is_dead:
		return
	var push := info.hit_direction
	push.y = 0.0
	if info.knockback_force > 0.0 and not is_leaping() and braced == 1.0 and not push.is_zero_approx():
		_knock = push.normalized() * info.knockback_force / KNOCKBACK_TIME
		_knock_left = KNOCKBACK_TIME
	if _swing_left <= 0.0 and _cast_left <= 0.0:
		_play(ANIM_HIT, 0.4)


func apply_stun(duration: float = 1.0) -> bool:
	if is_untouchable() or is_leaping() or braced < 1.0 or shield.guards_control():
		return false
	_stun_left = maxf(_stun_left, duration)
	_blow_left = -1.0
	return true


## Struck down: out of the fight until respawn_left runs out, for good without a life left.
func _fall() -> void:
	if is_dead:
		return
	is_dead = true
	_leap_left = 0.0
	_pivot.position.y = 0.0
	_end_taunt()
	end_rest()
	blessing.end()
	_rise_at = global_position if has_lent_life and lives > 1 else Vector3.INF
	respawn_left = LENT_RISE_TIME if _rise_at.is_finite() else RULES.revive_time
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
		_come_back(_rise_at if _rise_at.is_finite() else fighter.home)
		if _rise_at.is_finite():
			RevivalLight.shine_on(self)


## One life more for the rest of the run, not on its card. The next time it falls it rises where it lies. One that had no
## life left rises with it now, at a spot.
func lend_life(at: Vector3) -> void:
	lives += 1
	has_lent_life = true
	life_lent.emit()
	if is_dead and lives == 1:
		_come_back(at)
	if can_be_fought():
		RevivalLight.shine_on(self)


func _come_back(at: Vector3) -> void:
	is_dead = false
	respawn_left = 0.0
	global_position = at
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
	if _in_closed_zone(global_position) and not _in_closed_zone(before):
		global_position.x = before.x
		global_position.z = before.z


func _in_closed_zone(at: Vector3) -> bool:
	return get_tree().get_nodes_in_group(&"spawn_zone").any(func(zone: Area3D) -> bool:
		return not zone.get_meta(&"commander_may_enter", false) and WaveManager.is_in_zone(zone, at))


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
