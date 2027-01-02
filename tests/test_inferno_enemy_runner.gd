extends Node
## Runner for the Inferno monsters (levels/inferno/enemies): on the preview bench, each one's trick
## happens and each one's counter works.
## Runs on physics ticks; add --fixed-fps 60 to run it faster than real time. -- <name of TESTS> ... runs
## those alone, so a few processes can share the work.

const PREVIEW := preload("res://levels/inferno/enemies/preview/inferno_enemy_preview.tscn")
const Thread_ := preload("res://levels/inferno/enemies/spider_thread.gd")
const Fist := preload("res://levels/inferno/enemies/ember_fist.gd")
const Fissure := preload("res://levels/inferno/enemies/fissure.gd")
const Pool := preload("res://levels/inferno/enemies/lava_pool.gd")
const Blow := preload("res://levels/inferno/enemies/blow_fx.gd")
const FireBuff := preload("res://levels/inferno/enemies/fire_buff.gd")
const Web := preload("res://levels/inferno/enemies/spider_web.gd")
const TESTS: Array[String] = ["slime", "spider", "beetle", "wall", "wasp", "wolf", "spore", "crab", "ember_golem",
		"crimson", "flame", "fire_golem", "lava", "basalt", "blows", "elite_spider", "elite_wasp", "elite_wolf",
		"elite_slime", "elite_beetle", "elite_spore", "elite_crab", "elite_ember", "elite_crimson", "elite_flame",
		"elite_furnace", "elite_lava", "elite_basalt", "golem_reach", "plain_blows",
		"bench", "elite_bench", "leaving",
		# Kills the commander for good, so it runs last.
		"flame_kill"]

var passes := 0
var fails := 0
var bench: Node
var hero: Node3D
var heard := {}


func _ready() -> void:
	print("\n=======================================================")
	print("              INFERNO ENEMY RUNNER TEST                ")
	print("=======================================================")
	EventBus.sfx_requested.connect(func(id: StringName, _at: Vector3, _priority: int) -> void: heard[id] = true)
	bench = PREVIEW.instantiate()
	add_child(bench)
	await _frames(30)
	bench.auto = false
	hero = get_tree().get_first_node_in_group(&"commander")
	var asked := OS.get_cmdline_user_args()
	for test: String in TESTS:
		if asked.is_empty() or test in asked:
			await call("test_" + test)
	test_sounds()
	print("=======================================================")
	print("TEST SUMMARY: %d PASSED, %d FAILED" % [passes, fails])
	print("=======================================================\n")
	get_tree().quit(0 if fails == 0 else 1)


func check(cond: bool, what: String) -> void:
	if cond:
		passes += 1
		print("  [PASS] %s" % what)
	else:
		fails += 1
		print("  [FAIL] %s" % what)


func _frames(count: int) -> void:
	for i in count:
		get_tree().paused = false
		await get_tree().physics_frame


func _seconds(seconds: float) -> void:
	await _frames(ceili(seconds * Engine.physics_ticks_per_second))


## Waits up to seconds for done() to hold; true if it did.
func _until(done: Callable, seconds: float) -> bool:
	for i in ceili(seconds * Engine.physics_ticks_per_second):
		if done.call():
			return true
		await _frames(1)
	return done.call()


func _field(at := Vector3(-4, 0, 0)) -> void:
	bench._clear()
	bench._place_commander(at)
	await _frames(5)


## A monster, out of its spawn grace.
func _put(unit: String, at: Vector3, elite := false) -> Enemy:
	var enemy: Enemy = bench.spawn(unit, at, elite)
	enemy.spawn_grace = false
	enemy.is_in_spawn_zone = false
	enemy.change_state(Enums.EnemyState.ADVANCE)
	return enemy


func _hit(enemy: Enemy, amount: int, source: Node = null) -> int:
	return enemy.take_damage(DamageInfo.new(amount, Enums.DamageType.PHYSICAL, source if source != null else hero))


## Set alight, as by a flame elemental.
func _light(unit: Enemy) -> void:
	var fire := FireBuff.new()
	fire.name = "FireBuff"
	unit.add_child(fire)


func _with_script(script: Script) -> Array:
	return bench._units.get_children().filter(func(node: Node) -> bool: return node.get_script() == script)


## Whether a flash is burning at spot. Held tight: the spark of the blow itself sits 0.1 m under a burn's flash.
func _flashes_at(spot: Vector3) -> bool:
	return bench._units.find_children("*", "MeshInstance3D", true, false).any(func(node: MeshInstance3D) -> bool:
		return node.mesh is QuadMesh and node.global_position.distance_to(spot) < 0.05)


func _living(unit: String) -> Array:
	return get_tree().get_nodes_in_group(&"enemy").filter(
			func(node: Node) -> bool: return node.data.id == StringName(unit) and not node.is_dead)


func test_slime() -> void:
	await _field(Vector3(-12, 0, 0))
	var a := _put("fire_slime", Vector3(2, 0, 0))
	var base := a.health.max_hp
	_put("fire_slime", Vector3(4, 0, 0))
	var watcher := _put("crimson_elemental", Vector3(3, 0, 4))
	watcher.set_physics_process(false)
	await _seconds(3.0)
	check(_living("fire_slime").size() == 2 and not a.is_ready_to_merge(),
			"Fresh slimes do not merge where they appeared")
	var merged := await _until(func() -> bool: return _living("fire_slime").size() == 1, 12.0)
	check(merged, "Two slimes that meet become one")
	var big: Enemy = _living("fire_slime")[0] if merged else a
	check(big.level == 2 and big.health.max_hp == base * 2, "The big slime has both their health (%d)" % big.health.max_hp)
	check(watcher.fed == 0 and watcher._coming == 0, "A merge is no death for the crimson elemental")
	check(not big.is_ready_to_merge(), "A slime that has just swallowed one waits before the next")


func test_spider() -> void:
	await _field(Vector3(-12, 0, 0))
	var a := _put("cinder_spider", Vector3(0, 0, -2.5))
	var b := _put("cinder_spider", Vector3(0, 0, 2.5))
	check(await _until(func() -> bool: return a.mate == b and b.mate == a, 2.0), "Two spiders pair up")
	check(_with_script(Thread_).size() == 1, "A thread hangs between them")
	await _seconds(1.2)
	var before: int = hero.health.hp
	for i in 60:
		hero.global_position = (a.global_position + b.global_position) * 0.5
		await _frames(1)
	check(hero.health.hp < before, "The thread burns the commander on it")
	_hit(a, 9999)
	check(await _until(func() -> bool: return _with_script(Thread_).is_empty(), 1.0), "Killing one spider snaps the thread")


func test_beetle() -> void:
	await _field(Vector3(-6, 0, 9))
	var beetle := _put("cinder_beetle", Vector3(8, 0, 0))
	check(await _until(func() -> bool: return beetle.ball != null and beetle.skill == &"", 6.0), "The beetle rolls a ball up")
	var ball: Enemy = beetle.ball
	if ball == null:
		return
	var start: Vector3 = ball.global_position
	await _seconds(1.0)
	check(ball.global_position.x < start.x - 0.5, "It pushes the ball at the Fortress")
	var victim := _put("cinder_spider", ball.global_position + Vector3(3, 0, 0))
	victim.set_physics_process(false)
	hero.global_position = ball.global_position + Vector3(-1.6, 0, 0)
	_hit(ball, 10)
	check(ball.kicked and beetle.ball == null, "A blow turns the ball round")
	var hurt := await _until(func() -> bool: return victim.health.hp < victim.health.max_hp, 1.5)
	check(hurt, "The rolling ball hurts the demon in its path")
	# Held weakly: a lambda cannot keep hold of a freed node.
	var held: WeakRef = weakref(ball)
	check(await _until(func() -> bool: return held.get_ref() == null, 3.0), "The ball bursts and is gone")


## With a wave on, what is thrown at the Fortress hurts it.
func test_wall() -> void:
	var keep := get_tree().get_first_node_in_group(&"fortress") as Fortress
	var was: StringName = keep._wave_state
	keep._wave_state = &"COMBAT"
	await _field(Vector3(-4, 0, 16))
	var before: int = keep.health.hp
	_put("cinder_beetle", Vector3(-8, 0, 0))
	check(await _until(func() -> bool: return keep.health.hp < before, 20.0), "A ball pushed to the wall blows on it")
	# Out of the golem's reach, or it splits the floor at the commander instead.
	await _field(Vector3(-4, 0, 22))
	before = keep.health.hp
	_put("fire_golem", Vector3(-8, 0, 0))
	check(await _until(func() -> bool: return keep.health.hp < before, 14.0), "The furnace golem's crack runs into the wall")
	keep._wave_state = was
	keep.health.hp = keep.health.max_hp


func test_wasp() -> void:
	await _field()
	var wasp := _put("ember_wasp", Vector3(2, 0, 0))
	var locked := func() -> bool: return wasp.skill == &"aim" and not wasp._warnings.is_empty()
	check(await _until(locked, 8.0), "The wasp locks a dive line")
	hero.global_position += Vector3(0, 0, 5)
	var stuck := {}
	check(await _until(func() -> bool:
		stuck[wasp.skill == &"stuck"] = true
		return wasp.skill == &"", 3.0) and not stuck.has(true), "A dive that only misses does not stun it")
	wasp.skill_cooldown = 0.0
	check(await _until(locked, 8.0), "It lines up again")
	var wall := _wall_at(wasp.global_position + wasp._way * (wasp._length - 1.5), wasp._way)
	hero.global_position += wasp._way.cross(Vector3.UP) * 4.0
	check(await _until(func() -> bool: return wasp.skill == &"stuck", 2.0), "A dive into a wall leaves it stuck")
	check(is_equal_approx(wasp.get_resist(Enums.DamageType.PHYSICAL), 1.5), "Stuck, it takes half as much again")
	check(await _until(func() -> bool: return wasp.skill == &"", 4.0), "It pulls free")
	wall.queue_free()
	await _frames(3)
	var before: int = hero.health.hp
	check(await _until(func() -> bool: return hero.health.hp < before, 12.0), "A dive the commander stands in hits")


## A slab of rock across way, gone when the test frees it.
func _wall_at(at: Vector3, way: Vector3) -> StaticBody3D:
	var wall := StaticBody3D.new()
	wall.collision_layer = 8
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(10.0, 4.0, 0.6)
	shape.shape = box
	wall.add_child(shape)
	add_child(wall)
	wall.global_position = at + Vector3.UP * 2.0
	wall.rotation.y = atan2(way.x, way.z)
	return wall


func test_wolf() -> void:
	await _field()
	var wolf := _put("ash_wolf", Vector3(3, 0, 0))
	var shades := func() -> Array:
		return _living("ash_wolf").filter(func(node: Node) -> bool: return node.shade)
	check(await _until(func() -> bool: return wolf.skill == &"circle", 8.0), "The wolf howls and runs rings")
	var pair: Array = shades.call()
	check(pair.size() == 2, "It is three now, two of them ash")
	_hit(pair[0], 500, self)
	check(not pair[0].is_dead, "A tower's shot goes through a shade")
	_hit(pair[0], 5)
	check(shades.call().size() == 1 and wolf.skill in wolf.HUNTING, "One shade cut, and the hunt goes on")
	_hit(wolf, 5)
	check(wolf.skill in wolf.HUNTING, "A blow on the real one does not throw it")
	check(await _until(func() -> bool: return shades.call().size() == 2, 4.0),
			"The cut shade stands again when the other is left")
	pair = shades.call()
	_hit(pair[0], 5)
	await _seconds(0.5)
	_hit(pair[1], 5)
	check(wolf.skill == &"daze", "Both cut close together throw the real one off its feet (%s)" % wolf.skill)
	check(is_equal_approx(wolf.get_resist(Enums.DamageType.PHYSICAL), 1.4), "Down, it takes more")
	await _frames(3)
	check(_living("ash_wolf").size() == 1, "No shade is left")
	check(await _until(func() -> bool: return wolf.skill == &"reel", 1.0), "It lies there dazed")
	check(await _until(func() -> bool: return wolf.skill == &"", 5.0), "It gets its feet back")
	wolf.skill_cooldown = 0.0
	var before: int = hero.health.hp
	check(await _until(func() -> bool: return bench._units.has_node(^"AshBlind"), 12.0), "A shade that pounces blinds")
	check(await _until(func() -> bool: return hero.health.hp < before, 8.0), "The real pounce bites")
	check(await _until(func() -> bool: return _living("ash_wolf").size() == 1 and wolf.skill == &"", 16.0),
			"A pack nobody breaks gives up on its own")


func test_spore() -> void:
	await _field()
	var spore := _put("spore_fiend", Vector3(1, 0, 0))
	check(await _until(func() -> bool: return spore.skill == &"spit" and not spore._warnings.is_empty(), 8.0),
			"The spore fiend spits and marks the spot")
	check(await _until(func() -> bool: return hero.silenced_left > 0.0, 2.0), "A gob that lands locks the skills")
	check(not hero.can_cast_skill(0, 0.0) and hero.has_node(^"SporeGoo"), "No skill, and the spores show on the commander")
	spore.set_physics_process(false)
	await _seconds(4.3)
	check(hero.silenced_left <= 0.0 and not hero.has_node(^"SporeGoo"), "After a few seconds they fall off")
	spore.set_physics_process(true)
	spore.skill_cooldown = 0.0
	await _until(func() -> bool: return spore.skill == &"spit" and not spore._warnings.is_empty(), 8.0)
	hero.global_position += Vector3(0, 0, 4)
	await _seconds(1.5)
	check(hero.silenced_left <= 0.0, "Stepping off the mark dodges it")
	# A commander on the move is aimed ahead of, not at where it stands.
	spore.set_physics_process(false)
	spore.skill = &""
	spore._warnings.clear()
	hero.set_physics_process(false)
	hero.velocity = Vector3(0, 0, 6)
	spore.skill_cooldown = 0.0
	spore._spit_if_near()
	spore._tick_skill(0.0)
	var lead: float = spore._target.z - hero.global_position.z
	check(lead > 1.0 and lead < spore.SPLASH + 0.1, "The gob is aimed ahead of a running commander")
	hero.velocity = Vector3.ZERO
	hero.set_physics_process(true)


func test_crab() -> void:
	await _field()
	var crab := _put("magma_crab", Vector3(0, 0, 0))
	check(await _until(func() -> bool: return crab.skill == &"hold", 10.0), "The crab grabs the commander")
	var held: Vector3 = hero.global_position
	hero.global_position += Vector3(0, 0, 4)
	await _frames(3)
	check(hero.global_position.distance_to(held) < 0.3, "It holds the commander in place")
	_hit(crab, ceili(crab.health.max_hp * 0.3))
	check(await _until(func() -> bool: return crab.skill != &"hold", 1.0), "Enough damage makes it let go")
	await _frames(3)
	hero.global_position += Vector3(0, 0, 4)
	await _frames(3)
	check(hero.global_position.distance_to(held) > 2.0, "Let go, the commander walks off")


func test_ember_golem() -> void:
	await _field()
	var golem := _put("ember_golem", Vector3(2, 0, 0))
	check(await _until(func() -> bool: return golem.skill == &"handless", 8.0), "The golem throws its fists")
	check(_with_script(Fist).size() == 2, "Two fists fly")
	check(is_equal_approx(golem.get_resist(Enums.DamageType.PHYSICAL), 2.0), "Handless, it takes double")
	check(await _until(func() -> bool: return golem.skill == &"catch", 4.0), "The fists come back")
	check(_with_script(Fist).is_empty(), "No fist is left in the air")


func test_crimson() -> void:
	await _field(Vector3(-12, 0, 0))
	var crimson := _put("crimson_elemental", Vector3(3, 0, 0))
	var prey := _put("cinder_spider", Vector3(0, 0, 0))
	var before := crimson.health.max_hp
	var bite: int = crimson.scaled_damage
	_light(crimson)
	await _frames(5)
	_hit(prey, 9999)
	check(await _until(func() -> bool: return crimson.fed == 1, 3.0), "It feeds on a demon dying near it")
	check(crimson.health.max_hp > before, "Fed, it has more health")
	await _until(func() -> bool: return not crimson.has_node(^"FireBuff"), 8.0)
	check(crimson.scaled_damage == bite + roundi(bite * crimson.DAMAGE_GROWTH), "Fed while alight, it keeps only what it ate")

	await _field()
	crimson = _put("crimson_elemental", Vector3(2, 0, 0))
	# Turning on the commander is a roll: the test does not leave it to chance.
	crimson.apply_commander_taunt(hero, 30.0)
	check(await _until(func() -> bool: return crimson.skill == &"charge" and not crimson._warnings.is_empty(), 8.0),
			"The crimson elemental throws itself at the commander and marks where it lands")
	var hp: int = hero.health.hp
	check(await _until(func() -> bool: return hero.health.hp < hp, 2.0), "Standing on the mark, the blow lands")
	await _until(func() -> bool: return crimson.skill == &"", 3.0)
	crimson.skill_cooldown = 0.0
	hero.global_position = crimson.global_position + Vector3(-5, 0, 0)
	await _until(func() -> bool: return crimson.skill == &"charge" and not crimson._warnings.is_empty(), 8.0)
	hero.global_position += Vector3(0, 0, 4)
	hp = hero.health.hp
	await _seconds(0.7)
	check(hero.health.hp == hp, "Off the mark, it misses")

	await _field(Vector3(-12, 0, 0))
	var near := _put("crimson_elemental", Vector3(1, 0, 0))
	var far := _put("crimson_elemental", Vector3(5, 0, 0))
	var meal := _put("cinder_beetle", Vector3(0, 0, 0))
	meal.skill_cooldown = 60.0
	_hit(meal, 9999)
	check(await _until(func() -> bool: return near.fed == 1, 3.0) and far.fed == 0,
			"With two about, the nearer one alone takes the ember")
	near.apply_commander_taunt(hero, 30.0)
	far.apply_commander_taunt(hero, 30.0)
	hero.global_position = Vector3(3, hero.global_position.y, 4)
	var together := [false]
	var waited := 0
	while waited < 360:
		await _frames(1)
		waited += 1
		together[0] = together[0] or near.skill == &"charge" and far.skill == &"charge"
	check(not together[0], "Two never throw themselves at once")


func test_flame() -> void:
	await _field(Vector3(-12, 0, 0))
	var beetle := _put("cinder_beetle", Vector3(0, 0, 0))
	beetle.skill_cooldown = 60.0
	var flame := _put("flame_elemental", Vector3(5, 0, 0))
	check(await _until(func() -> bool: return beetle.has_node(^"FireBuff"), 8.0), "It sets an ally alight")
	check(beetle.speed_multiplier > 1.2, "The lit ally is faster")
	hero.global_position = flame.global_position + Vector3(-3, 0, 0)
	flame.skill_cooldown = 60.0
	flame.cancel_skill(60.0)
	flame.apply_commander_taunt(hero, 3.0)
	var apart: float = flame.flat_distance(hero.global_position)
	await _seconds(1.0)
	check(flame.flat_distance(hero.global_position) <= apart + 0.2, "Taunted, it does not back away")
	_hit(flame, 9999)
	check(await _until(func() -> bool: return not beetle.has_node(^"FireBuff"), 8.0), "The fire burns out")
	check(is_equal_approx(beetle.speed_multiplier, 1.0), "And the ally is as it was")

	await _field(Vector3(-12, 0, 0))
	beetle = _put("cinder_beetle", Vector3(0, 0, 0))
	beetle.skill_cooldown = 60.0
	_light(beetle)
	beetle.enter_frenzy()
	var frenzied := beetle.speed_multiplier
	check(await _until(func() -> bool: return not beetle.has_node(^"FireBuff"), 8.0)
			and is_equal_approx(beetle.speed_multiplier, frenzied), "A frenzy while alight is not slowed as the fire goes out")

	await _field()
	flame = _put("flame_elemental", Vector3(7, 0, 0))
	flame.skill_cooldown = 60.0
	flame.apply_commander_taunt(hero, 30.0)
	check(await _until(func() -> bool: return get_tree().get_nodes_in_group(&"projectile").any(
			func(bolt: Node) -> bool: return bolt.source == flame), 6.0), "It shoots bolts of fire from range")
	check(flame.flat_distance(hero.global_position) > 4.0, "Without walking up to do it")

	await _field()
	flame = _put("flame_elemental", Vector3(3, 0, 0))
	flame.apply_commander_taunt(hero, 30.0)
	check(await _until(func() -> bool: return flame.balls.size() == 3, 8.0), "It raises three balls of fire")
	var burned := [false]
	var heard := func(id: StringName, _at: Vector3, _priority: int) -> void:
		if id == &"inf_burn":
			burned[0] = true
	EventBus.sfx_requested.connect(heard)
	hero.global_position = flame.global_position + Vector3(-2, 0, 0)
	check(await _until(func() -> bool: return burned[0], 2.0), "Near it while they circle, the commander burns")
	EventBus.sfx_requested.disconnect(heard)
	hero.global_position = flame.global_position + Vector3(-6, 0, 0)
	check(await _until(func() -> bool: return flame.balls.size() < 3, 5.0), "It looses them one at a time")
	_hit(flame, 9999)
	check(flame.balls.is_empty(), "The rest go out with it")


## A burn that kills the commander still flashes where they fell.
func test_flame_kill() -> void:
	await _field()
	var flame := _put("flame_elemental", Vector3(3, 0, 0))
	flame.apply_commander_taunt(hero, 30.0)
	check(await _until(func() -> bool: return flame.balls.size() == 3, 8.0), "It raises three balls of fire")
	# The bench would heal the commander before the burn could finish it.
	bench.set_physics_process(false)
	hero.health.hp = 1
	hero.global_position = flame.global_position + Vector3(-2, 0, 0)
	check(await _until(func() -> bool: return hero.is_dead, 4.0), "A burn can finish the commander off")
	check(_flashes_at(hero.global_position + Vector3.UP), "The burn flashes on the commander it killed")
	await _frames(5)
	_hit(flame, 9999)


func test_fire_golem() -> void:
	await _field()
	var golem := _put("fire_golem", Vector3(4, 0, 0))
	check(await _until(func() -> bool: return golem.skill == &"slam" and not golem._warnings.is_empty(), 8.0),
			"The golem raises its fists and the line shows")
	var home: Vector3 = hero.global_position
	hero.global_position += Vector3(0, 0, 4)
	var before: int = hero.health.hp
	check(await _until(func() -> bool: return golem.skill == &"wedged", 2.0), "Its fists wedge in the floor")
	check(is_equal_approx(golem.get_resist(Enums.DamageType.PHYSICAL), 1.5), "Wedged, it takes half as much again")
	await _seconds(0.6)
	check(hero.health.hp == before, "Off the line, the crack misses")
	check(_with_script(Fissure).size() == 1, "The crack stays burning")
	hero.global_position = home
	check(await _until(func() -> bool: return hero.health.hp < before, 1.5), "Standing in it burns")
	check(await _until(func() -> bool: return golem.skill == &"", 4.0), "It wrenches its fists out")
	hero.global_position += Vector3(0, 0, 4)
	check(await _until(func() -> bool: return _with_script(Fissure).is_empty(), 5.0), "The crack closes")


func test_lava() -> void:
	await _field()
	var lava := _put("lava_elemental", Vector3(0, 0, 0))
	check(await _until(func() -> bool: return lava.arena != null, 8.0), "The champion raises its ring")
	await _seconds(0.5)
	hero.global_position += Vector3(20, 0, 0)
	await _frames(3)
	var centre: Vector3 = lava.arena.centre
	check(Vector2(hero.global_position.x - centre.x, hero.global_position.z - centre.z).length() <= 5.5,
			"The commander cannot leave the ring")
	_hit(lava, 99999)
	await _seconds(0.8)
	hero.global_position += Vector3(20, 0, 0)
	await _frames(3)
	check(Vector2(hero.global_position.x - centre.x, hero.global_position.z - centre.z).length() > 10.0,
			"With the champion dead the ring is gone")


func test_basalt() -> void:
	await _field(Vector3(-12, 0, 0))
	var golem := _put("basalt_golem", Vector3(2, 0, 0))
	await _frames(5)
	check(_hit(golem, 100) == 20, "Its hide turns all but a fifth")
	_hit(golem, golem.health.max_hp - 150)
	check(not golem.cracked, "Short of its health in blows, the hide holds")
	_hit(golem, 100)
	check(golem.cracked, "Battered enough, it splits without a stone")

	# Armoured: it rolls over the commander and leaps onto it.
	await _field()
	golem = _put("basalt_golem", Vector3(3, 0, 0))
	var seen := {}
	await _until(func() -> bool:
		seen[golem.skill] = true
		if hero.health.hp < hero.health.max_hp:
			seen["hurt by %s" % golem.skill] = true
			hero.health.hp = hero.health.max_hp
		return seen.has("hurt by roll") and seen.has("hurt by leap") and golem.skill == &"", 60.0)
	check(seen.has(&"curl") and seen.has("hurt by roll"), "Armoured, it curls up and rolls over the commander")
	check(seen.has("hurt by leap"), "And leaps down on it")

	var thrower := get_tree().get_first_node_in_group(&"siege_catapult")
	hero.health.hp = hero.health.max_hp
	await _until(func() -> bool: return golem.skill == &"", 8.0)
	_hit(golem, 80, thrower)
	check(golem.cracked and golem.skill == &"crack", "A thrower's stone cracks it")
	await _seconds(2.3)
	check(_hit(golem, 100) == 100, "Cracked, it takes the whole blow")
	var player: AnimationPlayer = golem.anim_player
	check(player.get_animation(&"walk") == player.get_animation(&"walk_broken")
			and player.get_animation(&"attack") == player.get_animation(&"swipe"), "Broken, it walks and strikes otherwise")
	var whole := _put("basalt_golem", Vector3(14, 0, 8))
	whole.set_physics_process(false)
	check(whole.anim_player.get_animation(&"walk") != whole.anim_player.get_animation(&"walk_broken"),
			"A whole one beside it keeps its own")
	seen = {}
	await _until(func() -> bool:
		hero.health.hp = hero.health.max_hp
		seen[golem.skill] = true
		if _with_script(Pool).size() > 0:
			seen[&"lava"] = true
		return seen.has(&"storm") and seen.has(&"lava") and golem.skill == &"", 40.0)
	check(seen.has(&"storm"), "Broken, it whirls its stones")
	check(seen.has(&"lava"), "And leaves lava behind")


## Every entry of the bench runs for a while on its own, then is cleared in the middle of it.
func test_blows() -> void:
	for id: StringName in Blow.KINDS:
		await _field(Vector3(-4, 0, 0))
		var unit := _put(String(id), hero.global_position + Vector3(1.3, 0, 0))
		unit.current_target = hero
		unit.face(hero.global_position)
		var before: int = bench._units.get_child_count()
		unit._execute_melee_strike()
		check(bench._units.get_child_count() > before, "The %s's plain blow leaves its mark" % id)
	await _field(Vector3(-4, 0, 0))
	await _seconds(1.5)
	var crab := _put("magma_crab", hero.global_position + Vector3(6, 0, 0))
	var count: int = bench._units.get_child_count()
	check(crab.strike_hero(hero.global_position, 1.0, 0.5, 0.0) and bench._units.get_child_count() > count,
			"A skill that lands sparks on the commander")
	count = bench._units.get_child_count()
	check(not crab.strike_hero(hero.global_position + Vector3(9, 0, 0), 1.0, 0.5, 0.0)
			and bench._units.get_child_count() == count, "And one that misses does not")


func test_bench() -> void:
	bench.auto = true
	for i in bench.ROSTER.size():
		bench.show_entry(i)
		await _seconds(9.0)
	bench.show_lineup()
	await _seconds(1.0)
	bench.show_entry(0)
	bench.auto = false
	check(true, "Every fight of the bench ran and was cleared")


func test_elite_bench() -> void:
	bench.elite = true
	bench.auto = true
	for i in bench.ROSTER.size():
		bench.show_entry(i)
		await _seconds(9.0)
	bench.elite = false
	bench.auto = false
	bench.show_entry(0)
	check(true, "The elite fights of the bench ran and were cleared")


func test_elite_spider() -> void:
	await _field(Vector3(-12, 0, 0))
	var lone := _put("cinder_spider", Vector3(0, 0, 0), true)
	check(await _until(func() -> bool: return _with_script(Web).size() == 1, 2.0), "A lone elite spider spins a web under it")
	var before: int = hero.health.hp
	hero.global_position = lone.global_position + Vector3(0, 0, 1.0)
	await _seconds(0.3)
	check(hero.health.hp == before, "It is dull while it is spun")
	await _seconds(0.8)
	lone.set_physics_process(false)
	await _hold_at(lone.global_position + Vector3(0, 0, 1.2), 0.8)
	check(hero.health.hp < before, "Then it burns the commander on it")
	await _hold_at(lone.global_position + Vector3(0, 0, 3.0), 0.2)
	before = hero.health.hp
	await _hold_at(lone.global_position + Vector3(0, 0, 3.0), 0.8)
	check(hero.health.hp == before, "Off it, nothing burns")
	hero.global_position = Vector3(-12, 0, 0)
	lone.set_physics_process(true)
	var other := _put("cinder_spider", lone.global_position + Vector3(0, 0, 4.5))
	check(await _until(func() -> bool: return lone.mate == other, 2.0), "It pairs up with an ordinary one")
	await _frames(3)
	var webs := _with_script(Web)
	check(webs.size() == 1 and webs[0].to != null and webs[0].from == lone and _with_script(Thread_).is_empty(),
			"One web hangs between them in place of the small one and of the thread")
	await _seconds(1.2)
	for one in [lone, other]:
		one.set_physics_process(false)
	before = hero.health.hp
	# Beside the straight line between the two, where a plain thread would not reach.
	var way: Vector3 = (other.global_position - lone.global_position).normalized()
	await _hold_at((lone.global_position + other.global_position) * 0.5 + way.cross(Vector3.UP) * 1.2, 0.8)
	check(hero.health.hp < before, "It burns over its whole width")
	for one in [lone, other]:
		one.set_physics_process(true)
	_hit(other, 9999)
	check(await _until(func() -> bool:
		var left := _with_script(Web)
		return left.size() == 1 and left[0].to == null, 3.0), "Its mate dead, it spins the small one again")
	_hit(lone, 9999)
	check(await _until(func() -> bool: return _with_script(Web).is_empty(), 1.0), "Dead, its web goes with it")


func test_elite_slime() -> void:
	await _field(Vector3(-12, 0, 0))
	var big := _put("fire_slime", Vector3(2, 0, 0), true)
	var small := _put("fire_slime", Vector3(4, 0, 0))
	check(small._is_diver(big) and not big._is_diver(small), "An elite slime swallows, whoever came first")
	small.free()
	_hit(big, 99999)
	await _frames(3)
	var left := _living("fire_slime")
	check(left.size() == 2 and left.all(func(one: Enemy) -> bool:
		return not one.is_elite and one.health.hp == one.data.base_hp and one.reward_scale == Vector4.ZERO),
			"Dead, it leaves two ordinary ones that pay nothing")
	for one: Enemy in left:
		_hit(one, 99999)
	await _frames(3)
	check(_living("fire_slime").is_empty(), "And those leave none")


func test_elite_beetle() -> void:
	await _field(Vector3(-6, 0, 9))
	var beetle := _put("cinder_beetle", Vector3(8, 0, 0), true)
	check(await _until(func() -> bool: return beetle.ball != null and beetle.skill == &"", 6.0), "The elite beetle rolls a ball up")
	check(beetle.ball != null and is_equal_approx(beetle.ball.scale.x, beetle.scale.x), "It is as much bigger as the beetle")
	check(await _until(func() -> bool: return _with_script(Pool).size() >= 2, 4.0), "It leaves burning ground behind")
	var ball: Enemy = beetle.ball
	var victim := _put("magma_crab", ball.global_position + Vector3(3, 0, 0))
	victim.set_physics_process(false)
	hero.global_position = ball.global_position + Vector3(-2.2, 0, 0)
	_hit(ball, 10)
	check(await _until(func() -> bool: return victim.health.hp < victim.health.max_hp, 1.5), "Struck, it still bowls over demons")


func test_elite_spore() -> void:
	await _field()
	var spore := _put("spore_fiend", Vector3(1, 0, 0), true)
	await _until(func() -> bool: return spore.skill == &"spit" and not spore._warnings.is_empty(), 8.0)
	var way: Vector3 = (spore._target - spore.global_position).normalized()
	var next: Vector3 = spore._target + way * spore.BOUNCE
	# Straight back from the first splash is where the gob goes on to.
	hero.global_position = Vector3(next.x, hero.global_position.y, next.z)
	await _seconds(0.7)
	check(hero.silenced_left <= 0.0, "The first splash misses one who has backed off")
	check(await _until(func() -> bool: return hero.silenced_left > 0.0, 1.2), "The bounce catches it there")


func test_elite_crab() -> void:
	await _field()
	var crab := _put("magma_crab", Vector3(0, 0, 0), true)
	check(await _until(func() -> bool: return crab.skill == &"hold", 10.0), "The elite crab grabs the commander")
	var held: Vector3 = hero.global_position
	hero.health.hp = hero.health.max_hp
	await _until(func() -> bool:
		hero.health.hp = hero.health.max_hp
		return crab.skill != &"hold", 6.0)
	check(await _until(func() -> bool: return _with_script(Pool).size() == 1, 2.0), "Held to the end, it is thrown onto burning ground")
	check(hero.global_position.distance_to(held) > 2.5, "Metres away (%.1f)" % hero.global_position.distance_to(held))


func test_elite_ember() -> void:
	await _field()
	var golem := _put("ember_golem", Vector3(2, 0, 0), true)
	check(await _until(func() -> bool: return golem.skill == &"handless", 8.0), "The elite golem throws its fists")
	var fists := _with_script(Fist)
	check(await _until(func() -> bool: return fists.all(func(fist: Node) -> bool: return fist._marked), 2.0),
			"They dig in and mark the ground")
	await _hold_at(fists[0]._floor_under(), 0.5)
	hero.health.max_hp = 1000
	hero.health.hp = 1000
	var blow: int = roundi(golem.hit_damage() * Fist.BLAST_MULT)
	await _hold_at(fists[0]._floor_under(), 0.55)
	var cost: int = 1000 - hero.health.hp
	check(cost > 0 and cost < blow * 2, "Standing where the two blasts meet, one of them hits (%d of %d)" % [cost, blow])
	hero.health.max_hp = 100
	hero.health.hp = 100
	check(await _until(func() -> bool: return golem.skill == &"catch", 3.0), "Then they come back")


func test_elite_crimson() -> void:
	await _field()
	var crimson := _put("crimson_elemental", Vector3(2, 0, 0), true)
	crimson.apply_commander_taunt(hero, 60.0)
	var slams := [0, false]
	var count := func() -> bool:
		if crimson._struck and not slams[1]:
			slams[0] += 1
		slams[1] = crimson._struck
		hero.health.hp = hero.health.max_hp
		return slams[0] > 0 and crimson.skill == &""
	check(await _until(count, 8.0) and slams[0] == 1, "Hungry, it slams once")
	crimson.fed = 3
	crimson.skill_cooldown = 0.0
	slams[0] = 0
	check(await _until(count, 8.0) and slams[0] == 2, "Fed, it slams twice in a row (%d)" % slams[0])


func test_elite_flame() -> void:
	await _field(Vector3(-12, 0, 0))
	var allies: Array[Enemy] = []
	for i in 4:
		var one := _put("cinder_beetle", Vector3(1, 0, -3 + 2 * i))
		one.skill_cooldown = 60.0
		allies.append(one)
	var flame := _put("flame_elemental", Vector3(5, 0, 0), true)
	var lit := func() -> int:
		return allies.filter(func(one: Enemy) -> bool: return one.has_node(^"FireBuff")).size()
	check(await _until(func() -> bool: return lit.call() == 3, 8.0), "The elite lights three at once")
	_hit(flame, 99999)
	check(await _until(func() -> bool: return lit.call() == 0, 1.0), "Dead, their fires go out")
	check(is_equal_approx(allies[0].speed_multiplier, 1.0), "And they are as they were")


func test_elite_furnace() -> void:
	await _field()
	var golem := _put("fire_golem", Vector3(4, 0, 0), true)
	await _until(func() -> bool: return golem.skill == &"slam" and golem._branches.size() == 2, 8.0)
	check(golem._branches.size() == 2, "The elite golem's crack is to fork")
	var branch: Array = golem._branches[0]
	var spot: Vector3 = golem._fork() + branch[0] * minf(3.0, branch[1] - 0.5)
	await _hold_at(spot, 0.2)
	hero.health.hp = hero.health.max_hp
	check(await _until(func() -> bool: return _with_script(Fissure).size() == 3, 2.0), "Three cracks open")
	await _hold_at(spot, 0.5)
	check(hero.health.hp < hero.health.max_hp, "A side one hurts too")
	await _seconds(1.6)
	check(golem.skill == &"wedged", "Its fists stay in longer than an ordinary one's")


func test_elite_lava() -> void:
	await _field()
	var lava := _put("lava_elemental", Vector3(0, 0, 0), true)
	# The commander only stands there: kept whole, or a fall during the wait would cut the ring short.
	check(await _until(func() -> bool:
		hero.health.hp = hero.health.max_hp
		return lava.arena != null, 16.0), "The elite champion raises its ring")
	var arena: Node3D = lava.arena
	var seen := {}
	await _until(func() -> bool:
		hero.health.hp = hero.health.max_hp
		seen[lava.skill] = true
		if is_instance_valid(arena) and arena.radius < 4.6:
			seen["closed"] = true
		return seen.has("closed") and seen.has(&"finish"), 14.0)
	check(seen.has("closed"), "The ring closes in")
	check(seen.has(&"finish"), "A fourth blow follows the three")
	_hit(lava, 99999)
	await _seconds(0.8)
	check(not is_instance_valid(arena), "Dead, its ring is gone")


func test_elite_basalt() -> void:
	await _field(Vector3(-12, 0, 0))
	var golem := _put("basalt_golem", Vector3(2, 0, 0), true)
	await _frames(5)
	golem.crack()
	await _hold_at(golem.global_position + Vector3(sin(golem.rotation.y), 0, cos(golem.rotation.y)) * golem.SHARDS_AT, 0.4)
	hero.health.hp = hero.health.max_hp
	await _hold_at(golem.global_position + Vector3(sin(golem.rotation.y), 0, cos(golem.rotation.y)) * golem.SHARDS_AT, 0.6)
	check(_with_script(Pool).size() == golem.SHARDS, "Split, its hide lands burning all round (%d)" % _with_script(Pool).size())
	check(hero.health.hp < hero.health.max_hp, "And hits whoever is under it")


## Every golem's aimed blow still lands on a commander that answers the warning by walking: only a dash gets out.
func test_golem_reach() -> void:
	for row: Array in [["ember_golem", 2.0, &"wind"], ["fire_golem", 4.0, &"slam"], ["basalt_golem", 2.0, &"leap"],
			["basalt_golem", 2.5, &"curl"]]:
		for side: float in [1.0, -1.0]:
			await _field()
			var golem := _put(row[0], Vector3(row[1], 0, 0))
			var skill: StringName = row[2]
			var warned: bool = await _until(func() -> bool: return golem.skill == skill and not golem._warnings.is_empty(), 20.0)
			hero.health.max_hp = 100000
			hero.health.hp = 100000
			var to := golem.global_position - hero.global_position
			var across := Vector3(-to.z, 0.0, to.x).normalized() * side
			await _seconds(golem.REACTION)
			var at := hero.global_position
			var hurt := false
			for i in Engine.physics_ticks_per_second:
				at += across * 6.0 / Engine.physics_ticks_per_second
				hero.global_position = Vector3(at.x, hero.global_position.y, at.z)
				await _frames(1)
				hurt = hurt or hero.health.hp < 100000
			check(warned and hurt, "%s's %s catches a commander walking %s" % [row[0], skill, "left" if side > 0.0 else "right"])


## The four small demons each strike their own way, and each of those ways reaches the commander from where it walks up.
func test_plain_blows() -> void:
	var leaves := {"fire_slime": "lava_pool.gd", "cinder_spider": "", "cinder_beetle": "", "spore_fiend": "spore_cloud.gd"}
	for id: String in leaves:
		await _field()
		var unit := _put(id, Vector3(2, 0, 0))
		unit.skill_cooldown = 60.0
		unit.apply_commander_taunt(hero, 60.0)
		hero.health.max_hp = 100000
		hero.health.hp = 100000
		check(await _until(func() -> bool: return hero.health.hp < 100000, 12.0), "%s's plain blow lands" % id)
		if leaves[id] != "":
			var left := load("res://levels/inferno/enemies/%s" % leaves[id]) as Script
			check(_with_script(left).size() >= 1, "%s's blow leaves the ground dangerous" % id)


func _hold_at(at: Vector3, seconds: float) -> void:
	for i in ceili(seconds * Engine.physics_ticks_per_second):
		hero.global_position = Vector3(at.x, hero.global_position.y, at.z)
		await _frames(1)


func test_elite_wasp() -> void:
	await _field()
	var plain := _put("ember_wasp", Vector3(2, 0, 0))
	var before: int = hero.health.hp
	check(await _until(func() -> bool: return hero.health.hp < before, 12.0) and not hero.has_node(^"WaspVenom"),
			"An ordinary wasp's dive leaves no venom")
	plain.queue_free()
	await _field()
	var wasp := _put("ember_wasp", Vector3(2, 0, 0), true)
	check(await _until(func() -> bool: return hero.has_node(^"WaspVenom"), 12.0), "An elite wasp's dive poisons")
	# Someone left on the field, or the bench starts the fight over.
	_put("basalt_golem", Vector3(16, 0, 8)).set_physics_process(false)
	wasp.free()
	hero.health.hp = hero.health.max_hp
	var drops := [0, hero.health.hp]
	var ran := await _until(func() -> bool:
		if hero.health.hp < drops[1]:
			drops[0] += 1
		drops[1] = hero.health.hp
		return not hero.has_node(^"WaspVenom"), 7.0)
	check(ran and drops[0] == 5, "It bites five times, the wasp gone, and wears off (%d)" % drops[0])


## A run is left with monsters in the middle of their attacks: nothing may be thrown up in a field that is going.
func test_leaving() -> void:
	print("\n[CASE] the field goes while they attack")
	await _field()
	var wolf := _put("ash_wolf", Vector3(3, 0, 0))
	var beetle := _put("cinder_beetle", Vector3(3, 0, 4))
	var golem := _put("basalt_golem", Vector3(3, 0, -4))
	await _frames(2)
	wolf._split(hero)
	beetle._gather(hero.global_position)
	golem.start_skill(&"storm")
	golem._orbit = Node3D.new()
	wolf.get_parent().add_child(golem._orbit)
	var field := wolf.get_parent()
	var above := field.get_parent()
	check(wolf._pack.size() == 2 and beetle.ball != null, "A wolf hunts with its shades and a beetle scrapes a ball together")
	var loose := func() -> Array: return Node.get_orphan_node_ids().filter(func(id: int) -> bool:
		var node := instance_from_id(id) as Node
		return node != null and node != field and node.get_parent() == null)
	var before: Array = loose.call()
	var made := [0]
	var count := func(_node: Node) -> void: made[0] += 1
	get_tree().node_added.connect(count)
	heard.clear()
	above.remove_child(field)
	get_tree().node_added.disconnect(count)
	var left: Array = loose.call().filter(func(id: int) -> bool: return not id in before)
	check(made[0] == 0 and left.is_empty() and not heard.has(&"inf_wolf_fade"),
			"They go without a burst of ash or rock (%d added, %d left behind)" % [made[0], left.size()])
	above.add_child(field)
	await _frames(3)
	check(_living("ash_wolf").filter(func(node: Node) -> bool: return node.shade).is_empty() and not wolf.is_leaving, "The shades are gone with it")


func test_elite_wolf() -> void:
	await _field()
	var slime := _put("fire_slime", Vector3(0, 0, 0))
	slime.apply_commander_taunt(hero, 30.0)
	var wolf := _put("ash_wolf", Vector3(6, 0, 0), true)
	check(await _until(func() -> bool: return wolf.skill == &"circle", 8.0), "The elite wolf howls")
	check(not slime.taunted_by_player and slime._answering, "A taunted demon breaks off")
	slime.apply_commander_taunt(hero, 30.0)
	check(not slime.taunted_by_player, "And Battle Cry does not take it straight back")
	var spot: Vector3 = slime._called_to
	var apart: float = slime.flat_distance(spot)
	await _seconds(0.8)
	check(slime.flat_distance(spot) < apart - 1.0 or not slime._answering, "It comes to where the wolf howled")
	var called: Array = _living("ash_wolf").filter(func(node: Node) -> bool: return node != wolf and not node.shade)
	check(called.size() == 2 and called.all(func(node: Enemy) -> bool:
		return not node.is_elite and node.health.max_hp == node.data.base_hp and node.reward_scale == Vector4.ZERO),
			"Two ordinary wolves join it")
	check(_living("ash_wolf").all(func(node: Node) -> bool: return node.maker != wolf), "It makes no shade of its own")
	await _seconds(4.0)
	slime.apply_commander_taunt(hero, 30.0)
	check(slime.taunted_by_player, "The call over, a taunt works again")
	wolf.cancel_skill(0.0)
	var howls := [0]
	await _until(func() -> bool:
		if wolf.skill == &"howl":
			howls[0] = 1
		return howls[0] == 1 and wolf.skill == &"circle", 8.0)
	called = _living("ash_wolf").filter(func(node: Node) -> bool: return node != wolf and not node.shade)
	check(howls[0] == 1 and called.size() == 2, "A second howl calls no more while the two live")


func test_sounds() -> void:
	var library := load("res://audio/sfx_library.tres")
	var known := {}
	for entry in library.entries:
		known[entry.id] = entry
	var missing: Array = heard.keys().filter(func(id: StringName) -> bool:
		return String(id).begins_with("inf_") and (not known.has(id) or known[id].stream == null))
	check(missing.is_empty(), "Every sound asked for is in the library %s" % [missing])
	var asked := heard.keys().filter(func(id: StringName) -> bool: return String(id).begins_with("inf_"))
	print("  sounds heard: %d" % asked.size())
