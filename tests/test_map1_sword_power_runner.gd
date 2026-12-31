extends Node
## Run headless: godot --headless res://tests/test_map1_sword_power_runner.tscn
## On the campaign's map the swords the bosses leave never wear out and do half their damage, blows and effects alike.
## Each case plays the same move there and in the endless mode and compares what lands. The practice lesson and the
## training room play on the campaign's map with worn swords, so theirs keep their whole damage.

const COMMANDER := preload("res://entities/commander/commander.tscn")
const GRUNT := preload("res://entities/enemy/grunt.tscn")
const BURN := preload("res://data/weapons/burn.tres")
const THUNDER := preload("res://data/weapons/chain_lightning.tres")
const RAMPAGE := preload("res://data/weapons/rampage.tres")
const BOSS_SWORDS: Array[StringName] = [&"frost", &"chain_lightning", &"burn", &"rampage", &"swift"]
const LAST := 7
const CAMPAIGN := &"campaign"
const ENDLESS := &"endless"

var _passed := 0
var _failed := 0
var _run_state: RunState


func _ready() -> void:
	var camera := Camera3D.new()
	add_child(camera)
	camera.look_at_from_position(Vector3(0, 12, 10), Vector3.ZERO)
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = WorldBoundaryShape3D.new()
	ground.add_child(shape)
	add_child(ground)
	print("\n[modes]")
	test_mode_values()
	print("\n[blows]")
	await test_blows_are_halved()
	await test_plain_sword_keeps_its_damage()
	print("\n[effects]")
	await test_fire_is_halved()
	await test_lightning_is_halved()
	await test_called_units_are_halved()
	print("\n[where swords still wear]")
	await test_lesson_and_training_keep_their_damage()
	print("\n[what is not damage]")
	await test_reach_speed_and_control_are_unchanged()
	print("TEST SUMMARY: %d PASSED, %d FAILED" % [_passed, _failed])
	get_tree().quit(1 if _failed > 0 else 0)


func assert_true(ok: bool, what: String) -> void:
	if ok:
		_passed += 1
		print("  [PASS] ", what)
	else:
		_failed += 1
		printerr("  [FAIL] ", what)


## A new run of a mode; the one before it is gone, so the commander made after it reads this one.
func _start_run(mode_id: StringName) -> RunState:
	if _run_state != null:
		_run_state.free()
	_run_state = RunState.new()
	_run_state.mode = GameModeData.load_mode(mode_id)
	add_child(_run_state)
	return _run_state


func _commander(sword: StringName) -> CharacterBody3D:
	var commander: CharacterBody3D = COMMANDER.instantiate()
	add_child(commander)
	commander.set_physics_process(false)
	await get_tree().process_frame
	commander._apply_weapon(sword)
	commander._attack_strike_dir = Vector3.FORWARD
	await get_tree().process_frame
	return commander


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


func _settle() -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame


## Every raw damage that lands on target from here on.
func _listen(target: Enemy) -> Array[float]:
	var raws: Array[float] = []
	target.health.damaged.connect(func(_amount: int, info: DamageInfo) -> void: raws.append(info.raw))
	return raws


func _strike(commander: CharacterBody3D, hit: int) -> void:
	commander._chain_spent = false
	commander._execute_sword_strike(hit)


## The raw damage of each hit that lands at once from one combo hit, smallest first.
func _blow(mode_id: StringName, sword: StringName, hit: int) -> Array[float]:
	_start_run(mode_id)
	return await _blow_in_run(sword, hit)


func _blow_in_run(sword: StringName, hit: int) -> Array[float]:
	var commander := await _commander(sword)
	var target := _dummy(Vector3(0, 0, -1.3))
	await _settle()
	var raws := _listen(target)
	_strike(commander, hit)
	raws.sort()
	commander.free()
	target.free()
	return raws


func _is_half(half: Array[float], whole: Array[float]) -> bool:
	if half.size() != whole.size() or whole.is_empty():
		return false
	for i in whole.size():
		if not is_equal_approx(half[i], whole[i] * 0.5):
			return false
	return true


func _same(one: Array[float], other: Array[float]) -> bool:
	if one.size() != other.size() or one.is_empty():
		return false
	for i in one.size():
		if not is_equal_approx(one[i], other[i]):
			return false
	return true


func test_mode_values() -> void:
	assert_true(is_equal_approx(GameModeData.load_mode(CAMPAIGN).boss_sword_damage_mult, 0.5), "campaign: a boss's sword does half")
	for id: StringName in [&"endless", &"nightmare", &"cave", &"inferno", &"dark_point"]:
		assert_true(is_equal_approx(GameModeData.load_mode(id).boss_sword_damage_mult, 1.0), "%s: a boss's sword keeps its damage" % id)


func test_blows_are_halved() -> void:
	for sword in BOSS_SWORDS:
		for hit: int in [1, LAST]:
			var whole := await _blow(ENDLESS, sword, hit)
			var half := await _blow(CAMPAIGN, sword, hit)
			assert_true(_is_half(half, whole), "%s, hit %d: half as much on the campaign (%s of %s)" % [sword, hit, half, whole])
			# Ma Kiếm's swing is two hits, and the lightning sword's opens a chain beside its cut.
			if sword == &"rampage" or (sword == &"chain_lightning" and hit == 1):
				assert_true(whole.size() == 2, "%s, hit %d: two hits land (%d)" % [sword, hit, whole.size()])


func test_plain_sword_keeps_its_damage() -> void:
	for hit: int in [1, LAST]:
		var whole := await _blow(ENDLESS, RunState.BASE_WEAPON, hit)
		var there := await _blow(CAMPAIGN, RunState.BASE_WEAPON, hit)
		assert_true(_same(there, whole), "the plain sword, hit %d: the same on the campaign (%s and %s)" % [hit, there, whole])


## The burn a swing leaves (per second) and one beat of the ground the last blow sets on fire.
func _fire(mode_id: StringName) -> Dictionary:
	_start_run(mode_id)
	return await _fire_in_run()


func _fire_in_run() -> Dictionary:
	var commander := await _commander(&"burn")
	var cut := _dummy(Vector3(0, 0, -1.3))
	await _settle()
	_strike(commander, 1)
	var burn: float = cut.burn_per_tick
	cut.free()
	var on_ground := _dummy(Vector3(0, 0, -5.0))
	await _settle()
	_strike(commander, LAST)
	var ground := commander._burning_ground as BurningGround
	ground.set_physics_process(false)
	var beats := _listen(on_ground)
	ground.tick(BurningGround.BEAT)
	commander.free()
	on_ground.free()
	return {"burn": burn, "beat": beats[0] if beats.size() == 1 else 0.0}


func test_fire_is_halved() -> void:
	var whole := await _fire(ENDLESS)
	var half := await _fire(CAMPAIGN)
	assert_true(whole.burn > 0.0 and is_equal_approx(half.burn, whole.burn * 0.5), "a swing's burn is half as strong (%s of %s)" % [half.burn, whole.burn])
	assert_true(whole.beat > 0.0 and is_equal_approx(half.beat, whole.beat * 0.5), "so is a beat of the burning ground (%s of %s)" % [half.beat, whole.beat])


## The chain, a column of the dragon, its shock wave, and a column after the plain sword was taken back.
func _lightning(mode_id: StringName) -> Dictionary:
	_start_run(mode_id)
	var commander := await _commander(&"chain_lightning")
	var target := _dummy(Vector3(0, 0, -20))
	await _settle()
	var raws := _listen(target)
	commander.open_chain(target, THUNDER.damage_type, THUNDER)
	var chain: Array[float] = raws.duplicate()

	_strike(commander, LAST)
	var dragon := commander._thunder_dragon as ThunderDragon
	dragon.set_physics_process(false)
	dragon._bolts.set_physics_process(false)
	dragon._shock.set_physics_process(false)

	raws.clear()
	_column(dragon, target)
	var column: Array[float] = raws.duplicate()

	raws.clear()
	dragon._shock.send(target.global_position, THUNDER, commander)
	dragon._shock.set_physics_process(false)
	dragon._shock.tick(1.0)
	var shock: Array[float] = raws.duplicate()
	shock.sort()

	commander._apply_weapon(RunState.BASE_WEAPON)
	raws.clear()
	_column(dragon, target)
	var column_after: Array[float] = raws.duplicate()
	commander.free()
	target.free()
	return {"chain": chain, "column": column, "shock": shock, "column_after": column_after}


## A column of the dragon comes down on target.
func _column(dragon: ThunderDragon, target: Enemy) -> void:
	dragon._strike(target, target.global_position)
	for i in 6:
		dragon._bolts.tick(1.0 / 60.0)


func test_lightning_is_halved() -> void:
	var whole := await _lightning(ENDLESS)
	var half := await _lightning(CAMPAIGN)
	assert_true(_is_half(half.chain, whole.chain), "the chain (%s of %s)" % [half.chain, whole.chain])
	assert_true(_is_half(half.column, whole.column), "the dragon's column (%s of %s)" % [half.column, whole.column])
	assert_true(whole.shock.size() == 2 and _is_half(half.shock, whole.shock), "its shock wave and the chain it opens (%s of %s)" % [half.shock, whole.shock])
	assert_true(_is_half(half.column_after, whole.column_after), "a dragon that still flies after the plain sword is back is no stronger (%s of %s)" % [half.column_after, whole.column_after])


## The damage of one blow of each unit Ma Kiếm calls up, of the blast one ends with, and of one it turns.
func _demons(mode_id: StringName) -> Dictionary:
	_start_run(mode_id)
	var commander := await _commander(&"rampage")
	var host: DemonHost = commander._host_of_demons()
	host.kinds_without_a_wave = [GRUNT.resource_path]
	var called := host.call_up(Vector3.ZERO, Vector3.FORWARD, RAMPAGE, commander)
	host.tick(10.0)
	host.set_physics_process(false)
	var units: Array[int] = []
	for ally: HeroAlly in host._out:
		ally.unit.set_physics_process(false)
		units.append(ally.unit.scaled_damage)

	var first: HeroAlly = host._out[0]
	var near := _dummy(first.unit.global_position + Vector3(1.0, 0.0, 0.0))
	await _settle()
	var blasts: Array[int] = []
	near.health.damaged.connect(func(amount: int, _info: DamageInfo) -> void: blasts.append(amount))
	first._blow_up()

	var turning := RAMPAGE.duplicate() as WeaponData
	turning.params = RAMPAGE.params.duplicate()
	turning.params[&"turn_chance"] = 1.0
	commander._equipped_weapon_data = turning
	var foe := _dummy(Vector3(30, 0, 0))
	commander._feed_on_hits(10, [foe] as Array[Node])
	foe.set_physics_process(false)
	var turned := foe.scaled_damage if foe.is_ally else 0

	for unit in Enemy.allies.duplicate():
		unit.queue_free()
	near.free()
	commander.free()
	await _settle()
	return {"called": called, "units": units, "blast": blasts[0] if blasts.size() == 1 else 0, "turned": turned}


func test_called_units_are_halved() -> void:
	var whole := await _demons(ENDLESS)
	var half := await _demons(CAMPAIGN)
	var all_half: bool = whole.called and half.called and whole.units.size() == 10 and half.units.size() == 10
	for i in mini(whole.units.size(), half.units.size()):
		all_half = all_half and absf(half.units[i] - whole.units[i] * 0.5) <= 1.0
	assert_true(all_half, "the units called up hit half as hard (%s of %s)" % [half.units, whole.units])
	assert_true(whole.turned > 0 and absf(half.turned - whole.turned * 0.5) <= 1.0, "so does one that changes sides (%d of %d)" % [half.turned, whole.turned])
	assert_true(whole.blast > 0 and absf(half.blast - whole.blast * 0.5) <= 2.0, "and so does the blast one ends with, not a quarter (%d of %d)" % [half.blast, whole.blast])


func test_lesson_and_training_keep_their_damage() -> void:
	var whole := await _blow(ENDLESS, &"burn", 1)
	var whole_fire := await _fire(ENDLESS)
	for where: StringName in [&"is_tutorial", &"is_training"]:
		_start_run(CAMPAIGN).set(where, true)
		var there := await _blow_in_run(&"burn", 1)
		assert_true(_same(there, whole), "%s: a swing does its whole damage (%s and %s)" % [where, there, whole])
		var there_fire := await _fire_in_run()
		assert_true(is_equal_approx(there_fire.beat, whole_fire.beat), "%s: so does the burning ground (%s and %s)" % [where, there_fire.beat, whole_fire.beat])
		assert_true(_run_state.get_max_durability(&"burn") > 0 and is_equal_approx(_run_state.get_boss_sword_power(), 1.0), "%s: the sword wears" % where)
	var run_state := _start_run(CAMPAIGN)
	assert_true(run_state.get_max_durability(&"burn") == 0 and is_equal_approx(run_state.get_boss_sword_power(), 0.5), "a plain campaign run: the sword never wears and does half")


## What a sword does besides damage: how often and how far it swings, its slow and its freeze.
func _control(mode_id: StringName, sword: StringName) -> Dictionary:
	_start_run(mode_id)
	var commander := await _commander(sword)
	var target := _dummy(Vector3(0, 0, -1.3))
	await _settle()
	var interval: float = commander.get_stat(&"attack_interval", 0.45)
	var reach: float = commander._hit_range(1)
	_strike(commander, 1)
	var slow: float = target.slow_pct
	var frozen := 0.0
	if sword == &"frost":
		_strike(commander, LAST)
		var nova := commander._frost_nova as FrostNova
		nova.set_physics_process(false)
		for i in 60:
			nova.tick(1.0 / 60.0)
			frozen = maxf(frozen, target.frozen_timer)
	commander.free()
	target.free()
	return {"interval": interval, "reach": reach, "slow": slow, "frozen": frozen}


func test_reach_speed_and_control_are_unchanged() -> void:
	for sword in BOSS_SWORDS:
		var whole := await _control(ENDLESS, sword)
		var there := await _control(CAMPAIGN, sword)
		assert_true(is_equal_approx(there.interval, whole.interval) and is_equal_approx(there.reach, whole.reach), "%s: the same speed and reach" % sword)
		if sword == &"frost":
			assert_true(whole.slow > 0.0 and is_equal_approx(there.slow, whole.slow), "frost: the same slow (%s)" % there.slow)
			assert_true(whole.frozen > 0.0 and is_equal_approx(there.frozen, whole.frozen), "frost: the same freeze (%s s)" % there.frozen)
