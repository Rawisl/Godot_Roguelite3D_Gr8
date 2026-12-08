class_name PillarSequence
extends Node3D
## The five laser pillars of one Hazard room fight.
##
## Each pillar gets a random order 1..N (its height shows it). In that order, one pillar at a time
## charges and fires one beam at the commander: hazard_pillar_charge_times[0] seconds a pillar on
## the first round, [1] on the second, the last value from then on. While it charges only the
## crystal glows; hazard_laser_lock_time before it fires the pillar aims at the commander once and
## draws the line, which never turns after that. The beam runs on until it meets the floor or a
## wall. A beam that finds the commander outside an iframe takes hazard_laser_damage_pct of max HP.
##
## Pillars break with one cut each, but only in order; a cut out of order breaks nothing. When the
## last one breaks the boss loses hazard_pillars_boss_hp_pct of its max HP and is stunned for
## hazard_pillars_boss_stun seconds. The pillars do not come back in the same fight.

signal cleared

## Commander body radius added to the beam's half width for the hit test.
const COMMANDER_RADIUS := 0.45
## Height of the aim point above the commander's feet.
const AIM_HEIGHT := 1.0
## Longest beam, for one that meets no floor or wall.
const BEAM_MAX_LENGTH := 80.0
## Physics layer the beam stops on: the room's floor and walls (layer 1, "world").
const BEAM_STOP_MASK := 1

var pillars: Array[HazardPillar] = []  # index = order - 1
var next_to_break: int = 1
## Order of the pillar charging now, 0 when none.
var charging_order: int = 0
var round_index: int = 0
var done: bool = false

var _commander: Node3D
var _boss: BossEnemy
var _charge_total := 0.0
var _charge_left := 0.0
var _locked := false
var _locked_end := Vector3.ZERO


## Places one pillar on each spawn point (S1..S5 of the room), in an order drawn from rng.
func setup(spawn_points: Array[Marker3D], boss: BossEnemy, commander: Node3D, rng: RandomNumberGenerator) -> void:
	_boss = boss
	_commander = commander
	var count := mini(GameConfig.hazard_pillar_count, spawn_points.size())
	var orders: Array[int] = []
	for i in count:
		orders.append(i + 1)
	# Fisher-Yates with the seeded rng, so a replay draws the same order.
	for i in range(count - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var swap := orders[i]
		orders[i] = orders[j]
		orders[j] = swap
	pillars.resize(count)
	for i in count:
		var pillar := HazardPillar.new()
		var pillar_order := orders[i]
		pillar.name = "Pillar%d" % pillar_order
		pillar.setup(pillar_order, GameConfig.hazard_pillar_height_min + (pillar_order - 1) * GameConfig.hazard_pillar_height_step)
		add_child(pillar)
		pillar.global_position = spawn_points[i].global_position
		pillar.cut.connect(_on_pillar_cut)
		pillars[pillar_order - 1] = pillar
	if count > 0:
		_start_charge(1)


func get_pillar(pillar_order: int) -> HazardPillar:
	if pillar_order < 1 or pillar_order > pillars.size():
		return null
	return pillars[pillar_order - 1]


## Charge time of one pillar on the current round.
func charge_time() -> float:
	var times := GameConfig.hazard_pillar_charge_times
	if times.is_empty():
		return 1.0
	return times[mini(round_index, times.size() - 1)]


func _physics_process(delta: float) -> void:
	if done or charging_order == 0:
		return
	var pillar := get_pillar(charging_order)
	if pillar == null or pillar.broken:
		_advance()
		return
	_charge_left -= delta
	if not _locked and _charge_left <= GameConfig.hazard_laser_lock_time:
		_locked = true
		_locked_end = beam_end(pillar, _aim_point())
		pillar.show_aim(_locked_end)
	pillar.set_charge(1.0 - _charge_left / maxf(_charge_total, 0.001))
	if _charge_left <= 0.0:
		_fire(pillar)
		_advance()


func _aim_point() -> Vector3:
	if not is_instance_valid(_commander):
		return global_position
	return _commander.global_position + Vector3.UP * AIM_HEIGHT


func _start_charge(pillar_order: int) -> void:
	charging_order = pillar_order
	_charge_total = charge_time()
	_charge_left = _charge_total
	_locked = false
	EventBus.hazard_pillar_charging.emit(pillar_order, _charge_total)


## Next standing pillar after the one that just fired or broke; past the last one a new round starts.
func _advance() -> void:
	var previous := charging_order
	var pillar := get_pillar(previous)
	if pillar != null:
		pillar.set_charge(0.0)
		pillar.hide_aim()
	charging_order = 0
	if done:
		return
	var candidate := previous
	for _i in pillars.size():
		candidate += 1
		if candidate > pillars.size():
			candidate = 1
			round_index += 1
		var next := get_pillar(candidate)
		if next != null and not next.broken:
			_start_charge(candidate)
			return


func _fire(pillar: HazardPillar) -> void:
	if not _locked:
		_locked_end = beam_end(pillar, _aim_point())
	pillar.fire(_locked_end)
	var hit := beam_hits_commander(pillar.global_position, _locked_end)
	if hit:
		_damage_commander(pillar)
	EventBus.hazard_pillar_fired.emit(pillar.order, hit)


## Where a beam from the pillar's crystal through target ends: the first floor or wall it meets,
## or BEAM_MAX_LENGTH away when it meets none.
func beam_end(pillar: HazardPillar, target: Vector3) -> Vector3:
	var from := pillar.get_muzzle()
	var dir := target - from
	if dir.length_squared() < 0.0001:
		return target
	var far := from + dir.normalized() * BEAM_MAX_LENGTH
	var query := PhysicsRayQueryParameters3D.create(from, far, BEAM_STOP_MASK, [pillar.get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	return hit.position if not hit.is_empty() else far


## Flat test: the commander stands within half the beam width (plus its body) of the line from the
## pillar to the point where the beam ends (see beam_end).
func beam_hits_commander(from: Vector3, end: Vector3) -> bool:
	if not is_instance_valid(_commander):
		return false
	var a := Vector2(from.x, from.z)
	var b := Vector2(end.x, end.z)
	var dir := b - a
	if dir.length_squared() < 0.0001:
		return false
	var p := Vector2(_commander.global_position.x, _commander.global_position.z)
	var closest := Geometry2D.get_closest_point_to_segment(p, a, b)
	return p.distance_to(closest) <= GameConfig.hazard_laser_width * 0.5 + COMMANDER_RADIUS


## A share of max HP that skips armor. Dodge and skill iframes stop it: the beam is meant to be
## dodged, so it does not use TRUE damage's way through them.
func _damage_commander(pillar: HazardPillar) -> void:
	if _commander.has_method(&"has_iframe") and bool(_commander.call(&"has_iframe")):
		return
	var health := _commander.get(&"health") as HealthComponent
	if health == null or not health.is_alive():
		return
	var amount := maxi(1, ceili(float(health.max_hp) * GameConfig.hazard_laser_damage_pct))
	var info := DamageInfo.new(amount, Enums.DamageType.TRUE, pillar)
	_commander.call(&"take_damage", info)


func _on_pillar_cut(pillar: HazardPillar) -> void:
	if done or pillar.broken:
		return
	if pillar.order != next_to_break:
		pillar.flash_wrong()
		EventBus.hazard_pillar_wrong_hit.emit(pillar.order)
		return
	pillar.break_apart()
	EventBus.hazard_pillar_broken.emit(pillar.order)
	next_to_break += 1
	if next_to_break > pillars.size():
		_finish()
	elif pillar.order == charging_order:
		_advance()


func _finish() -> void:
	done = true
	charging_order = 0
	if is_instance_valid(_boss) and not _boss.is_dead:
		_boss.lose_max_hp_share(GameConfig.hazard_pillars_boss_hp_pct)
		if not _boss.is_dead:
			_boss.apply_hazard_stun(GameConfig.hazard_pillars_boss_stun)
	EventBus.hazard_pillars_cleared.emit()
	cleared.emit()
