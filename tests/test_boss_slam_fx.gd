extends Node3D

## Integration and visual verification runner for the BossSlam VFX system:
## - direct EventBus.boss_slam_impacted placement and independence from Bulwark
## - real single stomp, triple stomp, combo final slam, and blocking-structure hooks
## - non-slam moves (slash/stab/heavy clips), cancellation, and death/missing-tree guards
## - payload resolution, fallbacks, and locked world origin across boss movement
## - 2.5 s timeline phases, continuous pressure front (no hold), and custom total_lifetime scaling
## - TimeManager pause freeze and x1/x2/x3 game clock without double scaling
## - ParticleBudget accounting, permanent denial, <= 32 rock cap, and the 3D ash dust burst
## - lazy 4-slot pool growth, dust-tail/oldest recycle, reduced Q2/rocks omission, and run_started clear
## - shader without instance uniforms, premultiplied alpha, shadow-off, and 8-colour palette fidelity
## - dust particle emitter: one-shot, world space, no instance uniforms, ash colour ramp, pool reuse, R scaling
## - radius scaling (3.0 / 4.5 / 6.6 m) without 1.0 clamp and tactical/low camera billboarding
## - reduce_flash accessibility and <= 3 white flashes per pausable real second window

const MANAGER_SCENE: PackedScene = preload("res://art/vfx/boss_slam_fx_manager.tscn")
const EFFECT_SCENE_PROBE: PackedScene = preload("res://art/vfx/boss_slam.tscn")
const SLAM_MAT: ShaderMaterial = preload("res://art/materials/boss_slam.tres")
const ROCK_MAT: ShaderMaterial = preload("res://art/materials/boss_slam_rock.tres")
const DUST_MAT: ShaderMaterial = preload("res://art/materials/boss_slam_dust.tres")
const BULWARK_SCENE: PackedScene = preload("res://entities/enemy/bulwark.tscn")
const GRUNT_SCENE: PackedScene = preload("res://entities/enemy/grunt.tscn")

const STEP: float = 1.0 / 60.0
const ROCK_COUNT: int = 8
const DUST_COUNT: int = 32

@export var quit_when_done: bool = DisplayServer.get_name() == "headless"

var passes: int = 0
var fails: int = 0

var _t: float = 1.0
var _fx: BossSlamFxManager
var _cam: Camera3D
var _low_cam_active: bool = false
var _saved_budget: int = 1500
var _saved_reduce_flash: bool = false
var _demo_triple_mode: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	print("\n[boss slam fx] start")
	var probe := EFFECT_SCENE_PROBE.instantiate() as BossSlam
	_t = probe.total_lifetime / 2.5
	probe.free()

	_saved_budget = ParticleBudget.limit
	_saved_reduce_flash = GameState.get_setting(&"reduce_flash", false) == true
	_make_world()
	_fx = MANAGER_SCENE.instantiate() as BossSlamFxManager
	add_child(_fx)
	EventBus.state_changed.emit(&"COMBAT", GameState.wave_state)
	await _frames(2)

	await test_direct_event_and_independence()
	await test_real_single_stomp_hook()
	await test_triple_stomp_hook()
	await test_combo_and_non_slam_moves()
	await test_blocking_structure_hook()
	await test_cancellation_and_death_guards()
	await test_payload_resolution_and_rig_independence()
	await test_lifetime_and_phases()
	await test_pause_and_speed()
	await test_particle_budget()
	await test_dust_particles()
	await test_lazy_cap_and_recycle()
	await test_shader_allocation_and_palette()
	await test_geometry_and_scaling()
	await test_reduce_flash_and_rate_limit()

	_restore_globals()
	print("[boss slam fx] done: %d passed, %d failed" % [passes, fails])
	if quit_when_done:
		get_tree().quit(0 if fails == 0 else 1)
		return
	await _run_demo()


func _restore_globals() -> void:
	ParticleBudget.limit = _saved_budget
	EventBus.settings_changed.emit(&"settings", &"reduce_flash", _saved_reduce_flash)
	if TimeManager.has_pause_reason(TimeManager.REASON_USER):
		TimeManager.release_pause(TimeManager.REASON_USER)
	TimeManager.reset()


func assert_true(cond: bool, test_name: String) -> void:
	if cond:
		passes += 1
		print("  [PASS] %s" % test_name)
	else:
		fails += 1
		printerr("  [FAIL] %s" % test_name)


#region Tests
func test_direct_event_and_independence() -> void:
	_fx.clear()
	EventBus.run_started.emit()
	await _frames(1)

	var shake_count := [0]
	var telegraph_count := [0]
	var on_shake := func(_i: float, _s: StringName) -> void: shake_count[0] += 1
	var on_telegraph := func(_k: StringName, _p: Vector3, _r: float, _d: float) -> void: telegraph_count[0] += 1
	EventBus.screen_shake_requested.connect(on_shake)
	EventBus.telegraph_started.connect(on_telegraph)

	var origin := Vector3(2.5, 0.4, -3.5)
	EventBus.boss_slam_impacted.emit(origin, 4.5)
	var active := _fx.get_active_effects()
	assert_true(_fx.get_active_count() == 1 and active.size() == 1, "direct event spawns one active slam")
	if active.size() == 1:
		var fx := active[0]
		assert_true(fx.global_position.distance_to(origin) < 0.001, "slam root sits at captured nonzero centre")
		assert_true(fx.elapsed < 0.05 * _t, "slam starts near age zero")
		var ground := fx.get_node_or_null(^"Ground") as MeshInstance3D
		var st := ShaderParams.get_param(ground, &"fx_state") as Vector4 if ground != null else Vector4.ZERO
		assert_true(ground != null and ground.visible and st.y > 0.5,
			"ground quad is visible immediately at age zero")

	await _frames(2)
	assert_true(shake_count[0] == 0 and telegraph_count[0] == 0,
		"manager emits no extra screen_shake or telegraph_started")

	# Independence when source Bulwark is freed immediately after impact.
	EventBus.screen_shake_requested.disconnect(on_shake)
	EventBus.telegraph_started.disconnect(on_telegraph)
	_fx.clear()
	var bulwark := _make_bulwark()
	await _physics_frames(2)
	bulwark.execute_stomp()
	bulwark.free()
	await _frames(2)
	assert_true(not is_instance_valid(bulwark), "source Bulwark is freed")
	assert_true(_fx.get_active_count() == 1, "slam effect remains active independently after boss is freed")
	_fx.clear()
	await _frames(1)


func test_real_single_stomp_hook() -> void:
	_fx.clear()
	var bulwark := _make_bulwark()
	await _physics_frames(2)

	var events: Array[Dictionary] = []
	var cb := func(pos: Vector3, radius: float) -> void:
		events.append({"pos": pos, "radius": radius})
	EventBus.boss_slam_impacted.connect(cb)

	# Single stomp windup locks centre and emits zero impact events until impact.
	var tower := MockTower.new()
	add_child(tower)
	tower.global_position = bulwark.get_stomp_center()
	bulwark.current_target = tower
	bulwark.current_state = Enums.EnemyState.ATTACK
	bulwark.is_attacking_active = false
	bulwark.attack_windup_timer = 0.0
	bulwark._play_stomp_anim()
	var locked_center := bulwark.get_stomp_center()
	bulwark._update_state(bulwark._get_attack_windup() * 0.5)
	assert_true(events.is_empty(), "single stomp emits zero events during windup")

	# Move and turn boss after lock; locked centre must survive to impact.
	bulwark.global_position = Vector3(4.0, 0.0, -3.0)
	bulwark.rotation.y = 1.4
	bulwark._update_state(bulwark._get_attack_windup() * 0.6)
	assert_true(events.size() == 1, "single stomp emits exactly one event at impact")
	if events.size() == 1:
		assert_true((events[0].pos as Vector3).distance_to(locked_center) < 0.001,
			"single stomp uses locked centre despite boss movement/turning after lock")
		assert_true(is_equal_approx(float(events[0].radius), bulwark.stomp_radius),
			"single stomp radius matches resolved stomp_radius")

	# Subsequent ticks must not duplicate the impact.
	bulwark._update_state(0.05)
	bulwark._process(0.05)
	assert_true(events.size() == 1, "subsequent ticks do not duplicate single stomp event")

	# Whiff (no targets) still emits once at locked centre.
	events.clear()
	tower.free()
	bulwark.current_target = null
	bulwark.global_position = Vector3(-2.0, 0.0, 1.0)
	bulwark.rotation.y = 0.5
	bulwark._play_stomp_anim()
	var whiff_center := bulwark.get_stomp_center()
	bulwark._execute_attack_action()
	assert_true(events.size() == 1 and (events[0].pos as Vector3).distance_to(whiff_center) < 0.001,
		"single stomp whiff emits once at locked centre")

	EventBus.boss_slam_impacted.disconnect(cb)
	bulwark.free()
	_fx.clear()
	await _frames(1)


func test_triple_stomp_hook() -> void:
	_fx.clear()
	var bulwark := _make_bulwark()
	await _physics_frames(2)

	var events: Array[Dictionary] = []
	var cb := func(pos: Vector3, radius: float) -> void:
		events.append({"pos": pos, "radius": radius})
	EventBus.boss_slam_impacted.connect(cb)

	var expected_centers: Array[Vector3] = []
	var step_conn := func(atk_id: int, _step: StringName, _clip: StringName, _dur: float) -> void:
		if atk_id == Bulwark.TRIPLE_STOMP_ID:
			expected_centers.append(bulwark.get_stomp_center())
	bulwark.attack_step_started.connect(step_conn)

	bulwark.play_triple_stomp()
	var total := bulwark.get_triple_stomp_step_length() * 3.0 + 0.15
	var clock := 0.0
	var beat_times: Array[float] = []
	var prev_count := 0
	while clock < total:
		bulwark._process(STEP)
		clock += STEP
		if events.size() > prev_count:
			beat_times.append(clock)
			prev_count = events.size()

	EventBus.boss_slam_impacted.disconnect(cb)
	bulwark.attack_step_started.disconnect(step_conn)

	assert_true(events.size() == 3, "triple stomp emits exactly 3 events")
	var step_len := bulwark.get_triple_stomp_step_length()
	var hit_t: float = (bulwark.data as BossData).triple_stomp_hit_time
	if events.size() == 3 and expected_centers.size() == 3 and beat_times.size() == 3:
		var timing_ok := absf(beat_times[0] - hit_t) < 0.04 \
			and absf(beat_times[1] - (step_len + hit_t)) < 0.04 \
			and absf(beat_times[2] - (step_len * 2.0 + hit_t)) < 0.04
		assert_true(timing_ok, "triple stomp events occur at the three hit thresholds")
		var radii_ok := is_equal_approx(float(events[0].radius), bulwark.get_triple_stomp_radius(0)) \
			and is_equal_approx(float(events[1].radius), bulwark.get_triple_stomp_radius(1)) \
			and is_equal_approx(float(events[2].radius), bulwark.get_triple_stomp_radius(2))
		assert_true(radii_ok, "triple stomp radii match data-derived values (3.0, 4.5, 6.6)")
		var centers_ok := (events[0].pos as Vector3).distance_to(expected_centers[0]) < 0.001 \
			and (events[1].pos as Vector3).distance_to(expected_centers[1]) < 0.001 \
			and (events[2].pos as Vector3).distance_to(expected_centers[2]) < 0.001
		assert_true(centers_ok, "triple stomp centres match each beat's locked centre")

	bulwark.free()
	_fx.clear()
	await _frames(1)


func test_combo_and_non_slam_moves() -> void:
	_fx.clear()
	var bulwark := _make_bulwark()
	await _physics_frames(2)

	var events: Array[Dictionary] = []
	var cb := func(pos: Vector3, radius: float) -> void:
		events.append({"pos": pos, "radius": radius})
	EventBus.boss_slam_impacted.connect(cb)

	var boss_data := bulwark.data as BossData
	bulwark.play_attack_combo_slam()
	while bulwark.combo_step == Bulwark.ComboStep.SLASH:
		bulwark._process(STEP)
	assert_true(events.is_empty(), "combo slash emits no slam event")

	while bulwark.combo_step == Bulwark.ComboStep.STAB:
		bulwark._process(STEP)
	assert_true(events.is_empty(), "combo stab emits no slam event")

	var expected_center := bulwark.get_stomp_center()
	var expected_radius := bulwark.stomp_radius * boss_data.combo_slam_radius_mult
	while bulwark.is_in_attack_sequence:
		bulwark._process(STEP)
	assert_true(events.size() == 1, "combo final slam emits exactly one slam event")
	if events.size() == 1:
		assert_true(is_equal_approx(float(events[0].radius), expected_radius),
			"combo slam radius matches combo_slam_radius_mult")
		assert_true((events[0].pos as Vector3).distance_to(expected_center) < 0.001,
			"combo slam centre matches locked centre")

	# Non-slam attacks, animation-only heavy wrappers, chase and turning emit none.
	events.clear()
	bulwark.play_normal_attack()
	_step_bulwark(bulwark, boss_data.combo_slash_duration + 0.1)
	bulwark.play_slash_1h()
	bulwark.stop_attack_sequence()
	bulwark.play_stab_1h()
	bulwark.stop_attack_sequence()
	bulwark.play_attack_2h()
	bulwark.stop_attack_sequence()
	bulwark.play_dualwield_slash()
	bulwark.stop_attack_sequence()
	bulwark.play_offhand_slash()
	bulwark.stop_attack_sequence()
	bulwark.play_attack_2()
	bulwark.stop_attack_sequence()
	bulwark.play_attack_3()
	bulwark.stop_attack_sequence()
	bulwark.play_attack_4()
	bulwark.stop_attack_sequence()
	bulwark.play_attack_5()
	bulwark.stop_attack_sequence()

	var cmd := MockCommander.new()
	add_child(cmd)
	cmd.global_position = Vector3(0.0, 0.0, -8.0)
	bulwark.current_target = cmd
	bulwark.change_state(Enums.EnemyState.CHASE)
	bulwark._update_state(0.2)
	bulwark._turn_toward_target(0.2)
	assert_true(events.is_empty(), "non-slam attacks, chase and turning emit zero slam events")

	EventBus.boss_slam_impacted.disconnect(cb)
	cmd.free()
	bulwark.free()
	_fx.clear()
	await _frames(1)


func test_blocking_structure_hook() -> void:
	_fx.clear()
	var bulwark := _make_bulwark()
	await _physics_frames(2)

	var events: Array[Dictionary] = []
	var shake_count := [0]
	var cb := func(pos: Vector3, radius: float) -> void:
		events.append({"pos": pos, "radius": radius})
	var on_shake := func(_i: float, _s: StringName) -> void: shake_count[0] += 1
	EventBus.boss_slam_impacted.connect(cb)
	EventBus.screen_shake_requested.connect(on_shake)

	var tower := MockTower.new()
	tower.position = bulwark.get_stomp_center() + Vector3(0.0, 0.0, bulwark.stomp_radius + 1.5)
	add_child(tower)
	bulwark._break_blocking_structure(tower)
	assert_true(events.is_empty() and shake_count[0] == 0 and tower.damage_taken == 0,
		"blocking structure out of reach emits no slam, shake or damage")

	# A physics body takes its place when it enters the tree, so the in-range tower is a new one.
	tower.free()
	tower = MockTower.new()
	tower.position = bulwark.get_stomp_center() + Vector3(0.5, 0.0, 0.0)
	add_child(tower)
	var expected_center := bulwark.get_stomp_center()
	bulwark._break_blocking_structure(tower)
	assert_true(events.size() == 1 and shake_count[0] == 1 and tower.damage_taken > 0,
		"in-range blocking structure emits one slam, one shake and deals damage")
	if events.size() == 1:
		assert_true((events[0].pos as Vector3).distance_to(expected_center) < 0.001
			and is_equal_approx(float(events[0].radius), bulwark.stomp_radius),
			"blocking structure slam uses get_stomp_center and base stomp_radius")

	EventBus.boss_slam_impacted.disconnect(cb)
	EventBus.screen_shake_requested.disconnect(on_shake)
	tower.free()
	bulwark.free()
	_fx.clear()
	await _frames(1)


func test_cancellation_and_death_guards() -> void:
	_fx.clear()
	var bulwark := _make_bulwark()
	await _physics_frames(2)

	var events: Array[Dictionary] = []
	var cb := func(pos: Vector3, radius: float) -> void:
		events.append({"pos": pos, "radius": radius})
	EventBus.boss_slam_impacted.connect(cb)

	# 1. Stop sequence before contact.
	bulwark.play_triple_stomp()
	_step_bulwark(bulwark, 0.5)
	bulwark.stop_attack_sequence()
	_step_bulwark(bulwark, 3.0)
	assert_true(events.is_empty(), "stopping triple stomp before hit emits no slam event")

	# 2. Cancel AI sequence by leaving ATTACK state.
	var cmd := MockCommander.new()
	add_child(cmd)
	cmd.global_position = Vector3(0.0, 0.0, 2.5)
	bulwark.current_target = cmd
	bulwark.current_state = Enums.EnemyState.ATTACK
	bulwark.play_triple_stomp(true)
	_step_bulwark(bulwark, 0.5)
	bulwark.current_state = Enums.EnemyState.ADVANCE
	_step_bulwark(bulwark, 3.0)
	assert_true(events.is_empty(), "leaving ATTACK cancels AI triple stomp with no slam event")

	bulwark.current_state = Enums.EnemyState.ATTACK
	bulwark._begin_slash_sequence(Bulwark.COMBO_SLAM_ID, Bulwark.ComboStep.SLAM, true)
	while bulwark.combo_step != Bulwark.ComboStep.SLAM and bulwark.is_in_attack_sequence:
		bulwark._process(STEP)
	_step_bulwark(bulwark, 0.2)
	bulwark.current_state = Enums.EnemyState.ADVANCE
	_step_bulwark(bulwark, 3.0)
	assert_true(events.is_empty(), "leaving ATTACK cancels AI combo slam with no slam event")

	# 3. Kill before pending single, triple, and combo hits.
	bulwark.current_state = Enums.EnemyState.ATTACK
	bulwark.play_triple_stomp()
	_step_bulwark(bulwark, 0.4)
	bulwark.is_dead = true
	_step_bulwark(bulwark, 3.0)
	assert_true(events.is_empty(), "killing boss before triple stomp hit emits no slam event")

	# Direct execute_stomp on dead boss emits nothing.
	bulwark.execute_stomp()
	assert_true(events.is_empty(), "execute_stomp on dead boss emits no slam event")

	# Reset alive check on a fresh Bulwark for combo kill.
	bulwark.free()
	bulwark = _make_bulwark()
	await _physics_frames(2)
	bulwark.play_attack_combo_slam()
	while bulwark.combo_step != Bulwark.ComboStep.SLAM and bulwark.is_in_attack_sequence:
		bulwark._process(STEP)
	_step_bulwark(bulwark, 0.2)
	bulwark.is_dead = true
	_step_bulwark(bulwark, 4.0)
	assert_true(events.is_empty(), "killing boss before combo slam emits no slam event")

	# Existing emitted effect finishes independently after boss dies.
	bulwark.is_dead = false
	bulwark.execute_stomp()
	assert_true(events.size() == 1 and _fx.get_active_count() == 1, "live execute_stomp spawns slam before death")
	bulwark.is_dead = true
	await TimeManager.wait_game(0.25 * _t)
	assert_true(_fx.get_active_count() == 1, "already emitted slam continues independently after boss death")

	EventBus.boss_slam_impacted.disconnect(cb)
	cmd.free()
	bulwark.free()
	_fx.clear()
	await _frames(1)


func test_payload_resolution_and_rig_independence() -> void:
	_fx.clear()
	var bulwark := _make_bulwark()
	bulwark.global_position = Vector3(-5.0, 0.5, 4.0)
	bulwark.rotation.y = 1.1
	await _physics_frames(2)

	var events: Array[Dictionary] = []
	var cb := func(pos: Vector3, radius: float) -> void:
		events.append({"pos": pos, "radius": radius})
	EventBus.boss_slam_impacted.connect(cb)

	var custom_center := Vector3(1.0, 0.5, -2.0)
	bulwark.execute_stomp(7.2, -1.0, 1.0, custom_center)
	assert_true(events.size() == 1
		and (events[0].pos as Vector3).is_equal_approx(custom_center)
		and is_equal_approx(float(events[0].radius), 7.2),
		"custom finite centre and positive radius are passed verbatim")

	# Move boss far away and rotate; active effect root must stay at captured origin.
	var fx := _fx.get_active_effects()[0] if _fx.get_active_count() == 1 else null
	bulwark.global_position = Vector3(14.0, 0.5, 10.0)
	bulwark.rotation.y = -2.2
	await _frames(2)
	assert_true(fx != null and fx.global_position.is_equal_approx(custom_center),
		"active effect root does not follow boss or weapon after impact")

	events.clear()
	bulwark.execute_stomp(-1.0, -1.0, 1.0, Vector3.INF)
	var fallback_center := bulwark.get_stomp_center()
	assert_true(events.size() == 1
		and (events[0].pos as Vector3).distance_to(fallback_center) < 0.001
		and is_equal_approx(float(events[0].radius), bulwark.stomp_radius),
		"Vector3.INF centre and negative radius take get_stomp_center and stomp_radius fallbacks")

	events.clear()
	var custom_pos := Vector3(2.0, 0.0, 2.0)
	bulwark.execute_stomp(0.0, -1.0, 1.0, custom_pos)
	assert_true(events.size() == 1
		and (events[0].pos as Vector3).is_equal_approx(custom_pos)
		and is_equal_approx(float(events[0].radius), bulwark.stomp_radius),
		"nonpositive custom radius falls back to stomp_radius")

	EventBus.boss_slam_impacted.disconnect(cb)
	bulwark.free()
	_fx.clear()
	await _frames(1)


func test_lifetime_and_phases() -> void:
	_fx.clear()
	var origin := Vector3(0.0, 0.0, 0.0)
	EventBus.boss_slam_impacted.emit(origin, 3.0)
	var fx := _fx.get_active_effects()[0] if _fx.get_active_count() == 1 else null
	assert_true(fx != null, "slam active for phase probe")
	if fx == null:
		return

	var ground := fx.get_node_or_null(^"Ground") as MeshInstance3D
	var streaks := fx.get_node_or_null(^"Streaks") as MeshInstance3D
	var dust := fx.get_node_or_null(^"Dust") as CPUParticles3D
	var seed_t0 := fx.get_seed()

	await TimeManager.wait_game(0.18 * _t)
	var ref_180 := (ShaderParams.get_param(ground, &"fx_state") as Vector4).x if ground != null else -1.0
	var r_180 := _pressure_radius(fx, ref_180)
	var a_180 := _pressure_alpha(fx, ref_180)
	assert_true(_fx.get_active_count() == 1 and ground != null and ground.visible
		and streaks != null and streaks.visible and dust != null and dust.visible and dust.emitting,
		"ground and streak quads and the dust emitter are active at 180 ms reference beat")
	assert_true(is_equal_approx(fx.get_seed(), seed_t0), "crack seed remains fixed at 180 ms")

	await TimeManager.wait_game((0.24 - 0.18) * _t)
	var ref_240 := (ShaderParams.get_param(ground, &"fx_state") as Vector4).x if ground != null else -1.0
	assert_true(ref_240 >= fx.flash_end_time, "flash ends by 220 ms reference time")

	await TimeManager.wait_game((0.45 - 0.24) * _t)
	var ref_450 := (ShaderParams.get_param(ground, &"fx_state") as Vector4).x if ground != null else -1.0
	var r_450 := _pressure_radius(fx, ref_450)
	var a_450 := _pressure_alpha(fx, ref_450)
	assert_true(r_450 > r_180 and a_450 < a_180 and a_450 > 0.0,
		"at 450 ms pressure radius grew past 180 ms while alpha fell")

	await TimeManager.wait_game(0.012 * _t)
	var ref_462 := (ShaderParams.get_param(ground, &"fx_state") as Vector4).x if ground != null else -1.0
	var r_462 := _pressure_radius(fx, ref_462)
	var a_462 := _pressure_alpha(fx, ref_462)
	# A frame can step past the short tail; then the front must already be gone, not holding.
	var gone_462 := ref_462 >= fx.air_end_time and is_zero_approx(a_462)
	assert_true(gone_462 or (r_462 > r_450 and a_462 < a_450),
		"between 450 and 470 ms pressure front keeps moving outward without holding")

	await TimeManager.wait_game(0.025 * _t)
	var ref_487 := (ShaderParams.get_param(ground, &"fx_state") as Vector4).x if ground != null else -1.0
	assert_true(ref_487 >= fx.air_end_time and is_equal_approx(_pressure_alpha(fx, ref_487), 0.0),
		"air pressure is strictly zero by 470 ms reference time")

	assert_true(_pressure_radius(fx, fx.air_end_time - 0.0005) <= fx.base_radius + 0.001
		and _pressure_radius(fx, fx.air_end_time - 0.0005) > fx.base_radius - 0.05,
		"pressure band front ends at the slam radius and never past it")

	await TimeManager.wait_game((1.00 - 0.487) * _t)
	assert_true(_fx.get_active_count() == 1 and is_equal_approx(fx.get_seed(), seed_t0),
		"at 1.0 s slam remains active with fixed crack topology")

	await TimeManager.wait_game((1.62 - 1.00) * _t)
	assert_true(_fx.active_particles() == DUST_COUNT, "only the dust burst remains active at 1.6 s reference time")

	await TimeManager.wait_game((1.80 - 1.62) * _t)
	assert_true(_fx.get_active_count() == 1 and _fx.active_particles() == DUST_COUNT,
		"at 1.8 s slam fades faintly with only the dust still counted")

	await TimeManager.wait_game((2.58 - 1.80) * _t)
	await _frames(2)
	assert_true(_fx.get_active_count() == 0 and _fx.active_particles() == 0,
		"no residual active effects or particles after full lifetime")

	# Non-default exported total_lifetime + overlapping different radii without shared-state bleed.
	var fx_short := EFFECT_SCENE_PROBE.instantiate() as BossSlam
	var fx_long := EFFECT_SCENE_PROBE.instantiate() as BossSlam
	fx_short.total_lifetime = 1.25
	fx_long.total_lifetime = 2.50
	add_child(fx_short)
	add_child(fx_long)
	fx_short.play(Vector3(-3.0, 0.0, 0.0), 3.0, false, 1.0)
	fx_long.play(Vector3(3.0, 0.0, 0.0), 6.6, false, 1.0)
	fx_short.advance(0.225)
	fx_long.advance(0.225)
	var g_short := fx_short.get_node_or_null(^"Ground") as MeshInstance3D
	var g_long := fx_long.get_node_or_null(^"Ground") as MeshInstance3D
	var st_short := ShaderParams.get_param(g_short, &"fx_state") as Vector4 if g_short != null else Vector4.ZERO
	var st_long := ShaderParams.get_param(g_long, &"fx_state") as Vector4 if g_long != null else Vector4.ZERO
	var sh_short := ShaderParams.get_param(g_short, &"fx_shape") as Vector4 if g_short != null else Vector4.ZERO
	var sh_long := ShaderParams.get_param(g_long, &"fx_shape") as Vector4 if g_long != null else Vector4.ZERO
	assert_true(not is_equal_approx(sh_short.y, sh_long.y) and not is_equal_approx(st_short.x, st_long.x),
		"two live slams hold different packed values at once (per-mesh material copy)")
	assert_true(absf(st_short.x - 0.45) < 0.01 and absf(st_long.x - 0.225) < 0.01
		and is_equal_approx(sh_short.y, 1.0) and is_equal_approx(sh_long.y, 2.2),
		"custom total_lifetime and overlapping radii stay isolated without shared-state contamination")
	fx_short.advance(1.05)
	fx_long.advance(1.05)
	assert_true(not fx_short.is_playing() and fx_long.is_playing(),
		"short lifetime expires cleanly while overlapping long lifetime continues")
	fx_short.free()
	fx_long.free()
	_fx.clear()
	await _frames(1)


func test_pause_and_speed() -> void:
	_fx.clear()
	TimeManager.set_time_scale(1)
	EventBus.boss_slam_impacted.emit(Vector3.ZERO, 3.0)
	var win_x1 := 0.20 * _t
	await TimeManager.wait_real(win_x1)
	var fx := _fx.get_active_effects()[0] if _fx.get_active_count() == 1 else null
	assert_true(fx != null and fx.elapsed > win_x1 * 0.65 and fx.elapsed < win_x1 * 1.45,
		"x1 elapsed tracks game delta")
	_fx.clear()

	# x2 speed + pause while rocks are active.
	TimeManager.set_time_scale(2)
	EventBus.boss_slam_impacted.emit(Vector3.ZERO, 3.0)
	var real_x2 := 0.15 * _t
	await TimeManager.wait_real(real_x2)
	fx = _fx.get_active_effects()[0] if _fx.get_active_count() == 1 else null
	var expected_x2 := real_x2 * 2.0
	assert_true(fx != null and fx.elapsed > expected_x2 * 0.65 and fx.elapsed < expected_x2 * 1.45,
		"x2 elapsed advances at double rate without double scaling")
	assert_true(_fx.active_particles() == ROCK_COUNT + DUST_COUNT, "rocks and dust are active before pause freeze")

	TimeManager.request_pause(TimeManager.REASON_USER)
	var held_age := fx.elapsed if fx != null else -1.0
	var ground := fx.get_node_or_null(^"Ground") as MeshInstance3D if fx != null else null
	var streaks := fx.get_node_or_null(^"Streaks") as MeshInstance3D if fx != null else null
	var held_g_state: Vector4 = ShaderParams.get_param(ground, &"fx_state") if ground != null else Vector4.ZERO
	var held_g_shape: Vector4 = ShaderParams.get_param(ground, &"fx_shape") if ground != null else Vector4.ZERO
	var held_d_state: Vector4 = ShaderParams.get_param(streaks, &"fx_state") if streaks != null else Vector4.ZERO
	var held_d_xform := streaks.global_transform if streaks != null else Transform3D.IDENTITY
	var held_particles := _fx.active_particles()

	await TimeManager.wait_real(0.20 * _t)
	assert_true(fx != null and is_equal_approx(fx.elapsed, held_age), "elapsed freezes during pause")
	assert_true(ground != null and streaks != null
		and (ShaderParams.get_param(ground, &"fx_state") as Vector4).is_equal_approx(held_g_state)
		and (ShaderParams.get_param(ground, &"fx_shape") as Vector4).is_equal_approx(held_g_shape)
		and (ShaderParams.get_param(streaks, &"fx_state") as Vector4).is_equal_approx(held_d_state)
		and streaks.global_transform.is_equal_approx(held_d_xform)
		and _fx.active_particles() == held_particles,
		"both instance vectors, transforms and particle accounting freeze during pause")

	TimeManager.release_pause(TimeManager.REASON_USER)
	TimeManager.set_time_scale(1)
	await TimeManager.wait_game(maxf(2.5 * _t - held_age, 0.05) + 0.12 * _t)
	await _frames(2)
	assert_true(_fx.get_active_count() == 0 and _fx.active_particles() == 0,
		"resuming after pause completes remaining lifetime cleanly")

	# x3 speed check.
	TimeManager.set_time_scale(3)
	EventBus.boss_slam_impacted.emit(Vector3.ZERO, 3.0)
	var real_x3 := 0.10 * _t
	await TimeManager.wait_real(real_x3)
	fx = _fx.get_active_effects()[0] if _fx.get_active_count() == 1 else null
	var expected_x3 := real_x3 * 3.0
	assert_true(fx != null and fx.elapsed > expected_x3 * 0.65 and fx.elapsed < expected_x3 * 1.45,
		"x3 elapsed advances at triple rate without double scaling")
	TimeManager.set_time_scale(1)
	_fx.clear()
	await _frames(1)


func test_particle_budget() -> void:
	_fx.clear()
	ParticleBudget.limit = 0
	EventBus.boss_slam_impacted.emit(Vector3.ZERO, 3.0)
	await TimeManager.wait_game(0.14 * _t)
	assert_true(_fx.get_active_count() == 1, "limit=0 preserves slam quads")
	assert_true(_fx.active_particles() == 0, "limit=0 denies rock and dust bursts")

	ParticleBudget.limit = maxi(_saved_budget, 32)
	await TimeManager.wait_game(0.12 * _t)
	assert_true(_fx.active_particles() == 0, "restoring budget does not emit denied bursts late")
	_fx.clear()

	EventBus.boss_slam_impacted.emit(Vector3.ZERO, 3.0)
	await TimeManager.wait_game(0.14 * _t)
	assert_true(_fx.active_particles() == ROCK_COUNT + DUST_COUNT,
		"fresh slam emits the 8-rock and dust bursts when budget is available")
	_fx.clear()
	assert_true(_fx.active_particles() == 0, "clear immediately resets particle accounting to zero")

	# Simultaneous plays with limit=8 allow at most one 8-rock burst.
	ParticleBudget.limit = 8
	EventBus.boss_slam_impacted.emit(Vector3(-2.0, 0.0, 0.0), 3.0)
	EventBus.boss_slam_impacted.emit(Vector3(2.0, 0.0, 0.0), 3.0)
	await TimeManager.wait_game(0.14 * _t)
	assert_true(_fx.get_active_count() == 2 and _fx.active_particles() == ROCK_COUNT,
		"limit=8 admits at most one 8-rock burst and no dust for simultaneous slams")
	await TimeManager.wait_game(1.55 * _t)
	await _frames(2)
	assert_true(_fx.active_particles() == 0, "particle count returns to zero after rock tail expiry")

	# Four concurrent full slams stay <= 32 rocks.
	_fx.clear()
	ParticleBudget.limit = maxi(_saved_budget, 64)
	for i in 4:
		EventBus.boss_slam_impacted.emit(Vector3(float(i) * 2.0, 0.0, 0.0), 3.0)
	await TimeManager.wait_game(0.14 * _t)
	assert_true(_fx.active_particles() == 4 * (ROCK_COUNT + DUST_COUNT),
		"four concurrent full slams account 32 rocks and 4 dust bursts")
	_fx.clear()
	ParticleBudget.limit = _saved_budget
	await _frames(1)


func test_dust_particles() -> void:
	_fx.clear()
	ParticleBudget.limit = maxi(_saved_budget, 64)

	# Structure of the emitter and its shared material.
	var probe := EFFECT_SCENE_PROBE.instantiate() as BossSlam
	add_child(probe)
	var dust := probe.get_node_or_null(^"Dust") as CPUParticles3D
	assert_true(dust != null and dust.one_shot and not dust.local_coords and dust.explosiveness >= 1.0
		and dust.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		and dust.mesh is QuadMesh and dust.mesh.surface_get_material(0) == DUST_MAT,
		"Dust is a one-shot world-space shadow-off particle emitter with a quad mesh on the shared dust material")
	var dust_code := _strip_shader_comments(DUST_MAT.shader.code)
	assert_true(_find_instance_uniforms(dust_code).is_empty() and not dust_code.contains("instance uniform")
		and dust_code.contains("unshaded") and dust_code.contains("blend_premul_alpha")
		and dust_code.contains("depth_draw_never") and dust_code.contains("shadows_disabled"),
		"dust material has no instance uniforms and is unshaded premultiplied with no depth writes")
	var ramp: Gradient = dust.color_ramp if dust != null else null
	var ramp_first := ramp.get_color(0) if ramp != null else Color.BLACK
	var ramp_last := ramp.get_color(ramp.get_point_count() - 1) if ramp != null else Color.BLACK
	var ramp_peak := 0.0
	if ramp != null:
		for i in ramp.get_point_count():
			ramp_peak = maxf(ramp_peak, ramp.get_color(i).a)
	assert_true(ramp != null and Color(ramp_first, 1.0).is_equal_approx(Color("#8E8C88"))
		and Color(ramp_last, 1.0).is_equal_approx(Color("#6F6D6A"))
		and ramp_first.a < 0.01 and ramp_last.a < 0.01 and ramp_peak > 0.2 and ramp_peak < 0.8,
		"dust colour ramp goes fresh ash grey to cooled ash grey with alpha in, hold and out")
	assert_true(dust != null and dust.scale_amount_curve != null
		and dust.scale_amount_curve.sample(1.0) > dust.scale_amount_curve.sample(0.0),
		"dust puffs grow over their life")

	# Emission disc scales with R and puffs stay inside R.
	var radii_ok := true
	for r: float in [3.0, 4.5, 6.6]:
		var s := r / 3.0
		probe.play(Vector3.ZERO, r, false, 1.0)
		probe.start_dust(true)
		var reach := dust.emission_ring_radius + (probe.dust_speed_max * probe.dust_speed_max
			/ (2.0 * probe.dust_drag_min) + 0.5 * probe.dust_diameter_max) * s
		radii_ok = radii_ok and dust.emission_shape == CPUParticles3D.EMISSION_SHAPE_RING \
			and is_equal_approx(dust.emission_ring_radius, probe.dust_emission_ratio * r) \
			and is_equal_approx(dust.scale_amount_max, probe.dust_diameter_max * s) \
			and is_equal_approx(dust.emission_ring_height, probe.dust_height_range * s) \
			and dust.emission_ring_radius <= 0.85 * r and reach <= r \
			and dust.amount >= 24 and dust.amount <= 32
	assert_true(radii_ok, "dust emission disc scales with R and every puff stays within the slam radius")

	# Pool reuse: replaying resets the emitter and restarts the burst cleanly.
	probe.play(Vector3.ZERO, 3.0, false, 1.0)
	assert_true(not dust.emitting and not dust.visible and probe.active_particles() == 0 and probe.wants_dust() == false,
		"dust stays idle at age zero")
	probe.advance(0.12 * _t)
	assert_true(probe.wants_dust(), "dust is requested once the dust start time is reached")
	probe.start_dust(true)
	assert_true(dust.emitting and dust.visible and probe.active_particles() == DUST_COUNT and not probe.wants_dust(),
		"dust burst starts once and counts its puffs")
	probe.play(Vector3(1.0, 0.0, 1.0), 3.0, false, 1.0)
	assert_true(not dust.emitting and not dust.visible and probe.active_particles() == 0,
		"replaying the same slot clears the previous dust burst")
	probe.advance(0.12 * _t)
	assert_true(probe.wants_dust(), "replayed slot requests dust again")
	probe.start_dust(true)
	probe.stop()
	assert_true(not dust.emitting and not dust.visible and probe.active_particles() == 0,
		"stop hides the dust and zeroes its count")
	probe.play(Vector3.ZERO, 3.0, true, 1.0)
	probe.advance(0.12 * _t)
	assert_true(not probe.wants_dust(), "reduced replays never request dust")
	probe.free()

	# Through the manager: appears after the impact, gone by the total lifetime.
	EventBus.boss_slam_impacted.emit(Vector3.ZERO, 3.0)
	var fx := _fx.get_active_effects()[0] if _fx.get_active_count() == 1 else null
	assert_true(fx != null, "slam active for dust timeline")
	if fx != null:
		var live_dust := fx.get_node_or_null(^"Dust") as CPUParticles3D
		assert_true(live_dust != null and not live_dust.emitting, "no dust before the impact beat")
		await TimeManager.wait_game(0.14 * _t)
		assert_true(live_dust.emitting and live_dust.visible and fx.active_particles() == ROCK_COUNT + DUST_COUNT,
			"dust appears right after the impact")
		await TimeManager.wait_game((2.45 - 0.14) * _t)
		assert_true(fx.is_playing() and fx.active_particles() == DUST_COUNT,
			"dust is still the only live burst near the end of the lifetime")
		await TimeManager.wait_game(0.2 * _t)
		await _frames(2)
		assert_true(not fx.is_playing() and not live_dust.emitting and not live_dust.visible
			and _fx.active_particles() == 0,
			"dust is fully gone by the total lifetime")

	# Budget denial: dust is skipped without error and counts zero, quads keep playing.
	_fx.clear()
	ParticleBudget.limit = ROCK_COUNT
	EventBus.boss_slam_impacted.emit(Vector3.ZERO, 3.0)
	await TimeManager.wait_game(0.14 * _t)
	fx = _fx.get_active_effects()[0] if _fx.get_active_count() == 1 else null
	var denied_dust := fx.get_node_or_null(^"Dust") as CPUParticles3D if fx != null else null
	var denied_ground := fx.get_node_or_null(^"Ground") as MeshInstance3D if fx != null else null
	assert_true(denied_dust != null and not denied_dust.emitting and not denied_dust.visible
		and fx.active_particles() == ROCK_COUNT and denied_ground != null and denied_ground.visible,
		"budget denial skips dust but keeps rocks counted and the floor quads playing")
	ParticleBudget.limit = 0
	_fx.clear()
	EventBus.boss_slam_impacted.emit(Vector3.ZERO, 3.0)
	await TimeManager.wait_game(0.14 * _t)
	fx = _fx.get_active_effects()[0] if _fx.get_active_count() == 1 else null
	assert_true(fx != null and not (fx.get_node(^"Dust") as CPUParticles3D).emitting
		and fx.active_particles() == 0 and _fx.active_particles() == 0,
		"zero budget counts no particles and never starts dust late")
	ParticleBudget.limit = maxi(_saved_budget, 64)
	await TimeManager.wait_game(0.3 * _t)
	assert_true(fx != null and not (fx.get_node(^"Dust") as CPUParticles3D).emitting,
		"restoring budget does not start denied dust late")
	_fx.clear()
	assert_true(_fx.active_particles() == 0, "clear zeroes dust accounting")
	ParticleBudget.limit = _saved_budget
	await _frames(1)


func test_lazy_cap_and_recycle() -> void:
	_fx.clear()
	ParticleBudget.limit = maxi(_saved_budget, 64)

	var fresh_mgr := MANAGER_SCENE.instantiate() as BossSlamFxManager
	add_child(fresh_mgr)
	await _frames(2)
	assert_true(fresh_mgr.get_pool_size() == 0 and fresh_mgr.get_child_count() == 0 and fresh_mgr.get_active_count() == 0,
		"fresh manager allocates zero effects after _ready and idle frames")

	EventBus.boss_slam_impacted.emit(Vector3(1.0, 0.0, 0.0), 3.0)
	assert_true(fresh_mgr.get_pool_size() == 1 and fresh_mgr.get_active_count() == 1,
		"first slam lazily allocates one slot")

	await TimeManager.wait_game(2.58 * _t)
	await _frames(2)
	EventBus.boss_slam_impacted.emit(Vector3(2.0, 0.0, 0.0), 3.0)
	assert_true(fresh_mgr.get_pool_size() == 1 and fresh_mgr.get_active_count() == 1,
		"idle slot is reused without growing pool")
	fresh_mgr.free()
	_fx.clear()

	# Saturate 4-slot pool: oldest dust-tail preference when past air phase.
	EventBus.boss_slam_impacted.emit(Vector3(10.0, 0.0, 0.0), 3.0)
	await TimeManager.wait_game(0.55 * _t)
	EventBus.boss_slam_impacted.emit(Vector3(20.0, 0.0, 0.0), 3.0)
	EventBus.boss_slam_impacted.emit(Vector3(30.0, 0.0, 0.0), 3.0)
	EventBus.boss_slam_impacted.emit(Vector3(40.0, 0.0, 0.0), 3.0)
	await TimeManager.wait_game(0.14 * _t)
	assert_true(_fx.get_pool_size() == 4 and _fx.get_active_count() == 4,
		"pool reaches cap 4 without allocating a fifth slot")

	var quad_count := 0
	for child in _fx.get_children():
		for sub in child.get_children():
			if sub is MeshInstance3D:
				quad_count += 1
	assert_true(quad_count <= 8, "saturated pool holds at most 8 quads")

	# 5th impact recycles the oldest dust-tail slot (origin 10, 0, 0).
	var recycle_pos := Vector3(42.0, 0.0, -17.0)
	EventBus.boss_slam_impacted.emit(recycle_pos, 3.0)
	var recycled_fx: BossSlam = null
	var old_first_still_present := false
	for fx in _fx.get_active_effects():
		if fx.global_position.is_equal_approx(recycle_pos):
			recycled_fx = fx
		if fx.global_position.is_equal_approx(Vector3(10.0, 0.0, 0.0)):
			old_first_still_present = true
	assert_true(_fx.get_pool_size() == 4 and _fx.get_active_count() == 4 and not old_first_still_present,
		"cap recycle replaces oldest dust-tail slot without growing pool")
	if recycled_fx != null:
		var ground := recycled_fx.get_node_or_null(^"Ground") as MeshInstance3D
		var recycled_dust := recycled_fx.get_node_or_null(^"Dust") as CPUParticles3D
		assert_true(recycled_fx.elapsed < 0.02 and recycled_fx.active_particles() == 0
			and not recycled_fx.wants_rocks() and not recycled_fx.wants_dust()
			and ground != null and ground.visible
			and recycled_dust != null and not recycled_dust.emitting and not recycled_dust.visible,
			"recycled play resets age/particles, omits rocks and dust, and keeps fresh contact")

	# When all 4 are in air phase, fallback recycles oldest visual (lowest spawn_order).
	_fx.clear()
	EventBus.boss_slam_impacted.emit(Vector3(101.0, 0.0, 0.0), 3.0)
	EventBus.boss_slam_impacted.emit(Vector3(102.0, 0.0, 0.0), 3.0)
	EventBus.boss_slam_impacted.emit(Vector3(103.0, 0.0, 0.0), 3.0)
	EventBus.boss_slam_impacted.emit(Vector3(104.0, 0.0, 0.0), 3.0)
	await TimeManager.wait_game(0.10 * _t)
	EventBus.boss_slam_impacted.emit(Vector3(105.0, 0.0, 0.0), 3.0)
	var first_remained := false
	var fifth_present := false
	for fx in _fx.get_active_effects():
		if fx.global_position.is_equal_approx(Vector3(101.0, 0.0, 0.0)):
			first_remained = true
		if fx.global_position.is_equal_approx(Vector3(105.0, 0.0, 0.0)):
			fifth_present = true
	assert_true(not first_remained and fifth_present,
		"when no slot is past air phase, recycle falls back to oldest visual")

	EventBus.run_started.emit()
	await _frames(2)
	assert_true(_fx.get_active_count() == 0 and _fx.active_particles() == 0,
		"run_started clears all active slams and particles")

	# Freeing manager leaves no detached effects.
	var holder := Node3D.new()
	add_child(holder)
	var temp_mgr := MANAGER_SCENE.instantiate() as BossSlamFxManager
	holder.add_child(temp_mgr)
	await _frames(1)
	EventBus.boss_slam_impacted.emit(Vector3.ZERO, 3.0)
	await _frames(1)
	var spawned := temp_mgr.get_active_effects()[0] if temp_mgr.get_active_count() > 0 else null
	temp_mgr.free()
	assert_true(spawned == null or not is_instance_valid(spawned), "freeing manager frees all pooled slam nodes")
	assert_true(holder.get_child_count() == 0, "holder has no orphan slam nodes")
	holder.free()
	ParticleBudget.limit = _saved_budget
	await _frames(1)


func test_shader_allocation_and_palette() -> void:
	var stripped := _strip_shader_comments(SLAM_MAT.shader.code)
	assert_true(_find_instance_uniforms(stripped).is_empty() and not stripped.contains("instance uniform"),
		"shader declares no instance uniforms (Web build)")
	assert_true(stripped.contains("uniform vec4 fx_state") and stripped.contains("uniform vec4 fx_shape"),
		"shader keeps the two packed vec4 uniforms as plain uniforms")
	assert_true(not stripped.contains("TIME"), "shader does not reference TIME")
	assert_true(not stripped.contains("depth_test_disabled"), "shader keeps depth test enabled")
	assert_true(stripped.contains("blend_premul_alpha") and stripped.contains("unshaded")
		and stripped.contains("cull_disabled") and stripped.contains("shadows_disabled")
		and stripped.contains("depth_draw_never"),
		"shader uses expected unshaded premultiplied render_mode flags")

	var expected_main := {
		&"core_color": Color("#FFFBE6"),
		&"crack_rim_color": Color("#3A3A3E"),
		&"crack_halo_color": Color("#0E0E10"),
		&"shockwave_color": Color("#EEF0F2"),
		&"crack_stone_color": Color("#1A1A1C"),
	}
	var danger_red := Color("#FF2D2D")
	var colors_ok := true
	for key in expected_main:
		var val := SLAM_MAT.get_shader_parameter(key) as Color
		colors_ok = colors_ok and val.is_equal_approx(expected_main[key]) and not val.is_equal_approx(danger_red)
	var rock_val := ROCK_MAT.get_shader_parameter(&"rock_color") as Color
	colors_ok = colors_ok and rock_val.is_equal_approx(Color("#8F897B")) and not rock_val.is_equal_approx(danger_red)
	assert_true(colors_ok, "main and rock materials match their hex palette with no danger red")
	assert_true(float(ROCK_MAT.get_shader_parameter(&"rock_mode")) > 0.5 and ROCK_MAT.shader == SLAM_MAT.shader,
		"rock material uses the same shader in rock mode")

	# Verify palette.md contains all 8 hex rows and exact resource/uniform names.
	var palette_text := FileAccess.get_file_as_string("res://art/palette.md")
	var palette_ok := true
	for hex in ["#FFFBE6", "#3A3A3E", "#0E0E10", "#EEF0F2", "#8E8C88", "#6F6D6A", "#1A1A1C", "#8F897B"]:
		if not palette_text.contains(hex):
			palette_ok = false
	for u_name in ["core_color", "crack_rim_color", "crack_halo_color", "shockwave_color",
			"crack_stone_color", "rock_color", "boss_slam_dust"]:
		if not palette_text.contains(u_name):
			palette_ok = false
	assert_true(palette_ok, "palette.md registers all eight slam hex colours and uniforms")

	# Verify effect node structure, shadow flags, and absence of script Color exports.
	var probe := EFFECT_SCENE_PROBE.instantiate() as BossSlam
	add_child(probe)
	var has_color_export := false
	for prop: Dictionary in probe.get_property_list():
		if int(prop.get("type", 0)) == TYPE_COLOR and (int(prop.get("usage", 0)) & PROPERTY_USAGE_SCRIPT_VARIABLE) != 0:
			has_color_export = true
	assert_true(not has_color_export, "BossSlam script does not author production Color exports")

	var meshes: Array[MeshInstance3D] = []
	for child in probe.get_children():
		if child is MeshInstance3D:
			meshes.append(child as MeshInstance3D)
	var quads_ok := meshes.size() == 2
	for m in meshes:
		var mat := m.material_override as ShaderMaterial
		if m.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF or mat == null or mat.shader != SLAM_MAT.shader:
			quads_ok = false
	var rocks_node := probe.get_node_or_null(^"Rocks") as CPUParticles3D
	var rocks_ok := rocks_node != null and rocks_node.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF \
		and rocks_node.mesh != null and rocks_node.mesh.surface_get_material(0) == ROCK_MAT
	assert_true(quads_ok and rocks_ok, "effect has 2 shadow-off quads on packed shader and shadow-off rock chips")
	probe.free()

	# Source materials remain immutable under overlap, reuse, and settings changes.
	var before_core := SLAM_MAT.get_shader_parameter(&"core_color") as Color
	var before_rock := ROCK_MAT.get_shader_parameter(&"rock_color") as Color
	EventBus.boss_slam_impacted.emit(Vector3(-1.0, 0.0, 0.0), 3.0)
	EventBus.boss_slam_impacted.emit(Vector3(1.0, 0.0, 0.0), 6.6)
	EventBus.settings_changed.emit(&"settings", &"reduce_flash", true)
	await TimeManager.wait_game(0.2 * _t)
	EventBus.settings_changed.emit(&"settings", &"reduce_flash", false)
	assert_true(before_core.is_equal_approx(SLAM_MAT.get_shader_parameter(&"core_color") as Color)
		and before_rock.is_equal_approx(ROCK_MAT.get_shader_parameter(&"rock_color") as Color),
		"source .tres materials remain immutable during overlapping playback and settings toggles")
	_fx.clear()
	await _frames(1)


func test_geometry_and_scaling() -> void:
	_fx.clear()
	_set_camera_tactical()
	await _frames(2)

	for r: float in [3.0, 4.5, 6.6]:
		_fx.clear()
		var origin := Vector3(0.0, 0.0, 0.0)
		EventBus.boss_slam_impacted.emit(origin, r)
		await TimeManager.wait_game(0.26 * _t)
		var fx := _fx.get_active_effects()[0] if _fx.get_active_count() == 1 else null
		assert_true(fx != null, "slam active for geometry scaling check at R=%.1f" % r)
		if fx == null:
			continue

		var s := r / 3.0
		var ground := fx.get_node_or_null(^"Ground") as MeshInstance3D
		var streaks := fx.get_node_or_null(^"Streaks") as MeshInstance3D
		var rocks := fx.get_node_or_null(^"Rocks") as CPUParticles3D

		var g_scale := ground.global_basis.get_scale() if ground != null else Vector3.ZERO
		assert_true(ground != null and is_equal_approx(g_scale.x, 2.0 * r * 1.15)
			and is_equal_approx(g_scale.z, 2.0 * r * 1.15)
			and is_equal_approx(ground.global_position.y, origin.y + 0.025),
			"ground quad pads to 1.15R with constant 0.025 m floor offset at R=%.1f" % r)

		var sq_scale := streaks.global_basis.get_scale() if streaks != null else Vector3.ZERO
		var up_vec := (-streaks.global_basis.z).normalized() if streaks != null else Vector3.UP
		var top_y := streaks.global_position.y + up_vec.y * (sq_scale.z * 0.5) if streaks != null else -1.0
		var bot_y := streaks.global_position.y - up_vec.y * (sq_scale.z * 0.5) if streaks != null else -1.0
		assert_true(streaks != null and is_equal_approx(sq_scale.x, 2.0 * r * 1.15)
			and absf(bot_y - origin.y) < 0.03
			and top_y >= origin.y + 0.4 * s - 0.04 and top_y <= origin.y + 0.5 * s + 0.04,
			"streak quad is floor-anchored and scales width/height by s=%.2f without 1.0 clamp" % s)

		var to_tac := _cam.global_basis.z.normalized()
		assert_true(streaks != null and streaks.global_basis.y.normalized().dot(to_tac) > 0.95,
			"streak quad faces tactical orthogonal camera at R=%.1f" % r)

		assert_true(rocks != null and is_equal_approx(rocks.scale_amount_min, (fx.rock_diameter_min / 0.09) * s)
			and rocks.emission_sphere_radius <= 0.8 * r,
			"rocks scale by s=%.2f with bounded emission radius" % s)

	# Low perspective camera billboarding & floor anchoring check at R = 4.5.
	_fx.clear()
	_set_camera_low()
	await _frames(2)
	EventBus.boss_slam_impacted.emit(Vector3.ZERO, 4.5)
	await TimeManager.wait_game(0.24 * _t)
	var fx_low := _fx.get_active_effects()[0] if _fx.get_active_count() == 1 else null
	if fx_low != null:
		var da := fx_low.get_node_or_null(^"Streaks") as MeshInstance3D
		var to_low := (_cam.global_position - Vector3.ZERO).normalized()
		var da_scale := da.global_basis.get_scale() if da != null else Vector3.ZERO
		var up_vec := (-da.global_basis.z).normalized() if da != null else Vector3.UP
		var top_y := da.global_position.y + up_vec.y * (da_scale.z * 0.5) if da != null else -1.0
		var bot_y := da.global_position.y - up_vec.y * (da_scale.z * 0.5) if da != null else -1.0
		assert_true(da != null and da.global_basis.y.normalized().dot(to_low) > 0.95
			and absf(bot_y) < 0.03 and top_y <= 0.5 * 1.5 + 0.05,
			"streak quad faces low perspective camera and clamps height cleanly")

	_set_camera_tactical()
	_fx.clear()
	await _frames(1)


func test_reduce_flash_and_rate_limit() -> void:
	_fx.clear()
	EventBus.run_started.emit()
	await _frames(1)

	# reduce_flash suppresses white contact and never re-enables mid-play.
	EventBus.settings_changed.emit(&"settings", &"reduce_flash", true)
	EventBus.boss_slam_impacted.emit(Vector3(1.0, 0.0, 2.0), 4.5)
	var fx := _fx.get_active_effects()[0] if _fx.get_active_count() == 1 else null
	var ground := fx.get_node_or_null(^"Ground") as MeshInstance3D if fx != null else null
	assert_true(fx != null and ground != null
		and is_equal_approx((ShaderParams.get_param(ground, &"fx_state") as Vector4).z, 0.0)
		and fx.global_position.is_equal_approx(Vector3(1.0, 0.0, 2.0)),
		"reduce_flash suppresses white contact while preserving centre and playback")

	EventBus.settings_changed.emit(&"settings", &"reduce_flash", false)
	assert_true(_fx.get_active_count() == 1, "toggling reduce_flash off does not spawn an extra slam")
	assert_true(ground != null and is_equal_approx((ShaderParams.get_param(ground, &"fx_state") as Vector4).z, 0.0),
		"disabling reduce_flash never re-enables a suppressed contact mid-play")
	_fx.clear()

	# <= 3 white flashes per pausable real second at x3 speed; clear cannot bypass window.
	EventBus.run_started.emit()
	await _frames(1)
	TimeManager.set_time_scale(3)
	var white_count := 0
	for i in 4:
		EventBus.boss_slam_impacted.emit(Vector3(float(i) * 3.0, 0.0, 0.0), 3.0)
		await TimeManager.wait_real(0.05)
	var active_burst := _fx.get_active_effects()
	for active_fx in active_burst:
		var g := active_fx.get_node_or_null(^"Ground") as MeshInstance3D
		if g != null and (ShaderParams.get_param(g, &"fx_state") as Vector4).z > 0.5:
			white_count += 1
	assert_true(active_burst.size() == 4 and white_count <= 3,
		"burst of 4 slams under 1 real second at x3 admits at most 3 white flashes while keeping 4th visible")

	# Clearing visual pool inside the 1-second window must still suppress the 4th+ white flash.
	_fx.clear()
	EventBus.boss_slam_impacted.emit(Vector3(-4.0, 0.0, 0.0), 3.0)
	var after_clear := _fx.get_active_effects()
	var after_clear_ground := after_clear[0].get_node_or_null(^"Ground") as MeshInstance3D if after_clear.size() == 1 else null
	assert_true(after_clear_ground != null
		and is_equal_approx((ShaderParams.get_param(after_clear_ground, &"fx_state") as Vector4).z, 0.0),
		"clearing visual pool cannot bypass the 1-second white flash admission window")

	# Wait past 1 real second so window expires and white flash is admitted again.
	await TimeManager.wait_real(1.10)
	_fx.clear()
	EventBus.boss_slam_impacted.emit(Vector3(0.0, 0.0, 0.0), 3.0)
	var after_win := _fx.get_active_effects()
	var after_win_ground := after_win[0].get_node_or_null(^"Ground") as MeshInstance3D if after_win.size() == 1 else null
	assert_true(after_win_ground != null
		and is_equal_approx((ShaderParams.get_param(after_win_ground, &"fx_state") as Vector4).z, 1.0),
		"white flash admission recovers after 1 real second")

	TimeManager.set_time_scale(1)
	_fx.clear()
	await _frames(1)
#endregion


#region Helpers & Demo
func _make_bulwark() -> Bulwark:
	var b := BULWARK_SCENE.instantiate() as Bulwark
	add_child(b)
	b.set_physics_process(false)
	b.set_process(false)
	b.global_position = Vector3.ZERO
	b.rotation.y = 0.0
	b.spawn_grace = false
	b.spawn_wave = 25
	b.is_in_spawn_zone = false
	return b


func _step_bulwark(b: Bulwark, seconds: float) -> void:
	var t := 0.0
	while t < seconds:
		b._process(STEP)
		t += STEP


func _pressure_radius(fx: BossSlam, ref_age: float) -> float:
	if ref_age < fx.air_start_time or ref_age >= fx.air_end_time:
		return 0.0
	var u := clampf((ref_age - fx.air_start_time) / maxf(fx.air_end_time - fx.air_start_time, 0.001), 0.0, 1.0)
	return fx.base_radius * (0.12 + 0.88 * (1.0 - pow(1.0 - u, 1.8)))


func _pressure_alpha(fx: BossSlam, ref_age: float) -> float:
	if ref_age < fx.air_start_time or ref_age >= fx.air_end_time:
		return 0.0
	var ramp_in := _smoothstep(fx.air_start_time, fx.air_start_time + 0.04, ref_age)
	var fade := 1.0 - _smoothstep(fx.air_peak_time, fx.air_end_time, ref_age)
	return fx.air_leading_alpha * ramp_in * fade


func _smoothstep(edge0: float, edge1: float, x: float) -> float:
	var t := clampf((x - edge0) / maxf(edge1 - edge0, 0.0001), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)


func _strip_shader_comments(src: String) -> String:
	var out := ""
	var i := 0
	var n := src.length()
	while i < n:
		if i + 1 < n and src[i] == "/" and src[i + 1] == "/":
			while i < n and src[i] != "\n":
				i += 1
		elif i + 1 < n and src[i] == "/" and src[i + 1] == "*":
			i += 2
			while i + 1 < n and not (src[i] == "*" and src[i + 1] == "/"):
				i += 1
			i += 2
		else:
			out += src[i]
			i += 1
	return out


func _find_instance_uniforms(code: String) -> Array[String]:
	var found: Array[String] = []
	for line in code.split("\n"):
		var trimmed := line.strip_edges()
		if trimmed.begins_with("instance uniform"):
			found.append(trimmed)
	return found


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
	wall.position = Vector3(5.5, 1.1, 0.0)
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
	_cam.size = 13.0
	_cam.position = Vector3(12.0, 12.0, 14.0)
	_cam.look_at(Vector3(0.0, 0.8, 2.5))


func _set_camera_low() -> void:
	_low_cam_active = true
	if _cam == null:
		return
	_cam.projection = Camera3D.PROJECTION_PERSPECTIVE
	_cam.fov = 50.0
	_cam.position = Vector3(0.0, 1.35, 10.0)
	_cam.look_at(Vector3(0.0, 1.1, 2.5))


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
	var boss := _make_bulwark()
	boss.global_position = Vector3(0.0, 0.0, -1.5)
	boss.rotation.y = 0.0

	for offset: Vector3 in [Vector3(-2.6, 0.0, 3.2), Vector3(2.8, 0.0, 3.4), Vector3(0.4, 0.0, 5.2)]:
		var unit := GRUNT_SCENE.instantiate() as Enemy
		unit.position = offset
		add_child(unit)
		unit.set_physics_process(false)
		unit.set_process(false)

	var center := boss.get_stomp_center()
	while is_inside_tree():
		if _demo_triple_mode:
			for r: float in [3.0, 4.5, 6.6]:
				if not is_inside_tree():
					return
				EventBus.boss_slam_impacted.emit(center, r)
				await TimeManager.wait_game(1.4 * _t)
			await TimeManager.wait_game(1.8 * _t)
		else:
			EventBus.boss_slam_impacted.emit(center, 3.0)
			await TimeManager.wait_game(2.8 * _t)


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
	_button(bar, "Single / Triple", func() -> void:
		_demo_triple_mode = not _demo_triple_mode)


func _button(parent: Control, text: String, on_pressed: Callable) -> void:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.process_mode = Node.PROCESS_MODE_ALWAYS
	button.pressed.connect(on_pressed)
	parent.add_child(button)
#endregion


class MockCommander extends Node3D:
	var is_dodging: bool = false
	var is_deploying: bool = false
	var damage_taken: int = 0

	func _init() -> void:
		add_to_group(&"commander")

	func take_damage(info: DamageInfo) -> void:
		damage_taken += info.amount


## A tower body on the structure layer, the way the boss's hit queries find towers.
class MockTower extends StaticBody3D:
	var damage_taken: int = 0

	func _init() -> void:
		add_to_group(&"tower")
		collision_layer = 9
		var col := CollisionShape3D.new()
		col.name = "CollisionShape3D"
		var box := BoxShape3D.new()
		box.size = Vector3(1.0, 2.0, 1.0)
		col.shape = box
		col.position = Vector3(0.0, 1.0, 0.0)
		add_child(col)

	func take_damage(info: DamageInfo) -> void:
		damage_taken += info.amount
