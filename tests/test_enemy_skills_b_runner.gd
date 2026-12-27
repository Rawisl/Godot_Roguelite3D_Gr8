extends Node
## Runner for the skills of the Bomber, the Captain and the Rider, and for what they leave in the world:
## the fire pool, the thrown bombs and the phantom rider.
## Units run with physics off; the state step and the objects are ticked by hand.

const SQUAD_SCENE: PackedScene = preload("res://entities/enemy/suicide_squad.tscn")
const CAVE_BOMBER_SCENE: PackedScene = preload("res://levels/cave/enemies/units/bomber.tscn")
const CAPTAIN_SCENE: PackedScene = preload("res://entities/enemy/captain.tscn")
const RIDER_SCENE: PackedScene = preload("res://entities/enemy/rider.tscn")
const FirePool := preload("res://entities/enemy/skills/fire_pool.gd")
const ThrownBomb := preload("res://entities/enemy/skills/thrown_bomb.gd")
const STEP := 0.05

var passes: int = 0
var fails: int = 0
## [kind, position, size] of every warning started, and [kind, position] of every one cancelled.
var _rings: Array[Array] = []
var _strips: Array[Array] = []
var _cancels: Array[Array] = []


class Hero extends Node3D:
	var health := HealthComponent.new()
	var is_dodging := false
	var hits: Array[DamageInfo] = []

	func _init() -> void:
		health.max_hp = 1000
		add_child(health)
		add_to_group(&"commander")

	func take_damage(info: DamageInfo) -> void:
		if not is_dodging:
			hits.append(info)


class Mortal extends Hero:
	func take_damage(info: DamageInfo) -> void:
		super(info)
		if health.hp <= info.amount:
			health.hp = 0
		else:
			health.hp -= info.amount


class Structure extends Node3D:
	var health := HealthComponent.new()
	var hits: Array[DamageInfo] = []

	func _init(group: StringName) -> void:
		health.max_hp = 1000
		add_child(health)
		add_to_group(group)

	func take_damage(info: DamageInfo) -> void:
		hits.append(info)


func _ready() -> void:
	# The chance of using a skill has cases of its own in test_enemy_skill_base_runner.
	GameConfig.enemy_skill_chance = 1.0
	EventBus.telegraph_started.connect(func(kind: StringName, at: Vector3, radius: float, _d: float) -> void:
		_rings.append([kind, at, radius]))
	EventBus.melee_telegraph_started.connect(func(kind: StringName, at: Vector3, forward: Vector3, _r: float,
			_a: float, _w: float, _d: float) -> void:
		_strips.append([kind, at, forward]))
	EventBus.telegraph_cancelled.connect(func(kind: StringName, at: Vector3) -> void:
		_cancels.append([kind, at]))

	test_fire_pool()
	test_bomber_leaps_at_structures()
	test_bomber_elite_leaves_fire()
	test_bomber_killed_before_landing()
	test_bomber_stun()
	test_bomber_falls_back_on_the_fuse()
	test_cave_bomber_keeps_the_fuse()
	test_captain_fire_bomb()
	test_captain_cluster()
	test_captain_killed_mid_flight()
	test_cluster_hit_cap()
	test_rider_charge_and_slash()
	test_rider_phantom()
	test_rider_cut_short()
	test_rider_slash_kills()
	print("TEST SUMMARY: %d PASSED, %d FAILED" % [passes, fails])
	get_tree().quit(0 if fails == 0 else 1)


func assert_true(cond: bool, test_name: String) -> void:
	if cond:
		passes += 1
		print("  [PASS] %s" % test_name)
	else:
		fails += 1
		print("  [FAIL] %s" % test_name)


func _hero(at := Vector3.ZERO) -> Hero:
	var hero := Hero.new()
	add_child(hero)
	hero.global_position = at
	return hero


func _structure(group: StringName, at := Vector3.ZERO) -> Structure:
	var structure := Structure.new(group)
	add_child(structure)
	structure.global_position = at
	return structure


func _unit(scene: PackedScene, at: Vector3, target: Node3D, elite := false) -> SkillEnemy:
	var unit := scene.instantiate() as SkillEnemy
	add_child(unit)
	unit.set_physics_process(false)
	unit.spawn_grace = false
	unit.is_in_spawn_zone = false
	unit.is_elite = elite
	unit.skill_cooldown = 0.0
	unit.global_position = at
	unit.set_target(target)
	unit.change_state(Enums.EnemyState.CHASE)
	return unit


## One state step, moving the unit as the physics step would.
func _step(unit: SkillEnemy) -> void:
	unit._update_state(STEP)
	if unit.skill != &"":
		unit.global_position += unit.velocity * STEP


func _run(unit: SkillEnemy, seconds: float) -> void:
	for i in roundi(seconds / STEP):
		if unit.is_dead:
			return
		_step(unit)


func _objects() -> Array[Node]:
	var found: Array[Node] = []
	for node in get_tree().get_nodes_in_group(&"enemy_skill_object"):
		if not node.is_queued_for_deletion():
			found.append(node)
	return found


func _tick_objects(seconds: float) -> void:
	for i in roundi(seconds / STEP):
		for node in _objects():
			node.tick(STEP)


func _pools() -> int:
	return _objects().filter(func(n: Node) -> bool: return n.get_script() == FirePool).size()


func _clean(nodes: Array) -> void:
	for node: Variant in nodes:
		if is_instance_valid(node):
			node.free()
	for node in get_tree().get_nodes_in_group(&"enemy_skill_object"):
		node.free()
	_rings.clear()
	_strips.clear()
	_cancels.clear()


func test_fire_pool() -> void:
	var hero := _hero(Vector3(1.0, 0.0, 0.0))
	var pool := FirePool.new()
	pool.setup(null, 2.0, 2.0, 0.5, 3)
	add_child(pool)
	_tick_objects(1.0)
	assert_true(hero.hits.size() == 2 and hero.hits[0].amount == 3 and hero.hits[0].is_dot,
			"The pool hurts by ticks, as damage over time")
	hero.is_dodging = true
	_tick_objects(0.5)
	assert_true(hero.hits.size() == 2, "A dodging commander is spared")
	hero.is_dodging = false
	hero.global_position = Vector3(3.0, 0.0, 0.0)
	_tick_objects(0.45)
	assert_true(hero.hits.size() == 2 and _pools() == 1, "Outside it nothing burns")
	_tick_objects(0.1)
	assert_true(_pools() == 0, "It ends on time")
	_clean([hero])


func test_bomber_leaps_at_structures() -> void:
	for group: StringName in [&"fortress", &"tower"]:
		var structure := _structure(group)
		var squad := _unit(SQUAD_SCENE, Vector3(4.5, 0.0, 0.0), structure)
		var numbers := squad.data.skill as BomberSkillData
		_step(squad)
		assert_true(squad.skill == &"leap" and not squad.is_fuse_lit(), "It leaps at the %s" % group)
		var landing: Vector3 = _rings[0][1]
		assert_true(_rings.size() == 1 and _rings[0][0] == &"explode" and landing.distance_to(Vector3.ZERO) < 1.0
				and is_equal_approx(_rings[0][2], squad.data.explode_radius), "The ring lies at the landing point")
		assert_true(not squad.is_steady(), "Crouching it can still be stopped")
		_run(squad, numbers.crouch_time + numbers.leap_time * 0.5)
		assert_true(squad.is_steady() and (squad.get_node(^"Model") as Node3D).position.y > 1.0
				and structure.hits.is_empty(), "It flies in an arc with no blast yet")
		_run(squad, numbers.leap_time)
		assert_true(squad.self_destructed and squad.global_position.distance_to(landing) < 0.05,
				"It blows up at the landing point")
		assert_true(structure.hits.size() == 1 and structure.hits[0].amount == squad.get_explode_damage(),
				"The blast hurts the %s" % group)
		assert_true(_cancels.is_empty() and _pools() == 0, "Its ring is not cancelled and a normal one leaves no fire")
		_clean([squad, structure])


func test_bomber_elite_leaves_fire() -> void:
	var hero := _hero(Vector3(0.0, 0.0, 0.0))
	var squad := _unit(SQUAD_SCENE, Vector3(4.0, 0.0, 0.0), hero, true)
	_run(squad, 2.0)
	assert_true(squad.self_destructed and hero.hits.size() == 1, "The elite blows up on the commander")
	assert_true(_pools() == 1, "And leaves fire")
	_clean([squad, hero])


func test_bomber_killed_before_landing() -> void:
	for in_air: bool in [false, true]:
		var structure := _structure(&"tower")
		var squad := _unit(SQUAD_SCENE, Vector3(4.0, 0.0, 0.0), structure, true)
		var numbers := squad.data.skill as BomberSkillData
		_step(squad)
		if in_air:
			_run(squad, numbers.crouch_time + numbers.leap_time * 0.4)
		var bomb := squad.get_node(^"Model").get_child(0)
		squad.take_damage(DamageInfo.new(squad.health.max_hp))
		var where := "in the air" if in_air else "in the crouch"
		assert_true(squad.is_dead and not squad.self_destructed and structure.hits.is_empty() and _pools() == 0,
				"Killed %s: no blast and no fire" % where)
		assert_true(_cancels.size() == 1 and _cancels[0][0] == &"explode" and _cancels[0][1] == _rings[0][1],
				"Killed %s: the ring goes" % where)
		assert_true(bomb.call(&"is_fuse_lit") == false and is_zero_approx((squad.get_node(^"Model") as Node3D).position.y),
				"Killed %s: the bomb is dark and the model down" % where)
		_clean([squad, structure])


func test_bomber_stun() -> void:
	var structure := _structure(&"tower")
	var squad := _unit(SQUAD_SCENE, Vector3(4.0, 0.0, 0.0), structure)
	var numbers := squad.data.skill as BomberSkillData
	_step(squad)
	assert_true(squad.apply_stun(1.0) and squad.skill == &"" and _cancels.size() == 1, "A stun cuts the crouch short")
	squad.change_state(Enums.EnemyState.CHASE)
	squad.skill_cooldown = 0.0
	squad.stun_immunity_timer = 0.0
	_step(squad)
	assert_true(squad.skill == &"leap", "It tries again")
	_run(squad, numbers.crouch_time + STEP)
	assert_true(not squad.apply_stun(1.0) and squad.skill == &"leap", "In the air it cannot be stunned")
	_clean([squad, structure])


func test_bomber_falls_back_on_the_fuse() -> void:
	var structure := _structure(&"tower")
	var squad := _unit(SQUAD_SCENE, Vector3(1.0, 0.0, 0.0), structure)
	squad.skill_cooldown = 0.5
	squad.change_state(Enums.EnemyState.ATTACK)
	_step(squad)
	assert_true(not squad.is_fuse_lit(), "At its target it waits for the leap")
	_run(squad, 0.6)
	assert_true(squad.skill == &"leap" and not squad.is_fuse_lit(), "Then leaps")
	_clean([squad, structure])
	structure = _structure(&"tower")
	squad = _unit(SQUAD_SCENE, Vector3(1.0, 0.0, 0.0), structure)
	squad.change_state(Enums.EnemyState.ATTACK)
	# No leap is possible while every casting place is taken.
	var hero := _hero(Vector3(0.5, 0.0, 0.0))
	squad.set_target(hero)
	for i in GameConfig.enemy_skill_max_casters:
		var other := Node.new()
		other.add_to_group(SkillEnemy.CASTER_GROUP)
		structure.add_child(other)
	_run(squad, SkillEnemy.OPENING_DELAY + 0.2)
	assert_true(squad.is_fuse_lit(), "With no leap possible it does not stand there for good")
	_clean([squad, structure, hero])


func test_cave_bomber_keeps_the_fuse() -> void:
	var structure := _structure(&"tower")
	var bomber := _unit(CAVE_BOMBER_SCENE, Vector3(1.0, 0.0, 0.0), structure)
	assert_true(not bomber.has_skill(), "The cave's normal bomber has no skill")
	bomber.change_state(Enums.EnemyState.ATTACK)
	_step(bomber)
	assert_true(bomber.is_fuse_lit() and bomber.skill == &"", "It lights the standing fuse as before")
	_clean([bomber, structure])
	structure = _structure(&"tower")
	bomber = _unit(CAVE_BOMBER_SCENE, Vector3(4.0, 0.0, 0.0), structure, true)
	_step(bomber)
	assert_true(bomber.skill == &"leap", "Its elite leaps")
	_run(bomber, 2.0)
	assert_true(bomber.self_destructed and structure.hits.size() == 1 and _pools() == 1,
			"It blows up on landing and leaves fire")
	_clean([bomber, structure])


func test_captain_fire_bomb() -> void:
	var hero := _hero()
	var captain := _unit(CAPTAIN_SCENE, Vector3(2.0, 0.0, 0.0), hero)
	_step(captain)
	assert_true(captain.skill == &"", "Close up it keeps to its blade")
	captain.global_position = Vector3(6.0, 0.0, 0.0)
	var numbers := captain.data.skill as CaptainSkillData
	_run(captain, 0.7)
	assert_true(_objects().size() == 1 and _rings.size() == 1 and is_equal_approx(_rings[0][2], numbers.bomb_radius),
			"It throws a bomb with its ring")
	_tick_objects(numbers.throw_time + STEP)
	assert_true(hero.hits.size() == 1 and hero.hits[0].amount == roundi(captain.hit_damage() * numbers.bomb_damage),
			"The bomb hits the circle")
	assert_true(_pools() == 1, "And leaves fire")
	_run(captain, 1.0)
	assert_true(captain.skill == &"" and captain.skill_cooldown > numbers.cooldown - 1.0,
			"The throw ends")
	_clean([captain, hero])


## Makes the captain throw and returns the bomb.
func _throw(captain: SkillEnemy) -> Node:
	captain.skill_cooldown = 0.0
	captain.change_state(Enums.EnemyState.CHASE)
	_run(captain, 1.2)
	return _objects()[0] if not _objects().is_empty() else null


func test_captain_cluster() -> void:
	for elite: bool in [false, true]:
		var hero := _hero()
		var captain := _unit(CAPTAIN_SCENE, Vector3(6.0, 0.0, 0.0), hero, elite)
		var numbers := captain.data.skill as CaptainSkillData
		var kinds: Array[int] = []
		for i in 4:
			var bomb := _throw(captain)
			kinds.append(bomb.cluster_points.size())
			if elite and i == 1:
				_rings.clear()
				_tick_objects(numbers.throw_time + STEP)
				assert_true(_objects().size() == numbers.cluster_count and numbers.cluster_count == 6,
						"The big one scatters 6 small bombs")
				assert_true(_rings.size() == 6 and is_equal_approx(_rings[0][2], numbers.cluster_radius),
						"Each with its own ring")
				assert_true(_pools() == 0, "A cluster leaves no fire")
				_tick_objects(numbers.cluster_delay + numbers.cluster_ripple + STEP)
				assert_true(_objects().is_empty(), "They all blast")
			for node in _objects():
				node.free()
		var wanted: Array[int] = [0, 6, 0, 6]
		if not elite:
			wanted = [0, 0, 0, 0]
		assert_true(kinds == wanted, "Cluster bombs %s: %s" % ["every other time" if elite else "never", str(kinds)])
		_clean([captain, hero])


func test_captain_killed_mid_flight() -> void:
	var hero := _hero()
	var captain := _unit(CAPTAIN_SCENE, Vector3(6.0, 0.0, 0.0), hero)
	_run(captain, 0.7)
	_cancels.clear()
	captain.take_damage(DamageInfo.new(captain.health.max_hp))
	assert_true(captain.is_dead and captain.blast_pending, "Its death blast is unchanged")
	captain.free()
	assert_true(_cancels.filter(func(c: Array) -> bool: return c[0] == &"enemy_bomb").is_empty(),
			"The bomb's ring stays")
	_tick_objects(1.0)
	assert_true(hero.hits.size() == 1 and _pools() == 1, "The bomb still lands")
	_clean([hero])


func test_cluster_hit_cap() -> void:
	var hero := _hero()
	var bomb := ThrownBomb.new()
	bomb.setup(null, Vector3.UP, Vector3(5.0, 0.0, 0.0), 0.2, 1.0, 1)
	var points: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
	bomb.cluster_points = points
	bomb.cluster_radius = 1.0
	bomb.cluster_delay = 0.2
	bomb.cluster_damage = 4
	bomb.cluster_max_hits = 2
	add_child(bomb)
	_tick_objects(0.25)
	_tick_objects(0.25)
	assert_true(hero.hits.size() == 2, "At most two small blasts hurt the commander")
	_clean([hero])


func test_rider_charge_and_slash() -> void:
	var hero := _hero()
	var rider := _unit(RIDER_SCENE, Vector3(6.0, 0.0, 0.0), hero)
	var numbers := rider.data.skill as RiderSkillData
	_step(rider)
	assert_true(rider.skill == &"charge" and _strips.size() == 1 and (_strips[0][2] as Vector3).is_equal_approx(Vector3.LEFT),
			"It aims at the commander")
	hero.global_position = Vector3(6.0, 0.0, 4.0)
	_run(rider, numbers.aim_time + 0.1)
	assert_true(rider.is_steady() and is_zero_approx(rider.global_position.z), "The charge line does not bend")
	assert_true((rider.get_node(^"Model") as Node3D).rotation.x > 0.0, "It leans into the charge")
	hero.global_position = Vector3(1.0, 0.0, 0.0)
	for i in 100:
		if not rider.is_steady():
			break
		_step(rider)
	assert_true(hero.hits.size() == 1 and hero.hits[0].amount == roundi(rider.hit_damage() * numbers.charge_damage),
			"The charge hits once")
	assert_true(absf(rider.global_position.x - (6.0 - numbers.charge_length)) < 0.05 and not rider.is_steady()
			and is_zero_approx((rider.get_node(^"Model") as Node3D).rotation.x), "It passes through and stops upright")
	var slashed := false
	for i in roundi((numbers.turn_time_max + 2.0) / STEP):
		_step(rider)
		slashed = slashed or _strips.any(func(s: Array) -> bool: return s[0] == &"enemy_slash")
		if rider.skill == &"":
			break
	assert_true(slashed and hero.hits.size() == 2, "It turns round and slashes")
	assert_true(rider.skill == &"" and _objects().is_empty(), "A normal rider brings no phantom")
	_clean([rider, hero])


func test_rider_phantom() -> void:
	var hero := _hero()
	var rider := _unit(RIDER_SCENE, Vector3(6.0, 0.0, 0.0), hero, true)
	var numbers := rider.data.skill as RiderSkillData
	_step(rider)
	hero.global_position = Vector3(6.0, 0.0, 5.0)
	for i in 200:
		_step(rider)
		if not _objects().is_empty():
			break
	var ridden := 6.0 - rider.global_position.x
	assert_true(_objects().size() == 1 and ridden >= numbers.charge_length * 0.5 - 0.01 and ridden < numbers.charge_length * 0.65,
			"Halfway through an elite's charge a phantom appears")
	assert_true(is_equal_approx(rider.sized(numbers.charge_width), numbers.charge_width * 1.3), "An elite's charge is 1.3 times as wide")
	var phantom := _objects()[0] as Node3D
	var way: Vector3 = _strips.back()[2]
	assert_true(phantom.global_position.is_equal_approx(Vector3(6.0, 0.0, 0.0)) and way.is_equal_approx(Vector3.BACK),
			"It starts where the charge began, aimed where the commander is now")
	rider.free()
	var before := hero.hits.size()
	_tick_objects(numbers.phantom_windup + numbers.charge_length / numbers.charge_speed)
	assert_true(hero.hits.size() == before + 1, "It outlives the rider and charges the line once")
	_tick_objects(0.5)
	assert_true(_objects().is_empty(), "Then fades")
	_clean([hero])


## The dead commander is no longer handed out, so the blow that kills must not ask for it again.
func test_rider_slash_kills() -> void:
	var hero := Mortal.new()
	add_child(hero)
	var rider := _unit(RIDER_SCENE, Vector3(2.0, 0.0, 0.0), hero)
	rider.start_skill(&"charge")
	rider.rotation.y = -PI * 0.5
	rider.call(&"_start_slash", hero)
	hero.health.hp = 1
	var shown := get_child_count()
	_run(rider, (rider.data.skill as RiderSkillData).slash_windup + STEP)
	assert_true(hero.health.hp == 0 and get_child_count() >= shown + 2, "The killing slash still shows its arc and star")
	_clean([rider, hero])


func test_rider_cut_short() -> void:
	var hero := _hero()
	for charging: bool in [false, true]:
		var rider := _unit(RIDER_SCENE, Vector3(6.0, 0.0, 0.0), hero, true)
		var numbers := rider.data.skill as RiderSkillData
		_step(rider)
		if charging:
			_run(rider, numbers.aim_time + 0.1)
		_cancels.clear()
		rider.change_state(Enums.EnemyState.STAGGER)
		assert_true(rider.skill == &"" and _cancels.size() == 1 and _objects().is_empty()
				and is_zero_approx((rider.get_node(^"Model") as Node3D).rotation.x),
				"Cut short %s: no warning, tilt or node left" % ("charging" if charging else "aiming"))
		rider.free()
	_clean([hero])
