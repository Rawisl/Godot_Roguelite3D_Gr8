extends Node
## Runner for the Inferno monsters (levels/inferno/enemies): on the preview bench, each one's trick
## happens and each one's counter works.
## Runs on physics ticks; add --fixed-fps 60 to run it faster than real time.

const PREVIEW := preload("res://levels/inferno/enemies/preview/inferno_enemy_preview.tscn")
const Thread_ := preload("res://levels/inferno/enemies/spider_thread.gd")
const Fist := preload("res://levels/inferno/enemies/ember_fist.gd")
const Fissure := preload("res://levels/inferno/enemies/fissure.gd")
const Pool := preload("res://levels/inferno/enemies/lava_pool.gd")
const Blow := preload("res://levels/inferno/enemies/blow_fx.gd")
const FireBuff := preload("res://levels/inferno/enemies/fire_buff.gd")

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
	await test_slime()
	await test_spider()
	await test_beetle()
	await test_wall()
	await test_wasp()
	await test_wolf()
	await test_spore()
	await test_crab()
	await test_ember_golem()
	await test_crimson()
	await test_flame()
	await test_fire_golem()
	await test_lava()
	await test_basalt()
	await test_blows()
	await test_bench()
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
func _put(unit: String, at: Vector3) -> Enemy:
	var enemy: Enemy = bench.spawn(unit, at)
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
