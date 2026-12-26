extends Node3D
## Runner for what a kill looks and sounds like: the body flies the way of the last blow and lands on the floor, short of a
## wall and further for a heavier blow; what never walked, a Captain and one that dies of a burn stay where they are; one
## that rises again is not slain. Only the commander's own kills burst and sound. Prints PASS/FAIL then quits.

const GRUNT := "res://entities/enemy/grunt.tscn"
const BRUTE := "res://entities/enemy/brute.tscn"
const CAPTAIN := "res://entities/enemy/captain.tscn"
const UNDEAD := "res://entities/enemy/undead.tscn"
const FEEL: KillFeelConfig = CorpseFlight.CONFIG

var passes := 0
var fails := 0
var slain: Array[Node3D] = []
var sounds: Array[StringName] = []
var _hits: HitFxManager
var _hero: Node3D


func _ready() -> void:
	var camera := Camera3D.new()
	add_child(camera)
	camera.look_at_from_position(Vector3(0, 12, 10), Vector3.ZERO)
	_box(Vector3(80, 1, 80), Vector3(0, -0.5, 0))
	_hits = HitFxManager.new()
	add_child(_hits)
	_hero = Node3D.new()
	_hero.add_to_group(&"commander")
	add_child(_hero)
	EventBus.enemy_slain.connect(func(enemy: Node3D, _blow: DamageInfo) -> void: slain.append(enemy))
	EventBus.sfx_requested.connect(func(id: StringName, _at: Vector3, _priority: int) -> void: sounds.append(id))
	await test_flight()
	await test_weight()
	await test_wall_and_edge()
	await test_who_stays()
	await test_who_is_slain()
	await test_crowd()
	print("KILL FEEL TEST SUMMARY: %d PASSED, %d FAILED" % [passes, fails])
	get_tree().quit(0 if fails == 0 else 1)


func test_flight() -> void:
	print("\n[GROUP 1] The body flies the way of the blow")
	var grunt := await _unit(GRUNT, Vector3.ZERO)
	var model := grunt.get_node(^"Model") as Node3D
	var rest := model.position.y
	grunt.take_damage(_swing(1.2, Vector3.RIGHT))
	assert_true(grunt.is_dead and slain == [grunt], "the blow that takes the last HP slays it, once")
	assert_true(sounds.count(HitFxManager.KILL_SOUND) == 1 and _hits._skill_hits.active_sprites() > 0, "a kill of the commander bursts and has a sound of its own")
	await _wait(FEEL.time * 0.4)
	assert_true(model.position.y > rest + 0.2, "it hops")
	await _wait(FEEL.time * 0.7)
	var want := 1.2 * FEEL.per_sword_push
	assert_true(absf(grunt.global_position.x - want) <= want * FEEL.scatter + 0.05 and absf(grunt.global_position.z) < 0.05, "and lands along the blow (%.2f of %.2f m)" % [grunt.global_position.x, want])
	assert_true(absf(model.position.y - rest) < 0.02 and absf(grunt.global_position.y) < 0.05, "back on the floor")
	assert_true(grunt._facing().dot(Vector3.LEFT) > 0.99, "facing where the blow came from")
	grunt.free()


func test_weight() -> void:
	print("\n[GROUP 2] Weight")
	var hard := _swing(1.6)
	var skill := _skill(false)
	var heavy := _skill(true)
	assert_true(FEEL.metres_of(hard) > FEEL.metres_of(_swing(1.2)) and FEEL.metres_of(heavy) > FEEL.metres_of(skill), "a harder blow throws further")
	var arrow := DamageInfo.new(50, Enums.DamageType.PHYSICAL, null, 0.0, Vector3.RIGHT)
	assert_true(FEEL.metres_of(arrow) < FEEL.metres_of(skill), "an arrow hardly does")
	var brute := await _unit(BRUTE, Vector3.ZERO)
	brute.take_damage(_swing(1.6, Vector3.RIGHT))
	await _wait(FEEL.time * 1.1)
	assert_true(brute.global_position.x > 0.3 and brute.global_position.x < 1.6 * FEEL.per_sword_push * FEEL.heavy_share * (1.0 + FEEL.scatter) + 0.05, "a Brute is heavy (%.2f m)" % brute.global_position.x)
	brute.free()


func test_wall_and_edge() -> void:
	print("\n[GROUP 3] Walls and edges")
	var wall := _box(Vector3(0.4, 3, 8), Vector3(1.6, 1.5, 0))
	var grunt := await _unit(GRUNT, Vector3.ZERO)
	grunt.take_damage(_swing(1.6, Vector3.RIGHT))
	await _wait(FEEL.time * 1.1)
	assert_true(grunt.global_position.x > 0.3 and grunt.global_position.x < 1.4 - CorpseFlight.CLEARANCE + 0.05, "it stops short of a wall (%.2f m)" % grunt.global_position.x)
	grunt.free()
	wall.free()
	var last := await _unit(GRUNT, Vector3(39.5, 0, 0))
	last.take_damage(_swing(1.6, Vector3.RIGHT))
	await _wait(FEEL.time * 1.1)
	assert_true(absf(last.global_position.x - 39.5) < 0.05, "it does not hang over an edge")
	last.free()


func test_who_stays() -> void:
	print("\n[GROUP 4] Who stays")
	var captain := await _unit(CAPTAIN, Vector3.ZERO)
	captain.take_damage(_swing(1.6, Vector3.RIGHT))
	await _wait(FEEL.time * 0.6)
	assert_true(captain.is_dead and absf(captain.global_position.x) < 0.05, "a Captain, whose blast goes off where it fell")
	captain.free()
	var burnt := await _unit(GRUNT, Vector3.ZERO)
	var burn := _swing(0.0, Vector3.RIGHT)
	burn.is_dot = true
	sounds.clear()
	burnt.take_damage(burn)
	await _wait(FEEL.time * 0.6)
	assert_true(burnt.is_dead and absf(burnt.global_position.x) < 0.05 and not sounds.has(HitFxManager.KILL_SOUND), "one that burns to death, with no burst either")
	burnt.free()


func test_who_is_slain() -> void:
	print("\n[GROUP 5] Who is slain")
	slain.clear()
	sounds.clear()
	var undead := await _unit(UNDEAD, Vector3.ZERO)
	undead.take_damage(_swing(1.2))
	assert_true(undead.is_reviving and slain.is_empty() and not sounds.has(HitFxManager.KILL_SOUND), "not an Undead that will rise again")
	undead.free()
	var shot := await _unit(GRUNT, Vector3.ZERO)
	_hits._skill_hits.clear()
	shot.take_damage(DamageInfo.new(999999, Enums.DamageType.PHYSICAL, null, 0.0, Vector3.RIGHT))
	assert_true(slain == [shot] and not sounds.has(HitFxManager.KILL_SOUND) and _hits._skill_hits.active_sprites() == 0, "one shot by a tower is, without burst or sound")
	shot.free()


func test_crowd() -> void:
	print("\n[GROUP 6] A crowd")
	var looks := _hits._skill_hits
	looks.clear()
	for i in 40:
		looks.play_kill(&"", Vector3.UP, Vector3.RIGHT, 0.0)
	var many := looks.active_sprites()
	assert_true(many > 0 and many < SkillSprites.POOL / 2, "forty kills at once stay within half of the pool (%d sprites)" % many)
	await get_tree().physics_frame


func _swing(push: float, way := Vector3.FORWARD) -> DamageInfo:
	var info := DamageInfo.new(999999, Enums.DamageType.PHYSICAL, _hero, 0.0, way)
	info.sword_knockback = push
	return info


func _skill(is_heavy: bool) -> DamageInfo:
	var info := DamageInfo.skill_hit(100.0, 1.0, Enums.DamageType.MAGIC, _hero, Vector3.FORWARD, false, &"ice_lotus")
	info.heavy_number = is_heavy
	return info


func _unit(scene: String, at: Vector3) -> Enemy:
	var unit := (load(scene) as PackedScene).instantiate() as Enemy
	add_child(unit)
	unit.global_position = at
	unit.spawn_grace = false
	unit.is_in_spawn_zone = false
	unit.speed_multiplier = 0.0
	slain.clear()
	sounds.clear()
	await get_tree().physics_frame
	await get_tree().physics_frame
	unit.global_position = at
	return unit


func _box(size: Vector3, at: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	add_child(body)
	body.global_position = at
	return body


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, false).timeout
	await get_tree().process_frame


func assert_true(condition: bool, message: String) -> void:
	if condition:
		passes += 1
		print("  [PASS] ", message)
	else:
		fails += 1
		print("  [FAIL] ", message)
