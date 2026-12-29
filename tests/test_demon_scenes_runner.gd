extends Node
## The staged moments of the dark point's bosses (DemonScene), in a run on their map: each comes by a scene of its own and
## gives everything back; the turn of its fight is filmed as its armour breaks, or at the same share of its health when it
## came without; and with nobody to film it the fight goes on as each boss shows it itself.
## Goes fast with --fixed-fps 60.

const Entrance := preload("res://entities/enemy/cutscene/boss_entrance.gd")
const Film := preload("res://levels/cave/enemies/boss_break_cutscene.gd")
const DarkPointGame := preload("res://levels/dark_point/dark_point_game.gd")
const RockSight := preload("res://entities/enemy/cutscene/demon/rock_sight.gd")
const ARMOURED_WAVE := 15
const PLAIN_WAVE := 5
## What a shot has to say, in the words of the two stages.
const ENTER_WORDS: Array[String] = ["from", "to", "drift", "pitch", "shown", "focus", "kicks", "again"]
const TURN_WORDS: Array[String] = ["from", "to", "drift", "pitch", "shown", "focus", "rise", "lean", "build", "crawl", "snap", "after",
		"hitstop", "hold", "kicks", "again"]

var passes := 0
var fails := 0
var _stage: Entrance
var _film: Film
var _waves: WaveManager
var _hero: Node3D


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	print("\n=== DEMON SCENES ===")
	# Whatever the player of this computer has set, and without writing over it.
	GameState.settings_path = "user://_test_demon_scenes.cfg"
	GameState._settings[&"reduced_motion"] = false
	await EventBus.run_started
	await get_tree().process_frame
	_stage = get_tree().get_first_node_in_group(&"boss_entrance_stage") as Entrance
	_film = get_tree().get_first_node_in_group(StagedBoss.BREAK_STAGE) as Film
	_waves = get_tree().get_first_node_in_group(&"wave_manager") as WaveManager
	_hero = get_tree().get_first_node_in_group(&"commander") as Node3D
	_test_table()
	for id: StringName in DarkPointGame.BOSSES:
		await _test_comes(id)
	for id: StringName in DarkPointGame.BOSSES:
		await _test_turns(id)
	await _test_turns_without_armour(&"shadow_dragon")
	await _test_waits_for_its_move()
	for id: StringName in DarkPointGame.BOSSES:
		await _test_skipped(id)
	await _test_reduced_motion()
	await _test_nobody_films()
	await _test_from_near()
	_test_clear_of_rocks()
	await _test_gives_rocks_back()
	print("\nSUMMARY: %d PASSED / %d FAILED" % [passes, fails])
	get_tree().quit(1 if fails > 0 else 0)


## In a window nobody sits at: the pause menu it opens as it loses focus is shut again.
func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		GameState.resume()


func _check(cond: bool, text: String) -> void:
	passes += int(cond)
	fails += int(not cond)
	print("  [%s] %s" % ["PASS" if cond else "FAIL", text])


func _until(done: Callable, frames: int = 900) -> bool:
	for i in frames:
		if done.call():
			return true
		await get_tree().process_frame
	return done.call()


func _boss(id: StringName, wave: int, out: Vector3) -> DemonBoss:
	var boss := (DarkPointGame.BOSSES[id] as PackedScene).instantiate() as DemonBoss
	boss.position = (_hero.global_position + out) * Vector3(1.0, 0.0, 1.0)
	_waves.apply_wave_scale_to(boss, wave, 1.0, 1.0)
	return boss


## On the field and fighting.
func _fighting(id: StringName, wave: int) -> DemonBoss:
	var boss := _boss(id, wave, Vector3(14.0, 0.0, 0.0))
	_waves.enemy_container.add_child(boss)
	boss.spawn_grace = false
	boss.current_state = Enums.EnemyState.ADVANCE
	await get_tree().physics_frame
	return boss


func _gone(boss: Node) -> void:
	await _until(func() -> bool: return not _film.playing and not _stage.playing and not TimeManager.is_paused)
	if is_instance_valid(boss):
		boss.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame


func _is_heard(voice: Node) -> bool:
	return voice.find_children("*", "", true, false).any(func(node: Node) -> bool:
		return (node is AudioStreamPlayer or node is AudioStreamPlayer3D) and node.get(&"playing") and node.can_process())


func _veil(boss: Node) -> DarkVeil:
	return boss.get_node_or_null(^"DarkVeil") as DarkVeil


func _test_table() -> void:
	for id: StringName in DarkPointGame.BOSSES:
		var enter := DemonScene.shot(id, &"ENTER_SHOT")
		var turn := DemonScene.shot(id, &"TURN_SHOT")
		_check(DemonScene.has(id) and enter.has_all(ENTER_WORDS) and turn.has_all(TURN_WORDS), "%s: has a scene and both its shots" % id)
		_check(ResourceLoader.exists(Entrance.BossIntro.title_art(id)), "%s: has its name lettered" % id)
	_check(is_equal_approx(DemonScene.LAND, Entrance.LAND), "the scenes land when the stage does")


func _test_comes(id: StringName) -> void:
	var camera := get_viewport().get_camera_3d()
	var boss := _boss(id, ARMOURED_WAVE, Vector3(46.0, 0.0, 0.0))
	TimeManager.begin_boss_intro()
	EventBus.state_changed.emit(&"BOSS_INTRO", &"COMBAT")
	_waves.enemy_container.add_child(boss)
	EventBus.enemy_spawned.emit(boss)
	var body := boss.body_model()
	var rates := Vector2(body.rise_rate, body.fall_rate) if not _stage.playing else (_stage._scene as DemonScene)._rates
	await get_tree().process_frame
	var veil := _veil(boss)
	_check(_stage.playing and _stage._scene != null and _stage._title.texture != null, "%s: comes by a scene of its own" % id)
	_check(veil == null or veil.look == DarkVeil.Look.LIT, "%s: the dark does not hide it" % id)
	await _until(func() -> bool: return _stage._time > 0.3)
	# The Duelist has no voice of his own, and the Chained Dragon's is silent without a window.
	var is_silent := id == &"abyss_duelist" or (id == &"chained_dragon" and DisplayServer.get_name() == "headless")
	_check(is_silent or (boss.speaker() != null and boss.speaker().can_process() and _is_heard(boss.speaker())),
			"%s: it is heard while the battle stands still" % id)
	await _until(func() -> bool: return not _stage.playing)
	var model := boss.get_node(^"Model") as Node3D
	_check(not TimeManager.is_paused and get_viewport().get_camera_3d() == camera, "%s: the fight and the view come back" % id)
	_check(model.transform.is_equal_approx(_stage._rest) and is_zero_approx(boss.lift) and body.is_processing() and body.visible,
			"%s: it stands where it belongs and moves by itself" % id)
	_check(rates == Vector2.ZERO or rates == Vector2(body.rise_rate, body.fall_rate), "%s: it has its own weight again" % id)
	_check(boss.speaker() == null or boss.speaker().process_mode == Node.PROCESS_MODE_PAUSABLE, "%s: its voice stops with the pause again" % id)
	_check(veil == null or veil.look != DarkVeil.Look.LIT, "%s: the dark has it back" % id)
	EventBus.state_changed.emit(&"PREP", &"BOSS_INTRO")
	await _gone(boss)


func _test_turns(id: StringName) -> void:
	var boss := await _fighting(id, ARMOURED_WAVE)
	_check(boss.max_armor_hp > 0 and boss.stage == 1, "%s: comes in armour, in its first stage" % id)
	var core := boss.current_core_hp
	boss.take_damage(DamageInfo.new(boss.current_armor_hp + 1, Enums.DamageType.PHYSICAL))
	if boss.current_armor_hp > 0:
		# What it resists.
		boss.current_armor_hp = 0
		boss._start_armor_break_transition()
	_check(await _until(func() -> bool: return _film.playing, 4), "%s: the break of its armour is filmed" % id)
	_check(boss.stage == 1 and boss.is_burst_due(), "%s: it gathers first" % id)
	await _until(func() -> bool: return not _film.playing or not boss.is_burst_due())
	_check(_film.playing and boss.stage == 2, "%s: its second stage begins as it bursts" % id)
	await _until(func() -> bool: return not _film.playing)
	_check(not TimeManager.is_paused and boss.body_model().is_processing() and boss.current_core_hp == core, "%s: the fight comes back as it was" % id)
	_check(await _until(func() -> bool: return boss.current_phase == Enums.BossPhase.EXPOSED, 120), "%s: and goes on without armour" % id)
	if boss is ChainedDragon:
		var dragon := boss as ChainedDragon
		_check(dragon.legs_free and dragon.tether() == null and dragon._due.is_empty(), "chained_dragon: its leg chain is gone, and not to be broken again")
	await _gone(boss)


func _hurt_to(boss: DemonBoss, share: float) -> void:
	boss.current_core_hp = floori(boss.max_core_hp * share)
	boss.health.hp = boss.current_core_hp


func _test_turns_without_armour(id: StringName) -> void:
	var boss := await _fighting(id, PLAIN_WAVE)
	_check(boss.armorless and boss.stage == 1, "%s: the first bosses have no armour" % id)
	_hurt_to(boss, boss.boss().stages[0] - 0.02)
	_check(await _until(func() -> bool: return _film.playing, 240), "%s: it turns at the share of health its armour would have lasted to" % id)
	await _until(func() -> bool: return not _film.playing)
	_check(boss.stage == 2 and boss.current_phase == Enums.BossPhase.EXPOSED, "%s: in its second stage" % id)
	await _until(func() -> bool: return not boss.is_showing_break(), 120)
	boss.enter_enrage()
	await get_tree().physics_frame
	await get_tree().physics_frame
	_check(not _film.playing and not boss.is_showing_break(), "%s: its Enrage does not play it again" % id)
	await _gone(boss)


func _test_waits_for_its_move() -> void:
	var boss := await _fighting(&"demon_lord", PLAIN_WAVE)
	boss.start_move_id(&"great_cleave", _hero)
	_hurt_to(boss, 0.4)
	for i in 6:
		await get_tree().physics_frame
	_check(boss.move != null and not _film.playing and boss.stage == 1, "a move that runs is played out first")
	_check(await _until(func() -> bool: return _film.playing, 400) and boss.move == null, "then its fight turns")
	await _until(func() -> bool: return not _film.playing)
	await _gone(boss)


## What is left of the scene goes on in the battle, and a move that starts meanwhile keeps the battle's time: the warning of
## its blow is not cut short.
func _test_skipped(id: StringName) -> void:
	var boss := await _fighting(id, ARMOURED_WAVE)
	boss.current_armor_hp = 0
	boss._start_armor_break_transition()
	await _until(func() -> bool: return _film.playing and _film._time > 0.8)
	_film.stop()
	_check(boss.stage == 2 and not TimeManager.is_paused and boss.body_model().is_processing(),
			"%s: skipped, it is in its second stage all the same" % id)
	await _until(func() -> bool: return boss.current_phase == Enums.BossPhase.EXPOSED, 120)
	boss.start_move(boss.boss().moves[0], _hero)
	await get_tree().physics_frame
	var began := boss.move_time
	var clock := TimeManager.game_time
	for i in 15:
		await get_tree().physics_frame
	var moved := boss.move_time - began
	var passed := TimeManager.game_time - clock
	_check(boss.break_effect() != null and boss.move != null and passed > 0.1 and absf(moved - passed) < 0.05,
			"%s: and its next move keeps the battle's time (%.2f s in %.2f s)" % [id, moved, passed])
	await _gone(boss)


func _test_reduced_motion() -> void:
	var was: Variant = GameState.get_setting(&"reduced_motion", false)
	GameState._settings[&"reduced_motion"] = true
	var boss := await _fighting(&"black_dragon", PLAIN_WAVE)
	_hurt_to(boss, 0.5)
	await get_tree().physics_frame
	await get_tree().physics_frame
	_check(_film.playing and _film._cuts, "reduced_motion: the turn is filmed all the same, with cuts")
	_film.stop()
	_check(boss.stage == 2 and not _film.playing, "and the fight turns")
	await _gone(boss)
	GameState._settings[&"reduced_motion"] = was


func _test_nobody_films() -> void:
	_film.remove_from_group(StagedBoss.BREAK_STAGE)
	var boss := await _fighting(&"abyss_duelist", ARMOURED_WAVE)
	boss.current_armor_hp = 0
	boss._start_armor_break_transition()
	await get_tree().physics_frame
	_check(not boss.is_burst_due() and (boss.body_model() as AbyssDuelistModel).is_staggered(), "with nobody to film it he shows it himself")
	_check(await _until(func() -> bool: return boss.stage == 2 and boss.current_phase == Enums.BossPhase.EXPOSED, 400), "and turns as he always did")
	await _gone(boss)
	_film.add_to_group(StagedBoss.BREAK_STAGE)


## Near the commander the view glides to it; from across the map it cuts, or it would go through the rocks.
func _test_from_near() -> void:
	var near := await _fighting(&"chained_dragon", ARMOURED_WAVE)
	near.current_armor_hp = 0
	near._start_armor_break_transition()
	await _until(func() -> bool: return _film.playing)
	_check(not _film._cuts, "the view glides to a boss that is near")
	_film.stop()
	await _gone(near)
	var far := _boss(&"chained_dragon", ARMOURED_WAVE, Vector3(46.0, 0.0, 0.0))
	_waves.enemy_container.add_child(far)
	await get_tree().physics_frame
	far.current_armor_hp = 0
	far._start_armor_break_transition()
	await _until(func() -> bool: return _film.playing)
	_check(_film._cuts, "and cuts to one across the map")
	_film.stop()
	await _gone(far)


## Wherever on the four lanes it stands, the lens has more open ground before the boss than from the shot's own side, or the
## same, and nothing tall is left between the two.
func _test_clear_of_rocks() -> void:
	var stand := Node3D.new()
	get_tree().current_scene.add_child(stand)
	var worse := 0
	var left := 0
	var hid := 0
	var walled := 0
	for path: Path3D in get_tree().get_nodes_in_group(&"lane_curve"):
		for share: float in [0.0, 0.2, 0.4, 0.6, 0.8]:
			stand.global_position = path.to_global(path.curve.sample_baked(path.curve.get_baked_length() * share)) * Vector3(1.0, 0.0, 1.0)
			for which: StringName in [&"ENTER_SHOT", &"TURN_SHOT"]:
				var shot := DemonScene.shot(&"black_dragon", which)
				var turned := RockSight.find_turn(stand, shot, 0.0)
				var cost := RockSight._blocked(stand, shot, 0.0, turned)
				worse += int(cost > RockSight._blocked(stand, shot, 0.0, 0.0) + 0.001)
				walled += int(cost > 12.0)
				var rocks := RockSight.new()
				rocks.clear(stand, shot, deg_to_rad(turned))
				hid += rocks._taken.size()
				left += _tall_before(stand, shot, deg_to_rad(turned), rocks._taken)
				rocks.give_back()
	_check(worse == 0 and walled == 0, "on all four lanes the lens has open ground before it (%d, %d)" % [worse, walled])
	_check(left == 0 and hid > 0, "and no rock is left before the boss (%d, %d taken away)" % [left, hid])
	stand.queue_free()


## Pieces of the map whose middle stands higher than a man between the boss and the lens, at the end of a shot.
func _tall_before(stand: Node3D, shot: Dictionary, yaw: float, taken: Array[Array]) -> int:
	var turn := yaw + deg_to_rad(float(shot.to) + float(shot.drift))
	var way := Vector3(sin(turn), 0.0, cos(turn))
	var found := 0
	for node in get_tree().current_scene.find_children("*", "MultiMeshInstance3D", true, false):
		var pieces := node as KitPieces
		if pieces == null:
			continue
		var box := pieces.multimesh.mesh.get_aabb()
		for i in pieces.multimesh.instance_count:
			if taken.has([pieces, i]):
				continue
			var place := pieces.global_transform * pieces.place(i)
			var off := place * box.get_center() - stand.global_position
			var ahead := off.dot(way)
			var tall := (place * box).end.y > 1.8
			if tall and ahead > 2.0 and ahead < 8.0 and absf(off.dot(way.cross(Vector3.UP))) < 1.5:
				found += 1
	return found


func _test_gives_rocks_back() -> void:
	var boss := _boss(&"black_dragon", ARMOURED_WAVE, Vector3.ZERO)
	boss.position = (get_tree().get_first_node_in_group(&"boss_spawn_point") as Node3D).global_position * Vector3(1.0, 0.0, 1.0)
	TimeManager.begin_boss_intro()
	_waves.enemy_container.add_child(boss)
	EventBus.enemy_spawned.emit(boss)
	await get_tree().process_frame
	var slot := get_tree().get_first_node_in_group(&"slot")
	_check(not _stage._rocks._taken.is_empty() and (slot.get(&"marker") as MeshInstance3D).layers == 0, "rock and slot lights are off the picture while it plays")
	var taken := _stage._rocks._taken.duplicate()
	await _until(func() -> bool: return not _stage.playing)
	# Without a picture (--headless) the engine does not keep where the pieces are drawn.
	var back := DisplayServer.get_name() == "headless" or taken.all(func(entry: Array) -> bool:
		return (entry[0] as KitPieces).multimesh.get_instance_transform(entry[1]).is_equal_approx((entry[0] as KitPieces).place(entry[1])))
	_check(back and _stage._rocks._taken.is_empty() and (slot.get(&"marker") as MeshInstance3D).layers != 0, "and stand where they stood after it")
	await _gone(boss)
