extends Node3D

## Automated test runner for the Bulwark's hit queries (branch week12/hot-fix-v08):
## - a swing hurts exactly the area its ground telegraph draws (sector, box), only while its hit
##   window is open: a hurt box just touching the edge is hit, one just outside is not
## - a window hurts each node once, however many frames the target stays in it
## - the area is fixed when the telegraph goes out: turning the boss during the wind-up moves nothing
## - every stomp path hits the cylinder at the telegraph's centre and radius
## - the swings and the slam hurt towers and the Fortress through their bodies
## - a dodging commander is not hurt by a swing or a stomp
## - the stomp is a cylinder: radius around the impact point, nothing beyond it
## - a boss winding up at the commander sends only its own telegraph, not the common swing cone

const BULWARK_SCENE: PackedScene = preload("res://entities/enemy/bulwark.tscn")
const STEP: float = 1.0 / 60.0

## Off when driven from the editor or godot-mcp, so results can still be read.
@export var quit_when_done := true

var passes: int = 0
var fails: int = 0
var failed_names: PackedStringArray = []


func _ready() -> void:
	print("\n=======================================================")
	print("          AUTOMATED BOSS HITBOX RUNNER TEST            ")
	print("=======================================================")

	test_tc1_swing_edges_match_telegraph()
	test_tc2_window_gates_and_hurts_once()
	test_tc3_structures_hurt_through_bodies()
	test_tc4_dodging_commander_not_hurt()
	test_tc5_stomp_cylinder_radius()
	test_tc6_old_probe_points_over_whole_window()
	test_tc7_locked_area_when_boss_turns()
	test_tc8_stomp_paths_match_telegraph()
	test_tc9_boss_skips_common_swing_cone()

	print("=======================================================")
	print("TEST SUMMARY: %d PASSED, %d FAILED" % [passes, fails])
	print("=======================================================\n")
	if quit_when_done:
		get_tree().quit(0 if fails == 0 else 1)


func assert_true(cond: bool, test_name: String) -> void:
	if cond:
		passes += 1
		print("  [PASS] %s" % test_name)
	else:
		fails += 1
		failed_names.append(test_name)
		printerr("  [FAIL] %s" % test_name)


#region Helpers
## Boss at the origin facing +Z with its own loops off, so the test steps its clock and animation.
func _make_bulwark() -> Bulwark:
	var bulwark := BULWARK_SCENE.instantiate() as Bulwark
	add_child(bulwark)
	bulwark.set_physics_process(false)
	bulwark.set_process(false)
	bulwark.global_position = Vector3.ZERO
	bulwark.rotation.y = 0.0
	bulwark.spawn_grace = false
	bulwark.is_in_spawn_zone = false
	return bulwark


## Physics nodes take their place when they enter the tree, so the position is set before that.
func _make_commander(pos: Vector3) -> MockCommander:
	var cmd := MockCommander.new()
	cmd.position = pos
	add_child(cmd)
	return cmd


func _make_structure(group: StringName, layer: int, size: Vector3, pos: Vector3) -> MockStructure:
	var structure := MockStructure.new(group, layer, size)
	structure.position = pos
	add_child(structure)
	return structure


## Records every telegraph the boss sends: ring entries {kind, pos, radius}, melee entries
## {kind, origin, forward, reach, arc_deg, width}.
func _watch_telegraphs(rings: Array, melee: Array) -> Array[Callable]:
	var on_ring := func(kind: StringName, pos: Vector3, radius: float, _d: float) -> void:
		rings.append({"kind": kind, "pos": pos, "radius": radius})
	var on_melee := func(kind: StringName, origin: Vector3, forward: Vector3, reach: float, arc_deg: float, width: float, _d: float) -> void:
		melee.append({"kind": kind, "origin": origin, "forward": forward, "reach": reach, "arc_deg": arc_deg, "width": width})
	EventBus.telegraph_started.connect(on_ring)
	EventBus.melee_telegraph_started.connect(on_melee)
	return [on_ring, on_melee]


func _unwatch(callbacks: Array[Callable]) -> void:
	EventBus.telegraph_started.disconnect(callbacks[0])
	EventBus.melee_telegraph_started.disconnect(callbacks[1])


func _run(bulwark: Bulwark, seconds: float) -> void:
	var t := 0.0
	while t < seconds:
		bulwark._process(STEP)
		bulwark.anim_player.advance(STEP)
		t += STEP


## Starts one swing step on a boss that has nothing else going on.
func _start_step(bulwark: Bulwark, step: Bulwark.ComboStep) -> void:
	bulwark.is_in_attack_sequence = true
	bulwark._enter_combo_step(step)


## True when a fresh boss's swing step hurts a commander at pos at some point of its window.
func _swing_hits(step: Bulwark.ComboStep, pos: Vector3) -> bool:
	var bulwark := _make_bulwark()
	var cmd := _make_commander(pos)
	_start_step(bulwark, step)
	_run(bulwark, bulwark._combo_step_window(step).y + 0.1)
	var hit := cmd.damage_taken > 0
	cmd.free()
	bulwark.free()
	return hit
#endregion


## Runs one swing step of a fresh boss with a commander placed from the telegraph the boss sent
## (pos_from receives its origin, forward, reach, arc and width); true when the commander is hurt.
func _edge_hit(step: Bulwark.ComboStep, pos_from: Callable) -> bool:
	var bulwark := _make_bulwark()
	var melee: Array = []
	var callbacks := _watch_telegraphs([], melee)
	_start_step(bulwark, step)
	_unwatch(callbacks)
	var cmd := _make_commander(pos_from.call(melee[0]))
	_run(bulwark, bulwark._combo_step_window(step).y + 0.1)
	var hit := cmd.damage_taken > 0
	cmd.free()
	bulwark.free()
	return hit


func test_tc1_swing_edges_match_telegraph() -> void:
	print("\n[TC1] A hurt box touching the drawn sector or box edge is hit, one just outside is not")
	var bulwark := _make_bulwark()
	var boss_data := bulwark.data as BossData
	var melee: Array = []
	var callbacks := _watch_telegraphs([], melee)
	_start_step(bulwark, Bulwark.ComboStep.SLASH)
	_unwatch(callbacks)
	assert_true(melee.size() == 1 and melee[0]["kind"] == &"slash", "the slash sends one sector telegraph")
	assert_true(is_equal_approx(melee[0]["reach"], boss_data.combo_slash_range)
			and is_equal_approx(melee[0]["arc_deg"], boss_data.combo_slash_arc_deg) and melee[0]["width"] == 0.0,
			"the sector is combo_slash_range long and combo_slash_arc_deg wide")
	bulwark.free()

	var body_r := 0.4  # the commander's hurt capsule
	var slash := Bulwark.ComboStep.SLASH
	# Far edge, straight ahead.
	var far := func(t: Dictionary, gap: float) -> Vector3:
		return t["origin"] + t["forward"] * (t["reach"] + body_r + gap)
	assert_true(_edge_hit(slash, func(t: Dictionary) -> Vector3: return far.call(t, -0.1)), "slash: just inside the far edge is hit")
	assert_true(not _edge_hit(slash, func(t: Dictionary) -> Vector3: return far.call(t, 0.15)), "slash: just outside the far edge is not")
	# Side edge: the line 60 degrees off forward; step along its outward normal.
	var side := func(t: Dictionary, gap: float) -> Vector3:
		var half := deg_to_rad(t["arc_deg"]) * 0.5
		var on_edge: Vector3 = t["origin"] + t["forward"].rotated(Vector3.UP, -half) * (t["reach"] * 0.6)
		var normal: Vector3 = t["forward"].rotated(Vector3.UP, -half - PI * 0.5)
		return on_edge + normal * (body_r + gap)
	assert_true(_edge_hit(slash, func(t: Dictionary) -> Vector3: return side.call(t, -0.1)), "slash: just inside the side edge is hit")
	assert_true(not _edge_hit(slash, func(t: Dictionary) -> Vector3: return side.call(t, 0.15)), "slash: just outside the side edge is not")
	assert_true(not _edge_hit(slash, func(t: Dictionary) -> Vector3: return t["origin"] - t["forward"] * 1.5), "slash: behind the boss is not hit")

	bulwark = _make_bulwark()
	melee.clear()
	callbacks = _watch_telegraphs([], melee)
	_start_step(bulwark, Bulwark.ComboStep.STAB)
	_unwatch(callbacks)
	assert_true(melee.size() == 1 and melee[0]["kind"] == &"stab"
			and is_equal_approx(melee[0]["reach"], boss_data.combo_stab_range)
			and is_equal_approx(melee[0]["width"], boss_data.combo_stab_width),
			"the stab sends one box telegraph of combo_stab_range by combo_stab_width")
	bulwark.free()

	var stab := Bulwark.ComboStep.STAB
	var right := func(t: Dictionary) -> Vector3: return Vector3.UP.cross(t["forward"])
	var far_stab := func(t: Dictionary, gap: float) -> Vector3:
		return t["origin"] + t["forward"] * (t["reach"] + body_r + gap)
	assert_true(_edge_hit(stab, func(t: Dictionary) -> Vector3: return far_stab.call(t, -0.1)), "stab: just inside the far end is hit")
	assert_true(not _edge_hit(stab, func(t: Dictionary) -> Vector3: return far_stab.call(t, 0.15)), "stab: just outside the far end is not")
	var side_stab := func(t: Dictionary, gap: float) -> Vector3:
		return t["origin"] + t["forward"] * 2.0 + right.call(t) * (t["width"] * 0.5 + body_r + gap)
	assert_true(_edge_hit(stab, func(t: Dictionary) -> Vector3: return side_stab.call(t, -0.1)), "stab: just inside the side edge is hit")
	assert_true(not _edge_hit(stab, func(t: Dictionary) -> Vector3: return side_stab.call(t, 0.15)), "stab: just outside the side edge is not")
	var back_stab := func(t: Dictionary, gap: float) -> Vector3:
		return t["origin"] - t["forward"] * (body_r + gap)
	assert_true(_edge_hit(stab, func(t: Dictionary) -> Vector3: return back_stab.call(t, -0.1)), "stab: the box starts at the boss's origin, just behind it is hit")
	assert_true(not _edge_hit(stab, func(t: Dictionary) -> Vector3: return back_stab.call(t, 0.15)), "stab: clearly behind the origin is not")


func test_tc2_window_gates_and_hurts_once() -> void:
	print("\n[TC2] Only the open window hurts, and each node once")
	var bulwark := _make_bulwark()
	var boss_data := bulwark.data as BossData
	# The mace passes this spot early in the clip, before the window opens.
	var cmd := _make_commander(Vector3(0.0, 0.0, 2.0))
	var window := boss_data.combo_slash_hit_window
	var hit_events: Array = []
	bulwark.attack_hit.connect(func(_id: int, step_name: StringName, targets: Array) -> void:
		hit_events.append([step_name, targets.duplicate()]))
	assert_true(window.x < boss_data.combo_slash_hit_time and boss_data.combo_slash_hit_time < window.y,
			"the slash window holds the hit time")

	_start_step(bulwark, Bulwark.ComboStep.SLASH)
	_run(bulwark, window.x - 0.05)
	assert_true(cmd.damage_taken == 0, "no damage before the window opens")
	assert_true(hit_events.is_empty(), "no hit event before the window closes")

	_run(bulwark, window.y - window.x + 0.2)
	assert_true(cmd.hit_count == 1, "the mace stays in the commander for several frames but hurts once (%d hits)" % cmd.hit_count)
	assert_true(cmd.damage_taken == 12, "the window deals the slash damage once")
	assert_true(hit_events.size() == 1 and hit_events[0][0] == &"SLASH_1H" and hit_events[0][1].has(cmd),
			"one hit event closes the window, naming the commander")

	_run(bulwark, 0.3)
	assert_true(cmd.hit_count == 1 and hit_events.size() == 1, "nothing more after the window closed")
	cmd.free()
	bulwark.free()


func test_tc3_structures_hurt_through_bodies() -> void:
	print("\n[TC3] Swings and the slam hurt towers and the Fortress through their bodies")
	var bulwark := _make_bulwark()
	var tower := _make_structure(&"tower", 9, Vector3(1.0, 2.0, 1.0), Vector3(0.0, 0.0, 2.2))
	_start_step(bulwark, Bulwark.ComboStep.SLASH)
	_run(bulwark, bulwark._combo_step_window(Bulwark.ComboStep.SLASH).y + 0.1)
	assert_true(tower.damage_taken == 12, "the slash hurts a tower in the mace's way")
	tower.free()
	bulwark.free()

	bulwark = _make_bulwark()
	var fortress := _make_structure(&"fortress", 8, Vector3(3.0, 3.0, 3.0), Vector3(0.0, 0.0, 3.5))
	_start_step(bulwark, Bulwark.ComboStep.STAB)
	_run(bulwark, bulwark._combo_step_window(Bulwark.ComboStep.STAB).y + 0.1)
	assert_true(fortress.damage_taken == 16, "the stab hurts the Fortress in the mace's way")
	fortress.free()
	bulwark.free()

	bulwark = _make_bulwark()
	var center := bulwark.get_stomp_center()
	var near_tower := _make_structure(&"tower", 9, Vector3(1.0, 2.0, 1.0), center + Vector3(1.0, 0.0, 0.0))
	var near_fortress := _make_structure(&"fortress", 8, Vector3(2.0, 2.0, 2.0), center + Vector3(-1.5, 0.0, 0.0))
	var far_tower := _make_structure(&"tower", 9, Vector3(1.0, 2.0, 1.0), center + Vector3(8.0, 0.0, 0.0))
	var hits := bulwark.execute_stomp()
	assert_true(near_tower.damage_taken > 0 and near_fortress.damage_taken > 0, "the stomp hurts a tower and the Fortress inside the cylinder")
	assert_true(far_tower.damage_taken == 0, "a tower outside the cylinder is not hurt")
	assert_true(hits.size() == 2 and hits.has(near_tower) and hits.has(near_fortress), "the stomp reports exactly the structures it hurt")
	near_tower.free()
	near_fortress.free()
	far_tower.free()
	bulwark.free()

	bulwark = _make_bulwark()
	center = bulwark.get_stomp_center()
	var wall_tower := _make_structure(&"tower", 9, Vector3(1.0, 2.0, 1.0), center + Vector3(1.0, 2.5, 0.0))
	wall_tower.add_to_group(&"tower_wall")
	hits = bulwark.execute_stomp()
	assert_true(wall_tower.damage_taken > 0 and hits.has(wall_tower), "the stomp also hurts a tower on the wall inside the cylinder")
	wall_tower.free()
	bulwark.free()


func test_tc4_dodging_commander_not_hurt() -> void:
	print("\n[TC4] A dodging commander is not hurt")
	var bulwark := _make_bulwark()
	var cmd := _make_commander(Vector3(0.0, 0.0, 2.5))
	cmd.is_dodging = true
	_start_step(bulwark, Bulwark.ComboStep.SLASH)
	_run(bulwark, bulwark._combo_step_window(Bulwark.ComboStep.SLASH).y + 0.1)
	assert_true(cmd.damage_taken == 0, "the swing does not hurt a dodging commander")
	var center := bulwark.get_stomp_center()
	cmd.free()
	cmd = _make_commander(center)
	cmd.is_dodging = true
	bulwark.execute_stomp()
	assert_true(cmd.damage_taken == 0, "the stomp does not hurt a dodging commander")
	cmd.is_dodging = false
	bulwark.execute_stomp()
	assert_true(cmd.damage_taken == 30, "the same stomp hurts the commander once it stops dodging")
	cmd.free()
	bulwark.free()


func test_tc5_stomp_cylinder_radius() -> void:
	print("\n[TC5] The stomp reaches its radius around the impact point")
	var bulwark := _make_bulwark()
	var center := bulwark.get_stomp_center()
	var radius := bulwark.stomp_radius
	var inside := _make_commander(center + Vector3(radius - 0.1, 0.0, 0.0))
	var outside := _make_commander(center + Vector3(radius + 1.5, 0.0, 0.0))
	bulwark.execute_stomp()
	assert_true(inside.damage_taken == 30, "a commander just inside the radius is hurt")
	assert_true(outside.damage_taken == 0, "a commander 1.5 m past the radius is not")
	inside.damage_taken = 0
	bulwark.execute_stomp(radius * 2.0)
	assert_true(outside.damage_taken == 30 and inside.damage_taken == 30, "a wider ring (the triple stomp's) takes in both")
	inside.free()
	outside.free()
	bulwark.free()


func test_tc6_old_probe_points_over_whole_window() -> void:
	print("\n[TC6] The old sector and box probe points give the same hit and miss over the whole window")
	var slash := Bulwark.ComboStep.SLASH
	var stab := Bulwark.ComboStep.STAB
	assert_true(_swing_hits(slash, Vector3(0.0, 0.0, 2.5)), "slash: 2.5 m in front hits")
	assert_true(_swing_hits(slash, Vector3(1.2, 0.0, 2.0)), "slash: 31 degrees off-center hits")
	assert_true(_swing_hits(slash, Vector3(0.0, 0.0, 2.0)), "slash: 2 m in front hits")
	assert_true(not _swing_hits(slash, Vector3(2.5, 0.0, 0.0)), "slash: 90 degrees off misses")
	assert_true(not _swing_hits(slash, Vector3(0.0, 0.0, -2.5)), "slash: behind the boss misses")
	assert_true(not _swing_hits(slash, Vector3(0.0, 0.0, 3.7)), "slash: past the reach misses")
	assert_true(_swing_hits(stab, Vector3(0.0, 0.0, 3.5)), "stab: 3.5 m straight ahead hits")
	assert_true(_swing_hits(stab, Vector3(0.0, 0.0, 3.0)), "stab: 3 m straight ahead hits")
	assert_true(_swing_hits(stab, Vector3(0.0, 0.0, 2.0)), "stab: 2 m straight ahead hits")
	assert_true(not _swing_hits(stab, Vector3(1.5, 0.0, 2.0)), "stab: 1.5 m to the side misses")
	assert_true(not _swing_hits(stab, Vector3(0.0, 0.0, -1.0)), "stab: behind the boss misses")


class MockCommander extends Node3D:
	var is_dodging: bool = false
	var is_deploying: bool = false
	var damage_taken: int = 0
	var hit_count: int = 0

	func _init() -> void:
		add_to_group(&"commander")
		# Same shape and layer as the real commander's hurt box.
		var hurt := Area3D.new()
		hurt.name = &"HurtBox"
		hurt.collision_layer = HitboxQuery.COMMANDER_HURT_LAYER
		hurt.collision_mask = 0
		hurt.monitoring = false
		var capsule := CapsuleShape3D.new()
		capsule.radius = 0.4
		capsule.height = 1.8
		var col := CollisionShape3D.new()
		col.shape = capsule
		col.position = Vector3(0.0, 0.9, 0.0)
		hurt.add_child(col)
		add_child(hurt)

	func take_damage(info: DamageInfo) -> void:
		hit_count += 1
		damage_taken += info.amount


## A structure body on the structure layer, the way towers and the Fortress are found.
class MockStructure extends StaticBody3D:
	var damage_taken: int = 0

	func _init(group: StringName, layer: int, size: Vector3) -> void:
		add_to_group(group)
		collision_layer = layer
		var col := CollisionShape3D.new()
		col.name = "CollisionShape3D"
		var box := BoxShape3D.new()
		box.size = size
		col.shape = box
		col.position = Vector3(0.0, size.y * 0.5, 0.0)
		add_child(col)

	func take_damage(info: DamageInfo) -> void:
		damage_taken += info.amount


func test_tc7_locked_area_when_boss_turns() -> void:
	print("\n[TC7] The hit area stays where the telegraph drew it when the boss turns in the wind-up")
	for step in [Bulwark.ComboStep.SLASH, Bulwark.ComboStep.STAB]:
		var bulwark := _make_bulwark()
		var drawn := _make_commander(Vector3(0.0, 0.0, 2.5))
		var turned_to := _make_commander(Vector3(0.0, 0.0, -2.5))
		var window := bulwark._combo_step_window(step)
		_start_step(bulwark, step)
		_run(bulwark, 0.1)
		bulwark.rotation.y = PI
		_run(bulwark, window.y)
		var label := "slash" if step == Bulwark.ComboStep.SLASH else "stab"
		assert_true(drawn.damage_taken > 0, "%s: a commander in the drawn area is hit although the boss turned away" % label)
		assert_true(turned_to.damage_taken == 0, "%s: a commander where the turned boss now faces is not" % label)
		drawn.free()
		turned_to.free()
		bulwark.free()


func test_tc9_boss_skips_common_swing_cone() -> void:
	print("
[TC9] A boss winding up at the commander does not add the common swing cone")
	var long_windup := Enemy.TELEGRAPH_MIN_WINDUP + 1.0
	var melee: Array = []
	var callbacks := _watch_telegraphs([], melee)

	var cmd := _make_commander(Vector3(0.0, 0.0, 2.0))
	var bulwark := _make_bulwark()
	bulwark.current_target = cmd
	bulwark._send_swing_telegraph(long_windup)
	assert_true(melee.is_empty(), "Bulwark: no common swing cone on a slow wind-up at the commander")
	bulwark.free()

	var grunt := (load("res://entities/enemy/grunt.tscn") as PackedScene).instantiate() as Enemy
	add_child(grunt)
	grunt.set_physics_process(false)
	grunt.current_target = cmd
	grunt._send_swing_telegraph(long_windup)
	assert_true(melee.size() == 1 and melee[0]["kind"] == &"enemy_swing", "Grunt: a slow wind-up at the commander still shows the swing cone")
	grunt.free()

	_unwatch(callbacks)
	cmd.free()


func test_tc8_stomp_paths_match_telegraph() -> void:
	print("\n[TC8] Stomp, combo slam and triple stomp hit the telegraph's centre and radius")
	var ring_gap_in := 0.3   # centre this far past the radius: the 0.4 capsule still overlaps
	var ring_gap_out := 0.55

	# Single stomp.
	var bulwark := _make_bulwark()
	var rings: Array = []
	var callbacks := _watch_telegraphs(rings, [])
	var expected_center := bulwark.get_stomp_center()
	bulwark._play_stomp_anim()
	_unwatch(callbacks)
	assert_true(rings.size() == 1 and rings[0]["pos"].is_equal_approx(expected_center)
			and is_equal_approx(rings[0]["radius"], bulwark.stomp_radius), "stomp: the telegraph is at the stomp centre with stomp_radius")
	var inside := _make_commander(rings[0]["pos"] + Vector3(rings[0]["radius"] + ring_gap_in, 0.0, 0.0))
	var outside := _make_commander(rings[0]["pos"] + Vector3(-(rings[0]["radius"] + ring_gap_out), 0.0, 0.0))
	bulwark.rotation.y = PI  # turning in the wind-up does not move the ring
	var hits := bulwark.execute_stomp(-1.0, -1.0, 1.0, bulwark._locked_stomp_center)
	assert_true(hits.has(inside) and not hits.has(outside), "stomp: hits just inside the drawn ring, not just outside it")
	inside.free()
	outside.free()
	bulwark.free()

	# Combo slam.
	bulwark = _make_bulwark()
	rings.clear()
	callbacks = _watch_telegraphs(rings, [])
	expected_center = bulwark.get_stomp_center()
	var boss_data := bulwark.data as BossData
	_start_step(bulwark, Bulwark.ComboStep.SLAM)
	_unwatch(callbacks)
	assert_true(rings.size() == 1 and rings[0]["pos"].is_equal_approx(expected_center)
			and is_equal_approx(rings[0]["radius"], bulwark.stomp_radius * boss_data.combo_slam_radius_mult),
			"combo slam: the telegraph is at the stomp centre with stomp_radius times combo_slam_radius_mult")
	inside = _make_commander(rings[0]["pos"] + Vector3(rings[0]["radius"] + ring_gap_in, 0.0, 0.0))
	outside = _make_commander(rings[0]["pos"] + Vector3(-(rings[0]["radius"] + ring_gap_out), 0.0, 0.0))
	bulwark.rotation.y = PI
	var slam_hits: Array = []
	bulwark.attack_hit.connect(func(_id: int, _s: StringName, targets: Array) -> void: slam_hits.append_array(targets))
	bulwark._strike_combo_step(Bulwark.ComboStep.SLAM)
	assert_true(slam_hits.has(inside) and not slam_hits.has(outside), "combo slam: hits just inside the drawn ring, not just outside it")
	inside.free()
	outside.free()
	bulwark.free()

	# Triple stomp: three rings of growing radius, each checked against its own step.
	bulwark = _make_bulwark()
	rings.clear()
	callbacks = _watch_telegraphs(rings, [])
	expected_center = bulwark.get_stomp_center()
	var step_hits: Dictionary = {}
	bulwark.attack_hit.connect(func(id: int, step_name: StringName, targets: Array) -> void:
		if id == Bulwark.TRIPLE_STOMP_ID:
			step_hits[step_name] = targets.duplicate())
	var ins: Array[MockCommander] = []
	var outs: Array[MockCommander] = []
	for i in bulwark.get_triple_stomp_count():
		var r := bulwark.get_triple_stomp_radius(i)
		var dir := Vector3.RIGHT.rotated(Vector3.UP, float(i) * 1.1)
		ins.append(_make_commander(expected_center + dir * (r + ring_gap_in)))
		outs.append(_make_commander(expected_center - dir * (r + ring_gap_out)))
	bulwark.play_triple_stomp()
	_run(bulwark, bulwark.get_triple_stomp_step_length() * bulwark.get_triple_stomp_count() + 0.1)
	_unwatch(callbacks)
	assert_true(rings.size() == bulwark.get_triple_stomp_count(), "triple stomp: one telegraph per stomp")
	for i in mini(rings.size(), bulwark.get_triple_stomp_count()):
		assert_true(rings[i]["pos"].is_equal_approx(expected_center) and is_equal_approx(rings[i]["radius"], bulwark.get_triple_stomp_radius(i)),
				"triple stomp %d: the telegraph is at the stomp centre with get_triple_stomp_radius" % (i + 1))
		var targets: Array = step_hits.get(StringName("TRIPLE_STOMP_%d" % (i + 1)), [])
		assert_true(targets.has(ins[i]) and not targets.has(outs[i]),
				"triple stomp %d: hits just inside its drawn ring, not just outside it" % (i + 1))
	for c in ins + outs:
		c.free()
	bulwark.free()
