extends DemonBossTest
## How the blows of the Black Dragon are felt, on the real level:
## - every heavy blow has its numbers, within what the game allows
## - a blow that hurts shoves the camera, shakes it and stops the game once; one that misses does not stop it
## - the heaviest stop it on the ground as well, and more shakes follow
## - ticks of fire stop nothing; "Reduce flashing" takes the stops away and halves the rest
## - it gives under the commander's cuts without losing its move, and reels as its armour breaks
## - the camera is shoved the way of the blow, waits out a stop and springs back

const HOME_DEG := 79.0

var kicks: Array[Vector3] = []
var shakes: Array[float] = []
var stops := 0
var _was_stopped := false


## Every cue moves the camera here, not only those of one or two moves: how each is felt is under test.
var _whole_feel := load("res://data/bosses/demon/black_dragon_feel.tres") as BossFeel


func run() -> void:
	_whole_feel.shaking.clear()
	waves.process_mode = Node.PROCESS_MODE_DISABLED
	EventBus.camera_kick_requested.connect(func(push: Vector3) -> void: kicks.append(push))
	EventBus.screen_shake_requested.connect(func(trauma: float, _source: StringName) -> void: shakes.append(trauma))
	test_numbers()
	await test_hits()
	await test_misses()
	await test_ground()
	await test_ticks()
	await test_calm()
	await test_struck()
	await test_armour()
	await test_camera()


func _process(_delta: float) -> void:
	var stopped := TimeManager.is_hit_stopped()
	if stopped and not _was_stopped:
		stops += 1
	_was_stopped = stopped


func _meet(metres: float) -> BlackDragon:
	await put_commander(at(30.0, HOME_DEG + rad_to_deg(metres / 30.0)))
	commander.status.clear()
	var boss := spawn_boss(&"black_dragon", at(30.0, HOME_DEG)) as BlackDragon
	# No stop of the one before stands in the way of the next.
	await get_tree().create_timer(0.4, true, false, true).timeout
	kicks.clear()
	shakes.clear()
	stops = 0
	return boss


## At the game's own speed: until() would write over the time scale of a stop.
func _through(boss: BlackDragon, id: StringName) -> void:
	var m := boss.boss().find_move(id)
	boss.start_move(m, commander)
	var left := 12.0
	while boss.move != null and left > 0.0:
		await get_tree().process_frame
		left -= get_process_delta_time()


func test_numbers() -> void:
	var data := load("res://data/bosses/demon/black_dragon.tres") as BlackDragonData
	for id: StringName in [&"claw", &"bite", &"tail", &"wing_beat", &"black_breath", &"fire_nova", &"nova_landing", &"fire_sweep", &"slice", &"dark_roar", &"landing",
			&"meteor", &"meteor_small", &"chase_fire", &"armour", &"death_fall", &"death_burst", &"struck"]:
		var felt := data.feel.find_cue(id)
		assert_true(felt != null and felt.stop_hit <= TimeManager.HIT_STOP_MAX and felt.stop_ground <= TimeManager.HIT_STOP_MAX and felt.strength(true) <= 0.75, "%s: is felt, within bounds" % id)
	var landing := data.feel.find_cue(&"landing")
	var claw := data.feel.find_cue(&"claw")
	assert_true(landing.stop_hit > claw.stop_hit and landing.strength(true) > claw.strength(true), "the heavier the blow the more")


func test_hits() -> void:
	for id: StringName in [&"claw", &"bite", &"tail"]:
		var boss := await _meet(3.0)
		var hp: int = commander.health.hp
		await _through(boss, id)
		assert_true(commander.health.hp < hp and stops == 1, "%s: the game stops once for it (%d)" % [id, stops])
		assert_true(kicks.size() == 1 and kicks[0].length() > 0.2 and not shakes.is_empty(), "%s: one shove and a shake" % id)
		await clean()


func test_misses() -> void:
	var boss := await _meet(3.0)
	boss.start_move_id(&"claw", commander)
	commander.global_position = at(30.0, HOME_DEG + 60.0)
	while boss.move != null:
		await get_tree().process_frame
	assert_true(stops == 0 and kicks.size() == 1, "a claw that misses stops nothing")
	assert_true(kicks[0].length() < 0.2, "and is felt less from afar (%.2f m)" % kicks[0].length())
	await clean()


func test_ground() -> void:
	var boss := await _meet(8.0)
	boss.take_off()
	var m := boss.boss().find_move(&"landing")
	boss.start_move(m, commander)
	await get_tree().process_frame
	commander.global_position = at(30.0, HOME_DEG + 40.0)
	while boss.move != null:
		await get_tree().process_frame
	assert_true(stops == 1 and kicks.size() == 1 and kicks[0].y < 0.0, "its landing is felt whoever it misses, downward")
	assert_true(shakes.size() == 3 and shakes[0] > shakes[1] and shakes[1] > shakes[2], "and two weaker shakes follow %s" % [shakes])
	await clean()


func test_ticks() -> void:
	var boss := await _meet(9.0)
	var m := boss.boss().find_move(&"black_breath")
	var hp: int = commander.health.hp
	boss.start_move(m, commander)
	while boss.move_time < m.windup + 2.5:
		await get_tree().process_frame
	assert_true(commander.health.hp < hp and stops == 0 and kicks.size() == 1, "the ticks of its breath stop nothing (%d)" % stops)
	await clean()


func test_calm() -> void:
	var boss := await _meet(3.0)
	await _through(boss, &"bite")
	var full := kicks[0].length()
	await clean()
	EventBus.settings_changed.emit(&"settings", &"reduce_flash", true)
	boss = await _meet(3.0)
	await _through(boss, &"bite")
	assert_true(stops == 0 and is_equal_approx(kicks[0].length(), full * 0.5), "reduced flashing: no stop, half the shove")
	EventBus.settings_changed.emit(&"settings", &"reduce_flash", false)
	await clean()


func test_struck() -> void:
	var boss := await _meet(3.0)
	boss.start_move_id(&"dark_roar", commander)
	await frames(4)
	var before := boss._body._now["Head"] as Vector3
	var light := sword_hit(10)
	light.sword_knockback = 1.2
	boss.take_damage(light)
	assert_true((boss._body._speed_of["Head"] as Vector3).length() > 20.0 and kicks.is_empty(), "it gives a little under a cut")
	var heavy := sword_hit(10)
	heavy.sword_knockback = 1.6
	boss.take_damage(heavy)
	await get_tree().create_timer(0.2, true, false, true).timeout
	assert_true(kicks.size() == 1 and stops == 1, "the last cut of a chain is felt")
	assert_true(boss.move != null and boss.move.id == &"dark_roar" and before != boss._body._now["Head"], "it goes on with its move")
	await clean()


func test_armour() -> void:
	var boss := await _meet(4.0)
	# The first two boss waves have no armour to break.
	boss.phase_broken = false
	boss.current_phase = Enums.BossPhase.ARMORED
	boss.apply_wave_scale(1.0, 1.0, 1.0, 15)
	boss.take_damage(DamageInfo.new(boss.max_armor_hp * 5))
	await frames(2)
	assert_true(boss.phase_broken and boss._body._motion == &"broken" and kicks.size() >= 1, "it reels as its armour breaks")
	await get_tree().create_timer(0.2, true, false, true).timeout
	assert_true(stops == 1, "and the game holds still for it")
	await clean()


func test_camera() -> void:
	TimeManager._stop_ready_at = 0.0
	var rig := CameraRig.new()
	var view := Camera3D.new()
	view.projection = Camera3D.PROJECTION_ORTHOGONAL
	rig.add_child(view)
	add_child(rig)
	view.look_at_from_position(Vector3(16, 16, 16), Vector3.ZERO)
	view.current = true
	await get_tree().process_frame
	rig.shake_scale = 1.0
	rig.reduced_motion = false
	rig._stop_shake()
	var cam := rig._view_camera()
	var side := cam.global_basis.x.normalized()
	TimeManager.hit_stop(0.12)
	rig.add_kick(side * 0.5)
	rig._update_shake(0.016)
	var held := rig.get_shake_offset()
	rig._update_shake(0.05)
	assert_true(absf(held.x - 0.5) < 0.01 and rig.get_shake_offset().is_equal_approx(held), "the view is shoved along the blow and waits out the stop %s" % held)
	TimeManager._stop_until = 0.0
	TimeManager._end_hit_stop_when_due()
	for i in 60:
		rig._update_shake(0.016)
	assert_true(rig.get_shake_offset() == Vector2.ZERO, "then it springs back")
	rig.add_kick(side * 5.0)
	assert_true(rig._kick.length() <= rig.kick_max + 0.001, "never farther than its bound")
	rig._stop_shake()
	rig.shake_scale = 0.0
	rig.add_kick(side)
	assert_true(rig._kick == Vector2.ZERO, "and not at all with the shake turned off")
	rig.free()
