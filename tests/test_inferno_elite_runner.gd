extends Node
## Runner for the elites in the Inferno's own run: the spawner picks them from its waves as on every
## map, each kind comes out with its elite skill, and what an elite calls up counts for the wave.
## Runs on physics ticks; add --fixed-fps 60 to run it faster than real time.

const RUN := preload("res://levels/inferno/inferno_run.tscn")
const InfernoGame := preload("res://levels/inferno/inferno_game.gd")
const WAVE := 5

var passes := 0
var fails := 0
var waves: WaveManager
var came: Array[Array] = []


func _ready() -> void:
	var run := RUN.instantiate()
	add_child(run)
	await _frames(20)
	waves = get_tree().get_first_node_in_group(&"wave_manager") as WaveManager
	waves.fixed_bosses = {6: &"vac_lua", GameConfig.victory_wave: &"viem_long"}
	test_slots()
	await test_wave()
	await test_kinds()
	await test_called()
	print("TEST SUMMARY: %d PASSED, %d FAILED" % [passes, fails])
	get_tree().quit(0 if fails == 0 else 1)


func check(cond: bool, what: String) -> void:
	if cond:
		passes += 1
		print("  [PASS] %s" % what)
	else:
		fails += 1
		print("  [FAIL] %s" % what)


func _frames(count: int) -> void:
	for i in count:
		get_tree().paused = false
		await get_tree().physics_frame


func test_slots() -> void:
	var good := true
	for wave in range(1, GameConfig.victory_wave + 1):
		var units: int = waves.generate_wave_composition(wave, waves.run_seed).size()
		var picked := waves.get_elite_slots(wave, units).size()
		good = good and (picked == 0 if waves.is_boss_wave(wave) else picked >= 1 and picked <= 2)
	check(good, "Every wave of the Inferno without a boss picks one or two elites, a boss wave none")


## A wave sent the way the run sends it, its waits cut short.
func test_wave() -> void:
	var state := get_tree().get_first_node_in_group(&"run_state") as RunState
	EventBus.enemy_spawned.connect(func(unit: Node) -> void:
		if unit is SkillEnemy and unit.spawn_wave == WAVE:
			came.append([unit.data.id, unit.is_elite, unit.has_elite_skill()]))
	waves._latest_started_wave = WAVE - 1
	waves.current_wave = WAVE
	state.waves_cleared = WAVE - 1
	waves.start_guided_wave()
	await _frames(2)
	var due: int = waves._elite_slots[WAVE].size()
	print("  riding or sent ahead: %d" % get_tree().get_nodes_in_group(&"siege_wagon").size())
	for i in 60 * 60:
		if not waves.has_queued_units(WAVE):
			break
		waves._spawn_delays.fill(0.05)
		await _frames(1)
	await _frames(5)
	var elites := came.filter(func(one: Array) -> bool: return one[1])
	check(not waves.has_queued_units(WAVE) and due >= 1 and elites.size() == due,
			"Wave %d sends out the elites it picked (%d of %d units)" % [WAVE, elites.size(), came.size()])
	check(elites.all(func(one: Array) -> bool: return one[2] and InfernoGame.UNITS.has(one[0])),
			"They are the Inferno's own monsters with their elite skills %s" % [elites])
	get_tree().call_group(&"enemy", &"queue_free")
	await _frames(5)


func _place(id: StringName) -> Enemy:
	var unit := InfernoGame.UNITS[id].instantiate() as Enemy
	waves._place_spawned_unit(unit, Vector3(10, 0, 0), WAVE, true)
	unit.spawn_grace = false
	unit.is_in_spawn_zone = false
	unit.change_state(Enums.EnemyState.ADVANCE)
	return unit


func test_kinds() -> void:
	var odd: Array[StringName] = []
	for id: StringName in InfernoGame.UNITS:
		var unit := _place(id)
		var plain: int = unit.data.get_scaled_hp(waves.get_wave_mults(WAVE).x * waves._mode().enemy_hp_mult)
		if not unit.is_elite or not unit.has_elite_skill() or unit.health.max_hp < plain * 2:
			odd.append(id)
		await _frames(2)
		unit.queue_free()
		await _frames(1)
	check(odd.is_empty(), "All %d kinds come out elite from the spawner %s" % [InfernoGame.UNITS.size(), odd])


func test_called() -> void:
	waves._prune_wave_units()
	var slime := _place(&"fire_slime")
	var plain: int = slime.data.get_scaled_hp(waves.get_wave_mults(WAVE).x * waves._mode().enemy_hp_mult)
	var others := waves._alive_of_wave(WAVE) - 1
	slime.take_damage(DamageInfo.true_damage(9999999, get_tree().get_first_node_in_group(&"commander")))
	check(waves._alive_of_wave(WAVE) == others + 2, "A split slime's two count for the wave at once")
	await _frames(3)
	var small := get_tree().get_nodes_in_group(&"enemy").filter(func(one: Node) -> bool: return one.data.id == &"fire_slime")
	check(small.size() == 2 and small.all(func(one: Enemy) -> bool:
		return not one.is_elite and one.spawn_wave == WAVE and one.health.max_hp == plain),
			"They are ordinary ones of that wave")
	for one: Enemy in small:
		one.take_damage(DamageInfo.true_damage(9999999, null))
	await _frames(3)
	check(waves._alive_of_wave(WAVE) == others, "And the count goes back down as they die")
	var wolf := _place(&"ash_wolf")
	wolf._call_pack(get_tree().get_first_node_in_group(&"commander"))
	check(waves._alive_of_wave(WAVE) == others + 3, "The wolves an elite calls count for the wave too")
