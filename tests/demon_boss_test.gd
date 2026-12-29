class_name DemonBossTest
extends Node
## Base of the dark point boss runners: the real level with its rules, a commander, and the calls every boss test
## makes. A runner extends it, overrides run() and is started by its own scene; the summary and the exit code are here.

const MemorySave := preload("res://tests/memory_save.gd")
const DarkPointGame := preload("res://levels/dark_point/dark_point_game.gd")

var passes := 0
var fails := 0
var level: Node3D
var commander: CharacterBody3D
var barrier: Fortress
var rules: DemonRules
var waves: WaveManager


func _ready() -> void:
	MemorySave.use()
	TimeManager.reset()
	var run_state := RunState.new()
	run_state.mode = GameModeData.load_mode(GameModeData.DARK_POINT)
	add_child(run_state)
	level = (load("res://levels/dark_point/dark_point_level.tscn") as PackedScene).instantiate()
	add_child(level)
	commander = (load("res://entities/commander/commander.tscn") as PackedScene).instantiate()
	commander.position = at(30.0, -94.0)
	add_child(commander)
	waves = WaveManager.new()
	DarkPointGame.dress_waves(waves)
	add_child(waves)
	waves._collect_spawn_zones()
	# It only answers questions: its own wave 1 must not start in the middle of a long test.
	waves.process_mode = Node.PROCESS_MODE_DISABLED
	waves.run_seed = 5
	rules = DemonRules.find(get_tree())
	barrier = get_tree().get_first_node_in_group(&"fortress") as Fortress
	var map := level.get_world_3d().navigation_map
	for i in 120:
		await get_tree().physics_frame
		if i >= 5 and NavigationServer3D.map_get_iteration_id(map) > 0 \
				and not NavigationServer3D.map_get_path(map, at(50.0, -94.0), at(9.0, -94.0), true, 2).is_empty():
			break
	# The barrier only takes damage while a wave is fought.
	EventBus.state_changed.emit(&"BOSS_COMBAT", &"COMBAT")
	await run()
	print("TEST SUMMARY: %d PASSED, %d FAILED" % [passes, fails])
	TimeManager.reset()
	Engine.time_scale = 1.0
	get_tree().quit(0 if fails == 0 else 1)


## The tests of the runner. Override.
func run() -> void:
	pass


func assert_true(condition: bool, label: String) -> void:
	if condition:
		passes += 1
		print("[PASS] %s" % label)
		return
	fails += 1
	printerr("[FAIL] %s" % label)


func frames(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


## Runs at four times the speed until the condition holds or that many game seconds passed.
func until(condition: Callable, seconds: float) -> bool:
	# Through the clock of the game: a hit stop gives back the speed it finds there.
	TimeManager.set_slow(4.0)
	var left := seconds
	while left > 0.0 and not condition.call():
		await get_tree().physics_frame
		# A hit stop sets the plain speed again when it ends.
		if not TimeManager.is_hit_stopped():
			Engine.time_scale = 4.0
		left -= get_physics_process_delta_time()
	TimeManager.set_slow(1.0)
	return condition.call()


## A place on the map: metres from its middle, degrees clockwise from +X. Lane 3 runs out along 79 degrees; the open
## crossway lies 28 to 36 metres out all the way round.
func at(metres: float, degrees: float) -> Vector3:
	return Vector3(cos(deg_to_rad(degrees)), 0.0, sin(deg_to_rad(degrees))) * metres


func flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func put_commander(point: Vector3) -> void:
	commander.global_position = point + Vector3.UP * 0.05
	commander.velocity = Vector3.ZERO
	commander.health.max_hp = 100000
	commander.health.hp = 100000
	await frames(3)


## The hits the commander takes from now on. Its health cannot tell: a kill can level it up, which works its
## health out again.
func count_hits() -> Array[int]:
	var hits: Array[int] = []
	commander.health.damaged.connect(func(amount: int, _info: DamageInfo) -> void: hits.append(amount))
	return hits


## A boss on the field, done with its entrance, that makes no move of its own until told (idle) or thinks at once.
func spawn_boss(id: StringName, point: Vector3, idle: bool = true, notches: int = 0) -> DemonBoss:
	rules._notches = notches
	var boss := (DarkPointGame.BOSSES[id] as PackedScene).instantiate() as DemonBoss
	boss.position = point
	boss.lane_path = level.get_node(^"LaneCurve3") as Path3D
	boss.set_ai_seed(7)
	level.add_child(boss)
	# The hidden boss comes after the last wave, in its armour; the first boss waves have none.
	boss.apply_wave_scale(1.0, 1.0, 1.0, GameConfig.victory_wave if id == DarkPointGame.HIDDEN_BOSS else 5)
	boss.spawn_grace = false
	boss.is_in_spawn_zone = false
	boss.change_state(Enums.EnemyState.ADVANCE)
	if idle:
		boss._rest = 100000.0
	Enemy.invalidate_node_cache()
	return boss


## Sets the boss to a share of its whole HP, past its armour when that is gone by then.
func set_hp_share(boss: DemonBoss, share: float) -> void:
	var left := roundi((boss.max_armor_hp + boss.max_core_hp) * share)
	var core := mini(left, boss.max_core_hp)
	boss.import_hp_state({"armor": left - core, "core": core,
			"phase": Enums.BossPhase.ARMORED if left > core else Enums.BossPhase.EXPOSED})


## Starts a move and waits until it is over. False when the boss has no such move or it never ends.
func play(boss: DemonBoss, id: StringName, target: Node3D = null, seconds: float = 25.0) -> bool:
	if not boss.start_move_id(id, target if target != null else commander):
		return false
	return await until(func() -> bool: return boss.move == null, seconds)


## A plain sword hit of the commander.
func sword_hit(damage: int) -> DamageInfo:
	return DamageInfo.new(damage, Enums.DamageType.PHYSICAL, commander, 0.0, Vector3.FORWARD, true)


## Every node of a class left in the level.
func left(type: String) -> Array[Node]:
	return level.find_children("*", type, true, false).filter(func(node: Node) -> bool: return not node.is_queued_for_deletion())


## Clears the field for the next test.
func clean() -> void:
	for node in get_tree().get_nodes_in_group(&"boss"):
		(node as DemonBoss).stop_attack_sequence()
		node.free()
	for node in get_tree().get_nodes_in_group(&"enemy"):
		(node as Enemy).cull(&"TEST")
	for node in left("DemonPool") + left("DemonMeteor") + left("DemonWave") + get_tree().get_nodes_in_group(&"tower"):
		node.queue_free()
	rules._reset()
	commander.is_dodging = false
	await frames(4)
	Enemy.invalidate_node_cache()
