extends Node3D
## Runner for what the elites of the cave can do (levels/cave/enemies):
## - the ice spider's web holds the commander until two swings, lets go in the end, and a dash passes over it
## - the frost mage lays circles of ice ahead of a running commander and flicks shards between two spells; an elite's
##   blizzard comes down on the commander from afar, on the mage, wider and harder, up close
## - the spider rider backs away as it shoots; the elite's red arrow takes the same share of full HP whatever the wave and the armour, and misses one
##   that steps aside or dashes
## - the elite armour's shield drinks the blows it blocks and throws them back, then hangs open
## - the jade guard turns to ice once instead of dying, blows up around it and comes out with full HP
## - the troll's snowball grows as it rolls and breaks on the sword while small
## - the giant sweeps breath and slam at once, and the head it loses blows up unless broken
## - the bat screams up at its tower before it climbs and puts those near it out, unless it is called away first
## - the barbarian bores in as it whirls and sends a split on from its chop; the elite whirls after the commander,
##   then stands dizzy
## - the slime swallows an ally and lets it out when killed
## - the ice bones stand up once, unless their pile is scattered
## - the archer's fan spares whoever stands between two strips
## - the miner is out of reach under the floor and comes up past the commander
## - an elite's areas are the bigger ones, and a cut leaves a gap in the web without taking half of it
## - normal units have none of it, and a field of elites takes turns
## Every test_ function is in TESTS.
## Runs on physics ticks; add --fixed-fps 60 to run it faster than real time.

const MemorySave := preload("res://tests/memory_save.gd")
const UNITS := "res://levels/cave/enemies/units/%s.tscn"
const COMMANDER := preload("res://entities/commander/commander.tscn")
const CaveEnemy := preload("res://levels/cave/enemies/cave_enemy.gd")
const Web := preload("res://levels/cave/enemies/spider_web.gd")
const Blizzard := preload("res://levels/cave/enemies/blizzard.gd")
const Snowball := preload("res://levels/cave/enemies/snowball.gd")
const HeadBomb := preload("res://levels/cave/enemies/head_bomb.gd")
const BonePile := preload("res://levels/cave/enemies/bone_pile.gd")
const Miner := preload("res://levels/cave/enemies/miner.gd")
const Bat := preload("res://levels/cave/enemies/bat.gd")
const TOWER := preload("res://entities/tower/cannon.tscn")
const AWAY := Vector3(-30.0, 0.05, 0.0)
const DeadlyArrow := preload("res://levels/cave/enemies/deadly_arrow.gd")

const TESTS: Array[StringName] = [
	&"test_web_holds",
	&"test_web_edges",
	&"test_spider_spits",
	&"test_ice_chain",
	&"test_blizzard",
	&"test_deadly_arrow",
	&"test_rider_backs_off",
	&"test_soul_shield",
	&"test_guard_ice",
	&"test_snowball",
	&"test_giant_sweep",
	&"test_giant_head",
	&"test_giant_post_freed",
	&"test_bat_scream",
	&"test_whirl_and_split",
	&"test_berserk",
	&"test_slime_swallows",
	&"test_bones_rise",
	&"test_archer_fan",
	&"test_miner_burrows",
	&"test_elite_sizes",
	&"test_web_slash",
	&"test_normal_units",
	&"test_turns",
]

var passes := 0
var fails := 0
var _field: Node3D
var _hero: CharacterBody3D


func _ready() -> void:
	MemorySave.use()
	_build_floor()
	var camera := Camera3D.new()
	add_child(camera)
	camera.look_at_from_position(Vector3(0.0, 14.0, 10.0), Vector3.ZERO)
	camera.make_current()
	_hero = COMMANDER.instantiate() as CharacterBody3D
	add_child(_hero)
	# "-- test_web_holds test_turns" runs only those.
	var asked := OS.get_cmdline_user_args()
	for test: StringName in TESTS:
		if asked.is_empty() or asked.has(String(test)):
			await call(test)
	print("TEST SUMMARY: %d PASSED, %d FAILED" % [passes, fails])
	get_tree().quit(0 if fails == 0 else 1)


func assert_true(cond: bool, test_name: String) -> void:
	if cond:
		passes += 1
		print("  [PASS] %s" % test_name)
	else:
		fails += 1
		print("  [FAIL] %s" % test_name)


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


## Runs until check is true or frames run out; returns whether it came true. The commander does not die of it.
func _until(check: Callable, frames: int) -> bool:
	for i in frames:
		await get_tree().physics_frame
		if check.call():
			return true
		_hero.health.hp = maxi(_hero.health.hp, _hero.health.max_hp / 2)
	return false


func _reset() -> void:
	if _field != null:
		_field.queue_free()
	_field = Node3D.new()
	add_child(_field)
	CaveEnemy._elite_uses.clear()
	_hero.global_position = Vector3.UP * 0.05
	_hero.velocity = Vector3.ZERO
	_hero.is_dodging = false
	_hero._dodge_cooldown_timer = 0.0
	_hero.health.hp = _hero.health.max_hp
	_hero.status.clear()
	_walk(Vector2.ZERO)
	await _frames(3)


func _spawn(unit: String, at: Vector3, elite := true, damage_mult := 1.0) -> Enemy:
	var enemy := (load(UNITS % unit) as PackedScene).instantiate() as Enemy
	enemy.position = at + Vector3.UP * 0.05
	var data := enemy.data.duplicate() as EnemyData
	var rules: Array[StringName] = [&"PLAYER"]
	rules.append_array(data.target_rules)
	data.target_rules = rules
	data.aggro_range = maxf(data.aggro_range, 16.0)
	enemy.data = data
	_field.add_child(enemy)
	enemy.apply_wave_scale(20.0, damage_mult, 1.0)
	if elite:
		enemy.make_elite(1.5)
	enemy.spawn_grace = false
	enemy.is_in_spawn_zone = false
	enemy.change_state(Enums.EnemyState.ADVANCE)
	return enemy


func _walk(way: Vector2) -> void:
	(_hero.get(&"_cmd_input") as CommanderInput).guided_move = way


func _press(command: StringName) -> void:
	(_hero.get(&"_cmd_input") as CommanderInput).register_press(command)


func _in_group(group: StringName) -> Array:
	return get_tree().get_nodes_in_group(group).filter(func(node: Node) -> bool: return not node.is_queued_for_deletion())


func _lay_web(at: Vector3, numbers := IceSpiderData.new()) -> Node3D:
	var web := Web.new()
	web.setup(at + Vector3.UP, at, numbers, false)
	_field.add_child(web)
	return web


func test_web_holds() -> void:
	print("\n[GROUP 1] The web holds")
	await _reset()
	_lay_web(Vector3.ZERO)
	assert_true(await _until(func() -> bool: return _hero.is_snared(), 60), "A web that opens under the commander holds it")
	var at := _hero.global_position
	_walk(Vector2.RIGHT)
	await _frames(40)
	assert_true(_hero.global_position.distance_to(at) < 0.05, "It cannot walk off")
	_press(&"dodge")
	await _frames(10)
	assert_true(not _hero.is_dodging and _hero.global_position.distance_to(at) < 0.05, "Nor dodge")
	var swings := [0]
	var count := func(_step: int, _way: Vector3) -> void: swings[0] += 1
	EventBus.commander_swing_struck.connect(count)
	_press(&"attack")
	assert_true(await _until(func() -> bool: return swings[0] == 1, 90), "It can still swing")
	await _frames(2)
	assert_true(_hero.is_snared(), "One swing does not free it")
	_press(&"attack")
	assert_true(await _until(func() -> bool: return swings[0] == 2, 120), "A second swing")
	await _frames(2)
	assert_true(not _hero.is_snared() and _in_group(Web.GROUP).is_empty(), "Two swings tear the web")
	EventBus.commander_swing_struck.disconnect(count)
	await _frames(40)
	assert_true(_hero.global_position.distance_to(at) > 1.0, "And it walks again")


func test_web_edges() -> void:
	print("\n[GROUP 2] The web's edges")
	await _reset()
	var web := _lay_web(Vector3(4.0, 0.0, 0.0))
	await _frames(60)
	assert_true(web.is_laid() and not _hero.is_snared(), "A web beside the commander lies there")
	_hero.global_position = Vector3(4.0, 0.05, 0.0)
	assert_true(await _until(func() -> bool: return _hero.is_snared(), 10), "Walking into it is caught")
	_hero.global_position = Vector3(12.0, 0.05, 0.0)
	await _frames(3)
	assert_true(not _hero.is_snared(), "Carried off, the commander is free")
	await _reset()
	_hero.is_dodging = true
	_hero._dodge_timer = 5.0
	_lay_web(Vector3.ZERO)
	await _frames(40)
	assert_true(not _hero.is_snared(), "A dash passes over it")
	await _reset()
	var short := IceSpiderData.new()
	short.web_hold_max = 1.0
	_lay_web(Vector3.ZERO, short)
	assert_true(await _until(func() -> bool: return _hero.is_snared(), 60), "Held again")
	assert_true(await _until(func() -> bool: return not _hero.is_snared(), 80), "It lets go by itself in the end")
	await _reset()
	web = _lay_web(Vector3.ZERO)
	await _until(func() -> bool: return _hero.is_snared(), 60)
	web.queue_free()
	await _frames(2)
	assert_true(not _hero.is_snared(), "A web taken off the field holds nobody")


func test_spider_spits() -> void:
	print("\n[GROUP 3] The elite spider")
	await _reset()
	var spider := _spawn("spider", Vector3(6.0, 0.0, 0.0))
	assert_true(await _until(func() -> bool: return spider.get(&"skill") == &"web", 200), "Alone, it spits a web")
	assert_true(await _until(func() -> bool: return _hero.is_snared(), 120), "Which holds a commander that stands still")
	await _reset()
	spider = _spawn("spider", Vector3(6.0, 0.0, 0.0))
	await _until(func() -> bool: return spider.get(&"skill") == &"web", 200)
	spider.take_damage(1000000)
	await _frames(90)
	assert_true(_in_group(Web.GROUP).is_empty(), "Killed before it spits, no web comes")


func test_blizzard() -> void:
	print("\n[GROUP 4] The elite mage")
	var radii := {}
	var damages := {}
	for near: bool in [false, true]:
		await _reset()
		var mage := _spawn("frost_mage", Vector3(3.0 if near else 8.0, 0.0, 0.0))
		mage.set(&"_storm_left", 0.0)
		var numbers := mage.data as FrostMageData
		numbers.blink_within = 0.0
		var came := await _until(func() -> bool: return not _in_group(Blizzard.GROUP).is_empty(), 240)
		assert_true(came, "It calls a blizzard %s" % ("up close" if near else "from afar"))
		if not came:
			continue
		var storm := _in_group(Blizzard.GROUP)[0] as Node3D
		var over: Node3D = mage if near else _hero
		assert_true(Vector2(storm.global_position.x - over.global_position.x, storm.global_position.z - over.global_position.z).length() < 0.6,
				"It comes down on %s" % ("the mage itself" if near else "the commander"))
		radii[near] = storm.get(&"radius")
		damages[near] = storm.get(&"_damage")
		var before: int = _hero.health.hp
		await _frames(3)
		assert_true(_hero.health.hp < before, "It hurts")
		assert_true(_hero.status.strength(StatusComponent.SLOW) > 0.0, "And slows")
		_hero.global_position = Vector3(-20.0, 0.05, 0.0)
		await _frames(2)
		before = _hero.health.hp
		await _frames(40)
		assert_true(_hero.health.hp == before, "Out of it nothing happens")
		mage.take_damage(1000000)
		await _frames(50)
		assert_true(_in_group(Blizzard.GROUP).is_empty(), "It dies down with the mage")
	assert_true(radii.get(true, 0.0) > radii.get(false, 0.0), "Wider up close")
	assert_true(damages.get(true, 0) > damages.get(false, 0), "And harder")


func _arrow_from(rider: Enemy) -> void:
	var arrow := DeadlyArrow.new()
	arrow.setup(rider, rider.data as SpiderRiderData, Vector3(6.0, 0.0, 0.0), Vector3.LEFT, 1.5, 10)
	_field.add_child(arrow)


func test_deadly_arrow() -> void:
	print("\n[GROUP 5] The elite rider's arrow")
	await _reset()
	var full: int = _hero.health.max_hp
	var share := roundi(full * 0.15)
	for wave_damage: float in [1.0, 30.0]:
		await _reset()
		var rider := _spawn("spider_rider", Vector3(40.0, 0.0, 0.0), true, wave_damage)
		rider.set_physics_process(false)
		_arrow_from(rider)
		await _frames(20)
		assert_true(full - _hero.health.hp == share, "It takes 15%% of full HP at %d times the damage (%d)" % [wave_damage, full - _hero.health.hp])
	await _reset()
	var rider := _spawn("spider_rider", Vector3(40.0, 0.0, 0.0))
	rider.set_physics_process(false)
	_hero.health.hp = roundi(full * 0.5)
	var half: int = _hero.health.hp
	_arrow_from(rider)
	await _frames(20)
	assert_true(half - _hero.health.hp == share, "And at half HP")
	await _reset()
	rider = _spawn("spider_rider", Vector3(40.0, 0.0, 0.0))
	rider.set_physics_process(false)
	_hero.is_dodging = true
	_hero._dodge_timer = 5.0
	_arrow_from(rider)
	await _frames(20)
	assert_true(_hero.health.hp == full, "A dash goes through it")
	await _reset()
	rider = _spawn("spider_rider", Vector3(40.0, 0.0, 0.0))
	rider.set_physics_process(false)
	_hero.global_position = Vector3(0.0, 0.05, 1.5)
	await _frames(1)
	_arrow_from(rider)
	await _frames(20)
	assert_true(_hero.health.hp == full, "It misses one that stands beside the strip")
	await _reset()
	rider = _spawn("spider_rider", Vector3(8.0, 0.0, 0.0))
	rider.set(&"_deadly_left", 0.0)
	rider.set(&"_shot_left", 100.0)
	assert_true(await _until(func() -> bool: return rider.get(&"skill") == &"deadly_arrow", 60), "The rider aims")
	var aimed_from := rider.global_position.x
	await _frames(40)
	assert_true(rider.global_position.x > aimed_from + 0.8 and absf((rider.get(&"_blow_from") as Vector3).x
			- rider.global_position.x) < 0.1, "Backing off as it does, its strip with it")
	assert_true(await _until(func() -> bool: return _hero.health.hp == full - share, 120), "And hits a commander that stands still")


func test_soul_shield() -> void:
	print("\n[GROUP 7] The elite armour's shield")
	await _reset()
	_hero.global_position = AWAY
	var armour := _spawn("haunted_armour", Vector3.ZERO)
	armour.speed_multiplier = 0.0
	armour.rotation.y = -PI / 2.0
	var numbers := armour.data as HauntedArmourData
	var blow := func() -> void: armour.take_damage(DamageInfo.new(10, Enums.DamageType.PHYSICAL, _hero))
	for i in numbers.soul_charges:
		blow.call()
		blow.call()
		await _frames(30)
	assert_true(armour.call(&"soul_charges") == numbers.soul_charges, "Each blow it blocks lights a soul, a flurry one")
	await _frames(60)
	assert_true(armour.get(&"skill") != &"soul_wave", "With nobody near it holds them")
	_hero.global_position = Vector3(-6.0, 0.05, 0.0)
	_hero.health.hp = _hero.health.max_hp
	assert_true(await _until(func() -> bool: return armour.get(&"skill") == &"soul_wave", 90), "Near it, it takes aim")
	assert_true(await _until(func() -> bool: return _hero.health.hp < _hero.health.max_hp, 120), "And throws them back")
	assert_true(armour.call(&"soul_charges") == 0, "Its lights are spent")
	assert_true(await _until(func() -> bool: return armour.call(&"is_open"), 60), "Its shield hangs at its side")
	_hero.global_position = armour.global_position + Vector3(-2.0, 0.0, 0.0)
	var open_blow := DamageInfo.new(10, Enums.DamageType.PHYSICAL, _hero)
	assert_true(not armour.call(&"blocks_hit", open_blow), "A blow from the front goes through")
	assert_true(await _until(func() -> bool: return not armour.call(&"is_open"), 240), "Then it raises the shield again")
	assert_true(armour.call(&"blocks_hit", open_blow), "And blocks")
	await _reset()
	_hero.global_position = AWAY
	var plain := _spawn("haunted_armour", Vector3.ZERO, false)
	plain.rotation.y = -PI / 2.0
	plain.take_damage(DamageInfo.new(10, Enums.DamageType.PHYSICAL, _hero))
	assert_true(plain.call(&"soul_charges") == 0, "A normal armour keeps nothing")


func test_guard_ice() -> void:
	print("\n[GROUP 7b] The jade guard's ice")
	for lethal: bool in [false, true]:
		await _reset()
		_hero.global_position = Vector3(-30.0, 0.05, 0.0)
		var guard := _spawn("jade_guard", Vector3.ZERO)
		var full := guard.health.max_hp
		await _frames(5)
		guard.take_damage(full * 2 if lethal else ceili(full * 0.8))
		var how := "A blow that would kill it" if lethal else "Under a quarter of its HP"
		assert_true(not guard.is_dead and guard.get(&"skill") == &"ice", "%s: it shuts itself in ice" % how)
		var hp := guard.health.hp
		var at := guard.global_position
		guard.take_damage(full * 2)
		assert_true(guard.health.hp == hp and guard.get_untyped_resist() == 0.0, "Nothing hurts it in there")
		assert_true(not guard.apply_stun(1.0) and not guard.break_guard(3.0), "Nor stuns it or breaks the ice")
		guard.call(&"interrupt_channel")
		guard.call(&"_cut_lunge")
		await _frames(120)
		assert_true(guard.get(&"skill") == &"ice" and guard.global_position.distance_to(at) < 0.1
				and guard.anim_player.speed_scale == 0.0, "It stays put, frozen stiff")
		# One time the commander stands by it as it blows up, the other time just outside.
		var data := guard.call(&"_guard_data") as JadeGuardData
		var reach: float = guard.call(&"sized", data.blast_radius)
		_hero.global_position = at + Vector3(reach + (0.6 if lethal else -1.5), 0.0, 0.0)
		_hero.velocity = Vector3.ZERO
		_hero.health.hp = _hero.health.max_hp
		await _frames(30)
		assert_true(_hero.health.hp == _hero.health.max_hp, "The block of ice itself hurts nobody")
		assert_true(await _until(func() -> bool: return guard.get(&"skill") == &"", 240), "Then it breaks out")
		assert_true((_hero.health.hp < _hero.health.max_hp) != lethal,
				"The blast spares the commander outside" if lethal else "The blast hurts the commander near it")
		_hero.global_position = Vector3(-30.0, 0.05, 0.0)
		assert_true(guard.health.hp == full and guard.get(&"_shell") == null, "With full HP and no ice left")
		await _frames(60)
		assert_true(guard.global_position.distance_to(at) > 0.3, "And walks on")
		guard.take_damage(full * 2)
		assert_true(guard.is_dead, "The second time it dies")
	await _reset()
	_hero.global_position = Vector3(-30.0, 0.05, 0.0)
	var normal := _spawn("jade_guard", Vector3.ZERO, false)
	normal.take_damage(ceili(normal.health.max_hp * 0.8))
	assert_true(normal.get(&"skill") == &"" and normal.is_invulnerable(), "A normal one only has its light")
	normal.set(&"_invuln_timer", 0.0)
	normal.take_damage(normal.health.max_hp)
	assert_true(normal.is_dead, "And dies")
	await _reset()
	var doomed := _spawn("jade_guard", Vector3.ZERO)
	doomed.take_damage(DamageInfo.true_damage(doomed.health.max_hp))
	assert_true(doomed.is_dead, "Scripted damage kills it at once")


## What lies on the field of that script.
func _objects(script: GDScript) -> Array:
	return _in_group(&"enemy_skill_object").filter(func(node: Node) -> bool: return node.get_script() == script)


func _swing(way: Vector3) -> void:
	EventBus.commander_swing_struck.emit(0, way)


## Rolls a snowball along +X from the origin.
func _roll(troll: Enemy) -> Node3D:
	var ball := Snowball.new()
	ball.setup(troll, SnowTrollData.new(), Vector3.RIGHT, 20)
	_field.add_child(ball)
	return ball


func test_snowball() -> void:
	print("\n[GROUP 7c] The troll's snowball")
	var lost: Array[int] = []
	for distance: float in [3.0, 13.0]:
		await _reset()
		var troll := _spawn("snow_troll", Vector3(-40.0, 0.0, 0.0))
		troll.set_physics_process(false)
		_hero.global_position = Vector3(distance, 0.05, 0.0)
		await _frames(1)
		var full: int = _hero.health.max_hp
		_roll(troll)
		await _until(func() -> bool: return _hero.health.hp < full, 240)
		lost.append(full - _hero.health.hp)
		assert_true(_objects(Snowball).is_empty(), "It bursts on the commander at %.0f m" % distance)
	assert_true(lost[0] > 0 and lost[1] > lost[0], "The further it rolls the more it hurts (%d, %d)" % lost)
	await _reset()
	_hero.global_position = Vector3(8.0, 0.05, 3.2)
	await _frames(1)
	var past := _roll(null)
	assert_true(await _until(func() -> bool: return not is_instance_valid(past), 300) and _hero.health.hp == _hero.health.max_hp,
			"It rolls past one that stepped aside, and ends")
	for early: bool in [true, false]:
		await _reset()
		_hero.global_position = Vector3(3.0 if early else 11.5, 0.05, 2.0)
		await _frames(1)
		var ball := _roll(null)
		await _until(func() -> bool: return ball.global_position.x > (2.5 if early else 11.0), 240)
		_swing(Vector3.FORWARD)
		await _frames(2)
		assert_true(is_instance_valid(ball) != early, "A swing breaks it while small" if early else "Not once it is big")
	await _reset()
	var thrower := _spawn("snow_troll", Vector3(9.0, 0.0, 0.0))
	assert_true(await _until(func() -> bool: return thrower.get(&"skill") == &"snowball", 150), "An elite far off packs one")
	assert_true(await _until(func() -> bool: return not _objects(Snowball).is_empty(), 120), "And rolls it")


func test_giant_sweep() -> void:
	print("\n[GROUP 7d] The giant's two heads")
	await _reset()
	var giant := _spawn("ice_giant", Vector3(6.0, 0.0, 0.0))
	assert_true(await _until(func() -> bool: return giant.get(&"skill") == &"both_heads", 120), "It uses both at once")
	giant.speed_multiplier = 0.0
	var at := giant.global_position
	_hero.global_position = at + Vector3(-7.0, 0.05, 0.0)
	_hero.health.hp = _hero.health.max_hp
	assert_true(await _until(func() -> bool: return _hero.health.hp < _hero.health.max_hp, 200), "The breath reaches past the slam")
	assert_true(await _until(func() -> bool: return giant.get(&"skill") == &"", 200), "And it ends")
	await _reset()
	giant = _spawn("ice_giant", Vector3(6.0, 0.0, 0.0))
	await _until(func() -> bool: return giant.get(&"skill") == &"both_heads", 120)
	_hero.global_position = giant.global_position + Vector3(6.5, 0.05, 0.0)
	_hero.health.hp = _hero.health.max_hp
	await _frames(145)
	assert_true(_hero.health.hp == _hero.health.max_hp, "Behind it, out of the slam, is safe")


func test_giant_post_freed() -> void:
	print("\n[GROUP 7e2] A cocoon gone from under the giant")
	await _reset()
	_hero.global_position = AWAY
	var brood := (load("res://levels/cave/brood.tscn") as PackedScene).instantiate() as Enemy
	brood.data = load("res://levels/cave/brood_data.tres").duplicate()
	brood.position = Vector3(3.0, 0.0, 0.0)
	_field.add_child(brood)
	var giant := _spawn("ice_giant", Vector3.ZERO, false)
	await _frames(5)
	assert_true(giant.call(&"_post") == brood, "It takes the cocoon as its post")
	brood.free()
	assert_true(giant.call(&"_post") == null, "Freed, the cocoon is no post at once")


func test_giant_head() -> void:
	print("\n[GROUP 7e] The head the giant loses")
	for how: String in ["near", "far", "broken"]:
		await _reset()
		_hero.global_position = Vector3(-4.0, 0.05, 6.0)
		var giant := _spawn("ice_giant", Vector3.ZERO)
		giant.skill_cooldown = 100.0
		await _frames(3)
		giant.take_damage(ceili(giant.health.max_hp * 0.6))
		assert_true(await _until(func() -> bool: return not _objects(HeadBomb).is_empty(), 60), "A head falls off (%s)" % how)
		var head: Node3D = _objects(HeadBomb)[0]
		# Only the head can hurt from here.
		giant.set_physics_process(false)
		await _until(func() -> bool: return head.get(&"_lies"), 60)
		var out := 8.0 if how == "far" else 1.6
		_hero.global_position = head.global_position + Vector3(0.0, 0.05, out)
		_hero.velocity = Vector3.ZERO
		await _frames(2)
		_hero.health.hp = _hero.health.max_hp
		if how == "broken":
			_swing(Vector3.FORWARD)
			await _frames(5)
			assert_true(is_instance_valid(head) and not head.is_queued_for_deletion(), "One swing does not break it")
			_swing(Vector3.FORWARD)
			await _frames(3)
			assert_true(not is_instance_valid(head), "Two do")
			await _frames(200)
		else:
			assert_true(await _until(func() -> bool: return not is_instance_valid(head), 240), "It blows up")
			await _frames(2)
		assert_true((_hero.health.hp < _hero.health.max_hp) == (how == "near"),
				"It hurts whoever is near" if how == "near" else "And hurts nobody")


func test_bat_scream() -> void:
	print("\n[GROUP 7f] The bat's scream")
	for how: String in ["scream", "pulled", "normal"]:
		await _reset()
		_hero.global_position = AWAY
		var near := TOWER.instantiate() as Tower
		var far := TOWER.instantiate() as Tower
		_field.add_child(near)
		_field.add_child(far)
		near.global_position = Vector3(3.0, 0.0, 0.0)
		far.global_position = Vector3(14.0, 0.0, 0.0)
		for tower: Tower in [near, far]:
			tower.add_to_group(&"tower")
		var bat := _spawn("bat", Vector3(0.0, 0.0, 5.0), how != "normal")
		bat.set(&"prey", near)
		bat.set(&"_seek_left", 100.0)
		bat.global_position = near.global_position + Vector3(0.5, 0.05, 0.0)
		if how == "normal":
			await _frames(200)
			assert_true(not near.status.has(StatusComponent.FIRE_SLOW), "A normal bat does not scream")
			continue
		assert_true(await _until(func() -> bool: return bat.call(&"is_drawing_breath"), 30), "Under its tower it draws breath")
		assert_true(bat.global_position.y < 1.0, "Before it climbs")
		if how == "pulled":
			# As near as the taunt reaches.
			_hero.global_position = Vector3(-2.0, 0.05, 0.0)
			await _frames(1)
			bat.apply_commander_taunt(_hero, 5.0)
			await _frames(2)
			assert_true(not bat.call(&"is_drawing_breath"), "The taunt takes its breath")
			await _frames(90)
			assert_true(not near.status.has(StatusComponent.FIRE_SLOW), "Called away it does not scream")
			continue
		assert_true(await _until(func() -> bool: return near.status.has(StatusComponent.FIRE_SLOW), 90), "Then the tower is out")
		assert_true(not far.status.has(StatusComponent.FIRE_SLOW), "One far off is not")
		assert_true(await _until(func() -> bool: return bat.call(&"is_perched"), 90), "And up it goes")
		assert_true(await _until(func() -> bool: return near.status.strength(StatusComponent.FIRE_SLOW) == 0.0, 200),
				"The tower comes back on")


func test_berserk() -> void:
	print("\n[GROUP 7g] The berserk barbarian")
	await _reset()
	var man := _spawn("fallen_barbarian", Vector3(6.0, 0.0, 0.0))
	man.skill_cooldown = 0.0
	await _frames(20)
	assert_true(man.get(&"skill") != &"berserk", "Not with full HP")
	man.health.hp = roundi(man.health.max_hp * 0.4)
	assert_true(await _until(func() -> bool: return man.get(&"skill") == &"berserk", 240), "Under half its HP it goes berserk")
	_hero.global_position = man.global_position + Vector3(-8.0, 0.0, 0.0)
	var gap := man.global_position.distance_to(_hero.global_position)
	var full: int = _hero.health.max_hp
	_hero.health.hp = full
	assert_true(await _until(func() -> bool: return _hero.health.hp < full, 260), "It whirls after the commander and cuts it")
	assert_true(man.global_position.distance_to(_hero.global_position) < gap - 3.0, "It came all the way")
	assert_true(await _until(func() -> bool: return man.get(&"_dizzy"), 320), "Then it is dizzy")
	_hero.global_position = man.global_position + Vector3(-1.8, 0.0, 0.0)
	_hero.health.hp = full
	var at := man.global_position
	await _frames(90)
	assert_true(_hero.health.hp == full and man.global_position.distance_to(at) < 0.2, "It stands there and does nothing")
	assert_true(await _until(func() -> bool: return man.get(&"skill") != &"berserk", 60), "It pulls itself together")
	assert_true(man.get(&"_whirl_look") == null and is_zero_approx((man.get_node(^"Model") as Node3D).rotation.z), "And stands straight")


func test_slime_swallows() -> void:
	print("\n[GROUP 7h] The slime swallows")
	await _reset()
	_hero.global_position = AWAY
	var slime := _spawn("slime", Vector3.ZERO)
	var small := _spawn("miner", Vector3(2.5, 0.0, 0.0), false)
	var elite := _spawn("miner", Vector3(0.0, 0.0, 2.5))
	small.set_physics_process(false)
	elite.set_physics_process(false)
	await _frames(90)
	assert_true(is_instance_valid(small) and slime.get(&"skill") != &"swallow", "Unhurt it swallows nobody")
	small.set_physics_process(true)
	small.global_position = slime.global_position + Vector3(2.5, 0.0, 0.0)
	slime.health.hp = roundi(slime.health.max_hp * 0.4)
	var hp := slime.health.hp
	assert_true(await _until(func() -> bool: return not is_instance_valid(small), 300), "Hurt, it swallows a small ally")
	assert_true(slime.health.hp > hp, "And heals")
	await _frames(400)
	assert_true(is_instance_valid(elite) and not elite.is_dead, "Never an elite")
	var before := get_tree().get_node_count_in_group(&"enemy")
	slime.take_damage(slime.health.max_hp * 3)
	await _frames(5)
	var freed := get_tree().get_nodes_in_group(&"enemy").filter(
			func(unit: Node) -> bool: return unit != elite and unit.get_script() == elite.get_script())
	assert_true(freed.size() == 1 and (freed[0] as Enemy).health.hp == (freed[0] as Enemy).health.max_hp,
			"Killed, it lets it out again")
	assert_true(get_tree().get_node_count_in_group(&"enemy") == before - 1 + 3, "Beside its two halves")


func test_bones_rise() -> void:
	print("\n[GROUP 7i] The ice bones stand up again")
	for smashed: bool in [false, true]:
		await _reset()
		_hero.global_position = AWAY
		var bones := _spawn("ice_bones", Vector3.ZERO)
		var kills := [0]
		var count := func(_id: StringName, _wave: int, _gold: int, _xp: float, _mithril: int, _at: Vector3, _source: StringName,
				_hero_hit: bool, _boss: bool) -> void: kills[0] += 1
		EventBus.enemy_died.connect(count)
		await _frames(3)
		bones.take_damage(bones.health.max_hp * 2)
		await _frames(2)
		assert_true(not bones.is_dead and bones.is_reviving and _objects(BonePile).size() == 1 and kills[0] == 0,
				"Killed, it falls into a pile")
		assert_true(not (bones.get_node(^"Model") as Node3D).visible and not bones.can_be_targeted(), "No tower aims at it")
		if smashed:
			_hero.global_position = bones.global_position + Vector3(0.0, 0.05, 1.8)
			await _frames(2)
			_swing(Vector3.FORWARD)
			_swing(Vector3.FORWARD)
			await _frames(2)
			assert_true(bones.is_reviving, "Two swings are not enough")
			_swing(Vector3.FORWARD)
			await _frames(2)
			assert_true(bones.is_dead and kills[0] == 1 and _objects(BonePile).is_empty(), "A third finishes it, one kill")
			await _frames(200)
			assert_true(not is_instance_valid(bones) or bones.is_dead, "It stays down")
		else:
			assert_true(await _until(func() -> bool: return not bones.is_reviving, 220), "Then it stands up")
			assert_true(bones.health.hp == roundi(bones.health.max_hp * 0.5) and (bones.get_node(^"Model") as Node3D).visible
					and _objects(BonePile).is_empty(), "With half its HP and the pile gone")
			bones.take_damage(bones.health.max_hp * 2)
			assert_true(bones.is_dead and kills[0] == 1, "The second time it dies")
		EventBus.enemy_died.disconnect(count)


func test_archer_fan() -> void:
	print("\n[GROUP 7j] The archer's fan")
	for between: bool in [false, true]:
		await _reset()
		var archer := _spawn("frost_archer", Vector3(7.0, 0.0, 0.0))
		assert_true(await _until(func() -> bool: return archer.get(&"skill") == &"ice_fan", 200), "It draws three arrows")
		var way: Vector3 = (archer.get(&"_ways") as Array)[1]
		# Half way between two strips, the length of the arrows' flight from it.
		_hero.global_position = archer.global_position + way.rotated(Vector3.UP, deg_to_rad(12.0) if between else 0.0) * 7.0
		_hero.velocity = Vector3.ZERO
		await _frames(1)
		_hero.health.hp = _hero.health.max_hp
		await _until(func() -> bool: return archer.get(&"skill") == &"", 140)
		assert_true((_hero.health.hp < _hero.health.max_hp) != between and _hero.status.has(StatusComponent.SLOW) != between,
				"Between two strips it is safe" if between else "In a strip it is hurt and slowed")


func test_miner_burrows() -> void:
	print("\n[GROUP 7k] The miner digs")
	for stays: bool in [true, false]:
		await _reset()
		var miner := _spawn("miner", Vector3(11.0, 0.0, 0.0))
		assert_true(await _until(func() -> bool: return miner.call(&"is_underground"), 240), "It digs itself in")
		var hp := miner.health.hp
		miner.take_damage(miner.health.max_hp * 2)
		assert_true(miner.health.hp == hp and not miner.can_be_targeted(), "Nothing reaches it down there")
		assert_true(await _until(func() -> bool: return miner.get(&"_dig") == Miner.Dig.RISING, 200), "It comes up")
		if not stays:
			_hero.global_position += Vector3(0.0, 0.0, 6.0)
			_hero.velocity = Vector3.ZERO
		_hero.health.hp = _hero.health.max_hp
		await _until(func() -> bool: return not miner.call(&"is_underground"), 90)
		await _frames(1)
		if stays:
			assert_true(miner.global_position.x < -0.6, "On the far side of the commander")
		assert_true((_hero.health.hp < _hero.health.max_hp) == stays, "It hits one that stays" if stays else "It misses one that left")
		assert_true((miner.get_node(^"Model") as Node3D).visible and miner.can_be_targeted(), "It can be hit again")
		assert_true(await _until(func() -> bool: return miner.get(&"skill") == &"", 90)
				and is_zero_approx((miner.get_node(^"Model") as Node3D).position.y), "And stands on the floor")


func test_ice_chain() -> void:
	print("\n[GROUP 3b] The mage's chain of ice")
	await _reset()
	var mage := _spawn("frost_mage", Vector3(5.0, 0.0, 0.0), false)
	mage.speed_multiplier = 0.0
	assert_true(await _until(func() -> bool: return mage.get(&"skill") == &"spell", 300), "It starts a spell")
	_walk(Vector2.DOWN)
	assert_true(await _until(func() -> bool: return (mage.get(&"_marks") as Array).size() == 3, 300), "It lays three circles")
	var marks: Array = mage.get(&"_marks")
	assert_true((marks[2] as Vector3).distance_to(marks[0]) > 2.0, "The later ones ahead of a running commander")
	_walk(Vector2.ZERO)
	await _until(func() -> bool: return mage.get(&"skill") == &"", 200)
	_hero.global_position = Vector3(0.0, 0.05, 0.0)
	_hero.velocity = Vector3.ZERO
	_hero.health.hp = _hero.health.max_hp
	assert_true(await _until(func() -> bool: return _hero.health.hp < _hero.health.max_hp, 100), "A shard finds one that stands still")
	assert_true(_hero.status.has(StatusComponent.SLOW), "And slows")


func test_rider_backs_off() -> void:
	print("\n[GROUP 6b] The rider backs off as it shoots")
	for elite: bool in [false, true]:
		await _reset()
		var rider := _spawn("spider_rider", Vector3(2.5, 0.0, 0.0), elite)
		rider.set(&"_deadly_left", 1000.0)
		# It walks on until it has turned on the commander.
		await _until(func() -> bool: return rider.get(&"holding_ground"), 120)
		var from := rider.global_position.x
		await _frames(60)
		assert_true(rider.global_position.x > from + 1.0, "It gives ground")
		assert_true(rider.get(&"skill") == &"" and rider.global_position.y < 0.3, "Rushed, it stays on the floor")
		var facing := Vector3(sin(rider.rotation.y), 0.0, cos(rider.rotation.y))
		assert_true(facing.x < -0.9, "Facing the commander")
		# The model is from a bought pack that is not in the repository (CaveMonsterModel): without it, as in CI,
		# there is no walk to play either way.
		var walks := rider.anim_player != null and rider.anim_player.has_animation(rider.data.anim_walk)
		if walks:
			assert_true(rider.anim_player.speed_scale < 0.0, "Walking backwards")
		_hero.global_position = Vector3(-30.0, 0.05, 0.0)
		await _frames(30)
		if walks:
			assert_true(rider.anim_player.speed_scale > 0.0, "Left alone, it walks forwards again")
		# The commander just past its distance: it stands, and does not step to and fro.
		_hero.global_position = rider.global_position + Vector3(-8.0, 0.0, 0.0)
		await _until(func() -> bool: return rider.get(&"holding_ground"), 240)
		_hero.global_position = rider.global_position + Vector3(-9.3, 0.0, 0.0)
		await _frames(2)
		var stood := rider.global_position
		var turns := 0
		var was := rider.velocity.x
		for i in 60:
			await get_tree().physics_frame
			turns += int(rider.velocity.x * was < 0.0)
			was = rider.velocity.x
		assert_true(turns == 0 and rider.global_position.distance_to(stood) < 0.2, "At its distance it stands still")


func test_whirl_and_split() -> void:
	print("\n[GROUP 7f2] The barbarian's whirl and split")
	await _reset()
	var man := _spawn("fallen_barbarian", Vector3(4.5, 0.0, 0.0), false)
	man.speed_multiplier = 0.0
	await _until(func() -> bool: return man.is_after_hero(), 240)
	man.speed_multiplier = 1.0
	man.skill_cooldown = 0.0
	assert_true(await _until(func() -> bool: return man.get(&"skill") == &"spin", 200), "It winds up at a distance")
	var from := man.global_position
	assert_true(await _until(func() -> bool: return man.get(&"_stage") == 2, 200), "And whirls")
	assert_true(man.global_position.distance_to(from) > 2.0, "Boring in as it does")
	var numbers := man.data as FallenBarbarianData
	var way: Vector3 = man.get(&"_split_way")
	_hero.global_position = man.global_position + way * (numbers.spin_radius + 3.0)
	_hero.velocity = Vector3.ZERO
	await _frames(1)
	_hero.health.hp = _hero.health.max_hp
	assert_true(await _until(func() -> bool: return _hero.health.hp < _hero.health.max_hp, 90), "The split reaches past the chop")


func test_elite_sizes() -> void:
	print("\n[GROUP 7l] An elite's areas")
	await _reset()
	_hero.global_position = AWAY
	for unit: String in ["spider", "frost_mage", "spider_rider", "haunted_armour", "jade_guard", "miner", "frost_archer",
			"snow_troll", "ice_giant", "fallen_barbarian", "slime"]:
		var normal := _spawn(unit, Vector3.ZERO, false)
		var elite := _spawn(unit, Vector3(3.0, 0.0, 0.0))
		assert_true(normal.skill_size_mult() == 1.0 and elite.skill_size_mult() == GameConfig.enemy_elite_skill_size,
				"The elite %s reaches wider" % unit)
		normal.queue_free()
		elite.queue_free()


func test_web_slash() -> void:
	print("\n[GROUP 7m] A cut across the web")
	await _reset()
	var web := _lay_web(Vector3(4.0, 0.0, 0.0))
	await _until(func() -> bool: return web.is_laid(), 60)
	await _frames(20)
	var sheet: MeshInstance3D = web.get(&"_sheet")
	var whole := sheet.mesh.get_aabb()
	_hero.global_position = Vector3(2.0, 0.05, 0.0)
	await _frames(1)
	_swing(Vector3.RIGHT)
	await _frames(20)
	var cut := sheet.mesh.get_aabb()
	assert_true(absf(cut.size.x - whole.size.x) < 0.4 and absf(cut.size.z - whole.size.z) < 0.4,
			"The web keeps its shape on both sides of the cut")


func test_normal_units() -> void:
	print("\n[GROUP 8] Normal units")
	for unit: String in ["spider", "frost_mage", "spider_rider"]:
		await _reset()
		var enemy := _spawn(unit, Vector3(6.0, 0.0, 0.0), false)
		var used := false
		for i in 420:
			await get_tree().physics_frame
			_hero.health.hp = _hero.health.max_hp
			used = used or enemy.get(&"skill") in [&"web", &"storm", &"deadly_arrow"]
		assert_true(not used, "A normal %s has no elite skill" % unit)
	for unit: Array in [["snow_troll", 8.0], ["ice_giant", 5.0], ["fallen_barbarian", 6.0], ["frost_archer", 6.0], ["miner", 7.0]]:
		await _reset()
		var enemy := _spawn(unit[0], Vector3(unit[1], 0.0, 0.0), false)
		enemy.health.hp = roundi(enemy.health.max_hp * 0.4)
		var used := false
		for i in 300:
			await get_tree().physics_frame
			_hero.health.hp = _hero.health.max_hp
			used = used or enemy.get(&"skill") in [&"snowball", &"both_heads", &"berserk", &"ice_fan", &"burrow"]
		assert_true(not used and _objects(HeadBomb).is_empty(), "A normal %s has no elite skill" % unit[0])
	await _reset()
	_hero.global_position = AWAY
	var frail := _spawn("ice_bones", Vector3.ZERO, false)
	frail.take_damage(frail.health.max_hp * 2)
	assert_true(frail.is_dead, "Normal ice bones die at once")
	await _reset()
	_hero.global_position = Vector3(-30.0, 0.05, 0.0)
	_spawn("haunted_armour", Vector3.ZERO, false)
	var bones := _spawn("ice_bones", Vector3(1.5, 0.0, 1.0), false)
	await _frames(240)
	assert_true(not bones.has_ward, "A normal armour wards nobody")


func test_turns() -> void:
	print("\n[GROUP 9] A field of elites")
	await _reset()
	for i in 5:
		_spawn("spider_rider", Vector3(8.0, 0.0, i * 2.0 - 4.0))
	var most := 0
	for i in 480:
		await get_tree().physics_frame
		_hero.health.hp = _hero.health.max_hp
		most = maxi(most, get_tree().get_nodes_in_group(&"enemy").filter(
				func(unit: Node) -> bool: return unit.get(&"skill") == &"deadly_arrow").size())
	assert_true(most == 1, "Five riders aim one at a time (%d)" % most)
	await _reset()
	assert_true(get_tree().get_node_count_in_group(SkillEnemy.CASTER_GROUP) == 0, "No place among the casters stays taken")
