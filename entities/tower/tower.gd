class_name Tower
extends StaticBody3D

signal destroyed(tower: Tower)
signal shot_started(target: Node3D)
## The projectile leaves the muzzle now; not emitted when the shot is dropped or retried.
signal shot_released(muzzle_pos: Vector3, target: Node3D)
## Emitted on the first level application and whenever the model tier changes.
signal model_tier_changed(tier: int)
## Loi Tien: lightning ran along these enemies, starting from the one the arrow hit.
signal chain_struck(points: PackedVector3Array)
## Phao Laser: a beam left from for the enemy at to.
signal laser_fired(from: Vector3, to: Vector3)
## Ten Chi Diem: an arrow marked e for the commander.
signal enemy_marked(e: Enemy)
## Loi Tien: e now has this many zaps on it; stunned when they were enough.
signal enemy_shocked(e: Enemy, stacks: int, stunned: bool)
## Cu Tien: a giant arrow landed at pos and threw back the enemies within radius.
signal giant_struck(pos: Vector3, radius: float)

## Melee attackers walk this close to their attack position before swinging (read by Enemy),
## so a unit does not stop short and block the way to the positions next to it.
const MELEE_ARRIVE_DISTANCE := 0.6
## Physics layer of the rocks that stop a shot; levels that have any put them on it.
const SHOT_BLOCKER_LAYER := 1 << 10
## Height above a unit's feet a shot must have a clear way to.
const SHOT_CHEST_HEIGHT := 1.0
## How far under a tower the rock it stands on is looked for.
const FOOTING_DEPTH := 3.0
## Metres _count_neighbours leaves for rounding before it trusts the distance between two positions.
const CROWD_SLACK := 0.001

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
## Level of the Phao Laser card while this is a cannon, else 0. Refreshed on each target pick.
var laser_level: int = 0
## Size and damage multiplier of the next shot when it is a giant arrow (Cu Tien card), else 0.
var giant_mult: float = 0.0

var _lv: TowerLevelData
## The tower's own light on a dark map, null on any other.
var _light: LightZone = null
var _shots_can_be_blocked := false
## The rock under the tower: it looks out over that one. Filled by the first shot it checks.
var _footing: Array[RID] = []
var _footing_known := false
## How far the next shot goes, in metres: the range of the level, longer for a giant arrow.
var _range := 0.0
var _scan_t: float = 0.0
var _cooldown: float = 0.0
## time left before shot leave; negative when no shot pending.
var _release_t: float = -1.0
var _shot_target: Enemy = null
## Shots since the last giant arrow, and the range multiplier while the next shot is one.
var _shots_since_giant: int = 0
var _reach_mult: float = 1.0
## Laser shots since the last one that left a hole (Phao Laser card).
var _shots_since_hole: int = 0
## True between the first and the last arrow of a volley: the ones after the first are never giant.
var _in_volley: bool = false
## Time left before a gravity shell takes the place of a shot (Phao Trong Truong card); below 0 once due.
var _gravity_t: float = 0.0
## The same for the smoke shell (Dan Khoi).
var _smoke_t: float = 0.0
## Volley in progress: arrows already fired, the targets they took, and the seeded picker for the rest.
var _volley_fired: int = 0
var _volley_targets: Array[Enemy] = []
var _volley_counter: int = 0
var _volley_rng := RandomNumberGenerator.new()
var _pool: ProjectilePool = null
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

## Co-op client: the fire is slowed as the server has it. 0 lifts the slow; it also runs out by itself when the server
## is not heard any more.
func follow_slow(pct: float) -> void:
	hold_fire_slow(StatusComponent.FIRE_SLOW, pct, 1.0)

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

## Metres the tower reaches at its level.
func get_attack_range() -> float:
	return DarknessRule.tower_range(get_tree(), data, level) if _lv != null else 0.0

func apply_level(new_level: int) -> void:
	level = new_level
	_lv = data.levels[level - 1]
	health.max_hp = _lv.max_hp
	health.hp = _lv.max_hp
	# Direct writes skip HealthComponent's signal; the health bar needs the new max.
	health.hp_changed.emit(health.hp, health.max_hp)
	_refresh_range()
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
	# A co-op client's tower takes its HP from the server.
	if CoopMode.is_client():
		return 0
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
	if data.id == &"cannon":
		_gravity_t = maxf(_gravity_t - delta * get_fire_rate_mult(), -_shot_wait())
		_smoke_t = maxf(_smoke_t - delta * get_fire_rate_mult(), -_shot_wait())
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
	# On a co-op client the aura is the server's to give (follow_aura).
	if CoopMode.is_client():
		return
	aura_active = is_inside_tree() and can_attack() and Heroes.all(get_tree()).any(_lends_aura)

## Co-op client: the aura is on as the server has it.
func follow_aura(on: bool) -> void:
	aura_active = on

## The source turning off (Commander mode, stun, deploy, death) clears the flag in the
## same frame instead of waiting for the next scan.
func _on_aura_changed(active: bool) -> void:
	if CoopMode.is_client():
		return
	if not active:
		aura_active = false
	elif can_attack():
		_update_aura()

## aura_changed only says on or off, so the distance check reads the commander's position
## and is_aura_source() directly.
func _lends_aura(commander: Node3D) -> bool:
	if not commander.has_method(&"is_aura_source") or not commander.is_aura_source():
		return false
	var d := commander.global_position - global_position
	d.y = 0.0
	var r := GameConfig.frontline_aura_radius
	return d.length_squared() <= r * r

## One pass over the area query: each candidate is checked and scored once.
## Enemies are found through their hurt box, so a wide body is reached at its surface; the
## bodies pass only picks up an enemy that has no hurt shape to overlap.
func _pick_target() -> Enemy:
	_refresh_laser()
	_refresh_giant()
	if laser_level > 0:
		return _pick_toughest()
	if giant_mult > 0.0:
		var crowded := _pick_crowded(TowerCards.giant_value(&"radius", _arrow_card(TowerCards.GIANT)), true)
		if crowded != null:
			_set_immune_blocked(false)
			return crowded
	var picker := _TargetPicker.new()
	for e in _overlapping_enemies():
		_consider(e, picker)
	# Idle with only immune enemies in range shows the immune icon.
	_set_immune_blocked(picker.best == null and picker.saw_immune)
	return picker.best  # null means idle

func _refresh_laser() -> void:
	laser_level = TowerCards.card_level(get_tree(), TowerCards.LASER) if data.id == &"cannon" and is_inside_tree() else 0

func _arrow_card(card: StringName) -> int:
	return TowerCards.card_level(get_tree(), card) if data.id == &"arrow" and is_inside_tree() else 0

## Works out whether the next shot is a giant arrow. It flies further, so the tower also looks further
## while one is ready.
func _refresh_giant() -> void:
	var card := _arrow_card(TowerCards.GIANT)
	var ready := card > 0 and not _in_volley \
			and _shots_since_giant + 1 >= int(TowerCards.giant_value(&"every_shots", card))
	giant_mult = TowerCards.giant_value(&"size_mult", card) if ready else 0.0
	var reach_mult := TowerCards.giant_value(&"range_mult", card) if ready else 1.0
	if reach_mult != _reach_mult:
		_reach_mult = reach_mult
		_refresh_range()

func _refresh_range() -> void:
	_range = get_attack_range() * _reach_mult
	(range_shape.shape as CylinderShape3D).radius = _range

## Seconds between two shots.
func _shot_gap() -> float:
	var card := _arrow_card(TowerCards.MARK)
	return 1.0 / (_lv.fire_rate * (1.0 + (TowerCards.mark_value(&"fire_rate_bonus", card) if card > 0 else 0.0)))

## Damage of the next shot before the tower's dealt multiplier.
func _shot_damage() -> int:
	var card := _arrow_card(TowerCards.MARK)
	var kept := 1.0 - (TowerCards.mark_value(&"arrow_damage_cut", card) if card > 0 else 0.0)
	return maxi(1, roundi(float(_lv.damage) * kept))

## The laser's target: the enemy with the most HP left anywhere on the field, the nearest one on a tie.
func _pick_toughest() -> Enemy:
	var best: Enemy = null
	var best_d2 := 0.0
	var saw_immune := false
	for node in get_tree().get_nodes_in_group(&"enemy"):
		var d2 := _reach_distance_sq(node)
		var e := node as Enemy
		if d2 == IMMUNE:
			saw_immune = saw_immune or not (_shots_can_be_blocked and _is_shot_blocked(e))
		if d2 < 0.0:
			continue
		if best != null and (e.health.hp < best.health.hp or (e.health.hp == best.health.hp and d2 >= best_d2)):
			continue
		# Last, since it costs a ray.
		if _shots_can_be_blocked and _is_shot_blocked(e):
			continue
		best = e
		best_d2 = d2
	_set_immune_blocked(best == null and saw_immune)
	return best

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
	var d2 := _flat_distance_sq(e)
	if laser_level > 0:
		# The laser reaches the whole field, air included, but not the Hazard room beside it.
		if e.in_hazard_room:
			return -1.0
	else:
		var flying := e.data != null and e.data.is_flying
		if flying and not data.targets_air:
			return -1.0
		if not flying and not data.targets_ground:
			return -1.0
		if d2 > _range * _range:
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
	if laser_level > 0:
		_cooldown = TowerCards.laser_value(&"interval", laser_level)
	else:
		var pool := _get_pool()
		if pool == null:
			push_warning("Tower: no ProjectilePool in the scene")
			_cooldown = _shot_gap()
			return
		# Pool full, wait for the next frame without losing the shot
		if not pool.can_acquire():
			return
		_cooldown = _shot_gap()
	_shot_target = target
	_release_t = TowerCards.LASER_WINDUP if laser_level > 0 else minf(data.release_delay, _cooldown)
	_in_volley = false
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
			_end_volley()
			return
	if _throw_gravity() or _throw_smoke():
		_release_t = -1.0
		_shot_target = null
		return
	if laser_level > 0:
		_release_t = -1.0
		_fire_laser(_shot_target)
		_shot_target = null
		return
	var pool := _get_pool()
	var p: Projectile = pool.acquire(data.projectile_scene) if pool != null else null
	if p == null:
		_release_t = 0.0  # Retry next frame
		return
	_release_t = -1.0
	var from := _shot_origin()
	shot_released.emit(from, _shot_target)
	# Only the first arrow of a volley can be the giant one.
	var giant := _volley_fired == 0 and giant_mult > 0.0
	var size := giant_mult if giant else 1.0
	p.fire(from, _shot_target, _shot_damage(), data.projectile_speed, self)
	if giant and p is ArrowProjectile:
		(p as ArrowProjectile).set_size(size)
	if _volley_fired == 0:
		_shots_since_giant = 0 if giant else _shots_since_giant + 1
	EventBus.sfx_requested.emit(&"tower_giant_arrow_shot" if giant else StringName("tower_%s_shot" % data.id), from, -1)
	_shot_target = null
	_volley_fired += 1
	if _volley_fired < _lv.arrows_per_volley:
		# Back to the normal range before the next arrow picks its target.
		_in_volley = true
		_refresh_giant()
		# It leaves volley_gap seconds later.
		_shot_target = _pick_volley_target()
		if _shot_target != null:
			_release_t = _lv.volley_gap
			return
	_end_volley()

## Looks further again when the shot after this volley is a giant arrow.
func _end_volley() -> void:
	_in_volley = false
	_refresh_giant()

## Phao Laser: a hit that sets the target on fire; every few shots it also leaves a burning hole under it.
func _fire_laser(e: Enemy) -> void:
	var from := _shot_origin()
	var at := e.global_position
	shot_released.emit(from, e)
	laser_fired.emit(from, at)
	EventBus.sfx_requested.emit(&"tower_laser_shot", from, -1)
	var info := _hit_enemy(e, float(_lv.damage) * TowerCards.laser_value(&"damage_mult", laser_level), at - from)
	var burn := float(_lv.damage) * TowerCards.laser_value(&"burn_pct", laser_level)
	# A copy of the server's unit (net_link) is burnt and slowed there; done here it would pass for the player's own skill.
	if not info.immune and is_instance_valid(e) and not e.is_dead and e.net_link == null:
		LaserHole.ignite(e, burn, get_dealt_mult(), self)
		TowerCards.apply_frost(e, TowerCards.card_level(get_tree(), TowerCards.FROST))
	_shots_since_hole += 1
	if _shots_since_hole < int(TowerCards.laser_value(&"hole_every", laser_level)):
		return
	_shots_since_hole = 0
	if CoopMode.is_client():
		return
	var hole := LaserHole.new()
	hole.setup(TowerCards.laser_value(&"hole_radius", laser_level), burn, get_dealt_mult(), self)
	# Beside the shells, so it outlives a tower that falls.
	_shot_holder().add_child(hole)
	# Under a flying target the hole is on the ground.
	hole.global_position = Vector3(at.x, 0.0 if e.data != null and e.data.is_flying else at.y, at.z)

## Seconds between two shots, shells or laser.
func _shot_wait() -> float:
	return TowerCards.laser_value(&"interval", laser_level) if laser_level > 0 else _shot_gap()

## Phao Trong Truong: when one is due, a gravity shell leaves instead of this shell or laser. False when
## the tower shoots as usual: no card, not due yet, or nobody on the ground within the shells' range.
func _throw_gravity() -> bool:
	# On a co-op client the server's tower throws them, and its shell is shown here (CoopThings).
	if CoopMode.is_client():
		return false
	if data.id != &"cannon" or _gravity_t > 0.0:
		return false
	var card := TowerCards.card_level(get_tree(), TowerCards.GRAVITY)
	if card <= 0:
		return false
	var radius := TowerCards.gravity_value(&"radius", card)
	var e := _pick_crowded(radius, false)
	if e == null:
		return false
	# The time it waited for the shot counts, so it stays one every interval on average.
	_gravity_t += TowerCards.gravity_value(&"interval", card)
	var from := _shot_origin()
	shot_released.emit(from, e)
	var shot := GravityShot.new()
	shot.setup(from, CannonProjectile.predict_landing(from, e, data.projectile_speed), data.projectile_speed,
			float(_lv.damage) * TowerCards.gravity_value(&"damage_mult", card), get_dealt_mult(), radius,
			TowerCards.gravity_value(&"pull_speed", card), self)
	# Beside the shells, so it outlives a tower that falls.
	_shot_holder().add_child(shot)
	EventBus.sfx_requested.emit(&"tower_cannon_shot", from, -1)
	return true

## Dan Khoi: when one is due, a smoke shell leaves instead of this shell or laser, at the thickest group that
## stands in no smoke yet. False when the tower shoots as usual.
func _throw_smoke() -> bool:
	if CoopMode.is_client():
		return false
	if data.id != &"cannon" or _smoke_t > 0.0:
		return false
	var card := TowerCards.card_level(get_tree(), TowerCards.SMOKE)
	if card <= 0:
		return false
	var e := _pick_crowded(TowerCards.smoke_value(&"radius", card), false, true)
	if e == null:
		return false
	_smoke_t += TowerCards.smoke_value(&"interval", card)
	var from := _shot_origin()
	shot_released.emit(from, e)
	var shot := SmokeShot.new()
	shot.setup(from, CannonProjectile.predict_landing(from, e, data.projectile_speed), data.projectile_speed, card)
	# Beside the shells, so it outlives a tower that falls.
	_shot_holder().add_child(shot)
	EventBus.sfx_requested.emit(&"tower_cannon_shot", from, -1)
	return true

func _shot_holder() -> Node:
	var pool := _get_pool()
	return pool if pool != null else get_parent()

## The enemy in range with the most others within radius of it, the nearest on a tie: one an arrow can be
## shot at (aimed), or any on the ground for a gravity or smoke shell. With no_smoke the enemies in smoke, or
## with smoke on its way to them, are left out and not counted.
func _pick_crowded(radius: float, aimed: bool, no_smoke := false) -> Enemy:
	var near: Array[Enemy] = []
	for e in _overlapping_enemies():
		if aimed:
			if not near.has(e) and _target_distance_sq(e) >= 0.0:
				near.append(e)
			continue
		if near.has(e) or not e.can_be_targeted() or e.is_hidden_from_towers() or e.in_hazard_room \
				or (e.data != null and e.data.is_flying):
			continue
		var d2 := _flat_distance_sq(e)
		if d2 > _range * _range or d2 < data.min_range * data.min_range:
			continue
		if no_smoke and SmokeShot.covers(get_tree(), e.global_position):
			continue
		if not (_shots_can_be_blocked and _is_shot_blocked(e)):
			near.append(e)
	var counts := _count_neighbours(near, radius)
	var best: Enemy = null
	var best_count := -1
	var best_d2 := 0.0
	for i in near.size():
		if counts[i] < best_count:
			continue
		var d2 := _flat_distance_sq(near[i])
		if counts[i] > best_count or d2 < best_d2:
			best = near[i]
			best_count = counts[i]
			best_d2 = d2
	return best

## For each unit, how many of the others have their hurt box within radius of its position. Each pair is
## looked at once and mostly settled by the distance between the two positions; the hurt box, which is slow
## to measure, is asked only when its surface may lie on either side of radius.
static func _count_neighbours(units: Array[Enemy], radius: float) -> PackedInt32Array:
	var n := units.size()
	var counts := PackedInt32Array()
	counts.resize(n)
	var spots := PackedVector2Array()
	spots.resize(n)
	# Squared distance from a unit up to which its hurt box is surely within radius, and past which it is not.
	var inner := PackedFloat32Array()
	inner.resize(n)
	var outer := PackedFloat32Array()
	outer.resize(n)
	for i in n:
		var pos := units[i].global_position
		spots[i] = Vector2(pos.x, pos.z)
		var sure := radius - sqrt(units[i].flat_hit_distance_sq(pos)) - CROWD_SLACK
		inner[i] = sure * sure if sure > 0.0 else -1.0
		var out := radius + units[i].flat_hit_reach() + CROWD_SLACK
		outer[i] = out * out
	var r2 := radius * radius
	for i in n:
		var spot := spots[i]
		var inner_i := inner[i]
		var outer_i := outer[i]
		var count := 0
		for j in range(i + 1, n):
			var d2 := spot.distance_squared_to(spots[j])
			if d2 <= inner[j] or (d2 <= outer[j] and units[j].flat_hit_distance_sq(units[i].global_position) <= r2):
				count += 1
			if d2 <= inner_i or (d2 <= outer_i and units[i].flat_hit_distance_sq(units[j].global_position) <= r2):
				counts[j] += 1
		counts[i] += count
	return counts

## Cu Tien: stuns the enemies within the card's radius of pos and throws them back, away from the tower and
## out from the middle. The arrow alone does the damage, to the one it hit.
func burst_giant(pos: Vector3) -> void:
	var card := TowerCards.card_level(get_tree(), TowerCards.GIANT) if is_inside_tree() else 0
	if card <= 0:
		return
	var radius := TowerCards.giant_value(&"radius", card)
	var push := TowerCards.giant_value(&"push", card)
	var stun := TowerCards.giant_value(&"stun", card)
	var back := pos - global_position
	back.y = 0.0
	back = back.normalized()
	for node in get_tree().get_nodes_in_group(&"enemy"):
		var e := node as Enemy
		if e == null or not e.can_be_targeted() or e.in_hazard_room or e.get_untyped_resist() <= 0.0 \
				or e.net_link != null or e.flat_hit_distance_sq(pos) > radius * radius:
			continue
		var out := e.global_position - pos
		out.y = 0.0
		e.apply_stun_push((back + out.normalized() * 0.5).normalized() * push, stun)
	giant_struck.emit(pos, radius)

## Loi Tien: from the enemy an arrow hit, lightning jumps to the nearest enemy it has not struck yet. Each
## one struck gets a zap (Enemy.add_shock).
## It does not aim, so it also reaches units a tower cannot target (stealth, the siege on the gate);
## only the ones nothing can hurt now are left out.
func strike_chain(first: Enemy, arrow_damage: float) -> void:
	var card := TowerCards.card_level(get_tree(), TowerCards.CHAIN) if is_inside_tree() else 0
	if card <= 0 or not is_instance_valid(first):
		return
	var reach := TowerCards.chain_value(&"jump_range", card)
	var raw := arrow_damage * TowerCards.chain_value(&"damage_pct", card)
	var struck: Array[Enemy] = [first]
	var points := PackedVector3Array([first.global_position])
	for i in int(TowerCards.chain_value(&"jumps", card)):
		var from := points[points.size() - 1]
		var next := _nearest_unstruck(from, reach, struck)
		if next == null:
			break
		struck.append(next)
		points.append(next.global_position)
		var info := _hit_enemy(next, raw, next.global_position - from)
		if not info.immune and is_instance_valid(next) and not next.is_dead:
			var stacks := next.shock_stacks
			var stunned := next.add_shock(int(TowerCards.chain_value(&"stacks", card)),
					TowerCards.chain_value(&"stack_duration", card), TowerCards.chain_value(&"stun", card))
			if stunned or next.shock_stacks > stacks:
				enemy_shocked.emit(next, next.shock_stacks, stunned)
	if points.size() > 1:
		chain_struck.emit(points)
		EventBus.sfx_requested.emit(&"tower_chain_zap", points[1], -1)

func _nearest_unstruck(from: Vector3, reach: float, struck: Array[Enemy]) -> Enemy:
	var best: Enemy = null
	var best_d2 := reach * reach
	for node in get_tree().get_nodes_in_group(&"enemy"):
		var e := node as Enemy
		if e == null or struck.has(e) or not e.can_be_targeted() or e.get_untyped_resist() <= 0.0:
			continue
		# A bat on its way takes nothing from a tower, so no jump is spent on it.
		if e.has_method(&"is_veiled") and e.call(&"is_veiled"):
			continue
		var d2 := e.flat_hit_distance_sq(from)
		if d2 <= best_d2:
			best = e
			best_d2 = d2
	return best

## A hit of a tower card: no damage type, like the tower's own shots.
func _hit_enemy(e: Enemy, raw: float, dir: Vector3) -> DamageInfo:
	dir.y = 0.0
	var info := DamageInfo.outgoing(raw, get_dealt_mult(), Enums.DamageType.PHYSICAL, self, 0.0, dir.normalized())
	info.typeless = true
	# The card draws its own hit, not the arrow's.
	info.is_area = true
	var amount := e.take_damage(info)
	EventBus.projectile_hit.emit(e, amount, &"", info.resist)
	return info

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
