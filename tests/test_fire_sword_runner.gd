extends Node
## Run headless: godot --headless res://tests/test_fire_sword_runner.tscn
## The fire sword's effects (SwordBlade, FireSwordFx): they come and go with the sword, every cut lies where the
## blade really goes, the blade flares up before the last blow, which sends its wave ahead as the blade meets
## the ground. The blow itself hits what the plain sword does; on top of it the ground it passes burns for
## five seconds (BurningGround) and hurts the enemies on it. Also the sword lab opens and its panel works.

const COMMANDER := preload("res://entities/commander/commander.tscn")
const GRUNT := preload("res://entities/enemy/grunt.tscn")
const BURN: WeaponData = preload("res://data/weapons/burn.tres")
## Radians from one of its burning strips to the next.
var _arm := deg_to_rad(BURN.get_param(&"ground_arm_deg"))
const LAB := "res://tests/sword_lab.tscn"
const LAST := 7
## Clip second the last blow meets the ground.
var _floor_time: float = preload("res://art/vfx/fox_commander/combo7_paths.tres").get_meta(&"floor_time")
## Metres the band's edge may lie beside the line of the blade.
const SIDEWAYS := 0.15
## Milliseconds the test waits for a swing or an effect to end before it calls that a failure.
const LONGEST_SWING := 3000

var _passed := 0
var _failed := 0
var _queries: Array[String] = []


func _ready() -> void:
	# The commander only moves with a camera to steer by, and stands on something.
	var camera := Camera3D.new()
	add_child(camera)
	camera.look_at_from_position(Vector3(0, 12, 10), Vector3.ZERO)
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = WorldBoundaryShape3D.new()
	ground.add_child(shape)
	add_child(ground)
	await test_comes_and_goes_with_the_sword()
	await test_cuts_follow_the_blade()
	await test_last_blow()
	await test_keeps_time_with_the_attack_speed()
	await test_broken_off()
	await test_hits_like_the_plain_sword()
	await test_fire_bites_half_a_cut()
	await test_ground_burns()
	await test_strips_do_not_add_up()
	await test_plain_sword_leaves_no_fire()
	await test_reduce_flash_and_phone()
	await test_sword_lab()
	print("TEST SUMMARY: %d PASSED, %d FAILED" % [_passed, _failed])
	get_tree().quit(1 if _failed > 0 else 0)


func assert_true(ok: bool, what: String) -> void:
	if ok:
		_passed += 1
		print("  [PASS] ", what)
	else:
		_failed += 1
		printerr("  [FAIL] ", what)


func _commander(sword: StringName) -> CharacterBody3D:
	var commander: CharacterBody3D = COMMANDER.instantiate()
	add_child(commander)
	await get_tree().process_frame
	commander._apply_weapon(sword)
	await get_tree().process_frame
	return commander


## Starts swing hit and calls each_frame every frame until the commander is free again.
func _swing(commander: CharacterBody3D, hit: int, each_frame: Callable = Callable()) -> void:
	commander._start_attack(hit)
	var until := Time.get_ticks_msec() + LONGEST_SWING
	while Time.get_ticks_msec() < until:
		await get_tree().process_frame
		if each_frame.is_valid():
			each_frame.call()
		if not commander.is_attacking:
			return


func _until(done: Callable) -> void:
	var until := Time.get_ticks_msec() + LONGEST_SWING
	while not done.call() and Time.get_ticks_msec() < until:
		await get_tree().process_frame


func test_comes_and_goes_with_the_sword() -> void:
	var commander := await _commander(&"burn")
	var fx := commander._sword_fx as FireSwordFx
	assert_true(fx != null and is_instance_valid(fx.blade), "The fire sword burns and has its own effects")
	assert_true(not commander._combo_trail.plain_cuts, "The plain slash trail gives way to them")
	assert_true(fx._ignite.is_playing(), "The sword catches fire as it is taken in hand")
	assert_true(fx._ignite_audio.playing, "and is heard doing so")
	commander._apply_weapon(&"sword_base")
	await get_tree().process_frame
	assert_true(commander._sword_fx == null and not is_instance_valid(fx), "Another sword takes them away")
	assert_true(commander._combo_trail.plain_cuts, "and brings the plain trail back")
	commander.free()


func test_cuts_follow_the_blade() -> void:
	var commander := await _commander(&"burn")
	var fx := commander._sword_fx as FireSwordFx
	for hit in range(1, LAST + 1):
		var off_by: Array[float] = []
		var short_by := [0.0]
		await _swing(commander, hit, func() -> void:
			var cut := fx.cut_now()
			if cut == null or not cut.is_cutting():
				return
			var guard := fx.blade.global_transform * Vector3(0.0, fx.blade.guard_y, 0.0)
			var along := (fx.blade.tip() - guard).normalized()
			var off := cut.edge_now() - guard
			off_by.append((off - along * off.dot(along)).length())
			short_by[0] = maxf(short_by[0], guard.distance_to(fx.blade.tip()) - off.dot(along)))
		off_by.sort()
		# Where the slam's clip is moved on between two frames, the arm's pose may be one frame behind it.
		var worst: float = off_by[-2] if off_by.size() > 1 else INF
		assert_true(worst < SIDEWAYS, "Swing %d: the cut stays on the blade (%.2f m off, %d frames)" % [hit, worst, off_by.size()])
		assert_true(short_by[0] < 0.1, "and reaches its tip (%.2f m short at most)" % short_by[0])
	commander.free()


func test_last_blow() -> void:
	var commander := await _commander(&"burn")
	var fx := commander._sword_fx as FireSwordFx
	var blows: Array[int] = [1]
	while blows[-1] != LAST and blows.size() < 9:
		blows.append(commander._hit_after(blows[-1]))
	assert_true(blows == [1, 2, 3, 4, LAST], "Four swings, then the last blow %s" % [blows])
	var seen := {"glint": -1.0, "wave": -1.0}
	var clip_at := func() -> float: return fx.player.current_animation_position
	await _swing(commander, LAST, func() -> void:
		if seen.glint < 0.0 and fx._glint.is_playing():
			seen.glint = clip_at.call()
		if seen.wave < 0.0 and fx._wave.is_playing():
			seen.wave = clip_at.call())
	assert_true(seen.glint >= 0.0 and seen.glint < 0.12, "The blade flashes as the sword goes up (%.2f s into the clip)" % seen.glint)
	assert_true(absf(seen.wave - _floor_time) < 0.06, "The wave leaves as the blade meets the ground (%.2f s, the ground at %.2f)" % [seen.wave, _floor_time])
	var from := fx._wave.global_position
	var ahead := fx.fox.global_basis.z.normalized()
	await _until(func() -> bool: return fx._wave._age >= fx._wave.fly_time or not fx._wave.is_playing())
	var flown := fx._wave.front() - from
	assert_true(flown.dot(ahead) > BURN.get_param(&"ground_length") * 0.95, "It flies straight ahead for %.1f m" % flown.dot(ahead))
	assert_true(flown.cross(ahead).length() < 0.05 and absf(flown.y) < 0.05, "along the ground")
	await _until(func() -> bool: return not fx._wave.is_playing())
	assert_true(not fx._wave.is_playing() and not fx._wave.visible and not fx._wave._bits.emitting, "Its last sparks fall, then all of it is gone")
	commander.free()


func test_keeps_time_with_the_attack_speed() -> void:
	var commander := await _commander(&"burn")
	var fx := commander._sword_fx as FireSwordFx
	commander.stat_block.set_mul(&"attack_interval", &"test", -0.5)
	var seen := [-1.0]
	await _swing(commander, LAST, func() -> void:
		if seen[0] < 0.0 and fx._wave.is_playing():
			seen[0] = fx.player.current_animation_position)
	assert_true(absf(seen[0] - _floor_time) < 0.12, "At twice the attack speed the wave still leaves at the ground (%.2f s)" % seen[0])
	assert_true(fx._wave._rate > 1.5, "and flies faster too (x%.2f)" % fx._wave._rate)
	commander.free()


func test_broken_off() -> void:
	var commander := await _commander(&"burn")
	var fx := commander._sword_fx as FireSwordFx
	commander._start_attack(2)
	await _until(func() -> bool: return fx.cut_now() != null and fx.cut_now().is_cutting())
	var cut := fx.cut_now()
	commander._interrupt_attack()
	fx.player.stop()
	await get_tree().process_frame
	await get_tree().process_frame
	assert_true(cut != null and not cut.is_cutting(), "A swing broken off lays no more fire")
	await _until(cut.is_free)
	assert_true(cut.is_free(), "and what it laid goes out on its own")
	commander.free()


func test_hits_like_the_plain_sword() -> void:
	var seen: Array[Array] = []
	for sword: StringName in [&"sword_base", &"burn"]:
		var commander := await _commander(sword)
		commander.aim_dir = Vector3.FORWARD
		_queries.clear()
		HitboxQuery.observer = func(tag: StringName, shapes: Array, xform: Transform3D, _mask: int = 0) -> void:
			for shape: Shape3D in shapes:
				if tag != &"burning_ground":
					_queries.append("%s %s" % [shape.get_debug_mesh().get_aabb().size.snappedf(0.01), xform.basis.z.snappedf(0.01)])
		await _swing(commander, LAST)
		await get_tree().create_timer(0.3).timeout
		HitboxQuery.observer = Callable()
		seen.append(_queries.duplicate())
		commander.free()
	assert_true(not seen[0].is_empty() and seen[0] == seen[1], "The last blow asks for the same area as the plain sword's, once (%s)" % str(seen[1]))


## A grunt that stands still at a place and takes every hit in full.
func _dummy(at: Vector3) -> Enemy:
	var enemy := GRUNT.instantiate() as Enemy
	add_child(enemy)
	enemy.global_position = at
	enemy.set_physics_process(false)
	enemy.set_process(false)
	enemy.spawn_grace = false
	enemy.health.max_hp = 100000
	enemy.health.hp = 100000
	return enemy


## Where the blade of a last blow to the front lands.
func _landing(commander: CharacterBody3D) -> Vector3:
	var lands: Vector3 = SwordFx.DATA.get_meta(&"floor_point")
	return commander.global_position + Vector3.FORWARD * lands.z * 0.6


func _lost(enemy: Enemy) -> int:
	return enemy.health.max_hp - enemy.health.hp


func test_fire_bites_half_a_cut() -> void:
	var commander := await _commander(&"burn")
	var foe := _dummy(commander.global_position + Vector3(0.0, 0.0, -1.5))
	await get_tree().physics_frame
	await get_tree().physics_frame
	commander._attack_strike_dir = Vector3.FORWARD
	var cut := [0]
	var bites: Array[int] = []
	foe.health.damaged.connect(func(amount: int, info: DamageInfo) -> void:
		if info.is_weapon_effect:
			bites.append(amount)
		else:
			cut[0] = amount)
	foe.take_damage(DamageInfo.outgoing(commander.get_attack(), commander.get_sword_dealt_mult(), commander.get_sword_damage_type(), commander))
	foe._tick_status(5.0)
	assert_true(cut[0] > 0 and bites.size() == 3, "A cut sets the enemy on fire for three bites (%d)" % bites.size())
	assert_true(bites.all(func(bite: int) -> bool: return absf(bite - cut[0] * 2.5 / 3.0) <= 1.0), "Together they take two and a half times the Attack (%s of %d)" % [bites, cut[0]])
	bites.clear()
	commander._slam_ground(commander.get_attack())
	var ground := commander._burning_ground as BurningGround
	ground.set_physics_process(false)
	for i in 4:
		ground.tick(BurningGround.BEAT)
	assert_true(bites.size() == 4 and bites.all(func(bite: int) -> bool: return absf(bite - cut[0] * 0.5) <= 1.0), "So does each beat of the burning ground (%s)" % [bites])
	foe.free()
	commander.free()


func test_ground_burns() -> void:
	var commander := await _commander(&"burn")
	commander._attack_strike_dir = Vector3.FORWARD
	var on_it := _dummy(Vector3(0.0, 0.0, -9.0))
	var at_the_rim := _dummy(Vector3(1.2, 0.0, -5.0))
	# As far out as the end of the fire, on the arm to its left and to its right, between two arms and past them.
	var landed := _landing(commander)
	var on_left := _dummy(landed + Vector3.FORWARD.rotated(Vector3.UP, _arm) * 8.0)
	var on_right := _dummy(landed + Vector3.FORWARD.rotated(Vector3.UP, -_arm) * 8.0)
	var between := _dummy(landed + Vector3.FORWARD.rotated(Vector3.UP, _arm * 0.5) * 8.6)
	var beside := _dummy(landed + Vector3.FORWARD.rotated(Vector3.UP, _arm * 1.8) * 5.0)
	var past_it := _dummy(Vector3(0.0, 0.0, -12.5))
	await get_tree().physics_frame
	await get_tree().physics_frame
	var raw: float = commander.get_attack()
	commander._slam_ground(raw)
	var ground := commander._burning_ground as BurningGround
	ground.set_physics_process(false)
	var hits: Array[DamageInfo] = []
	on_it.health.damaged.connect(func(_amount: int, info: DamageInfo) -> void: hits.append(info))
	ground.tick(BurningGround.BEAT * 0.5)
	assert_true(_lost(on_it) == 0, "Nothing hurts before the first beat")
	for i in 9:
		ground.tick(BurningGround.BEAT)
	assert_true(ground.count() == 1, "It still burns after 4.75 s")
	for i in 20:
		ground.tick(1.0 / 60.0)
	assert_true(ground.count() == 0, "and is out after 5 s")
	assert_true(ground._spare.size() == 1 and ground._spare[0].is_playing(), "Its flames go out after the last beat")
	var whole := raw * BURN.get_param(&"ground_total_pct")
	assert_true(hits.size() == 10, "An enemy that stays on it is burnt ten times (%d)" % hits.size())
	assert_true(absf(_lost(on_it) - whole) <= 1.0, "for %d%% of the sword's damage in all (%d of %d)" % [roundi(BURN.get_param(&"ground_total_pct") * 100.0), _lost(on_it), raw])
	assert_true(_lost(at_the_rim) == _lost(on_it), "So is one whose body touches the rim")
	assert_true(BURN.get_param(&"ground_arms") == 3.0 and _lost(on_left) == _lost(on_it) and _lost(on_right) == _lost(on_it), "The fire runs three ways from the one blow")
	assert_true(_lost(between) == 0 and _lost(beside) == 0 and _lost(past_it) == 0, "Enemies between two of them, beside them and past their end are not hurt")
	var by_the_blade := _dummy(landed + Vector3.FORWARD)
	await get_tree().physics_frame
	await get_tree().physics_frame
	commander._slam_ground(raw)
	for i in 2:
		ground.tick(BurningGround.BEAT)
	assert_true(absf(_lost(by_the_blade) - raw * BURN.get_param(&"ground_total_pct") * 0.2) <= 1.0, "Where they meet an enemy burns as on one (%d)" % _lost(by_the_blade))
	var own_kind := hits.filter(func(info: DamageInfo) -> bool: return info.is_dot and info.is_weapon_effect and info.is_from_commander())
	var gentle := hits.filter(func(info: DamageInfo) -> bool: return info.damage_type == BURN.damage_type and info.poise_damage == 0)
	assert_true(own_kind.size() == hits.size() and gentle.size() == hits.size(), "It burns as the weapon's own effect: the commander's, no stagger")
	assert_true(on_it.burn_timer <= 0.0, "and does not count as another sword hit")
	for enemy: Enemy in [on_it, at_the_rim, on_left, on_right, between, beside, past_it, by_the_blade]:
		enemy.free()
	commander.free()


func test_strips_do_not_add_up() -> void:
	var commander := await _commander(&"burn")
	commander._attack_strike_dir = Vector3.FORWARD
	var enemy := _dummy(Vector3(0.0, 0.0, -5.0))
	await get_tree().physics_frame
	await get_tree().physics_frame
	var raw: float = commander.get_attack()
	commander._slam_ground(raw)
	var ground := commander._burning_ground as BurningGround
	ground.set_physics_process(false)
	for i in 4:
		ground.tick(BurningGround.BEAT)
	var after_one := _lost(enemy)
	commander._slam_ground(raw)
	assert_true(ground.count() == 2, "A second blow lays a second strip")
	for i in 4:
		ground.tick(BurningGround.BEAT)
	assert_true(absf(_lost(enemy) - after_one * 2.0) <= 1.0, "On both at once an enemy burns as on one (%d, then %d)" % [after_one, _lost(enemy)])
	for i in 6:
		ground.tick(BurningGround.BEAT)
	assert_true(ground.count() == 0 and _lost(enemy) > after_one * 3, "and the second one keeps the fire going longer")
	commander._slam_ground(raw)
	assert_true(ground._strips[0].flames != null and ground.get_child_count() <= 3, "Flames that are out are used again")
	enemy.free()
	commander.free()


func test_plain_sword_leaves_no_fire() -> void:
	for sword: StringName in [&"sword_base", &"swift"]:
		var commander := await _commander(sword)
		await _swing(commander, LAST)
		assert_true(commander._burning_ground == null, "%s leaves no fire" % sword)
		commander.free()
	var commander := await _commander(&"burn")
	await _swing(commander, 3)
	assert_true(commander._burning_ground == null, "Nor do the fire sword's lighter swings")
	await _swing(commander, LAST)
	assert_true(commander._burning_ground != null and commander._burning_ground.count() == 1, "Its last blow does")
	commander._apply_weapon(&"frost")
	assert_true(commander._burning_ground.count() == 1, "and that burns on when another sword is taken")
	commander.free()


func test_reduce_flash_and_phone() -> void:
	var commander := await _commander(&"burn")
	var fx := commander._sword_fx as FireSwordFx
	commander._on_combo_setting(&"settings", &"reduce_flash", true)
	assert_true(not fx.visible and not fx._wave.is_visible_in_tree(), "\"Reduce flashing\" hides the cuts, the flash and the wave")
	commander._slam_ground(20.0)
	assert_true(commander._burning_ground._strips[0].flames.is_visible_in_tree(), "but not the burning ground: it shows where enemies are hurt")
	commander._on_combo_setting(&"settings", &"reduce_flash", false)
	assert_true(fx.visible, "and turning it off shows them again")
	fx._wave._thin_out()
	var on_pc := fx._wave._bits.amount_ratio
	PhoneInput.enabled = true
	fx._wave._thin_out()
	fx._glow = 0.0
	fx._shine(2.0, Vector3.ZERO)
	assert_true(fx._wave._bits.amount_ratio < on_pc and fx._glow == 0.0, "A phone shows fewer particles and no light")
	PhoneInput.enabled = false
	commander.free()


func test_sword_lab() -> void:
	var lab: Node3D = (load(LAB) as PackedScene).instantiate()
	add_child(lab)
	await get_tree().process_frame
	assert_true(lab._commander._sword_fx != null, "The sword lab opens with the fire sword in hand")
	for i in lab.SWORDS.size():
		(lab._swords.get_child(i) as Button).pressed.emit()
		await get_tree().process_frame
		assert_true(lab._commander._equipped_weapon_data.id == lab.SWORDS[i], "Its button takes %s" % lab.SWORDS[i])
	(lab._strikes.get_child(LAST - 1) as Button).pressed.emit()
	await get_tree().process_frame
	await get_tree().process_frame
	assert_true(lab._commander.is_attacking and lab._commander.current_combo_hit == LAST, "Its last button plays the ground slam")
	for view in lab.View.values():
		lab._set_view(view)
	lab._crowd_pick.select(1)
	lab._spawn_crowd()
	assert_true(lab._crowd.size() == lab.CROWD[1], "It drops a crowd of %d" % lab._crowd.size())
	await get_tree().process_frame
	lab.free()
