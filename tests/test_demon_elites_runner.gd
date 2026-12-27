extends Node
## The move only the elite of each dark point demon has, on the real level: it is told, it lands, it can be got out of or
## broken, and nothing of it stays behind.

const DarkPointGame := preload("res://levels/dark_point/dark_point_game.gd")
const ARROW := preload("res://entities/tower/arrow.tscn")
## Degrees of an opening between two lanes, clear of their lamps.
const OPEN := 132.0

var passes := 0
var fails := 0
var _level: Node3D
var _commander: CharacterBody3D
var _rules: DemonRules
var _waves: WaveManager
var _run: RunState


func _ready() -> void:
	TimeManager.reset()
	_run = RunState.new()
	_run.mode = GameModeData.load_mode(GameModeData.DARK_POINT)
	add_child(_run)
	_level = (load("res://levels/dark_point/dark_point_level.tscn") as PackedScene).instantiate()
	add_child(_level)
	_commander = preload("res://entities/commander/commander.tscn").instantiate()
	_commander.position = (_level.get_node(^"Markers/DeployPoint") as Node3D).position
	add_child(_commander)
	_rules = DemonRules.find(get_tree())
	_waves = WaveManager.new()
	DarkPointGame.dress_waves(_waves)
	add_child(_waves)
	_waves._collect_spawn_zones()
	_waves.enemy_container = _level
	_waves.run_seed = 5
	_waves.set_physics_process(false)
	var map := _level.get_world_3d().navigation_map
	for i in 120:
		await get_tree().physics_frame
		if i >= 5 and _is_map_ready(map):
			break
	await test_rules()
	await test_offerling()
	await test_leech()
	await test_breaker()
	await test_trader()
	await test_pile()
	await test_furnace()
	await test_stalker()
	await test_ward()
	await test_warden()
	await test_caller()
	print("TEST SUMMARY: %d PASSED, %d FAILED" % [passes, fails])
	TimeManager.reset()
	Engine.time_scale = 1.0
	get_tree().quit(0 if fails == 0 else 1)


#region Helpers
func assert_true(condition: bool, label: String) -> void:
	if condition:
		passes += 1
		print("[PASS] %s" % label)
		return
	fails += 1
	printerr("[FAIL] %s" % label)


func _is_map_ready(map: RID) -> bool:
	if NavigationServer3D.map_get_iteration_id(map) == 0:
		return false
	var start := _lane(1).curve.get_point_position(0)
	return not NavigationServer3D.map_get_path(map, start, _at(11.2, -55.0), true, 1).is_empty()


func _frames(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


func _until(condition: Callable, seconds: float) -> bool:
	Engine.time_scale = 4.0
	var left := seconds
	while left > 0.0 and not condition.call():
		await get_tree().physics_frame
		left -= get_physics_process_delta_time()
	Engine.time_scale = 1.0
	return condition.call()


func _at(metres: float, degrees: float) -> Vector3:
	return Vector3(cos(deg_to_rad(degrees)), 0.0, sin(deg_to_rad(degrees))) * metres


func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _lane(number: int) -> Path3D:
	return _level.get_node("LaneCurve%d" % number) as Path3D


func _spawn(id: StringName, at: Vector3, lane := 1, wave := 1) -> DemonEnemy:
	var unit := (DarkPointGame.DEMONS[id] as PackedScene).instantiate() as DemonEnemy
	unit.position = at
	unit.lane_path = _lane(lane)
	unit.apply_wave_scale(1.0, 1.0, 1.0, wave)
	_level.add_child(unit)
	unit.spawn_grace = false
	unit.is_in_spawn_zone = false
	unit.change_state(Enums.EnemyState.ADVANCE)
	return unit


func _put_commander(at: Vector3) -> void:
	_commander.global_position = at + Vector3.UP * 0.05
	_commander.velocity = Vector3.ZERO
	_commander.health.max_hp = 100000
	_commander.health.hp = 100000
	await _frames(3)


func _sword_hit(damage: int) -> DamageInfo:
	var info := DamageInfo.new(damage, Enums.DamageType.PHYSICAL, _commander, 0.0, Vector3.FORWARD)
	info.poise_damage = 1
	return info


func _clean() -> void:
	for node in get_tree().get_nodes_in_group(&"enemy"):
		(node as Enemy).cull(&"TEST")
	for node in get_tree().get_nodes_in_group(&"tower"):
		node.queue_free()
	for node in get_tree().get_nodes_in_group(DemonPortal.GROUP):
		node.queue_free()
	_rules._reset()
	await _frames(4)
	Enemy.invalidate_node_cache()
#endregion


## An elite that is ready to use its move at once.
func _elite(id: StringName, at: Vector3, lane := 1) -> DemonEnemy:
	var unit := _spawn(id, at, lane)
	unit.make_elite(1.5)
	unit._blow_rest_left = 99.0
	var move := unit.elite_move()
	if move != null:
		move.rest_left = 0.0
	return unit


func _place() -> Vector3:
	return _at(30.0, OPEN)


func _begun(unit: DemonEnemy) -> bool:
	return await _until(func() -> bool: return is_instance_valid(unit) and unit.is_in_elite_move(), 4.0)


func _left(kind: String) -> int:
	var found := 0
	for node in _level.get_children():
		if not node.is_queued_for_deletion() and (node.get_script() as Script) != null and (node.get_script() as Script).get_global_name() == kind:
			found += 1
	return found
#endregion


func test_rules() -> void:
	print("\n[1] Who has one, and how many at once")
	var right := true
	for id: StringName in DarkPointGame.DEMONS:
		var plain := DarkPointGame.DEMONS[id].instantiate() as DemonEnemy
		var has := plain.elite_move_path != ""
		if has:
			right = right and ResourceLoader.exists(plain.elite_move_path)
		elif not id in [&"corpse_pile", &"pile_giant", &"living_altar"]:
			right = false
		plain.free()
	assert_true(right, "every kind has its move but the pile, whose is its death")
	await _put_commander(_place())
	var plain := _spawn(&"mana_leech", _place() + Vector3(-5.0, 0.0, 0.0))
	assert_true(plain.elite_move() == null, "a plain demon has none")
	await _clean()
	var fresh := _spawn(&"mana_leech", _place() + Vector3(-5.0, 0.0, 0.0))
	fresh.make_elite(1.5)
	assert_true(fresh.elite_move().rest_left == fresh.demon().elite_first, "an elite waits before its first")
	await _clean()
	var three: Array[DemonEnemy] = []
	for i in 3:
		three.append(_elite(&"life_trader", _place() + Vector3(-5.0, 0.0, 2.0 * i - 2.0)))
	await _begun(three[0])
	await _frames(20)
	assert_true(three.filter(func(unit: DemonEnemy) -> bool: return unit.is_in_elite_move()).size() == 2, "two at once, no more")
	await _clean()


func test_offerling() -> void:
	print("\n[2] Offerling: hurls another toward the altar")
	await _put_commander(_at(12.0, -56.0))
	var at := _lane(3).to_global(_lane(3).curve.sample_baked(6.0))
	var elite := _elite(&"offerling", at, 3)
	var other := _spawn(&"offerling", at + Vector3(1.5, 0.0, 0.0), 3) as Offerling
	var altar := _rules.nearest_altar(other)
	var gap := _flat(other.global_position, altar.global_position)
	assert_true(await _begun(elite) and other.is_held, "it snatches up the one beside it")
	await _until(func() -> bool: return other.global_position.y > 2.0, 1.0)
	assert_true(other.global_position.y > 2.0, "over its head")
	await _until(func() -> bool: return not other.is_held, 3.0)
	assert_true(_flat(other.global_position, altar.global_position) < gap - 5.0 and absf(other.global_position.y) < 0.3, "it comes down nearer to the altar (%.0f to %.0f m)" % [gap, _flat(other.global_position, altar.global_position)])
	var from := other.global_position
	await _until(func() -> bool: return _flat(other.global_position, from) > 1.0, 3.0)
	assert_true(_flat(other.global_position, from) > 1.0 or other.is_casting(), "and goes on by itself")
	await _clean()
	elite = _elite(&"offerling", at, 3)
	other = _spawn(&"offerling", at + Vector3(1.5, 0.0, 0.0), 3) as Offerling
	await _begun(elite)
	await _frames(12)
	elite.stun_for(1.0)
	assert_true(not other.is_held and other.current_state == Enums.EnemyState.STAGGER and absf(other.global_position.y) < 0.3, "stunned, it drops the one it holds, stunned as well")
	await _clean()
	elite = _elite(&"offerling", at, 3)
	other = _spawn(&"offerling", at + Vector3(1.5, 0.0, 0.0), 3) as Offerling
	await _begun(elite)
	await _frames(12)
	elite.cull(&"TEST")
	assert_true(not other.is_held and other.is_physics_processing(), "nor does its end leave one in the air")
	await _clean()


func test_leech() -> void:
	print("\n[3] Mana Leech: three leaps")
	await _put_commander(_place())
	var leech := _elite(&"mana_leech", _place() + Vector3(-5.0, 0.0, 0.0))
	var leaps := [0]
	var count := func(_kind: StringName, _at_: Vector3, _way: Vector3, _reach: float, _arc: float, _width: float, seconds: float) -> void:
		if seconds > 0.7:
			leaps[0] += 1
	EventBus.melee_telegraph_started.connect(count)
	var hp: int = _commander.health.hp
	assert_true(await _begun(leech), "it begins")
	await _until(func() -> bool: return not leech.is_in_elite_move(), 8.0)
	assert_true(leaps[0] == 3 and _commander.health.hp < hp, "three strips, one after the other, and they hurt (%d)" % leaps[0])
	assert_true(leech.current_state != Enums.EnemyState.STAGGER, "having drunk, it is not spent")
	await _clean()
	leech = _elite(&"mana_leech", _place() + Vector3(-5.0, 0.0, 0.0))
	await _begun(leech)
	Engine.time_scale = 2.0
	var turn := 1.0
	for i in 600:
		await get_tree().physics_frame
		if not is_instance_valid(leech) or not leech.is_in_elite_move():
			break
		if leech.is_blowing() and leech.blow_left < 0.3 and leech._blow_area.touches(_commander.global_position, 1.2):
			_commander.global_position += leech._blow_area.way.cross(Vector3.UP) * 3.2 * turn
			turn = -turn
	Engine.time_scale = 1.0
	assert_true(leech.current_state == Enums.EnemyState.STAGGER and leech.stagger_timer > 1.0, "all three dodged, it lies there spent")
	EventBus.melee_telegraph_started.disconnect(count)
	await _clean()


func test_breaker() -> void:
	print("\n[4] Blade Breaker: a mound, then the ram")
	await _put_commander(_place())
	var breaker := _elite(&"blade_breaker", _place() + Vector3(-6.0, 0.0, 0.0))
	var hp: int = _commander.health.hp
	assert_true(await _begun(breaker), "it begins")
	var move := breaker.elite_move()
	var strip: DemonArea = move.get(&"_strip")
	assert_true(is_equal_approx(strip.reach, 10.0) and is_equal_approx(strip.width, 2.4), "a strip of 10 by 2.4 m (%.1f by %.1f)" % [strip.reach, strip.width])
	await _until(func() -> bool: return _left("StoneMound") == 1, 2.0)
	assert_true(_left("StoneMound") == 1 and _commander.health.hp < hp, "the ground splits under the commander and a mound comes up")
	var mound_at := strip.origin + strip.way * strip.reach
	# In the way of the ram, but off the strip the ground split along.
	await _put_commander(strip.origin + strip.way * 5.0 + strip.way.cross(Vector3.UP) * 1.4)
	hp = _commander.health.hp
	var gap := _flat(_commander.global_position, mound_at)
	await _until(func() -> bool: return move.get(&"_has_thrown") == true, 2.0)
	assert_true(_commander.health.hp < hp, "the ram hits whoever is in its way")
	await _until(func() -> bool: return not breaker.is_in_elite_move(), 1.0)
	assert_true(_flat(_commander.global_position, mound_at) < gap - 2.0, "and throws them on, up to the mound (%.1f to %.1f m)" % [gap, _flat(_commander.global_position, mound_at)])
	assert_true(_left("StoneMound") == 0, "which bursts and is gone")
	await _clean()
	await _put_commander(_place())
	breaker = _elite(&"blade_breaker", _place() + Vector3(-6.0, 0.0, 0.0))
	await _begun(breaker)
	move = breaker.elite_move()
	strip = move.get(&"_strip")
	await _until(func() -> bool: return _left("StoneMound") == 1, 2.0)
	mound_at = strip.origin + strip.way * strip.reach
	await _put_commander(mound_at + strip.way.cross(Vector3.UP) * 5.5)
	hp = _commander.health.hp
	await _until(func() -> bool: return not breaker.is_in_elite_move(), 3.0)
	await _frames(8)
	assert_true(_commander.health.hp < hp and move.get(&"_has_thrown") == false, "the burst alone reaches 6 m")
	await _clean()
	await _put_commander(_place())
	breaker = _elite(&"blade_breaker", _place() + Vector3(-6.0, 0.0, 0.0))
	await _begun(breaker)
	await _put_commander(_place() + Vector3(-6.0, 0.0, -9.0))
	hp = _commander.health.hp
	await _until(func() -> bool: return _left("StoneMound") == 1, 2.0)
	breaker.stun_for(1.0)
	await _until(func() -> bool: return _left("StoneMound") == 0, 5.0)
	assert_true(_commander.health.hp == hp and _left("StoneMound") == 0, "stunned before the ram, it hurts nobody and the mound sinks by itself")
	await _clean()


func test_trader() -> void:
	print("\n[5] Life Trader: borrowed blood")
	await _put_commander(_place())
	var trader := _elite(&"life_trader", _place() + Vector3(-6.0, 0.0, 0.0))
	var heir := _spawn(&"living_furnace", _place() + Vector3(-9.0, 0.0, 3.0))
	heir.set_physics_process(false)
	heir.health.set_max_hp(99999)
	heir.health.hp = 40
	var hp: int = _commander.health.hp
	assert_true(await _begun(trader), "it begins")
	await _until(func() -> bool: return _left("BloodLoan") == 1, 3.0)
	trader.set_physics_process(false)
	var taken: int = hp - _commander.health.hp
	assert_true(taken == roundi(hp * trader.demon().elite_share), "a share of the commander's blood is drawn (%d of %d)" % [taken, hp])
	await _until(func() -> bool: return _left("BloodLoan") == 0, 6.0)
	assert_true(heir.health.hp == mini(40 + taken * 2, heir.health.max_hp), "it heals the strongest demon near, twice over (%d after %d taken)" % [heir.health.hp, taken])
	await _clean()
	await _put_commander(_place())
	trader = _elite(&"life_trader", _place() + Vector3(-6.0, 0.0, 0.0))
	hp = _commander.health.hp
	await _begun(trader)
	await _until(func() -> bool: return _left("BloodLoan") == 1, 3.0)
	trader.set_physics_process(false)
	await _until(func() -> bool: return false, 0.6)
	for node in _level.get_children():
		if node is BloodLoan:
			_commander.global_position = (node as Node3D).global_position * Vector3(1.0, 0.0, 1.0)
	await _frames(3)
	assert_true(_left("BloodLoan") == 0 and _commander.health.hp >= hp - 1, "touched on its way, it all goes back")
	await _clean()
	await _put_commander(_place())
	trader = _elite(&"life_trader", _place() + Vector3(-6.0, 0.0, 0.0))
	await _begun(trader)
	await _put_commander(_place() + Vector3(8.0, 0.0, 0.0))
	hp = _commander.health.hp
	await _frames(6)
	assert_true(not trader.is_in_elite_move() and _commander.health.hp == hp, "out of reach the thread breaks")
	await _clean()


func test_pile() -> void:
	print("\n[6] Corpse Pile: comes apart and back together")
	await _put_commander(_at(12.0, -56.0))
	var pile := _elite(&"corpse_pile", _place()) as CorpsePile
	pile.set_physics_process(true)
	var died := [0]
	var on_died := func(kind: StringName, _w: int, _g: int, _x: float, _m: int, _p: Vector3, _k: StringName, _h: bool, _z: bool) -> void:
		if kind == &"corpse_pile":
			died[0] += 1
	EventBus.enemy_died.connect(on_died)
	pile.take_damage(DamageInfo.new(99999, Enums.DamageType.PHYSICAL, _commander))
	assert_true(pile.is_reviving and not pile.is_dead and pile._pieces.size() == 3 and died[0] == 0, "cut down, it lies in three pieces and is not dead yet")
	var fair := pile._pieces.all(func(piece: CorpsePiece) -> bool: return piece.health.max_hp == roundi(pile.health.max_hp * 0.2))
	assert_true(fair, "each with a fifth of its HP")
	assert_true(pile.take_damage(DamageInfo.new(50, Enums.DamageType.PHYSICAL, _commander)) == 0, "what is left of it cannot be hit")
	var back := await _until(func() -> bool: return not pile.is_reviving, 5.5)
	assert_true(back and pile.health.hp >= roundi(pile.health.max_hp * 0.25), "the first one back raises it with a quarter")
	await _until(func() -> bool: return pile._pieces.is_empty(), 5.0)
	assert_true(pile.health.hp >= roundi(pile.health.max_hp * 0.74), "all three make three quarters (%d of %d)" % [pile.health.hp, pile.health.max_hp])
	pile.take_damage(DamageInfo.new(99999, Enums.DamageType.PHYSICAL, _commander))
	assert_true(pile.is_dead and died[0] == 1, "the next time it is dead for good")
	await _clean()
	pile = _elite(&"corpse_pile", _place()) as CorpsePile
	pile.take_damage(DamageInfo.new(99999, Enums.DamageType.PHYSICAL, _commander))
	await _frames(40)
	for piece in pile._pieces.duplicate():
		piece.take_damage(DamageInfo.new(99999, Enums.DamageType.PHYSICAL, _commander))
	await _frames(3)
	assert_true(died[0] == 2 and (not is_instance_valid(pile) or pile.is_dead), "with every piece killed it dies")
	await _clean()
	var plain := _spawn(&"corpse_pile", _place())
	plain.take_damage(DamageInfo.new(99999, Enums.DamageType.PHYSICAL, _commander))
	assert_true(plain.is_dead, "one that is no elite just dies")
	EventBus.enemy_died.disconnect(on_died)
	await _clean()


func test_furnace() -> void:
	print("\n[7] Living Furnace: its core on the ground")
	await _put_commander(_place())
	var furnace := _elite(&"living_furnace", _place() + Vector3(-5.0, 0.0, 0.0)) as LivingFurnace
	assert_true(await _begun(furnace), "it begins")
	var move := furnace.elite_move()
	await _until(func() -> bool: return move.call(&"is_out"), 3.0)
	var core: FurnaceCore = move.get(&"core")
	var ring := furnace.get_node(^"AuraRing") as Node3D
	assert_true(core != null and not ring.visible and is_equal_approx((core.get_node(^"AuraRing") as Node3D).global_basis.x.length(), furnace.demon().aura_radius * 2.5 * 2.0),
			"the ring goes from the furnace to the core, two and a half times as wide")
	await _put_commander(core.global_position + Vector3(5.5, 0.0, 0.0))
	furnace.set_physics_process(false)
	var hp: int = _commander.health.hp
	await _until(func() -> bool: return _commander.status.has(StatusComponent.ATTACK_SLOW), 1.0)
	assert_true(_commander.status.has(StatusComponent.ATTACK_SLOW), "its breath slows from there")
	await _until(func() -> bool: return _commander.health.hp < hp, 6.0)
	assert_true(_commander.health.hp < hp, "a wave hurts whoever is not in its gap")
	assert_true(core.take_damage(DamageInfo.new(50, Enums.DamageType.PHYSICAL)) == 0 and core.is_hidden_from_towers(), "no tower can break it")
	for i in 3:
		core.take_damage(_sword_hit(5))
	furnace.set_physics_process(true)
	assert_true(core.is_dead and furnace.current_state == Enums.EnemyState.STAGGER and furnace.stagger_timer > 2.5 and ring.visible, "three cuts break it and the furnace lies stunned")
	furnace.health.shell = 0
	var before := furnace.health.hp
	furnace.take_damage(DamageInfo.new(10, Enums.DamageType.PHYSICAL))
	assert_true(before - furnace.health.hp == 20, "hurt twice as much (%d)" % (before - furnace.health.hp))
	await _clean()
	await _put_commander(_place())
	furnace = _elite(&"living_furnace", _place() + Vector3(-5.0, 0.0, 0.0)) as LivingFurnace
	await _begun(furnace)
	move = furnace.elite_move()
	await _until(func() -> bool: return move.call(&"is_out"), 3.0)
	core = move.get(&"core")
	await _put_commander(_at(12.0, -56.0))
	await _until(func() -> bool: return not move.call(&"is_out"), 9.0)
	assert_true((furnace.get_node(^"AuraRing") as Node3D).visible and furnace.current_state != Enums.EnemyState.STAGGER, "left alone, the core goes back")
	await _clean()
	var wave := EliteWave.new()
	_level.add_child(wave)
	wave.send(Vector3.ZERO, 6.0, 1.0, 0.0, DemonStrike.new(_spawn(&"living_furnace", _place()), 5), load("res://art/vfx/demon/looks/bile.tres"))
	assert_true(wave.is_open_way(Vector3.BACK) and not wave.is_open_way(Vector3.RIGHT) and not wave.is_open_way(Vector3.FORWARD), "the gap is where it is drawn")
	wave.queue_free()
	await _clean()


func test_stalker() -> void:
	print("\n[8] Pillar Stalker: the long shot")
	await _put_commander(_at(31.0, -60.0))
	var tower := ARROW.instantiate() as Tower
	tower.position = _at(31.0, -49.0)
	_level.add_child(tower)
	tower.add_to_group(&"tower_wall")
	tower.set_physics_process(false)
	Enemy.invalidate_node_cache()
	var stalker := _elite(&"pillar_stalker", _at(42.0, -88.0)) as PillarStalker
	stalker.elite_move().rest_left = 99.0
	assert_true(await _until(func() -> bool: return stalker.perch_state == PillarStalker.Perch.UP, 40.0), "it is up")
	var top := stalker._top_of(stalker._pillar)
	var spot := Vector3.INF
	for i in 40:
		var point := Vector3(top.x, 0.0, top.z) + Vector3.BACK.rotated(Vector3.UP, TAU * i / 40.0) * 9.0
		if stalker._sees(top, point) and NavigationServer3D.map_get_closest_point(_level.get_world_3d().navigation_map, point).distance_to(point) < 0.6:
			spot = point
			break
	await _put_commander(spot)
	stalker.elite_move().rest_left = 0.0
	var hp: int = _commander.health.hp
	var tower_hp := tower.health.hp
	assert_true(await _begun(stalker), "it draws a bead on the commander")
	await _until(func() -> bool: return not stalker.is_in_elite_move(), 4.0)
	assert_true(hp - _commander.health.hp >= stalker.hit_damage() * 2 and tower.health.hp == tower_hp, "who stands still is hit hard (%d), and no tower is" % (hp - _commander.health.hp))
	await _put_commander(spot)
	stalker.elite_move().rest_left = 0.0
	stalker._shot_clock = 0.0
	await _begun(stalker)
	var move := stalker.elite_move()
	await _until(func() -> bool: return move.get(&"_lane") != null, 4.0)
	var lane: DemonArea = move.get(&"_lane")
	hp = _commander.health.hp
	_commander.global_position += lane.way.cross(Vector3.UP) * 3.0
	await _until(func() -> bool: return not stalker.is_in_elite_move(), 2.0)
	assert_true(_commander.health.hp == hp, "a step aside once its aim is still is enough")
	stalker.elite_move().rest_left = 0.0
	stalker._shot_clock = 0.0
	await _begun(stalker)
	stalker.take_damage(_sword_hit(5))
	assert_true(not stalker.is_in_elite_move() and not stalker.is_perched(), "cut down, it does not shoot")
	await _clean()


func test_ward() -> void:
	print("\n[9] Ward Bearer: the red crest")
	await _put_commander(_place())
	var bearer := _elite(&"ward_bearer", _place() + Vector3(-5.0, 0.0, 0.0)) as WardBearer
	var friend := _spawn(&"blade_breaker", _place() + Vector3(-7.0, 0.0, 3.0))
	friend.set_physics_process(false)
	var calm := friend.hit_damage()
	assert_true(await _begun(bearer), "it begins as it meets the commander")
	var move := bearer.elite_move()
	await _until(func() -> bool: return move.call(&"is_planted"), 3.0)
	await _frames(20)
	var totem: WardTotem = move.get(&"totem")
	assert_true(totem != null and not (bearer.get_node(^"AuraRing") as Node3D).visible, "the crest stands and the ward is the crest's")
	assert_true(friend.is_effect_warded() and friend.hit_damage() == roundi(calm * 1.3), "whoever is in it is warded and hits harder (%d to %d)" % [calm, friend.hit_damage()])
	bearer.set_physics_process(false)
	for i in 4:
		totem.take_damage(_sword_hit(5))
	friend.set_physics_process(true)
	assert_true(totem.is_dead and friend.current_state == Enums.EnemyState.STAGGER and (bearer.get_node(^"AuraRing") as Node3D).visible, "four cuts break it and stun them")
	await _until(func() -> bool: return not friend.is_furious(), 2.0)
	assert_true(friend.hit_damage() == calm, "and they hit as before")
	await _clean()
	assert_true(_left("WardTotem") == 0, "nothing of it stays")


func test_warden() -> void:
	print("\n[10] Portal Warden: the wide gate")
	var lane := _lane(4)
	var long := lane.curve.get_baked_length()
	var at := lane.to_global(lane.curve.sample_baked(long * 0.3))
	var ahead := lane.to_global(lane.curve.sample_baked(long * 0.3 + 6.0))
	await _put_commander(ahead)
	var warden := _elite(&"portal_warden", at, 4) as PortalWarden
	warden._done = true
	assert_true(await _begun(warden), "it begins")
	await _until(func() -> bool: return not warden.is_in_elite_move(), 5.0)
	var gates := get_tree().get_nodes_in_group(DemonGate.GROUP)
	assert_true(gates.size() == 2, "two gates")
	if gates.size() != 2:
		await _clean()
		return
	warden.set_physics_process(false)
	var near := gates[0] as DemonGate
	var far := gates[1] as DemonGate
	var fortress := get_tree().get_first_node_in_group(&"fortress") as Node3D
	assert_true(near.leads_to == far and _flat(far.global_position, fortress.global_position) < _flat(near.global_position, fortress.global_position) - 5.0
			and _flat(far.global_position, fortress.global_position) >= Enemy._ring_radius(fortress) + 9.0, "the second nearer to the barrier, not at it")
	assert_true(near.global_basis.z.dot(lane.to_global(lane.curve.sample_baked(long * 0.3 + 4.0)) - at) > 0.0, "facing the way to it")
	var walker := _spawn(&"blade_breaker", near.global_position, 4)
	await _frames(3)
	assert_true(_flat(walker.global_position, far.global_position) < 3.0, "a demon that walks in comes out there")
	walker.cull(&"TEST")
	_commander.global_position = near.to_global(Vector3(0.5, 0.0, -0.3))
	await _frames(3)
	assert_true(_flat(_commander.global_position, far.global_position) < 3.0, "so does the commander")
	await _until(func() -> bool: return false, 1.2)
	_commander.global_position = far.to_global(Vector3(0.0, 0.0, 0.3))
	await _frames(3)
	assert_true(_flat(_commander.global_position, near.global_position) < 3.0, "and back again")
	await _until(func() -> bool: return get_tree().get_nodes_in_group(DemonGate.GROUP).is_empty(), 12.0)
	assert_true(get_tree().get_nodes_in_group(DemonGate.GROUP).is_empty(), "they close by themselves")
	await _clean()
	await _put_commander(ahead)
	warden = _elite(&"portal_warden", at, 4) as PortalWarden
	warden._done = true
	await _begun(warden)
	await _frames(20)
	warden.cull(&"TEST")
	assert_true(get_tree().get_nodes_in_group(DemonGate.GROUP).is_empty(), "killed while it tears them, there are none")
	await _clean()


func _rock() -> ReturnRock:
	for node in _level.get_children():
		if node is ReturnRock and not node.is_queued_for_deletion() and not (node as ReturnRock).is_dead:
			return node
	return null


func test_caller() -> void:
	print("\n[11] Meteor Caller: the rock that comes back")
	await _put_commander(_place())
	var caller := _elite(&"meteor_caller", _place() + Vector3(-9.0, 0.0, 0.0))
	var hp: int = _commander.health.hp
	assert_true(await _begun(caller) and _rock() != null, "it pulls a rock down")
	await _until(func() -> bool: return not caller.is_in_elite_move(), 3.0)
	caller.set_physics_process(false)
	var rock := _rock()
	var from := rock.global_position
	await _until(func() -> bool: return false, 0.5)
	assert_true(absf(_flat(rock.global_position, from) - 2.5) < 0.8 and _commander.health.hp == hp, "slow: %.1f m in half a second" % _flat(rock.global_position, from))
	rock.take_damage(DamageInfo.new(50, Enums.DamageType.PHYSICAL))
	assert_true(not rock.is_going_back() and rock.is_hidden_from_towers(), "a tower does not turn it")
	await _until(func() -> bool: return _rock() == null, 4.0)
	assert_true(_commander.health.hp < hp, "who stands there is hit, and it breaks")
	await _clean()
	await _put_commander(_place())
	caller = _elite(&"meteor_caller", _place() + Vector3(-9.0, 0.0, 0.0))
	await _begun(caller)
	await _until(func() -> bool: return not caller.is_in_elite_move(), 3.0)
	var between := _spawn(&"blade_breaker", _place() + Vector3(-6.0, 0.0, 0.3))
	# Its shell comes a frame after it.
	await _frames(2)
	for unit: DemonEnemy in [caller, between]:
		unit.health.set_max_hp(5000)
		unit.health.hp = 5000
		unit.health.shell = 0
	between.set_physics_process(false)
	rock = _rock()
	await _until(func() -> bool: return _flat(rock.global_position, _commander.global_position) < 3.8, 3.0)
	hp = _commander.health.hp
	_commander.aim_dir = ((rock.global_position - _commander.global_position) * Vector3(1.0, 0.0, 1.0)).normalized()
	_commander._start_attack(1)
	for i in 40:
		await get_tree().physics_frame
		if not is_instance_valid(rock) or rock.is_going_back():
			break
	assert_true(is_instance_valid(rock) and rock.is_going_back() and _commander.health.hp == hp, "a real swing of the sword turns it round")
	await _until(func() -> bool: return _rock() == null, 3.0)
	assert_true(5000 - between.health.hp == caller.hit_damage() * 3, "it takes the demon on its way along (%d)" % (5000 - between.health.hp))
	assert_true(5000 - caller.health.hp == caller.hit_damage() * 3 and caller.current_state == Enums.EnemyState.STAGGER and caller.stagger_timer > 2.0, "and lays the one who threw it out")
	await _clean()
	await _put_commander(_place())
	caller = _elite(&"meteor_caller", _place() + Vector3(-9.0, 0.0, 0.0))
	await _begun(caller)
	await _until(func() -> bool: return not caller.is_in_elite_move(), 3.0)
	caller.set_physics_process(false)
	rock = _rock()
	for i in 200:
		await get_tree().physics_frame
		if _flat(rock.global_position, _commander.global_position) < 1.6:
			break
	hp = _commander.health.hp
	_commander.aim_dir = ((rock.global_position - _commander.global_position) * Vector3(1.0, 0.0, 1.0)).normalized()
	_commander._start_attack(1)
	await _frames(12)
	assert_true(is_instance_valid(rock) and rock.is_going_back() and _commander.health.hp == hp, "so does one begun at the last moment")
	await _until(func() -> bool: return _rock() == null, 3.0)
	await _clean()
	await _put_commander(_place())
	caller = _elite(&"meteor_caller", _place() + Vector3(-9.0, 0.0, 0.0))
	await _begun(caller)
	await _frames(10)
	caller.stun_for(1.0)
	await _frames(2)
	assert_true(_rock() == null, "stunned while it pulls, it lets the rock fall")
	await _clean()
	await _put_commander(_place())
	caller = _elite(&"meteor_caller", _place() + Vector3(-9.0, 0.0, 0.0))
	await _begun(caller)
	await _until(func() -> bool: return not caller.is_in_elite_move(), 3.0)
	caller.set_physics_process(false)
	hp = _commander.health.hp
	await _put_commander(_place() + Vector3(0.0, 0.0, -4.0))
	await _until(func() -> bool: return _rock() == null, 6.0)
	assert_true(_rock() == null and _commander.health.hp == hp, "a step aside and it goes by, to break at the end of its way")
	await _clean()
