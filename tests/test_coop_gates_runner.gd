extends Node3D
## Automated test runner for what a player of a co-op run walks through, breaks or bargains with on the dark point, first
## as the server has it, then as a player's machine shows it:
## - the gates of an elite Portal Warden and the mound of rock of an elite, to those who see them set and to those who
##   come in later or lose the line
## - the portals of a Portal Warden and the roads that are lit
## - the bargain of the Living Altar
## - the burst of a soul lamp, the tower its souls bring back, and the souls the other player carries and gives
## - the demons and the Living Altar that go into the ground, and the Dark Seals they leave

const MemorySave := preload("res://tests/memory_save.gd")
const GATE := preload("res://entities/enemy/demon/elite/demon_gate.tscn")
const MOUND := preload("res://entities/enemy/demon/elite/stone_mound.tscn")
const WARDEN := "res://entities/enemy/demon/portal_warden.tscn"
const OFFERLING := "res://entities/enemy/demon/offerling.tscn"
const ALTAR := "res://entities/enemy/demon/living_altar.tscn"
const DUST := "res://art/vfx/demon/demon_dust.gd"
const PILLAR := "res://art/vfx/abyss/abyss_fire.gd"
const SHOCK := "res://art/vfx/abyss/abyss_shock.gd"
const HUSK := "res://entities/enemy/demon/demon_husk.gd"
const MARK := "res://entities/enemy/demon/demon_mark.gd"
const CARRIED := "res://systems/darkness/carried_flame.gd"
## How late the words for one who has just come in may be played.
const LATE := 0.5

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
		count += int(error_type == ERROR_TYPE_SCRIPT)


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


func _ready() -> void:
	MemorySave.use()
	add_child(_link)
	await test_warden_gates()
	await test_walking_through()
	await test_mounds()
	await test_late_comers()
	await test_portals()
	await test_lit_roads()
	await test_altar()
	await test_lamp_burst()
	await test_tower_revival()
	await test_ally_flame()
	await test_soul_of_the_giver()
	await test_offerings()
	await test_solo_remains()
	await test_seals()
	await test_burn_without_number()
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


func _open() -> void:
	run = CoopHostRun.new()
	add_child(run)
	_told.clear()
	run.shown.connect(func(what: Array) -> void: _told.append(CoopProtocol.decode(CoopProtocol.show(0, 0.0, what))["what"]))
	run.open(77, GameModeData.DARK_POINT, CoopServer.LEVEL_EXTRAS)
	for i in 2:
		var hero := CoopHeroProxy.new()
		hero.slot = i
		hero.flags = 0
		hero.health.max_hp = 1000
		hero.health.hp = 1000
		add_child(hero)
		heroes.append(hero)
	await _frames(4)
	run._run_state.start_run()
	await _frames(4)


func _close() -> void:
	for hero in heroes:
		hero.queue_free()
	heroes.clear()
	run.queue_free()
	run = null
	await _frames(3)


func _open_guest(seat := 1) -> CoopClient:
	var client := CoopClient.new()
	client.slot = seat
	client.state = CoopClient.State.PLAYING
	client.map = GameModeData.DARK_POINT
	client.transport.free()
	client.transport = Wire.new()
	client.run = CoopGuestRun.new()
	client.run.stats = client.stats
	client.run.scenery.unit_of = func(id: int) -> Node: return client.units[id].enemy if client.units.has(id) else null
	add_child(client.run)
	client.run.open(client, seat, 77, GameModeData.DARK_POINT)
	client.commander = client.run.commander
	_link.client = client
	# For the first few frames the navigation map of a run just built may still answer with its origin, and a commander
	# put through a gate then lands there.
	await _frames(40)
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


## What the server has shown so far, and an empty list for what comes next.
func _take_told() -> Array[Array]:
	var told := _told.duplicate()
	_told.clear()
	return told


func _play(client: CoopClient, words: Array[Array]) -> void:
	for what in words:
		client.run.show(what.duplicate(true))


func _standing(words: Array[Array]) -> Array:
	var found := words.filter(func(what: Array) -> bool: return what[0] == "things_standing")
	return found[-1] if not found.is_empty() else []


## The state of the run as it comes out of the packet.
func _world() -> Dictionary:
	return CoopProtocol.decode(CoopProtocol.world(0.0, run.get_world_state(heroes)))["state"]


func _unit(path: String, at: Vector3, toughness := 50.0) -> Enemy:
	var unit := (load(path) as PackedScene).instantiate() as Enemy
	unit.position = at
	unit.wave_hp_mult = toughness
	run.waves.enemy_container.add_child(unit)
	unit.spawn_grace = false
	unit.is_in_spawn_zone = false
	unit.set_physics_process(false)
	return unit


func _copy(client: CoopClient, path: String, id: int, at: Vector3, wave := 1) -> CoopPuppet:
	var unit := (load(path) as PackedScene).instantiate() as Enemy
	unit.position = at
	unit.spawn_wave = wave
	add_child(unit)
	unit.health.restore_state(500.0, 500, 0.0)
	var puppet := CoopPuppet.new()
	puppet.setup(unit, id, _link)
	client.units[id] = puppet
	client.run.greet(unit)
	return puppet


func _lanes() -> Array:
	return get_tree().get_nodes_in_group(&"lane_curve")


func _on_lane(lane: Path3D, metres: float) -> Vector3:
	return lane.to_global(lane.curve.sample_baked(metres))


func _look() -> DemonFxLook:
	return SoulLamps.find(get_tree()).lamps()[0].fire_look


## A pair of gates across the first lane, as an elite warden sets them.
func _gate_pair(life: float) -> Array[DemonGate]:
	var lane := _lanes()[0] as Path3D
	var pair: Array[DemonGate] = []
	for offset: float in [10.0, 24.0]:
		var gate := GATE.instantiate() as DemonGate
		gate.position = _on_lane(lane, offset) * Vector3(1.0, 0.0, 1.0)
		run.waves.enemy_container.add_child(gate)
		gate.open(_on_lane(lane, offset + 0.5) - _on_lane(lane, offset - 0.5), 6.0, 0.5, life, _look())
		pair.append(gate)
	pair[0].lead_to(pair[1])
	return pair


func _mound(at: Vector3, life: float) -> StoneMound:
	var mound := MOUND.instantiate() as StoneMound
	mound.position = at
	run.waves.enemy_container.add_child(mound)
	mound.rise(life, _look())
	return mound


func _gates() -> Array:
	return get_tree().get_nodes_in_group(DemonGate.GROUP)


func _of_script(path: String) -> Array:
	return find_children("*", "", true, false).filter(func(node: Node) -> bool:
		var script := node.get_script() as Script
		return script != null and script.resource_path == path and not node.is_queued_for_deletion())


func _mounds() -> Array:
	return _of_script("res://entities/enemy/demon/elite/stone_mound.gd")


static func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


## The commander is put here and left to it for so many frames.
func _put(hero: Node3D, at: Vector3, frames: int) -> void:
	hero.global_position = at + Vector3.UP * 0.05
	hero.set(&"velocity", Vector3.ZERO)
	await _frames(frames)


## The gate of the two that leads on, and the other one.
func _near_and_far() -> Array:
	var leading := _gates().filter(func(gate: DemonGate) -> bool: return gate.leads_to != null)
	return [leading[0], (leading[0] as DemonGate).other] if leading.size() == 1 else []
#endregion


func test_warden_gates() -> void:
	print("[TEST] the gates of an elite warden")
	await _open()
	var lane := _lanes()[3] as Path3D
	var long := lane.curve.get_baked_length()
	var warden := (load(WARDEN) as PackedScene).instantiate() as PortalWarden
	warden.position = _on_lane(lane, long * 0.3)
	warden.lane_path = lane
	warden.apply_wave_scale(50.0, 1.0, 1.0, 1)
	run.waves.enemy_container.add_child(warden)
	warden.spawn_grace = false
	warden.is_in_spawn_zone = false
	warden.change_state(Enums.EnemyState.ADVANCE)
	warden.make_elite(1.5)
	warden._blow_rest_left = 99.0
	warden._done = true
	warden.elite_move().rest_left = 0.0
	heroes[0].global_position = _on_lane(lane, long * 0.3 + 6.0)
	_take_told()
	for i in 240:
		await _frames(1)
		if _gates().size() == 2 and (_gates()[0] as DemonGate).is_open():
			break
	var opened := _take_told()
	assert_true(_gates().size() == 2, "the warden tears its two gates on the server")
	warden.set_physics_process(false)
	warden.cull(&"TEST")
	await _frames(4)
	var closed := _take_told()
	await _close()

	var client := await _open_guest()
	_play(client, opened)
	await _frames(20)
	var gates := _gates()
	var pair := _near_and_far()
	assert_true(gates.size() == 2 and not pair.is_empty() and (pair[1] as DemonGate).other == pair[0] and (pair[1] as DemonGate).leads_to == null,
			"a player's machine has both, each knows the other, only the first leads on (%d gates)" % gates.size())
	_play(client, closed)
	assert_true(_gates().is_empty(), "the warden killed, both stop being gates at once")
	await _frames(6)
	var shrinking := gates.filter(func(gate: Variant) -> bool: return is_instance_valid(gate) and gate._shut > 0.0)
	await _frames(40)
	assert_true(shrinking.size() == 2 and gates.all(func(gate: Variant) -> bool: return not is_instance_valid(gate)), "they close up and are gone")
	await _close_guest(client)


func test_walking_through() -> void:
	print("[TEST] walking through a gate")
	await _open()
	var pair := _gate_pair(40.0)
	await _frames(40)
	var opened := _take_told()
	# The server: the stand-ins are where their players say, and units are taken through.
	heroes[1].global_position = pair[0].global_position
	var stood := heroes[1].global_position
	await _frames(6)
	assert_true(_flat(stood, heroes[1].global_position) < 0.01, "the server does not move a stand-in that is in a gate")
	var walker := _unit(OFFERLING, pair[0].global_position)
	await _frames(6)
	assert_true(_flat(walker.global_position, pair[1].global_position) < 3.0, "a demon that walks in comes out of the other on the server")
	walker.queue_free()
	# The gates of an elite warden are no more than 14 metres apart, and it comes out 1.5 past the other.
	_stand_in_follows(heroes[1], 15.5)
	# A second of reports from where it now is, and back.
	for i in 30:
		heroes[1].silent = 1.0 / 30.0
		heroes[1].report(_pose(heroes[1].global_position))
	_stand_in_follows(heroes[1], -15.5)
	await _close()

	var client := await _open_guest()
	_play(client, opened)
	await _frames(40)
	var hero := client.commander
	var gates := _near_and_far()
	if gates.is_empty():
		assert_true(false, "there are gates to walk through")
		await _close_guest(client)
		return
	var near := gates[0] as DemonGate
	var far := gates[1] as DemonGate
	await _put(hero, near.to_global(Vector3(0.5, 0.0, -0.3)), 3)
	var out := far.to_local(hero.global_position)
	assert_true(_flat(hero.global_position, far.global_position) < 3.0 and out.z > 0.0,
			"stepping into the first, the commander comes out of the other on the far side")
	await _frames(90)
	assert_true(_flat(hero.global_position, far.global_position) < 3.0, "and stays there")
	await _put(hero, far.to_global(Vector3(0.0, 0.0, 0.3)), 3)
	assert_true(_flat(hero.global_position, near.global_position) < 3.0, "and goes back through the other, a second later")
	await _frames(70)

	var holder := Node.new()
	add_child(holder)
	var was_taken: bool = hero.call(&"grab", holder)
	await _put(hero, near.global_position, 6)
	assert_true(was_taken and _flat(hero.global_position, near.global_position) < 0.5, "a commander that is held is left where it is")
	hero.call(&"release_grab")
	holder.queue_free()
	await _put(hero, near.global_position + Vector3(20.0, 0.0, 0.0), 70)
	hero.set(&"is_dead", true)
	await _put(hero, near.global_position, 6)
	assert_true(_flat(hero.global_position, near.global_position) < 0.5, "so is one that has fallen")
	hero.set(&"is_dead", false)

	var copy := _copy(client, OFFERLING, 300, near.global_position)
	await _put(hero, near.global_position + Vector3(20.0, 0.0, 0.0), 10)
	assert_true(_flat(copy.enemy.global_position, near.global_position) < 0.5, "a copy of a unit in a gate is not moved by it")
	await _close_guest(client)


## A stand-in whose player has jumped so far: reports 30 times a second.
func _stand_in_follows(hero: CoopHeroProxy, far: float) -> void:
	var from := hero.global_position
	hero.report(_pose(from))
	var strayed := hero.strayed
	var way: Array[float] = []
	var to := from + Vector3(far, 0.0, 0.0)
	for i in 4:
		hero.silent = 1.0 / 30.0
		hero.report(_pose(to))
		way.append(hero.global_position.distance_to(to))
	var never_back := way.size() == 4 and way[0] >= way[1] and way[1] >= way[2] and way[2] >= way[3]
	assert_true(way[1] < 0.1 and never_back and hero.strayed == strayed, "the stand-in is there in two reports after a jump of %.1f m (%s)" % [far, way])


func _pose(at: Vector3) -> Dictionary:
	return {"pos": at, "velocity": Vector3.ZERO, "yaw": 0.0, "clip": 0, "phase": 0.0, "aim": Vector3.ZERO, "lift": Vector3.ZERO,
			"weapon": 0, "flags": 0, "max_hp": 1000, "hp": 1000}


func test_mounds() -> void:
	print("[TEST] the mound of rock of an elite")
	await _open()
	var mound := _mound(Vector3(12.0, 0.0, 0.0), 20.0)
	await _frames(20)
	var raised := _take_told()
	mound.shatter()
	await _frames(4)
	var burst := _take_told()
	_mound(Vector3(-12.0, 0.0, 0.0), 0.3)
	await _frames(6)
	var brief := _take_told()
	await _frames(60)
	var over := _take_told()
	await _close()

	var client := await _open_guest()
	_play(client, raised)
	await _frames(20)
	assert_true(_mounds().size() == 1, "a player's machine has the mound")
	var dust := _of_script(DUST).size()
	_play(client, burst)
	await _frames(1)
	assert_true(_mounds().is_empty() and _of_script(DUST).size() == dust + 1, "rammed, it bursts once into dust")
	await _frames(90)
	dust = _of_script(DUST).size()
	_play(client, brief)
	await _frames(40)
	_play(client, over)
	await _frames(20)
	assert_true(_mounds().is_empty() and _of_script(DUST).size() == dust, "one whose time is up sinks without dust")
	await _close_guest(client)


func test_late_comers() -> void:
	print("[TEST] what stands, for one who comes in later")
	await _open()
	var pair := _gate_pair(40.0)
	_mound(Vector3(12.0, 0.0, 0.0), 40.0)
	await _frames(90)
	var at_first := _take_told()
	run.scenery.tell_anew()
	await _frames(3)
	var anew := _standing(_take_told())
	var ages := [pair[0].get(&"_age")]
	for gate in pair:
		gate.shut()
	await _frames(40)
	run.scenery.tell_anew()
	await _frames(3)
	var later := _take_told()
	var without := _standing(later)
	await _close()
	assert_true(not anew.is_empty() and not without.is_empty(), "what stands is told again, in one word")
	if anew.is_empty() or without.is_empty():
		return

	var client := await _open_guest()
	client.run.show(anew.duplicate(true))
	var gates := _near_and_far()
	var mounds := _mounds()
	assert_true(_gates().size() == 2 and not gates.is_empty() and mounds.size() == 1 and (mounds[0] as StoneMound).collision_layer != 0,
			"one who comes in has the gates, which lead, and the mound, which stands in the way")
	if not gates.is_empty():
		var near := gates[0] as DemonGate
		assert_true(absf(near.get(&"_age") - ages[0]) < 0.2, "they have stood as long as the server's (%.2f to %.2f)" % [near.get(&"_age"), ages[0]])
		await _put(client.commander, near.global_position, 4)
		assert_true(_flat(client.commander.global_position, (gates[1] as DemonGate).global_position) < 3.0, "and can be walked through")

	# The same words again, for one who has had them all along.
	var age: float = _gates()[0].get(&"_age") if not _gates().is_empty() else 0.0
	var count := find_children("*", "", true, false).size()
	client.run.show(anew.duplicate(true))
	assert_true(find_children("*", "", true, false).size() == count and _gates().size() == 2 and _gates()[0].get(&"_age") >= age,
			"who has them already keeps them, no younger")

	# The line was lost while the gates shut.
	var old_spot: Vector3 = (_gates()[0] as Node3D).global_position
	client.run.show(without.duplicate(true))
	await _frames(70)
	await _put(client.commander, old_spot, 6)
	assert_true(_gates().is_empty() and _mounds().size() == 1 and _flat(client.commander.global_position, old_spot) < 0.5,
			"gates that shut while the line was lost are gone, and move nobody")
	await _close_guest(client)

	client = await _open_guest()
	client._run_event({"kind": CoopProtocol.Kind.SHOW, "what": anew.duplicate(true)}, LATE)
	assert_true(_gates().size() == 2 and _mounds().size() == 1 and absf(_gates()[0].get(&"_age") - ages[0] - LATE) < 0.2,
			"the word that comes late is not dropped, and the time it took counts")
	await _close_guest(client)

	client = await _open_guest()
	_play(client, at_first)
	await _frames(20)
	count = find_children("*", "", true, false).size()
	client.run.show(anew.duplicate(true))
	assert_true(find_children("*", "", true, false).size() == count, "who saw them set gets no second set")
	await _close_guest(client)


func test_portals() -> void:
	print("[TEST] the portals of a warden")
	await _open()
	var lane := _lanes()[0] as Path3D
	var at := _on_lane(lane, 12.0)
	var rules := DemonRules.find(get_tree())
	rules.open_portal(lane, at, 1)
	await _frames(40)
	var with_it := _world()
	EventBus.wave_cleared.emit(2)
	await _frames(40)
	var without := _world()
	var lane_name := lane.name
	await _close()
	var field: Dictionary = with_it["field"]
	print("  [INFO] \"portals\" adds %d bytes to a world state with one portal, %d with none" % [
			var_to_bytes({"portals": field.get("portals", [])}).size(), var_to_bytes({"portals": []}).size()])

	var client := await _open_guest()
	var heard := [0]
	var hear := func(_a: Variant = null, _b: Variant = null, _c: Variant = null) -> void: heard[0] += 1
	EventBus.alert_requested.connect(hear)
	EventBus.sfx_requested.connect(hear)
	client.run.follow(with_it.duplicate(true))
	var found := get_tree().get_nodes_in_group(DemonPortal.GROUP)
	var portal := found[0] as DemonPortal if found.size() == 1 else null
	assert_true(portal != null and portal.lane.name == lane_name and portal.wave == 2 and _flat(portal.global_position, at) < 0.1
			and portal.get(&"_age") >= DemonPortal.OPEN_TIME, "a player's machine has the portal, on its road, wide open")
	assert_true(heard[0] == 0, "with no word or sound of its own")
	client.run.follow(with_it.duplicate(true))
	client.run.follow(with_it.duplicate(true))
	assert_true(get_tree().get_nodes_in_group(DemonPortal.GROUP).size() == 1, "told again and again, it is one")
	client.run.follow(without.duplicate(true))
	var gone := get_tree().get_nodes_in_group(DemonPortal.GROUP).is_empty()
	await _frames(40)
	assert_true(gone and _of_script("res://systems/demon/demon_portal.gd").is_empty(), "it closes once the wave is over")
	EventBus.alert_requested.disconnect(hear)
	EventBus.sfx_requested.disconnect(hear)
	await _close_guest(client)


#region Lit roads
func _guides() -> Array:
	return find_children("Guide", "LaneGuide", true, false)


func _guide_of(zone: StringName) -> LaneGuide:
	return _guides().filter(func(guide: LaneGuide) -> bool: return guide.lane == zone)[0]


func _lit() -> Array[String]:
	var lit: Array[String] = []
	for guide: LaneGuide in _guides():
		if guide.is_lit():
			lit.append(String(guide.lane))
	lit.sort()
	return lit


## All of them burning through, nothing running and nothing to be heard.
func _burn_quietly() -> bool:
	return _guides().filter(func(guide: LaneGuide) -> bool: return guide.is_lit()).all(func(guide: LaneGuide) -> bool:
		return guide.get(&"_front") >= guide._end() and not guide.get(&"_running") and guide.get(&"_voices").all(
				func(voice: AudioStreamPlayer3D) -> bool: return not voice.playing))


## A unit of wave 2 comes in by a road, as the server has it.
func _come_in(guide: LaneGuide) -> Enemy:
	var unit := _unit(OFFERLING, (guide.get_parent() as Path3D).to_global((guide.get_parent() as Path3D).curve.sample_baked(2.0)))
	unit.lane_path = guide.get_parent()
	unit.spawn_wave = 2
	EventBus.enemy_spawned.emit(unit)
	return unit


func test_lit_roads() -> void:
	print("[TEST] the roads that are lit")
	await _open()
	var dark := _world()
	var own := run.waves.get_wave_zones(2).map(func(zone: Node) -> StringName: return zone.name)
	# One of a portal, off the roads of the wave, which is dead by the time somebody comes.
	var other: StringName = _guides().filter(func(guide: LaneGuide) -> bool: return not own.has(guide.lane))[0].lane
	var living := _come_in(_guide_of(own[0]))
	_come_in(_guide_of(other)).queue_free()
	await _frames(90)
	var lit := _world()
	var there := _lit()
	var spot := living.global_position
	EventBus.wave_cleared.emit(2)
	await _frames(4)
	var over := _world()
	await _close()
	var field: Dictionary = lit["field"]
	print("  [INFO] \"lit\" adds %d bytes to a world state with %d roads lit, %d with none" % [
			var_to_bytes({"lit": field.get("lit", {})}).size(), there.size(), var_to_bytes({"lit": {}}).size()])
	assert_true(there.size() == 2, "two roads burn on the server (%s)" % [there])

	for greeted_first: bool in [true, false]:
		var order := "greeted before the state" if greeted_first else "greeted after the state"
		var client := await _open_guest()
		if greeted_first:
			_copy(client, OFFERLING, 300, spot, 2)
		client.run.follow(lit.duplicate(true))
		if not greeted_first:
			_copy(client, OFFERLING, 300, spot, 2)
		assert_true(_lit() == there and _burn_quietly(), "one who comes in sees the same roads lit, all at once and without a sound, %s (%s)" % [order, _lit()])
		await _frames(10)
		assert_true(_burn_quietly(), "and none is heard after")
		EventBus.wave_cleared.emit(2)
		client.run.follow(over.duplicate(true))
		client.run.follow(over.duplicate(true))
		assert_true(_lit().is_empty(), "they go out with the wave and stay out")
		await _close_guest(client)

	var client := await _open_guest()
	client.run.follow(lit.duplicate(true))
	var were := _lit()
	client.run.lay_table_again()
	client.run.follow(over.duplicate(true))
	assert_true(were == there and _lit().is_empty(), "back after a lost line, a road of a wave that is over is dark")
	await _close_guest(client)

	client = await _open_guest()
	client.run.follow(dark.duplicate(true))
	client.run.follow(lit.duplicate(true))
	var guide := _guide_of(own[0])
	var front: float = guide.get(&"_front")
	assert_true(guide.is_lit() and guide.get(&"_running") and front < guide._end(), "for one in the fight the fire runs down the road")
	await _frames(45)
	var later: float = guide.get(&"_front")
	assert_true(later > front and guide.get(&"_voices").any(func(voice: AudioStreamPlayer3D) -> bool: return voice.playing), "with its sounds")
	_copy(client, OFFERLING, 301, spot, 2)
	assert_true(guide.get(&"_front") >= later, "and does not start over as the units come out")
	await _close_guest(client)
#endregion


#region The Living Altar
func _bonus(hero: Node) -> float:
	return hero.call(&"get_weapon_dealt_bonus")


func _strike(foe: CoopPuppet, hero: Node3D) -> void:
	foe.enemy.take_damage(DamageInfo.outgoing(50.0, 1.0 + _bonus(hero), Enums.DamageType.PHYSICAL, hero))


func _press(altar: LivingAltar) -> void:
	var press := InputEventAction.new()
	press.action = &"interact"
	press.pressed = true
	altar._unhandled_input(press)


func test_altar() -> void:
	print("[TEST] the bargain of the Living Altar")
	await _open()
	var state := _world()
	await _close()

	var client := await _open_guest()
	var hero := client.commander
	var health: HealthComponent = hero.get(&"health")
	var spot := hero.global_position + Vector3(1.0, 0.0, 0.0)
	var copy := _copy(client, ALTAR, 301, spot)
	var altar := copy.enemy as LivingAltar
	await _frames(4)
	assert_true(altar._prompt.visible and not altar._prompt.text.is_empty(), "the offer is written over the altar for one in reach")
	await _put(hero, spot + Vector3(30.0, 0.0, 0.0), 4)
	assert_true(not altar._prompt.visible, "and not for one far off")
	await _put(hero, spot - Vector3(1.0, 0.0, 0.0), 4)
	var foe := _copy(client, OFFERLING, 302, spot + Vector3(0.0, 0.0, 30.0))
	var wire := client.transport as Wire
	wire.sent.clear()
	_strike(foe, hero)
	var whole := health.hp
	_press(altar)
	var paid := health.hp
	await _frames(2)
	assert_true(paid < whole and is_equal_approx(_bonus(hero), 0.3) and not altar._prompt.visible, "the key pays in blood, once, and the offer is gone")
	assert_true(not altar.bargain(), "the same player gets no second bargain")
	client.run.follow(state.duplicate(true))
	_strike(foe, hero)
	await _frames(60)
	client.run.follow(state.duplicate(true))
	assert_true(health.hp == paid, "what was paid stays paid through the server's words")
	var rules := DemonRules.find(get_tree())
	rules._bargain_left = 0.3
	await _frames(30)
	assert_true(is_zero_approx(_bonus(hero)), "the strength runs out")
	_strike(foe, hero)
	var blows := wire.sent.duplicate()
	var broken := _copy(client, ALTAR, 303, hero.global_position + Vector3(1.0, 0.0, 0.0))
	await _frames(4)
	var stood: bool = (broken.enemy as LivingAltar)._prompt.visible
	broken.die(&"ALTAR_GONE", false, false)
	await _frames(2)
	assert_true(stood and (not is_instance_valid(broken.enemy) or not (broken.enemy as LivingAltar)._prompt.visible), "a broken altar offers nothing")
	await _close_guest(client)

	client = await _open_guest(2)
	var second := _copy(client, ALTAR, 301, client.commander.global_position + Vector3(1.0, 0.0, 0.0)).enemy as LivingAltar
	await _frames(4)
	assert_true(second.bargain() and not second.bargain(), "the other player still gets one, and only one")
	await _close_guest(client)

	await _blows_at_server(blows)
	await _stand_in_at_altar()


## The blows a player sent before, with and after the bargain, as the server takes them.
func _blows_at_server(blows: Array) -> void:
	await _open()
	var server := CoopServer.new()
	server.run = run
	var lost: Array[int] = []
	var mults: Array[float] = []
	for bytes: PackedByteArray in blows:
		var packet := CoopProtocol.decode(bytes)
		if packet.get("kind") != CoopProtocol.Kind.HIT:
			continue
		var unit := _unit(OFFERLING, Vector3(5.0, 0.0, 0.0), 80.0)
		await _frames(12)
		if unit.health.shell > 0:
			unit.health.break_shell()
		heroes[0].global_position = Vector3(5.0, 0.0, 1.0)
		var id := server._adopt(unit)
		packet["id"] = id
		packet["from"] = heroes[0].global_position
		server.now += 5.0
		packet["struck_at"] = server.now
		var hp := unit.health.hp
		server._take_hit(heroes[0], packet)
		lost.append(hp - unit.health.hp)
		mults.append(packet["dealt_mult"])
		unit.queue_free()
		server._units.clear()
	assert_true(mults.size() == 3 and is_equal_approx(mults[0], 1.0) and is_equal_approx(mults[1], 1.3) and is_equal_approx(mults[2], 1.0)
			and lost[1] > lost[0] and lost[2] == lost[0], "the server takes the bargain's blow for more (%s, %s HP)" % [mults, lost])
	server.run = null
	server.free()
	await _close()


func _stand_in_at_altar() -> void:
	var errors := ErrorCounter.new()
	OS.add_logger(errors)
	await _open()
	var altar := DemonRules.find(get_tree()).raise_living_altar(5) as LivingAltar
	await _frames(4)
	heroes[0].global_position = altar.global_position + Vector3(1.0, 0.0, 0.0)
	heroes[1].global_position = altar.global_position + Vector3(30.0, 0.0, 0.0)
	await _frames(10)
	var hp := heroes[0].health.hp
	_press(altar)
	assert_true(altar != null and not altar._prompt.visible and heroes[0].health.hp == hp and errors.count == 0,
			"the server writes no offer for a stand-in beside it (%d script errors)" % errors.count)
	OS.remove_logger(errors)
	await _close()
#endregion


#region What goes up in fire or into the ground
func _shown(path: String) -> Array:
	return _of_script(path).filter(func(node: Node) -> bool: return (node as Node3D).is_visible_in_tree())


## The numbers the server would have given these units.
func _number(numbers: Dictionary) -> void:
	run.scenery.id_of = func(node: Node) -> int: return numbers.get(node, 0)


func _model_of(puppet: CoopPuppet) -> Node3D:
	return puppet.enemy.get_node(^"Model") as Node3D


func _marks_at(at: Vector3) -> Array:
	return _of_script(MARK).filter(func(mark: Node) -> bool: return _flat((mark as Node3D).global_position, at) < 0.5)


func _free_slot() -> Slot:
	return get_tree().get_nodes_in_group(&"slot").filter(func(each: Slot) -> bool: return each.is_free())[0]


func _slot_of(id: StringName) -> Slot:
	return get_tree().get_nodes_in_group(&"slot").filter(func(each: Slot) -> bool: return each.slot_id == id)[0]


func test_lamp_burst() -> void:
	print("[TEST] the burst of a soul lamp")
	await _open()
	var lamps := SoulLamps.find(get_tree())
	var lamp := lamps.lamps()[0]
	lamp.add_fire(lamps.data.lamp_most)
	await _frames(40)
	var spot := lamp.global_position + Vector3(3.0, 0.0, 0.0)
	var unit := _unit(OFFERLING, spot, 80.0)
	_number({unit: 300})
	await _frames(20)
	var burning := _world()
	heroes[0].global_position = lamp.global_position
	heroes[1].global_position = lamp.global_position + Vector3(40.0, 0.0, 40.0)
	_take_told()
	lamps.burst_for(heroes[0], 0)
	await _frames(40)
	var words := _take_told()
	var out := _world()
	assert_true(unit.burn_timer > 0.0 and unit.burn_source == heroes[0] and lamp.fuel == 0.0, "the server burns what stood in the light, as before")
	await _close()

	var client := await _open_guest()
	client.run.follow(burning.duplicate(true))
	await _frames(40)
	var copy := _copy(client, OFFERLING, 300, spot)
	client.run.follow(out.duplicate(true))
	await _frames(150)
	var pillars := _shown(PILLAR).size()
	_play(client, words)
	var rose := _shown(PILLAR).size() - pillars
	var reaches := _shown(SHOCK).map(func(shock: Node) -> float: return shock.get(&"_reach"))
	var most: float = SoulLamps.find(get_tree()).data.lamp_light
	assert_true(rose == 2, "one pillar of fire over each lamp of the pair (%d)" % rose)
	assert_true(not reaches.is_empty() and absf(reaches.max() - most) < 0.1,
			"its wave runs as far as the fire it spent, though the lamps are out already (%s of %.1f m)" % [reaches, most])
	assert_true(copy.enemy.get_node_or_null(^"SoulBurn") != null, "the copy of what burns wears the blue fire")
	await _frames(int((SoulLamps.find(get_tree()).data.burst_burn_seconds + 0.5) * 60.0))
	assert_true(copy.enemy.get_node_or_null(^"SoulBurn") == null, "and loses it when the burn is over")
	_play(client, words)
	var lit_again := copy.enemy.get_node_or_null(^"SoulBurn") != null
	# A body that stays on the ground for a while: the copy does not say that it died.
	copy.enemy.is_dead = true
	await _frames(30)
	assert_true(lit_again and copy.enemy.get_node_or_null(^"SoulBurn") == null, "or within half a second of its death")
	await _close_guest(client)


func test_tower_revival() -> void:
	print("[TEST] a tower the souls bring back")
	await _open()
	var lamps := SoulLamps.find(get_tree())
	var slot := _free_slot()
	var id := slot.slot_id
	run.builds.place(slot, &"arrow")
	slot.ruin()
	await _frames(3)
	lamps._loads[1] = lamps.data.revive_souls
	heroes[0].global_position = Vector3(40.0, 0.0, 40.0)
	heroes[1].global_position = slot.anchor.global_position
	_take_told()
	for i in 900:
		await _frames(1)
		if slot.state == Enums.SlotState.OCCUPIED:
			break
	await _frames(5)
	var words := _take_told()
	assert_true(slot.state == Enums.SlotState.OCCUPIED, "the server stands the tower up")
	await _close()

	var client := await _open_guest()
	var builds := get_tree().get_first_node_in_group(&"build_service") as BuildService
	builds.follow(id, &"arrow", 1, 50)
	builds.follow(id, &"arrow", 0, 0)
	await _frames(3)
	var pillars := _shown(PILLAR).size()
	_play(client, words)
	builds.follow(id, &"arrow", 1, 40)
	builds.follow(id, &"arrow", 1, 40)
	var rose := _shown(PILLAR).size() - pillars
	assert_true(rose == 1 and _slot_of(id).state == Enums.SlotState.OCCUPIED, "one pillar of fire, once, however often it is said to stand (%d)" % rose)
	await _close_guest(client)


func test_ally_flame() -> void:
	print("[TEST] the souls the other player carries")
	var client := await _open_guest()
	var lamps := SoulLamps.find(get_tree())
	var ally := CoopAlly.new()
	add_child(ally)
	ally.setup(0, "P0")
	var at := client.commander.global_position + Vector3(6.0, 0.0, 0.0)
	ally.global_position = at
	var say := func(loads: Dictionary) -> void:
		lamps.follow({"fuel": [], "loads": loads, "souls": {}, "spots": PackedVector2Array()}, 1)
		# Long enough for a flame to grow, or to shrink away.
		await _frames(60)
	var beside := func(who: Node3D) -> bool:
		var flames := _shown(CARRIED)
		return flames.size() == 1 and _flat(flames[0].global_position, who.global_position) < 1.5
	await say.call({0: 3, 1: 0})
	var flames := _shown(CARRIED)
	assert_true(beside.call(ally) and (flames[0].global_position - ally.global_position).dot(ally.model_facing()) < 0.0,
			"a flame floats behind the shoulder of one who carries souls, and none behind one's own (%d)" % flames.size())
	ally.global_position = at + Vector3(0.0, 0.0, 9.0)
	await _frames(60)
	assert_true(beside.call(ally), "and goes with them")
	await say.call({0: 0, 1: 0})
	assert_true(_shown(CARRIED).is_empty(), "it is gone with the last soul given")
	await say.call({0: 3, 1: 0})
	ally.is_dead = true
	await _frames(3)
	var when_down := _shown(CARRIED).size()
	ally.is_dead = false
	await _frames(3)
	ally.visible = false
	await _frames(3)
	var when_hidden := _shown(CARRIED).size()
	ally.visible = true
	await _frames(3)
	var back := _shown(CARRIED).size()
	assert_true(when_down == 0 and when_hidden == 0 and back == 1, "and while they are down or away (%d, %d, %d)" % [when_down, when_hidden, back])
	ally.queue_free()
	await _frames(3)
	assert_true(_shown(CARRIED).is_empty(), "and when they have left")
	await say.call({0: 2, 1: 4})
	assert_true(beside.call(client.commander), "one's own flame is still behind one's own shoulder, and nobody else's")
	lamps._reset()
	await _frames(30)
	assert_true(_shown(CARRIED).is_empty(), "a new run starts with none")
	await _close_guest(client)


func test_soul_of_the_giver() -> void:
	print("[TEST] where a soul flies from")
	await _open()
	var lamps := SoulLamps.find(get_tree())
	var lamp := lamps.lamps()[0]
	heroes[0].global_position = lamp.global_position + Vector3(30.0, 0.0, 30.0)
	heroes[1].global_position = lamp.global_position + Vector3(1.0, 0.0, 0.0)
	await _frames(10)
	_take_told()
	lamps._loads[1] = 1
	await _frames(6)
	var wisp := CoopScenery.ECHOED.keys().find(&"soul_wisp")
	var flew := _take_told().filter(func(what: Array) -> bool: return what[0] == "fx" and what[1] == wisp)
	var off: float = _flat(flew[0][3][1], heroes[1].global_position) if not flew.is_empty() else INF
	assert_true(off < 2.0, "from beside the player who gives it, not from another (%.1f m off)" % off)
	await _close()


func test_offerings() -> void:
	print("[TEST] what goes into the ground at an altar")
	await _open()
	var rules := DemonRules.find(get_tree())
	var stone := get_tree().get_first_node_in_group(DemonAltar.GROUP) as DemonAltar
	var stone_spot := stone.global_position + Vector3(0.5, 0.0, 0.0)
	var giver := _unit(OFFERLING, stone_spot) as Offerling
	_number({giver: 300})
	await _frames(4)
	_take_told()
	giver._altar = stone
	giver._on_cast_done()
	await _frames(3)
	var given := _take_told()
	var altar := rules.raise_living_altar(5) as LivingAltar
	var spot := altar.global_position
	await _frames(6)
	var grown := _take_told()
	var victim := _unit(OFFERLING, spot + Vector3(0.6, 0.0, 0.0))
	_number({altar: 301, victim: 302})
	await _frames(6)
	var taken := _take_told()
	rules._drop_living_altar()
	await _frames(6)
	var over := _take_told()
	await _close()

	var client := await _open_guest()
	var copy := _copy(client, OFFERLING, 300, stone_spot)
	var living := _copy(client, ALTAR, 301, spot)
	var second := _copy(client, OFFERLING, 302, spot + Vector3(0.6, 0.0, 0.0))
	await _frames(10)
	_play(client, grown)
	await _frames(2)
	assert_true(_marks_at(spot).size() == 1, "a Living Altar that has just grown has one ring of runes (%d)" % _marks_at(spot).size())

	var husks := _of_script(HUSK).size()
	copy.enemy.in_dark = false
	_play(client, given)
	assert_true(_of_script(HUSK).size() == husks + 1 and not _model_of(copy).visible, "a demon that gives itself to a fixed altar breaks up into it")

	husks = _of_script(HUSK).size()
	second.enemy.in_dark = false
	var runes: Variant = (living.enemy as LivingAltar)._runes
	_play(client, taken)
	assert_true(_of_script(HUSK).size() == husks + 1 and not _model_of(second).visible and runes._flare_left > 0.0,
			"one the Living Altar takes breaks up into it, and its runes light")
	second.die(&"OTHER", false, false)
	await _frames(60)

	husks = _of_script(HUSK).size()
	var dust := _of_script(DUST).size()
	living.enemy.in_dark = false
	_play(client, over)
	var sank := _of_script(HUSK).size() - husks
	var hidden := not _model_of(living).visible
	living.die(&"ALTAR_GONE", false, false)
	await _frames(2)
	var smoked := _of_script(DUST).size() - dust
	assert_true(sank == 1 and hidden, "at the end of the wave its picture goes into the ground (%d)" % sank)
	assert_true(smoked == 1, "with its smoke once (%d)" % smoked)
	await _close_guest(client)


func test_solo_remains() -> void:
	print("[TEST] a run alone, as before")
	var altar := (load(ALTAR) as PackedScene).instantiate() as LivingAltar
	altar.position = Vector3(5.0, 0.0, 5.0)
	add_child(altar)
	var units: Array[Offerling] = []
	for i in 2:
		var unit := (load(OFFERLING) as PackedScene).instantiate() as Offerling
		unit.position = Vector3(6.0 + i, 0.0, 5.0)
		add_child(unit)
		unit.set_physics_process(false)
		units.append(unit)
	altar.set_physics_process(false)
	await _frames(4)
	var husks := _of_script(HUSK).size()
	units[0]._altar = altar
	units[0].in_dark = false
	units[0]._show_offered()
	var offered := _of_script(HUSK).size() - husks
	units[1].in_dark = false
	altar._show_taken(units[1])
	var taken := _of_script(HUSK).size() - husks - offered
	altar.cull(&"ALTAR_GONE")
	var gone := _of_script(HUSK).size() - husks - offered - taken
	assert_true(not CoopMode.is_on() and offered == 1 and taken == 1 and gone == 1,
			"one picture for each that goes into the ground (%d, %d, %d)" % [offered, taken, gone])
	for unit in units:
		unit.queue_free()
	await _frames(3)


func test_seals() -> void:
	print("[TEST] the Dark Seals of one who comes in")
	await _open()
	var rules := DemonRules.find(get_tree())
	for i in 3:
		rules.add_seal()
	var first := _world()
	rules.add_seal()
	var second := _world()
	await _close()

	var client := await _open_guest()
	var heard: Array[int] = []
	var hear := func(count: int, _per_surge: int) -> void: heard.append(count)
	EventBus.dark_seals_changed.connect(hear)
	client.run.follow(first.duplicate(true))
	assert_true(DemonRules.find(get_tree()).seals == 3 and heard == [3], "one who comes in reads the count (%s)" % [heard])
	client.run.follow(second.duplicate(true))
	assert_true(heard == [3], "who is in the fight hears of each seal as it falls, not again from the state")
	client.run.lay_table_again()
	client.run.follow(second.duplicate(true))
	assert_true(heard == [3, 4], "after a lost line the count is read anew (%s)" % [heard])
	EventBus.dark_seals_changed.disconnect(hear)
	await _close_guest(client)


func test_burn_without_number() -> void:
	print("[TEST] a burst that finds a unit with no number yet")
	await _open()
	var lamp := SoulLamps.find(get_tree()).lamps()[0]
	var fresh := _unit(OFFERLING, lamp.global_position + Vector3(3.0, 0.0, 0.0))
	var known := _unit(OFFERLING, lamp.global_position + Vector3(5.0, 0.0, 0.0))
	_number({known: 300})
	await _frames(4)
	var word := CoopScenery.ECHOED.keys().find(&"soul_burn")
	var burns := func(words: Array[Array]) -> Array:
		return words.filter(func(what: Array) -> bool: return what[0] == "fx" and what[1] == word)
	_take_told()
	SoulBurn.set_on(fresh, 2.0)
	await _frames(3)
	var said: Array = burns.call(_take_told())
	assert_true(said.is_empty() and fresh.get_node_or_null(^"SoulBurn") != null,
			"nothing is sent of it, and it burns on the server as before (%d words)" % said.size())
	SoulBurn.set_on(known, 2.0)
	await _frames(3)
	said = burns.call(_take_told())
	assert_true(said.size() == 1, "one with a number is still told (%d)" % said.size())
	await _close()
#endregion
