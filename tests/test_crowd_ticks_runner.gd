extends Node3D
## Test for CrowdTicks: who of a crowd lets a tick pass and who never does, and that walking, turning, sliding
## along a wall, burning and every clock come out the same as when each unit thinks every tick.
## Not shipped. Run with F6 or headless, prints OK/FAIL per case then quits.

const GRUNT := preload("res://entities/enemy/grunt.tscn")
const ARCHER := preload("res://entities/enemy/archer.tscn")
const BULWARK := preload("res://entities/enemy/bulwark.tscn")
const TROLL := preload("res://levels/cave/enemies/units/snow_troll.tscn")
const TICK := 1.0 / 60.0
const FAR := Vector3(40.0, 0.05, 0.0)

var _pass := 0
var _fail := 0
var _ticks: CrowdTicks
var _hero: CharacterBody3D
var _units: Array[Enemy] = []


func _ready() -> void:
	_box(Vector3(0.0, -0.5, 0.0), Vector3(200.0, 1.0, 200.0))
	_hero = CharacterBody3D.new()
	_hero.position = Vector3(-80.0, 0.0, 0.0)
	_hero.add_to_group(&"commander")
	add_child(_hero)
	var applier := QualityApplier.new()
	add_child(applier)
	_ticks = applier.get_node_or_null(^"CrowdTicks") as CrowdTicks
	_check("every level with a QualityApplier has it", _ticks != null and Enemy.crowd_ticks == _ticks)
	await _test_few()
	await _test_turns()
	await _test_who_never_rests()
	await _test_same_walk()
	await _test_same_turn()
	await _test_same_troll_turn()
	await _test_same_wall()
	await _test_same_burn()
	await _test_arena_time()
	await _test_gone()
	print("[test] done: %d passed, %d failed" % [_pass, _fail])
	get_tree().quit(1 if _fail > 0 else 0)


func _check(what: String, ok: bool) -> void:
	_pass += int(ok)
	_fail += int(not ok)
	print("%s %s" % ["OK  " if ok else "FAIL", what])


func _box(at: Vector3, size: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	body.position = at
	add_child(body)
	return body


func _wait(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


## A unit walking to where, on its feet.
func _spawn(scene: PackedScene, at: Vector3, where := Vector3(-60.0, 0.0, 0.0)) -> Enemy:
	var unit := scene.instantiate() as Enemy
	unit.position = at
	add_child(unit)
	unit.spawn_grace = false
	unit.is_in_spawn_zone = false
	unit.nav.avoidance_enabled = false
	unit.set_target_position(where)
	unit.change_state(Enums.EnemyState.ADVANCE)
	_units.append(unit)
	return unit


func _clear() -> void:
	for unit in _units:
		if is_instance_valid(unit):
			unit.free()
	_units.clear()
	Enemy.invalidate_node_cache()


func _take_turns(on: bool) -> void:
	_ticks.min_units = 1 if on else 1000000


## Ticks of count in which unit thought.
func _thoughts(unit: Enemy, count: int) -> int:
	var seen := 0
	for i in count:
		var before := unit.life_timer
		await get_tree().physics_frame
		seen += int(unit.life_timer != before)
	return seen


func _test_few() -> void:
	for i in _ticks.min_units - 1:
		_spawn(GRUNT, FAR + Vector3(0.0, 0.0, i * 1.5))
	await _wait(5)
	_check("one unit short of a crowd: all think every tick", await _thoughts(_units[0], 20) == 20)
	_spawn(GRUNT, FAR + Vector3(3.0, 0.0, 0.0))
	await _wait(5)
	_check("with one more they take turns", await _thoughts(_units[0], 20) == 10)


func _test_turns() -> void:
	var most := 0
	var least := 1000
	for i in 12:
		var before: Array = _units.map(func(unit: Enemy) -> float: return unit.life_timer)
		await get_tree().physics_frame
		var busy := 0
		for k in _units.size():
			busy += int(_units[k].life_timer != before[k])
		most = maxi(most, busy)
		least = mini(least, busy)
	_check("half of them in one tick, half in the next (%d to %d of %d)" % [least, most, _units.size()],
			most - least <= 2 and most <= _units.size() / 2 + 1)
	var from := _units[3].life_timer
	await _wait(60)
	_check("its clocks keep the time", absf(_units[3].life_timer - from - 60 * TICK) <= TICK + 0.001)
	_clear()


func _test_who_never_rests() -> void:
	_take_turns(true)
	var unit := _spawn(GRUNT, FAR)
	await _wait(5)
	_check("far from the commander it rests", await _thoughts(unit, 20) == 10)
	_hero.position = unit.position + Vector3(0.0, 0.0, 2.0)
	await _wait(2)
	_check("next to the commander it never does", await _thoughts(unit, 10) == 10)
	_hero.position = Vector3(-80.0, 0.0, 0.0)
	await _wait(2)
	unit.apply_stun(1.0)
	_check("nor while stunned", unit.current_state == Enums.EnemyState.STAGGER and await _thoughts(unit, 20) == 20)
	_clear()
	unit = _spawn(GRUNT, FAR)
	await _wait(5)
	unit.apply_skill_slide(Vector3(2.0, 0.0, 0.0), 0.4)
	_check("nor while pushed", await _thoughts(unit, 12) == 12)
	_check("a swing does not wait", _never_rests_in(unit, Enums.EnemyState.ATTACK))
	_check("nor a blow taken", _never_rests_in(unit, Enums.EnemyState.STAGGER))
	var archer := _spawn(ARCHER, FAR + Vector3(0.0, 0.0, 4.0)) as SkillEnemy
	await _wait(15)
	_check("an archer that walks may rest", archer.can_rest_tick())
	archer.skill = &"test"
	_check("nor does a skill wait", not archer.can_rest_tick())
	archer.skill = &""
	var boss := _spawn(BULWARK, FAR + Vector3(0.0, 0.0, 12.0))
	await _wait(5)
	_check("nor does a boss", not boss.can_rest_tick())
	_clear()


func _never_rests_in(unit: Enemy, state: Enums.EnemyState) -> bool:
	var was := unit.current_state
	unit.current_state = state
	var never := not unit.can_rest_tick()
	unit.current_state = was
	return never


## What measure returns for a unit that thinks every tick, and for one that takes turns.
func _both(measure: Callable) -> Array:
	var found := []
	for turns: bool in [false, true]:
		_take_turns(turns)
		await _wait(2)
		found.append(await measure.call())
		_clear()
	return found


func _test_same_walk() -> void:
	var ways := await _both(func() -> Vector3:
		var unit := _spawn(GRUNT, FAR)
		await _wait(10)
		var from := unit.global_position
		await _wait(120)
		return unit.global_position - from)
	print("     walked %s and %s" % ways)
	_check("it walks as far in two seconds", (ways[0] as Vector3).length() > 3.0 and (ways[0] as Vector3).distance_to(ways[1]) < 0.08)
	_take_turns(true)
	var unit := _spawn(GRUNT, FAR)
	await _wait(10)
	var longest := 0.0
	var shortest := INF
	for i in 30:
		var before := unit.global_position
		await get_tree().physics_frame
		var step := before.distance_to(unit.global_position)
		longest = maxf(longest, step)
		shortest = minf(shortest, step)
	_check("and as smoothly: every tick a step (%.4f to %.4f)" % [shortest, longest], shortest > longest * 0.95)
	_clear()


func _test_same_turn() -> void:
	var yaws := await _both(func() -> float:
		var unit := _spawn(GRUNT, FAR)
		await _wait(60)
		unit.rotation.y += 2.0
		await _wait(6)
		return unit.rotation.y)
	print("     turned to %.3f and %.3f" % yaws)
	_check("it turns as fast", absf(angle_difference(yaws[0], yaws[1])) < 0.2)


## The troll holds its turn to a rate of its own, in a hook that runs every tick on top of the base one.
func _test_same_troll_turn() -> void:
	var turned := await _both(func() -> float:
		var unit := _spawn(TROLL, FAR)
		await _wait(60)
		unit.rotation.y += 2.5
		var from := unit.rotation.y
		await _wait(20)
		return absf(angle_difference(from, unit.rotation.y)))
	print("     the troll turned %.3f and %.3f" % turned)
	_check("a unit that paces its own turn comes round as fast", turned[0] > 0.5 and absf(turned[0] - turned[1]) < 0.2)


func _test_same_wall() -> void:
	# Along a wall that lies across its way at a slant.
	var wall := _box(Vector3(30.0, 1.0, 0.0), Vector3(1.0, 4.0, 60.0))
	wall.rotation.y = deg_to_rad(35.0)
	var ends := await _both(func() -> Vector3:
		var unit := _spawn(GRUNT, FAR)
		await _wait(260)
		return unit.global_position)
	print("     ended at %s and %s" % ends)
	var through: float = wall.to_local(ends[1]).x
	_check("it does not get through a wall", through > 0.5)
	_check("and slides along it as fast", (ends[0] as Vector3).distance_to(ends[1]) < 0.25)
	wall.free()


func _test_same_burn() -> void:
	var lost := await _both(func() -> int:
		var unit := _spawn(GRUNT, FAR)
		unit.health.max_hp = 1000
		unit.health.hp = 1000
		await _wait(5)
		unit.apply_burn(300.0, 3.0, Enums.DamageType.MAGIC)
		await _wait(200)
		return 1000 - unit.health.hp)
	_check("a fire takes as much from it (%d and %d)" % lost, lost[0] == lost[1] and int(lost[0]) > 0)


func _test_arena_time() -> void:
	_take_turns(true)
	var unit := _spawn(GRUNT, FAR)
	await _wait(10)
	var from := unit.global_position
	await _wait(60)
	var full := unit.global_position.distance_to(from)
	unit._arena_time_factor = 0.5
	from = unit.global_position
	unit._has_rested = false
	unit._rest_tick(TICK)
	var step := unit.global_position.distance_to(from)
	_check("at half arena time the tick it lets pass is half a step", absf(step - full / 60.0 * 0.5) < 0.004)
	_clear()


func _test_gone() -> void:
	var unit := _spawn(GRUNT, FAR)
	_ticks.get_parent().free()
	await _wait(5)
	_check("without it every unit thinks every tick", Enemy.crowd_ticks == null and await _thoughts(unit, 20) == 20)
	_clear()
