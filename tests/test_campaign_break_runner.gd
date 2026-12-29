extends Node3D
## The campaign bosses' armour breaks: each one's clip and effect, what comes off and when, the show
## at Enrage for the two that come without armour, and the stage that films them. The length of a
## cutscene is counted in frames:
##   godot --headless --fixed-fps 60 --path . res://tests/test_campaign_break_runner.tscn

const BULWARK := preload("res://entities/enemy/bulwark.tscn")
const CENTIPEDE := preload("res://entities/enemy/skeletal_centipede.tscn")
const COMMANDER := preload("res://entities/commander/commander.tscn")
const Cutscene := preload("res://levels/cave/enemies/boss_break_cutscene.gd")
const SkillSfx := preload("res://audio/skill_sfx.gd")
## Name, scene, wave and break.
const BOSSES := [
	["Pha Thanh", BULWARK, 3, &"gatebreaker"],
	["Bach Cot", CENTIPEDE, 6, &"white_bone"],
	["Thiet Bich", BULWARK, 9, &"iron_wall"],
	["Doc Vi", CENTIPEDE, 12, &"stinger"],
	["Do Te", BULWARK, 15, &"butcher"],
	["Da Dao", CENTIPEDE, 18, &"night_blade"],
]

var passes := 0
var fails := 0
var _field: Node3D
var _hero: CharacterBody3D


func _ready() -> void:
	print("\n=== CAMPAIGN BOSS BREAKS ===")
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
	# A run draws its bosses; this one has each of them, on the wave above.
	var manager := WaveManager.new()
	for entry: Array in BOSSES:
		manager.fixed_bosses[entry[2]] = entry[3]
	manager.process_mode = Node.PROCESS_MODE_DISABLED
	add_child(manager)
	test_sounds()
	await test_breaks()
	await test_staged()
	await test_third_person()
	await test_enrage_show()
	await test_wall_and_death()
	await test_boss_gone()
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


func _spawn(entry: Array, at := Vector3(14.0, 0.0, 0.0)) -> StagedBoss:
	var boss := (entry[1] as PackedScene).instantiate() as StagedBoss
	boss.spawn_wave = entry[2]
	boss.position = at + Vector3.UP * 0.05
	_field.add_child(boss)
	boss.apply_wave_scale(1.0, 1.0, 1.0, entry[2])
	boss.spawn_grace = false
	boss.is_in_spawn_zone = false
	return boss


## Breaks its armour as a blow would. The two that come without are given one for the test.
func _break(boss: StagedBoss) -> void:
	if boss.armorless:
		boss.armorless = false
		boss.phase_broken = false
		boss.current_phase = Enums.BossPhase.ARMORED
		boss.current_armor_hp = 50
	boss._start_armor_break_transition()


## The game's top-down view, or with third_person one that looks up and away from the boss, far off.
func _camera(third_person := false) -> Camera3D:
	var camera := Camera3D.new()
	if not third_person:
		camera.projection = Camera3D.PROJECTION_ORTHOGONAL
		camera.size = 14.0
	_field.add_child(camera)
	camera.global_position = Vector3(14.0, 20.0, 14.0)
	camera.look_at(Vector3(14.0, 0.0, 0.0))
	if third_person:
		camera.global_position = Vector3(-30.0, 0.5, 0.0)
		camera.look_at(Vector3(-40.0, 4.0, 0.0))
	camera.make_current()
	return camera


func _stage() -> Node:
	var stage := Cutscene.new()
	stage.add_to_group(StagedBoss.BREAK_STAGE)
	_field.add_child(stage)
	return stage


func _effect_is(boss: StagedBoss, style: StringName) -> bool:
	var effect := boss.break_effect()
	return effect != null and (effect.get_script() as Script).resource_path.ends_with("%s_break.gd" % style)


func test_sounds() -> void:
	print("\n[1] Every break has its two sounds")
	for entry: Array in BOSSES:
		for cue: StringName in [StringName("break_charge_%s" % entry[3]), StringName("break_%s" % entry[3])]:
			assert_true(SkillSfx.BREAK_CUES.has(cue) and ResourceLoader.exists("%s%s.ogg" % [SkillSfx.BREAK_DIR, cue]),
					"%s is there" % cue)


func test_breaks() -> void:
	print("\n[2] Each breaks its own way, with nobody filming")
	for entry: Array in BOSSES:
		await _reset()
		var boss := _spawn(entry)
		await _frames(5)
		assert_true(boss.break_style() == entry[3], "%s has its break (%s)" % [entry[0], boss.break_style()])
		_break(boss)
		var bulwark := boss as Bulwark
		var had_gear := bulwark != null and bulwark.style != Bulwark.Style.MACE
		assert_true(String(boss.anim_player.current_animation) == "stage_%s/Break" % entry[3],
				"%s plays its clip (%s)" % [entry[0], boss.anim_player.current_animation])
		if had_gear:
			assert_true(not bulwark.has_shield() and not bulwark.has_axe() and bulwark._gear.held_visible(),
					"%s: the weapon is lost at once, and still in its hand" % entry[0])
		await _frames(int(boss.break_burst_at() * 60.0) - 12)
		assert_true(boss.is_burst_due() and _effect_is(boss, entry[3]), "%s: it gathers, in its own effect" % entry[0])
		if entry[3] == &"butcher":
			assert_true(not bulwark._gear.held_visible() and bulwark.thrown_axe_at().is_finite(),
					"Do Te: the axe is thrown before the armour goes")
		await _frames(24)
		assert_true(not boss.is_burst_due(), "%s: and bursts" % entry[0])
		if had_gear:
			assert_true(not bulwark._gear.held_visible(), "%s: the weapon goes with the burst" % entry[0])
		assert_true(await _until(func() -> bool: return boss.current_phase == Enums.BossPhase.EXPOSED, 180),
				"%s: its second phase starts" % entry[0])
		assert_true(not String(boss.anim_player.current_animation).ends_with("/Break"), "%s: and it goes on" % entry[0])
		assert_true(await _until(func() -> bool: return boss.break_effect() == null, 240),
				"%s: the effect clears itself" % entry[0])


func test_staged() -> void:
	print("\n[3] Each is filmed, and everything is given back")
	for entry: Array in BOSSES:
		await _reset()
		var camera := _camera()
		var stage := _stage()
		var boss := _spawn(entry)
		await _frames(5)
		_break(boss)
		await _frames(2)
		assert_true(stage.playing and get_tree().paused and get_viewport().get_camera_3d() != camera,
				"%s: the battle stands and the view is the cutscene's" % entry[0])
		var looked_away := 0.0
		var frames := 0
		while stage.playing and frames < 600:
			await get_tree().process_frame
			frames += 1
			if entry[3] == &"butcher" and boss.break_effect() != null:
				var from := Vector3(3.0, 2.0, 3.0)
				looked_away = maxf(looked_away, boss.break_look(from, -1.0).distance_to(from))
		assert_true(frames > 180 and frames < 420, "%s: it takes its time (%.1f s)" % [entry[0], frames / 60.0])
		assert_true(not stage.playing and not get_tree().paused and not boss.is_burst_due()
				and get_viewport().get_camera_3d() == camera and _hero.visible,
				"%s: burst, and the battle and the view come back" % entry[0])
		if entry[3] == &"butcher":
			assert_true(looked_away > 1.0, "Do Te: the view goes after the axe (%.1f m)" % looked_away)
		assert_true(await _until(func() -> bool: return boss.current_phase == Enums.BossPhase.EXPOSED, 120),
				"%s: the fight goes on soon after" % entry[0])


func test_third_person() -> void:
	print("\n[3b] From the third-person view it is cut to, not glided to")
	await _reset()
	var camera := _camera(true)
	var stage := _stage()
	var boss := _spawn(BOSSES[0])
	await _frames(5)
	_break(boss)
	await _frames(2)
	var between := 0
	var lowest := INF
	var frames := 0
	while stage.playing and frames < 600:
		var lens := get_viewport().get_camera_3d()
		lowest = minf(lowest, lens.global_position.y)
		if not lens.global_position.is_equal_approx(camera.global_position) \
				and lens.global_position.distance_to(boss.global_position) > 25.0:
			between += 1
		await get_tree().process_frame
		frames += 1
	assert_true(frames > 180 and between == 0 and lowest > 0.0, "No glide across the field (%d, lowest %.1f m)" % [between, lowest])
	assert_true(get_viewport().get_camera_3d() == camera, "The player's view comes back")


func test_enrage_show() -> void:
	print("\n[4] The two without armour go through it at their Enrage")
	for entry: Array in [BOSSES[0], BOSSES[1]]:
		await _reset()
		var boss := _spawn(entry)
		await _frames(30)
		assert_true(boss.armorless and boss.break_effect() == null, "%s: bare on its wave" % entry[0])
		var hp: int = boss.health.hp
		var speed := boss.speed_multiplier
		EventBus.boss_enraged.emit()
		assert_true(await _until(func() -> bool: return boss.break_effect() != null, 600),
				"%s: its Enrage sets the break off" % entry[0])
		var at := boss.global_position
		await _frames(30)
		assert_true(String(boss.anim_player.current_animation).ends_with("/Break")
				and boss.global_position.distance_to(at) < 0.05, "%s: it stands for it" % entry[0])
		assert_true(boss.health.hp == hp and boss.current_phase == Enums.BossPhase.EXPOSED
				and boss.take_damage(DamageInfo.new(5, Enums.DamageType.PHYSICAL, _hero)) > 0,
				"%s: no new phase, and open to blows" % entry[0])
		assert_true(await _until(func() -> bool: return not boss.is_burst_due(), 180), "%s: it bursts" % entry[0])
		assert_true(await _until(func() -> bool: return not boss.is_showing_break(), 180)
				and is_equal_approx(boss.speed_multiplier, speed * GameConfig.enrage_speed_mult),
				"%s: then it goes on, quickened by the Enrage alone" % entry[0])
		await _until(func() -> bool: return boss.break_effect() == null, 300)
		boss.enter_enrage()
		await _frames(30)
		assert_true(boss.break_effect() == null, "%s: once only" % entry[0])


func test_wall_and_death() -> void:
	print("\n[5] A wall in the way, and a death in the middle")
	await _reset()
	_camera()
	var stage := _stage()
	# A Fortress wall on the side the shot would be taken from.
	var wall := StaticBody3D.new()
	wall.add_to_group(&"fortress")
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(12.0, 8.0, 1.0)
	shape.shape = box
	wall.add_child(shape)
	_field.add_child(wall)
	wall.position = Vector3(14.0, 3.0, 4.0)
	var boss := _spawn(BOSSES[2])
	await _frames(5)
	_break(boss)
	await _frames(2)
	assert_true(stage.playing and not is_zero_approx(stage.get(&"_turned")),
			"The shot is taken from another side (%.0f degrees round)" % stage.get(&"_turned"))
	stage.stop()

	await _reset()
	var camera := _camera()
	stage = _stage()
	var doomed := _spawn(BOSSES[5])
	await _frames(5)
	_break(doomed)
	await _frames(2)
	var effect := doomed.break_effect()
	doomed.is_dead = true
	await get_tree().process_frame
	await get_tree().process_frame
	assert_true(not stage.playing and not get_tree().paused and get_viewport().get_camera_3d() == camera,
			"A death cuts the shot")
	assert_true(await _until(func() -> bool: return not is_instance_valid(effect), 240),
			"and its night lifts by itself")


## The fight can clear the boss away while what came off it still flies.
func test_boss_gone() -> void:
	print("\n[6] Cleared away right after the burst")
	for entry: Array in BOSSES:
		await _reset()
		var boss := _spawn(entry)
		await _frames(5)
		_break(boss)
		await _frames(int(boss.break_burst_at() * 60.0) + 8)
		var effect := boss.break_effect()
		boss.queue_free()
		assert_true(effect != null and await _until(func() -> bool: return not is_instance_valid(effect), 240),
				"%s: the effect plays out without it" % entry[0])
