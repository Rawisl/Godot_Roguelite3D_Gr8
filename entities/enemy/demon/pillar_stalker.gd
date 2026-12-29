class_name PillarStalker
extends DemonEnemy
## Climbs a stone pillar and shoots black thorns down from it, at towers first, then the commander, then
## the barrier, at whatever no other pillar hides. Up there no tower answers it. A sword cut at the
## pillar's foot brings it down, stunned, and it has to climb again.
## Only the model goes up, outside the stone and over the rim: the body stays at the foot, inside the pillar, where a sword
## reaches it. Cut down, the model falls while the body already lies stunned where it lands.
## Every few shots from up there is a volley of thorns, one after the other.
## With no pillar to stand on it shoots from the ground like an archer.

enum Perch { GROUND, CLIMBING, UP }

const PILLAR_GROUP := &"stone_pillar"
const THORN := preload("res://entities/enemy/demon/thorn.tscn")
const LOOK_INTERVAL := 0.8
## Metres from the pillar's side it starts to climb from.
const CLIMB_GAP := 1.1
const EYE_LIFT := 1.4
const THORN_ARC := 2.5
## Where a thorn leaves the model: the end of the split forearm it aims with, seen from its feet.
const MUZZLE := Vector3(0.48, 1.0, 0.9)

const Mark := preload("res://entities/enemy/demon/demon_mark.gd")
const PERCH_RING := preload("res://art/materials/demon_stalker_perch.tres")
const LOCK := preload("res://art/materials/demon_stalker_lock.tres")
const GROUND := 0.08
const PERCH_REACH := 0.9
## Game seconds before a shot from the pillar it shows what it aims at.
const AIM_TIME := 0.6
## Radius of the lock on a target: round the feet of the commander, round a pedestal.
const LOCK_REACH := 0.85
const LOCK_REACH_TOWER := 1.95
## Tips of the thorns that light up before a shot, on its parts. A volley lights them one after the other.
const SPIKE_PARTS: Array[String] = ["ArmR", "ArmL", "Body"]
const SPIKE_TIPS: Array[Vector3] = [Vector3(0.25, 0.0, 0.9), Vector3(-0.15, -0.6, 0.5), Vector3(0.0, 0.7, -0.4)]
const SPIKE_GAP := 0.18
## Puffs of dust up the pillar while it climbs.
const CLIMB_PUFFS := 3
const DUST_COUNT := 6
## The clips are made for a pillar of this radius and height. The climb starts this far from the middle of it, and the fall
## reaches the ground at that share of the clip.
const CLIP_PILLAR := 1.4
const CLIP_HEIGHT := 5.0
const CLIP_START := CLIP_PILLAR + 0.5
const LANDS_AT := 0.18
## Share of the climb from which the model comes in over the rim, and game seconds of a leap down of its own will.
const OVER_RIM := 0.75
const LEAP_DOWN := 0.3

var perch_state := Perch.GROUND
var _pillar: CollisionShape3D
var _look_left := 0.0
var _climb_rest_left := 0.0
var _climb_clock := 0.0
var _shot_clock := 0.0
var _mask_on_ground := 0
var _shots := 0
var _volley_left := 0
var _volley_clock := 0.0
var _volley_target: Node3D
var _aiming := false
var _aimed: Node3D
var _lock: Mark
var _lit := 0
var _puffs := 0
var _aim_left := 0.0
## Where its model was in the world when it left the pillar.
var _left_from := Vector3.ZERO


func is_perched() -> bool:
	return perch_state != Perch.GROUND


func is_hidden_from_towers() -> bool:
	return is_perched() or super()


#region Getting up
func _run_errand(delta: float) -> bool:
	_climb_rest_left = maxf(0.0, _climb_rest_left - delta)
	if _climb_rest_left > 0.0:
		return false
	_look_left -= delta
	if _look_left <= 0.0:
		_look_left = LOOK_INTERVAL
		if _pillar == null or not _is_free(_pillar) or _pick_target(_top_of(_pillar)) == null:
			_pillar = _pick_pillar()
	if _pillar == null:
		return false
	var foot := _foot_of(_pillar)
	if walk_to(foot, CLIMB_GAP):
		_climb()
	return true


## Nearest pillar nobody stands on that sees a tower, better one outside every tower's reach; failing
## that, one that sees the barrier or the commander.
func _pick_pillar() -> CollisionShape3D:
	var best: CollisionShape3D = null
	var best_score := INF
	for node in get_tree().get_nodes_in_group(PILLAR_GROUP):
		var pillar := node as CollisionShape3D
		if pillar == null or not _is_free(pillar):
			continue
		var target := _pick_target(_top_of(pillar))
		if target == null:
			continue
		var score := _flat_distance_to(pillar)
		if not target is Tower:
			score += 200.0
		if _tower_gap(pillar) < demon().tower_clearance:
			score += 100.0
		if score < best_score:
			best = pillar
			best_score = score
	return best


func _is_free(pillar: CollisionShape3D) -> bool:
	if not pillar.is_in_group(PILLAR_GROUP):
		return false
	for node in get_tree().get_nodes_in_group(&"enemy"):
		var other := node as PillarStalker
		if other != null and other != self and not other.is_dead and other._pillar == pillar:
			return false
	return true


func _tower_gap(pillar: Node3D) -> float:
	var gap := INF
	for node in get_tree().get_nodes_in_group(&"tower"):
		var tower := node as Tower
		if tower != null and tower.health.hp > 0:
			gap = minf(gap, _flat_between(tower.global_position, pillar.global_position))
	return gap


## The point on the ground at the pillar's side nearest to the unit.
func _foot_of(pillar: CollisionShape3D) -> Vector3:
	var out := global_position - pillar.global_position
	out.y = 0.0
	out = out.normalized() if out.length_squared() > 0.001 else Vector3.RIGHT
	var foot := pillar.global_position + out * ((pillar.shape as CylinderShape3D).radius + 0.5)
	return Vector3(foot.x, 0.0, foot.z)


func _top_of(pillar: CollisionShape3D) -> Vector3:
	return pillar.global_position + Vector3.UP * (pillar.shape as CylinderShape3D).height * 0.5


func _climb() -> void:
	perch_state = Perch.CLIMBING
	_climb_clock = 0.0
	_shot_clock = 0.0
	velocity = Vector3.ZERO
	_mask_on_ground = collision_mask
	# The body goes into the pillar, which must not push it out again.
	collision_mask = 0
	var way := _pillar.global_position - global_position
	way.y = 0.0
	if way.length_squared() > 0.001:
		rotation.y = atan2(way.x, way.z)
	global_position = Vector3(_pillar.global_position.x, 0.0, _pillar.global_position.z)
	_puffs = 0
	_lift(0.0)
	var rig := rig_model()
	if rig != null:
		rig.play_move(&"climb", demon().climb_time)
		rig.slide_from(Vector3.BACK * (CLIP_START * model_size() - way.length() / _size()) - rig.lean, 0.1)
	_dust_pillar(_pillar, 0.0)


func _lift(share: float) -> void:
	var height := _top_of(_pillar).y * share / _size() if _pillar != null else 0.0
	var rig := rig_model()
	if rig != null:
		# A bigger demon keeps its clips' distance to the stone, not its own.
		rig.lean = Vector3.BACK * CLIP_PILLAR * (model_size() - 1.0 / _size()) * (1.0 - smoothstep(OVER_RIM, 1.0, share)) if _pillar != null else Vector3.ZERO
	for part: StringName in [&"Model", &"DarkVeil"]:
		var node := get_node_or_null(NodePath(part)) as Node3D
		if node != null:
			node.position.y = height


func _size() -> float:
	return maxf(scale.y, 0.01)
#endregion


#region Up there
func _physics_process(delta: float) -> void:
	if not is_perched() or is_dead:
		super(delta)
		return
	var time_factor := TimeManager.arena_scale_for(self)
	_apply_arena_time_factor(time_factor)
	delta *= time_factor
	_update_timers(delta)
	if is_dead or not is_perched():
		return
	if not _pillar.is_in_group(PILLAR_GROUP):
		_fall_with_it()
		return
	if perch_state == Perch.CLIMBING:
		_climb_clock += delta
		var share := clampf(_climb_clock / maxf(demon().climb_time, 0.01), 0.0, 1.0)
		_lift(share)
		if _puffs < CLIMB_PUFFS and share * (CLIMB_PUFFS + 1) >= _puffs + 1:
			_puffs += 1
			_dust_pillar(_pillar, share)
		if _climb_clock >= demon().climb_time:
			perch_state = Perch.UP
			Mark.lay(self, _top_of(_pillar) + Vector3.UP * GROUND, PERCH_REACH * model_size(), PERCH_RING, look_of_fx(), 0.35)
		return
	_shoot_from_top(delta)


func _shoot_from_top(delta: float) -> void:
	if _volley_left > 0:
		_tick_volley(delta)
		return
	if _tick_elite(delta):
		_shot_clock = 0.0
		return
	_shot_clock += delta
	var left := _get_attack_interval() - _shot_clock
	if left > 0.0:
		if left <= AIM_TIME:
			_aim(left)
		return
	_shot_clock = 0.0
	_drop_aim()
	var target := _pick_target(_top_of(_pillar))
	if target == null:
		# Nothing left to see from here: down, and to another pillar.
		_come_down(_foot_of(_pillar))
		_show_leap_down()
		return
	var way := target.global_position - global_position
	rotation.y = atan2(way.x, way.z)
	_shots += 1
	if _shots % maxi(1, demon().volley_every) != 0:
		_throw(_muzzle_from(_top_of(_pillar)), target, 1.0)
		return
	_volley_left = demon().volley_count
	_volley_clock = 0.0
	_volley_target = target


func _tick_volley(delta: float) -> void:
	_volley_clock -= delta
	if _volley_clock > 0.0:
		return
	if not is_instance_valid(_volley_target) or not _is_target_valid(_volley_target):
		_volley_left = 0
		return
	_volley_clock = demon().volley_gap
	_volley_left -= 1
	_throw(_muzzle_from(_top_of(_pillar)), _volley_target, demon().volley_power)


## What it would shoot from a point: the nearest tower it sees in range, the commander, the barrier.
func _pick_target(from: Vector3) -> Node3D:
	var best: Node3D = null
	var best_d := data.attack_range
	for node in get_tree().get_nodes_in_group(&"tower"):
		var tower := node as Tower
		if tower == null or tower.health.hp <= 0:
			continue
		var d := _flat_between(tower.global_position, from)
		if d <= best_d and _sees(from, tower.global_position):
			best = tower
			best_d = d
	if best != null:
		return best
	var hero := _get_valid_commander()
	if hero != null and _flat_between(hero.global_position, from) <= data.attack_range and _sees(from, hero.global_position):
		return hero
	var fortress := _get_valid_fortress()
	if fortress != null and _flat_between(fortress.global_position, from) - _ring_radius(fortress) <= data.attack_range:
		return fortress
	return null


## True when no pillar or rock stands between a perch and a target's middle.
func _sees(from: Vector3, target: Vector3) -> bool:
	var ray := PhysicsRayQueryParameters3D.create(from + Vector3.UP * EYE_LIFT, target + Vector3.UP, Tower.SHOT_BLOCKER_LAYER)
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


func _muzzle_from(feet: Vector3) -> Vector3:
	return feet + global_basis * MUZZLE * model_size()


func _throw(from: Vector3, target: Node3D, power: float) -> void:
	var aim := target.global_position + Vector3.UP * 0.9
	if target.is_in_group(&"fortress"):
		var out := global_position - target.global_position
		out.y = 0.0
		aim = target.global_position + out.normalized() * _ring_radius(target) + Vector3.UP
	var thorn := THORN.instantiate() as Projectile
	get_parent().add_child(thorn)
	thorn.launch(from, aim, maxi(1, roundi(hit_damage() * power)), self, data.damage_type, true, THORN_ARC, target, data.projectile_speed)
	_sound_attack(&"enemy_bow")


## From the ground.
func _execute_attack_action() -> void:
	if current_target != null and is_instance_valid(current_target) and _is_target_valid(current_target):
		_throw(_muzzle_from(global_position), current_target, 1.0)
#endregion


#region Coming down
func join_hero_side() -> void:
	if is_perched():
		_come_down(_foot_of(_pillar))
	super()


func take_damage(damage_input: Variant, p_damage_type: Enums.DamageType = Enums.DamageType.PHYSICAL) -> int:
	var held := _pillar if is_perched() else null
	var dealt := super(damage_input, p_damage_type)
	if held != null and not is_dead and damage_input is DamageInfo and damage_input.poise_damage > 0:
		_dust_pillar(held, 0.5)
		_knock_down(damage_input, held)
		DemonImpact.play(get_parent(), DemonArea.circle(global_position, 1.0), look_of_fx(), 0.4)
	return dealt


## Lands on the side the blow came from, stunned.
func _knock_down(info: DamageInfo, pillar: CollisionShape3D) -> void:
	var foot := _foot_of(pillar)
	var from := info.source as Node3D if is_instance_valid(info.source) else null
	if from != null:
		var out := from.global_position - pillar.global_position
		out.y = 0.0
		foot = pillar.global_position + out.normalized() * ((pillar.shape as CylinderShape3D).radius + 0.8)
	_come_down(foot)
	_climb_rest_left = demon().climb_rest
	stun_immunity_timer = 0.0
	apply_stun(demon().fall_stun)
	_show_fall()


## Its pillar was brought down under it.
func _fall_with_it() -> void:
	_come_down(_foot_of(_pillar))
	_climb_rest_left = demon().climb_rest
	stun_immunity_timer = 0.0
	apply_stun(demon().fall_stun)
	_show_fall()


func _come_down(foot: Vector3) -> void:
	_drop_aim()
	var model := get_node_or_null(^"Model") as Node3D
	_left_from = model.global_position if model != null else global_position
	perch_state = Perch.GROUND
	_volley_left = 0
	_pillar = null
	# With no pillar left it leans on nothing either.
	_lift(0.0)
	if _mask_on_ground != 0:
		collision_mask = _mask_on_ground
	global_position = Vector3(foot.x, 0.0, foot.z)
	_snap_to_navmesh()


## Off the top and down on its back, over the time it lies stunned.
func _show_fall() -> void:
	var rig := rig_model()
	if rig == null:
		return
	rig.play_move(&"fall", demon().fall_stun)
	rig.slide_from(to_local(_left_from) - Vector3.UP * CLIP_HEIGHT * model_size(), demon().fall_stun * LANDS_AT)


func _show_leap_down() -> void:
	var rig := rig_model()
	if rig != null:
		rig.slide_from(to_local(_left_from), LEAP_DOWN)


## Pulled off with no stun of its own: it lands on its feet, as after a leap down.
func pull_down() -> bool:
	if is_dead or not is_perched():
		return false
	_come_down(_foot_of(_pillar))
	_climb_rest_left = demon().climb_rest
	_show_leap_down()
	return true


## A stun from a skill takes it off the pillar too.
func change_state(new_state: Enums.EnemyState) -> void:
	var thrown := new_state == Enums.EnemyState.STAGGER and pull_down()
	super(new_state)
	if thrown:
		_show_fall()
	if new_state != Enums.EnemyState.ATTACK:
		_drop_aim()


func _is_stuck_tracked() -> bool:
	return not is_perched() and super()
#endregion


#region Its look
## Before a shot from the pillar: it turns to what it would hit, a lock closes round that, and the thorns that will fly
## light up toward their tips.
func _aim(left: float) -> void:
	_aim_left = left
	if not _aiming:
		_aiming = true
		_lit = 0
		_aimed = _pick_target(_top_of(_pillar))
		if _aimed != null:
			_lock_on(_aimed, left)
	if not is_instance_valid(_aimed):
		return
	var way := _aimed.global_position - global_position
	rotation.y = atan2(way.x, way.z)
	if is_instance_valid(_lock):
		_lock.global_position = _lock_spot(_aimed)
	var thorns := demon().volley_count if (_shots + 1) % maxi(1, demon().volley_every) == 0 else 1
	if _lit < mini(thorns, SPIKE_PARTS.size()) and left <= AIM_TIME - SPIKE_GAP * _lit:
		charge_on(SPIKE_PARTS[_lit], left, 0.6, SPIKE_TIPS[_lit])
		_lit += 1


func attack_share() -> float:
	if not is_perched():
		return super()
	return clampf(1.0 - _aim_left / AIM_TIME, 0.0, 1.0) if _aiming else -1.0


## The same from the ground, where the wind-up of its shot begins here.
func _send_swing_telegraph(windup: float) -> void:
	super(windup)
	_drop_aim()
	if current_target == null or not is_instance_valid(current_target):
		return
	_lock_on(current_target, windup)
	charge_on(SPIKE_PARTS[0], windup, 0.6, SPIKE_TIPS[0])


func _lock_on(target: Node3D, seconds: float) -> void:
	if is_ally:
		return
	var reach := LOCK_REACH_TOWER if target is Tower else LOCK_REACH
	_lock = Mark.lay(self, _lock_spot(target), reach, LOCK, look_of_fx(), seconds) as Mark


## On the ground at the target; at the near side of the barrier, where the thorn strikes.
func _lock_spot(target: Node3D) -> Vector3:
	var spot := target.global_position
	if target.is_in_group(&"fortress"):
		var out := global_position - spot
		out.y = 0.0
		spot += out.normalized() * (_ring_radius(target) + LOCK_REACH)
	return Vector3(spot.x, GROUND, spot.z)


func _drop_aim() -> void:
	_drop_charges()
	if is_instance_valid(_lock):
		_lock.stop()
	_lock = null
	_aiming = false
	_aimed = null


## Stone dust round a pillar, at a share of its height.
func _dust_pillar(pillar: CollisionShape3D, share: float) -> void:
	var at := Vector3(pillar.global_position.x, _top_of(pillar).y * share + 0.2, pillar.global_position.z)
	DemonDust.puff_at(get_parent(), at, look_of_fx(), DUST_COUNT, (pillar.shape as CylinderShape3D).radius + 0.4)
#endregion


static func _flat_between(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()
