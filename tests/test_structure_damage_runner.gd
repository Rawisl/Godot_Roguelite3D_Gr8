extends Node3D
## Unit hits on the Fortress and the towers follow the structure damage curve of the WaveScript
## (structure_dmg_mult), not the commander one (dmg_mult), times the unit's structure_damage_mult.

const BossWaves := preload("res://tests/boss_waves.gd")

const FORTRESS_SCENE: PackedScene = preload("res://entities/fortress/fortress.tscn")
const ARROW_SCENE: PackedScene = preload("res://entities/tower/arrow.tscn")
const GRUNT_SCENE: PackedScene = preload("res://entities/enemy/grunt.tscn")
const BULWARK_SCENE: PackedScene = preload("res://entities/enemy/bulwark.tscn")
const ASSASSIN_SCENE: PackedScene = preload("res://entities/enemy/assassin.tscn")

var passes := 0
var fails := 0
var _wm: WaveManager


func _ready() -> void:
	_wm = WaveManager.new()
	BossWaves.fix(_wm)
	add_child(_wm)
	_wm.set_physics_process(false)
	test_factor_follows_the_script()
	test_fortress_takes_the_structure_hit()
	test_tower_takes_the_structure_hit()
	test_other_hits_are_left_alone()
	test_fortress_only_factor()
	test_assassin_hits_walls_softer()
	test_elite_hits()
	test_boss_hits_the_fortress_softer()
	test_demon_blow_of_a_boss()
	test_fortress_softer_without_commander()
	print("TEST SUMMARY: %d PASSED, %d FAILED" % [passes, fails])
	get_tree().quit(0 if fails == 0 else 1)


func assert_true(condition: bool, label: String) -> void:
	if condition:
		passes += 1
		print("[PASS] ", label)
	else:
		fails += 1
		printerr("[FAIL] ", label)


func _grunt(wave: int, scene: PackedScene = GRUNT_SCENE) -> Enemy:
	var grunt := scene.instantiate() as Enemy
	grunt.position = Vector3(30, 0, 30)
	grunt.spawn_grace = false
	grunt.is_in_spawn_zone = false
	_wm.apply_wave_scale_to(grunt, wave)
	add_child(grunt)
	grunt.set_physics_process(false)
	return grunt


func _expected(grunt: Enemy, wave: int) -> int:
	return maxi(1, roundi(float(grunt.scaled_damage) * _wm.wave_script.get_structure_damage_factor(wave)))


func test_factor_follows_the_script() -> void:
	var script := _wm.wave_script
	for wave in [1, 10, 18]:
		var want: float = script.get_structure_dmg_mult(wave) / script.get_dmg_mult(wave)
		assert_true(is_equal_approx(StructureDamage.factor_for_wave(wave, get_tree()), want),
			"Wave %d factor is the structure curve over the commander curve" % wave)
	assert_true(StructureDamage.factor_for_wave(18, get_tree()) < 1.0, "Wave 18 units hit walls softer than the commander")
	assert_true(is_equal_approx(StructureDamage.factor_for_wave(45, get_tree()), StructureDamage.factor_for_wave(18, get_tree())),
		"Past the script the last wave's factor holds")


func test_fortress_takes_the_structure_hit() -> void:
	var fortress := FORTRESS_SCENE.instantiate()
	add_child(fortress)
	# The Fortress only takes hits in combat.
	EventBus.state_changed.emit(&"COMBAT", GameState.wave_state)
	var grunt := _grunt(30)
	var health := fortress.get(&"health") as HealthComponent
	var before := health.hp
	fortress.take_damage(DamageInfo.new(grunt.scaled_damage, grunt.data.damage_type, grunt))
	assert_true(before - health.hp == _expected(grunt, 30),
		"A wave 18 Grunt takes %d off the Fortress (commander hit %d)" % [before - health.hp, grunt.scaled_damage])
	grunt.queue_free()
	fortress.queue_free()


func test_tower_takes_the_structure_hit() -> void:
	var tower := ARROW_SCENE.instantiate()
	tower.position = Vector3(-20, 0, 0)
	add_child(tower)
	var grunt := _grunt(30)
	var health := tower.get(&"health") as HealthComponent
	var before := health.hp
	tower.take_damage(DamageInfo.new(grunt.scaled_damage, grunt.data.damage_type, grunt))
	assert_true(before - health.hp == _expected(grunt, 30),
		"A wave 18 Grunt takes %d off a tower (commander hit %d)" % [before - health.hp, grunt.scaled_damage])
	grunt.queue_free()
	tower.queue_free()


func test_other_hits_are_left_alone() -> void:
	var grunt := _grunt(30)
	var true_hit := DamageInfo.true_damage(50, grunt)
	assert_true(StructureDamage.apply(true_hit, get_tree()).amount == 50, "TRUE damage is not rescaled")
	var no_source := DamageInfo.new(50, Enums.DamageType.PHYSICAL, null)
	assert_true(StructureDamage.apply(no_source, get_tree()).amount == 50, "A hit with no unit source is not rescaled")
	grunt.in_hazard_room = true
	var room_hit := DamageInfo.new(50, Enums.DamageType.PHYSICAL, grunt)
	assert_true(StructureDamage.apply(room_hit, get_tree()).amount == 50, "A Hazard room unit is not rescaled")
	grunt.queue_free()


## fortress_damage_mult counts at the Fortress alone; a tower and the commander take the whole hit.
func test_fortress_only_factor() -> void:
	var unit := _grunt(6)
	unit.data = unit.data.duplicate() as EnemyData
	var hit := func() -> DamageInfo: return DamageInfo.new(200, unit.data.damage_type, unit)
	var tower := StructureDamage.apply(hit.call(), get_tree()).amount
	var gate := StructureDamage.apply_fortress(hit.call(), get_tree()).amount
	unit.data.fortress_damage_mult = 0.6
	assert_true(StructureDamage.apply(hit.call(), get_tree()).amount == tower, "The Fortress factor leaves a tower's hit alone")
	assert_true(absi(StructureDamage.apply_fortress(hit.call(), get_tree()).amount - roundi(gate * 0.6)) <= 1, "The Fortress takes its share of it")
	var strike := DemonStrike.new(unit, 100)
	assert_true(is_equal_approx(strike.fortress_factor, strike.structure_factor * 0.6), "and so does a blow on the ground")
	unit.queue_free()


func test_assassin_hits_walls_softer() -> void:
	var assassin := _grunt(20, ASSASSIN_SCENE)
	var grunt := _grunt(20)
	var mult := assassin.data.structure_damage_mult
	assert_true(mult < 1.0 and is_equal_approx(grunt.data.structure_damage_mult, 1.0),
		"The Assassin has its own lower wall factor, the Grunt keeps 1")
	var hit := StructureDamage.apply(DamageInfo.new(assassin.scaled_damage, assassin.data.damage_type, assassin), get_tree())
	var want := maxi(1, roundi(float(assassin.scaled_damage) * _wm.wave_script.get_structure_damage_factor(20) * mult))
	assert_true(hit.amount == want, "A wave 20 Assassin takes %d off a wall, want %d" % [hit.amount, want])
	var fortress := FORTRESS_SCENE.instantiate()
	add_child(fortress)
	EventBus.state_changed.emit(&"COMBAT", GameState.wave_state)
	var health := fortress.get(&"health") as HealthComponent
	var before := health.hp
	fortress.take_damage(DamageInfo.new(assassin.scaled_damage, assassin.data.damage_type, assassin))
	assert_true(before - health.hp == want, "The Fortress takes the Assassin's lower hit")
	assassin.queue_free()
	grunt.queue_free()
	fortress.queue_free()


## The real spawner path: an elite hits the commander for its damage factor and the Fortress for
## elite_fortress_damage_mult of a normal unit, in waves 1-30 and in endless.
func test_elite_hits() -> void:
	var cfg := _wm.scale_config
	for wave in [20, 32]:
		var endless: bool = wave > GameConfig.victory_wave
		var normal := ASSASSIN_SCENE.instantiate() as Enemy
		_wm.apply_wave_scale_to(normal, wave)
		add_child(normal)
		normal.set_physics_process(false)
		var elite := ASSASSIN_SCENE.instantiate() as Enemy
		if endless:
			while not _wm._rolls_elite(wave, _wm._spawn_serial + 1):
				_wm._spawn_serial += 1
		_wm._place_spawned_unit(elite, Vector3(30, 0, 30), wave, not endless)
		elite.set_physics_process(false)
		assert_true(elite.is_elite, "Wave %d elite is out" % wave)
		var hero_mult: float = cfg.endless_elite_damage_mult if endless else cfg.elite_damage_mult
		assert_true(absf(float(elite.scaled_damage) / normal.scaled_damage - hero_mult) < 0.02,
			"Wave %d elite hits the commander for %d, %.2f times the normal %d" % [wave, elite.scaled_damage, hero_mult, normal.scaled_damage])
		var normal_hit := StructureDamage.apply_fortress(DamageInfo.new(normal.scaled_damage, normal.data.damage_type, normal), get_tree()).amount
		var fortress := FORTRESS_SCENE.instantiate()
		add_child(fortress)
		EventBus.state_changed.emit(&"COMBAT", GameState.wave_state)
		var health := fortress.get(&"health") as HealthComponent
		var before := health.hp
		fortress.take_damage(DamageInfo.new(elite.scaled_damage, elite.data.damage_type, elite))
		var elite_hit := before - health.hp
		assert_true(absi(elite_hit - roundi(normal_hit * cfg.elite_fortress_damage_mult)) <= 1 and elite_hit >= normal_hit,
			"Wave %d elite takes %d off the Fortress, a normal one %d" % [wave, elite_hit, normal_hit])
		fortress.queue_free()
		normal.queue_free()
		elite.queue_free()


## A boss keeps its whole hit on a tower and the commander; the Fortress takes boss_fortress_damage_mult of it.
func test_boss_hits_the_fortress_softer() -> void:
	var boss := _grunt(18, BULWARK_SCENE)
	var amount := 142
	var factor := _wm.wave_script.get_structure_damage_factor(18) * boss.data.structure_damage_mult
	var on_tower := StructureDamage.apply(DamageInfo.new(amount, Enums.DamageType.PHYSICAL, boss), get_tree()).amount
	assert_true(GameConfig.boss_fortress_damage_mult < 1.0 and on_tower == roundi(amount * factor), "A tower takes a boss's whole hit (%d)" % on_tower)
	var fortress := FORTRESS_SCENE.instantiate()
	add_child(fortress)
	EventBus.state_changed.emit(&"BOSS_COMBAT", GameState.wave_state)
	var health := fortress.get(&"health") as HealthComponent
	var before := health.hp
	fortress.take_damage(DamageInfo.new(amount, Enums.DamageType.PHYSICAL, boss))
	var want := roundi(amount * factor * GameConfig.boss_fortress_damage_mult)
	assert_true(before - health.hp == want, "The Fortress takes %d of it (want %d)" % [before - health.hp, want])
	boss.free()
	fortress.free()


## The dark point's blows carry their factors with them (DemonStrike).
func test_demon_blow_of_a_boss() -> void:
	for scene: PackedScene in [BULWARK_SCENE, GRUNT_SCENE]:
		var unit := _grunt(18, scene)
		var strike := DemonStrike.new(unit, 100)
		var share := GameConfig.boss_fortress_damage_mult if unit.is_boss() else 1.0
		assert_true(is_equal_approx(strike.fortress_factor, strike.structure_factor * share), "%s: a blow keeps %.1f on the Fortress" % [unit.data.id, share])
		unit.free()


func test_fortress_softer_without_commander() -> void:
	var stub_script := GDScript.new()
	stub_script.source_code = "extends Node
var is_dead := false
var in_town := false
func is_in_town() -> bool:
	return in_town
"
	stub_script.reload()
	var stub := Node.new()
	stub.set_script(stub_script)
	stub.add_to_group(&"commander")
	add_child(stub)
	var fortress := FORTRESS_SCENE.instantiate()
	add_child(fortress)
	EventBus.state_changed.emit(&"COMBAT", GameState.wave_state)
	var grunt := _grunt(30)
	var health := fortress.get(&"health") as HealthComponent
	var full := _expected(grunt, 30)
	var states := {"out in the field": [false, false, 1.0], "inside the town": [false, true, GameConfig.fortress_unmanned_damage_taken],
			"down": [true, false, GameConfig.fortress_unmanned_damage_taken]}
	for label in states:
		stub.set(&"is_dead", states[label][0])
		stub.set(&"in_town", states[label][1])
		var before := health.hp
		fortress.take_damage(DamageInfo.new(grunt.scaled_damage, grunt.data.damage_type, grunt))
		var want := maxi(1, roundi(float(full) * float(states[label][2])))
		var armor_free := Fortress.compute_damage(want, false, fortress.stats.armor_pct)
		assert_true(before - health.hp == armor_free, "Commander %s: the Fortress takes %d (want %d)" % [label, before - health.hp, armor_free])
	grunt.queue_free()
	fortress.queue_free()
	stub.queue_free()
