class_name Archer
extends SkillEnemy

## Archer enemy archetype with parabolic ranged attacks.
## Prioritizes targets based on data.target_rules (PLAYER, TOWER_WALL, TOWER_GROUND, FORTRESS).
## An elite one can rain arrows on the ground where the commander stands.

const ArrowRain := preload("res://entities/enemy/skills/arrow_rain.gd")
## Seconds of aiming up before the arrows of the rain are loosed.
const LOOSE_TIME := 0.5
## Leaning back to aim at the sky, the second it is fully drawn, and letting go.
const DRAW_UP_CLIP := &"ranged/Ranged_Bow_Draw_Up"
const DRAWN_AT := 0.8
const RELEASE_UP_CLIP := &"ranged/Ranged_Bow_Release_Up"

var _rain_at := Vector3.ZERO
var _loosed := false


func _ready() -> void:
	super._ready()

func _play_attack_anim() -> void:
	var aim_clip: StringName = data.anim_attack if (data != null and not data.anim_attack.is_empty()) else &"ranged/Ranged_2H_Aiming"
	play_anim(aim_clip, 1.0)

func _execute_attack_action() -> void:
	if current_target == null or not is_instance_valid(current_target) or not _is_target_valid(current_target):
		return

	_play_shoot_anim()

	var muzzle := get_node_or_null("Muzzle") as Marker3D
	var spawn_pos: Vector3 = muzzle.global_position if muzzle != null else global_position + Vector3(0.0, 1.2, 0.0)

	var target_center: Vector3 = current_target.global_position
	if current_target is CharacterBody3D or current_target is StaticBody3D:
		target_center.y += 0.9
	# Shots at the hero land in a circle around it, more often near the middle (EnemyData
	# hero_spread_radius and hero_spread_bias).
	if data != null and data.hero_spread_radius > 0.0 and _is_hero(current_target):
		var spread := data.hero_spread_radius * pow(randf(), data.hero_spread_bias)
		var angle := randf() * TAU
		target_center += Vector3(cos(angle) * spread, 0.0, sin(angle) * spread)

	var arrow := ARROW_SCENE.instantiate() as Projectile
	if arrow != null:
		var root := get_tree().current_scene if get_tree() else null
		if root != null:
			root.add_child(arrow)
		elif get_parent() != null:
			get_parent().add_child(arrow)
		else:
			add_child(arrow)

		var dmg: int = scaled_damage if scaled_damage > 0 else (data.base_damage if data else 8)
		var dmg_type: Enums.DamageType = data.damage_type if data else Enums.DamageType.PHYSICAL
		var spd: float = data.projectile_speed if (data != null and data.projectile_speed > 0.0) else 20.0
		if data != null:
			arrow.tower_fire_slow_pct = data.tower_fire_slow_pct
			arrow.tower_fire_slow_duration = data.tower_fire_slow_duration
		arrow.launch(spawn_pos, target_center, dmg, self, dmg_type, true, 2.5, current_target, spd)
		_sound_attack(&"enemy_bow")


func _play_shoot_anim() -> void:
	var shoot_clip: StringName = data.anim_shoot if (data != null and not data.anim_shoot.is_empty()) else &"ranged/Ranged_2H_Shoot"
	play_anim(shoot_clip, 1.0)


func _try_skill() -> void:
	if not has_skill():
		return
	var numbers := data.skill as ArcherSkillData
	var hero := hero_within(numbers.cast_range)
	if hero == null:
		return
	_rain_at = hero.global_position
	_loosed = false
	face(_rain_at)
	start_skill(&"arrow_rain")
	warn_circle(&"arrow_rain", _rain_at, numbers.radius, numbers.warning)
	_sound_attack(&"archer_draw")
	act(DRAW_UP_CLIP, DRAWN_AT, minf(LOOSE_TIME, numbers.warning))


func _tick_skill(_delta: float) -> void:
	var numbers := data.skill as ArcherSkillData
	if not _loosed and skill_time >= minf(LOOSE_TIME, numbers.warning):
		_loose_rain()
	if _loosed and is_clip_done():
		end_skill(numbers.cooldown)


func _loose_rain() -> void:
	var numbers := data.skill as ArcherSkillData
	_loosed = true
	var rain := ArrowRain.new()
	rain.radius = numbers.radius
	rain.delay = maxf(0.0, numbers.warning - skill_time)
	rain.duration = numbers.duration
	rain.ticks = numbers.ticks
	rain.damage = maxi(1, roundi(hit_damage() * numbers.tick_damage))
	rain.damage_type = data.damage_type
	rain.source = self
	get_parent().add_child(rain)
	rain.global_position = _rain_at
	# The arrows are up: the rain comes whatever happens to the archer, so its warning stays.
	_warnings.clear()
	act(RELEASE_UP_CLIP, 0.01, 0.01)
	follow_through()
	_sound_attack(&"archer_loose")

func is_channeling() -> bool:
	return skill == &"arrow_rain" and not _loosed
