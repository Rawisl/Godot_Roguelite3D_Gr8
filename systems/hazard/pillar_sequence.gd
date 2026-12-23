class_name PillarSequence
extends Node3D
## The five laser pillars of one Hazard room fight.
##
## Each pillar gets a random order 1..N (its height shows it). The pillars wait under the floor
## until start(): then they rise one after another in that order (hazard_pillar_rise_*), and
## `risen` fires once the last is up. Only then, in that order, one pillar at a time charges and
## fires one beam at the commander: hazard_pillar_charge_times[0] seconds a pillar on the first
## round, [1] on the second, the last value from then on. A round is N charges, however many
## pillars still stand. While it charges only the core glows;
## hazard_laser_lock_time before it fires the pillar aims at the commander once and lays the
## warning strip on the floor, which never turns after that. The beam is level, at the core's
## height, and runs straight on for BEAM_LENGTH, over the low walls and off the island. A beam that
## finds the commander outside an iframe takes hazard_laser_damage_pct of max HP.
##
## Pillars break with one cut each, but only in order; a cut out of order breaks nothing, and every
## pillar whose turn has not come wears a purple shield. When the
## last one breaks the boss loses hazard_pillars_boss_hp_pct of its HP left and is stunned for
## hazard_pillars_boss_stun seconds. The pillars do not come back in the same fight.

signal cleared
## Every pillar is up; the first one starts to charge.
signal risen

## Commander body radius added to the beam's half width for the hit test.
const COMMANDER_RADIUS := 0.45
## Height of the aim point above the commander's feet.
const AIM_HEIGHT := 1.0
## Length of every beam: across the whole room from any pad and out past the rim.
const BEAM_LENGTH := 45.0

var pillars: Array[HazardPillar] = []  # index = order - 1
var next_to_break: int = 1
## Order of the pillar charging now, 0 when none.
var charging_order: int = 0
## Round of the charges: one round is as many charges as there were pillars at the start, so
## breaking pillars never speeds the lasers up; the last pillar standing fires at the pace the
## whole set would.
var round_index: int = 0
var done: bool = false
## True from start() until the last pillar is up.
var rising: bool = false

var _commander: Node3D
var _boss: BossEnemy
var _charge_total := 0.0
var _charge_left := 0.0
var _locked := false
var _locked_end := Vector3.ZERO
var _rise_elapsed := 0.0
## Charges started since the first one.
var _charges := 0


## Places one pillar, still under the floor, on each spawn point (S1..S5 of the room), in an
## order drawn from rng. Nothing rises or charges before start().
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
		pillar.set_rise(0.0)
		add_child(pillar)
		pillar.global_position = spawn_points[i].global_position
		pillar.cut.connect(_on_pillar_cut)
		pillars[pillar_order - 1] = pillar
	_update_shields()


## Every standing pillar but the next to break wears a shield.
func _update_shields() -> void:
	for pillar in pillars:
		pillar.set_shielded(pillar.order > next_to_break)


## The pillars rise in order, then the first charges. Called once the room is shown.
func start() -> void:
	if rising or done or charging_order != 0:
		return
	rising = true
	_rise_elapsed = 0.0


## Puts every pillar up at once and starts the first charge (tests, reduced motion).
func finish_rise() -> void:
	if done or charging_order != 0:
		return
	for pillar in pillars:
		pillar.set_rise(1.0)
	rising = false
	risen.emit()
	if not pillars.is_empty():
		_start_charge(1)


## Seconds from start() until the first charge.
static func rise_duration(count: int) -> float:
	return maxf(count - 1, 0) * GameConfig.hazard_pillar_rise_stagger 			+ GameConfig.hazard_pillar_rise_time + GameConfig.hazard_pillar_rise_hold


func _tick_rise(delta: float) -> void:
	_rise_elapsed += delta
	for pillar in pillars:
		var begin := (pillar.order - 1) * GameConfig.hazard_pillar_rise_stagger
		pillar.set_rise((_rise_elapsed - begin) / maxf(GameConfig.hazard_pillar_rise_time, 0.001))
	if _rise_elapsed >= rise_duration(pillars.size()):
		finish_rise()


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
	if rising:
		_tick_rise(delta)
		return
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
	if _locked:
		var lock := maxf(GameConfig.hazard_laser_lock_time, 0.001)
		pillar.set_aim_progress(1.0 - _charge_left / lock)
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
	round_index = _charges / maxi(pillars.size(), 1)
	_charges += 1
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


## Where a beam from the pillar's core toward target ends: level with the core, BEAM_LENGTH away
## along the flat direction to target. Walls do not stop it; it runs over them.
func beam_end(pillar: HazardPillar, target: Vector3) -> Vector3:
	var from := pillar.get_muzzle()
	var dir := Vector3(target.x - from.x, 0.0, target.z - from.z)
	if dir.length_squared() < 0.0001:
		dir = -pillar.global_basis.z
		dir.y = 0.0
		if dir.length_squared() < 0.0001:
			dir = Vector3.FORWARD
	return from + dir.normalized() * BEAM_LENGTH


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
## dodged, so it does not use true damage's way through them.
func _damage_commander(pillar: HazardPillar) -> void:
	if _commander.has_method(&"has_iframe") and bool(_commander.call(&"has_iframe")):
		return
	var health := _commander.get(&"health") as HealthComponent
	if health == null or not health.is_alive():
		return
	var amount := maxi(1, ceili(float(health.max_hp) * GameConfig.hazard_laser_damage_pct))
	var info := DamageInfo.true_damage(amount, pillar)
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
	_update_shields()
	if next_to_break > pillars.size():
		_finish()
	elif pillar.order == charging_order:
		_advance()


func _finish() -> void:
	done = true
	charging_order = 0
	if is_instance_valid(_boss) and not _boss.is_dead:
		_boss.lose_current_hp_share(GameConfig.hazard_pillars_boss_hp_pct)
		if not _boss.is_dead:
			_boss.apply_hazard_stun(GameConfig.hazard_pillars_boss_stun)
	EventBus.hazard_pillars_cleared.emit()
	cleared.emit()
