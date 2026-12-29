extends Node3D
## The Inferno walking bosses' armour breaks: each one's clip, effect and sounds, the burst, and the
## stage that films them from one of the boss's own angles:
##   godot --headless --fixed-fps 60 --path . res://tests/test_inferno_break_runner.tscn

const COMMANDER := preload("res://entities/commander/commander.tscn")
const InfernoGame := preload("res://levels/inferno/inferno_game.gd")
const Cutscene := preload("res://levels/cave/enemies/boss_break_cutscene.gd")
const ShotAngles := preload("res://entities/enemy/cutscene/shot_angles.gd")
const SkillSfx := preload("res://audio/skill_sfx.gd")
const IDS: Array[StringName] = [&"vac_lua", &"hoa_son", &"thiet_quyen", &"xich_kiem", &"tan_ky"]

var passes := 0
var fails := 0
var _field: Node3D
var _hero: CharacterBody3D


func _ready() -> void:
	print("\n=== INFERNO BOSS BREAKS ===")
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(120.0, 1.0, 120.0)
	shape.shape = box
	shape.position.y = -0.5
	floor_body.add_child(shape)
	add_child(floor_body)
	add_child((load("res://entities/projectile/projectile_pool.tscn") as PackedScene).instantiate())
	_hero = COMMANDER.instantiate() as CharacterBody3D
	add_child(_hero)
	test_sounds()
	await test_breaks()
	await test_staged()
	await test_angles()
	await test_facing()
	print("\nSUMMARY: %d PASSED / %d FAILED" % [passes, fails])
	get_tree().quit(1 if fails > 0 else 0)


func assert_true(cond: bool, test_name: String) -> void:
	if cond:
		passes += 1
		print("  [PASS] %s" % test_name)
	else:
		fails += 1
		print("  [FAIL] %s" % test_name)


func _frames(count: int) -> void:
	for i in count:
		_hero.health.hp = _hero.health.max_hp
		await get_tree().physics_frame


func _until(check: Callable, frames: int) -> bool:
	for i in frames:
		await _frames(1)
		if check.call():
			return true
	return false


func _reset() -> void:
	if _field != null:
		_field.queue_free()
	_field = Node3D.new()
	add_child(_field)
	_hero.global_position = Vector3(0.0, 0.1, 0.0)
	_hero.velocity = Vector3.ZERO
	await _frames(3)


func _spawn(id: StringName) -> StagedBoss:
	var boss := InfernoGame.BOSSES[id].instantiate() as StagedBoss
	boss.apply_wave_scale(1.0, 1.0, 1.0, 9)
	boss.position = Vector3(14.0, 0.05, 0.0)
	_field.add_child(boss)
	boss.spawn_grace = false
	boss.is_in_spawn_zone = false
	# It stands where it is put: only the break is being looked at.
	boss.set(&"_gap", 1000.0)
	return boss


## Breaks its armour as a blow would.
func _break(boss: StagedBoss) -> void:
	if boss.armorless:
		boss.armorless = false
		boss.phase_broken = false
		boss.current_phase = Enums.BossPhase.ARMORED
		boss.current_armor_hp = 50
	boss._start_armor_break_transition()


func _camera() -> Camera3D:
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 14.0
	_field.add_child(camera)
	camera.global_position = Vector3(14.0, 20.0, 14.0)
	camera.look_at(Vector3(14.0, 0.0, 0.0))
	camera.make_current()
	return camera


func _stage() -> Node:
	var stage := Cutscene.new()
	stage.add_to_group(StagedBoss.BREAK_STAGE)
	_field.add_child(stage)
	return stage


func test_sounds() -> void:
	print("\n[1] Every break has its two sounds")
	for id in IDS:
		for cue: StringName in [StringName("break_charge_%s" % id), StringName("break_%s" % id)]:
			assert_true(SkillSfx.BREAK_CUES.has(cue) and ResourceLoader.exists("%s%s.ogg" % [SkillSfx.BREAK_DIR, cue]),
					"%s is there" % cue)


func test_breaks() -> void:
	print("\n[2] Each breaks its own way, with nobody filming")
	for id in IDS:
		await _reset()
		var boss := _spawn(id)
		await _frames(5)
		assert_true(boss.break_style() == id and not boss.break_shot().is_empty(), "%s has its break" % id)
		_break(boss)
		assert_true(String(boss.anim_player.current_animation) == "stage/Break",
				"%s plays its clip (%s)" % [id, boss.anim_player.current_animation])
		var clip := boss.anim_player.get_animation(&"stage/Break").length
		var boss_data := boss.data as BossData
		assert_true(clip > boss.break_burst_at() + 1.0 and boss_data.transition_duration > boss.break_burst_at() + 0.5,
				"%s: the clip and the fight both outlast the burst (%.1f, %.1f s)" % [id, clip, boss_data.transition_duration])
		await _frames(int(boss.break_burst_at() * 60.0) - 12)
		var effect := boss.break_effect()
		assert_true(boss.is_burst_due() and effect != null
				and (effect.get_script() as Script).resource_path.ends_with("breaks/%s.gd" % id),
				"%s: it gathers, in its own effect" % id)
		await _frames(24)
		assert_true(not boss.is_burst_due(), "%s: and bursts" % id)
		assert_true(await _until(func() -> bool: return boss.current_phase == Enums.BossPhase.EXPOSED, 180),
				"%s: its second phase starts" % id)
		assert_true(not String(boss.anim_player.current_animation).ends_with("/Break"), "%s: and it goes on" % id)
		assert_true(await _until(func() -> bool: return boss.break_effect() == null, 240),
				"%s: the effect clears itself" % id)


func test_staged() -> void:
	print("\n[3] Each is filmed, and everything is given back")
	for id in IDS:
		await _reset()
		var camera := _camera()
		var stage := _stage()
		var boss := _spawn(id)
		await _frames(5)
		_break(boss)
		await _frames(2)
		assert_true(stage.playing and get_tree().paused and get_viewport().get_camera_3d() != camera,
				"%s: the battle stands and the view is the cutscene's" % id)
		var frames := 0
		while stage.playing and frames < 700:
			await get_tree().process_frame
			frames += 1
		assert_true(frames > 210 and frames < 540, "%s: it takes its time (%.1f s)" % [id, frames / 60.0])
		assert_true(not stage.playing and not get_tree().paused and not boss.is_burst_due()
				and get_viewport().get_camera_3d() == camera and _hero.visible,
				"%s: burst, and the battle and the view come back" % id)
		assert_true(await _until(func() -> bool: return boss.current_phase == Enums.BossPhase.EXPOSED, 150),
				"%s: the fight goes on soon after" % id)


func test_angles() -> void:
	print("\n[4] More than one angle, never the same twice running, none through a thing in the way")
	await _reset()
	var boss := _spawn(&"tan_ky")
	await _frames(5)
	var shot: Dictionary = boss.break_shot()
	var angles: Array = shot.angles
	assert_true(angles.size() >= 3, "It has %d angles" % angles.size())
	const OFF := Cutscene.FACE_OFF
	var seen := {}
	var repeats := 0
	var last := -1.0
	for i in 40:
		var picked := ShotAngles.pick(boss, &"test", shot, 0.0, OFF, 45.0)
		seen[picked.from] = true
		repeats += 1 if picked.from == last else 0
		last = picked.from
	assert_true(seen.size() == angles.size() and repeats == 0, "All of them come up, none twice running")
	# The lens keeps its place about the boss whichever way it faces, and stays before it.
	var before := true
	for facing: float in [0.0, 1.7, PI, -2.4]:
		for angle: Dictionary in angles:
			var laid: Dictionary = shot.merged(angle, true)
			var base := ShotAngles.base_yaw(laid, facing, OFF)
			for turn: float in [laid.from, laid.to, laid.to + laid.drift]:
				before = before and absf(angle_difference(facing, base + deg_to_rad(turn))) < deg_to_rad(50.0)
	assert_true(before, "Each of them is from well before it, none side on, whichever way it faces")
	var open: Dictionary = shot.merged(angles[0], true)
	var open_base := ShotAngles.base_yaw(open, 0.0, OFF)
	assert_true(ShotAngles.blocked(boss, open, open_base, 45.0) == 0, "An open field blocks nothing")
	# A mark, as the Inferno's decor leaves where it has no collider, on the first angle's side.
	var yaw := open_base + deg_to_rad(float(open.from))
	var mark := Node3D.new()
	mark.add_to_group(ShotAngles.VIEW_BLOCKERS)
	mark.set_meta(&"radius", 2.0)
	_field.add_child(mark)
	mark.global_position = boss.global_position + Vector3(sin(yaw), 0.0, cos(yaw)) * 5.0
	assert_true(ShotAngles.blocked(boss, open, open_base, 45.0) > 0, "Something in the way is seen")
	var clear := true
	for i in 20:
		var picked := ShotAngles.pick(boss, &"test", shot, 0.0, OFF, 45.0)
		clear = clear and ShotAngles.blocked(boss, picked, ShotAngles.base_yaw(picked, 0.0, OFF), 45.0) == 0
	assert_true(clear, "and an angle past it is taken")
	# A wall of the camp: it hides a boss from its angles, not from a lens laid wide and high (the dragon's).
	mark.remove_from_group(ShotAngles.VIEW_BLOCKERS)
	mark.add_to_group(ShotAngles.VIEW_WALLS)
	var eye := boss.global_position + Vector3(sin(yaw), 0.3, cos(yaw)) * 9.0
	assert_true(ShotAngles.blocked(boss, open, open_base, 45.0) > 0
			and ShotAngles.sees(boss, eye, boss.global_position + Vector3.UP * 2.0), "A wall hides it from below only")
	mark.remove_from_group(ShotAngles.VIEW_WALLS)
	mark.add_to_group(ShotAngles.VIEW_BLOCKERS)
	mark.set_meta(&"radius", 60.0)
	mark.global_position = boss.global_position + Vector3(0.0, 0.0, 61.0)
	assert_true(ShotAngles.pick(boss, &"test", shot, 0.0, OFF, 45.0).is_empty(), "With all of them walled off, none is")


## Filmed, a boss keeps the way it faces; the lens comes to it, or looks from high up when it must.
func test_facing() -> void:
	print("\n[5] The lens comes to the boss as it stands")
	# The last of each: how far the body has turned on ahead of its look, as when armour breaks mid turn.
	for case: Array in [[0.0, false, 0.0], [2.6, false, 0.0], [-1.2, true, 0.0], [0.4, false, 2.8]]:
		await _reset()
		var camera := _camera()
		var stage := _stage()
		var boss := _spawn(&"vac_lua")
		await _frames(5)
		var facing: float = case[0]
		boss.snap_pose(facing)
		var look := boss.get_node(^"Model/Look") as Node3D
		var lag: float = case[2]
		boss.rotation.y = facing + lag
		look.rotation.y = -lag
		if case[1]:
			var mark := Node3D.new()
			mark.add_to_group(ShotAngles.VIEW_BLOCKERS)
			mark.set_meta(&"radius", 60.0)
			_field.add_child(mark)
			mark.global_position = boss.global_position + Vector3(sin(facing), 0.0, cos(facing)) * 61.0
		_break(boss)
		for i in 75:
			await get_tree().process_frame
		var lens := get_viewport().get_camera_3d()
		var way := lens.global_position - boss.global_position
		if lag == 0.0:
			assert_true(absf(angle_difference(look.global_rotation.y, facing)) < 0.01, "Facing %.1f, it is not turned" % facing)
		else:
			assert_true(absf(look.rotation.y) < 0.01
					and absf(angle_difference(look.global_rotation.y, atan2(way.x, way.z))) < deg_to_rad(60.0),
					"Its look still trailing the body, the lens is laid before what is seen")
		var high := way.y > Vector2(way.x, way.z).length() * 0.6
		if case[1]:
			assert_true(high, "Every angle walled off, it is seen from high up (%.1f m)" % way.y)
			assert_true(absf(angle_difference(facing, atan2(way.x, way.z))) > deg_to_rad(90.0),
					"from behind, as all before it is walled")
		else:
			assert_true(not high and absf(angle_difference(facing, atan2(way.x, way.z))) < deg_to_rad(90.0),
					"and the lens is low before it")
		stage.stop()
		assert_true(get_viewport().get_camera_3d() == camera, "The view comes back")
