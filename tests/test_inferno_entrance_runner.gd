extends Node
## The Inferno bosses' entrances in a run on their map: each comes by the scene it brings with it, on clips it
## has and sounds that are there, and gives everything back; the dragon's fight takes it on from the air:
##   godot --headless --fixed-fps 60 --path . res://tests/test_inferno_entrance_runner.tscn

const InfernoGame := preload("res://levels/inferno/inferno_game.gd")
const Entrance := preload("res://entities/enemy/cutscene/boss_entrance.gd")
const Scene := preload("res://levels/inferno/bosses/entrances/inferno_entrance.gd")
const DragonMind := preload("res://levels/inferno/bosses/dragon_fight_moves.gd")
const DragonScene := preload("res://levels/inferno/bosses/entrances/viem_long.gd")
const SkillSfx := preload("res://audio/skill_sfx.gd")
const SFX := preload("res://audio/sfx_library.tres")
const FOLDER := "res://levels/inferno/bosses/entrances/%s.gd"
const WORDS := ["from", "to", "drift", "pitch", "shown", "focus", "kicks", "again", "clear", "shade"]
## The last picture before the view goes back.
const LATE := 1.9

var passes := 0
var fails := 0
var _stage: Entrance
var _waves: WaveManager


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	print("\n=== INFERNO ENTRANCES ===")
	await EventBus.run_started
	await get_tree().process_frame
	_stage = get_tree().get_first_node_in_group(&"boss_entrance_stage") as Entrance
	_waves = get_tree().get_first_node_in_group(&"wave_manager") as WaveManager
	_check(is_equal_approx(Scene.LAND, Entrance.LAND) and is_equal_approx(Scene.TOTAL, Entrance.TOTAL), "the scenes keep the stage's time")
	_check(is_equal_approx(DragonScene.ALOFT, DragonMind.HOVER), "the dragon is filmed as high as its fight has it")
	for id: StringName in InfernoGame.BOSSES:
		_test_written(id)
		await _test_staged(id)
	await _test_stopped()
	await _test_phone()
	print("\nSUMMARY: %d PASSED / %d FAILED" % [passes, fails])
	get_tree().quit(1 if fails > 0 else 0)


func _check(cond: bool, text: String) -> void:
	passes += int(cond)
	fails += int(not cond)
	print("  [%s] %s" % ["PASS" if cond else "FAIL", text])


## Every sound a scene names is there: a name that is not makes no noise and no error.
func _test_written(id: StringName) -> void:
	var script := load(FOLDER % id) as GDScript
	_check((script.SHOT as Dictionary).has_all(WORDS) and ResourceLoader.exists(script.TITLE), "%s: has its shot and its name" % id)
	var ends := (script.ACTS as Array).map(func(part: Array) -> float: return part[0])
	var sorted := ends.duplicate()
	sorted.sort()
	_check(ends == sorted and is_equal_approx(ends[-1], Entrance.TOTAL), "%s: its acts follow each other to the end" % id)
	var known: Array = SFX.entries.map(func(entry: SfxEntry) -> StringName: return entry.id)
	var named := RegEx.create_from_string("&\"(inf_\\w+)\"").search_all(script.source_code)
	_check(not named.is_empty() and named.all(func(found: RegExMatch) -> bool: return StringName(found.get_string(1)) in known)
			and SkillSfx.BREAK_CUES.has(StringName("break_%s" % script.STYLE)), "%s: its sounds are there" % id)


## Starts the intro the way WaveManager does, and puts the boss on the map in the same frame.
func _bring(id: StringName) -> BossEnemy:
	var boss := InfernoGame.BOSSES[id].instantiate() as BossEnemy
	var spot := get_tree().get_first_node_in_group(&"boss_spawn_point") as Node3D
	boss.position = spot.global_position
	_waves.apply_wave_scale_to(boss, 9, 1.0, 1.0)
	TimeManager.begin_boss_intro()
	EventBus.state_changed.emit(&"BOSS_INTRO", &"COMBAT")
	EventBus.boss_intro_started.emit(id, 9)
	_waves.enemy_container.add_child(boss)
	EventBus.enemy_spawned.emit(boss)
	return boss


func _until(moment: float) -> void:
	while _stage.playing and _stage._time < moment:
		await get_tree().process_frame


func _finish(boss: Node) -> void:
	for i in 600:
		if not TimeManager.has_pause_reason(TimeManager.REASON_BOSS_INTRO) and not _stage.playing:
			break
		await get_tree().process_frame
	EventBus.state_changed.emit(&"PREP", &"BOSS_INTRO")
	if is_instance_valid(boss):
		boss.queue_free()
		await get_tree().process_frame


func _test_staged(id: StringName) -> void:
	var camera := get_viewport().get_camera_3d()
	var boss := _bring(id)
	var model := boss.get_node(^"Model") as Node3D
	var stood := boss.global_position
	await get_tree().process_frame
	var fx := _stage._fx
	_check(_stage.playing and get_viewport().get_camera_3d() != camera
			and (fx.get_script() as Script).resource_path == FOLDER % id, "%s: comes by its own scene" % id)
	_check(Scene.Acts.can_act(boss.anim_player, fx.get_script().ACTS), "%s: has every clip of it" % id)
	var rest: Transform3D = _stage._rest
	await _until(LATE)
	_check(_stage._landed and model.visible and _stage._title.visible and model.transform.origin.distance_to(rest.origin) < 0.6,
			"%s: it is there, by its name" % id)
	_check(boss.global_position.is_equal_approx(stood), "%s: only its look was moved" % id)
	await _finish(null)
	_check(not TimeManager.is_paused and get_viewport().get_camera_3d() == camera and model.visible
			and model.transform.is_equal_approx(rest), "%s: the fight and the view come back" % id)
	_check(boss.anim_player.is_playing() and not String(boss.anim_player.current_animation).ends_with("/Break"), "%s: it goes on moving after" % id)
	if id == &"viem_long":
		_check(boss.anim_player.current_animation == &"fly" and absf(boss.global_position.y - DragonMind.HOVER) < 0.5, "the dragon is on the wing")
		for i in 900:
			if boss.can_be_targeted() and boss.global_position.y < 0.1:
				break
			await get_tree().physics_frame
		_check(boss.global_position.distance_to(DragonMind.START) < 6.0 and boss.global_position.y < 0.1, "and flies in and comes down on the field")
	for i in 240:
		if not is_instance_valid(fx):
			break
		await get_tree().physics_frame
	_check(not is_instance_valid(fx), "%s: what it left clears itself" % id)
	await _finish(boss)


## The run is left, or the intro cut short, before it is there.
func _test_stopped() -> void:
	for id: StringName in [&"tan_ky", &"xich_kiem"]:
		var boss := _bring(id)
		await get_tree().process_frame
		_check(not (boss.get_node(^"Model") as Node3D).visible, "%s: not seen at first" % id)
		TimeManager.cancel_boss_intro()
		await get_tree().process_frame
		await get_tree().process_frame
		_check(not _stage.playing and (boss.get_node(^"Model") as Node3D).visible, "%s: cut short, it stands there" % id)
		await _finish(boss)


func _test_phone() -> void:
	var was := PhoneInput.enabled
	PhoneInput.enabled = true
	var boss := _bring(&"hoa_son")
	await get_tree().process_frame
	_check(_stage._fx.get(&"lean") == true and (_stage._fx.get(&"_bombs") as Array).size() < 9, "a phone gets fewer pieces")
	PhoneInput.enabled = was
	await _finish(boss)
