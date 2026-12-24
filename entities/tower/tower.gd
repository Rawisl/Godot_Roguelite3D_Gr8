class_name Tower
extends StaticBody3D

signal destroyed(tower: Tower)
signal shot_started(target: Node3D)
## The projectile leaves the muzzle now; not emitted when the shot is dropped or retried.
signal shot_released(muzzle_pos: Vector3, target: Node3D)
## Emitted on the first level application and whenever the model tier changes.
signal model_tier_changed(tier: int)

## Melee attackers walk this close to their attack position before swinging (read by Enemy),
## so a unit does not stop short and block the way to the positions next to it.
const MELEE_ARRIVE_DISTANCE := 0.6
## Physics layer of the rocks that stop a shot; levels that have any put them on it.
const SHOT_BLOCKER_LAYER := 1 << 10
## Height above a unit's feet a shot must have a clear way to.
const SHOT_CHEST_HEIGHT := 1.0
## How far under a tower the rock it stands on is looked for.
const FOOTING_DEPTH := 3.0

@export var data: TowerData
var level: int = 1
## Tier currently shown; 0 before the first apply_level.
var model_tier: int = 0
var scan_phase: float = 0.0
## Set by the Slot that holds this tower; used for slot-keyed EventBus signals.
var slot_id: StringName = &""
var target: Enemy = null
## True while the tower idles because every target in range is immune.
var is_immune_blocked: bool = false
## True while a Frontline commander stands within frontline_aura_radius. Refreshed on each scan.
var aura_active: bool = false

var _lv: TowerLevelData
## The tower's own light on a dark map, null on any other: it only shoots what stands in it.
var _light: LightZone = null
var _shots_can_be_blocked := false
## The rock under the tower: it looks out over that one. Filled by the first shot it checks.
var _footing: Array[RID] = []
var _footing_known := false
## Range at the current level, see get_attack_range.
var _range := 0.0
var _scan_t: float = 0.0
var _cooldown: float = 0.0
## time left before shot leave; negative when no shot pending.
var _release_t: float = -1.0
var _shot_target: Enemy = null
## Volley in progress: arrows already fired, the targets they took, and the seeded picker for the rest.
var _volley_fired: int = 0
var _volley_targets: Array[Enemy] = []
var _volley_counter: int = 0
var _volley_rng := RandomNumberGenerator.new()
var _pool: ProjectilePool = null
var _commander: Node3D = null
var _aim_node: Node3D = null
var _muzzle_node: Node3D = null

## _target_distance_sq result for an enemy that is valid except for immunity.
const IMMUNE := -2.0
const FIRE_SLOW_MARK := preload("res://entities/tower/fire_slow_mark.tscn")
## Status ids that slow the fire; the strongest one counts.
const FIRE_SLOWS: Array[StringName] = [StatusComponent.FIRE_SLOW, StatusComponent.BAT_SLOW, StatusComponent.CRYSTAL_LOCK]

## Fire slow from a Sniper hit.
var status := StatusComponent.new(StatusComponent.TARGET_TOWER)
var _fire_slow_mark: Node3D = null

@onready var health: HealthComponent = %Health
@onready var range_area: Area3D = %RangeArea
@onready var range_shape: CollisionShape3D = %RangeArea.get_node("CollisionShape3D")
@onready var muzzle: Marker3D = %Muzzle
## Melee attack positions.
@onready var melee_slots: TowerMeleeSlots = %MeleeSlots

func _ready() -> void:
	add_to_group(&"tower")
	if data == null:
		push_warning("Tower is missing TowerData")
		set_physics_process(false)
		return
	apply_level(level)
	var darkness := DarknessRule.find(get_tree())
	if darkness != null:
		_light = darkness.light_tower(self)
		health.died.connect(_put_light_out)
	_shots_can_be_blocked = get_tree().has_group(&"shot_blocker")
	# A destroyed tower frees every attacker's slot before the Slot turns RUINED.
	health.died.connect(melee_slots.release_all)
	# A ruined tower loses its effects; connected before destroyed, which the Slot reacts to.
	health.died.connect(_clear_status)
	health.died.connect(func(): destroyed.emit(self))
	EventBus.aura_changed.connect(_on_aura_changed)
	_scan_t = scan_phase * GameConfig.scan_interval

func _exit_tree() -> void:
	_set_immune_blocked(false)
	_clear_status()

## Slows the fire of a shooting tower; refreshes without stacking. Towers that never
## shoot only take damage, so they refuse it.
func apply_fire_slow(pct: float, duration: float) -> bool:
	if pct <= 0.0 or not can_attack() or health.hp <= 0:
		return false
	status.target_id = slot_id
	if not status.apply(StatusComponent.FIRE_SLOW, clampf(pct, 0.0, 0.95), duration, duration):
		return false
	if _fire_slow_mark == null:
		_fire_slow_mark = FIRE_SLOW_MARK.instantiate()
		add_child(_fire_slow_mark)
	_fire_slow_mark.visible = true
	return true

## A slow held by a source for as long as it renews it (StatusComponent.hold): bats hanging on the
## tower, a crystal's lock. Each source has its own id; the strongest slow of all counts.
func hold_fire_slow(id: StringName, pct: float, duration: float) -> bool:
	if not can_attack() or health.hp <= 0:
		return false
	status.target_id = slot_id
	status.hold(id, clampf(pct, 0.0, 0.95), duration)
	if _fire_slow_mark == null and pct > 0.0:
		_fire_slow_mark = FIRE_SLOW_MARK.instantiate()
		add_child(_fire_slow_mark)
	if _fire_slow_mark != null:
		_fire_slow_mark.visible = _is_fire_slowed()
	return true

## 1 normally, below 1 while slowed. Multiplies the speed the cooldown runs out at.
func get_fire_rate_mult() -> float:
	var slow := 0.0
	for id: StringName in FIRE_SLOWS:
		slow = maxf(slow, status.strength(id))
	return 1.0 - slow

func _is_fire_slowed() -> bool:
	for id: StringName in FIRE_SLOWS:
		if status.has(id):
			return true
	return false

func _clear_status() -> void:
	status.clear()
	if _fire_slow_mark != null:
		_fire_slow_mark.visible = false

## Refills HP to max through HealthComponent so hp_changed reaches the health bar.
func restore_full_hp() -> void:
	if health.hp <= 0:
		return
	health.heal(health.max_hp - health.hp)

## The PREP reward heal: floor(pct x max HP), capped at max HP. A ruined tower stays down.
func heal_for_prep(pct: float) -> void:
	if health.hp <= 0 or pct <= 0.0:
		return
	var amount := mini(floori(pct * float(health.max_hp)), health.max_hp - health.hp)
	if amount > 0:
		health.heal(amount)

func _put_light_out() -> void:
	if is_instance_valid(_light):
		_light.put_out()

## Metres the tower reaches at its level, after the limit of a dark map.
func get_attack_range() -> float:
	return DarknessRule.cap_range(get_tree(), _lv.attack_range) if _lv != null else 0.0

func apply_level(new_level: int) -> void:
	level = new_level
	_lv = data.levels[level - 1]
	health.max_hp = _lv.max_hp
	health.hp = _lv.max_hp
	# Direct writes skip HealthComponent's signal; the health bar needs the new max.
	health.hp_changed.emit(health.hp, health.max_hp)
	_range = get_attack_range()
	(range_shape.shape as CylinderShape3D).radius = _range
	_apply_model_tier()


func _apply_model_tier() -> void:
	var tier := TowerData.model_tier(level)
	if tier == model_tier:
		return
	model_tier = tier
	_swap_tier_model(data.get_model_scene(tier))
	model_tier_changed.emit(tier)


func _swap_tier_model(scene: PackedScene) -> void:
	if scene == null:
		return
	var holder := get_node_or_null(^"Model") as Node3D
	if holder == null:
		return
	var current := _find_tier_model(holder)
	if current == null:
		return
	if current.scene_file_path == scene.resource_path:
		return
	_forget_visuals_in(current)
	var next := scene.instantiate() as Node3D
	if next == null:
		return
	next.transform = current.transform
	var index := current.get_index()
	holder.remove_child(current)
	current.free()
	holder.add_child(next)
	holder.move_child(next, index)


func _find_tier_model(holder: Node3D) -> Node3D:
	for child in holder.get_children():
		if child is Node3D:
			for scene in data.model_tier_scenes:
				if scene != null and child.scene_file_path == scene.resource_path:
					return child as Node3D
	return null


func _forget_visuals_in(root: Node) -> void:
	if is_instance_valid(_aim_node) and root.is_ancestor_of(_aim_node):
		_aim_node = null
	if is_instance_valid(_muzzle_node) and root.is_ancestor_of(_muzzle_node):
		_muzzle_node = null


## Enemy melee and projectiles call take_damage on the body they hit.
## HP = 0 emits destroyed, and the Slot turns RUINED.
func take_damage(damage_input: Variant, p_damage_type: Enums.DamageType = Enums.DamageType.PHYSICAL) -> int:
	if damage_input is DamageInfo and is_inside_tree():
		StructureDamage.apply(damage_input, get_tree())
	return health.take_damage(damage_input, p_damage_type)

func set_visuals(aim: Node3D, muzzle_node: Node3D) -> void:
	_aim_node = aim
	_muzzle_node = muzzle_node

#region Melee slots (same API as Fortress)
## Melee units cannot reach a tower on a WALL slot (Slot adds the tower_wall group).
func accepts_melee() -> bool:
	return health.hp > 0 and not is_in_group(&"tower_wall")

## False when full, destroyed or on a WALL slot: the unit must WAIT or choose another target.
func claim_melee_slot(attacker: Node3D) -> bool:
	if not accepts_melee():
		return false
	return melee_slots.claim(attacker)

func release_melee_slot(attacker: Node3D) -> void:
	melee_slots.release(attacker)

func has_melee_slot(attacker: Node3D) -> bool:
	return melee_slots.has(attacker)

## The claimed attack position, or the middle one for a unit still on its way.
func get_melee_slot_position(attacker: Node3D) -> Vector3:
	return melee_slots.position_for(attacker)

func get_free_melee_slots() -> int:
	return melee_slots.free_count()

func get_melee_arrive_distance() -> float:
	return MELEE_ARRIVE_DISTANCE
#endregion

func can_attack() -> bool:
	return data != null and data.projectile_scene != null and _lv != null and _lv.fire_rate > 0.0

func _physics_process(delta: float) -> void:
	if not can_attack():
		return
	# Arena time: slow while the boss fight runs in the Hazard room.
	delta *= TimeManager.arena_scale_for(self)
	_update_aim()

	# Scan every scan_interval of game time
	_scan_t += delta
	if _scan_t >= GameConfig.scan_interval:
		_scan_t = fmod(_scan_t, GameConfig.scan_interval)
		_scan()

	if _cooldown > 0.0:
		# Slowed fire runs the cooldown out slower: the gap is 1 / (fire_rate * (1 - pct)).
		_cooldown -= delta * get_fire_rate_mult()
	status.tick(delta)
	if _fire_slow_mark != null:
		_fire_slow_mark.visible = _is_fire_slowed()

	if _release_t >= 0.0:
		_release_t -= delta
		if _release_t <= 0.0:
			_release_shot()
		return

	if _cooldown <= 0.0 and _is_valid_target(target):
		_start_shot()

## Pick again on every scan by distance. A shot already started keeps its _shot_target.
func _scan() -> void:
	_update_aura()
	target = _pick_target()

## Damage multiplier applied by this tower's shots when they hit.
func get_dealt_mult() -> float:
	return 1.0 + (GameConfig.frontline_aura_dmg_bonus if aura_active else 0.0)

## On when the commander is an aura source and within frontline_aura_radius (flat distance).
## 
func _update_aura() -> void:
	var c := _get_commander()
	if not can_attack() or c == null or not c.has_method(&"is_aura_source") or not c.is_aura_source():
		aura_active = false
		return
	var d := c.global_position - global_position
	d.y = 0.0
	var r := GameConfig.frontline_aura_radius
	aura_active = d.length_squared() <= r * r

## The source turning off (Commander mode, stun, deploy, death) clears the flag in the
## same frame instead of waiting for the next scan.
func _on_aura_changed(active: bool) -> void:
	if not active:
		aura_active = false
	elif can_attack():
		_update_aura()

## aura_changed only says on or off, so the distance check reads the commander's position
## and is_aura_source() directly.
func _get_commander() -> Node3D:
	if _commander == null or not is_instance_valid(_commander):
		_commander = get_tree().get_first_node_in_group(&"commander") as Node3D
	return _commander

## One pass over the area query: each candidate is checked and scored once.
## Enemies are found through their hurt box, so a wide body is reached at its surface; the
## bodies pass only picks up an enemy that has no hurt shape to overlap.
func _pick_target() -> Enemy:
	var picker := _TargetPicker.new()
	for e in _overlapping_enemies():
		_consider(e, picker)
	# Idle with only immune enemies in range shows the immune icon.
	_set_immune_blocked(picker.best == null and picker.saw_immune)
	return picker.best  # null means idle

## Every enemy whose hurt box (or body, when it has no hurt shape) overlaps the range area.
func _overlapping_enemies() -> Array[Enemy]:
	var result: Array[Enemy] = []
	for area in range_area.get_overlapping_areas():
		var e := area.get_parent() as Enemy
		if e != null:
			result.append(e)
	for body in range_area.get_overlapping_bodies():
		var e := body as Enemy
		if e != null and not e.has_hurt_shape():
			result.append(e)
	return result

## Enemies this tower can shoot right now.
func _enemies_in_range() -> Array[Enemy]:
	var result: Array[Enemy] = []
	for e in _overlapping_enemies():
		if _target_distance_sq(e) >= 0.0 and not result.has(e):
			result.append(e)
	return result

func _consider(e: Enemy, picker: _TargetPicker) -> void:
	var d2 := _reach_distance_sq(e)
	if d2 == IMMUNE:
		picker.saw_immune = picker.saw_immune or not (_shots_can_be_blocked and _is_shot_blocked(e))
	if d2 < 0.0:
		return
	var s := _score(e, d2)
	if picker.best != null and not _is_better(s, d2, e, picker.best_score, picker.best_d2, picker.best):
		return
	# Last, since it costs a ray: only for one that would be shot.
	if _shots_can_be_blocked and _is_shot_blocked(e):
		return
	picker.best = e
	picker.best_score = s
	picker.best_d2 = d2

class _TargetPicker:
	var best: Enemy = null
	var best_score := 0.0
	var best_d2 := 0.0
	var saw_immune := false

## Emits EventBus.tower_immunity_changed only when the state changes.
func _set_immune_blocked(value: bool) -> void:
	if value == is_immune_blocked:
		return
	is_immune_blocked = value
	if slot_id != &"":
		EventBus.tower_immunity_changed.emit(slot_id, value)

## Valid target: alive and targetable, in range, a kind this tower can hit.
func _is_valid_target(obj) -> bool:
	return _target_distance_sq(obj) >= 0.0

## Flat distance squared to obj when it is a valid target, IMMUNE when only its
## resistance rules it out, -1 when it is not valid for any other reason.
func _target_distance_sq(obj) -> float:
	var d2 := _reach_distance_sq(obj)
	if d2 != -1.0 and _shots_can_be_blocked and _is_shot_blocked(obj as Enemy):
		return -1.0
	return d2

## The same without looking for a rock in the way, which costs a ray.
func _reach_distance_sq(obj) -> float:
	if ( obj == null 
		or not is_instance_valid(obj) 
		or not obj is Enemy):
			return -1.0
	var e := obj as Enemy
	# Not targetable: dead, in spawn_grace, still inside the spawn zone or lying down to revive.
	if not e.can_be_targeted():
		return -1.0
	# Stealth units are not a target and do not count as a unit in range.
	if e.is_hidden_from_towers():
		return -1.0
	var flying := e.data != null and e.data.is_flying
	if flying and not data.targets_air:
		return -1.0
	if not flying and not data.targets_ground:
		return -1.0
	var d2 := _flat_distance_sq(e)
	if d2 > _range * _range:
		return -1.0
	if is_instance_valid(_light) and not _light.holds(e):
		return -1.0
	# Inside the minimum range: too close to hit.
	if d2 < data.min_range * data.min_range:
		return -1.0
	if e.has_method(&"get_untyped_resist") and e.get_untyped_resist() <= 0.0:
		return IMMUNE
	return d2

## True when a rock stands between the muzzle and the middle of the unit's body.
func _is_shot_blocked(e: Enemy) -> bool:
	var chest := e.global_position + Vector3.UP * SHOT_CHEST_HEIGHT
	var ray := PhysicsRayQueryParameters3D.create(_shot_origin(), chest, SHOT_BLOCKER_LAYER, _get_footing())
	return not get_world_3d().direct_space_state.intersect_ray(ray).is_empty()

func _get_footing() -> Array[RID]:
	if _footing_known:
		return _footing
	_footing_known = true
	var ray := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 0.2, global_position + Vector3.DOWN * FOOTING_DEPTH,
			SHOT_BLOCKER_LAYER)
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	if not hit.is_empty():
		_footing.append(hit.rid)
	return _footing


## Higher score wins, then closer to the tower, then smaller entity id.
func _is_better(sa: float, da: float, a: Enemy, sb: float, db: float, b: Enemy) -> bool:
	if not is_equal_approx(sa, sb):
		return sa > sb
	if not is_equal_approx(da, db):
		return da < db
	return a.get_instance_id() < b.get_instance_id()

func _score(e: Enemy, d2: float) -> float:
	return -d2

func _flat_distance_sq(e: Node3D) -> float:
	var enemy := e as Enemy
	if enemy != null:
		return enemy.flat_hit_distance_sq(global_position)
	var d := e.global_position - global_position
	d.y = 0.0
	return d.length_squared()

func _get_pool() -> ProjectilePool:
	if _pool == null or not is_instance_valid(_pool):
		_pool = get_tree().get_first_node_in_group(&"projectile_pool") as ProjectilePool
	return _pool

func _start_shot() -> void:
	var pool := _get_pool()
	if pool == null:
		push_warning("Tower: no ProjectilePool in the scene")
		_cooldown = 1.0 / _lv.fire_rate
		return
	# Pool full, wait for the next frame without losing the shot
	if not pool.can_acquire():
		return
	_cooldown = 1.0 / _lv.fire_rate
	_shot_target = target
	_release_t = minf(data.release_delay, _cooldown)
	_volley_fired = 0
	_volley_targets.clear()
	_volley_targets.append(target)
	_volley_counter += 1
	_volley_rng.seed = hash([_run_seed(), "volley", slot_id, _volley_counter])
	shot_started.emit(target)

## The projectile leaves the muzzle. A shot still waiting here is dropped if the tower
## is destroyed first, because this node is freed with it.
func _release_shot() -> void:
	if not _is_valid_target(_shot_target):
		_shot_target = _pick_target()
		if _shot_target == null:
			_release_t = -1.0
			if _volley_fired == 0:
				_cooldown = 0.0  # nothing left to hit; the shot is not spent
			return
	var pool := _get_pool()
	var p: Projectile = pool.acquire(data.projectile_scene) if pool != null else null
	if p == null:
		_release_t = 0.0  # Retry next frame
		return
	_release_t = -1.0
	var from := _shot_origin()
	shot_released.emit(from, _shot_target)
	p.fire(from, _shot_target, _lv.damage, data.projectile_speed, self)
	EventBus.sfx_requested.emit(StringName("tower_%s_shot" % data.id), from, -1)
	_shot_target = null
	_volley_fired += 1
	if _volley_fired < _lv.arrows_per_volley:
		# The next arrow of the volley leaves volley_gap seconds later.
		_shot_target = _pick_volley_target()
		if _shot_target != null:
			_release_t = _lv.volley_gap

## Next arrow of a volley: a random in-range enemy no arrow of this volley took yet, in a stable
## order (spawn_serial) so the same run seed gives the same picks; when none is left, the first
## target again, or the nearest one if that is gone.
func _pick_volley_target() -> Enemy:
	var candidates: Array[Enemy] = []
	for e in _enemies_in_range():
		if not _volley_targets.has(e):
			candidates.append(e)
	var chosen: Enemy = null
	if not candidates.is_empty():
		candidates.sort_custom(func(a: Enemy, b: Enemy) -> bool: return a.spawn_serial < b.spawn_serial)
		chosen = candidates[_volley_rng.randi_range(0, candidates.size() - 1)]
	elif is_instance_valid(_volley_targets[0]) and _is_valid_target(_volley_targets[0]):
		chosen = _volley_targets[0]
	else:
		chosen = _pick_target()
	if chosen != null and not _volley_targets.has(chosen):
		_volley_targets.append(chosen)
	return chosen

func _run_seed() -> int:
	var rs := get_tree().get_first_node_in_group(&"run_state") if is_inside_tree() else null
	return int(rs.get(&"run_seed")) if rs != null else 0

func _shot_origin() -> Vector3:
	if is_instance_valid(_muzzle_node):
		return _muzzle_node.global_position
	return muzzle.global_position

func _update_aim() -> void:
	if (_aim_node == null 
		or not is_instance_valid(_aim_node) 
		or not _is_valid_target(target)):
		return
	# Measured in the aim node's parent frame so model or slot rotations do not offset it.
	var parent := _aim_node.get_parent() as Node3D
	var local := parent.to_local(target.global_position) - _aim_node.position
	# The aim node's local -Z points at the target; its rest yaw is only the idle pose.
	_aim_node.rotation.y = atan2(-local.x, -local.z)
