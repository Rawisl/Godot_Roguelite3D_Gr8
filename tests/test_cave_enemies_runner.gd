extends Node3D
## Runner for the cave map's monsters (levels/cave/enemies):
## - every unit spawns with its data's HP and something drawn
## - a slime splits, its children count for the wave before it is counted out
## - spiders leap only in a pack, one at a time
## - the bat hangs on a tower, slows it, and cannot be pushed there
## - the giant loses a head at half health and shields a cocoon; the armour blocks from the front;
##   the fallen heroes spin, cast and blink; ice bones freeze; the rider drops its archer; the
##   snow troll pounds in a frenzy, heals when left alone, and dies with its own clips
## Runs on physics ticks; add --fixed-fps 60 to run it faster than real time.

const MemorySave := preload("res://tests/memory_save.gd")
const UNITS := "res://levels/cave/enemies/units/%s.tscn"
const GOLEM_MODEL := "res://contents/assets/characters/enemy and boss/golem/golem_flat.fbx"
const COMMANDER := preload("res://entities/commander/commander.tscn")
const CANNON := preload("res://entities/tower/cannon.tscn")
const ALL: Array[String] = ["miner", "frost_archer", "bomber", "jade_guard", "frost_mage", "slime", "slime_medium",
		"slime_small", "spider", "bat", "ice_giant", "haunted_armour", "fallen_barbarian",
		"ice_bones", "spider_rider", "snow_troll"]

## Counts the engine's own errors: a node read outside the tree raises one and stops nothing.
class ErrorCounter extends Logger:
	var count := 0

	func _log_error(_function: String, _file: String, _line: int, _code: String, _rationale: String, _editor_notify: bool,
			error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
		if error_type != ERROR_TYPE_WARNING:
			count += 1


var passes := 0
var fails := 0
var _field: Node3D
var _hero: CharacterBody3D


func _ready() -> void:
	MemorySave.use()
	print("\n=======================================================")
	print("              CAVE ENEMIES RUNNER TEST                 ")
	print("=======================================================")
	_build_floor()
	add_child((load("res://entities/projectile/projectile_pool.tscn") as PackedScene).instantiate())
	_hero = COMMANDER.instantiate() as CharacterBody3D
	add_child(_hero)
	_hero.global_position = Vector3(-30.0, 0.1, 0.0)
	await test_units_spawn()
	await test_slime_split()
	await test_spider_pack()
	await test_bat_perches()
	await test_ice_giant()
	await test_haunted_armour()
	await test_fallen_heroes()
	await test_ice_bones()
	await test_spider_rider()
	await test_snow_troll()
	await test_attack_flair()
	await test_spider_death()
	await test_committed_skills_and_walls()
	await test_leaps_get_there()
	await test_commander_left_be()
	test_cave_mode()
	await test_ice_golem()
	test_brood_rolls()
	await test_hazard_room_targets()
	test_open_spawn_zone()
	test_trial_room_navmesh()
	await test_gate_walls_and_stalls()
	await test_cave_bosses()
	await test_boss_feel()
	await test_abyss_moves()
	await test_jailer_whirl_turn()
	await test_break_cutscene()
	await test_enrage_show()
	await test_break_stage()
	await test_break_stage_edges()
	test_break_pieces_ship()
	await test_bat_veil_and_cry()
	test_unit_numbers()
	await test_chill_window()
	await test_late_bats_culled()
	test_cocoons_take_the_queue()
	print("=======================================================")
	print("TEST SUMMARY: %d PASSED, %d FAILED" % [passes, fails])
	print("=======================================================\n")
	get_tree().quit(0 if fails == 0 else 1)


func assert_true(cond: bool, test_name: String) -> void:
	if cond:
		passes += 1
		print("  [PASS] %s" % test_name)
	else:
		fails += 1
		print("  [FAIL] %s" % test_name)


## True when the mana line of crystal runs from it to the middle of boss.
func _link_reaches(crystal: Node3D, boss: Node3D) -> bool:
	var link := crystal.get_node_or_null(^"ManaLink") as MeshInstance3D
	if link == null or not link.visible:
		return false
	var end := link.global_transform * Vector3(0.0, 0.5, 0.0)
	var start := link.global_transform * Vector3(0.0, -0.5, 0.0)
	return Vector2(end.x - boss.global_position.x, end.z - boss.global_position.z).length() < 0.2 \
			and Vector2(start.x - crystal.global_position.x, start.z - crystal.global_position.z).length() < 0.2


func _build_floor() -> void:
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(120.0, 1.0, 80.0)
	shape.shape = box
	shape.position.y = -0.5
	floor_body.add_child(shape)
	add_child(floor_body)


func _frames(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


## A fresh field, the commander healed at the origin.
func _reset(hero_at := Vector3.ZERO) -> void:
	if _field != null:
		_field.queue_free()
	_field = Node3D.new()
	add_child(_field)
	_hero.global_position = hero_at + Vector3.UP * 0.05
	_hero.velocity = Vector3.ZERO
	_hero.health.hp = _hero.health.max_hp
	_hero.status.clear()
	await _frames(3)


func _spawn(unit: String, at: Vector3, parent: Node3D = null, hunts := true) -> Enemy:
	var enemy := (load(UNITS % unit) as PackedScene).instantiate() as Enemy
	enemy.position = at + Vector3.UP * 0.05
	# The skills are only used on a commander the unit has turned on; here every unit hunts it at once.
	var data := enemy.data.duplicate() as EnemyData
	if not hunts:
		# No roll either: only a taunt or a blow turns it on the commander.
		data.ignores_hero = true
	elif not data.ignores_hero:
		var rules: Array[StringName] = [&"PLAYER"]
		rules.append_array(data.target_rules)
		data.target_rules = rules
		data.aggro_range = maxf(data.aggro_range, 14.0)
	enemy.data = data
	(parent if parent != null else _field).add_child(enemy)
	enemy.spawn_grace = false
	enemy.is_in_spawn_zone = false
	enemy.change_state(Enums.EnemyState.ADVANCE)
	return enemy


func _alive(id: StringName) -> Array:
	return get_tree().get_nodes_in_group(&"enemy").filter(
			func(node: Node) -> bool: return not node.is_queued_for_deletion() and node.data.id == id and not node.is_dead)


func test_units_spawn() -> void:
	print("\n[GROUP 1] Units")
	await _reset()
	var x := -20.0
	for unit in ALL:
		var enemy := _spawn(unit, Vector3(x, 0.0, -20.0))
		x += 3.0
		await _frames(2)
		var drawn := enemy.find_children("*", "MeshInstance3D", true, false).filter(
				func(mesh: MeshInstance3D) -> bool: return mesh.mesh != null and mesh.is_visible_in_tree())
		assert_true(enemy.health.hp == enemy.data.base_hp and not drawn.is_empty(), "%s spawns with its HP and a model" % unit)
	_check_heights()
	var missing := (load("res://levels/cave/enemies/cave_monster_model.gd") as GDScript).new() as Node3D
	missing.set(&"monster", "No_Such_Monster")
	_field.add_child(missing)
	assert_true(not missing.find_children("*", "MeshInstance3D", false, false).is_empty(),
			"Without the bought pack a stand-in shape is drawn")
	var bomber := _alive(&"bone_bomber")[0] as Enemy
	var keg := bomber.find_child("Keg", true, false)
	bomber.call(&"_set_model_flag", &"set_fuse", true)
	var lit := keg.find_children("*", "MeshInstance3D", true, false)
	assert_true(not lit.is_empty() and lit[0].material_overlay != null, "The powder carrier's keg glows with the fuse")


## The monsters of the bought pack are drawn as tall as their scenes say, through their rigs.
func _check_heights() -> void:
	for enemy in _field.get_children():
		var look := enemy.get_node_or_null(^"Model/Look")
		if look == null or look.get_node_or_null(^"Pack") == null:
			continue
		var mesh := look.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
		var skeleton := mesh.get_node(mesh.skeleton) as Skeleton3D
		var bone := skeleton.find_bone(mesh.skin.get_bind_name(0)) if mesh.skin.get_bind_bone(0) < 0 else mesh.skin.get_bind_bone(0)
		var drawn: AABB = mesh.global_transform * skeleton.get_bone_global_rest(bone) * mesh.skin.get_bind_pose(0) * mesh.get_aabb()
		var wanted: float = look.get(&"height")
		assert_true(absf(drawn.size.y - wanted) < wanted * 0.05,
				"%s is drawn %.2f m tall (wanted %.2f)" % [look.get(&"monster"), drawn.size.y, wanted])


func test_slime_split() -> void:
	print("\n[GROUP 2] Slime")
	await _reset(Vector3(-30.0, 0.0, 0.0))
	var waves := WaveManager.new()
	add_child(waves)
	var slime := _spawn("slime", Vector3.ZERO)
	waves.register_wave_unit(slime)
	await _frames(2)
	# Read now: the slime is freed before the small ones are out.
	var slime_speed := slime.data.move_speed
	var errors := ErrorCounter.new()
	OS.add_logger(errors)
	slime.take_damage(100000)
	assert_true(waves.enemies_alive == 2, "Both children count before the parent is gone")
	await _frames(3)
	assert_true(_alive(&"frost_slime_medium").size() == 2, "A big slime splits into two medium ones")
	assert_true(get_tree().get_nodes_in_group(&"frost_pool").size() == 1, "It leaves one puddle of ice")
	for medium: Enemy in _alive(&"frost_slime_medium"):
		medium.take_damage(100000)
	await _frames(3)
	OS.remove_logger(errors)
	assert_true(errors.count == 0, "Splitting raises no engine error (%d)" % errors.count)
	var small := _alive(&"frost_slime_small")
	assert_true(small.size() == 4, "Each medium splits into two small ones")
	assert_true(small[0].data.move_speed > slime_speed, "Small ones are faster than the big one")
	for one: Enemy in small:
		one.take_damage(100000)
	await _frames(3)
	assert_true(waves.enemies_alive == 0, "The wave is clear once the last one dies")
	var pool := get_tree().get_first_node_in_group(&"frost_pool") as Node3D
	_hero.global_position = pool.global_position + Vector3.UP * 0.05
	await _frames(5)
	assert_true(_hero.status.strength(StatusComponent.SLOW) > 0.0, "The puddle slows the commander")
	waves.queue_free()


func test_spider_pack() -> void:
	print("\n[GROUP 3] Ice spider")
	await _reset()
	var two: Array[Enemy] = [_spawn("spider", Vector3(5.0, 0.0, 1.0)), _spawn("spider", Vector3(5.0, 0.0, -1.0))]
	var leapt := false
	for i in 300:
		await get_tree().physics_frame
		leapt = leapt or two.any(func(s: Enemy) -> bool: return s.get(&"skill") == &"leap")
	assert_true(not leapt, "Two spiders do not leap")
	await _reset()
	var pack: Array[Enemy] = []
	for i in 4:
		pack.append(_spawn("spider", Vector3(6.0, 0.0, i * 1.5 - 2.0)))
	var most := 0
	var total := 0
	for i in 600:
		await get_tree().physics_frame
		_hero.health.hp = _hero.health.max_hp
		var leaping := pack.filter(func(s: Enemy) -> bool: return s.get(&"skill") == &"leap").size()
		most = maxi(most, leaping)
		total += leaping
	assert_true(total > 0, "A pack of four leaps")
	assert_true(most == 1, "One leaps at a time")


func test_bat_perches() -> void:
	print("\n[GROUP 4] Ice bat")
	await _reset(Vector3(-30.0, 0.0, 0.0))
	var tower := CANNON.instantiate() as Tower
	tower.add_to_group(&"tower_wall")
	_field.add_child(tower)
	var bat := _spawn("bat", Vector3(6.0, 0.0, 0.0))
	assert_true(bat.data.is_flying, "A flyer: only towers that hit air can shoot it")
	await _frames(240)
	assert_true(bat.call(&"is_perched"), "It climbs onto the wall tower")
	assert_true(tower.get_fire_rate_mult() < 1.0, "The tower fires slower")
	assert_true(tower.health.hp < tower.health.max_hp, "The tower is bitten")
	var at := bat.global_position
	bat.apply_knockback(Vector3(20.0, 0.0, 0.0))
	await _frames(20)
	assert_true(bat.global_position.is_equal_approx(at) and at.y > 1.5, "It cannot be knocked off")
	tower.queue_free()
	await _frames(90)
	assert_true(not bat.call(&"is_perched") and bat.global_position.y < 0.6, "With the tower gone it flies low again")

	await _reset(Vector3(-30.0, 0.0, 0.0))
	tower = CANNON.instantiate() as Tower
	tower.add_to_group(&"tower_wall")
	_field.add_child(tower)
	bat = _spawn("bat", Vector3(6.0, 0.0, 0.0))
	assert_true(await _until(func() -> bool: return bat.call(&"is_perched"), 300), "It perches on a cannon")
	# Flight.REST
	assert_true(await _until(func() -> bool: return bat.get(&"flight") == 4, 420), "With no arrow tower it comes down")
	assert_true(bat.global_position.y < 0.6 and bat.take_damage(5) > 0, "Low enough to be struck")
	assert_true(await _until(func() -> bool: return bat.call(&"is_perched"), 600), "Then it goes back up")
	tower.queue_free()


## The bought golem model is not in git: on a machine without it a plain block stands in for these bosses, with no
## clips or growths, so what they play cannot be checked there.
func _lacks_model(unit: String) -> bool:
	return unit in ["ice_golem", "cave_crystal", "cave_abyss"] and not ResourceLoader.exists(GOLEM_MODEL)


## Runs until check is true or frames run out; returns whether it came true.
func _until(check: Callable, frames: int) -> bool:
	for i in frames:
		await get_tree().physics_frame
		_hero.health.hp = maxi(_hero.health.hp, _hero.health.max_hp / 2)
		if check.call():
			return true
	return false


func _hurt() -> bool:
	return _hero.health.hp < _hero.health.max_hp


func test_ice_giant() -> void:
	print("\n[GROUP 5] Two-headed giant")
	await _reset()
	var giant := _spawn("ice_giant", Vector3(7.0, 0.0, 0.0))
	assert_true(await _until(func() -> bool: return giant.get(&"skill") == &"breath", 240), "It breathes frost from range")
	assert_true(await _until(_hurt, 180), "The breath hits a commander standing in the strip")
	assert_true(_hero.status.strength(StatusComponent.SLOW) > 0.0, "And slows it")
	var look := giant.get_node(^"Model/Look")
	var shown := func() -> int:
		return look.find_children("*", "MeshInstance3D", true, false).filter(
				func(mesh: MeshInstance3D) -> bool: return mesh.visible and mesh.name.contains("_Head")).size()
	assert_true(shown.call() == 2, "It has two heads")
	giant.health.hp = giant.health.max_hp / 2
	assert_true(await _until(func() -> bool: return giant.get(&"broken"), 240) and shown.call() == 1,
			"At half health, its skill over, one head shatters")
	var breathed := await _until(func() -> bool: return giant.get(&"skill") == &"breath", 600)
	assert_true(not breathed, "With it gone it breathes no more")

	await _reset(Vector3(-30.0, 0.0, 0.0))
	var brood := (load("res://levels/cave/brood.tscn") as PackedScene).instantiate() as Enemy
	brood.data = load("res://levels/cave/brood_data.tres").duplicate()
	_field.add_child(brood)
	await _frames(120)
	assert_true(not _hero.get_collision_exceptions().has(brood), "A cocoon stands in the commander's way")
	brood.call(&"_hatch")
	assert_true(_hero.get_collision_exceptions().has(brood), "Split open, it no longer does")
	brood.queue_free()
	await _frames(2)
	brood = (load("res://levels/cave/brood.tscn") as PackedScene).instantiate() as Enemy
	brood.data = load("res://levels/cave/brood_data.tres").duplicate()
	_field.add_child(brood)
	await _frames(120)
	assert_true(is_equal_approx(brood.get_taken_mult(), 1.0), "A cocoon alone takes full damage")
	var warder := _spawn("ice_giant", Vector3(6.0, 0.0, 0.0))
	await _frames(3)
	assert_true(brood.get_taken_mult() < 0.5, "Beside the giant it takes far less")
	await _frames(240)
	assert_true(warder.global_position.distance_to(brood.global_position) < 4.0, "The giant walks up and guards it")
	assert_true(brood.go_with_boss() and brood.is_dead and not brood.is_in_group(&"enemy"),
			"No cull takes it, but it falls in with the boss of its wave")


func test_brood_rolls() -> void:
	print("\n[GROUP 18] Cocoon rolls")
	var director: GDScript = load("res://levels/cave/brood_director.gd")
	var firsts := {}
	var counts := {}
	var spaced := true
	var early_most := 0
	var rng := RandomNumberGenerator.new()
	for i in 300:
		firsts[director.first_wave(i)] = true
		rng.seed = i
		var count: int = director.roll_count(rng, 8)
		counts[count] = true
		early_most = maxi(early_most, director.roll_count(rng, 3))
		var times: Array = director.hatch_times(rng, 3)
		times.sort()
		spaced = spaced and times[0] >= 9.0 and times[1] - times[0] >= 5.0 and times[2] - times[1] >= 5.0
	assert_true(firsts.keys().all(func(wave: int) -> bool: return wave >= 2 and wave <= 4) and firsts.size() == 3,
			"Runs start their cocoons on different waves, 2 to 4")
	assert_true(counts.size() == 3, "A late wave drops one, two or three")
	assert_true(early_most == 2, "Never three cocoons early")
	assert_true(spaced, "Cocoons of a wave split well apart")


func test_hazard_room_targets() -> void:
	print("\n[GROUP 19] Hazard room targets")
	var director: GDScript = load("res://levels/cave/brood_director.gd")
	assert_true(director.cocoon_hp(300) < director.cocoon_hp(1200) and director.cocoon_hp(0) == 140
			and director.cocoon_hp(99999) == 500, "A cocoon is tougher the more it carries")

	await _reset()
	var fort := Node3D.new()
	fort.add_to_group(&"fortress")
	_field.add_child(fort)
	fort.global_position = Vector3(-30.0, 0.0, 0.0)
	var boss := _spawn("ice_golem", Vector3(8.0, 0.0, 0.0))
	boss.in_hazard_room = true
	boss.set(&"in_hazard_trial", true)
	_hero.remove_from_group(&"commander")
	boss.call(&"_push_on")
	boss.call(&"_find_default_target")
	await _frames(90)
	assert_true(boss.get(&"current_target") != fort and boss.call(&"_find_structure_target") == null,
			"A room boss never goes for the arena's Fortress")
	assert_true(Vector2(boss.global_position.x - 8.0, boss.global_position.z).length() < 0.5,
			"With nobody to fight it stays put")
	_hero.add_to_group(&"commander")
	fort.queue_free()


func test_open_spawn_zone() -> void:
	print("\n[GROUP 20] The demon gate's zone")
	var zone := Area3D.new()
	zone.add_to_group(&"spawn_zone")
	var shape := CollisionShape3D.new()
	shape.name = "CollisionShape3D"
	var box := BoxShape3D.new()
	box.size = Vector3(8.0, 4.0, 14.0)
	shape.shape = box
	zone.add_child(shape)
	_field.add_child(zone)
	zone.global_position = Vector3(60.0, 2.0, 0.0)
	var outside := Vector3(50.0, 0.1, 0.0)
	var inside := Vector3(60.0, 0.1, 0.0)
	_hero.global_position = inside
	_hero.call(&"_keep_out_of_spawn_zones", outside)
	assert_true(_hero.global_position.x < 55.0, "A spawn zone turns the commander back")
	zone.set_meta(&"commander_may_enter", true)
	_hero.global_position = inside
	_hero.call(&"_keep_out_of_spawn_zones", outside)
	assert_true(_hero.global_position.x > 55.0, "An open one does not")
	var level: Node = (load("res://levels/cave/cave_level.tscn") as PackedScene).instantiate()
	assert_true(level.get_node("SpawnMain").get_meta(&"commander_may_enter", false), "The cave's gate zone is open")
	level.free()
	zone.free()


## Without floor to path on there, the room boss walks toward the cavern's navmesh for ever.
func test_trial_room_navmesh() -> void:
	print("\n[GROUP 21] The trial room's floor")
	var level: Node = (load("res://levels/cave/cave_level.tscn") as PackedScene).instantiate()
	var room := (level.get_node("HazardRoom") as Node3D).position
	for name: String in ["cave_navmesh", "cave_navmesh_large"]:
		var mesh := load("res://levels/cave/%s.tres" % name) as NavigationMesh
		var inside := Array(mesh.get_vertices()).filter(
				func(at: Vector3) -> bool: return Vector2(at.x - room.x, at.z - room.z).length() < 17.0)
		assert_true(inside.size() >= 8, "%s covers the trial room" % name)
	level.free()


func test_gate_walls_and_stalls() -> void:
	print("\n[GROUP 22] The gate, the wall's stages and the stalls")
	await _reset()
	var level: Node3D = (load("res://levels/cave/cave_level.tscn") as PackedScene).instantiate()
	add_child(level)
	await _frames(5)
	var fx := get_tree().get_first_node_in_group(&"fortress_damage_fx") as FortressDamageFx
	var model := get_tree().get_first_node_in_group(&"fortress_model")
	var doors := model.get_node(GateDoors.DOORS) as Node3D
	assert_true(doors.find_children("MergedStatic*", "", true, false).is_empty(),
			"No door part is fixed into a still mesh")
	var camp := level.get_node("Arena/Camp")
	var down: Array[int] = []
	for hp: int in [100, 75, 50, 25]:
		EventBus.fortress_hp_changed.emit(hp, 100, 0)
		await _frames(3)
		down.append((camp.get(&"_breaks") as Array).filter(
				func(entry: Dictionary) -> bool: return (entry["broken"] as Node3D).visible).size())
	assert_true(down == [0, 2, 4, 6], "Two more stretches of wall come down at each stage (%s)" % [down])
	var plank := doors.get_node("NorthLeaf/Plank2") as Node3D
	assert_true(not plank.transform.basis.is_equal_approx(Basis.IDENTITY), "The planks are knocked askew")
	assert_true(fx.stage == 3, "The last stage before it falls")
	assert_true(fx.timber and fx.chip_mesh().size.x > fx.chip_mesh().size.y * 4.0, "A timber wall sheds splinters")

	var area := TownArea.find(get_tree())
	var shop := TownMarkers.building_at(area.shop_point.global_position, get_tree())
	var box := shop.global_transform * shop.get_aabb()
	var ends_open := true
	for at: Vector3 in [area.shop_point.global_position, Vector3(box.position.x - 1.0, 0.0, box.get_center().z),
			Vector3(box.end.x + 1.0, 0.0, box.get_center().z), Vector3(box.get_center().x, 0.0, box.end.z + 0.4)]:
		ends_open = ends_open and area.stall_at(at) == TownArea.STALL_SHOP
	assert_true(ends_open, "The shop opens from its front and both ends")
	assert_true(area.stall_at(area.smithy_point.global_position) == TownArea.STALL_SMITHY, "The smithy from its front")
	assert_true(area.stall_at(area.entry_point.global_position) == TownArea.STALL_NONE, "Neither from the gate")
	level.queue_free()
	EventBus.fortress_hp_changed.emit(100, 100, 0)
	await _frames(3)


func test_haunted_armour() -> void:
	print("\n[GROUP 6] Haunted armour")
	await _reset()
	var armour := _spawn("haunted_armour", Vector3(4.0, 0.0, 0.0))
	await _frames(2)
	armour.rotation.y = -PI / 2.0
	var front := armour.take_damage(DamageInfo.new(100, Enums.DamageType.PHYSICAL, _hero))
	armour.rotation.y = PI / 2.0
	var behind := armour.take_damage(DamageInfo.new(100, Enums.DamageType.PHYSICAL, _hero))
	assert_true(front > 0 and front < behind * 0.3, "A hit from the front is nearly all blocked (%d against %d)" % [front, behind])
	var before := armour.rotation.y
	await _frames(10)
	assert_true(absf(angle_difference(before, armour.rotation.y)) <= 0.3, "It turns slowly")


func test_fallen_heroes() -> void:
	print("\n[GROUP 7] Fallen heroes")
	await _reset()
	var barbarian := _spawn("fallen_barbarian", Vector3(2.5, 0.0, 0.0))
	assert_true(await _until(func() -> bool: return barbarian.get(&"skill") == &"spin", 180), "The barbarian spins up close")
	assert_true(await _until(_hurt, 180), "The spin hits")
	assert_true(await _until(func() -> bool: return barbarian.get(&"skill") == &"", 180), "The spin ends")
	assert_true(is_zero_approx((barbarian.get_node(^"Model/Look") as Node3D).rotation.y),
			"It faces the way it walks again")
	await _reset()
	var mage := _spawn("frost_mage", Vector3(2.5, 0.0, 0.0))
	assert_true(await _until(func() -> bool: return mage.global_position.distance_to(_hero.global_position) > 6.0, 90),
			"The mage blinks away when rushed")
	assert_true(await _until(_hurt, 300), "Its frost lands where the commander stands")


func test_ice_bones() -> void:
	print("\n[GROUP 8] Ice bones")
	await _reset()
	_hero.remove_meta(&"cave_chill")
	_spawn("ice_bones", Vector3(1.5, 0.0, 0.0))
	assert_true(await _until(func() -> bool: return _hero.status.strength(StatusComponent.SLOW) > 0.0, 240),
			"Its blow chills")
	var frozen := await _until(func() -> bool: return _hero.status.strength(StatusComponent.STUN) > 0.0, 360)
	assert_true(frozen, "The third blow freezes")


func test_spider_rider() -> void:
	print("\n[GROUP 9] Spider rider")
	await _reset()
	var waves := WaveManager.new()
	add_child(waves)
	var rider := _spawn("spider_rider", Vector3(8.0, 0.0, 0.0))
	waves.register_wave_unit(rider)
	assert_true(await _until(_hurt, 240), "It shoots from range")
	rider.take_damage(100000)
	assert_true(waves.enemies_alive == 1, "The archer counts for the wave before the spider is gone")
	await _frames(3)
	assert_true(_alive(&"frost_archer").size() == 1, "The archer drops off the dead spider")
	waves.queue_free()


func test_snow_troll() -> void:
	print("\n[GROUP 10] Snow troll")
	await _reset()
	var troll := _spawn("snow_troll", Vector3(4.0, 0.0, 0.0))
	assert_true(await _until(func() -> bool: return troll.get(&"skill") == &"frenzy", 180), "It goes into a frenzy")
	assert_true(await _until(_hurt, 300), "Its pounds hit")
	assert_true(await _until(func() -> bool: return troll.get(&"skill") == &"", 420), "The frenzy ends")

	await _reset(Vector3(-30.0, 0.0, 0.0))
	troll = _spawn("snow_troll", Vector3.ZERO)
	await _frames(10)
	troll.take_damage(100)
	var low: int = troll.health.hp
	await _frames(60)
	assert_true(troll.health.hp == low, "No healing right after a blow")
	await _frames(200)
	assert_true(troll.health.hp > low, "Left alone it heals")

func test_attack_flair() -> void:
	print("\n[GROUP 11] Attack flair")
	await _reset()
	var armour := _spawn("haunted_armour", Vector3(1.6, 0.0, 0.0))
	var model := armour.get_node(^"Model") as Node3D
	assert_true(await _until(func() -> bool: return model.rotation.x < -0.1, 240), "The body rears back to swing")
	assert_true(await _until(func() -> bool: return model.rotation.x > 0.1, 120), "And drives into the blow")
	assert_true(await _until(func() -> bool: return absf(model.rotation.x) < 0.01, 180), "Then stands again")


func test_spider_death() -> void:
	print("\n[GROUP 12] Spider death")
	await _reset(Vector3(-30.0, 0.0, 0.0))
	var spider := _spawn("spider", Vector3.ZERO)
	var look := spider.get_node(^"Model/Look") as Node3D
	if look.get_node_or_null(^"Pack") == null:
		# Without the bought monster pack a block stands in, with no body to turn over.
		print("  [SKIP] the spider's model is not on this machine")
		return
	await _frames(5)
	spider.take_damage(100000)
	# The body goes soon after, so this looks while it is still there.
	assert_true(await _until(func() -> bool: return is_instance_valid(look) and absf(absf(look.rotation.z) - PI) < 0.05, 60),
			"A dead spider lies on its back")


func test_committed_skills_and_walls() -> void:
	print("\n[GROUP 13] Skills that are seen through, and walls")
	await _reset()
	var giant := _spawn("ice_giant", Vector3(2.8, 0.0, 0.0))
	assert_true(await _until(func() -> bool: return giant.get(&"skill") == &"slam", 240), "The giant raises its slam")
	for i in 20:
		var blow := DamageInfo.new(1, Enums.DamageType.PHYSICAL, _hero, 3.0, Vector3.RIGHT)
		blow.poise_damage = 5
		giant.take_damage(blow)
		await _frames(2)
	assert_true(giant.get(&"skill") == &"slam", "Blows do not break the slam off")
	assert_true(await _until(func() -> bool: return giant.get(&"skill") == &"", 180), "It is seen through")
	await _frames(150)
	assert_true(giant.get(&"skill") == &"", "A breather before the next skill")

	await _reset(Vector3(-9.5, 0.0, 0.0))
	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.0, 3.0, 12.0)
	shape.shape = box
	shape.position.y = 1.5
	wall.add_child(shape)
	wall.collision_layer = 1
	wall.position = Vector3(-1.0, 0.0, 0.0)
	_field.add_child(wall)
	var mage := _spawn("frost_mage", Vector3.ZERO)
	assert_true(await _until(func() -> bool: return mage.get(&"holding_ground"), 120), "The mage closes on the fox")
	assert_true(await _until(func() -> bool: return float(mage.get(&"_blocked_left")) > 0.0, 420),
			"Against a wall it gives up its own walk")
	wall.queue_free()


## The spot a leap was aimed at, and how far from it the leaper came down.
func _leap_miss(unit: Enemy, frames: int) -> float:
	if not await _until(func() -> bool: return unit.get(&"skill") == &"leap", frames):
		return INF
	var mark: Vector3 = unit.get(&"_landing")
	await _until(func() -> bool: return unit.get(&"skill") != &"leap", 120)
	return Vector2(unit.global_position.x - mark.x, unit.global_position.z - mark.z).length()


func test_leaps_get_there() -> void:
	print("\n[GROUP 14] Leaps")
	await _reset()
	var spiders: Array[Enemy] = []
	for z in [-2.0, 0.0, 2.0]:
		spiders.append(_spawn("spider", Vector3(5.0, 0.0, z)))
	var hp: int = _hero.health.hp
	assert_true(await _until(func() -> bool:
		return spiders.any(func(spider: Enemy) -> bool: return spider.get(&"skill") == &"leap"), 240), "A spider of the pack leaps")
	assert_true(await _until(func() -> bool: return _hero.health.hp < hp, 90), "And the leap reaches the commander")

	await _reset()
	var rider := _spawn("spider_rider", Vector3(2.5, 0.0, 0.0))
	var miss := await _leap_miss(rider, 240)
	assert_true(miss < 0.5 and rider.global_position.distance_to(_hero.global_position) > 6.8,
			"Rushed, the rider lands well away")


func test_commander_left_be() -> void:
	print("\n[GROUP 15] The campaign's targeting")
	await _reset()
	var barbarian := _spawn("fallen_barbarian", Vector3(2.5, 0.0, 0.0), null, false)
	await _frames(180)
	assert_true(barbarian.get(&"skill") == &"", "A unit not after the commander uses no skill on it")
	barbarian.apply_commander_taunt(_hero, 6.0)
	assert_true(await _until(func() -> bool: return barbarian.get(&"skill") == &"spin", 180),
			"Turned on the commander, it does")


## The cave mode: it has its own run scene, and all its waves name monsters it can field.
func test_cave_mode() -> void:
	print("\n[GROUP 16] Cave mode")
	var mode := GameModeData.load_mode(GameModeData.CAVE)
	assert_true(mode.id == GameModeData.CAVE and mode.needs_campaign and mode.ends_at_victory,
			"It opens after the campaign and ends at its victory")
	assert_true(mode.gold_mult < 1.0 and mode.boss_mithril_drop == 2
			and is_equal_approx(mode.enemy_hp_mult, 1.15) and mode.boss_hp_scale.size() == GameConfig.victory_wave
			and mode.boss_hp_scale[5] < mode.boss_hp_scale[-1],
			"Less gold and Mithril than the campaign, tougher enemies, bosses that grow toward the end")
	var before := RunLoader.mode_id
	RunLoader.mode_id = GameModeData.CAVE
	assert_true(RunLoader.scene_path() == RunLoader.CAVE_SCENE and RunLoader.is_run_scene(RunLoader.CAVE_SCENE),
			"Picking it loads the cave's run")
	RunLoader.mode_id = before
	var scene := (load(RunLoader.CAVE_SCENE) as PackedScene).instantiate()
	var game: Dictionary = (load("res://levels/cave/cave_game.gd") as GDScript).get_script_constant_map()
	var run := (load(RunLoader.CAVE_SCENE) as PackedScene).instantiate()
	# What _enter_tree sets on the spawner, without starting a run.
	run.call(&"_enter_tree")
	assert_true((run.get_node(^"Gameplay/WaveManager") as WaveManager).hidden_boss_id == &"",
			"No Necromancer: the last wave is the win")
	run.free()
	RunLoader.take()
	RunLoader.mode_id = before
	scene.free()
	var waves := WaveManager.new()
	waves.wave_script = game.WAVES
	waves.wave_table = game.TABLE
	waves.enemy_scenes.merge(game.UNITS, true)
	waves.boss_scenes.merge(game.BOSSES, true)
	var bad: PackedStringArray = []
	for wave in range(1, GameConfig.victory_wave + 1):
		var types := {}
		for row: Dictionary in waves.wave_script.get_wave(wave):
			var id: StringName = row.enemy_type
			types[id] = true
			if waves.boss_scenes.has(id):
				continue
			if not game.UNITS.has(id) or waves.get_enemy_data(id) == null or EnemyTraits.data_of(id) == null \
					or not ResourceLoader.exists("res://art/cards/portraits/%s.png" % id):
				bad.append("w%d %s" % [wave, id])
		if types.is_empty() or types.size() > GameConfig.wave_max_enemy_types:
			bad.append("w%d has %d types" % [wave, types.size()])
		if waves.generate_wave_composition(wave, 7).is_empty():
			bad.append("w%d is empty" % wave)
	assert_true(bad.is_empty(), "Every wave fields known monsters, five types at most %s" % ", ".join(bad))
	var odd: PackedStringArray = []
	for wave in range(1, GameConfig.victory_wave + 1):
		var plain := 0
		for row: Dictionary in waves.wave_script.get_wave(wave):
			var id: StringName = row.enemy_type
			plain += 1
			if id in [&"ice_giant", &"bulwark"]:
				odd.append("w%d %s" % [wave, id])
		if plain > 5:
			odd.append("w%d has %d kinds" % [wave, plain])
		# No wave pours out one dangerous type: the frost archers and the spider riders come few at a time.
		for row: Dictionary in waves.wave_script.get_wave(wave):
			var most: int = {&"frost_archer": 4, &"spider_rider": 3}.get(row.enemy_type, 999)
			if row.count > most:
				odd.append("w%d sends %d %s" % [wave, row.count, row.enemy_type])
	assert_true((mode.boss_pool + [mode.final_boss]).all(func(id: StringName) -> bool: return game.BOSSES.has(id)),
			"Every boss it can send is one of the cave's own")
	assert_true(odd.is_empty(), "Five kinds a wave at most, few archers and riders, no giants or Bulwark %s" % ", ".join(odd))
	waves.free()


func test_ice_golem() -> void:
	print("\n[GROUP 17] Ice golem")
	await _reset()
	var golem := _spawn("ice_golem", Vector3(4.0, 0.0, 0.0)) as BossEnemy
	assert_true(golem != null and golem.data.id == &"ice_golem" and golem.health.max_hp > 1000, "It is a boss")
	assert_true(await _until(func() -> bool: return golem.get(&"move") in [&"golem_slam", &"golem_sweep"], 240),
			"Up close it slams or sweeps")
	assert_true(await _until(_hurt, 240), "The blow lands on a commander that stands there")

	await _reset()
	golem = _spawn("ice_golem", Vector3(13.0, 0.0, 0.0)) as BossEnemy
	assert_true(await _until(func() -> bool: return golem.get(&"move") == &"golem_throw", 300),
			"From afar it throws ice")
	assert_true(await _until(_hurt, 240), "Where it lands it hurts")
	assert_true(not get_tree().get_nodes_in_group(&"frost_pool").is_empty(), "And leaves frozen ground")

	await _reset()
	golem = _spawn("ice_golem", Vector3(5.0, 0.0, 0.0)) as BossEnemy
	await _frames(10)
	golem.take_damage(DamageInfo.new(golem.current_armor_hp * 4))
	assert_true(golem.current_phase == Enums.BossPhase.TRANSITION, "Breaking the armour staggers it")
	assert_true(await _until(func() -> bool: return golem.get(&"move") == &"golem_erupt", 420),
			"Cracked, it erupts in rings")
	_hero.health.hp = _hero.health.max_hp
	assert_true(await _until(_hurt, 300), "The rings reach the commander")
	golem.take_damage(DamageInfo.new(golem.current_core_hp * 4))
	assert_true(golem.is_dead, "It dies when its core is gone")


func test_cave_bosses() -> void:
	print("\n[GROUP 23] The cave's bosses")
	# The commander only moves with a camera on it, and the jailer's chain has to move it.
	var camera := Camera3D.new()
	add_child(camera)
	camera.global_position = Vector3(0.0, 20.0, 12.0)
	camera.look_at(Vector3.ZERO)
	camera.make_current()
	await _reset()
	var x := -20.0
	for id in ["cave_jailer", "cave_shield", "cave_priest", "cave_crystal", "cave_abyss"]:
		var made := _spawn(id, Vector3(x, 0.0, -20.0), null, false) as BossEnemy
		x += 8.0
		await _frames(3)
		if _lacks_model(id):
			assert_true(made != null and made.data.id == StringName(id) and made.health.max_hp > 1000, "%s is a boss" % id)
			continue
		assert_true(made != null and made.data.id == StringName(id) and made.health.max_hp > 1000
				and made.anim_player != null and made.anim_player.is_playing(), "%s is a boss with a body" % id)
		assert_true(not made.find_children("Growth_*", "BoneAttachment3D", true, false).is_empty(),
				"%s wears what grows on it" % id)

	# The jailer.
	await _reset()
	var boss := _spawn("cave_jailer", Vector3(10.0, 0.0, 0.0)) as BossEnemy
	assert_true(await _until(func() -> bool: return boss.get(&"move") == &"jailer_chain", 300), "From afar it casts its chain")
	assert_true(await _until(func() -> bool: return boss.get(&"move") == &"jailer_stomp", 240), "Hooked, it stamps")
	assert_true(Vector2(_hero.global_position.x - boss.global_position.x, _hero.global_position.z
			- boss.global_position.z).length() < 4.5, "The chain drags the commander to its feet")
	_hero.health.hp = _hero.health.max_hp
	assert_true(await _until(_hurt, 120), "The stamp lands")

	# The shields.
	await _reset()
	boss = _spawn("cave_shield", Vector3(9.0, 0.0, 0.0)) as BossEnemy
	await _frames(5)
	boss.call(&"face", Vector3.ZERO) if boss.has_method(&"face") else boss.set(&"rotation", Vector3(0.0, -PI * 0.5, 0.0))
	var front := Node3D.new()
	_field.add_child(front)
	front.global_position = Vector3.ZERO
	var behind := Node3D.new()
	_field.add_child(behind)
	behind.global_position = Vector3(20.0, 0.0, 0.0)
	var from_front := DamageInfo.new(100)
	from_front.source = front
	var from_behind := DamageInfo.new(100)
	from_behind.source = behind
	assert_true(boss.get_taken_mult(from_front) < 0.5 and boss.get_taken_mult(from_behind) >= 1.0,
			"Its shields take the blows from the front")
	assert_true(await _until(func() -> bool: return boss.get(&"move") == &"shield_charge", 400), "From afar it charges")
	assert_true(not (boss.get(&"pillars") as Array).is_empty(), "Rocks fall for it to crash into")
	var pillar: Node3D = load("res://levels/cave/enemies/rock_pillar.gd").new()
	_field.add_child(pillar)
	pillar.global_position = boss.global_position.lerp(Vector3.ZERO, 0.4) * Vector3(1.0, 0.0, 1.0)
	(boss.get(&"pillars") as Array).append(pillar)
	_hero.global_position = Vector3(0.0, 0.1, 9.0)
	assert_true(await _until(func() -> bool: return boss.get(&"move") == &"shield_dazed", 240), "Led into a rock it lies dazed")
	assert_true(boss.get_taken_mult(from_front) > 1.0, "Dazed, it is open from the front too")

	# The high priest.
	await _reset()
	boss = _spawn("cave_priest", Vector3(6.0, 0.0, 0.0)) as BossEnemy
	assert_true(await _until(func() -> bool: return boss.get(&"move") == &"priest_tide", 420), "It calls the tide")
	assert_true(await _until(_hurt, 300), "A half of the ground goes off on the commander who stays")
	_hero.health.hp = _hero.health.max_hp
	assert_true(await _until(func() -> bool: return (boss.get(&"cocoons") as Array).size() == 3, 900), "It hangs three cocoons")
	assert_true(boss.get_taken_mult() < 0.5, "While they stand it is warded")
	for cocoon: Enemy in (boss.get(&"cocoons") as Array).duplicate():
		cocoon.take_damage(DamageInfo.new(99999))
	await _frames(40)
	assert_true(boss.get_taken_mult() >= 1.0, "Breaking them drops the ward")

	# The crystal golem.
	await _reset()
	var tower := CANNON.instantiate() as Node3D
	_field.add_child(tower)
	tower.global_position = Vector3(12.0, 0.0, 6.0)
	boss = _spawn("cave_crystal", Vector3(8.0, 0.0, 0.0)) as BossEnemy
	var shot := DamageInfo.new(100)
	shot.typeless = true
	for wave: int in [5, 18]:
		boss.spawn_wave = wave
		assert_true(is_equal_approx(boss.get_taken_mult(shot), 0.3) and is_equal_approx(boss.get_taken_mult(DamageInfo.new(100, Enums.DamageType.PHYSICAL, _hero)), 1.0),
				"On wave %d it takes 30%% of a tower's shot and the whole of the commander's blow" % wave)
	assert_true(await _until(func() -> bool: return (boss.get(&"crystals") as Array).size() == 3, 600), "It plants three crystals")
	await _frames(40)
	assert_true(boss.get_taken_mult() < 0.5, "They armour it")
	assert_true(tower.call(&"get_fire_rate_mult") < 0.2, "And choke a tower")
	var planted: Array = (boss.get(&"crystals") as Array).duplicate()
	assert_true(planted.all(func(crystal: Node3D) -> bool: return _link_reaches(crystal, boss)), "Each feeds it through a line of mana")
	boss.global_position += Vector3(1.5, 0.0, 1.0)
	await _frames(3)
	assert_true(planted.all(func(crystal: Node3D) -> bool: return _link_reaches(crystal, boss)), "The lines follow it")
	var link: Variant = planted[0].get_node(^"ManaLink")
	planted[0].take_damage(DamageInfo.new(99999))
	await _frames(3)
	assert_true(not is_instance_valid(link) and boss.get_taken_mult() < 0.5, "One smashed: its line is gone, the shell holds")
	for crystal: Enemy in (boss.get(&"crystals") as Array).duplicate():
		crystal.take_damage(DamageInfo.new(99999))
	await _frames(90)
	assert_true(boss.get_taken_mult() >= 1.0 and tower.call(&"get_fire_rate_mult") > 0.9, "Smashed, both are free")

	# Left alone the crystals run out.
	await _reset()
	boss = _spawn("cave_crystal", Vector3(8.0, 0.0, 0.0)) as BossEnemy
	assert_true(await _until(func() -> bool: return (boss.get(&"crystals") as Array).size() == 3, 600), "It plants them again")
	var stood := {"frames": 0}
	var paid := [0]
	var on_died := func(_type: StringName, _wave: int, gold: int, xp: float, _mithril: int, _pos: Vector3, _killer: StringName, _hero_hit: bool, _hazard: bool) -> void:
		paid[0] += gold + roundi(xp)
	EventBus.enemy_died.connect(on_died)
	await _until(func() -> bool:
		stood.frames += 1
		_hero.health.hp = _hero.health.max_hp
		return boss.get_taken_mult() >= 1.0, 2400)
	EventBus.enemy_died.disconnect(on_died)
	var limit: float = (load("res://levels/cave/enemies/anchor_data.tres") as CaveAnchorData).crystal_seconds
	assert_true(limit == 30.0 and absf(stood.frames / 60.0 - limit) < 0.5, "Nobody smashes them: the shell lasts %.1f s of %.0f" % [stood.frames / 60.0, limit])
	assert_true(paid[0] == 0, "Run out, they pay nothing")

	# The lord of the abyss.
	await _reset()
	boss = _spawn("cave_abyss", Vector3(11.0, 0.0, 0.0)) as BossEnemy
	assert_true(await _until(func() -> bool: return boss.get(&"move") == &"abyss_stalactite", 420), "Stalactites are marked")
	assert_true(await _until(_hurt, 240), "They fall on the commander's circle")
	_hero.health.hp = _hero.health.max_hp
	_hero.global_position = boss.global_position + Vector3(-4.0, 0.1, 0.0)
	assert_true(await _until(func() -> bool: return boss.get(&"move") == &"abyss_lash", 900), "Its chains sweep round")
	assert_true(await _until(_hurt, 240), "The sweep lands")
	boss.take_damage(DamageInfo.new(boss.current_armor_hp * 4))
	await _frames(5)
	boss.take_damage(DamageInfo.new(boss.current_core_hp / 2))
	await _frames(10)
	assert_true(boss.get(&"dark"), "At half health the floor goes dark")
	boss.take_damage(DamageInfo.new(99999))
	assert_true(boss.is_dead, "It dies")
	await _reset()
	camera.queue_free()


func _boss_camera() -> Camera3D:
	var camera := Camera3D.new()
	add_child(camera)
	camera.global_position = Vector3(0.0, 20.0, 12.0)
	camera.look_at(Vector3.ZERO)
	camera.make_current()
	return camera


func _apart(boss: Node3D) -> float:
	return Vector2(_hero.global_position.x - boss.global_position.x, _hero.global_position.z - boss.global_position.z).length()


## The move key that takes the commander straight away from from, for this test's camera.
func _run_from(from: Vector3) -> Vector2:
	var camera := get_viewport().get_camera_3d()
	var away := _hero.global_position - from
	away.y = 0.0
	away = away.normalized()
	var ahead := Vector3(-camera.global_basis.z.x, 0.0, -camera.global_basis.z.z).normalized()
	return Vector2(away.dot(ahead.cross(Vector3.UP)), -away.dot(ahead))


func test_boss_feel() -> void:
	print("\n[GROUP 23b] The bosses' blows: fair to dodge, and smooth")
	var camera := _boss_camera()
	var input: CommanderInput = _hero.get(&"_cmd_input")
	# Hooked, running all the way does not clear the stamp and a dash does.
	for dashes: bool in [false, true]:
		await _reset()
		var jailer := _spawn("cave_jailer", Vector3(10.0, 0.0, 0.0)) as BossEnemy
		await _until(func() -> bool: return jailer.get(&"_caught"), 400)
		await _until(func() -> bool:
			input.guided_move = _run_from(jailer.global_position)
			return jailer.get(&"move") == &"jailer_stomp", 60)
		assert_true(_apart(jailer) < 3.3, "Running against the chain does not hold it off (%.1f m)" % _apart(jailer))
		_hero.health.hp = _hero.health.max_hp
		# A moment to react.
		for i in 18:
			input.guided_move = _run_from(jailer.global_position)
			await _frames(1)
		if dashes:
			input.register_press(&"dodge")
		await _until(func() -> bool:
			input.guided_move = _run_from(jailer.global_position)
			return jailer.get(&"_strikes") == 1 or jailer.get(&"move") != &"jailer_stomp", 90)
		await _frames(2)
		assert_true(_hurt() != dashes, "Dashing clears the stamp" if dashes else "Running alone does not")
		input.guided_move = Vector2.ZERO
	# No blow jumps the body from one frame to the next.
	await _reset()
	var shield := _spawn("cave_shield", Vector3(3.0, 0.0, 0.0)) as BossEnemy
	await _frames(5)
	for id: StringName in [&"shield_bash", &"giant_swing"]:
		var boss := shield if id == &"shield_bash" else _spawn("cave_jailer", Vector3(3.0, 0.0, 6.0)) as BossEnemy
		await _frames(2)
		boss.call(&"start_move", id, _hero)
		var model := boss.get_node(^"Model") as Node3D
		var most := 0.0
		var before := model.transform
		for i in 130:
			await _frames(1)
			most = maxf(most, maxf(model.position.distance_to(before.origin),
					model.basis.get_rotation_quaternion().angle_to(before.basis.get_rotation_quaternion())))
			before = model.transform
			if boss.get(&"move") != id and not boss.get(&"_settling"):
				break
		assert_true(most > 0.02 and most < 0.3, "%s moves the body smoothly (%.2f a frame at most)" % [id, most])
	# Pressed against a wall, the commander dodges out through the boss.
	await _reset()
	shield = _spawn("cave_shield", Vector3(2.0, 0.0, 0.0)) as BossEnemy
	await _frames(3)
	shield.hazard_hold = true
	_hero.global_position = shield.global_position + Vector3(-1.75, 0.0, 0.0)
	await _frames(100)
	input.guided_move = -_run_from(shield.global_position)
	_hero.call(&"ready_dodge_now")
	input.register_press(&"dodge")
	await _frames(24)
	input.guided_move = Vector2.ZERO
	assert_true(_hero.global_position.x > shield.global_position.x, "A dodge goes through the boss's body")
	await _reset()
	camera.queue_free()


## A strip of floor mesh from x = from to x = to, gone with the field.
func _add_floor_mesh(from: float, to: float) -> void:
	var mesh := NavigationMesh.new()
	mesh.vertices = PackedVector3Array([Vector3(from, 0.0, -6.0), Vector3(to, 0.0, -6.0),
			Vector3(to, 0.0, 6.0), Vector3(from, 0.0, 6.0)])
	mesh.add_polygon(PackedInt32Array([0, 1, 2, 3]))
	var region := NavigationRegion3D.new()
	region.navigation_mesh = mesh
	_field.add_child(region)


## A whirl cut short leaves the jailer no turns to unwind.
func test_jailer_whirl_turn() -> void:
	print("\n[GROUP 23d] The jailer's whirl turn")
	await _reset()
	var boss := _spawn("cave_jailer", Vector3(3.0, 0.0, 0.0)) as BossEnemy
	await _frames(2)
	boss.call(&"start_move", &"jailer_whirl", _hero)
	var model := boss.get_node(^"Model") as Node3D
	var most := 0.0
	while boss.get(&"move") == &"jailer_whirl" and boss.get(&"move_time") < 2.0:
		await _frames(1)
		_hero.health.hp = _hero.health.max_hp
		most = maxf(most, absf(model.rotation.y))
	assert_true(most > 0.5 and most <= PI + 0.001, "Its body turns within half a turn (%.1f rad)" % most)
	boss.stop_attack_sequence()
	await _reset()


## Each boss's armour break: its own clip, the burst at its moment in an unstaged fight, and staged,
## the battle standing still until all comes back.
func test_break_cutscene() -> void:
	print("\n[GROUP 23e] The armour breaks, plain and staged")
	var cutscene_script := preload("res://levels/cave/enemies/boss_break_cutscene.gd")
	var cues: Dictionary = preload("res://audio/skill_sfx.gd").BREAK_CUES
	var wanted: Array[StringName] = []
	for style: StringName in preload("res://levels/cave/enemies/break_fx.gd").STYLES:
		wanted.append_array([StringName("break_%s" % style), StringName("break_charge_%s" % style)])
	for cue in wanted:
		assert_true(cues.has(cue) and ResourceLoader.exists("res://audio/sfx/boss_break/%s.ogg" % cue),
				"%s is there" % cue)
	for unit: String in ["ice_golem", "cave_jailer", "cave_shield", "cave_priest", "cave_crystal", "cave_abyss"]:
		if _lacks_model(unit):
			continue
		for staged: bool in [false, true]:
			await _reset()
			var camera := _boss_camera()
			var reactions := HitReactionManager.new()
			_field.add_child(reactions)
			reactions.set(&"_reduce_flash", false)
			var boss := _spawn(unit, Vector3(8.0, 0.0, 0.0)) as BossEnemy
			await _frames(2)
			boss.lose_current_hp_share(float(boss.current_armor_hp) / (boss.current_armor_hp + boss.current_core_hp))
			var clip: StringName = boss.anim_player.current_animation
			var at: float = boss.call(&"break_burst_at")
			if not staged:
				assert_true(String(clip).ends_with("/Break") and at > 1.0, "%s breaks in its own way (%s)" % [unit, clip])
				await _frames(int(at * 60.0) - 10)
				assert_true(boss.call(&"is_burst_due"), "%s: the burst waits for its moment" % unit)
				await _frames(20)
				assert_true(not boss.call(&"is_burst_due"), "%s: and comes" % unit)
			else:
				var stage := cutscene_script.new()
				_field.add_child(stage)
				# A blow that lands as the armour goes: lose_current_hp_share itself flashes nothing.
				reactions.call(&"_on_damaged", 1, null, boss)
				assert_true(reactions.is_flashing(boss), "%s: the blow flashes it" % unit)
				stage.play(boss)
				var white := HitReactionManager.body_meshes(boss).filter(func(mesh: GeometryInstance3D) -> bool:
					return mesh.material_overlay == reactions.flash_material)
				assert_true(white.is_empty(), "%s staged: the flash does not stay on it (%d meshes)" % [unit, white.size()])
				assert_true(get_tree().paused and get_viewport().get_camera_3d() != camera,
						"%s staged: the battle stands and the view is the cutscene's" % unit)
				for i in 50:
					await get_tree().process_frame
				assert_true(boss.call(&"is_burst_due"), "%s staged: the burst waits for its moment" % unit)
				var effect: Node3D = boss.call(&"break_effect")
				var own := "breaks/%s.gd" % boss.call(&"break_style")
				assert_true(effect != null and (effect.get_script() as Script).resource_path.ends_with(own),
						"%s staged: the break is its own" % unit)
				assert_true(effect != null and float(effect.get(&"_charge")) > 0.2,
						"%s staged: the armour gathers while the battle stands still" % unit)
				var frames := 50
				while stage.playing and frames < 600:
					await get_tree().process_frame
					frames += 1
				assert_true(frames > 180 and frames < 360, "%s staged: it takes its time (%.1f s)" % [unit, frames / 60.0])
				assert_true(not stage.playing and not get_tree().paused and not boss.call(&"is_burst_due")
						and get_viewport().get_camera_3d() == camera and _hero.visible,
						"%s staged: burst, and the battle and the view come back" % unit)
				stage.queue_free()
			assert_true(await _until(func() -> bool: return boss.current_phase == Enums.BossPhase.EXPOSED, 180),
					"%s: its second phase starts" % unit)
			camera.queue_free()
			reactions.queue_free()
	await _reset()


func test_enrage_show() -> void:
	print("\n[GROUP 23f] A boss that came bare goes through its break at its Enrage")
	for unit: String in ["ice_golem", "cave_jailer"]:
		if _lacks_model(unit):
			continue
		await _reset()
		var boss := _spawn(unit, Vector3(8.0, 0.0, 0.0)) as BossEnemy
		# As the spawner does it on wave 5: no armour.
		boss.apply_wave_scale(1.0, 1.0, 1.0, 5)
		await _frames(30)
		assert_true(boss.armorless and boss.break_effect() == null, "%s: bare on wave 5, nothing breaks yet" % unit)
		var look := boss.get_node(^"Model/Look")
		var glow := func() -> float:
			var material: ShaderMaterial = look.get(&"_material")
			return float(material.get_shader_parameter(&"glow_energy")) if material != null else -1.0
		var calm: float = glow.call() if unit == "ice_golem" else 0.0
		var speed := boss.speed_multiplier
		var hp: int = boss.health.hp
		EventBus.boss_enraged.emit()
		assert_true(await _until(func() -> bool: return boss.break_effect() != null, 300),
				"%s: its Enrage sets the break off" % unit)
		var at := boss.global_position
		assert_true(String(boss.anim_player.current_animation).ends_with("/Break"), "%s: with its break clip" % unit)
		await _frames(30)
		assert_true(boss.global_position.distance_to(at) < 0.05 and boss.get(&"move") == &"", "%s: it stands for it" % unit)
		assert_true(boss.current_phase == Enums.BossPhase.EXPOSED and boss.health.hp == hp
				and boss.take_damage(DamageInfo.new(5, Enums.DamageType.PHYSICAL, _hero)) > 0,
				"%s: no new phase, and open to blows as ever" % unit)
		assert_true(await _until(func() -> bool: return not boss.call(&"is_burst_due"), 180), "%s: it bursts" % unit)
		await _frames(120)
		assert_true(float(boss.get(&"_enrage_show_left")) <= 0.0
				and not String(boss.anim_player.current_animation).ends_with("/Break"), "%s: then it goes on" % unit)
		assert_true(is_equal_approx(boss.speed_multiplier, speed * GameConfig.enrage_speed_mult),
				"%s: only the Enrage quickens it" % unit)
		if unit == "ice_golem" and calm >= 0.0:
			assert_true(glow.call() > calm, "The golem's crevices blaze from then on")
		await _until(func() -> bool: return boss.break_effect() == null, 240)
		boss.enter_enrage()
		await _frames(30)
		assert_true(boss.break_effect() == null, "%s: once only" % unit)
	# A stun or a hazard takes it over.
	await _reset()
	var stunned := _spawn("cave_jailer", Vector3(8.0, 0.0, 0.0)) as BossEnemy
	stunned.apply_wave_scale(1.0, 1.0, 1.0, 5)
	await _frames(5)
	stunned.enter_enrage()
	await _until(func() -> bool: return stunned.break_effect() != null, 300)
	stunned.hazard_stun_left = 0.5
	await _frames(2)
	assert_true(float(stunned.get(&"_enrage_show_left")) <= 0.0 and not stunned.call(&"is_burst_due"),
			"Stunned in the middle of it, the break ends burst")
	# The boss left on the arena for the Hazard room: its stand-in has the show.
	await _reset()
	var away := _spawn("ice_golem", Vector3(8.0, 0.0, 0.0)) as BossEnemy
	away.apply_wave_scale(1.0, 1.0, 1.0, 5)
	await _frames(5)
	away.set_away_in_hazard(true)
	away.enter_enrage()
	await _frames(5)
	away.set_away_in_hazard(false)
	await _frames(240)
	assert_true(away.break_effect() == null and float(away.get(&"_enrage_show_left")) <= 0.0,
			"Enraged while the fight is in the Hazard room, it shows nothing on the way back")
	# With armour the break belongs to the armour.
	await _reset()
	var armoured := _spawn("cave_shield", Vector3(8.0, 0.0, 0.0)) as BossEnemy
	await _frames(5)
	armoured.enter_enrage()
	await _frames(240)
	assert_true(armoured.is_enraged and armoured.break_effect() == null and not armoured.phase_broken,
			"An armoured boss enrages as before")
	await _reset()


func test_break_stage() -> void:
	print("\n[GROUP 23g] In a run the break is staged, on the arena and in the Hazard room")
	var cave_boss := preload("res://levels/cave/enemies/cave_boss.gd")
	for in_room: bool in [false, true]:
		await _reset()
		var camera := _boss_camera()
		var stage := preload("res://levels/cave/enemies/boss_break_cutscene.gd").new()
		stage.add_to_group(cave_boss.BREAK_STAGE)
		_field.add_child(stage)
		var boss := _spawn("cave_priest", Vector3(8.0, 0.0, 0.0)) as BossEnemy
		boss.in_hazard_room = in_room
		await _frames(5)
		TimeManager.set_time_scale(2)
		boss.lose_current_hp_share(float(boss.current_armor_hp) / (boss.current_armor_hp + boss.current_core_hp))
		await _frames(2)
		var where := "in the Hazard room" if in_room else "on the arena"
		assert_true(stage.playing and TimeManager.has_pause_reason(TimeManager.REASON_BOSS_BREAK)
				and TimeManager.get_time_scale() == 1 and get_viewport().get_camera_3d() != camera,
				"Breaking %s: the cutscene takes the view and holds the game at x1" % where)
		# The pause menu over it.
		TimeManager.request_pause(TimeManager.REASON_USER)
		await _frames(2)
		var held: float = stage.get(&"_time")
		await _frames(60)
		assert_true(is_equal_approx(stage.get(&"_time"), held) and not (stage.get(&"_bars") as CanvasLayer).visible,
				"%s: the pause menu holds the shot" % where)
		TimeManager.release_pause(TimeManager.REASON_USER)
		await _frames(50)
		var press := InputEventAction.new()
		press.action = &"pause"
		press.pressed = true
		stage._input(press)
		assert_true(not stage.playing and not get_tree().paused and TimeManager.get_time_scale() == 2
				and get_viewport().get_camera_3d() == camera and not boss.call(&"is_burst_due"),
				"%s: Esc skips it, and the game goes on at x2" % where)
		TimeManager.reset_time_scale()
		camera.queue_free()
		stage.queue_free()
	# With motion reduced the view cuts there and back.
	await _reset()
	var stage := preload("res://levels/cave/enemies/boss_break_cutscene.gd").new()
	stage.add_to_group(cave_boss.BREAK_STAGE)
	_field.add_child(stage)
	var camera := _boss_camera()
	GameState._settings[&"reduced_motion"] = true
	var boss := _spawn("cave_priest", Vector3(8.0, 0.0, 0.0)) as BossEnemy
	await _frames(5)
	boss.lose_current_hp_share(float(boss.current_armor_hp) / (boss.current_armor_hp + boss.current_core_hp))
	await _frames(5)
	assert_true(stage.playing and stage._cuts and get_tree().paused and boss.break_effect() != null,
			"Reduced motion: the break is staged all the same, with cuts")
	stage.stop()
	GameState._settings.erase(&"reduced_motion")
	camera.queue_free()
	stage.queue_free()
	await _reset()


## Counts the HUD key reaching the game.
class HudKeyProbe extends Node:
	var seen := 0

	func _unhandled_input(event: InputEvent) -> void:
		if event.is_action_pressed(&"toggle_hud"):
			seen += 1


func _press(action: StringName) -> void:
	var press := InputEventAction.new()
	press.action = action
	press.pressed = true
	get_viewport().push_input(press)


## A boss with its armour just gone and a stage beside it that has not been told to play.
func _broken_boss(unit: String) -> BossEnemy:
	var boss := _spawn(unit, Vector3(8.0, 0.0, 0.0)) as BossEnemy
	await _frames(5)
	boss.lose_current_hp_share(float(boss.current_armor_hp) / (boss.current_armor_hp + boss.current_core_hp))
	await _frames(2)
	return boss


func test_break_stage_edges() -> void:
	print("\n[GROUP 23i] The staged break gives back what it took, whatever cuts it short")
	var stage_script := preload("res://levels/cave/enemies/boss_break_cutscene.gd")
	for ending: String in ["held", "reset", "freed"]:
		await _reset()
		var camera := _boss_camera()
		var stage := stage_script.new()
		_field.add_child(stage)
		var probe := HudKeyProbe.new()
		probe.process_mode = Node.PROCESS_MODE_ALWAYS
		_field.add_child(probe)
		var boss := await _broken_boss("cave_priest")
		var model := boss.get_node(^"Model")
		TimeManager.set_time_scale(3)
		stage.play(boss)
		await _frames(10)
		assert_true(stage.playing, "%s: the shot runs" % ending)
		match ending:
			"held":
				_press(&"toggle_hud")
				assert_true(probe.seen == 0, "The HUD key does not reach the game under the shot")
				TimeManager.request_pause(TimeManager.REASON_USER)
				stage.stop()
				assert_true(TimeManager.get_time_scale() == 3 and get_tree().paused,
						"Ended while the pause menu holds the game, x3 still comes back")
				TimeManager.release_pause(TimeManager.REASON_USER)
				_press(&"toggle_hud")
				assert_true(probe.seen == 1, "After it, the HUD key works again")
			"reset":
				TimeManager.reset()
				await _frames(3)
				assert_true(not stage.playing and TimeManager.get_time_scale() == 1,
						"A run reset under the shot ends it and stays at x1")
			"freed":
				stage.free()
				assert_true(not get_tree().paused and model.process_mode == Node.PROCESS_MODE_INHERIT,
						"Freed in the middle, it lets the battle and the boss go")
		TimeManager.reset_time_scale()
		probe.queue_free()
		camera.queue_free()
		if is_instance_valid(stage):
			stage.queue_free()
	# A break that has already burst is not staged.
	await _reset()
	var camera := _boss_camera()
	var stage := stage_script.new()
	_field.add_child(stage)
	var burst := await _broken_boss("cave_priest")
	await _until(func() -> bool: return not burst.call(&"is_burst_due"), 240)
	stage.play(burst)
	assert_true(not stage.playing and not get_tree().paused, "A break already burst is not staged")
	stage.queue_free()
	camera.queue_free()
	# The jailer with only its chain links to throw.
	await _reset()
	var jailer := await _broken_boss("cave_jailer")
	var effect: Node3D = jailer.call(&"break_effect")
	effect.set(&"_kit", (effect.get(&"_kit") as Array).slice(0, 4))
	jailer.call(&"burst_break")
	assert_true((effect.get(&"_flying") as Array).size() == 50,
			"With no grown iron the jailer's burst still throws all of it (%d)" % (effect.get(&"_flying") as Array).size())
	await _reset()


## The pieces are loaded by path, so nothing else says when a web preset leaves one out.
func test_break_pieces_ship() -> void:
	print("\n[GROUP 23h] The web build carries what the breaks throw")
	var pieces := preload("res://levels/cave/enemies/break_pieces.gd")
	var dummy := Node3D.new()
	for style: StringName in preload("res://levels/cave/enemies/break_fx.gd").STYLES:
		assert_true(not pieces.kit(style, dummy, Color.WHITE).is_empty(), "%s has pieces" % style)
	dummy.free()
	var presets := ConfigFile.new()
	assert_true(presets.load("res://export_presets.cfg") == OK, "The export presets load")
	var left_out: Array[String] = []
	for section in presets.get_sections():
		if presets.get_value(section, "platform", "") != "Web":
			continue
		for pattern: String in String(presets.get_value(section, "exclude_filter", "")).split(",", false):
			for path: String in pieces._scenes:
				var filter := pattern.strip_edges()
				if path.trim_prefix("res://").match(filter) and not left_out.has(path):
					left_out.append(path)
	assert_true(left_out.is_empty(), "No web preset leaves a thrown piece out %s" % str(left_out))


func test_abyss_moves() -> void:
	print("\n[GROUP 23c] The lord of the abyss's moves")
	var camera := _boss_camera()
	var ends := func(boss: BossEnemy) -> bool: return boss.get(&"move") == &""
	# The rifts: on the line, then between two.
	for on_line: bool in [true, false]:
		await _reset()
		var boss := _spawn("cave_abyss", Vector3(9.0, 0.0, 0.0)) as BossEnemy
		await _frames(2)
		boss.call(&"start_move", &"abyss_rift", _hero)
		if not on_line:
			_hero.global_position = Vector3(0.0, 0.05, 2.1)
		await _until(ends.bind(boss), 240)
		assert_true(_hurt() == on_line, "A rift hits on its line" if on_line else "Between two rifts is safe")
	# The dive.
	await _reset()
	var abyss := _spawn("cave_abyss", Vector3(11.0, 0.0, 0.0)) as BossEnemy
	await _frames(2)
	abyss.call(&"start_move", &"abyss_dive", _hero)
	assert_true(await _until(func() -> bool: return abyss.get(&"_under"), 90), "It dives into the floor")
	assert_true(not abyss.can_be_targeted() and abyss.take_damage(DamageInfo.new(50)) == 0 and abyss.collision_layer == 0
			and not abyss.has_hurt_shape(), "Down there nothing reaches it, its hurt box either")
	assert_true(await _until(_hurt, 200), "It bursts out under the commander")
	await _until(ends.bind(abyss), 200)
	assert_true(abyss.can_be_targeted() and abyss.collision_layer == 4 and (abyss.get_node(^"Model") as Node3D).visible
			and abyss.has_hurt_shape(), "Out again, it is solid")
	abyss.call(&"start_move", &"abyss_dive", _hero)
	await _until(func() -> bool: return abyss.get(&"_under"), 90)
	abyss.stop_attack_sequence()
	await _frames(1)
	assert_true(abyss.collision_layer == 4 and not abyss.get(&"_under") and abyss.has_hurt_shape(),
			"Cut short under the floor, it is put back")
	# The hunt runs out between two floors: it still comes up on one.
	await _reset()
	_add_floor_mesh(-4.0, 4.0)
	_add_floor_mesh(14.0, 22.0)
	abyss = _spawn("cave_abyss", Vector3(18.0, 0.0, 0.0)) as BossEnemy
	await _frames(5)
	abyss.call(&"start_move", &"abyss_dive", _hero)
	await _until(func() -> bool: return abyss.get(&"_dive") == 2, 200)
	var x := abyss.global_position.x
	assert_true((x > -4.5 and x < 4.5) or (x > 13.5 and x < 22.5), "It comes up on the floor (x %.1f)" % x)
	# The waves: standing still, then in the openings.
	for opening: bool in [false, true]:
		await _reset()
		abyss = _spawn("cave_abyss", Vector3(6.0, 0.0, 0.0)) as BossEnemy
		await _frames(2)
		abyss.call(&"start_move", &"abyss_waves", _hero)
		await _until(func() -> bool:
			if opening and not is_equal_approx(_hero.get_meta(&"at", 99.0), abyss.get(&"_opening")):
				var at: float = abyss.get(&"_opening")
				_hero.set_meta(&"at", at)
				_hero.global_position = abyss.global_position + Vector3(cos(at), 0.0, sin(at)) * 6.0
			return ends.call(abyss), 420)
		assert_true(_hurt() != opening, "The opening lets the commander through" if opening else "A wave hits who stays")
	# Far out: the light stays until its wave is past.
	await _reset()
	abyss = _spawn("cave_abyss", Vector3(9.5, 0.0, 0.0)) as BossEnemy
	await _frames(2)
	abyss.call(&"start_move", &"abyss_waves", _hero)
	var rings: Array = abyss.get(&"_wave_rings")
	var first: float = abyss.get(&"_opening")
	await _until(func() -> bool: return not rings.is_empty(), 120)
	var stand := _hero.global_position
	# Held where it stands, or the wave that hits it throws it out of the waves' reach.
	await _until(func() -> bool:
		_hero.global_position = stand
		return not is_equal_approx(abyss.get(&"_opening"), first), 120)
	var passed: float = 0.0 if rings.is_empty() else rings[0].radius
	var away := stand - abyss.global_position
	assert_true(passed > Vector2(away.x, away.z).length(), "The light moves on once the wave is past (%.1f m)" % passed)
	abyss.stop_attack_sequence()
	# Half health: the eclipse.
	for lit: bool in [false, true]:
		await _reset()
		abyss = _spawn("cave_abyss", Vector3(9.0, 0.0, 0.0)) as BossEnemy
		await _frames(2)
		abyss.set(&"dark", true)
		abyss.call(&"start_move", &"abyss_eclipse", _hero)
		var lights: Array = abyss.get(&"_spots")
		assert_true(lights.size() >= 2 and (lights[0] as Vector3).distance_to(_hero.global_position) < 6.5,
				"The eclipse leaves lights, one near")
		if lit:
			_hero.global_position = lights[0] + Vector3.UP * 0.05
		await _until(ends.bind(abyss), 320)
		assert_true(_hurt() != lit, "In the light it is spared" if lit else "Out of the light it is struck")
		assert_true((abyss.get(&"_marks") as Array).is_empty(), "The lights go out after")
	# Left to itself it shows most of what it has.
	await _reset()
	abyss = _spawn("cave_abyss", Vector3(8.0, 0.0, 0.0)) as BossEnemy
	var seen := {}
	for i in 60 * 45:
		await _frames(1)
		_hero.health.hp = _hero.health.max_hp
		var id: StringName = abyss.get(&"move")
		if id != &"":
			seen[id] = true
	assert_true(seen.size() >= 6, "In 45 s it uses %d moves: %s" % [seen.size(), seen.keys()])
	await _reset()
	camera.queue_free()


func test_bat_veil_and_cry() -> void:
	print("\n[GROUP 24] Bats come in veiled, and the taunt calls them down")
	await _reset(Vector3(20.0, 0.0, 20.0))
	var tower := CANNON.instantiate() as Node3D
	tower.add_to_group(&"tower_wall")
	_field.add_child(tower)
	tower.global_position = Vector3.ZERO
	var bats: Array[Enemy] = []
	for i in 3:
		bats.append(_spawn("bat", Vector3(14.0, 0.0, -2.0 + i * 2.0)))
	await _frames(10)
	var bat := bats[0]
	assert_true(bat.call(&"is_veiled") and bat.is_hidden_from_towers(), "Flying in, no tower can aim at it")
	var shot := DamageInfo.new(5, Enums.DamageType.PHYSICAL, null)
	shot.typeless = true
	assert_true(bat.take_damage(shot) == 0, "A tower's shot goes through it")
	assert_true(bat.take_damage(DamageInfo.new(1, Enums.DamageType.PHYSICAL, _hero)) > 0, "The sword does not")
	# On its way, the taunt calls it down too, late in the wave as well, and a skill's pull moves it.
	var flier := bats[2]
	await _until(func() -> bool: return not flier.spawn_grace, 120)
	var hero_was := _hero.global_position
	_hero.global_position = flier.global_position + Vector3(-3.0, 0.1, 0.0)
	flier.is_frenzied = true
	flier.apply_commander_taunt(_hero, 1.5)
	await _frames(20)
	assert_true(flier.get(&"flight") == 5 and not flier.is_hidden_from_towers(), "On its way, the taunt calls it down, frenzied or not")
	flier.is_frenzied = false
	_hero.global_position = hero_was
	# Let the cry run out as it does in play, so the flags clear with it.
	flier.taunt_timer = 0.01
	await _frames(5)
	var was := flier.global_position
	assert_true(flier.apply_skill_slide(Vector3(0.0, 0.0, 2.0), 0.3, true), "A skill's pull takes hold of it")
	await _until(func() -> bool: return flier.get(&"_nudge_timer") <= 0.0, 60)
	assert_true(flier.global_position.z - was.z > 1.5, "And carries it %.2f m" % (flier.global_position.z - was.z))
	assert_true(await _until(func() -> bool: return bats.all(func(b: Enemy) -> bool: return b.call(&"is_perched")), 900),
			"All three get to the tower")
	await _frames(10)
	assert_true(not bat.is_hidden_from_towers(), "Hanging there, it can be shot")
	assert_true(tower.call(&"get_fire_rate_mult") < 0.1, "Three bats put the tower out")
	var perched := bats[0]
	assert_true(perched.apply_skill_slide(Vector3(-3.0, 0.0, 0.0), 0.3, true) and perched.get(&"flight") == 4,
			"A skill's pull takes it off its tower")
	assert_true(await _until(func() -> bool: return absf(tower.call(&"get_fire_rate_mult") - 0.4) < 0.01, 40),
			"With two left the slow steps down to theirs: %.2f" % tower.call(&"get_fire_rate_mult"))
	await _until(func() -> bool: return perched.call(&"is_perched"), 600)
	_hero.global_position = Vector3(3.0, 0.1, 0.0)
	for b in bats:
		b.apply_commander_taunt(_hero, 6.0)
	assert_true(await _until(func() -> bool: return bats.all(func(b: Enemy) -> bool:
			return b.global_position.y < 0.6 and b.global_position.distance_to(_hero.global_position) < 2.5), 200),
			"The taunt calls them down to the commander")
	assert_true(not bat.is_hidden_from_towers(), "And there the towers can shoot them")
	await _frames(20)
	assert_true(tower.call(&"get_fire_rate_mult") > 0.9, "The tower fires again")
	assert_true(await _until(func() -> bool: return not bat.taunted_by_player and bat.get(&"flight") != 5, 600),
			"The taunt over, it goes back to the wall")
	await _reset()


func test_unit_numbers() -> void:
	print("\n[GROUP 25] The units' numbers come from their data")
	var typed := {"spider": IceSpiderData, "spider_rider": SpiderRiderData, "snow_troll": SnowTrollData,
			"fallen_barbarian": FallenBarbarianData, "haunted_armour": HauntedArmourData,
			"ice_bones": IceBonesData, "ice_giant": IceGiantData}
	for unit: String in typed:
		var made := (load(UNITS % unit) as PackedScene).instantiate() as Enemy
		assert_true(is_instance_of(made.data, typed[unit]), "%s carries its own data" % unit)
		made.free()
	assert_true(load("res://levels/cave/brood_data.tres") is CaveBroodData, "The cocoon too")
	assert_true(load("res://levels/cave/enemies/anchor_data.tres") is CaveAnchorData, "And the anchors")


func test_chill_window() -> void:
	print("\n[GROUP 26] The chill lasts in game time at every speed")
	await _reset()
	var bones := load("res://levels/cave/enemies/ice_bones.gd")
	var numbers := IceBonesData.new()
	_hero.remove_meta(&"cave_chill")
	TimeManager.set_time_scale(TimeManager.SCALE_MAX)
	bones.chill(_hero, numbers)
	var from := TimeManager.game_time
	# 2 real seconds of physics ticks at 60 a second: past the window only when counted in game time.
	while TimeManager.game_time - from <= numbers.chill_seconds:
		await get_tree().process_frame
	bones.chill(_hero, numbers)
	assert_true((_hero.get_meta(&"cave_chill") as Array)[0] == 1, "At x3 an old stack has run out after its game seconds")
	bones.chill(_hero, numbers)
	assert_true((_hero.get_meta(&"cave_chill") as Array)[0] == 2, "Within them it stacks")
	TimeManager.set_time_scale(TimeManager.SCALE_MIN)
	_hero.remove_meta(&"cave_chill")
	_hero.status.clear()


func test_late_bats_culled() -> void:
	print("\n[GROUP 27] The wave's time limit takes a bat in any flight")
	await _reset(Vector3(20.0, 0.0, 20.0))
	# SEEK, CLIMB, PERCHED, SWOOP, REST, LURED
	for flight in 6:
		var bat := _spawn("bat", Vector3(10.0, 0.0, 0.0))
		bat.set_physics_process(false)
		bat.set(&"flight", flight)
		assert_true(bat.cull(&"HARD_CAP"), "A bat in flight state %d is removed" % flight)
	await _frames(3)


func test_cocoons_take_the_queue() -> void:
	print("\n[GROUP 28] Cocoons take units without moving the gate's pauses")
	var table := WaveTable.new()
	var pause := table.group_pause
	for armed: bool in [false, true]:
		for wave in [6, 8, 13, 22]:
			for share: float in [0.5, 1.0 / 3.0, 0.25]:
				var waves := WaveManager.new()
				add_child(waves)
				waves.set_physics_process(false)
				waves.current_wave = wave
				waves._build_spawn_queue_for_wave(wave)
				if armed:
					waves.start_combat()
				var before := _gate_groups(waves)
				var queued := waves.queued_units(wave)
				var picks: Array[int] = []
				for i in queued.size():
					if floori((i + 1) * share + 0.001) == floori(i * share + 0.001):
						picks.append(i)
				var total := waves.total_wave_enemies
				var taken := waves.take_queued_units(wave, picks)
				var after := _gate_groups(waves)
				var sound := taken.size() == picks.size() and waves.spawn_queue.size() == queued.size() - picks.size() \
						and waves.total_wave_enemies == total - taken.size()
				var delays := waves._spawn_delays.size() + (1 if armed else 0)
				sound = sound and delays == waves.spawn_queue.size() and after.size() <= before.size() \
						and (after[0][0] as float) == 0.0
				for i in after.size():
					var group: Array = after[i]
					if i > 0:
						sound = sound and (group[0] as float) >= pause
					for k in range(1, group.size()):
						sound = sound and (group[k] as float) < pause
				assert_true(sound, "Wave %d, %d of %d stay at the gate (%s): pauses only between groups" \
						% [wave, waves.spawn_queue.size(), queued.size(), "running" if armed else "not yet running"])
				waves.free()


## The delays of the queued units, one list per group.
func _gate_groups(waves: WaveManager) -> Array[Array]:
	var delays: Array[float] = []
	if waves._spawn_delay_armed:
		delays.append(waves._next_spawn_delay)
	delays.append_array(waves._spawn_delays)
	var groups: Array[Array] = []
	for i in waves.spawn_queue.size():
		if waves._spawn_group_starts[i] or groups.is_empty():
			groups.append([])
		groups.back().append(delays[i])
	return groups
