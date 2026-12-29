extends Node3D
## FortressDamageFx: the stages follow the Fortress HP both ways, a repair needs to clear a threshold,
## the wall materials alone take the wear; the gate cracks, bursts and lets the invaders through; the
## fieldworks leave the way to the gate open and are smashed stage by stage.

const MODEL := preload("res://contents/assets/fortress/arena_fortress_model.tscn")
const QUARTER := preload("res://levels/arena_blockout/fortress_quarter.tscn")
const NAVMESHES: Array[String] = ["res://levels/arena/arena_navmesh.tres", "res://levels/arena/arena_navmesh_large.tres"]
## Where the arena stands the fortress model.
const AT_ARENA := Vector3(-20.0, 0.0, 0.0)

var passes := 0
var fails := 0
var _sounds: Array[StringName] = []


func _ready() -> void:
	EventBus.sfx_requested.connect(func(id: StringName, _at: Vector3, _priority: int) -> void: _sounds.append(id))
	test_stage_thresholds()
	test_sounds_exist()
	var model := MODEL.instantiate() as Node3D
	add_child(model)
	var quarter := QUARTER.instantiate() as Node3D
	add_child(quarter)
	var fx := FortressDamageFx.new()
	add_child(fx)
	fx.setup(model, quarter)
	test_setup(fx, model, quarter)
	test_follows_the_hp(fx)
	await test_defences(fx)
	await test_defences_off_the_paths(fx)
	await test_wear_moves(fx)
	test_gate_is_few_meshes(model)
	test_gate(model)
	await test_breach(fx)
	test_invaders(model)
	await test_particle_limit(model)
	print("TEST SUMMARY: %d PASSED, %d FAILED" % [passes, fails])
	get_tree().quit(0 if fails == 0 else 1)


func assert_true(condition: bool, label: String) -> void:
	if condition:
		passes += 1
		print("[PASS] ", label)
	else:
		fails += 1
		printerr("[FAIL] ", label)


func _hp(percent: int) -> void:
	EventBus.fortress_hp_changed.emit(percent * 10, 1000, 0)


func _burning(fx: FortressDamageFx) -> int:
	return fx.get_children().filter(func(node: Node) -> bool:
		return node is CPUParticles3D and not (node as CPUParticles3D).one_shot and (node as CPUParticles3D).emitting).size()


func _blocks_shown(fx: FortressDamageFx) -> int:
	return fx.get_children().filter(func(node: Node) -> bool:
		return node is MultiMeshInstance3D and (node as MultiMeshInstance3D).visible).size()


func test_sounds_exist() -> void:
	var library := load("res://audio/sfx_library.tres") as SfxLibrary
	var streams: Dictionary = {}
	for entry in library.entries:
		streams[entry.id] = entry.stream
	for id: StringName in [&"wall_crumble", &"war_horn", &"gate_ram", &"gate_burst",
			&"horde_march", &"invader_roar", &"defeat_drums"]:
		assert_true(streams.get(id) != null, "The library has a sound for %s" % id)


func test_stage_thresholds() -> void:
	assert_true(FortressDamageFx.stage_for(1.0, 0) == 0, "A whole fortress is stage 0")
	assert_true(FortressDamageFx.stage_for(0.76, 0) == 0, "76% is still whole")
	assert_true(FortressDamageFx.stage_for(0.75, 0) == 1, "75% starts stage 1")
	assert_true(FortressDamageFx.stage_for(0.5, 0) == 2, "50% starts stage 2")
	assert_true(FortressDamageFx.stage_for(0.25, 0) == 3, "25% starts stage 3")
	assert_true(FortressDamageFx.stage_for(0.0, 0) == FortressDamageFx.FALLEN, "No HP is fallen")
	assert_true(FortressDamageFx.stage_for(0.27, 3) == 3, "A small repair keeps stage 3")
	assert_true(FortressDamageFx.stage_for(0.29, 3) == 2, "A repair clear of the threshold leaves it")
	assert_true(FortressDamageFx.stage_for(1.0, 3) == 0, "A full repair makes it whole")


func test_setup(fx: FortressDamageFx, model: Node3D, quarter: Node3D) -> void:
	for path in FortressDamageFx.BURNING_HOUSES:
		assert_true(quarter.get_node_or_null(path) != null, "The quarter has the house %s" % path)
	var worn := 0
	for node in model.find_children("*", "GeometryInstance3D", true, false):
		var material := (node as GeometryInstance3D).material_override as ShaderMaterial
		if material != null and material.get_shader_parameter(&"shows_wear") == true:
			worn += 1
	assert_true(worn > 20, "The wall's materials show wear (%d meshes)" % worn)
	var shared := load("res://contents/assets/fortress/texture/fortress_material.tres") as ShaderMaterial
	assert_true(shared.get_shader_parameter(&"shows_wear") != true, "The material resource towers may share stays clean")
	assert_true(_burning(fx) == 0 and _blocks_shown(fx) == 0, "Nothing shows on a whole fortress")
	var crackle := fx.find_children("*", "AudioStreamPlayer", true, false)[0] as AudioStreamPlayer
	assert_true((crackle.stream as AudioStreamOggVorbis).loop and crackle.stream == WebAudio.looped(FortressDamageFx.CRACKLE),
			"The fire crackles without end, from the copy every run shares")


func test_follows_the_hp(fx: FortressDamageFx) -> void:
	_sounds.clear()
	_hp(100)
	assert_true(fx.stage == 0 and _sounds.is_empty(), "The first HP report is silent")
	_hp(70)
	var light := _burning(fx)
	assert_true(fx.stage == 1 and light == FortressDamageFx.SMOKE_SPOTS.size(), "Stage 1 only smokes")
	assert_true(_blocks_shown(fx) == 1, "Stage 1 drops the first blocks")
	assert_true(_sounds == [&"table_collapse", &"fortress_heavy_hit"], "Stage 1 sounds a heavy hit and wood breaking")
	_hp(45)
	var heavy := _burning(fx)
	assert_true(fx.stage == 2 and heavy > light and _blocks_shown(fx) == 2, "Stage 2 catches fire")
	assert_true(&"wall_crumble" in _sounds, "Stage 2 adds falling stone")
	_sounds.clear()
	_hp(20)
	assert_true(&"war_horn" not in _sounds, "The horn of defeat waits for the defeat")
	assert_true(fx.stage == 3 and _burning(fx) > heavy and _blocks_shown(fx) == 3, "Stage 3 burns harder, the quarter too")
	assert_true(fx.active_particles() > 0, "Its particles count against the budget")
	assert_true(fx.active_particles() < 500, "The siege leaves room in the low particle budget (%d)" % fx.active_particles())
	_sounds.clear()
	_hp(100)
	assert_true(fx.stage == 0 and _burning(fx) == 0 and _blocks_shown(fx) == 0, "A repair puts everything out")
	assert_true(_sounds.is_empty(), "A repair is silent")


func test_wear_moves(fx: FortressDamageFx) -> void:
	_hp(20)
	await get_tree().create_timer(0.3).timeout
	assert_true(fx.wear > 0.0 and fx.wear < FortressDamageFx.WEAR[3], "The cracks spread over time")
	await get_tree().create_timer(2.0).timeout
	assert_true(is_equal_approx(fx.wear, FortressDamageFx.WEAR[3]), "And reach the stage's wear")


func test_defences(fx: FortressDamageFx) -> void:
	var defences := fx.defences
	var pieces := defences.get_children().filter(func(node: Node) -> bool: return node is MeshInstance3D)
	var total := (OuterDefences.PALISADE_Z.size() + OuterDefences.SPIKES_Z.size()) * 2
	assert_true(pieces.size() == total, "Both flanks have their palisade and spikes")
	var open := true
	for piece: MeshInstance3D in pieces:
		var box := piece.transform * piece.mesh.get_aabb()
		open = open and (box.position.z > 8.5 or box.end.z < -8.5)
	assert_true(open, "The way to the gate is left open")
	var whole: Array = pieces.map(func(piece: MeshInstance3D) -> Mesh: return piece.mesh)
	var counts: Array[int] = []
	for percent: int in [100, 70, 45, 20]:
		_hp(percent)
		counts.append(defences.broken_count())
	assert_true(counts[0] == 0 and counts[1] > 0 and counts[2] > counts[1] and counts[3] == total,
			"They are smashed stage by stage %s" % str(counts))
	await get_tree().create_timer(OuterDefences.FALL_SECONDS + 0.2).timeout
	var wrecked := true
	for i in pieces.size():
		var piece := pieces[i] as MeshInstance3D
		wrecked = wrecked and piece.mesh != whole[i] and is_zero_approx(piece.rotation.z)
		wrecked = wrecked and piece.material_override != null and piece.mesh.get_aabb().end.y < 1.0
	assert_true(wrecked, "Near the end they all lie charred and low")
	var shown := pieces.filter(func(piece: MeshInstance3D) -> bool: return piece.visible).size()
	var surfaces := 0
	for drawn: MeshInstance3D in defences.get_node(^"Drawn").get_children():
		surfaces += drawn.mesh.get_surface_count()
	assert_true(shown == 0 and surfaces > 0 and surfaces <= 6, "At rest a flank is one mesh (%d surfaces)" % surfaces)
	_hp(100)
	var restored := true
	for i in pieces.size():
		var piece := pieces[i] as MeshInstance3D
		restored = restored and piece.mesh == whole[i] and piece.material_override == null
	assert_true(restored, "A repair stands them up again")


## Nothing collides, but a unit walking through a fence looks wrong: the enemy's own paths, from
## every spawn to every melee place at the wall, must pass the fieldworks by.
func test_defences_off_the_paths(fx: FortressDamageFx) -> void:
	var footprints: Array[Rect2] = []
	for piece in fx.defences.get_children():
		if piece is MeshInstance3D:
			var box := (piece as MeshInstance3D).transform * (piece as MeshInstance3D).mesh.get_aabb()
			footprints.append(Rect2(box.position.x + AT_ARENA.x, box.position.z, box.size.x, box.size.z).grow(0.5))
	var starts: Array[Vector3] = []
	for x: float in [-3.0, 0.0, 3.0]:
		for z: float in [-2.5, 0.0, 2.5]:
			starts.append_array([Vector3(24.0 + x, 0.0, -33.0 + z), Vector3(24.0 + x, 0.0, 33.0 + z),
					Vector3(37.5 + x, 0.0, z * 2.0)])
	for file in NAVMESHES:
		var map := NavigationServer3D.map_create()
		var mesh := load(file) as NavigationMesh
		NavigationServer3D.map_set_cell_size(map, mesh.cell_size)
		NavigationServer3D.map_set_cell_height(map, mesh.cell_height)
		NavigationServer3D.map_set_active(map, true)
		var region := NavigationServer3D.region_create()
		NavigationServer3D.region_set_navigation_mesh(region, mesh)
		NavigationServer3D.region_set_map(region, map)
		for i in 60:
			await get_tree().physics_frame
			if not NavigationServer3D.map_get_path(map, starts[0], Vector3(-16.7, 0.0, 0.0), true).is_empty():
				break
		var reached := 0
		var crossed := 0
		for start in starts:
			for slot in 12:
				var goal := Vector3(-16.7, 0.0, -7.0 + slot * 14.0 / 11.0)
				var path := NavigationServer3D.map_get_path(map, start, goal, true)
				if path.is_empty() or Vector2(path[-1].x - goal.x, path[-1].z - goal.z).length() > 1.5 + mesh.agent_radius:
					continue
				reached += 1
				crossed += 1 if _walks_into(path, footprints) else 0
		assert_true(reached == starts.size() * 12, "%s: paths reach the wall (%d)" % [file.get_file(), reached])
		assert_true(crossed == 0, "%s: no path to the wall walks through the fieldworks (%d do)" % [file.get_file(), crossed])
		NavigationServer3D.free_rid(region)
		NavigationServer3D.free_rid(map)


func _walks_into(path: PackedVector3Array, footprints: Array[Rect2]) -> bool:
	for i in range(1, path.size()):
		var from := Vector2(path[i - 1].x, path[i - 1].z)
		var to := Vector2(path[i].x, path[i].z)
		var steps := ceili(from.distance_to(to) / 0.2)
		for step in steps + 1:
			var at := from.lerp(to, float(step) / maxi(steps, 1))
			if footprints.any(func(area: Rect2) -> bool: return area.has_point(at)):
				return true
	return false


## The leaves are built of dozens of parts; drawn, each is one mesh and the planks that come askew.
func test_gate_is_few_meshes(model: Node3D) -> void:
	for side: String in ["NorthLeaf", "SouthLeaf"]:
		var leaf := model.get_node("%s/%s" % [GateDoors.DOORS, side])
		var draws := 0
		for node in leaf.find_children("*", "GeometryInstance3D", true, false):
			var geo := node as GeometryInstance3D
			if geo.visible:
				draws += (geo as MeshInstance3D).mesh.get_surface_count() if geo is MeshInstance3D else 1
		assert_true(leaf.has_node(^"Merged") and draws <= 9, "%s draws in a few calls (%d)" % [side, draws])


func _leaf(model: Node3D, name: String) -> Node3D:
	return model.get_node("%s/%s" % [GateDoors.DOORS, name])


## Where a point of a leaf is in the model, however the leaf is posed.
func _in_model(model: Node3D, leaf: Node3D, point: Vector3) -> Vector3:
	return model.global_transform.affine_inverse() * (leaf.global_transform * point)


func test_gate(model: Node3D) -> void:
	var gate := GateDoors.find(model)
	assert_true(gate != null, "The arena fortress has its gate doors")
	assert_true(GateDoors.find(Node3D.new()) == null, "A model without doors has none")
	var north := _leaf(model, "NorthLeaf")
	var south := _leaf(model, "SouthLeaf")
	var backing := model.get_node("%s/ShadowBacking" % GateDoors.DOORS) as Node3D
	var plank := north.get_node(^"Plank2") as Node3D
	var shut := north.transform
	var whole := plank.transform
	gate.set_damage(2)
	assert_true(plank.transform != whole and north.transform.is_equal_approx(shut), "At half HP a plank is askew")
	gate.set_damage(3)
	assert_true(not north.transform.is_equal_approx(shut), "Near the end the leaves stand ajar")
	gate.set_damage(0)
	assert_true(north.transform.is_equal_approx(shut) and plank.transform.is_equal_approx(whole), "A repair shuts the gate")
	# In the leaves' own space: x is their thickness, z their width.
	var top := Vector3(GateDoors.LEAF_X, 4.5, -0.8)
	var far_end := Vector3(GateDoors.LEAF_X, 2.0, 0.2)
	var south_before := _in_model(model, south, far_end)
	gate.burst = 1.0
	gate.apply()
	var fallen := _in_model(model, north, top)
	assert_true(fallen.y < 0.6 and fallen.x < -4.0, "The north leaf lies flat inside the gate (%s)" % fallen)
	var swung := _in_model(model, south, far_end)
	assert_true(swung.x < south_before.x - 1.0 and swung.y > 0.5, "The south leaf swings in and stays up (%s)" % swung)
	assert_true(not backing.visible, "The way is open")
	gate.burst = 0.0
	gate.apply()
	assert_true(north.transform.is_equal_approx(shut) and backing.visible, "Shut again")


func test_breach(fx: FortressDamageFx) -> void:
	_hp(100)
	_sounds.clear()
	fx.breach()
	assert_true(fx.stage == FortressDamageFx.FALLEN, "A breach is the last stage, whatever the HP")
	_hp(100)
	assert_true(fx.stage == FortressDamageFx.FALLEN, "No repair from a breach")
	var sacked := _burning(fx)
	fx.raze()
	await get_tree().create_timer(FortressDamageFx.RAZE_EVERY * FortressDamageFx.RAZE_SPOTS.size() + 0.3).timeout
	assert_true(_burning(fx) == sacked + FortressDamageFx.RAZE_SPOTS.size() * 2, "The invaders set the quarter alight")


## The sack on a map with no town: the battle's enemy still comes in by the gate.
func test_invaders(model: Node3D) -> void:
	var enemy := (load(TownSack.UNITS % "grunt") as PackedScene).instantiate() as Node3D
	add_child(enemy)
	enemy.global_position = model.global_transform * Vector3(4.0, 0.0, 4.0)
	var sack := TownSack.new()
	add_child(sack)
	sack.setup(model, null, null, [enemy])
	sack.alarm()
	assert_true(sack.raiders.size() == TownSack.LEAST, "A full band comes")
	assert_true(sack.raiders.any(func(r: SackActor) -> bool: return r.node == enemy) and enemy.visible,
			"The enemy at the gate is one of them, itself")
	sack.breach()
	var through := true
	for i in 400:
		sack.advance(0.05)
		for raider in sack.raiders:
			var at := model.global_transform.affine_inverse() * raider.node.global_position
			# Whoever is level with the wall is inside the gateway.
			through = through and (at.x > 0.0 or at.x < -4.5 or absf(at.z) <= 2.2)
	assert_true(through, "Raiders pass the wall through the gate")
	var inside := sack.raiders.filter(func(r: SackActor) -> bool:
		return (model.global_transform.affine_inverse() * r.node.global_position).x < -5.0)
	assert_true(inside.size() == sack.raiders.size(), "All of them reach the quarter (%d)" % inside.size())
	sack.queue_free()
	enemy.queue_free()


## The fires keep to a share of the limit and follow it when it changes during a run.
func test_particle_limit(model: Node3D) -> void:
	var before := ParticleBudget.limit
	ParticleBudget.limit = 1500
	var fx := FortressDamageFx.new()
	add_child(fx)
	fx.setup(model)
	await get_tree().process_frame
	EventBus.fortress_hp_changed.emit(20, 100, 0)
	var medium := fx.active_particles()
	assert_true(medium <= 1500 * 0.25, "At 25%% HP the fires take about a fifth of a 1500 limit (%d)" % medium)
	ParticleBudget.limit = 500
	await get_tree().process_frame
	var low := fx.active_particles()
	assert_true(low < medium and low <= 500 * 0.35, "A lower limit mid-run thins them (%d)" % low)
	ParticleBudget.limit = 3000
	await get_tree().process_frame
	assert_true(fx.active_particles() > low, "A higher limit mid-run thickens them (%d)" % fx.active_particles())
	ParticleBudget.limit = before
	fx.queue_free()
