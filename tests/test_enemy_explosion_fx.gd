extends Node3D

## Integration and visual verification runner for the EnemyExplosion VFX system:
## - signal placement and independence from Enemy nodes
## - Suicide Squad and Captain real detonation hooks, synchronous Model hiding and preserved lifetimes
## - cancellation/culling emitting no explosion event and manager emitting no extra shake/telegraph
## - fallback height without Bomb and world-space lookup under rotated/scaled parents
## - 1.0 s lifetime, pool reset/reuse, run_started cleanup, parent teardown
## - TimeManager speed (x1/x2/x3) and pause freeze with active embers
## - ParticleBudget denial and same-frame accounting
## - palette hex fidelity, shader rules, shadow-off quads, immutable shared material
## - three-lobe geometry, centroid bias, bounds and dual camera readability
## - reduce_flash accessibility toggle without hue change or duplicate spawn

const MANAGER_SCENE: PackedScene = preload("res://art/vfx/enemy_explosion_fx_manager.tscn")
const EFFECT_SCENE_PROBE: PackedScene = preload("res://art/vfx/enemy_explosion.tscn")

## Timing scale of the production effect against the 1 s timeline these checks were written for.
var _t := 1.0
const EXPLOSION_MAT: ShaderMaterial = preload("res://art/materials/enemy_explosion.tres")
const EMBER_MAT: StandardMaterial3D = preload("res://art/materials/enemy_explosion_ember.tres")
const ENEMY_BASE_SCENE: PackedScene = preload("res://entities/enemy/enemy.tscn")
const SQUAD_SCENE: PackedScene = preload("res://entities/enemy/suicide_squad.tscn")
const CAPTAIN_SCENE: PackedScene = preload("res://entities/enemy/captain.tscn")
const BARRICADE_SCENE: PackedScene = preload("res://entities/tower/cannon.tscn")
const POOL_SCENE: PackedScene = preload("res://entities/projectile/projectile_pool.tscn")

@export var quit_when_done: bool = DisplayServer.get_name() == "headless"

var passes: int = 0
var fails: int = 0

var _fx: EnemyExplosionFxManager
var _cam: Camera3D
var _low_cam_active: bool = false
var _saved_budget: int = 1500
var _saved_reduce_flash: bool = false


func _ready() -> void:
	print("\n[enemy explosion fx] start")
	var probe_fx := EFFECT_SCENE_PROBE.instantiate() as EnemyExplosion
	_t = probe_fx.total_lifetime
	probe_fx.free()
	_saved_budget = ParticleBudget.limit
	_saved_reduce_flash = GameState.get_setting(&"reduce_flash", false) == true
	_make_world()
	add_child(POOL_SCENE.instantiate())
	_fx = MANAGER_SCENE.instantiate() as EnemyExplosionFxManager
	add_child(_fx)
	EventBus.state_changed.emit(&"COMBAT", GameState.wave_state)
	await _frames(2)

	await test_signal_placement_and_independence()
	await test_actual_squad_hook()
	await test_actual_captain_hook()
	await test_cancellation_and_no_extra_requests()
	await test_fallback_and_nested_bomb()
	await test_lifetime_and_cleanup()
	await test_pause_and_speed()
	await test_particle_budget()
	await test_pool_reuse_and_run_cleanup()
	await test_palette_and_shader_rules()
	await test_geometry_and_bounds()
	await test_reduce_flash_accessibility()

	_restore_globals()
	print("[enemy explosion fx] done: %d passed, %d failed" % [passes, fails])
	if quit_when_done:
		get_tree().quit(0 if fails == 0 else 1)
		return
	_run_demo()


func _restore_globals() -> void:
	ParticleBudget.limit = _saved_budget
	EventBus.settings_changed.emit(&"settings", &"reduce_flash", _saved_reduce_flash)
	TimeManager.reset()


func assert_true(cond: bool, test_name: String) -> void:
	if cond:
		passes += 1
		print("  [PASS] %s" % test_name)
	else:
		fails += 1
		printerr("  [FAIL] %s" % test_name)


#region Tests
func test_signal_placement_and_independence() -> void:
	_fx.clear()
	var origin := Vector3(2.0, 1.2, -3.0)
	var center := Vector3(2.0, 0.0, -3.0)
	EventBus.enemy_exploded.emit(origin, 3.0, center)
	var active := _fx.get_active_effects()
	assert_true(_fx.get_active_count() == 1 and active.size() == 1, "signal spawns one active explosion")
	if active.size() == 1:
		var fx := active[0]
		assert_true(fx.global_position.distance_to(origin) < 0.001, "explosion root sits at captured origin")
		assert_true(fx.elapsed < 0.05, "explosion starts near age zero")
		var flash := fx.get_node_or_null(^"Flash") as MeshInstance3D
		assert_true(flash != null and flash.visible and float(ShaderParams.get_param(flash, &"fx_state").x) > 0.5,
			"flash quad is visible immediately at t=0")
	_fx.clear()
	await _frames(1)


func test_actual_squad_hook() -> void:
	_fx.clear()
	var barricade := _tower(BARRICADE_SCENE, Vector3(0.0, 0.0, 0.0))
	var squad := _unit(SQUAD_SCENE, Vector3(0.8, 0.0, 0.0), "SquadHook")
	await _physics_frames(2)

	var events: Array[Dictionary] = []
	var cb := func(pos: Vector3, radius: float, center: Vector3) -> void:
		var model := squad.get_node_or_null(^"Model") as Node3D if is_instance_valid(squad) else null
		events.append({
			"pos": pos,
			"radius": radius,
			"center": center,
			"model_hidden": model != null and not model.visible,
		})
	EventBus.enemy_exploded.connect(cb)

	squad.current_target = barricade
	squad.change_state(Enums.EnemyState.ATTACK)
	squad._update_state(0.016)
	assert_true(squad.is_fuse_lit(), "squad lights its fuse on contact")

	squad._physics_process(squad.data.explode_windup * 0.5)
	assert_true(events.is_empty(), "no explosion event during windup")

	var model := squad.get_node_or_null(^"Model") as Node3D
	var bomb := model.find_child("Bomb", true, false) as Node3D if model != null else null
	var expected_pos := bomb.global_position if bomb != null else Vector3.INF
	var expected_center := squad.global_position
	var expected_radius := squad.data.explode_radius

	squad._physics_process(squad.data.explode_windup)
	EventBus.enemy_exploded.disconnect(cb)

	assert_true(events.size() == 1, "squad emits exactly one enemy_exploded event")
	if events.size() == 1:
		var ev := events[0]
		assert_true(bomb != null and (ev.pos as Vector3).distance_to(expected_pos) < 0.01,
			"squad explosion origin matches nested Bomb.global_position")
		assert_true(is_equal_approx(float(ev.radius), expected_radius), "squad explosion radius matches EnemyData")
		assert_true((ev.center as Vector3).is_equal_approx(expected_center),
			"squad damage_center matches unit global_position")
		assert_true(ev.model_hidden, "squad Model is hidden synchronously when event fires")
	assert_true(squad.self_destructed and squad.is_dead, "squad self-destruct flags preserved")

	await _frames(3)
	assert_true(not is_instance_valid(squad), "squad frees itself after deferred deletion")
	assert_true(_fx.get_active_count() == 1, "explosion effect survives independently after squad deletion")

	barricade.free()
	_fx.clear()
	await _frames(1)


func test_actual_captain_hook() -> void:
	_fx.clear()
	var barricade := _tower(BARRICADE_SCENE, Vector3(0.0, 0.0, 0.0))
	var captain := _unit(CAPTAIN_SCENE, Vector3(1.0, 0.0, 0.0), "CaptainHook")
	await _physics_frames(2)

	var events: Array[Dictionary] = []
	var blast_done_count := [0]
	var cb := func(pos: Vector3, radius: float, center: Vector3) -> void:
		var model := captain.get_node_or_null(^"Model") as Node3D if is_instance_valid(captain) else null
		var bomb := model.find_child("Bomb", true, false) as Node3D if model != null else null
		events.append({
			"pos": pos,
			"radius": radius,
			"center": center,
			"sampled_bomb": bomb.global_position if bomb != null else Vector3.INF,
			"model_hidden": model != null and not model.visible,
		})
	EventBus.enemy_exploded.connect(cb)
	captain.blast_done.connect(func() -> void: blast_done_count[0] += 1)

	var expected_center := captain.global_position
	var expected_min_height := captain.explosion_min_height
	var expected_radius := captain.data.explode_radius
	var windup := captain.data.explode_windup
	captain.take_damage(DamageInfo.new(captain.health.max_hp, Enums.DamageType.PHYSICAL))

	assert_true(captain.is_dead and captain.blast_pending, "killed captain enters blast_pending windup")
	var model := captain.get_node_or_null(^"Model") as Node3D
	var model_ctrl := model.get_child(0) if model != null and model.get_child_count() > 0 else null
	assert_true(model_ctrl != null and model_ctrl.has_method(&"is_fuse_lit") and model_ctrl.call(&"is_fuse_lit") == true,
		"killed captain lights red bomb fuse during windup")

	await TimeManager.wait_game(windup + 0.2)
	EventBus.enemy_exploded.disconnect(cb)

	assert_true(events.size() == 1, "captain emits exactly one enemy_exploded after windup")
	if events.size() == 1:
		var ev := events[0]
		var cpos: Vector3 = ev.pos
		var cbomb: Vector3 = ev.sampled_bomb
		assert_true(Vector2(cpos.x, cpos.z).distance_to(Vector2(cbomb.x, cbomb.z)) < 0.01,
			"captain explosion origin keeps the Bomb XZ sampled at detonation")
		assert_true(cpos.y >= expected_center.y + expected_min_height - 0.001,
			"captain explosion origin is at least explosion_min_height above the unit")
		assert_true(is_equal_approx(float(ev.radius), expected_radius), "captain explosion radius matches EnemyData")
		assert_true((ev.center as Vector3).is_equal_approx(expected_center),
			"captain damage_center matches unit global_position")
		assert_true(ev.model_hidden, "captain Model is hidden synchronously when event fires")
	assert_true(blast_done_count[0] == 1, "captain local blast_done still fires")
	assert_true(not is_instance_valid(captain) or not captain.blast_pending, "captain blast_pending clears")

	await TimeManager.wait_game(1.6)
	barricade.free()
	_fx.clear()
	await _frames(1)


func test_cancellation_and_no_extra_requests() -> void:
	_fx.clear()
	var barricade := _tower(BARRICADE_SCENE, Vector3(0.0, 0.0, 0.0))
	var exploded_count := [0]
	var shake_count := [0]
	var telegraph_count := [0]

	var on_exploded := func(_p: Vector3, _r: float, _c: Vector3) -> void: exploded_count[0] += 1
	var on_shake := func(_i: float, _s: StringName) -> void: shake_count[0] += 1
	var on_telegraph := func(_k: StringName, _p: Vector3, _r: float, _d: float) -> void: telegraph_count[0] += 1

	EventBus.enemy_exploded.connect(on_exploded)
	EventBus.screen_shake_requested.connect(on_shake)
	EventBus.telegraph_started.connect(on_telegraph)

	# Squad killed during fuse emits no explosion event.
	var squad := _unit(SQUAD_SCENE, Vector3(0.8, 0.0, 0.0), "KilledSquad")
	await _physics_frames(2)
	squad.current_target = barricade
	squad.change_state(Enums.EnemyState.ATTACK)
	squad._update_state(0.016)
	squad.take_damage(DamageInfo.new(squad.health.max_hp, Enums.DamageType.PHYSICAL))
	await TimeManager.wait_game(squad.data.explode_windup + 0.15)
	assert_true(exploded_count[0] == 0, "squad killed during fuse emits no enemy_exploded")

	# Culled Captain emits no explosion event.
	var culled_cap := _unit(CAPTAIN_SCENE, Vector3(1.0, 0.0, 0.5), "CulledCap")
	await _physics_frames(2)
	var windup := culled_cap.data.explode_windup
	culled_cap.cull(&"HARD_CAP")
	await TimeManager.wait_game(windup + 0.15)
	assert_true(exploded_count[0] == 0, "culled captain emits no enemy_exploded")

	# Freed Captain before timeout emits no explosion event.
	var freed_cap := _unit(CAPTAIN_SCENE, Vector3(1.0, 0.0, -0.5), "FreedCap")
	await _physics_frames(2)
	freed_cap.take_damage(DamageInfo.new(freed_cap.health.max_hp, Enums.DamageType.PHYSICAL))
	freed_cap.free()
	await TimeManager.wait_game(windup + 0.15)
	assert_true(exploded_count[0] == 0, "captain freed before timeout emits no enemy_exploded")

	# Direct manager reaction emits no extra shake or telegraph request.
	shake_count[0] = 0
	telegraph_count[0] = 0
	EventBus.enemy_exploded.emit(Vector3(0.0, 1.2, 0.0), 3.0, Vector3.ZERO)
	await _frames(2)
	assert_true(shake_count[0] == 0 and telegraph_count[0] == 0,
		"explosion manager never emits extra screen_shake or telegraph_started")

	EventBus.enemy_exploded.disconnect(on_exploded)
	EventBus.screen_shake_requested.disconnect(on_shake)
	EventBus.telegraph_started.disconnect(on_telegraph)
	barricade.free()
	_fx.clear()
	await _frames(1)


func test_fallback_and_nested_bomb() -> void:
	_fx.clear()
	var squad_data := load("res://data/enemies/suicide_squad.tres") as EnemyData
	var captured: Array[Vector3] = []
	var cb := func(pos: Vector3, _r: float, _c: Vector3) -> void: captured.append(pos)
	EventBus.enemy_exploded.connect(cb)

	# Synthetic Model without Bomb uses exported fallback height.
	var no_bomb := ENEMY_BASE_SCENE.instantiate() as Enemy
	no_bomb.data = squad_data
	no_bomb.position = Vector3(3.0, 0.0, -2.0)
	add_child(no_bomb)
	no_bomb.set_physics_process(false)
	await _physics_frames(2)
	no_bomb.detonate()
	assert_true(captured.size() == 1 and captured[0].is_equal_approx(no_bomb.global_position + Vector3.UP * no_bomb.explosion_fallback_height),
		"missing Bomb falls back to global_position + UP * explosion_fallback_height")
	no_bomb.free()

	# Nested Bomb under rotated/scaled parents uses actual world position, not local translation.
	captured.clear()
	var nested := ENEMY_BASE_SCENE.instantiate() as Enemy
	nested.data = squad_data
	nested.position = Vector3(-4.0, 0.0, 1.5)
	add_child(nested)
	nested.set_physics_process(false)
	var rig := Node3D.new()
	rig.rotation_degrees = Vector3(15.0, 60.0, -10.0)
	rig.scale = Vector3(0.75, 0.75, 0.75)
	nested.get_node(^"Model").add_child(rig)
	var bomb := Node3D.new()
	bomb.name = "Bomb"
	bomb.position = Vector3(0.1, 1.4, -0.45)
	rig.add_child(bomb)
	await _physics_frames(2)
	var expected_world := bomb.global_position
	nested.detonate()
	assert_true(captured.size() == 1 and captured[0].distance_to(expected_world) < 0.001
		and not captured[0].is_equal_approx(bomb.position),
		"nested Bomb under rotated/scaled parents reports world position, not local translation")
	nested.free()

	EventBus.enemy_exploded.disconnect(cb)
	_fx.clear()
	await _frames(1)


func test_lifetime_and_cleanup() -> void:
	_fx.clear()
	var pool_total := _fx.full_pool_size + _fx.reduced_pool_size
	EventBus.enemy_exploded.emit(Vector3(0.0, 1.2, 0.0), 3.0, Vector3.ZERO)
	await TimeManager.wait_game(0.18 * _t)
	var active := _fx.get_active_effects()
	assert_true(active.size() == 1, "effect is active at the lobe peak")
	if active.size() == 1:
		var fx := active[0]
		var lobes_visible := (fx.get_node(^"LobeA") as MeshInstance3D).visible \
			and (fx.get_node(^"LobeB") as MeshInstance3D).visible \
			and (fx.get_node(^"LobeC") as MeshInstance3D).visible
		assert_true(lobes_visible, "all three main lobes are visible at the lobe peak")

	await TimeManager.wait_game(0.52 * _t)
	active = _fx.get_active_effects()
	assert_true(active.size() == 1, "effect still active at ~0.70 game seconds")
	if active.size() == 1:
		var fx := active[0]
		var flash := fx.get_node(^"Flash") as MeshInstance3D
		var lobe_a := fx.get_node(^"LobeA") as MeshInstance3D
		var cool_val := float(ShaderParams.get_param(lobe_a, &"fx_state").y)
		var fade_val := float(ShaderParams.get_param(lobe_a, &"fx_state").x)
		assert_true(not flash.visible and cool_val > 0.7 and fade_val <= 0.085,
			"at ~0.70 s flash is gone and lobes are faint cooling ash")
		assert_true(_fx.active_particles() == 8, "embers remain accounted at ~0.70 s")

	await TimeManager.wait_game(0.35 * _t)
	await _frames(2)
	assert_true(_fx.get_active_count() == 0, "active count is zero after the full lifetime")
	assert_true(_fx.active_particles() == 0, "particle count is zero after the full lifetime")
	assert_true(_fx.get_child_count() >= 1 and _fx.get_child_count() <= pool_total, "pooled instances stay allocated within the cap without leaks")
	var all_hidden := true
	for child in _fx.get_children():
		var ex := child as EnemyExplosion
		if ex == null or ex.visible or ex.is_playing():
			all_hidden = false
	assert_true(all_hidden, "all pooled slots return to hidden idle state")


func test_pause_and_speed() -> void:
	_fx.clear()
	TimeManager.set_time_scale(1)
	EventBus.enemy_exploded.emit(Vector3(0.0, 1.2, 0.0), 3.0, Vector3.ZERO)
	await TimeManager.wait_real(0.2)
	var fx := _fx.get_active_effects()[0] if _fx.get_active_count() == 1 else null
	assert_true(fx != null and fx.elapsed > 0.14 and fx.elapsed < 0.27, "x1 elapsed tracks ~0.2 s in 0.2 s real")
	_fx.clear()

	# x2 speed + pause while embers are active.
	TimeManager.set_time_scale(2)
	EventBus.enemy_exploded.emit(Vector3(0.0, 1.2, 0.0), 3.0, Vector3.ZERO)
	await TimeManager.wait_real(0.15)
	fx = _fx.get_active_effects()[0] if _fx.get_active_count() == 1 else null
	assert_true(fx != null and fx.elapsed > 0.22 and fx.elapsed < 0.38, "x2 elapsed tracks ~0.3 s in 0.15 s real")
	assert_true(_fx.active_particles() == 8, "embers are active before pause test")

	TimeManager.request_pause(TimeManager.REASON_USER)
	var held_age := fx.elapsed if fx != null else -1.0
	var lobe_a := fx.get_node(^"LobeA") as MeshInstance3D if fx != null else null
	var held_state: Vector4 = ShaderParams.get_param(lobe_a, &"fx_state") if lobe_a != null else Vector4.ZERO
	var held_xform := lobe_a.global_transform if lobe_a != null else Transform3D.IDENTITY
	await TimeManager.wait_real(0.2)
	assert_true(fx != null and is_equal_approx(fx.elapsed, held_age), "elapsed freezes during pause")
	assert_true(lobe_a != null and (ShaderParams.get_param(lobe_a, &"fx_state") as Vector4).is_equal_approx(held_state)
		and lobe_a.global_transform.is_equal_approx(held_xform),
		"shader state and mesh transforms hold during pause")

	TimeManager.release_pause(TimeManager.REASON_USER)
	TimeManager.set_time_scale(1)
	await TimeManager.wait_game(_t - held_age + 0.1)
	await _frames(2)
	assert_true(_fx.get_active_count() == 0 and _fx.active_particles() == 0,
		"resuming after pause completes remaining lifetime cleanly")

	# x3 speed check.
	TimeManager.set_time_scale(3)
	EventBus.enemy_exploded.emit(Vector3(0.0, 1.2, 0.0), 3.0, Vector3.ZERO)
	await TimeManager.wait_real(0.1)
	fx = _fx.get_active_effects()[0] if _fx.get_active_count() == 1 else null
	assert_true(fx != null and fx.elapsed > 0.22 and fx.elapsed < 0.38, "x3 elapsed tracks ~0.3 s in 0.1 s real")
	TimeManager.set_time_scale(1)
	_fx.clear()
	await _frames(1)


func test_particle_budget() -> void:
	_fx.clear()
	ParticleBudget.limit = 0
	EventBus.enemy_exploded.emit(Vector3(0.0, 1.2, 0.0), 3.0, Vector3.ZERO)
	await TimeManager.wait_game(0.12 * _t)
	assert_true(_fx.get_active_count() == 1, "limit=0 still plays flash and lobes")
	assert_true(_fx.active_particles() == 0, "limit=0 denies secondary ember burst")
	await TimeManager.wait_game(0.10 * _t)
	assert_true(_fx.active_particles() == 0, "denied ember burst stays skipped permanently")
	_fx.clear()

	ParticleBudget.limit = maxi(_saved_budget, 16)
	EventBus.enemy_exploded.emit(Vector3(0.0, 1.2, 0.0), 3.0, Vector3.ZERO)
	await TimeManager.wait_game(0.12 * _t)
	assert_true(_fx.active_particles() == 8, "restoring budget allows 8-particle ember burst")
	_fx.clear()

	# Same-frame accounting: limit=8 with two simultaneous bursts allows at most 1 burst.
	ParticleBudget.limit = 8
	EventBus.enemy_exploded.emit(Vector3(-2.0, 1.2, 0.0), 3.0, Vector3(-2.0, 0.0, 0.0))
	EventBus.enemy_exploded.emit(Vector3(2.0, 1.2, 0.0), 3.0, Vector3(2.0, 0.0, 0.0))
	await TimeManager.wait_game(0.12 * _t)
	assert_true(_fx.get_active_count() == 2 and _fx.active_particles() == 8,
		"same-frame accounting limits simultaneous bursts to budget=8")
	await TimeManager.wait_game(0.95 * _t)
	await _frames(2)
	assert_true(_fx.active_particles() == 0, "particle count returns to zero after expiry")
	ParticleBudget.limit = _saved_budget


func test_pool_reuse_and_run_cleanup() -> void:
	_fx.clear()
	ParticleBudget.limit = maxi(_saved_budget, 500)
	var pool_cap := _fx.full_pool_size + _fx.reduced_pool_size
	for i in pool_cap + 3:
		EventBus.enemy_exploded.emit(Vector3(float(i) * 0.5, 1.2, 0.0), 3.0, Vector3(float(i) * 0.5, 0.0, 0.0))
	await TimeManager.wait_game(0.10 * _t)
	assert_true(_fx.get_active_count() == pool_cap, "pool count stays bounded at the full + reduced pool sizes")
	assert_true(_fx.get_child_count() == pool_cap, "no extra pool nodes allocated beyond cap")

	var recycle_pos := Vector3(42.0, 1.2, -17.0)
	EventBus.enemy_exploded.emit(recycle_pos, 3.0, Vector3(42.0, 0.0, -17.0))
	var found_recycled := false
	for fx in _fx.get_active_effects():
		if fx.global_position.is_equal_approx(recycle_pos) and fx.elapsed < 0.02 and fx.active_particles() == 0:
			found_recycled = true
			break
	assert_true(found_recycled, "recycled reduced slot resets age, origin and old particle state")

	EventBus.run_started.emit()
	await _frames(2)
	assert_true(_fx.get_active_count() == 0 and _fx.active_particles() == 0,
		"run_started clears all active effects and particles")

	# Manager freed leaves no independent VFX nodes behind.
	var holder := Node3D.new()
	add_child(holder)
	var temp_mgr := MANAGER_SCENE.instantiate() as EnemyExplosionFxManager
	holder.add_child(temp_mgr)
	await _frames(1)
	EventBus.enemy_exploded.emit(Vector3(0.0, 1.2, 0.0), 3.0, Vector3.ZERO)
	await _frames(1)
	var first_fx := temp_mgr.get_active_effects()[0] if temp_mgr.get_active_count() > 0 else null
	temp_mgr.free()
	assert_true(first_fx == null or not is_instance_valid(first_fx), "freeing manager leaves no leaked VFX nodes")
	assert_true(holder.get_child_count() == 0, "holder has no orphan explosion children")
	holder.free()
	ParticleBudget.limit = _saved_budget


func test_palette_and_shader_rules() -> void:
	var expected := {
		&"core_color": Color("#FFFBE6"),
		&"body_color": Color("#FFE89A"),
		&"rim_color": Color("#FFD34D"),
		&"halo_color": Color("#FFB02E"),
		&"ash_color": Color("#B7AA8A"),
	}
	var colors_ok := true
	var danger_red := Color("#FF2D2D")
	for key in expected:
		var val := EXPLOSION_MAT.get_shader_parameter(key) as Color
		colors_ok = colors_ok and val.is_equal_approx(expected[key]) and not val.is_equal_approx(danger_red)
	assert_true(colors_ok, "explosion material uniforms match approved hex palette with no danger red")

	var probe := (MANAGER_SCENE.instantiate() as EnemyExplosionFxManager)
	add_child(probe)
	var fx := EFFECT_SCENE_PROBE.instantiate() as EnemyExplosion
	probe.add_child(fx)
	var amber := Color("#FFB02E")
	var ember_ok := fx != null and fx.ember_color_start.to_html(false) == amber.to_html(false) \
		and fx.ember_color_end.to_html(false) == amber.to_html(false) \
		and is_equal_approx(fx.ember_color_end.a, 0.0)
	assert_true(ember_ok, "exported ember gradient endpoints match approved amber #FFB02E fading to zero alpha")
	assert_true(EMBER_MAT.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED
		and EMBER_MAT.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA
		and EMBER_MAT.vertex_color_use_as_albedo
		and EMBER_MAT.albedo_color.is_equal_approx(Color.WHITE),
		"ember material is unshaded alpha with vertex color and neutral white albedo")

	var shadows_off := true
	if fx != null:
		for node_name in [&"Flash", &"LobeA", &"LobeB", &"LobeC", &"PuffA", &"PuffB"]:
			var m := fx.get_node_or_null(NodePath(node_name)) as MeshInstance3D
			shadows_off = shadows_off and m != null and m.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	assert_true(shadows_off, "all six explosion quad meshes disable shadow casting")
	probe.free()

	var code := EXPLOSION_MAT.shader.code
	assert_true(code.contains("blend_premul_alpha"), "explosion shader uses premultiplied alpha")
	assert_true(not code.contains("TIME"), "explosion shader does not reference shader TIME")
	assert_true(not code.contains("depth_test_disabled"), "explosion shader keeps depth test enabled")

	assert_true(not code.contains("instance uniform"), "explosion shader declares no instance uniforms (Web build)")

	_fx.clear()
	var before_core := EXPLOSION_MAT.get_shader_parameter(&"core_color") as Color
	EventBus.enemy_exploded.emit(Vector3(-1.0, 1.2, 0.0), 3.0, Vector3(-1.0, 0.0, 0.0))
	EventBus.enemy_exploded.emit(Vector3(1.0, 1.2, 0.0), 3.0, Vector3(1.0, 0.0, 0.0))
	await TimeManager.wait_game(0.2)
	var both := _fx.get_active_effects()
	if both.size() == 2:
		var bounds_a := ShaderParams.get_param(both[0].get_node(^"LobeA") as MeshInstance3D, &"fx_bounds") as Vector4
		var bounds_b := ShaderParams.get_param(both[1].get_node(^"LobeA") as MeshInstance3D, &"fx_bounds") as Vector4
		assert_true(not is_equal_approx(bounds_a.x, bounds_b.x),
			"two live explosions hold different bounds at once (per-mesh material copy)")
	else:
		assert_true(false, "two overlapping explosions are active for the per-mesh check")
	var after_core := EXPLOSION_MAT.get_shader_parameter(&"core_color") as Color
	assert_true(before_core.is_equal_approx(after_core), "shared material remains immutable during overlapping playback")
	_fx.clear()
	await _frames(1)


func test_geometry_and_bounds() -> void:
	_fx.clear()
	_set_camera_tactical()
	var origin := Vector3(0.0, 1.2, 0.0)
	var damage_center := Vector3.ZERO
	EventBus.enemy_exploded.emit(origin, 3.0, damage_center)
	await TimeManager.wait_game(0.18 * _t)

	var fx: EnemyExplosion = null
	for candidate in _fx.get_active_effects():
		if candidate.global_position.is_equal_approx(origin):
			fx = candidate
	assert_true(fx != null, "explosion active at peak geometry check")
	if fx == null:
		return

	var la := fx.get_node(^"LobeA") as MeshInstance3D
	var lb := fx.get_node(^"LobeB") as MeshInstance3D
	var lc := fx.get_node(^"LobeC") as MeshInstance3D
	var centroid := (la.global_position + lb.global_position + lc.global_position) / 3.0
	assert_true(fx.global_position.is_equal_approx(origin), "root remains fixed at captured origin")
	assert_true(centroid.distance_to(origin + Vector3.UP * fx.up_bias) < 0.03,
		"main-lobe centroid sits only up_bias above captured origin")

	var dab := la.global_position.distance_to(lb.global_position)
	var dbc := lb.global_position.distance_to(lc.global_position)
	var dca := lc.global_position.distance_to(la.global_position)
	assert_true(dab < fx.lobe_peak_diameter and dbc < fx.lobe_peak_diameter and dca < fx.lobe_peak_diameter
		and dab > 0.35 and dbc > 0.35 and dca > 0.35,
		"three main lobes touch/overlap cleanly without separating far apart")

	var half_vis := fx.lobe_peak_diameter * 0.5
	var top_y := maxf(la.global_position.y, maxf(lb.global_position.y, lc.global_position.y)) + half_vis
	var low_y := minf(la.global_position.y, minf(lb.global_position.y, lc.global_position.y)) - half_vis
	assert_true(low_y >= 0.0 and top_y <= 3.0, "nominal vertical envelope stays between the floor and 3 m")

	var max_xz := 0.0
	for lobe in [la, lb, lc]:
		var xz_dist := Vector2(lobe.global_position.x - damage_center.x, lobe.global_position.z - damage_center.z).length() + half_vis
		max_xz = maxf(max_xz, xz_dist)
	assert_true(max_xz <= 3.0, "lobe envelope stays inside 3 m XZ damage radius")
	assert_true(fx.find_child("Ring", true, false) == null, "no ground Ring node exists in EnemyExplosion")

	# Verify camera-facing readability at both tactical and low camera angles.
	var to_tactical := _cam.global_basis.z.normalized()
	assert_true(la.global_basis.y.normalized().dot(to_tactical) > 0.95,
		"quads face tactical orthogonal camera")

	_set_camera_low()
	await _frames(2)
	var to_low := (_cam.global_position - origin).normalized()
	assert_true(la.global_basis.y.normalized().dot(to_low) > 0.95,
		"quads face low perspective camera cleanly")
	var low_sep := minf(la.global_position.distance_to(lb.global_position), lb.global_position.distance_to(lc.global_position))
	assert_true(low_sep > 0.4, "three-lobe separation remains readable at low camera angle")

	_set_camera_tactical()
	_fx.clear()
	await _frames(1)


func test_reduce_flash_accessibility() -> void:
	_fx.clear()
	EventBus.settings_changed.emit(&"settings", &"reduce_flash", true)
	EventBus.enemy_exploded.emit(Vector3(0.0, 1.2, 0.0), 3.0, Vector3.ZERO)
	var fx := _fx.get_active_effects()[0] if _fx.get_active_count() == 1 else null
	var flash := fx.get_node_or_null(^"Flash") as MeshInstance3D if fx != null else null
	assert_true(fx != null and flash != null and is_equal_approx(float(ShaderParams.get_param(flash, &"fx_state").z), 0.0),
		"reduce_flash sets flicker=0 on active flash and lobes")

	var body_before := EXPLOSION_MAT.get_shader_parameter(&"body_color") as Color
	EventBus.settings_changed.emit(&"settings", &"reduce_flash", false)
	assert_true(_fx.get_active_count() == 1, "toggling reduce_flash does not spawn another effect")
	assert_true(flash != null and is_equal_approx(float(ShaderParams.get_param(flash, &"fx_state").z), 1.0),
		"disabling reduce_flash restores flicker=1 on live effect")
	assert_true(body_before.is_equal_approx(EXPLOSION_MAT.get_shader_parameter(&"body_color") as Color),
		"toggling reduce_flash preserves approved gold palette")

	await TimeManager.wait_game(1.05 * _t)
	await _frames(2)
	assert_true(_fx.get_active_count() == 0, "effect completes normal 1.0 s lifetime after reduce_flash toggle")
#endregion


#region Helpers & Demo
func _unit(scene: PackedScene, pos: Vector3, label: String) -> Enemy:
	var e := scene.instantiate() as Enemy
	e.name = label
	e.position = pos
	# This runner is about the standing fuse, which a Bomber without a skill still has.
	if e.data.skill is BomberSkillData:
		e.data = e.data.duplicate()
		e.data.skill = null
	add_child(e)
	e.set_physics_process(false)
	e.spawn_grace = false
	e.is_in_spawn_zone = false
	return e


func _tower(scene: PackedScene, pos: Vector3) -> Node3D:
	var t := scene.instantiate() as Node3D
	t.position = pos
	add_child(t)
	return t


func _frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame


func _physics_frames(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


func _make_world() -> void:
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.22, 0.25, 0.30)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color.WHITE
	env.environment.ambient_light_energy = 0.55
	add_child(env)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50.0, -30.0, 0.0)
	add_child(sun)

	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(30.0, 30.0)
	ground.mesh = plane
	ground.material_override = preload("res://art/materials/env_grass.tres")
	add_child(ground)

	var wall := MeshInstance3D.new()
	var wall_box := BoxMesh.new()
	wall_box.size = Vector3(0.6, 2.2, 4.0)
	wall.mesh = wall_box
	wall.material_override = preload("res://art/materials/struct_stone.tres")
	wall.position = Vector3(2.2, 1.1, 0.0)
	add_child(wall)

	_cam = Camera3D.new()
	add_child(_cam)
	_set_camera_tactical()
	_cam.current = true


func _set_camera_tactical() -> void:
	_low_cam_active = false
	if _cam == null:
		return
	_cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	_cam.size = 10.0
	_cam.position = Vector3(12.0, 12.0, 12.0)
	_cam.look_at(Vector3(0.0, 0.9, 0.0))


func _set_camera_low() -> void:
	_low_cam_active = true
	if _cam == null:
		return
	_cam.projection = Camera3D.PROJECTION_PERSPECTIVE
	_cam.fov = 50.0
	_cam.position = Vector3(0.0, 1.2, 6.0)
	_cam.look_at(Vector3(0.0, 1.2, 0.0))


func _unhandled_input(event: InputEvent) -> void:
	if quit_when_done:
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_C:
		if _low_cam_active:
			_set_camera_tactical()
		else:
			_set_camera_low()


func _run_demo() -> void:
	_build_demo_ui()
	while is_inside_tree():
		EventBus.enemy_exploded.emit(Vector3(0.0, 1.2, 0.0), 3.0, Vector3.ZERO)
		await TimeManager.wait_game(1.6)


func _build_demo_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var bar := HBoxContainer.new()
	bar.position = Vector2(16.0, 16.0)
	layer.add_child(bar)
	for level in [1, 2, 3]:
		_button(bar, "x%d" % level, func() -> void: TimeManager.set_time_scale(level))
	_button(bar, "Pause / Run", func() -> void:
		if TimeManager.has_pause_reason(TimeManager.REASON_USER):
			TimeManager.release_pause(TimeManager.REASON_USER)
		else:
			TimeManager.request_pause(TimeManager.REASON_USER))
	_button(bar, "Reduce Flash", func() -> void:
		var on: bool = GameState.get_setting(&"reduce_flash", false) != true
		EventBus.settings_changed.emit(&"settings", &"reduce_flash", on))
	_button(bar, "Camera [C]", func() -> void:
		if _low_cam_active:
			_set_camera_tactical()
		else:
			_set_camera_low())


func _button(parent: Control, text: String, on_pressed: Callable) -> void:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.process_mode = Node.PROCESS_MODE_ALWAYS
	button.pressed.connect(on_pressed)
	parent.add_child(button)
#endregion
