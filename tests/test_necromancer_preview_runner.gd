extends Node

## Automated test runner for tools/necromancer_preview: every button must set its skill off. The
## skills triggered by damage (stage change, last stand, death) are followed until their effects are
## on the field. Headless it runs the checks and quits.

const PREVIEW: PackedScene = preload("res://tools/necromancer_preview/preview.tscn")
## Game seconds a skill is given to put something on the field.
const PATIENCE := 12.0

var passes: int = 0
var fails: int = 0
var _preview: Node3D


func _ready() -> void:
	_preview = PREVIEW.instantiate()
	add_child(_preview)
	while (_preview.get("_buttons") as Array).is_empty() or (_preview.get("_buttons")[0] as Button).disabled:
		await get_tree().process_frame
	Engine.time_scale = 4.0

	var skills: Array = _preview.SKILLS
	for i in skills.size():
		await _test_skill(i, skills[i])

	Engine.time_scale = 1.0
	_preview.queue_free()
	print("=== Necromancer preview: %d PASSED, %d FAILED ===" % [passes, fails])
	if DisplayServer.get_name() == "headless":
		get_tree().quit(1 if fails > 0 else 0)


func _test_skill(index: int, skill: Array) -> void:
	var stage: Node3D = _preview.get("_stage")
	var before := {}
	for node in stage.find_children("*", "Node3D", true, false):
		before[node.get_instance_id()] = true
	_preview.cast(index)
	var boss: Necromancer = stage.boss
	var shown := false
	var waited := 0.0
	while not shown and waited < PATIENCE:
		await get_tree().physics_frame
		waited += get_physics_process_delta_time()
		match skill[2]:
			&"stage_change":
				shown = is_instance_valid(boss) and boss.columns_started() > 0
			&"last_stand":
				shown = is_instance_valid(boss) and boss.waves_left > 0
			&"death":
				shown = not is_instance_valid(boss) or boss.is_dead
			_:
				shown = _new_effect(stage, boss, before)
	_check(shown, "%s shows within %d s (took %.1f)" % [skill[2], PATIENCE, waited])


## Something drawn that was not on the field before the cast and is not part of the boss itself.
func _new_effect(stage: Node, boss: Node, before: Dictionary) -> bool:
	for node: Node3D in stage.find_children("*", "Node3D", true, false):
		if node != boss and not boss.is_ancestor_of(node) and not before.has(node.get_instance_id()) \
				and node is VisualInstance3D and node.is_visible_in_tree():
			return true
	return false


func _check(condition: bool, test_name: String) -> void:
	if condition:
		passes += 1
		print("  [PASS] %s" % test_name)
	else:
		fails += 1
		printerr("  [FAIL] %s" % test_name)
