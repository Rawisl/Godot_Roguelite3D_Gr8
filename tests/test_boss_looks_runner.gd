extends Node
## Runner of the campaign bosses' looks (BossLooks): which one each wave brings, their names and
## files, and what the centipedes and the Necromancer put on and change.

const CENTIPEDE := preload("res://entities/enemy/skeletal_centipede.tscn")
const NECROMANCER := preload("res://entities/enemy/necromancer/necromancer.tscn")
const WAVES := {5: &"gatebreaker", 10: &"white_bone", 15: &"iron_wall", 20: &"stinger", 25: &"butcher", 30: &"night_blade"}

var passes := 0
var fails := 0


func _ready() -> void:
	test_waves_and_names()
	test_files()
	test_centipedes()
	test_necromancer()
	test_bones_at_no_size()
	await test_wave_card_and_bar()
	print("TEST SUMMARY: %d PASSED, %d FAILED" % [passes, fails])
	get_tree().quit(0 if fails == 0 else 1)


func assert_true(cond: bool, test_name: String) -> void:
	if cond:
		passes += 1
		print("  [PASS] %s" % test_name)
	else:
		fails += 1
		push_error("  [FAIL] %s" % test_name)


## Counts the errors of the engine while it listens.
class ErrorCounter extends Logger:
	var count := 0

	func _log_error(_function: String, _file: String, _line: int, _code: String, _rationale: String, _editor_notify: bool,
			error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
		if error_type != ERROR_TYPE_WARNING:
			count += 1


## The clip a boss comes out of the ground with starts with every bone at no size. What hangs from them waits, and is
## back at its size once they have grown.
func test_bones_at_no_size() -> void:
	var boss := NECROMANCER.instantiate() as Node3D
	add_child(boss)
	boss.process_mode = Node.PROCESS_MODE_DISABLED
	var skeleton := boss.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	boss.get(&"_look").wear(&"underlord")
	var parts: Array[Node] = []
	for node in boss.find_children("*", "Node3D", true, false):
		if node is SoulFire or node.get_script() in [NecromancerLook.Staff, BossLooks.Cloth]:
			parts.append(node)
	assert_true(parts.size() > 3, "The Underlord has a staff, a robe and fire (%d parts)" % parts.size())
	var tick := func() -> void:
		skeleton.force_update_all_bone_transforms()
		for hold in skeleton.find_children("*", "BoneAttachment3D", false, false):
			(hold as BoneAttachment3D).on_skeleton_update()
		for part in parts:
			part._process(0.016)
	tick.call()
	var sizes := parts.map(func(part: Node3D) -> float: return part.global_basis.get_scale().x)
	var root := skeleton.find_bone("root")
	var errors := ErrorCounter.new()
	OS.add_logger(errors)
	skeleton.set_bone_pose_scale(root, Vector3.ZERO)
	for i in 3:
		tick.call()
	OS.remove_logger(errors)
	assert_true(errors.count == 0, "Bones at no size: no errors (%d)" % errors.count)
	skeleton.set_bone_pose_scale(root, Vector3.ONE)
	for i in 2:
		tick.call()
	var same := true
	for i in parts.size():
		same = same and is_equal_approx((parts[i] as Node3D).global_basis.get_scale().x, sizes[i])
	assert_true(same and sizes.min() > 0.1, "They have their size back once the bones have grown")
	boss.free()


func _all() -> Array[StringName]:
	return BossLooks.BULWARKS + BossLooks.CENTIPEDES + BossLooks.NECROMANCERS


func test_waves_and_names() -> void:
	var script := load(BossEnemy.WAVE_SCRIPT_PATH) as WaveScript
	for wave: int in WAVES:
		var id: StringName = script.get_wave(wave).filter(func(entry: Variant) -> bool:
			return entry.enemy_type in [&"bulwark", &"skeletal_centipede"] and not entry.is_escort)[0].enemy_type
		assert_true(BossLooks.of(id, wave) == WAVES[wave], "Wave %d brings %s" % [wave, WAVES[wave]])
	assert_true(BossLooks.of(&"bulwark", 45, 7) == BossLooks.of(&"bulwark", 45, 7), "An endless wave keeps its boss for a seed")
	assert_true(BossLooks.of(&"cave_shield", 15) == &"", "A cave boss has none of these looks")
	var names := {}
	for look in _all():
		var key := BossLooks.look_name_key(look)
		assert_true(tr(key) != key, "%s has a name" % look)
		names[tr(key)] = true
	assert_true(names.size() == 8, "Eight bosses, eight names")


func test_files() -> void:
	var presets := ConfigFile.new()
	presets.load("res://export_presets.cfg")
	for look in _all():
		var needs: Array[String] = ["res://entities/enemy/looks/%s.png" % look]
		if look != &"underlord":
			needs.append("res://art/cards/portraits/%s.png" % look)
		if look not in BossLooks.NECROMANCERS:
			needs.append("res://ui/screens/bulwark_intro/looks/%s.png" % look)
		var held_back := false
		for section in presets.get_sections():
			for pattern in String(presets.get_value(section, "exclude_filter", "")).split(",", false):
				for path in needs:
					held_back = held_back or path.trim_prefix("res://").match(pattern.strip_edges())
		assert_true(needs.all(func(path: String) -> bool: return ResourceLoader.exists(path)) and not held_back,
				"%s has its pictures and exports them" % look)


func _boss(scene: PackedScene, wave: int) -> BossEnemy:
	var boss := scene.instantiate() as BossEnemy
	boss.spawn_wave = wave
	add_child(boss)
	boss.set_physics_process(false)
	boss.set_process(false)
	return boss


func test_centipedes() -> void:
	for wave: int in [10, 20, 30]:
		var boss := _boss(CENTIPEDE, wave) as SkeletalCentipede
		var body := boss._body_mesh
		var cut := wave == 20
		assert_true(boss.get_name_key() == BossLooks.look_name_key(WAVES[wave]), "Wave %d is called %s" % [wave, WAVES[wave]])
		assert_true(boss.flair._worn.is_empty() == (wave == 10), "Wave %d and its decorations" % wave)
		assert_true((boss.flair._tail != null) == cut and (body.mesh != boss.flair._whole) == cut, "Wave %d and the sting" % wave)
		assert_true(body.get_blend_shape_count() == 1, "Wave %d can still draw in its ribs" % wave)
		assert_true(boss._skeleton.find_bone("Body_01") >= 0 and boss.find_child("Skeleton3D", true, false) == boss._skeleton,
				"Wave %d is still moved by its own skeleton" % wave)
		var worn := boss.flair._worn.size()
		boss._wear_variant()
		assert_true(boss.flair._worn.size() == worn, "Wave %d dressed twice is dressed once" % wave)
		boss.free()


func test_necromancer() -> void:
	var boss := _boss(NECROMANCER, 31) as Necromancer
	assert_true(boss.get_name_key() == "boss.look.soul_caller", "He comes as the Soul Caller")
	assert_true(_fires(boss) == 0, "with no fire and no souls")
	var stands := boss._clip(Necromancer.CLIP_IDLE)
	boss._play(Necromancer.CLIP_IDLE)
	assert_true(stands != Necromancer.CLIP_IDLE and boss.anim_player.current_animation == stands, "He stoops in a stance of his own")
	boss.stage = 2
	boss._look.wear(BossLooks.NECROMANCERS[1])
	assert_true(boss.get_name_key() == "boss.look.underlord", "He rises as the Underlord")
	var walks := boss._clip(Necromancer.CLIP_WALK)
	var rises := boss._clip(Necromancer.CLIP_IDLE)
	assert_true(rises != stands and rises != Necromancer.CLIP_IDLE, "and stands another way")
	assert_true(boss.anim_player.get_animation(walks).length > boss.anim_player.get_animation(Necromancer.CLIP_WALK).length * 1.3,
			"with a slower step")
	assert_true(boss._clip(Necromancer.CLIP_COLLAPSE) == Necromancer.CLIP_COLLAPSE, "Falling is left as it was")
	assert_true(_fires(boss) == 4, "with his staff alight and three souls round him")
	boss.free()


func _fires(boss: Node) -> int:
	return boss.find_children("*", "Node3D", true, false).filter(func(node: Node) -> bool:
		return node is SoulFire and (node as SoulFire).is_visible_in_tree()).size()


func test_wave_card_and_bar() -> void:
	var bar := (load("res://ui/hud/parts/boss_bar.tscn") as PackedScene).instantiate()
	add_child(bar)
	await get_tree().process_frame
	EventBus.boss_intro_started.emit(&"skeletal_centipede", 20)
	assert_true((bar.get_node(^"%BossName") as Label).text == tr("boss.look.stinger"), "The bar names the boss of the wave")
	EventBus.boss_intro_started.emit(&"necromancer", 31)
	EventBus.boss_phase_changed.emit(Necromancer.STAGE_2_PHASE)
	assert_true((bar.get_node(^"%BossName") as Label).text == tr("boss.look.underlord"), "and his new name in stage 2")
	bar.queue_free()
	await get_tree().process_frame
