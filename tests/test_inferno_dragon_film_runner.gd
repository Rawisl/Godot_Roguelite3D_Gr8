extends Node
## Viêm Long's two changes of shape as the break stage films them in a real inferno run: it holds the
## battle, the dragon changes at the burst and is left as the fight takes it on, the bolts stick, a press
## skips it, and no take of the lens has something standing before it.
##   godot --headless --fixed-fps 60 --path . res://tests/test_inferno_dragon_film_runner.tscn

const MemorySave := preload("res://tests/memory_save.gd")
const RUN := preload("res://levels/inferno/inferno_run.tscn")
const Camp := preload("res://levels/inferno/inferno_camp.gd")
const Film := preload("res://levels/inferno/bosses/breaks/dragon_film.gd")
const Rise := preload("res://levels/inferno/bosses/breaks/dragon_rise.gd")
const Fall := preload("res://levels/inferno/bosses/breaks/dragon_fall.gd")
const SkillSfx := preload("res://audio/skill_sfx.gd")

var passes := 0
var fails := 0
var run: Node
var hero: Node3D
var boss: Enemy
var stage: Node


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	MemorySave.use()
	run = RUN.instantiate()
	add_child(run)
	run.process_mode = Node.PROCESS_MODE_PAUSABLE
	await _frames(20)
	stage = get_tree().get_first_node_in_group(&"boss_break_stage")
	hero = get_tree().get_first_node_in_group(&"commander")
	ScreenManager.close_all_dialogs()
	run.get_node(^"CheatPanel").fight_wave(GameConfig.victory_wave)
	await _until(func() -> bool: return get_tree().get_first_node_in_group(&"boss") != null, 20.0)
	boss = get_tree().get_first_node_in_group(&"boss")
	check(await _until(func() -> bool: return boss.can_be_targeted(), 15.0), "Viêm Long is down and can be fought")
	check(get_tree().get_nodes_in_group(Camp.BALLISTAE).size() == 2, "The gate has its two crossbows")
	for id: StringName in [&"viem_long_rise", &"viem_long_fall"]:
		for cue: StringName in [StringName("break_charge_%s" % id), StringName("break_%s" % id)]:
			check(SkillSfx.BREAK_CUES.has(cue) and ResourceLoader.exists("%s%s.ogg" % [SkillSfx.BREAK_DIR, cue]),
					"%s is there" % cue)
	await test_rise()
	await test_fall()
	await test_skip()
	print("TEST SUMMARY: %d PASSED, %d FAILED" % [passes, fails])
	get_tree().quit(0 if fails == 0 else 1)


func check(cond: bool, what: String) -> void:
	if cond:
		passes += 1
		print("  [PASS] %s" % what)
	else:
		fails += 1
		print("  [FAIL] %s" % what)


## The commander outlives whatever it is put through; the pause is left to whoever holds it.
func _frames(count: int) -> void:
	for i in count:
		if hero != null and not hero.is_dead:
			hero.health.hp = hero.health.max_hp
		ScreenManager.close_all_dialogs()
		await get_tree().physics_frame


func _until(done: Callable, seconds: float) -> bool:
	for i in ceili(seconds * Engine.physics_ticks_per_second):
		if done.call():
			return true
		await _frames(1)
	return done.call()


func _wears(model: String) -> bool:
	return boss.look.scene_file_path.ends_with("%s.glb" % model)


## Every take of the scene under way, with how many ends of its stretches something hides.
func _takes(scene: Film) -> Array[int]:
	var lost: Array[int] = []
	var lay: Callable = scene._lay_camera
	for i in Film.TAKES.size():
		lost.append(scene._lost(lay, i))
	# Put back the take it is being filmed by.
	scene._stretches.clear()
	scene.side = Film.TAKES[scene.take].x
	scene.wide = Film.TAKES[scene.take].y
	lay.call()
	return lost


## Watches a scene to its end: how long it ran, whether the lens ever went under the floor, and when the
## dragon changed its shape.
func _watch(scene: Film, model: String) -> Dictionary:
	var seen := {"frames": 0, "lowest": INF, "changed": -1.0, "farthest": 0.0}
	while stage.playing and seen.frames < 1200:
		await _frames(1)
		seen.frames += 1
		var lens := get_viewport().get_camera_3d()
		seen.lowest = minf(seen.lowest, lens.global_position.y)
		seen.farthest = maxf(seen.farthest, lens.global_position.distance_to(boss.global_position))
		if seen.changed < 0.0 and _wears(model):
			seen.changed = scene.now
	return seen


func test_rise() -> void:
	print("\n[1] Its armour gone, it takes to the air in a scene")
	hero.global_position = Vector3(-8.0, 0.1, 4.0)
	var camera := get_viewport().get_camera_3d()
	boss.take_damage(DamageInfo.new(1000000, Enums.DamageType.PHYSICAL, hero))
	check(await _until(func() -> bool: return stage.playing, 1.0), "The stage takes it")
	await _frames(2)
	var scene := boss.break_effect() as Film
	check(get_tree().paused and get_viewport().get_camera_3d() != camera and scene != null and scene.get_script() == Rise,
			"The battle stands, the view is the scene's")
	var lost := _takes(scene)
	check(lost.min() == 0 and lost[scene.take] == 0, "It is filmed from a clear side (%s, take %d)" % [lost, scene.take])
	var seen: Dictionary = await _watch(scene, "viem_long_p2")
	check(absf(seen.changed - Rise.BURST) < 0.1, "It changes shape at the burst (%.2f s)" % seen.changed)
	check(seen.frames > Rise.LENGTH * 60 - 20 and seen.frames < Rise.LENGTH * 60 + 60,
			"The scene runs its length (%.1f s)" % (seen.frames / 60.0))
	check(seen.lowest > 0.2, "The lens stays over the floor (%.2f m)" % seen.lowest)
	check(not get_tree().paused and get_viewport().get_camera_3d() == camera and hero.visible, "Everything is given back")
	check(boss.global_position.y > 15.0 and _wears("viem_long_p2") and not boss.is_filmed(),
			"It is left high in its second shape (%.1f m)" % boss.global_position.y)
	check(await _until(func() -> bool: return boss.flying and not boss.untouchable, 8.0), "And the fight goes on in the air")


func test_fall() -> void:
	print("\n[2] The fourth stone brings it down in a scene")
	var engines := get_tree().get_nodes_in_group(&"siege_catapult")
	var camera := get_viewport().get_camera_3d()
	boss.mind.stones = boss.mind.STONES - 1
	hero.global_position = Vector3(-8.0, 0.1, 4.0)
	boss.take_damage(DamageInfo.new(50, Enums.DamageType.PHYSICAL, engines[0]))
	check(await _until(func() -> bool: return stage.playing, 1.0), "The stage takes it")
	await _frames(2)
	var scene := boss.break_effect() as Film
	check(scene != null and scene.get_script() == Fall, "with the scene of its fall")
	var lost := _takes(scene)
	check(lost.min() == 0 and lost[scene.take] == 0, "It is filmed from a clear side (%s, take %d)" % [lost, scene.take])
	await _until(func() -> bool: return scene.now >= Fall.BURST - 0.3, 10.0)
	var bolts: Array = scene._bolts
	check(bolts.size() == 4 and bolts.all(func(bolt: Dictionary) -> bool: return bolt.stuck), "Four bolts are in it")
	check(boss.global_position.y < 0.3, "where it came down")
	var seen: Dictionary = await _watch(scene, "viem_long")
	check(absf(seen.changed - Fall.BURST) < 0.1, "It changes shape at the burst (%.2f s)" % seen.changed)
	check(seen.lowest > 0.2, "The lens stays over the floor (%.2f m)" % seen.lowest)
	check(not get_tree().paused and get_viewport().get_camera_3d() == camera and hero.visible, "Everything is given back")
	check(await _until(func() -> bool: return boss.current_phase == Enums.BossPhase.EXPOSED, 1.0)
			and boss.global_position.y < 0.2 and _wears("viem_long") and absf(boss.rotation.x) + absf(boss.rotation.z) < 0.01,
			"It stands in its third shape, and can be fought")
	for node in get_tree().get_nodes_in_group(Camp.BALLISTAE):
		check((node as Node3D).position.x < Camp.WALL_X + 0.75, "A crossbow is back in its seat")


## Skipped in its first moments, each change still ends where the whole of it would have.
func test_skip() -> void:
	print("\n[3] Skipped, a change is made all the same")
	boss.mind._cut_off()
	boss.wear(0)
	boss.mind._take_bones()
	boss.phase_broken = false
	boss.begin_phase(1)
	boss.untouchable = false
	boss.position = Vector3(2.0, 0.0, 0.0)
	await _frames(5)
	for round in 2:
		if round == 0:
			boss.take_damage(DamageInfo.new(1000000, Enums.DamageType.PHYSICAL, hero))
		else:
			await _until(func() -> bool: return boss.flying and not boss.untouchable, 10.0)
			boss.mind.stones = boss.mind.STONES - 1
			boss.take_damage(DamageInfo.new(50, Enums.DamageType.PHYSICAL,
					get_tree().get_nodes_in_group(&"siege_catapult")[0]))
		check(await _until(func() -> bool: return stage.playing, 1.0), "The stage takes it")
		await _frames(45)
		stage.stop()
		await _frames(3)
		if round == 0:
			check(_wears("viem_long_p2") and boss.global_position.y > 15.0 and not get_tree().paused,
					"In its second shape, up there")
		else:
			check(_wears("viem_long") and boss.global_position.y < 0.2 and not get_tree().paused
					and boss.current_phase == Enums.BossPhase.EXPOSED, "In its third, on the ground")
