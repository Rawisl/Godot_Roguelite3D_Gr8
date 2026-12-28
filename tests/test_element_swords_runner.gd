extends Node
## Run headless: godot --headless res://tests/test_element_swords_runner.tscn
## The ice sword (Hàn Sương Trọng Kiếm) and the lightning sword (Lôi Kiếm): their effects come and go with the sword and
## follow the blade like the fire sword's (test_fire_sword_runner), a swing that hits shows and sounds different
## from a miss, their last blows start as the blade lands and stay there, and the blade itself hits what the plain
## sword's does. Beside that the ice sword's last blow freezes the enemies round the commander (FrostNova, IceBlock),
## the lightning sword's lets a dragon loose (ThunderDragon), and each of its swings opens one chain.

const COMMANDER := preload("res://entities/commander/commander.tscn")
const GRUNT := preload("res://entities/enemy/grunt.tscn")
const SWORDS: Array[StringName] = [&"frost", &"chain_lightning"]
const SLAMS := {&"frost": "FrostBurst", &"chain_lightning": "ThunderStrike"}
const LAST := 7
const FROST := preload("res://data/weapons/frost.tres")
const THUNDER := preload("res://data/weapons/chain_lightning.tres")
## Metres the band's edge may lie beside the line of the blade.
const SIDEWAYS := 0.15
## Milliseconds the test waits for a swing or an effect to end before it calls that a failure.
const LONGEST_SWING := 6000

var _passed := 0
var _failed := 0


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
	await test_swords_change_hands()
	for sword in SWORDS:
		print("\n[%s]" % sword)
		await test_cuts_follow_the_blade(sword)
		await test_last_blow(sword)
		await test_hit_and_miss(sword)
		await test_hit_sounds(sword)
		await test_broken_off(sword)
		await test_hits_like_the_plain_sword(sword)
		await test_reduce_flash_and_phone(sword)
	print("\n[shapes]")
	test_ice_burst()
	test_thunder_strike()
	await test_ice_cover()
	print("\n[leap and freeze]")
	await test_last_blow_leaps()
	await test_leap_cut_short()
	await test_last_blow_freezes()
	await test_iced_ground()
	await test_ice_block()
	print("\n[dragon and chain]")
	await test_dragon_hunts()
	await test_dragon_loses_its_enemy()
	await test_dragon_touch()
	await test_dragon_shocks()
	await test_shock_wave()
	await test_column_radius()
	test_dragon_slides()
	await test_one_dragon_and_its_price()
	await test_chain_every_swing()
	await test_skills_go_without()
	await test_only_their_last_blows()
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


func _slam_of(fx: SwordFx) -> SwordSlam:
	for slam in fx._slams:
		if slam.is_playing():
			return slam
	return null


## A grunt that stands still at a place.
func _dummy(at: Vector3) -> Enemy:
	var enemy := GRUNT.instantiate() as Enemy
	add_child(enemy)
	enemy.global_position = at
	enemy.set_physics_process(false)
	enemy.set_process(false)
	enemy.spawn_grace = false
	enemy.is_in_spawn_zone = false
	enemy.health.max_hp = 100000
	enemy.health.hp = 100000
	return enemy


func test_swords_change_hands() -> void:
	print("\n[changing swords]")
	var commander := await _commander(&"sword_base")
	assert_true(commander._sword_fx == null and commander._combo_trail.plain_cuts, "The plain sword has the plain slash trail and nothing else")
	var seen: Array[String] = []
	for sword: StringName in [&"frost", &"chain_lightning", &"burn", &"frost"]:
		commander._apply_weapon(sword)
		await get_tree().process_frame
		seen.append(String(commander._sword_fx.name).trim_suffix("SwordFx").left(5) if commander._sword_fx != null else "-")
		assert_true(is_instance_valid(commander._sword_fx.blade) and commander._weapon_model.is_ancestor_of(commander._sword_fx.blade),
				"%s: its effects follow the blade in the hand" % sword)
		assert_true(not commander._combo_trail.plain_cuts, "%s: the plain trail gives way" % sword)
	assert_true(commander.find_children("*", "SwordFx", true, false).size() == 1, "Only the last sword's effects are left (%s)" % ", ".join(seen))
	var first: SwordFx = commander._sword_fx
	commander._apply_weapon(&"frost")
	assert_true(commander._sword_fx == first and is_instance_valid(first.blade), "Taking the same sword again keeps them, on the new blade")
	commander._apply_weapon(&"sword_base")
	await get_tree().process_frame
	assert_true(commander._sword_fx == null and not is_instance_valid(first) and commander._combo_trail.plain_cuts, "The plain sword takes them away again")
	commander.free()


func test_cuts_follow_the_blade(sword: StringName) -> void:
	var commander := await _commander(sword)
	var fx: SwordFx = commander._sword_fx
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
		if hit == LAST and not fx._paths[fx.last_clip].has("tip"):
			assert_true(off_by.is_empty(), "The last blow goes straight down and cuts nothing in the air")
			continue
		off_by.sort()
		# Where the slam's clip is moved on between two frames, the arm's pose may be one frame behind it.
		var worst: float = off_by[-2] if off_by.size() > 1 else INF
		assert_true(worst < SIDEWAYS and short_by[0] < 0.1, "Swing %d: the cut stays on the blade (%.2f m off) and reaches its tip" % [hit, worst])
	await _until(func() -> bool: return fx._slashes.all(func(cut: SwordCut) -> bool: return cut.is_free()) and fx._last_slash.is_free())
	assert_true(fx._slashes.all(func(cut: SwordCut) -> bool: return cut.is_free()), "All of them go out")
	commander.free()


func test_last_blow(sword: StringName) -> void:
	var commander := await _commander(sword)
	var fx: SwordFx = commander._sword_fx
	var lands: float = fx.player.get_animation(fx.last_clip).get_meta(&"floor_time")
	var seen := {"glint": -1.0, "slam": -1.0, "sound": false}
	await _swing(commander, LAST, func() -> void:
		if seen.glint < 0.0 and fx._glint.is_playing():
			seen.glint = fx.player.current_animation_position
		if seen.slam < 0.0 and _slam_of(fx) != null:
			seen.slam = fx.player.current_animation_position
			seen.sound = fx._slam_audio.playing)
	assert_true(seen.glint >= 0.0 and seen.glint < fx.raised_at + 0.12, "Something gathers as the sword goes up (%.2f s into the clip)" % seen.glint)
	assert_true(absf(seen.slam - lands) < 0.06, "The slam starts as the blade meets the ground (%.2f s, the ground at %.2f)" % [seen.slam, lands])
	assert_true(seen.sound, "and is heard then")
	var slam := _slam_of(fx)
	assert_true(slam != null and slam.get_script().get_global_name() == SLAMS[sword], "It is a %s" % SLAMS[sword])
	# A blow shakes its own effects where they lie, not the camera, and they come to rest where they were.
	var shakes: Array[float] = []
	var count := func(strength: float, _source: StringName) -> void: shakes.append(strength)
	EventBus.screen_shake_requested.connect(count)
	await _until(func() -> bool: return not fx._jolt.is_moving())
	await get_tree().process_frame
	var stood := slam.global_transform
	commander.jolt_cuts(0.5, Vector3.RIGHT * 0.2)
	await get_tree().process_frame
	await get_tree().process_frame
	assert_true(not slam.global_transform.is_equal_approx(stood) and not fx._last_slash.global_position.is_zero_approx(), "A blow shakes the slam and the cut")
	await _until(func() -> bool: return not fx._jolt.is_moving())
	await get_tree().process_frame
	EventBus.screen_shake_requested.disconnect(count)
	assert_true(slam.global_transform.is_equal_approx(stood) and shakes.is_empty(), "and leaves the camera and their places alone")
	commander.global_position += Vector3(6.0, 0.0, 0.0)
	await get_tree().process_frame
	await get_tree().process_frame
	assert_true(slam.global_transform.is_equal_approx(stood), "It stays where it struck when the commander is somewhere else")
	var first := slam
	fx.slam(Vector3.ZERO, Vector3.FORWARD, 1.0)
	assert_true(first.is_playing() and fx._slams.filter(func(each: SwordSlam) -> bool: return each.is_playing()).size() == 2, "A second blow does not cut the first one short")
	await _until(func() -> bool: return _slam_of(fx) == null)
	assert_true(not first.is_playing() and not first.visible, "Then all of it is gone")
	commander.free()


func test_hit_and_miss(sword: StringName) -> void:
	var commander := await _commander(sword)
	commander.aim_dir = Vector3.FORWARD
	var fx: SwordFx = commander._sword_fx
	var spray := func() -> int: return fx._sprays.reduce(func(sum: int, each: SwordSpray) -> int: return sum + each.places(), 0)
	var most := [0, false]
	var watch := func() -> void:
		most[0] = maxi(most[0], spray.call())
		most[1] = most[1] or fx._hit_audio.playing
	await _swing(commander, 3, watch)
	assert_true(most[0] == 0 and not most[1], "A miss throws nothing and only whooshes")
	var near := _dummy(commander.global_position + Vector3(-0.35, 0.0, -1.3))
	var also := _dummy(commander.global_position + Vector3(0.45, 0.0, -1.3))
	await get_tree().physics_frame
	await get_tree().physics_frame
	await _swing(commander, 3, watch)
	assert_true(most[0] == 2 and most[1], "A swing that hits two enemies throws bits off each (%d) and is heard to hit" % most[0])
	fx.struck(Vector3.ONE, Vector3.DOWN)
	var push: Vector3 = (fx._sprays[-1]._bits.process_material as ShaderMaterial).get_shader_parameter(&"push")
	assert_true(push.y > 0.0, "Bits of a blow from above fly up, not into the ground")
	near.free()
	also.free()
	commander.free()


## The lightning sword's hits crackle instead of the plain blade on bone or armour; the ice sword's are heard over it.
func test_hit_sounds(sword: StringName) -> void:
	var manager := HitReactionManager.new()
	add_child(manager)
	var commander := await _commander(sword)
	var foe := _dummy(Vector3(0, 0, -1.4))
	var heard: Array[StringName] = []
	var hear := func(id: StringName, _at: Vector3, _priority: int) -> void: heard.append(id)
	EventBus.sfx_requested.connect(hear)
	foe.take_damage(DamageInfo.new(5, Enums.DamageType.PHYSICAL, commander))
	assert_true(heard.has(manager.bone_sound) == (sword != &"chain_lightning"), "%s on bone: %s" % [sword, heard])
	heard.clear()
	manager.armoured_types.append(foe.data.id)
	foe.take_damage(DamageInfo.new(5, Enums.DamageType.PHYSICAL, commander))
	assert_true(heard.has(manager.armour_sound) == (sword != &"chain_lightning"), "%s on armour: %s" % [sword, heard])
	EventBus.sfx_requested.disconnect(hear)
	manager.free()
	foe.queue_free()
	commander.queue_free()
	await _settle()


func test_broken_off(sword: StringName) -> void:
	var commander := await _commander(sword)
	var fx: SwordFx = commander._sword_fx
	commander._start_attack(2)
	await _until(func() -> bool: return fx.cut_now() != null and fx.cut_now().is_cutting())
	var cut := fx.cut_now()
	commander._interrupt_attack()
	fx.player.stop()
	await get_tree().process_frame
	await get_tree().process_frame
	assert_true(cut != null and not cut.is_cutting(), "A swing broken off lays nothing more")
	await _until(cut.is_free)
	assert_true(cut.is_free(), "and what it laid goes out on its own")
	var path: Dictionary = fx._paths[&"Combo7_2"]
	cut.begin(path, Transform3D.IDENTITY)
	cut.advance(lerpf(path.t0, path.t1, 0.5), Transform3D.IDENTITY)
	cut.advance(lerpf(path.t0, path.t1, 0.6), Transform3D(Basis.IDENTITY, Vector3(20, 0, 0)))
	assert_true(not cut.is_cutting() and cut._mesh.get_aabb().size.x < 6.0, "A jump to another place ends the cut instead of drawing it across the map (%.1f m)" % cut._mesh.get_aabb().size.x)
	commander.free()


## The ice sword is a greatsword: it reaches further, and its fan is broader.
func test_hits_like_the_plain_sword(sword: StringName) -> void:
	if sword == &"frost":
		await test_greatsword_reach()
		return
	var seen: Array[Array] = []
	for held: StringName in [&"sword_base", sword]:
		var commander := await _commander(held)
		commander.aim_dir = Vector3.FORWARD
		var queries: Array[String] = []
		HitboxQuery.observer = func(tag: StringName, shapes: Array, xform: Transform3D, _mask: int = 0) -> void:
			if tag == &"frost_nova" or tag == &"thunder_dragon":
				return
			for shape: Shape3D in shapes:
				queries.append("%s %s" % [shape.get_debug_mesh().get_aabb().size.snappedf(0.01), xform.basis.z.snappedf(0.01)])
		await _swing(commander, LAST)
		await get_tree().create_timer(0.3).timeout
		HitboxQuery.observer = Callable()
		seen.append(queries)
		commander.free()
	assert_true(not seen[0].is_empty() and seen[0] == seen[1], "The blade of the last blow hits the same area as the plain sword's, once")


func test_greatsword_reach() -> void:
	var commander := await _commander(&"frost")
	commander.aim_dir = Vector3.FORWARD
	var crowd: Array[Enemy] = []
	for i in 7:
		crowd.append(_dummy(commander.global_position + Vector3.FORWARD.rotated(Vector3.UP, deg_to_rad(-54.0 + i * 18.0)) * (2.2 if i == 3 else 2.6)))
	await _settle()
	# It strikes at the middle one, which stands nearest.
	await _swing(commander, 2)
	var hurt := crowd.filter(func(enemy: Enemy) -> bool: return _lost(enemy) > 0).size()
	assert_true(hurt == crowd.size(), "One swing hits all %d of a crowd standing 2.6 m off in a half circle (%d)" % [crowd.size(), hurt])
	commander._start_attack(3)
	var heavy: float = commander._attack_timer
	commander._end_attack()
	commander._apply_weapon(&"sword_base")
	commander._start_attack(3)
	assert_true(heavy > commander._attack_timer * 1.35, "but its swings come slower than the plain sword's (%.2f s, not %.2f)" % [heavy, commander._attack_timer])
	commander._end_attack()
	commander._apply_weapon(&"frost")
	var blows: Array[int] = [1]
	while blows[-1] != LAST and blows.size() < 9:
		blows.append(commander._hit_after(blows[-1]))
	assert_true(blows == [1, 2, 3, 4, LAST], "Four swings, then the last blow %s" % [blows])
	for enemy in crowd:
		enemy.free()
	commander.free()


func test_reduce_flash_and_phone(sword: StringName) -> void:
	var commander := await _commander(sword)
	var fx: SwordFx = commander._sword_fx
	commander._on_combo_setting(&"settings", &"reduce_flash", true)
	assert_true(not fx.visible and not fx._slams[0].is_visible_in_tree() and not fx._sprays[0].is_visible_in_tree(), "\"Reduce flashing\" hides all of it")
	commander._on_combo_setting(&"settings", &"reduce_flash", false)
	assert_true(fx.visible, "and turning it off shows it again")
	var bits := fx._slams[0].get_node(^"Bits") as GPUParticles3D
	fx._slams[0]._thin_out()
	var on_pc := bits.amount_ratio
	PhoneInput.enabled = true
	fx._slams[0]._thin_out()
	fx._glow = 0.0
	fx._shine(2.0, Vector3.ZERO)
	assert_true(bits.amount_ratio < on_pc and fx._glow == 0.0, "A phone shows fewer particles and no light")
	PhoneInput.enabled = false
	commander.free()


func test_ice_burst() -> void:
	var burst := (load("res://art/vfx/frost_sword/frost_burst.tscn") as PackedScene).instantiate() as FrostBurst
	add_child(burst)
	var ahead: Vector3 = SwordFx.DATA.get_meta(&"floor_point")
	var radius: float = FROST.get_param(&"freeze_radius")
	burst.launch(Vector3(2, 0, -ahead.z * 0.6), Vector3.FORWARD, radius, 1.0)
	assert_true(burst.global_position.distance_to(Vector3(2, 0, 0)) < 0.01, "The ice breaks out round the commander")
	var points := (burst._spikes.mesh as ArrayMesh).get_faces()
	var nearest := INF
	var furthest := 0.0
	var highest := 0.0
	var sides: Dictionary[int, bool] = {}
	for point in points:
		var out := Vector2(point.x, point.z).length()
		nearest = minf(nearest, out)
		furthest = maxf(furthest, out)
		highest = maxf(highest, point.y)
		sides[int(wrapf(atan2(point.x, point.z), 0.0, TAU) / (TAU / 12.0))] = true
	assert_true(sides.size() == 12, "to every side")
	assert_true(nearest > 0.45, "but not where the commander stands (%.2f m free)" % nearest)
	assert_true(furthest > radius * 0.9 and furthest < radius + 1.0, "out to where enemies freeze (%.1f m of %.1f)" % [furthest, radius])
	assert_true(highest > 0.6 and highest < 1.7, "and no higher than %.1f m" % highest)
	burst._process(FrostNova.SPREAD_TIME * 0.5)
	assert_true(absf(burst.reach() - radius * 0.5) < 0.05, "Half way through its time the ice has come half the way")
	burst.free()


func test_thunder_strike() -> void:
	var strike := (load("res://art/vfx/thunder_sword/thunder_strike.tscn") as PackedScene).instantiate() as ThunderStrike
	add_child(strike)
	var ahead: Vector3 = SwordFx.DATA.get_meta(&"floor_point")
	strike.launch(Vector3(1, 0, 2 - ahead.z * 0.6), Vector3.FORWARD, 0.0, 1.0)
	assert_true(strike.global_position.distance_to(Vector3(1, 0, 2 - ahead.z)) < 0.01 and strike.is_playing(), "The ground is marked where the sword struck it")
	strike._process(strike.life + 0.1)
	assert_true(not strike.is_playing() and not strike.visible, "and the mark goes out")
	strike.free()


## An enemy the ice sword slows wears the ice, and is rid of it when the slow ends or it dies.
func test_ice_cover() -> void:
	var manager := WeaponFxManager.new()
	add_child(manager)
	var enemy := _dummy(Vector3(4, 0, 0))
	enemy.apply_slow(0.2, 3.0, -1, &"frost_sword")
	await get_tree().process_frame
	await get_tree().process_frame
	assert_true(manager.has_tint(enemy), "A slowed enemy wears a layer of ice")
	var cover := manager._tint_material
	assert_true(cover.shader.resource_path.ends_with("weapon_frost_cover.gdshader") and cover != Enemy.FREEZE_MATERIAL, "a thinner one than the full freeze has")
	enemy.is_dead = true
	await get_tree().process_frame
	assert_true(not manager.has_tint(enemy), "and it goes when the enemy dies under it")
	enemy.free()
	await get_tree().process_frame
	manager.free()


func _lost(enemy: Enemy) -> int:
	return enemy.health.max_hp - enemy.health.hp


## Two physics frames, so new bodies can be found.
func _settle() -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame


## The ice sword's last blow goes up in the air and comes down a short way ahead; nothing hurts the commander until then.
func test_last_blow_leaps() -> void:
	var commander := await _commander(&"frost")
	var fx: SwordFx = commander._sword_fx
	commander.aim_dir = Vector3.FORWARD
	# Further off than a plain last blow would run up to it.
	var foe := _dummy(commander.global_position + Vector3.FORWARD * 6.0)
	await _settle()
	var from := commander.global_position
	var full: int = commander.health.hp
	var seen := {"up": 0.0, "hurt": false, "held": false, "waits": true, "at": Vector3.INF, "over": false}
	await _swing(commander, LAST, func() -> void:
		if not commander.is_attacking:
			return
		if commander._has_struck:
			if not seen.over:
				seen.over = true
				seen.at = commander.global_position
				seen.free = not commander.has_iframe() and commander._command_busy_left(&"dodge") <= 0.0
				commander.take_damage(DamageInfo.new(5, Enums.DamageType.PHYSICAL, foe))
				seen.after = full - int(commander.health.hp)
			return
		seen.up = maxf(seen.up, fx.blade.middle().y)
		commander.take_damage(DamageInfo.new(5, Enums.DamageType.PHYSICAL, foe))
		seen.hurt = seen.hurt or commander.health.hp < full
		seen.held = seen.held or commander.apply_stun(0.5) or commander.grab(foe)
		seen.waits = seen.waits and commander._command_busy_left(&"dodge") > 0.0)
	assert_true(seen.up > 3.5, "The ice sword's last blow leaps: the blade is %.1f m up" % seen.up)
	assert_true(not seen.hurt and not seen.held, "No hit, stun or grab reaches the commander until it is down")
	assert_true(seen.waits, "and a dodge waits until then")
	assert_true(seen.free and seen.after > 0, "Down again it can dodge, and be hurt (%d)" % seen.after)
	var went: Vector3 = seen.at - from
	var short: float = FROST.get_param(&"leap_distance")
	assert_true(absf(went.length() - short) < 0.06 and rad_to_deg(went.angle_to(Vector3.FORWARD)) < 5.0, "It comes down %.1f m on towards an enemy, however far off that is (%s)" % [short, went])
	foe.free()
	commander.free()


func test_leap_cut_short() -> void:
	var commander := await _commander(&"frost")
	commander.aim_dir = Vector3.FORWARD
	commander._start_attack(LAST)
	await _until(func() -> bool: return commander._take_off_left <= 0.0)
	assert_true(commander.has_iframe() and commander._shift_timer > 0.0, "It moves ahead once it is off the ground")
	commander._interrupt_attack()
	assert_true(not commander.has_iframe() and commander._shift_timer == 0.0, "Cut short, it is an easy mark again and stays where it is")
	commander._apply_weapon(&"sword_base")
	commander._start_attack(LAST)
	assert_true(not commander.has_iframe() and commander._take_off_left == 0.0, "The plain sword's last blow stays on the ground")
	commander.free()


func test_iced_ground() -> void:
	var commander := await _commander(&"frost")
	commander._attack_strike_dir = Vector3.FORWARD
	var radius: float = FROST.get_param(&"freeze_radius")
	var slow: float = FROST.get_param(&"frost_slow_pct")
	var boss := _dummy(Vector3(-2, 0, 0))
	boss.add_to_group(&"boss")
	var walker := _dummy(Vector3(0, 0, -radius - 2.0))
	await _settle()
	commander._swing_speed = commander.TRAIL.FINISHER_SWING_SPEED
	commander._slam_ground(20.0)
	var nova := commander._frost_nova as FrostNova
	nova.set_physics_process(false)
	nova.tick(FrostNova.SPREAD_TIME)
	assert_true(boss.frozen_timer <= 0.0 and is_equal_approx(boss.get_slow_factor(), 1.0 - slow), "The iced ground slows a boss, which does not freeze (%.2f)" % boss.get_slow_factor())
	assert_true(is_equal_approx(walker.get_slow_factor(), 1.0) and nova.floor_count() == 1, "but nobody outside it")
	walker.global_position = Vector3(0, 0, -radius + 1.0)
	await _settle()
	nova.tick(FrostNova.BEAT)
	assert_true(is_equal_approx(walker.get_slow_factor(), 1.0 - slow) and walker.frozen_timer <= 0.0, "One that walks onto it is slowed and not frozen")
	walker._slows.clear()
	boss._slows.clear()
	var lies: float = FROST.get_param(&"floor_duration")
	nova.tick(lies - FrostNova.BEAT - 0.02)
	assert_true(nova.floor_count() == 1 and walker.has_slow(&"frost_sword"), "It lies there for %.0f s" % lies)
	nova.tick(0.04)
	walker._slows.clear()
	nova.tick(FrostNova.BEAT)
	assert_true(nova.floor_count() == 0 and not walker.has_slow(&"frost_sword") and not nova.is_physics_processing(), "and then slows nobody any more")
	assert_true(_lost(boss) == 0 and _lost(walker) == 0, "It does no damage")
	boss.free()
	walker.free()
	commander.free()
	# On to a drawn frame, where the next case starts.
	await get_tree().process_frame


func test_last_blow_freezes() -> void:
	var commander := await _commander(&"frost")
	commander._attack_strike_dir = Vector3.FORWARD
	var radius: float = FROST.get_param(&"freeze_radius")
	var near := _dummy(Vector3(0, 0, 1.5))
	var far := _dummy(Vector3(radius - 0.4, 0, 0))
	var outside := _dummy(Vector3(0, 0, -radius - 1.5))
	var boss := _dummy(Vector3(-2, 0, 0))
	boss.add_to_group(&"boss")
	await _settle()
	commander._swing_speed = commander.TRAIL.FINISHER_SWING_SPEED
	commander._slam_ground(20.0)
	var nova := commander._frost_nova as FrostNova
	nova.set_physics_process(false)
	nova.tick(FrostNova.SPREAD_TIME * 0.5)
	assert_true(near.frozen_timer > 0.0 and far.frozen_timer <= 0.0, "The cold reaches the near enemy first")
	nova.tick(FrostNova.SPREAD_TIME * 0.6)
	var time: float = FROST.get_param(&"freeze_duration")
	assert_true(is_equal_approx(near.frozen_timer, time) and is_equal_approx(far.frozen_timer, time), "then everyone within %.1f m, behind the commander too, for %.0f s" % [radius, time])
	assert_true(outside.frozen_timer <= 0.0 and boss.frozen_timer <= 0.0, "but nobody outside it, and no boss")
	assert_true(_lost(near) == 0 and _lost(far) == 0, "The cold itself does no damage")
	assert_true(nova.block_count() == 2, "Each frozen enemy stands in a block of ice")
	near.frozen_timer = 0.0
	near.stagger_timer = 0.0
	far.frozen_timer = 0.5
	assert_true(near.stun_immunity_timer > 0.0, "Once thawed they are still under the cool-down")
	commander._slam_ground(20.0)
	nova.tick(FrostNova.SPREAD_TIME)
	assert_true(is_equal_approx(near.frozen_timer, time) and is_equal_approx(far.frozen_timer, time), "but the next last blow freezes them again, for the whole time")
	near._poise_push_back(Vector3.BACK, 0.5)
	assert_true(near.stagger_timer >= near.frozen_timer, "A blow that breaks a frozen enemy's poise does not thaw it")
	near._retarget_now()
	assert_true(near.current_state == Enums.EnemyState.STAGGER, "nor does losing its target")
	var stunned := _dummy(Vector3(1.5, 0, 0))
	await _settle()
	stunned.apply_freeze(0.5)
	stunned.frozen_timer = 0.0
	assert_true(not stunned.apply_freeze(1.0), "An enemy another freeze has just let go cannot be frozen by a third")
	commander._slam_ground(20.0)
	nova.tick(FrostNova.SPREAD_TIME)
	assert_true(is_equal_approx(stunned.frozen_timer, time) and nova.block_count() == 3, "but the last blow freezes it all the same")
	stunned.free()
	await get_tree().process_frame
	near.free()
	await get_tree().process_frame
	await get_tree().process_frame
	assert_true(nova.block_count() == 1, "A block whose enemy is gone breaks up")
	for enemy: Enemy in [far, outside, boss]:
		enemy.free()
	commander.free()


func test_ice_block() -> void:
	var block := (load("res://art/vfx/frost_sword/ice_block.tscn") as PackedScene).instantiate() as IceBlock
	add_child(block)
	var enemy := _dummy(Vector3(3, 0, 2))
	enemy.apply_freeze(2.0)
	block.wrap(enemy)
	var box: AABB = block.ice_place() * IceBlock.shape().get_aabb()
	var head := enemy.head_height()
	assert_true(box.has_point(enemy.global_position + Vector3.UP * head * 0.5) and box.end.y > head, "The block closes round the whole enemy (%.1f m high, the enemy %.1f)" % [box.end.y, head])
	assert_true(not is_instance_valid(enemy._stun_halo) or not enemy._stun_halo.visible, "The stun stars give way to it")
	enemy.global_position += Vector3(1, 0, 0)
	await get_tree().process_frame
	assert_true(block.global_position.is_equal_approx(enemy.global_position) and block.holds(enemy), "It goes with an enemy that is moved")
	enemy.frozen_timer = 0.0
	await get_tree().process_frame
	assert_true(not block.is_whole() and block.visible, "and breaks as the enemy thaws")
	await _until(block.is_free)
	assert_true(block.is_free() and not block.visible, "Then it can be used again")
	enemy.free()
	block.free()


## The dragon of a lightning sword's last blow, with nobody ticking it and its columns but the test.
func _call_dragon(commander: CharacterBody3D) -> ThunderDragon:
	commander._attack_strike_dir = Vector3.FORWARD
	commander._slam_ground(20.0)
	var dragon := commander._thunder_dragon as ThunderDragon
	_hold(dragon)
	return dragon


func _hold(dragon: ThunderDragon) -> void:
	dragon.set_physics_process(false)
	dragon._bolts.set_physics_process(false)
	dragon._shock.set_physics_process(false)


func _tick(dragon: ThunderDragon) -> void:
	dragon.tick(1.0 / 60.0)
	dragon._bolts.tick(1.0 / 60.0)
	dragon._shock.tick(1.0 / 60.0)
	_hold(dragon)


func test_dragon_hunts() -> void:
	var commander := await _commander(&"chain_lightning")
	var grunt := _dummy(Vector3(0, 0, -7))
	var other := _dummy(Vector3(5, 0, -2))
	var boss := _dummy(Vector3(-6, 0, 1))
	boss.data = BossData.new()
	await _settle()
	var hits: Dictionary[Enemy, Array] = {}
	for enemy: Enemy in [grunt, other, boss]:
		hits[enemy] = []
		enemy.health.damaged.connect(func(amount: int, info: DamageInfo) -> void:
			hits[enemy].append([amount, info])
			enemy.health.hp = enemy.health.max_hp)
	var dragon := _call_dragon(commander)
	# Its shock waves have a test of their own.
	dragon._next_shock = INF
	assert_true(dragon.is_out() and dragon._look.visible, "The last blow lets the dragon loose")
	var time: float = THUNDER.get_param(&"dragon_time")
	assert_true(is_equal_approx(time, 15.0), "for 15 seconds")
	var fastest := 0.0
	var tightest := INF
	for i in roundi((time - 0.05) * 60.0):
		_tick(dragon)
		fastest = maxf(fastest, dragon._speed)
		if absf(dragon._turning) > 0.1:
			tightest = minf(tightest, dragon._speed / absf(dragon._turning))
	assert_true(dragon.is_out(), "It is still there just before they are over")
	assert_true(hits.values().all(func(each: Array) -> bool: return each.size() >= 2), "It goes for every enemy again and again by itself (%d, %d and %d columns)" % [hits[grunt].size(), hits[other].size(), hits[boss].size()])
	var share: float = THUNDER.get_param(&"bolt_damage_pct")
	var hit := DamageInfo.outgoing(commander.get_attack() * share, commander.get_sword_dealt_mult(), THUNDER.damage_type, commander)
	assert_true(hits.values().all(func(each: Array) -> bool: return each.all(func(one: Array) -> bool: return one[1].amount == hit.amount and not one[1].is_true)), "Each column has %d%% of a swing's damage, for bosses too" % roundi(share * 100.0))
	assert_true(hits[grunt].all(func(one: Array) -> bool: return one[1].is_weapon_effect and one[1].is_area and one[1].is_from_commander() and one[1].poise_damage == 0), "It is the weapon's own effect: no stagger, no chain")
	assert_true(fastest > dragon.call_speed * 1.3 and fastest <= dragon.top_speed, "It gathers speed on its way (%.0f m/s at most)" % fastest)
	assert_true(tightest > dragon.turn_circle * 0.95, "and comes round in a wide bow, never tighter than %.1f m" % tightest)
	for i in 60:
		_tick(dragon)
	assert_true(not dragon.is_out() and not dragon._look.visible, "Then it is gone")
	var rest: float = THUNDER.get_param(&"dragon_cooldown")
	assert_true(is_equal_approx(rest, 20.0) and dragon.rest_left() > rest - 1.0, "and the sword rests for 20 seconds")
	assert_true(not dragon.call_out(Vector3.ZERO, Vector3.FORWARD, THUNDER, commander), "in which a last blow calls none")
	for i in roundi(rest * 60.0):
		_tick(dragon)
	assert_true(dragon.call_out(Vector3.ZERO, Vector3.FORWARD, THUNDER, commander), "After them it calls the next one")
	assert_true(not dragon.call_out(Vector3.ZERO, Vector3.FORWARD, THUNDER, commander), "but never a second one beside it")
	var mate := await _commander(&"chain_lightning")
	var theirs := _call_dragon(mate)
	assert_true(theirs != dragon and theirs.is_out() and dragon.is_out(), "Another commander has a dragon of their own at the same time")
	mate.free()
	for enemy: Enemy in [grunt, other, boss]:
		enemy.free()
	commander.free()


## The enemy it is after is gone from the field between two ticks (freed, not only dead).
func test_dragon_loses_its_enemy() -> void:
	var commander := await _commander(&"chain_lightning")
	var gone := _dummy(Vector3(0, 0, -7))
	var other := _dummy(Vector3(5, 0, 3))
	await _settle()
	var dragon := _call_dragon(commander)
	for i in 5:
		_tick(dragon)
	assert_true(dragon._target == gone or dragon._target == other, "The dragon is after an enemy")
	var left := other if dragon._target == gone else gone
	dragon._target.free()
	for i in 240:
		_tick(dragon)
	assert_true(dragon.is_out() and dragon._target == left, "That one is gone at once: it goes for the other")
	left.free()
	for i in 60:
		_tick(dragon)
	assert_true(dragon.is_out() and dragon._target == null, "None left: it goes round its commander")
	commander.free()


## An enemy the dragon touches: a column at once, the next only after it was out of it, or after a second in it.
func test_dragon_touch() -> void:
	var commander := await _commander(&"chain_lightning")
	var enemy := _dummy(Vector3(0, 0, -20))
	await _settle()
	var dragon := _call_dragon(commander)
	var calls := {"at": []}
	var ticks := {"now": 0}
	var stand := func(at: Vector3, seconds: float) -> void:
		for i in roundi(seconds * 60.0):
			ticks.now += 1
			dragon.spine.begin(at, Vector3.FORWARD)
			var before := dragon._bolts._due.size()
			dragon._touch(1.0 / 60.0)
			if dragon._bolts._due.size() > before:
				calls.at.append(ticks.now / 60.0)
	dragon._bolts._due.clear()
	stand.call(Vector3(0, 1.2, -20), 0.9)
	assert_true(calls.at.size() == 1 and calls.at[0] < 0.1, "An enemy it touches is struck at once, and only once (%s)" % [calls.at])
	stand.call(Vector3(0, 1.2, -20), 0.3)
	assert_true(calls.at.size() == 2 and absf(calls.at[1] - calls.at[0] - THUNDER.get_param(&"bolt_again")) < 0.1, "After a second in the dragon it is struck again (%s)" % [calls.at])
	stand.call(Vector3(9, 1.2, -20), 0.3)
	stand.call(Vector3(0, 1.2, -20), 0.2)
	assert_true(calls.at.size() == 3, "and at once when it was out of it (%s)" % [calls.at])
	# The body behind the head strikes as well.
	dragon._bolts._due.clear()
	dragon._touched.clear()
	dragon.spine.begin(Vector3(0, 1.2, -16), Vector3.FORWARD)
	for i in 80:
		dragon.spine.add(Vector3(0, 1.2, -16.0 - i * 0.1), Vector3.FORWARD, 0.0, 1.0)
	dragon._touch(1.0)
	assert_true(dragon._bolts._due.size() == 1, "The body touches it as the head does")
	enemy.free()
	commander.free()


## As long as it flies the dragon sends out a shock wave each second, from the middle of its body.
func test_dragon_shocks() -> void:
	var commander := await _commander(&"chain_lightning")
	var dragon := _call_dragon(commander)
	var shock := dragon._shock
	var sent: Array[float] = []
	var off_middle := 0.0
	var before := INF
	for i in roundi(5.5 * 60.0):
		_tick(dragon)
		if shock._look._age == 0.0 and before != 0.0:
			sent.append(snappedf(i / 60.0, 0.1))
			var head := dragon.spine.place(0.0)
			var tail := dragon.spine.place(minf(dragon.body_to, dragon.spine.flown))
			var at: Vector3 = shock._look.global_position
			off_middle = maxf(off_middle, maxf(Vector2(at.x - head.x, at.z - head.z).length(), Vector2(at.x - tail.x, at.z - tail.z).length()))
		before = shock._look._age
		shock._look._process(1.0 / 60.0)
	assert_true(sent == [1.0, 2.0, 3.0, 4.0, 5.0], "It sends one out each second as it flies (%s)" % [sent])
	var reach: float = THUNDER.get_param(&"shock_radius")
	assert_true(is_equal_approx(reach * 2.0, dragon.body_to), "as wide as it is long (%.1f m)" % (reach * 2.0))
	assert_true(off_middle < reach + 0.5, "round the whole of it: neither head nor tail lies further from its middle than it runs (%.1f m)" % off_middle)
	dragon._left = 0.0
	for i in 120:
		_tick(dragon)
		shock._look._process(1.0 / 60.0)
	assert_true(not dragon.is_out() and not shock._look.is_playing() and not shock._look.visible, "None once it is gone")
	commander.free()


## Its front runs outward: whoever it reaches takes one hit, twice as hard as a column's, and a few chains leap on.
func test_shock_wave() -> void:
	var commander := await _commander(&"chain_lightning")
	var reach: float = THUNDER.get_param(&"shock_radius")
	var middle := Vector3(0, 0, -30)
	var near := _dummy(middle + Vector3(1.5, 0, 0))
	var boss := _dummy(middle + Vector3(-4.0, 0, 0))
	boss.data = BossData.new()
	var rim := _dummy(middle + Vector3(0, 0, reach - 0.3))
	# Past the front, but no further from the one at the rim than a chain leaps.
	var beside := _dummy(middle + Vector3(0, 0, reach + 1.4))
	var far := _dummy(middle + Vector3(reach + 1.6, 0, 0))
	await _settle()
	var hits: Dictionary[Enemy, Array] = {}
	var clock := {"now": 0.0, "opened": 0}
	for enemy: Enemy in [near, boss, rim, beside, far]:
		hits[enemy] = []
		enemy.health.damaged.connect(func(_amount: int, info: DamageInfo) -> void:
			hits[enemy].append([clock.now, info])
			if info.opens_chain:
				clock.opened += 1)
	var dragon := _call_dragon(commander)
	var shock := dragon._shock
	shock.send(middle, THUNDER, commander)
	shock.set_physics_process(false)
	for i in 40:
		clock.now += 1.0 / 60.0
		shock.tick(1.0 / 60.0)
	var own := func(enemy: Enemy) -> Array: return hits[enemy].filter(func(one: Array) -> bool: return not one[1].is_chain)
	assert_true([near, boss, rim].all(func(enemy: Enemy) -> bool: return own.call(enemy).size() == 1), "Everybody within it takes one hit of it, the boss too")
	assert_true(own.call(near)[0][0] < own.call(boss)[0][0] and own.call(boss)[0][0] < own.call(rim)[0][0], "The nearest first: it hits as its front comes past")
	assert_true(own.call(beside).is_empty() and hits[far].is_empty(), "Nobody further out does")
	var column: float = THUNDER.get_param(&"bolt_damage_pct")
	var info: DamageInfo = own.call(boss)[0][1]
	assert_true(is_equal_approx(column, 1.2) and is_equal_approx(info.raw, commander.get_attack() * column * 2.0), "It hurts twice as much as a column, which has %d%% of the Attack" % roundi(column * 100.0))
	assert_true(info.is_weapon_effect and info.is_area and info.poise_damage == 0 and not info.is_true, "and does not stagger")
	assert_true(clock.opened == 3 and hits[beside].size() == 1 and hits[beside][0][1].is_chain, "Three chains leap from it, one of them on to an enemy beside it")
	assert_true(shock._look.find_children("*", "GeometryInstance3D", true, false).size() == 1, "All of it is one mesh")
	# Enemies that are gone before the front is there are left out.
	shock.send(middle, THUNDER, commander)
	shock.set_physics_process(false)
	rim.free()
	near.is_dead = true
	for i in 40:
		shock.tick(1.0 / 60.0)
	assert_true(own.call(near).size() == 1 and own.call(boss).size() == 2, "One that fell or is gone before it comes past is passed over")
	for enemy: Enemy in [near, boss, beside, far]:
		enemy.free()
	commander.free()


## A column hurts everybody within its radius; two that overlap both do.
func test_column_radius() -> void:
	var commander := await _commander(&"chain_lightning")
	var radius: float = THUNDER.get_param(&"bolt_radius")
	var bomb := (load("res://data/skills/firebomb.tres") as SkillData).values[&"radius"]
	assert_true(radius < bomb[0] and radius > bomb[0] * 0.8, "A column reaches a little less far than the fire bomb (%.1f and %.1f m)" % [radius, bomb[0]])
	var struck := _dummy(Vector3(0, 0, -20))
	var near := _dummy(Vector3(radius - 0.4, 0, -20))
	var far := _dummy(Vector3(-radius - 1.2, 0, -20))
	await _settle()
	var hits: Dictionary[Enemy, int] = {struck: 0, near: 0, far: 0}
	for enemy: Enemy in hits.keys():
		enemy.health.damaged.connect(func(_amount: int, _info: DamageInfo) -> void: hits[enemy] += 1)
	var dragon := _call_dragon(commander)
	for enemy: Enemy in [struck, near]:
		dragon._strike(enemy, enemy.global_position)
	assert_true(hits[struck] == 0, "It takes a moment to come down")
	for i in 6:
		dragon._bolts.tick(1.0 / 60.0)
	assert_true(hits[struck] == 2 and hits[near] == 2, "Enemies that stand close are hurt by each other's columns too")
	assert_true(hits[far] == 0, "One that stands off is not")
	assert_true(dragon._bolts._look.count() == 2, "Each has a column of its own")
	for enemy: Enemy in hits.keys():
		enemy.free()
	commander.free()


func test_dragon_slides() -> void:
	var dragon := commander_dragon()
	var near := dragon.slide_length(3.0)
	var far := dragon.slide_length(10.0)
	assert_true(near >= dragon.least_slide and far > near * 2.0, "The further off the enemy was, the further it slides on behind it (%.1f m after 3 m, %.1f after 10)" % [near, far])
	assert_true(dragon.slide_length(100.0) <= dragon.longest_slide, "but never further than %.0f m" % dragon.longest_slide)
	dragon.free()


func commander_dragon() -> ThunderDragon:
	var dragon := (load("res://art/vfx/thunder_sword/thunder_dragon.tscn") as PackedScene).instantiate() as ThunderDragon
	add_child(dragon)
	return dragon


func test_one_dragon_and_its_price() -> void:
	var run_state := RunState.new()
	add_child(run_state)
	run_state.owned_weapons.append(&"chain_lightning")
	run_state.equipped_weapon = &"chain_lightning"
	var commander := await _commander(&"chain_lightning")
	commander.aim_dir = Vector3.FORWARD
	var struck := _dummy(Vector3(-0.2, 0, -1.4))
	await _settle()
	var full := run_state.get_durability(&"chain_lightning")
	await _swing(commander, LAST)
	var called := full - run_state.get_durability(&"chain_lightning")
	var dragon := commander._thunder_dragon as ThunderDragon
	assert_true(dragon != null and dragon.is_out(), "A last blow calls it")
	assert_true(called == 3, "which wears the sword as much as three kills (%d)" % called)
	full = run_state.get_durability(&"chain_lightning")
	await _swing(commander, LAST)
	var again := full - run_state.get_durability(&"chain_lightning")
	assert_true(commander.find_children("*", "ThunderDragon", true, false).size() == 1, "There is only ever one of them")
	assert_true(again == 0, "and a last blow that calls none wears it no more than any swing (%d)" % again)
	struck.free()
	commander.free()
	run_state.free()


## The hits of a skill carry nothing of the sword in hand.
func test_skills_go_without() -> void:
	for sword: StringName in [&"frost", &"chain_lightning", &"burn"]:
		var run_state := RunState.new()
		add_child(run_state)
		var commander := await _commander(sword)
		var struck := _dummy(Vector3(0.0, 0, -1.3))
		await _settle()
		var other := {"hits": 0}
		struck.health.damaged.connect(func(_amount: int, info: DamageInfo) -> void:
			if info.is_weapon_effect:
				other.hits += 1)
		struck.take_damage(DamageInfo.skill_hit(100.0, 1.0, Enums.DamageType.PHYSICAL, commander, Vector3.FORWARD))
		assert_true(other.hits == 0 and struck.burn_timer == 0.0 and is_equal_approx(struck.get_slow_factor(), 1.0), "%s in hand: a skill's hit does not slow, burn or chain" % sword)
		struck.take_damage(DamageInfo.outgoing(10.0, 1.0, Enums.DamageType.PHYSICAL, commander))
		assert_true(other.hits > 0 or struck.burn_timer > 0.0 or struck.get_slow_factor() < 1.0, "and one of the sword does")
		struck.free()
		commander.free()
		run_state.free()


func test_chain_every_swing() -> void:
	var run_state := RunState.new()
	add_child(run_state)
	var commander := await _commander(&"chain_lightning")
	commander.aim_dir = Vector3.FORWARD
	var struck := _dummy(Vector3(-0.4, 0, -1.3))
	var also := _dummy(Vector3(0.4, 0, -1.3))
	# Out of the blade's reach, within a jump of the struck ones.
	var behind := _dummy(Vector3(0.0, 0, -1.3 - 1.75))
	behind.collision_layer = struck.collision_layer
	await _settle()
	var chains := {"all": 0}
	for enemy: Enemy in [struck, also, behind]:
		enemy.health.damaged.connect(func(_amount: int, info: DamageInfo) -> void:
			if info.is_chain:
				chains.all += 1)
	var opened: Array[int] = []
	for i in 2:
		chains.all = 0
		await _swing(commander, 3)
		opened.append(chains.all)
	assert_true(opened[0] > 0 and opened[0] <= roundi(THUNDER.get_param(&"chain_max_targets")), "A swing that hits two enemies opens one chain (%d hits of lightning)" % opened[0])
	assert_true(opened[1] == opened[0], "and so does the next one right after it, without waiting (%d)" % opened[1])
	for enemy: Enemy in [struck, also, behind]:
		enemy.free()
	commander.free()
	run_state.free()


func test_only_their_last_blows() -> void:
	for sword in SWORDS:
		var commander := await _commander(sword)
		await _swing(commander, 3)
		assert_true(commander._frost_nova == null and commander._thunder_dragon == null, "%s: the lighter swings neither freeze nor call the dragon" % sword)
		await _swing(commander, LAST)
		assert_true((commander._frost_nova != null) == (sword == &"frost") and (commander._thunder_dragon != null) == (sword == &"chain_lightning"), "%s: its last blow does its own thing only" % sword)
		commander.free()
