extends Node
## Run headless: godot --headless res://tests/test_element_swords_runner.tscn
## The ice sword (Hàn Sương Kiếm) and the lightning sword (Lôi Kiếm): their effects come and go with the sword and
## follow the blade like the fire sword's (test_fire_sword_runner), a swing that hits shows and sounds different
## from a miss, their last blows start as the blade lands and stay there, and the blade itself hits what the plain
## sword's does. Beside that the ice sword's last blow freezes the enemies round the commander (FrostNova, IceBlock),
## the lightning sword's calls bolts down on them (ThunderBolts), and each of its swings opens one chain.

const COMMANDER := preload("res://entities/commander/commander.tscn")
const GRUNT := preload("res://entities/enemy/grunt.tscn")
const SWORDS: Array[StringName] = [&"frost", &"chain_lightning"]
const SLAMS := {&"frost": "FrostBurst", &"chain_lightning": "ThunderStrike"}
const LAST := 7
const FROST := preload("res://data/weapons/frost.tres")
const THUNDER := preload("res://data/weapons/chain_lightning.tres")
var _floor_time: float = SwordFx.DATA.get_meta(&"floor_time")
## Metres the band's edge may lie beside the line of the blade.
const SIDEWAYS := 0.15
## Milliseconds the test waits for a swing or an effect to end before it calls that a failure.
const LONGEST_SWING := 3000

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
		await test_broken_off(sword)
		await test_hits_like_the_plain_sword(sword)
		await test_reduce_flash_and_phone(sword)
	print("\n[shapes]")
	test_ice_burst()
	test_thunder_ring()
	await test_ice_cover()
	print("\n[freeze]")
	await test_last_blow_freezes()
	await test_ice_block()
	print("\n[bolts and chain]")
	await test_bolts_strike()
	await test_bolts_seek_enemies()
	await test_chain_every_swing()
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
	commander._apply_weapon(&"swift")
	await get_tree().process_frame
	assert_true(commander._sword_fx == null and not is_instance_valid(first) and commander._combo_trail.plain_cuts, "Lưu Vân takes them away again")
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
	var seen := {"glint": -1.0, "slam": -1.0, "sound": false}
	await _swing(commander, LAST, func() -> void:
		if seen.glint < 0.0 and fx._glint.is_playing():
			seen.glint = fx.player.current_animation_position
		if seen.slam < 0.0 and _slam_of(fx) != null:
			seen.slam = fx.player.current_animation_position
			seen.sound = fx._slam_audio.playing)
	assert_true(seen.glint >= 0.0 and seen.glint < 0.12, "Something gathers as the sword goes up (%.2f s into the clip)" % seen.glint)
	assert_true(absf(seen.slam - _floor_time) < 0.06, "The slam starts as the blade meets the ground (%.2f s, the ground at %.2f)" % [seen.slam, _floor_time])
	assert_true(seen.sound, "and is heard then")
	var slam := _slam_of(fx)
	assert_true(slam != null and slam.get_script().get_global_name() == SLAMS[sword], "It is a %s" % SLAMS[sword])
	var stood := slam.global_transform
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
	var spray := func() -> int: return fx._sprays.filter(func(each: SwordSpray) -> bool: return each.is_playing()).size()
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


func test_hits_like_the_plain_sword(sword: StringName) -> void:
	var seen: Array[Array] = []
	for held: StringName in [&"sword_base", sword]:
		var commander := await _commander(held)
		commander.aim_dir = Vector3.FORWARD
		var queries: Array[String] = []
		HitboxQuery.observer = func(tag: StringName, shapes: Array, xform: Transform3D, _mask: int = 0) -> void:
			if tag == &"frost_nova" or tag == &"thunder_bolts":
				return
			for shape: Shape3D in shapes:
				queries.append("%s %s" % [shape.get_debug_mesh().get_aabb().size.snappedf(0.01), xform.basis.z.snappedf(0.01)])
		await _swing(commander, LAST)
		await get_tree().create_timer(0.3).timeout
		HitboxQuery.observer = Callable()
		seen.append(queries)
		commander.free()
	assert_true(not seen[0].is_empty() and seen[0] == seen[1], "The blade of the last blow hits the same area as the plain sword's, once")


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


func test_thunder_ring() -> void:
	var strike := (load("res://art/vfx/thunder_sword/thunder_strike.tscn") as PackedScene).instantiate() as ThunderStrike
	add_child(strike)
	var ahead: Vector3 = SwordFx.DATA.get_meta(&"floor_point")
	strike.launch(Vector3(0, 0, -ahead.z * 0.6), Vector3.FORWARD, 0.0, 1.0)
	assert_true(strike.global_position.length() < 0.01, "The ring of lightning lies round the commander")
	var feet := strike.feet()
	var gaps: Array[float] = []
	for i in feet.size():
		gaps.append(rad_to_deg(feet[i].angle_to(feet[(i + 1) % feet.size()])))
	assert_true(feet.size() == 8 and gaps.all(func(gap: float) -> bool: return absf(gap - 45.0) < 0.5), "Eight columns, 45 degrees apart, where nobody says where they strike")
	strike.places = PackedVector3Array([Vector3(3, 0, 1), Vector3(-2, 0, -4)])
	strike.launch(Vector3(0, 0, -ahead.z * 0.6), Vector3.FORWARD, 5.0, 1.0)
	var stand := strike.feet()
	assert_true(stand.size() == 2 and (strike.global_transform * stand[0]).distance_to(Vector3(3, 0, 1)) < 0.01 and (strike.global_transform * stand[1]).distance_to(Vector3(-2, 0, -4)) < 0.01,
			"else they stand where the bolts hurt")
	strike.free()


## An enemy the ice sword slows wears the ice, and is rid of it when the slow ends or it dies.
func test_ice_cover() -> void:
	var manager := WeaponFxManager.new()
	add_child(manager)
	var enemy := _dummy(Vector3(4, 0, 0))
	enemy.apply_slow(0.2, 3.0)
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
	assert_true(nova.block_count() == 2 and nova._waves.is_empty() and not nova.is_physics_processing(), "Each frozen enemy stands in a block of ice")
	commander._slam_ground(20.0)
	nova.tick(FrostNova.SPREAD_TIME)
	assert_true(is_equal_approx(near.frozen_timer, time) and nova.block_count() == 2, "A second blow right after does not freeze them for longer (stun cool-down)")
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
	var box: AABB = block._ice.global_transform * block._ice.mesh.get_aabb()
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


func test_bolts_strike() -> void:
	var commander := await _commander(&"chain_lightning")
	commander._attack_strike_dir = Vector3.FORWARD
	var area: float = THUNDER.get_param(&"bolt_area")
	var close := _dummy(Vector3(0, 0, -area * ThunderBolts.RING))
	var beside := _dummy(close.position + Vector3(0.9, 0, 0))
	var outside := _dummy(Vector3(area + 3.0, 0, 0))
	await _settle()
	var hits: Array[DamageInfo] = []
	for enemy: Enemy in [close, beside]:
		enemy.health.damaged.connect(func(_amount: int, info: DamageInfo) -> void: hits.append(info))
	var raw: float = commander._get_sword_raw_damage()
	commander._slam_ground(raw)
	var bolts := commander._thunder_bolts as ThunderBolts
	bolts.set_physics_process(false)
	bolts.tick(ThunderBolts.LAND_TIME * 0.5)
	assert_true(_lost(close) == 0, "Nothing hurts before the bolts are down")
	bolts.tick(ThunderBolts.LAND_TIME)
	var one := raw * THUNDER.get_param(&"bolt_damage_pct")
	assert_true(absf(_lost(close) - one) <= 1.0 and absf(_lost(beside) - one) <= 1.0, "Each enemy a bolt touches takes %d%% of the sword's damage once (%d and %d of %d)" % [roundi(THUNDER.get_param(&"bolt_damage_pct") * 100.0), _lost(close), _lost(beside), raw])
	assert_true(_lost(outside) == 0, "One outside the ring takes none")
	assert_true(hits.size() == 2 and hits.all(func(info: DamageInfo) -> bool: return info.is_weapon_effect and info.is_area and info.is_from_commander() and info.poise_damage == 0), "They are the weapon's own effect: no stagger, no chain")
	bolts.tick(ThunderBolts.LAND_TIME)
	assert_true(hits.size() == 2 and bolts._due.is_empty(), "and strike once")
	for enemy: Enemy in [close, beside, outside]:
		enemy.free()
	commander.free()


func test_bolts_seek_enemies() -> void:
	var commander := await _commander(&"chain_lightning")
	commander._attack_strike_dir = Vector3.FORWARD
	var area: float = THUNDER.get_param(&"bolt_area")
	var ring := area * ThunderBolts.RING
	var off := _dummy(Vector3(1.1, 0, -ring))
	await _settle()
	var middle := commander.global_position
	commander._slam_ground(20.0)
	var strike := _slam_of(commander._sword_fx) as ThunderStrike
	var places := strike.places
	assert_true(places.size() == roundi(THUNDER.get_param(&"bolt_count")) and places.size() >= 7, "%d bolts come down" % places.size())
	var on_it := Array(places).filter(func(place: Vector3) -> bool: return Vector2(place.x - off.position.x, place.z - off.position.z).length() < 0.01)
	assert_true(on_it.size() == 1, "One of them, and only one, turns aside onto an enemy near its place")
	assert_true(Array(places).all(func(place: Vector3) -> bool: return Vector2(place.x - middle.x, place.z - middle.z).length() < area + 0.5), "All of them strike within %.0f m" % area)
	var others := Array(places).filter(func(place: Vector3) -> bool: return absf(Vector2(place.x - middle.x, place.z - middle.z).length() - ring) < 0.05)
	assert_true(others.size() == places.size() - 1, "and the rest keep to the ring")
	off.free()
	commander.free()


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
			if info.is_weapon_effect and not info.is_area:
				chains.all += 1)
	var opened: Array[int] = []
	for i in 2:
		chains.all = 0
		await _swing(commander, 3)
		opened.append(chains.all)
	assert_true(opened[0] > 0 and opened[0] <= roundi(THUNDER.get_param(&"chain_max_targets")), "A swing that hits two enemies opens one chain (%d hits of lightning)" % opened[0])
	assert_true(opened[1] == opened[0], "and so does the next one right after it, without waiting (%d)" % opened[1])
	assert_true(commander.can_start_weapon_chain(), "The skills' cool-down is left alone")
	var hit := DamageInfo.outgoing(10.0, 1.0, Enums.DamageType.PHYSICAL, commander)
	chains.all = 0
	commander.on_weapon_hit(struck, hit)
	var first: int = chains.all
	commander.on_weapon_hit(struck, hit)
	assert_true(first > 0 and chains.all == first and not commander.can_start_weapon_chain(), "A skill's hit opens one and then waits, as before (%d)" % first)
	for enemy: Enemy in [struck, also, behind]:
		enemy.free()
	commander.free()
	run_state.free()


func test_only_their_last_blows() -> void:
	for sword in SWORDS:
		var commander := await _commander(sword)
		await _swing(commander, 3)
		assert_true(commander._frost_nova == null and commander._thunder_bolts == null, "%s: the lighter swings neither freeze nor call bolts" % sword)
		await _swing(commander, LAST)
		assert_true((commander._frost_nova != null) == (sword == &"frost") and (commander._thunder_bolts != null) == (sword == &"chain_lightning"), "%s: its last blow does its own thing only" % sword)
		commander.free()
