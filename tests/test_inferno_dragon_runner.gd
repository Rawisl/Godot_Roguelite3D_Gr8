extends Node
## Runner for Viêm Long (levels/inferno/bosses/dragon_boss.gd) as the last boss of a real inferno run:
## it flies in, its three phases follow each other, only stones reach it in the air, it goes for the gate
## when nobody is out, and its death ends the wave.
## Runs on physics ticks; add --fixed-fps 60 to run it faster than real time.

const RUN := preload("res://levels/inferno/inferno_run.tscn")
const Catapult := preload("res://levels/inferno/siege_catapult.gd")

var passes := 0
var fails := 0
var run: Node
var waves: WaveManager
var hero: Node3D
var boss: Enemy
var told := {}


func _ready() -> void:
	EventBus.alert_requested.connect(func(_tier: int, key: StringName, _params: Dictionary) -> void: told[key] = true)
	run = RUN.instantiate()
	add_child(run)
	await _frames(20)
	(get_tree().get_first_node_in_group(&"camera_rig") as CameraRig).reduced_motion = true
	waves = get_tree().get_first_node_in_group(&"wave_manager") as WaveManager
	hero = get_tree().get_first_node_in_group(&"commander")
	check(waves.get_boss_schedule().get(GameConfig.victory_wave) == &"viem_long", "It is the last wave's boss")
	ScreenManager.close_all_dialogs()
	check(run.get_node(^"CheatPanel").fight_wave(GameConfig.victory_wave), "Its wave starts")
	await test_arrival()
	await test_ground()
	await test_air()
	await test_burning()
	await test_death()
	print("TEST SUMMARY: %d PASSED, %d FAILED" % [passes, fails])
	get_tree().quit(0 if fails == 0 else 1)


func check(cond: bool, what: String) -> void:
	if cond:
		passes += 1
		print("  [PASS] %s" % what)
	else:
		fails += 1
		print("  [FAIL] %s" % what)


## The commander and the Fortress outlive whatever they are put through.
func _frames(count: int) -> void:
	var fortress := get_tree().get_first_node_in_group(&"fortress")
	for i in count:
		if fortress != null and fortress.health.hp < fortress.health.max_hp / 2:
			fortress.health.hp = fortress.health.max_hp
		get_tree().paused = false
		if hero != null and not hero.is_dead:
			hero.health.hp = maxi(hero.health.hp, hero.health.max_hp / 2)
		await get_tree().physics_frame


func _until(done: Callable, seconds: float) -> bool:
	for i in ceili(seconds * Engine.physics_ticks_per_second):
		if done.call():
			return true
		await _frames(1)
	return done.call()


func _hit(amount: int) -> int:
	return boss.take_damage(DamageInfo.new(amount, Enums.DamageType.PHYSICAL, hero))


func test_arrival() -> void:
	await _until(func() -> bool: return get_tree().get_first_node_in_group(&"boss") != null, 20.0)
	boss = get_tree().get_first_node_in_group(&"boss")
	check(boss != null and boss.data.id == &"viem_long", "Viêm Long comes")
	var by_wave: float = waves.boss_hp_scale(GameConfig.victory_wave)
	check(absf(by_wave - 1.8133 * GameModeData.load_mode(GameModeData.INFERNO).boss_hp_mult) < 0.01,
			"With the health its playtests were fought at (x%.3f)" % by_wave)
	hero.global_position = Vector3(-6.0, 0.1, 0.0)
	check(not boss.can_be_targeted() and _hit(500) == 0, "On its way in nothing hurts it")
	check(await _until(func() -> bool: return boss.can_be_targeted(), 15.0), "It lands and can be fought")
	check(boss.global_position.y < 0.2, "On the ground")


func test_ground() -> void:
	var fortress := get_tree().get_first_node_in_group(&"fortress")
	var before: int = hero.health.hp
	var least := before
	var moves := {}
	for i in 60 * 25:
		moves[boss.anim_player.current_animation] = true
		if boss.mind._away().length() > 5.0 and boss.anim_player.current_animation == &"idle":
			hero.global_position = boss.global_position + Vector3(-3.4, 0.1, 0.0)
		least = mini(least, hero.health.hp)
		await _frames(1)
	check(moves.size() >= 4, "On the ground it uses its moves (%s)" % ", ".join(PackedStringArray(moves.keys())))
	check(least < before, "And they hurt")
	# With the commander inside, it burns the gate.
	hero.global_position = Vector3(-30.0, 0.1, 0.0)
	check(boss.mind._sheltered(), "The fortress shelters the commander")
	var wall: int = fortress.health.hp
	var burnt := await _until(func() -> bool:
		hero.global_position = Vector3(-30.0, 0.1, 0.0)
		return fortress.health.hp < wall and boss.anim_player.current_animation == &"fire_breath", 25.0)
	check(burnt, "It goes for the gate when nobody is out (%d of %d)" % [wall - fortress.health.hp, wall])
	hero.global_position = Vector3(-8.0, 0.1, 6.0)
	_hit(1000000)
	check(boss.current_phase == Enums.BossPhase.TRANSITION and boss.current_core_hp == boss.max_core_hp,
			"Its armour gone, its core is still whole")


func test_air() -> void:
	check(await _until(func() -> bool: return boss.flying and not boss.untouchable, 15.0), "It takes to the air")
	check(told.has(&"inferno.dragon.flies"), "The commander is told what to do")
	check(_hit(5000) == 0 and boss.current_core_hp == boss.max_core_hp, "The sword does nothing to it there")
	var engines := get_tree().get_nodes_in_group(&"siege_catapult")
	check(engines.all(func(engine: Catapult) -> bool: return engine.stage == Catapult.Stage.READY), "Both throwers are ready")
	engines[0]._break()
	check(await _until(func() -> bool: return engines[0].stage == Catapult.Stage.READY, 5.0), "A broken one is soon mended")
	# One the demons take does not stay theirs.
	run.find_child("SiegeDirector", true, false)._hand_over(engines[1])
	engines[1].stage = Catapult.Stage.THEIRS
	check(await _until(func() -> bool: return engines[1].stage == Catapult.Stage.READY, 9.0), "One the demons hold comes back")
	var alive := waves.enemies_alive
	check(await _until(func() -> bool: return not boss.mind._helpers.is_empty(), 10.0) and alive > 0, "Helpers come, counted in the wave")
	# Nobody out: its beams go to the gate.
	var fortress := get_tree().get_first_node_in_group(&"fortress")
	var wall: int = fortress.health.hp
	check(await _until(func() -> bool:
		hero.global_position = Vector3(-30.0, 0.1, 0.0)
		return fortress.health.hp < wall, 20.0), "From the air too it goes for the gate")
	hero.global_position = Vector3(-8.0, 0.1, 6.0)
	var stone := DamageInfo.new(50, Enums.DamageType.PHYSICAL, engines[0])
	for i in boss.mind.STONES:
		await _until(func() -> bool: return boss.flying and not boss.untouchable, 25.0)
		boss.take_damage(stone)
		await _frames(20)
	check(not boss.flying, "Four stones bring it down")


func test_burning() -> void:
	check(await _until(func() -> bool: return boss.current_phase == Enums.BossPhase.EXPOSED, 8.0), "It gets up burning")
	check(boss.global_position.y < 0.1, "On the ground again")
	hero.global_position = boss.global_position + Vector3(-5.0, 0.1, 0.0)
	var moves := {}
	for i in 60 * 25:
		moves[boss.anim_player.current_animation] = true
		if boss.mind._away().length() > 7.0 and boss.anim_player.current_animation == &"idle":
			hero.global_position = boss.global_position + Vector3(-3.4, 0.1, 0.0)
		await _frames(1)
	check(moves.size() >= 4, "It uses its moves there too (%s)" % ", ".join(PackedStringArray(moves.keys())))
	check(_hit(100) > 0, "And the sword bites")


func test_death() -> void:
	var fell := [0]
	EventBus.boss_defeated.connect(func() -> void: fell[0] += 1)
	_hit(1000000)
	check(boss.is_dead and fell[0] == 1, "It dies, once")
	await _frames(30)
	var left := get_tree().get_nodes_in_group(&"enemy").filter(func(node: Node) -> bool: return not node.is_dead)
	check(left.is_empty(), "And its horde goes with it (%d left)" % left.size())
	check(await _until(func() -> bool: return (get_tree().get_first_node_in_group(&"run_state") as RunState).victory_reached, 12.0),
			"The run is won")
	await _until(func() -> bool: return not is_instance_valid(boss), 8.0)
	check(not is_instance_valid(boss), "Its body goes")
