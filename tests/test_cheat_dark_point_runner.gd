extends Node
## Runner for the cheat scene of the dark point map:
## - it starts one run of that mode on its own level and writes nothing to the save
## - the summon list holds the map's demons and bosses and nothing else
## - each of them can be summoned into a wave, and a wave with a boss can be jumped to
## The save runs on an in-memory repository, so the player's save is never touched.

const DarkPointGame := preload("res://levels/dark_point/dark_point_game.gd")

var passes := 0
var fails := 0
var _runs := 0


class MemorySaveRepository extends SaveRepository:
	var stored: Dictionary = {}

	func has_data() -> bool:
		return not stored.is_empty()

	func load_data() -> Dictionary:
		last_error = OK if has_data() else ERR_FILE_NOT_FOUND
		return stored.duplicate(true)

	func save_data(envelope: Dictionary) -> Error:
		stored = envelope.duplicate(true)
		return OK


func _ready() -> void:
	var real_repo := SaveManager.repository
	var memory := MemorySaveRepository.new()
	SaveManager.set_repository(memory)
	SaveManager.load_save()
	SaveManager.mark_tutorial_done()
	EventBus.run_started.connect(func() -> void: _runs += 1, CONNECT_REFERENCE_COUNTED)
	var cheat := (load("res://tests/cheat_dark_point.tscn") as PackedScene).instantiate()
	get_tree().root.add_child.call_deferred(cheat)
	await get_tree().process_frame
	get_tree().current_scene = cheat
	await _frames(10)
	var panel := cheat.get_node(^"CheatPanel")
	var waves := get_tree().get_first_node_in_group(&"wave_manager") as WaveManager
	var run_state := get_tree().get_first_node_in_group(&"run_state") as RunState

	assert_true(_runs == 1 and run_state.mode.id == GameModeData.DARK_POINT and waves.wave_state == Enums.WaveState.PREP, "one run of the dark point mode starts")
	var levels := cheat.get_node(^"LevelHolder").get_children().filter(func(child: Node) -> bool: return child is Node3D)
	assert_true(DemonRules.find(get_tree()) != null and levels.size() == 1, "on its own level")
	var written: bool = memory.stored.get("data", {}).get("run_flag", {}).get("run_in_progress", false)
	assert_true(not SaveManager.can_write and not written, "nothing is written to the save")
	var scenes: Array[PackedScene] = panel.get_summon_scenes()
	assert_true(scenes.size() == DarkPointGame.DEMONS.size() + DarkPointGame.BOSSES.size(), "the list holds its demons and bosses alone (%d)" % scenes.size())

	assert_true(cheat.find_children("*", "EnemyRoute", true, false).is_empty(), "no line on the ground shows the way of a wave")
	panel.set_invincible(true)
	assert_true(panel.fight_wave(2), "a wave can be jumped to and fought")
	await _frames(3)
	for scene in scenes:
		var unit := panel.summon(scene, 0.0) as Enemy
		await _frames(3)
		assert_true(is_instance_valid(unit) and unit.is_inside_tree(), "%s can be summoned" % scene.resource_path.get_file())
		if is_instance_valid(unit):
			unit.queue_free()
		await _frames(1)

	print("TEST SUMMARY: %d PASSED, %d FAILED" % [passes, fails])
	get_tree().current_scene = self
	cheat.queue_free()
	await _frames(3)
	SaveManager.set_repository(real_repo)
	get_tree().quit(0 if fails == 0 else 1)


func assert_true(condition: bool, label: String) -> void:
	passes += int(condition)
	fails += int(not condition)
	print("[%s] %s" % ["PASS" if condition else "FAIL", label])


func _frames(count: int) -> void:
	for i in count:
		await get_tree().physics_frame
