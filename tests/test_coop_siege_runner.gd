extends Node3D
## Automated test runner for what a player of a co-op run sees of the Inferno's siege engines, first as the server has
## them, then as a player's machine shows them:
## - the spots marked for wagons that have not set off, the dust of one that rolls, its ram at the gate and the demons
##   that jump out of it
## - the work on a stone thrower, the stones of the other player and the shake of each stone that comes down

const MemorySave := preload("res://tests/memory_save.gd")
const Fx := preload("res://levels/inferno/siege_fx.gd")
const Director := preload("res://levels/inferno/siege_director.gd")
const Wagon := preload("res://levels/inferno/siege_wagon.gd")
const Catapult := preload("res://levels/inferno/siege_catapult.gd")
const Sight := preload("res://levels/inferno/sight/siege_sight.gd")
const Bolt := preload("res://levels/inferno/sight/siege_bolt.gd")
const Ballistics := preload("res://levels/inferno/sight/siege_ballistics.gd")
const SHOT := preload("res://levels/inferno/sight/siege_sight.tres")
const WAGON := "res://levels/inferno/siege_wagon.tscn"
const OFFERLING := "res://entities/enemy/demon/offerling.tscn"
## A unit of the ground: it rises out of it first, and its body moves for that as well.
const GRUNT := "res://entities/enemy/grunt.tscn"
## Colour and size of the flakes of each burst.
const DUST := [Color(0.32, 0.24, 0.21), 0.35]
const RAM_DUST := [Color(0.5, 0.45, 0.42), 0.25]
const SPARKS := [Color(1.0, 0.75, 0.25), 0.1]
const MENDED := [Color(0.55, 0.8, 1.0), 0.16]
const DEBRIS := [Color(0.45, 0.3, 0.18), 0.22]
const BLAST := [Color(1.0, 0.55, 0.12), 0.24]
## A stone loosed by hand in these cases.
const LOOSED := Vector3(6.0, 8.0, 0.0)

var passes: int = 0
var fails: int = 0
var run: CoopHostRun
var heroes: Array[CoopHeroProxy] = []
## What the server has shown since _told was emptied, as it comes out of the packet.
var _told: Array[Array] = []
var _link := Link.new()
## Since _forget: bursts by their mesh, rings of scorched ground, sounds by their id and shakes of the screen.
var _bursts: Dictionary[Mesh, int] = {}
var _scorches := 0
var _sounds: Dictionary[StringName, int] = {}
var _shakes := 0


## Where the copies send what is done to them.
class Link extends Node:
	var client: CoopClient

	func send_hit(id: int, info: DamageInfo) -> void:
		if client != null and client.commander != null:
			client.transport.send(1, CoopProtocol.hit(id, 0.0, 0.0, client.commander.global_position, info, false))

	func send_effect(_packet: PackedByteArray) -> void:
		pass

	func send_taunt(_id: int, _seconds: float, _lure: Variant) -> void:
		pass


class Wire extends CoopTransport:
	var sent: Array[PackedByteArray] = []

	func is_open() -> bool:
		return true

	func send(_peer: int, bytes: PackedByteArray) -> void:
		sent.append(bytes)


## Something in the sky for a stone to meet.
class SkyTarget extends Node3D:
	var at := Vector3.ZERO
	var stones := 0

	func _ready() -> void:
		add_to_group(Sight.TARGET_GROUP)

	func is_sight_target() -> bool:
		return true

	func hit_spheres() -> Array[Dictionary]:
		return [{"at": at, "radius": 2.5, "head": false}]

	func take_stone(_thrower: Node, _head: bool) -> void:
		stones += 1


func _ready() -> void:
	MemorySave.use()
	add_child(_link)
	get_tree().node_added.connect(_watch)
	EventBus.sfx_requested.connect(func(id: StringName, _at: Vector3, _priority: int) -> void: _sounds[id] = _sounds.get(id, 0) + 1)
	EventBus.screen_shake_requested.connect(func(_strength: float, _source: StringName) -> void: _shakes += 1)
	await test_wagon_spots()
	await test_wagon_dust()
	await test_ram()
	await test_hop()
	await test_thrower_work()
	await test_ally_stones()
	await test_shakes()
	print("TEST SUMMARY: %d PASSED, %d FAILED" % [passes, fails])
	get_tree().quit(0 if fails == 0 else 1)


func assert_true(cond: bool, test_name: String) -> void:
	if cond:
		passes += 1
		print("  [PASS] %s" % test_name)
	else:
		fails += 1
		printerr("  [FAIL] %s" % test_name)


#region Helpers
func _watch(node: Node) -> void:
	var particles := node as CPUParticles3D
	if particles != null:
		_bursts[particles.mesh] = _bursts.get(particles.mesh, 0) + 1
		return
	var mesh := node as MeshInstance3D
	if mesh != null and mesh.mesh is TorusMesh:
		_scorches += 1


func _forget() -> void:
	_bursts.clear()
	_sounds.clear()
	_scorches = 0
	_shakes = 0


func _burst(kind: Array) -> int:
	return _bursts.get(Fx.flake(kind[0], kind[1]), 0)


func _frames(count: int) -> void:
	for i in count:
		for hero in heroes:
			hero.silent = 0.0
		await get_tree().physics_frame


func _open() -> void:
	run = CoopHostRun.new()
	add_child(run)
	_told.clear()
	run.shown.connect(func(what: Array) -> void: _told.append(CoopProtocol.decode(CoopProtocol.show(0, 0.0, what))["what"]))
	run.open(77, GameModeData.INFERNO, CoopServer.LEVEL_EXTRAS)
	for i in 2:
		var hero := CoopHeroProxy.new()
		hero.slot = i
		hero.flags = 0
		hero.health.max_hp = 1000000
		hero.health.hp = 1000000
		add_child(hero)
		heroes.append(hero)
	await _frames(4)
	run._run_state.start_run()
	await _frames(4)
	# Out of the way of the wagons and the throwers.
	for hero in heroes:
		hero.global_position = Vector3(-14.0, 0.0, 0.0)


func _close() -> void:
	for hero in heroes:
		hero.queue_free()
	heroes.clear()
	run.queue_free()
	run = null
	await _frames(3)


func _open_guest() -> CoopClient:
	var client := CoopClient.new()
	client.slot = 1
	client.state = CoopClient.State.PLAYING
	client.map = GameModeData.INFERNO
	client.transport.free()
	client.transport = Wire.new()
	client.run = CoopGuestRun.new()
	client.run.stats = client.stats
	client.run.scenery.unit_of = func(id: int) -> Node: return client.units[id].enemy if client.units.has(id) else null
	add_child(client.run)
	client.run.open(client, 1, 77, GameModeData.INFERNO)
	client.commander = client.run.commander
	_link.client = client
	await _frames(20)
	client.commander.global_position = Vector3(-14.0, 0.0, 0.0)
	return client


func _close_guest(client: CoopClient) -> void:
	_link.client = null
	# A unit that died and went took its copy with it.
	for puppet: Variant in client.units.values():
		if is_instance_valid(puppet) and is_instance_valid(puppet.enemy):
			puppet.enemy.queue_free()
	client.run.queue_free()
	client.run = null
	client.queue_free()
	await _frames(3)


func _take_told() -> Array[Array]:
	var told := _told.duplicate()
	_told.clear()
	return told


func _play(client: CoopClient, words: Array[Array]) -> void:
	for what in words:
		client.run.show(what.duplicate(true))


## The state of the run as it comes out of the packet.
func _world() -> Dictionary:
	return CoopProtocol.decode(CoopProtocol.world(0.0, run.get_world_state(heroes)))["state"]


func _copy(client: CoopClient, path: String, id: int, at: Vector3) -> CoopPuppet:
	var unit := (load(path) as PackedScene).instantiate() as Enemy
	unit.position = at
	unit.spawn_wave = 1
	add_child(unit)
	unit.health.restore_state(500.0, 500, 0.0)
	var puppet := CoopPuppet.new()
	puppet.setup(unit, id, _link)
	client.units[id] = puppet
	client.run.greet(unit)
	return puppet


## The director of the run that is open, the server's or a player's.
func _director(under: Node) -> Node:
	return under.find_child("SiegeDirector", true, false)


func _lane() -> Path3D:
	return get_tree().get_nodes_in_group(&"lane_curve")[0] as Path3D


## A wagon of three, as a wave brings one: it sets off after wait game seconds.
func _wagon(wait: float) -> Wagon:
	var director := _director(run)
	var riders: Array[PackedScene] = []
	for i in 3:
		riders.append(load(OFFERLING) as PackedScene)
	director.call(&"_add_wagon", run.waves, 1, riders, _lane(), wait)
	return (director.get(&"_wagons") as Array)[-1].wagon as Wagon


func _circles(director: Node) -> Array:
	return director.get_children().filter(func(node: Node) -> bool: return node is SpawnCircle and not node.is_queued_for_deletion())


func _places(director: Node) -> Array:
	return _circles(director).map(func(circle: Node3D) -> Vector3: return circle.global_position)


func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _engine() -> Catapult:
	return CoopField.thrower(get_tree(), 0) as Catapult
#endregion


func test_wagon_spots() -> void:
	print("[TEST] the spots of wagons that have not set off")
	await _open()
	var director := _director(run)
	var first := _wagon(3.0)
	await _frames(90)
	var marked := _places(director)
	var one := _world()
	var second := _wagon(2.5)
	await _frames(150)
	var held := _world()
	var still := _circles(director).size()
	var were_out := [first.visible, second.visible]
	for i in 1200:
		await _frames(1)
		if second.visible:
			break
	await _frames(4)
	var none := _world()
	var left := _circles(director).size()
	await _close()
	assert_true(marked.size() == 1 and still == 1 and were_out == [true, false] and left == 0,
			"the server marks the spot, keeps it while a wagon waits behind another, and takes it away")

	var client := await _open_guest()
	var here := _director(client.run)
	client.run.follow(one.duplicate(true))
	var places := _places(here)
	assert_true(places.size() == 1 and not marked.is_empty() and _flat(places[0], marked[0]) < 0.1 and (_circles(here)[0] as SpawnCircle).awake,
			"a player's machine has it in the same place, awake (%s)" % [places])
	client.run.follow(one.duplicate(true))
	client.run.follow(held.duplicate(true))
	assert_true(_circles(here).size() == 1, "told again, and with the second wagon waiting, it is one")
	client.run.follow(none.duplicate(true))
	assert_true(_circles(here).is_empty(), "and gone once both are out")
	await _close_guest(client)

	client = await _open_guest()
	client.run.follow(held.duplicate(true))
	assert_true(_circles(_director(client.run)).size() == 1, "one who comes in sees it")
	await _close_guest(client)


func test_wagon_dust() -> void:
	print("[TEST] the dust of a wagon")
	await _open()
	var wagon := _wagon(0.0)
	await _frames(20)
	var road: Array[Transform3D] = []
	_forget()
	for i in 300:
		await _frames(1)
		road.append(wagon.global_transform)
	var raised := _burst(DUST)
	await _close()

	var client := await _open_guest()
	var copy := _copy(client, WAGON, 300, road[0].origin).enemy as Wagon
	await _frames(2)
	_forget()
	for place in road:
		copy.global_transform = place
		copy.roll_along(1.0 / 60.0)
		await _frames(1)
	var here := _burst(DUST)
	assert_true(raised >= 9 and absi(here - raised) <= 1, "a wagon that rolls raises dust as the server's does (%d to %d)" % [here, raised])
	_forget()
	for i in 120:
		copy.roll_along(1.0 / 60.0)
		await _frames(1)
	assert_true(_burst(DUST) == 0, "and none standing still (%d)" % _burst(DUST))
	await _close_guest(client)


func test_ram() -> void:
	print("[TEST] the blow of a wagon at the gate")
	await _open()
	var wagon := _wagon(0.0)
	await _frames(20)
	wagon.set_physics_process(false)
	run.scenery.id_of = func(node: Node) -> int: return 300 if node == wagon else 0
	var at := wagon.global_transform
	_take_told()
	_forget()
	wagon._ram()
	await _frames(60)
	var words := _take_told()
	assert_true(_shakes == 1 and _sounds.get(&"siege_ram", 0) == 1, "the server shakes the screen and sounds it once (%d)" % _shakes)
	await _close()

	var client := await _open_guest()
	var copy := _copy(client, WAGON, 300, at.origin).enemy as Wagon
	copy.global_transform = at
	var model := copy.get_node(^"Model") as Node3D
	var fortress := get_tree().get_first_node_in_group(&"fortress") as Fortress
	var hp := fortress.health.hp
	await _frames(2)
	_forget()
	_play(client, words)
	var farthest := 0.0
	for i in 60:
		await _frames(1)
		farthest = maxf(farthest, model.position.x)
	assert_true(farthest >= 0.8 and absf(model.position.x) < 0.05, "on a player's machine the body lunges and comes back (%.2f m)" % farthest)
	assert_true(_burst(RAM_DUST) == 1 and _sounds.get(&"siege_ram", 0) == 0 and fortress.health.hp == hp,
			"with its dust, no sound of its own beside the server's and no damage (%d, %d)" % [_burst(RAM_DUST), _sounds.get(&"siege_ram", 0)])
	await _close_guest(client)


func test_hop() -> void:
	print("[TEST] a demon that jumps out of a wagon")
	await _open()
	var wagon := _wagon(0.0)
	await _frames(60)
	wagon.set_physics_process(false)
	run.scenery.id_of = func(node: Node) -> int: return 300 if node == wagon else 301 if node is Enemy else 0
	var at := wagon.global_transform
	var out: Array[Enemy] = []
	var catch := func(node: Node) -> void: out.append(node as Enemy)
	EventBus.enemy_spawned.connect(catch)
	_take_told()
	_director(run).call(&"_let_out", run.waves, wagon, load(GRUNT) as PackedScene)
	await _frames(3)
	EventBus.enemy_spawned.disconnect(catch)
	var words := _take_told()
	var spot := out[0].global_position if not out.is_empty() else at.origin
	await _close()

	var client := await _open_guest()
	var copy := _copy(client, GRUNT, 301, spot).enemy
	copy.global_position = spot
	var body := copy.get_node(^"Model") as Node3D
	# Up out of the ground first.
	await _frames(150)
	var rest := body.position
	_play(client, words)
	await _frames(2)
	var behind := _flat(body.global_position, copy.global_position)
	var nearer := _flat(body.global_position, at.origin) < _flat(copy.global_position, at.origin)
	await _frames(36)
	assert_true(behind > 0.8 and nearer, "its body starts back at the wagon (%.1f m from its place)" % behind)
	assert_true(body.position.distance_to(rest) < 0.05, "and is in its place within 0.6 s")
	await _close_guest(client)


func test_thrower_work() -> void:
	print("[TEST] the work on a thrower")
	await _open()
	var engine := _engine()
	await _frames(40)
	var wreck := _world()
	for i in 60:
		engine.work(1.0 / 60.0, 3)
		await _frames(1)
	var worked := _world()
	await _frames(30)
	engine.mend()
	var ready := _world()
	await _close()

	var client := await _open_guest()
	client.run.follow(wreck.duplicate(true))
	_forget()
	client.run.follow(worked.duplicate(true))
	await _frames(60)
	assert_true(_burst(SPARKS) >= 1 and _sounds.get(&"siege_hammer", 0) == 0, "demons at work throw sparks on a player's machine (%d)" % _burst(SPARKS))
	_forget()
	client.run.follow(ready.duplicate(true))
	client.run.follow(ready.duplicate(true))
	assert_true(_burst(MENDED) == 1, "mended, it flashes once (%d)" % _burst(MENDED))
	await _close_guest(client)

	for state: Dictionary in [ready, wreck]:
		client = await _open_guest()
		_forget()
		client.run.follow(state.duplicate(true))
		assert_true(_burst(MENDED) == 0 and _burst(DEBRIS) == 0, "one who comes in sees it as it is, with no flash and no wreckage flying")
		await _close_guest(client)

	client = await _open_guest()
	client.run.follow(ready.duplicate(true))
	client.run.lay_table_again()
	_forget()
	client.run.follow(wreck.duplicate(true))
	assert_true(_burst(DEBRIS) == 0, "nor does one who is back after a lost line")
	client.run.follow(ready.duplicate(true))
	_forget()
	client.run.follow(wreck.duplicate(true))
	assert_true(_burst(DEBRIS) == 1, "while it breaks before one's eyes it flies apart (%d)" % _burst(DEBRIS))
	await _close_guest(client)


## Looses a stone for the other player and waits for it to come down or meet something.
func _ally_looses(client: CoopClient) -> Dictionary:
	var fate := {}
	var engine := _engine()
	engine.show_ask(CoopField.LOOSE, LOOSED, 0)
	var bolts := get_tree().get_nodes_in_group(Bolt.GROUP)
	var bolt := bolts[-1] as Bolt
	bolt.landed.connect(func(at: Vector3) -> void: fate["landed"] = at)
	bolt.struck.connect(func(at: Vector3, _head: bool) -> void: fate["struck"] = at)
	for i in 600:
		await _frames(1)
		if not fate.is_empty():
			break
	return fate


func test_ally_stones() -> void:
	print("[TEST] the stones of the other player")
	await _open()
	var engine := _engine()
	var target := SkyTarget.new()
	add_child(target)
	engine.mend()
	heroes[0].global_position = engine.global_position + Vector3(-3.0, 0.0, 0.0)
	await _frames(4)
	engine.take_ask(heroes[0], 0, CoopField.TAKE, Vector3.ZERO)
	engine.take_ask(heroes[0], 0, CoopField.LOOSE, LOOSED)
	_forget()
	engine.take_ask(heroes[0], 0, CoopField.HIT, Vector3.ZERO)
	assert_true(target.stones == 1 and _sounds.get(&"siege_impact", 0) == 1, "a stone that meets the dragon is heard, once (%d)" % _sounds.get(&"siege_impact", 0))
	target.free()
	await _close()

	var client := await _open_guest()
	var wire := client.transport as Wire
	wire.sent.clear()
	_forget()
	var missed := await _ally_looses(client)
	var spot: Vector3 = missed.get("landed", Vector3.INF)
	assert_true(spot.is_finite() and _burst(BLAST) == 1 and _scorches == 1,
			"their miss bursts and scorches the ground where it comes down (%d, %d)" % [_burst(BLAST), _scorches])
	var copy := _copy(client, OFFERLING, 300, spot).enemy
	await _frames(100)
	var hp := copy.health.hp
	await _ally_looses(client)
	assert_true(wire.sent.is_empty() and copy.health.hp == hp, "this machine says nothing of it and hurts nothing (%d packets)" % wire.sent.size())

	target = SkyTarget.new()
	var from := _engine().global_position + Vector3.UP * SHOT.eye_height
	target.at = Ballistics.point(from, LOOSED, SHOT.gravity, 0.5)
	add_child(target)
	_forget()
	var hit := await _ally_looses(client)
	assert_true(hit.has("struck") and _burst(BLAST) == 1 and _scorches == 0 and target.stones == 0 and wire.sent.is_empty(),
			"their hit on the dragon bursts on it, and only there (%d)" % _burst(BLAST))
	target.free()
	await _close_guest(client)


func test_shakes() -> void:
	print("[TEST] the shake of a stone")
	await _open()
	await _frames(4)
	_forget()
	_engine()._impact(Vector3(10.0, 0.0, 0.0), true)
	var ours := _shakes
	_engine()._impact(Catapult.WALL, false)
	assert_true(ours == 1 and _shakes == 2, "the server shakes once for each stone that comes down (%d)" % _shakes)
	await _close()

	var client := await _open_guest()
	var engine := _engine()
	engine.stage = Catapult.Stage.THEIRS
	_forget()
	engine.show_ask(CoopField.THEIRS, Catapult.WALL)
	await _frames(200)
	var theirs := [_burst(BLAST), _shakes]
	engine.stage = Catapult.Stage.OURS
	_forget()
	engine.show_ask(CoopField.THROW, engine.global_position + Vector3(10.0, 0.0, 0.0))
	await _frames(200)
	assert_true(theirs == [1, 0] and _burst(BLAST) == 1 and _shakes == 0,
			"a player's machine adds no shake to the server's, for theirs or ours (%s, %d)" % [theirs, _shakes])
	await _close_guest(client)
