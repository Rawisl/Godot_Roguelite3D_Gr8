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

@export var data: TowerData
var level: int = 1
## Tier currently shown; 0 before the first apply_level.
var model_tier: int = 0
## Gold spent on this tower (build plus upgrades); preplaced towers start at 0.
var invested_gold: int = 0
## Preplaced starter tower (or one built free in the tutorial): its sale is locked until
## GameConfig.starter_sell_unlock_wave. A rebuilt tower is a new instance, so it is false.
var is_starter: bool = false
## Game time until which a reclaim refunds invested_gold in full; negative when the
## tower never had a window (starter towers) or it was closed.
var reclaim_until: float = -1.0
## "Used": an Arrow or Cannon fired a shot, or the tower lost HP (a heal station's store
## counts). Once true the reclaim is closed for good.
var has_been_used: bool = false
var _last_hp: int = -1
var priority: Enums.TargetPriority = Enums.TargetPriority.FIRST
var scan_phase: float = 0.0
## Set by the Slot that holds this tower; used for slot-keyed EventBus signals.
var slot_id: StringName = &""
var target: Enemy = null
## True while the tower idles because every target in range is immune.
var is_immune_blocked: bool = false
## True while a Frontline commander stands within frontline_aura_radius. Refreshed on each scan.
var aura_active: bool = false

var _lv: TowerLevelData
var _scan_t: float = 0.0
var _cooldown: float = 0.0
## time left before shot leave; negative when no shot pending.
var _release_t: float = -1.0
var _shot_target: Enemy = null
## TimeManager.real_time when the pending priority applies; negative when none is pending.
var _priority_due: float = -1.0
var _pending_priority: Enums.TargetPriority = Enums.TargetPriority.FIRST
var _pool: ProjectilePool = null
var _commander: Node3D = null
var _aim_node: Node3D = null
var _muzzle_node: Node3D = null

## _target_distance_sq result for an enemy that is valid except for immunity.
const IMMUNE := -2.0
const FIRE_SLOW_MARK := preload("res://entities/tower/fire_slow_mark.tscn")

## Fire slow from a Sniper hit (TWR-19).
var status := StatusComponent.new(StatusComponent.TARGET_TOWER)
var _fire_slow_mark: Node3D = null

@onready var health: HealthComponent = %Health
@onready var range_area: Area3D = %RangeArea
@onready var range_shape: CollisionShape3D = %RangeArea.get_node("CollisionShape3D")
@onready var muzzle: Marker3D = %Muzzle
## Melee attack positions (3 markers here, 5 on the Barricade).
@onready var melee_slots: TowerMeleeSlots = %MeleeSlots

func _ready() -> void:
	add_to_group(&"tower")
	if data == null:
		push_warning("Tower is missing TowerData")
		set_physics_process(false)
		return
	if data.id == &"barricade":
		add_to_group(&"barricade")
	priority = data.default_priority
	apply_level(level)
	# A destroyed tower frees every attacker's slot before the Slot turns RUINED.
	health.died.connect(melee_slots.release_all)
	# A ruined tower loses its effects; connected before destroyed, which the Slot reacts to.
	health.died.connect(_clear_status)
	health.died.connect(func(): destroyed.emit(self))
	health.hp_changed.connect(_on_hp_changed_for_use)
	_last_hp = health.hp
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

## 1 normally, below 1 while slowed. Multiplies the speed the cooldown runs out at.
func get_fire_rate_mult() -> float:
	return 1.0 - status.strength(StatusComponent.FIRE_SLOW)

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

## Whether the PREP reward heal applies to this tower.
func heals_on_prep() -> bool:
	return true

## Gold back when this tower is sold: the run's sell share (sell_refund_pct plus the SELL_REFUND
## meta item) of the gold spent on it.
func get_sell_value() -> int:
	return floori(float(invested_gold) * get_sell_refund_pct() + 0.0001)

## Sell share of the current run, locked at run loading; GameConfig without a run.
func get_sell_refund_pct() -> float:
	var rs := get_tree().get_first_node_in_group(&"run_state") if is_inside_tree() else null
	if rs != null and &"sell_refund_pct" in rs:
		return float(rs.get(&"sell_refund_pct"))
	return GameConfig.sell_refund_pct

## Starts the reclaim window; BuildService calls it on every paid build and rebuild.
func open_reclaim_window() -> void:
	if is_starter:
		return
	reclaim_until = TimeManager.game_time + GameConfig.reclaim_window
	has_been_used = false

func can_reclaim() -> bool:
	return not is_starter and not has_been_used and get_reclaim_time_left() > 0.0

## Game seconds left in the reclaim window, 0 when it is closed.
func get_reclaim_time_left() -> float:
	if reclaim_until < 0.0 or has_been_used:
		return 0.0
	return maxf(0.0, reclaim_until - TimeManager.game_time)

func _on_hp_changed_for_use(hp: int, _max_hp: int) -> void:
	if _last_hp >= 0 and hp < _last_hp:
		has_been_used = true
	_last_hp = hp

func apply_level(new_level: int) -> void:
	level = new_level
	_lv = data.levels[level - 1]
	health.max_hp = _lv.max_hp
	health.hp = _lv.max_hp
	_last_hp = -1
	# Direct writes skip HealthComponent's signal; the health bar needs the new max.
	health.hp_changed.emit(health.hp, health.max_hp)
	(range_shape.shape as CylinderShape3D).radius = _lv.attack_range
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
func take_damage(damage_input: Variant, p_damage_type: Enums.DamageType = Enums.DamageType.SLASH) -> int:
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

## A new priority applies after retarget_delay, counted in real time,
## so it is 0.3 s at x1, x2 and x3.
func set_priority(new_priority: Enums.TargetPriority) -> void:
	_pending_priority = new_priority
	_priority_due = TimeManager.real_time + GameConfig.retarget_delay

func can_attack() -> bool:
	return data != null and data.projectile_scene != null and _lv != null and _lv.fire_rate > 0.0

func _physics_process(delta: float) -> void:
	if not can_attack():
		return
	_update_priority()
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
		_fire_slow_mark.visible = status.has(StatusComponent.FIRE_SLOW)

	if _release_t >= 0.0:
		_release_t -= delta
		if _release_t <= 0.0:
			_release_shot()
		return

	if _cooldown <= 0.0 and _is_valid_target(target):
		_start_shot()

func _update_priority() -> void:
	if _priority_due < 0.0 or TimeManager.real_time < _priority_due:
		return
	_priority_due = -1.0
	priority = _pending_priority
	target = _pick_target()

## Pick again on every scan by the current priority, so a unit that overtakes becomes
## the First target within one scan_interval. A shot already started keeps its _shot_target.
func _scan() -> void:
	_update_aura()
	target = _pick_target()

## Damage multiplier applied by this tower's shots when they hit.
func get_dealt_mult() -> float:
	return 1.0 + (GameConfig.frontline_aura_dmg_bonus if aura_active else 0.0)

## On when the commander is an aura source and within frontline_aura_radius (flat distance).
## Towers that never attack (Barricade) stay off.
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
	for area in range_area.get_overlapping_areas():
		var e := area.get_parent() as Enemy
		if e != null:
			_consider(e, picker)
	for body in range_area.get_overlapping_bodies():
		var e := body as Enemy
		if e != null and not e.has_hurt_shape():
			_consider(e, picker)
	# Idle with only immune enemies in range shows the immune icon.
	_set_immune_blocked(picker.best == null and picker.saw_immune)
	return picker.best  # null means idle

func _consider(e: Enemy, picker: _TargetPicker) -> void:
	var d2 := _target_distance_sq(e)
	if d2 == IMMUNE:
		picker.saw_immune = true
	if d2 < 0.0:
		return
	var s := _score(e, d2)
	if picker.best == null or _is_better(s, d2, e, picker.best_score, picker.best_d2, picker.best):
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
	if d2 > _lv.attack_range * _lv.attack_range:
		return -1.0
	# Inside the minimum range: too close to hit.
	if d2 < data.min_range * data.min_range:
		return -1.0
	if e.has_method(&"get_resist") and e.get_resist(data.damage_type) <= 0.0:
		return IMMUNE
	return d2

## Higher score wins, then closer to the tower, then smaller entity id.
func _is_better(sa: float, da: float, a: Enemy, sb: float, db: float, b: Enemy) -> bool:
	if not is_equal_approx(sa, sb):
		return sa > sb
	if not is_equal_approx(da, db):
		return da < db
	return a.get_instance_id() < b.get_instance_id()

func _score(e: Enemy, d2: float) -> float:
	match priority:
		Enums.TargetPriority.FIRST:
			# Metres along lane_curve toward the Fortress, kept up to date by the enemy.
			return e.nav_progress
		Enums.TargetPriority.NEAREST:
			return -d2
		Enums.TargetPriority.HIGHEST_HP:
			return float(e.health.hp)
		Enums.TargetPriority.LOWEST_HP:
			return -float(e.health.hp)
	return 0.0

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
	shot_started.emit(target)

## The projectile leaves the muzzle. A shot still waiting here is dropped if the tower
## is destroyed first, because this node is freed with it.
func _release_shot() -> void:
	if not _is_valid_target(_shot_target):
		_shot_target = _pick_target()
		if _shot_target == null:
			_release_t = -1.0
			_cooldown = 0.0  # nothing left to hit; the shot is not spent
			return
	var pool := _get_pool()
	var p: Projectile = pool.acquire(data.projectile_scene) if pool != null else null
	if p == null:
		_release_t = 0.0  # Retry next frame
		return
	_release_t = -1.0
	var from := _shot_origin()
	has_been_used = true
	shot_released.emit(from, _shot_target)
	p.fire(from, _shot_target, _lv.damage, data.damage_type, data.projectile_speed, self)
	_shot_target = null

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
