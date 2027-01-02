extends Node3D
## Automated test runner for what a player of a co-op run sees around the Fortress and the towers, first as the server
## has it, then as a player's machine shows it:
## - the warning rings of the lanes, the units that stood before one came in, the slow and the aura on a tower, the rings
##   of the tower cards and the town gate for the other player
## - the blows that land on the Fortress and the towers, and what a tower card lays on the field: drawn on a player's
##   machine, done by the server alone

const MemorySave := preload("res://tests/memory_save.gd")
const GRUNT := "res://entities/enemy/grunt.tscn"
const SWORD_HIT := "res://art/vfx/sword_hit.gd"
const DOME := "res://levels/dark_point/barrier_dome.gd"
const GATE := "res://levels/arena/town_gate.gd"

var passes: int = 0
var fails: int = 0
var run: CoopHostRun
var heroes: Array[CoopHeroProxy] = []
## What the server has shown since _told was emptied, as it comes out of the packet.
var _told: Array[Array] = []
var _link := Link.new()


class ErrorCounter extends Logger:
	var count := 0

	func _log_error(_function: String, _file: String, _line: int, _code: String, _rationale: String, _editor_notify: bool,
			error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
		count += int(error_type == ERROR_TYPE_SCRIPT or error_type == ERROR_TYPE_ERROR)


## Where the copies send what is done to them.
class Link extends Node:
	var client: CoopClient
	## What a copy asked the server to do to its unit, by the name of the effect.
	var effects := {}

	func send_hit(_id: int, _info: DamageInfo) -> void:
		pass

	func send_effect(packet: PackedByteArray) -> void:
		var what: int = CoopProtocol.decode(packet)["what"]
		var word := str(CoopProtocol.Effect.keys()[CoopProtocol.Effect.values().find(what)])
		effects[word] = int(effects.get(word, 0)) + 1

	func send_taunt(_id: int, _seconds: float, _lure: Variant) -> void:
		pass


class Wire extends CoopTransport:
	func is_open() -> bool:
		return true

	func send(_peer: int, _bytes: PackedByteArray) -> void:
		pass

	func close_at_exit(_bytes: PackedByteArray) -> void:
		pass

	func backlog(_peer: int) -> int:
		return 0


## A client that takes the words of the server about units, with no line and no menu behind it.
class Newcomer extends CoopClient:
	func _ready() -> void:
		set_physics_process(false)


func _ready() -> void:
	MemorySave.use()
	add_child(_link)
	await test_lanes()
	await test_standing_units()
	await test_tower_slow_and_aura()
	await test_tower_cards_rings()
	await test_town_gate()
	await test_blows()
	await test_dome()
	await test_towers_only_draw()
	await test_fields()
	await test_solo_fields()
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
func _frames(count: int) -> void:
	for i in count:
		for hero in heroes:
			hero.silent = 0.0
		await get_tree().physics_frame


func _open(map := GameModeData.CAMPAIGN) -> void:
	run = CoopHostRun.new()
	add_child(run)
	_told.clear()
	run.shown.connect(func(what: Array) -> void: _told.append(CoopProtocol.decode(CoopProtocol.show(0, 0.0, what))["what"]))
	run.open(77, map, CoopServer.LEVEL_EXTRAS)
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
	for hero in heroes:
		hero.global_position = Vector3(30.0, 0.0, 30.0)


func _close() -> void:
	for hero in heroes:
		hero.queue_free()
	heroes.clear()
	run.queue_free()
	run = null
	await _frames(3)


func _open_guest(map := GameModeData.CAMPAIGN) -> Newcomer:
	var client := Newcomer.new()
	client.slot = 1
	client.state = CoopClient.State.PLAYING
	client.map = map
	client.transport.free()
	client.transport = Wire.new()
	add_child(client)
	client.run = CoopGuestRun.new()
	client.run.stats = client.stats
	client.run.scenery.unit_of = func(id: int) -> Node: return client.units[id].enemy if client.units.has(id) else null
	client.add_child(client.run)
	client.run.open(client, 1, 77, map)
	client.commander = client.run.commander
	_link.client = client
	_link.effects.clear()
	await _frames(20)
	return client


func _close_guest(client: CoopClient) -> void:
	_link.client = null
	for puppet: Variant in client.units.values():
		if is_instance_valid(puppet) and is_instance_valid(puppet.enemy):
			puppet.enemy.queue_free()
	client.run.queue_free()
	client.run = null
	client.queue_free()
	await _frames(4)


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


func _unit(at: Vector3, toughness := 50.0) -> Enemy:
	var unit := (load(GRUNT) as PackedScene).instantiate() as Enemy
	unit.position = at
	unit.wave_hp_mult = toughness
	run.waves.enemy_container.add_child(unit)
	unit.spawn_grace = false
	unit.is_in_spawn_zone = false
	unit.set_physics_process(false)
	return unit


## The copy of a unit, with so much HP that no tower of these cases brings it down.
func _copy(client: CoopClient, id: int, at: Vector3, wave := 1, greeted := true) -> CoopPuppet:
	var unit := (load(GRUNT) as PackedScene).instantiate() as Enemy
	unit.position = at
	unit.spawn_wave = wave
	client.add_child(unit)
	unit.health.restore_state(1000000.0, 1000000, 0.0)
	unit.spawn_grace = false
	unit.is_in_spawn_zone = false
	var puppet := CoopPuppet.new()
	puppet.setup(unit, id, _link)
	client.units[id] = puppet
	if greeted:
		client.run.greet(unit)
	return puppet


func _number(numbers: Dictionary) -> void:
	run.scenery.id_of = func(node: Node) -> int: return numbers.get(node, 0)


func _of_script(path: String) -> Array:
	return get_tree().root.find_children("*", "", true, false).filter(func(node: Node) -> bool:
		var script := node.get_script() as Script
		return script != null and script.resource_path == path and not node.is_queued_for_deletion())


static func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _slot() -> Slot:
	for node in get_tree().get_nodes_in_group(&"slot"):
		if (node as Slot).is_free():
			return node as Slot
	return null


func _slot_of(id: StringName) -> Slot:
	for node in get_tree().get_nodes_in_group(&"slot"):
		if (node as Slot).slot_id == id:
			return node as Slot
	return null


func _fortress() -> Fortress:
	return get_tree().get_first_node_in_group(&"fortress") as Fortress


## A player's machine with one tower standing, as the server says it does.
func _guest_tower(client: CoopClient, type: StringName, level := 3) -> Tower:
	var slot := _slot()
	var builds := get_tree().get_first_node_in_group(&"build_service") as BuildService
	builds.follow(slot.slot_id, type, level, 100000)
	await _frames(10)
	return slot.tower
#endregion


#region Lanes
func _lit_circles() -> Array[String]:
	var lit: Array[String] = []
	for zone in get_tree().get_nodes_in_group(&"spawn_zone"):
		var circle := zone.get_node_or_null(^"Circle") as SpawnCircle
		if circle != null and circle.awake:
			lit.append(String(zone.name))
	lit.sort()
	return lit


static func _names(rows: Array, wave: int) -> Array[String]:
	var names: Array[String] = []
	for row: Array in rows:
		if int(row[0]) == wave:
			names.append(String(row[1]))
	names.sort()
	return names


func test_lanes() -> void:
	print("[TEST] the warning rings of the lanes")
	await _open()
	var before := _world()
	var zones: Array[String] = []
	for zone in run.waves.get_wave_zones(1):
		zones.append(String(zone.name))
	zones.sort()
	assert_true(not zones.is_empty() and _names(before.get("lanes", []), 1) == zones, "before wave 1 the state names its lanes (%s)" % [before.get("lanes", [])])
	EventBus.next_wave_requested.emit()
	await _frames(30)
	var running := _world()
	assert_true(run.waves.has_queued_units(1) and _names(running.get("lanes", []), 1) == zones, "and keeps them while units of the wave wait")
	run.waves.spawn_queue.clear()
	run.waves._spawn_waves.clear()
	await _frames(4)
	var after := _world()
	var rows: Array = after.get("lanes", [])
	assert_true(_names(rows, 1).is_empty() and rows.all(func(row: Array) -> bool: return int(row[0]) > 1), "all out, they are gone (%s)" % [rows])
	await _close()

	var client := await _open_guest()
	client.run.follow(running.duplicate(true))
	var lit := _lit_circles()
	assert_true(lit == _names(running.get("lanes", []), 1) and lit == zones, "one who comes in needs one word: those rings wake (%s)" % [lit])
	var spot := (get_tree().get_nodes_in_group(&"spawn_zone")[0] as Node3D).global_position
	_copy(client, 300, spot, 1)
	EventBus.enemy_count_changed.emit(1, 0, 12)
	await _frames(2)
	assert_true(_lit_circles() == zones, "the first unit out does not put them out")
	var none := running.duplicate(true)
	none["lanes"] = []
	client.run.follow(none)
	assert_true(_lit_circles().is_empty(), "an empty list puts them all out")

	# A lane a portal stands on: none of the wave's own.
	var other: Area3D = null
	for zone in get_tree().get_nodes_in_group(&"spawn_zone"):
		if not zones.has(String(zone.name)):
			other = zone as Area3D
	var with_portal := running.duplicate(true)
	with_portal["lanes"] = (running.get("lanes", []) as Array) + [[1, StringName(other.name)]] if other != null else []
	client.run.follow(with_portal)
	var lane := client.run.waves.get_zone_lane_curve(other) if other != null else null
	var unit := _copy(client, 301, lane.to_global(lane.curve.sample_baked(1.0)) if lane != null else Vector3.ZERO, 1).enemy
	assert_true(other != null and unit.lane_path == lane, "a unit of the wave on a lane known only from the state walks that lane")
	await _close_guest(client)
#endregion


#region Units that stood
func _circles_of_summoning() -> int:
	var managers := get_tree().root.find_children("*", "SummonFxManager", true, false)
	return (managers[0] as SummonFxManager).get(&"_live").size() if not managers.is_empty() else -1


func test_standing_units() -> void:
	print("[TEST] the units that stood before a player came in")
	var client := await _open_guest()
	var row := {"id": 900, "type": CoopProtocol.UNIT_SCENES.find(GRUNT), "pos": Vector3(6.0, 0.0, 0.0), "yaw": 0.0, "wave": 1,
			"pays": Vector4.ONE, "look": 0, "size": 1.0, "max_hp": 100, "hp": 1.0, "armour": 0}
	var circles := _circles_of_summoning()
	client._run_event({"kind": CoopProtocol.Kind.FULL, "units": [row.duplicate()] as Array[Dictionary]}, 0.0)
	var model := client.units[900].enemy.get_node(^"Model") as Node3D
	var height := model.position.y
	await _frames(5)
	assert_true(_circles_of_summoning() == circles and is_zero_approx(height) and is_zero_approx(model.position.y),
			"one that stood already does not rise again (%.2f, %d circles)" % [height, _circles_of_summoning() - circles])
	row["id"] = 901
	client._run_event({"kind": CoopProtocol.Kind.SPAWN, "unit": row}, 0.0)
	var fresh := client.units[901].enemy.get_node(^"Model") as Node3D
	assert_true(_circles_of_summoning() == circles + 1 and fresh.position.y < -0.5, "one that comes out now does, out of its circle")
	await _close_guest(client)
#endregion


#region Towers
func test_tower_slow_and_aura() -> void:
	print("[TEST] the slow and the aura on a tower")
	await _open()
	var slot := _slot()
	var id := slot.slot_id
	run.builds.place(slot, &"arrow")
	await _frames(4)
	slot.tower.apply_fire_slow(0.4, 30.0)
	await _frames(2)
	var slowed := _world()
	slot.tower.status.clear()
	await _frames(2)
	var free := _world()
	heroes[0].global_position = slot.tower.global_position
	await _frames(40)
	var lent := _world()
	var on_server := slot.tower.aura_active
	await _close()

	var client := await _open_guest()
	client.run.follow(free.duplicate(true))
	await _frames(10)
	var tower := _slot_of(id).tower
	tower.health.restore_state(100000, tower.health.max_hp, 0.0)
	_copy(client, 300, tower.global_position + Vector3(5.0, -tower.global_position.y, 0.0))
	await _frames(30)
	var shots := [0]
	tower.shot_released.connect(func(_from: Vector3, _target: Node3D) -> void: shots[0] += 1)
	for i in 40:
		client.run.follow(free.duplicate(true))
		await _frames(15)
	var usual: int = shots[0]
	shots[0] = 0
	for i in 40:
		client.run.follow(slowed.duplicate(true))
		await _frames(15)
	var held: int = shots[0]
	var mark: Variant = tower.get(&"_fire_slow_mark")
	assert_true(mark != null and mark.visible, "a tower slowed on the server wears the mark")
	assert_true(usual >= 10 and absf(float(held) / usual - 0.6) < 0.12, "and shoots as slowly (%d shots to %d)" % [held, usual])
	client.run.follow(free.duplicate(true))
	await _frames(2)
	assert_true(mark != null and not mark.visible, "the mark goes with the slow")

	client.commander.global_position = tower.global_position + Vector3(40.0, 0.0, 40.0)
	client.run.follow(lent.duplicate(true))
	await _frames(40)
	assert_true(on_server and tower.aura_active, "the aura is the server's, though this machine's commander is far off")
	EventBus.aura_changed.emit(false)
	await _frames(2)
	assert_true(tower.aura_active, "and does not go out with one's own")
	client.run.follow(free.duplicate(true))
	await _frames(2)
	assert_true(not tower.aura_active, "it goes when the server says so")
	await _close_guest(client)


func _fade_of(tower: Tower) -> float:
	var managers := get_tree().root.find_children("*", "TowerBuffFxManager", true, false)
	if managers.is_empty():
		return -1.0
	var rings: Dictionary = (managers[0] as TowerBuffFxManager).get(&"_rings")
	if not rings.has(tower) or not rings[tower].has(TowerCards.GIANT):
		return -1.0
	var ring := rings[tower][TowerCards.GIANT] as MeshInstance3D
	var value: Variant = (ring.material_override as ShaderMaterial).get_shader_parameter(&"fade")
	return 1.0 if value == null else float(value)


func test_tower_cards_rings() -> void:
	print("[TEST] the rings of the tower cards")
	await _open()
	var slot := _slot()
	var id := slot.slot_id
	run.builds.place(slot, &"arrow")
	await _frames(4)
	var without := _world()
	run._run_state.stat_stacks[TowerCards.GIANT] = 1
	var held := _world()
	await _close()

	var client := await _open_guest()
	client.run.follow(without.duplicate(true))
	await _frames(10)
	var tower := _slot_of(id).tower
	assert_true(_fade_of(tower) < 0.0, "no card, no ring")
	client.run.follow(held.duplicate(true))
	await _frames(3)
	assert_true(_fade_of(tower) > 1.05, "a card another player takes puts a ring under the tower, which flashes (%.2f)" % _fade_of(tower))
	await _frames(60)
	client.run.follow(held.duplicate(true))
	await _frames(3)
	assert_true(is_equal_approx(_fade_of(tower), 1.0), "once, not at every word (%.2f)" % _fade_of(tower))
	await _close_guest(client)

	client = await _open_guest()
	client.run.follow(without.duplicate(true))
	await _frames(10)
	tower = _slot_of(id).tower
	client.run._run_state.stat_stacks[TowerCards.GIANT] = 1
	EventBus.reward_picked.emit(TowerCards.GIANT, &"STAT", 1)
	client.run.follow(without.duplicate(true))
	await _frames(3)
	assert_true(_fade_of(tower) > 0.0, "a word from before one's own pick does not take the ring away")
	await _close_guest(client)

	client = await _open_guest()
	client.run.follow(held.duplicate(true))
	await _frames(10)
	tower = _slot_of(id).tower
	assert_true(is_equal_approx(_fade_of(tower), 1.0), "one who comes in has the ring after the first word, with no flash (%.2f)" % _fade_of(tower))
	await _close_guest(client)


func test_town_gate() -> void:
	print("[TEST] the town gate for the other player")
	var client := await _open_guest()
	var gate: Node3D = _of_script(GATE)[0]
	var town := client.commander.get(&"town_state") as TownState
	var arena := -gate.global_basis.x
	client.commander.global_position = gate.global_position + arena * 20.0
	town.reopen_left = 600.0
	await _frames(90)
	var shut: float = gate.call(&"opening")
	var ally := CoopAlly.new()
	client.add_child(ally)
	ally.setup(0, "P0")
	ally.global_position = gate.global_position + arena * 2.0
	await _frames(90)
	assert_true(is_zero_approx(shut) and gate.call(&"opening") > 0.9 and gate.call(&"is_barred"),
			"the doors open for an ally at them, and the barrier still bars this commander (%.2f)" % gate.call(&"opening"))
	ally.visible = false
	await _frames(90)
	var hidden: float = gate.call(&"opening")
	ally.visible = true
	ally.global_position = gate.global_position + arena * 12.0
	await _frames(90)
	assert_true(is_zero_approx(hidden) and is_zero_approx(gate.call(&"opening")), "and stay shut for one out of sight in the quarter, or far off")
	await _close_guest(client)
#endregion


#region Blows
## Every blow told in a run of the server, as bytes, with how many packets they came in.
func _blows_of(words: Array[Array]) -> Array[PackedByteArray]:
	var packets: Array[PackedByteArray] = []
	for what in words:
		if what[0] == "blows":
			packets.append(what[1])
	return packets


func _hit(target: Node, by: Enemy, amount: int, area := false) -> void:
	var info := DamageInfo.new(amount, Enums.DamageType.PHYSICAL, by)
	info.is_area = area
	target.call(&"take_damage", info)


func test_blows() -> void:
	print("[TEST] the blows on the Fortress and the towers")
	await _open()
	var slot := _slot()
	var id := slot.slot_id
	run.builds.place(slot, &"arrow")
	await _frames(4)
	var standing := _world()
	# So much that the blows of these cases never bring it down.
	slot.tower.health.restore_state(100000.0, 100000, 0.0)
	var near := slot.tower.global_position * Vector3(1.0, 0.0, 1.0) + Vector3(2.0, 0.0, 0.0)
	var grunt := _unit(near)
	var other := _unit(near + Vector3(2.0, 0.0, 0.0))
	_number({grunt: 300, other: 301})
	run.fortress._wave_state = &"COMBAT"
	await _frames(12)
	_take_told()
	_hit(slot.tower, grunt, 7)
	_hit(run.fortress, grunt, 9)
	_hit(slot.tower, other, 5, true)
	await _frames(12)
	var words := _take_told()
	var packets := _blows_of(words)
	assert_true(packets.size() == 1, "the blows of a moment go in one word (%d)" % packets.size())

	# Forty of them at once, then.
	var crowd: Array[Enemy] = []
	var numbers := {}
	for i in 40:
		var one := _unit(near + Vector3(float(i % 8), 0.0, 4.0 + i / 8))
		crowd.append(one)
		numbers[one] = 400 + i
	_number(numbers)
	await _frames(12)
	_take_told()
	for i in 40:
		_hit(slot.tower, crowd[i], i + 1)
	await _frames(12)
	var many := _blows_of(_take_told())
	var amounts: Array[int] = []
	if not many.is_empty():
		var reader := StreamPeerBuffer.new()
		reader.data_array = many[0]
		for i in reader.get_u8():
			reader.get_u8()
			reader.get_u16()
			amounts.append(reader.get_u16())
			reader.get_u8()
			reader.get_u8()
	amounts.sort()
	var largest := amounts.size() > 0 and amounts.size() <= 12 and amounts[0] > 40 - 12 * 2
	assert_true(many.size() == 1 and amounts.size() == 12 and largest, "forty blows go as the twelve largest (%s)" % [amounts])

	# A tower that fell and stands again.
	slot.ruin()
	await _frames(4)
	slot.revive()
	await _frames(4)
	_number({grunt: 300})
	_take_told()
	_hit(slot.tower, grunt, 11)
	await _frames(12)
	var again := _blows_of(_take_told())
	assert_true(again.size() == 1, "a tower that stands again still tells of its blows")
	await _close()

	var client := await _open_guest()
	client.run.follow(standing.duplicate(true))
	await _frames(10)
	var tower := _slot_of(id).tower
	var fort := _fortress()
	var copy := _copy(client, 300, near).enemy
	_copy(client, 301, near + Vector3(2.0, 0.0, 0.0))
	await _frames(10)
	var got: Array[Array] = []
	tower.health.damaged.connect(func(amount: int, info: DamageInfo) -> void: got.append([&"tower", amount, info.source, info.is_area]))
	fort.health.damaged.connect(func(amount: int, info: DamageInfo) -> void: got.append([&"fort", amount, info.source, info.is_area]))
	var jarred := [0]
	fort.jarred.connect(func(_share: float, _way: Vector3) -> void: jarred[0] += 1)
	var hp := [tower.health.hp, fort.health.hp]
	var slashes := _of_script(SWORD_HIT).filter(func(fx: Node) -> bool: return (fx as Node3D).visible).size()
	_play(client, words)
	await _frames(2)
	var slashed := _of_script(SWORD_HIT).filter(func(fx: Node) -> bool: return (fx as Node3D).visible).size() - slashes
	assert_true(got.size() == 3 and got.any(func(row: Array) -> bool: return row[0] == &"fort" and row[2] == copy) and jarred[0] == 1,
			"a player's machine has each blow, by the unit's copy, and the Fortress is jarred (%d blows, %d jarred)" % [got.size(), jarred[0]])
	assert_true(slashed == 2, "two draw a slash, the one of a stomp none (%d)" % slashed)
	assert_true(tower.health.hp == hp[0] and fort.health.hp == hp[1], "and no HP goes by it")
	var errors := ErrorCounter.new()
	OS.add_logger(errors)
	var whole: PackedByteArray = packets[0] if not packets.is_empty() else PackedByteArray()
	for length in whole.size():
		client.run.show(["blows", whole.slice(0, length)])
	OS.remove_logger(errors)
	assert_true(not whole.is_empty() and errors.count == 0, "a word cut short anywhere makes no error (%d over %d lengths)" % [errors.count, whole.size()])
	await _close_guest(client)


func test_dome() -> void:
	print("[TEST] the dome of the dark point")
	await _open(GameModeData.DARK_POINT)
	run.fortress._wave_state = &"COMBAT"
	var grunt := _unit(Vector3(4.0, 0.0, 0.0))
	_number({grunt: 300})
	await _frames(12)
	_take_told()
	_hit(run.fortress, grunt, 60)
	await _frames(12)
	var words := _take_told()
	await _close()

	var client := await _open_guest(GameModeData.DARK_POINT)
	var dome: Node = _of_script(DOME)[0]
	var before: int = (dome.get(&"_hits") as Array).size()
	_play(client, words)
	await _frames(2)
	assert_true(before == 0 and (dome.get(&"_hits") as Array).size() == 1, "the Fortress struck, its dome lights where it was hit")
	await _close_guest(client)
#endregion


#region What a tower card lays
func test_towers_only_draw() -> void:
	print("[TEST] a tower on a player's machine only draws")
	var client := await _open_guest()
	client.commander.global_position = Vector3(30.0, 0.0, 30.0)
	var stats := client.run._run_state.stat_stacks
	var arrow := await _guest_tower(client, &"arrow")
	var cannon := await _guest_tower(client, &"cannon")
	var id := 300
	for tower: Tower in [arrow, cannon]:
		for i in 3:
			_copy(client, id, tower.global_position * Vector3(1.0, 0.0, 1.0) + Vector3(4.0 + i * 0.6, 0.0, i * 0.4))
			id += 1
	await _frames(20)
	var sent := {}
	var fired := {}
	for card in TowerCards.ALL:
		for each in TowerCards.ALL:
			stats[each] = 0
		stats[card] = 1
		EventBus.reward_picked.emit(card, &"STAT", 1)
		_link.effects.clear()
		await _frames(600)
		if not _link.effects.is_empty():
			sent[card] = _link.effects.duplicate()
	assert_true(sent.is_empty(), "with each tower card in turn, nothing is asked of the server (%s)" % [sent])

	var shots := [0]
	cannon.shot_released.connect(func(_from: Vector3, _target: Node3D) -> void: shots[0] += 1)
	for each in TowerCards.ALL:
		stats[each] = 0
	await _frames(1200)
	fired["bare"] = shots[0]
	stats[TowerCards.GRAVITY] = 1
	stats[TowerCards.SMOKE] = 1
	shots[0] = 0
	await _frames(1200)
	fired["carded"] = shots[0]
	var fields := get_tree().get_nodes_in_group(&"gravity_shot").size() + get_tree().get_nodes_in_group(&"smoke_shot").size()
	assert_true(fired["bare"] >= 5 and absi(fired["carded"] - fired["bare"]) <= 1 and fields == 0,
			"with the Gravity and Smoke cards it shoots as often as without, and lays no field of its own (%s, %d)" % [fired, fields])
	await _close_guest(client)


func _fields_here() -> Array:
	var found := []
	for group: StringName in [&"laser_hole", &"gravity_shot", &"smoke_shot"]:
		found.append_array(get_tree().get_nodes_in_group(group).filter(func(node: Node) -> bool: return not node.is_queued_for_deletion()))
	return found


func test_fields() -> void:
	print("[TEST] what the server's towers lay, on a player's machine")
	await _open()
	var slot := _slot()
	run.builds.place(slot, &"cannon")
	await _frames(4)
	var tower := slot.tower
	tower.set_physics_process(false)
	_take_told()
	var from := tower.global_position + Vector3.UP * 3.0
	var to := Vector3(4.0, 0.0, 6.0)
	var hole := LaserHole.new()
	hole.setup(2.25, 30.0, 1.0, tower)
	run.waves.enemy_container.add_child(hole)
	hole.global_position = to
	var gravity := GravityShot.new()
	gravity.setup(from, to + Vector3(5.0, 0.0, 0.0), 20.0, 40.0, 1.0, 2.75, 3.0, tower)
	run.waves.enemy_container.add_child(gravity)
	var smoke := SmokeShot.new()
	smoke.setup(from, to + Vector3(0.0, 0.0, 5.0), 20.0, 1)
	run.waves.enemy_container.add_child(smoke)
	await _frames(40)
	var laid := _take_told()
	# A shell is still in the air: its place is where it comes down.
	var spots := [hole.global_position, gravity.get(&"_to"), smoke.get(&"_to")]
	var radii := [hole.radius, gravity.get(&"_radius"), smoke.get(&"_radius")]
	for thing: Node in [hole, gravity, smoke]:
		thing.queue_free()
	await _frames(4)
	var gone := _take_told()
	await _close()

	var client := await _open_guest()
	var errors := ErrorCounter.new()
	OS.add_logger(errors)
	_play(client, laid)
	await _frames(40)
	var here := _fields_here()
	var same := here.size() == 3
	for i in here.size():
		var spot: Vector3 = here[i].global_position if here[i] is LaserHole else here[i].get(&"_to")
		var radius: float = here[i].radius if here[i] is LaserHole else here[i].get(&"_radius")
		same = same and _flat(spot, spots[i]) < 0.05 and is_equal_approx(radius, radii[i])
	OS.remove_logger(errors)
	assert_true(same and errors.count == 0, "it has one of each, in the same place and as wide (%d, %d errors)" % [here.size(), errors.count])
	_play(client, gone)
	await _frames(4)
	assert_true(_fields_here().is_empty(), "and loses them with the server's")
	await _close_guest(client)


func test_solo_fields() -> void:
	print("[TEST] a run with one machine, as before")
	await _open()
	var slot := _slot()
	run.builds.place(slot, &"cannon")
	await _frames(4)
	var tower := slot.tower
	tower.set_physics_process(false)
	var at := Vector3(6.0, 0.0, 8.0)
	var burnt := _unit(at + Vector3(0.8, 0.0, 0.0))
	var pulled := _unit(at + Vector3(11.5, 0.0, 0.0))
	var smoked := _unit(at + Vector3(0.0, 0.0, 10.5))
	await _frames(4)
	var hole := LaserHole.new()
	hole.setup(1.5, 30.0, 1.0, tower)
	run.waves.enemy_container.add_child(hole)
	hole.global_position = at
	hole.tick(0.3)
	assert_true(burnt.is_laser_burn() and burnt.get_slow_factor() < 1.0, "a laser hole still burns and slows")
	var gravity := GravityShot.new()
	gravity.setup(tower.global_position, at + Vector3(10.0, 0.0, 0.0), 1000.0, 40.0, 1.0, 2.5, 3.0, tower)
	run.waves.enemy_container.add_child(gravity)
	gravity.set_physics_process(false)
	# Slowed to a crawl, so that little but the pull moves it.
	pulled.set_physics_process(true)
	pulled.apply_slow(0.95, 10.0)
	var hp := pulled.health.hp
	for i in 40:
		if not is_instance_valid(gravity) or gravity.is_queued_for_deletion():
			break
		gravity.tick(0.05)
		# As long as the step, so that the slide of one step is not cut by the next.
		await _frames(3)
	assert_true(pulled.health.hp < hp and _flat(pulled.global_position, at + Vector3(10.0, 0.0, 0.0)) < 1.45, "a gravity field still pulls and hurts (%d of %d HP, %.2f m out)" % [pulled.health.hp, hp, _flat(pulled.global_position, at + Vector3(10.0, 0.0, 0.0))])
	var smoke := SmokeShot.new()
	smoke.setup(tower.global_position, at + Vector3(0.0, 0.0, 10.0), 1000.0, 1)
	run.waves.enemy_container.add_child(smoke)
	smoke.tick(0.5)
	assert_true(smoked.get_weaken_mult() < 1.0, "smoke still weakens")
	var zapped := _unit(at + Vector3(0.0, 0.0, -4.0))
	await _frames(4)
	assert_true(zapped.add_shock(1, 3.0, 1.0) and zapped.current_state == Enums.EnemyState.STAGGER, "lightning arrows still stun")
	await _close()
#endregion
