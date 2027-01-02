extends Node3D
## Automated test runner for what the players of a co-op run see of a boss, with the server's boss and a player's copy of it
## in one process and the packets passed by hand:
## - every move of the Inferno's bosses on the ground, and of Viem Long, is played over on the copy: it goes the same way as
##   on the server, hurts and holds nobody there, and no effect of it is told twice
## - a cut stops it there too, and somebody who comes late does not see half a move
## - the dragons and the other bosses of the dark point move there as they are told to by a call
## - their traps, hands, chains, orbs and seals stand there, and go off only when the server says so
## - what the bosses of the cave set up about them is there: marks, falling rock, walls of light, shells, crystals
## - a boss can hold a player, who tears free by the sword, slips out when the word got lost, and is let go of

const UNITS := "res://levels/inferno/bosses/units/%s.tscn"
const DEMONS := "res://entities/enemy/demon/boss/%s/%s.tscn"
const MOVES: Dictionary[String, Array] = {
	"thiet_quyen": [&"nen_thanh", &"de_bua", &"dong_dinh", &"quyen_trang", &"tom_thieu"],
	"vac_lua": [&"nen", &"nap_lo", &"nung_dat", &"no_lo"],
	"hoa_son": [&"quat_tay", &"gia_dat", &"phun_trao", &"ngoi_no"],
	"tan_ky": [&"quet_co", &"dam_co", &"goi_loc", &"co_tan", &"nhay_bo"],
	"xich_kiem": [&"chem_kiem", &"bo_kiem", &"dam_dat", &"cam_kiem"],
}
const DRAGON_ACTS: Array[StringName] = [&"touch_down", &"claw", &"bite", &"roar", &"breath", &"roar_up", &"air_laser", &"swoop", &"burn_gate",
	&"shoot_gate", &"crash_down", &"claws", &"laser", &"rake"]
const STEP := 1.0 / 30.0
## Ticks between two words of the server, and before one of them is seen.
const WORD_EVERY := 2

var passes := 0
var fails := 0
var told: Array[Array] = []
var there: Server
var here: CoopScenery
var hero: CoopHeroProxy
var victim: Victim
var holder: Node3D
var _units: Dictionary[int, Enemy] = {}


func _ready() -> void:
	there = Server.new()
	there.relay = CoopRelay.new()
	there.id_of = func(unit: Node) -> int: return 1 if _units.get(-1) == unit else 0
	add_child(there)
	there.watch()
	there.shown.connect(func(what: Array) -> void: told.append(bytes_to_var(var_to_bytes(what))))
	here = CoopScenery.new()
	holder = Node3D.new()
	add_child(holder)
	here.holder = holder
	here.unit_of = func(id: int) -> Node: return _units.get(id)
	here.hero_of = func(_slot: int) -> Node3D: return victim
	add_child(here)
	hero = CoopHeroProxy.new()
	hero.flags = 0
	hero.health.max_hp = 100000
	hero.health.hp = 100000
	add_child(hero)
	victim = Victim.new()
	add_child(victim)
	test_grip()
	await test_held_here()
	await test_inferno()
	await test_viem_long()
	await test_dark_point_bodies()
	await test_dark_point_things()
	await test_late_player()
	await test_cave()
	await test_centipede()
	await test_centipede_shows()
	await test_burning_ground_there()
	await test_breaths_there()
	await test_shadow_stream_there()
	await test_eclipse_there()
	await test_chained_and_brood_there()
	await test_cut_charge_there()
	await test_effects_alone()
	await test_chained_calls_there()
	await test_self_running_there()
	await test_duelist_eggs_and_stakes_there()
	test_voices_and_camera_there()
	_as(CoopMode.Role.NONE)
	print("TEST SUMMARY: %d PASSED, %d FAILED" % [passes, fails])
	there.relay.free()
	get_tree().quit(0 if fails == 0 else 1)


func assert_true(cond: bool, test_name: String) -> void:
	if cond:
		passes += 1
		print("  [PASS] %s" % test_name)
	else:
		fails += 1
		printerr("  [FAIL] %s" % test_name)


class Server extends CoopScenery:
	func meet(node: Node) -> void:
		_on_node_added(node)


## The commander on a player's machine, who is to suffer nothing by a copy.
class Victim extends CharacterBody3D:
	var is_dead := false
	var is_dodging := false
	var health := HealthComponent.new()
	var hurts := 0
	var by: Node
	var flung := Vector3.ZERO
	var refuses := false
	var pinned_by: Node3D
	var skill_runner: Node

	func _init() -> void:
		add_child(health)

	func take_damage(_info: Variant) -> void:
		hurts += 1

	func grab(who: Node) -> bool:
		if refuses:
			return false
		by = who
		return true

	func is_grabbed() -> bool:
		return by != null

	func release_grab(fling := Vector3.ZERO) -> void:
		by = null
		flung = fling

	func snare(who: Node3D) -> bool:
		pinned_by = who
		return true


## The line of the player's machine.
class Line extends Node:
	var scenery: CoopScenery
	var asked: Array[int] = []

	func node_of(word: Variant) -> Node:
		var node: Variant = scenery.unpack(word)
		return node if node is Node else null

	func ask(what: int, _number: float, _text: Variant, _other: Variant) -> void:
		asked.append(what)


#region Helpers
var _line: Line


func _as(role: CoopMode.Role) -> void:
	if _line == null:
		_line = Line.new()
		_line.scenery = here
		add_child(_line)
	CoopMode.role = role
	CoopMode.link = there if role == CoopMode.Role.SERVER else (_line as Node if role == CoopMode.Role.CLIENT else null)


## The server's boss and the player's copy of it.
func _pair(path: String) -> Array[Enemy]:
	var pair: Array[Enemy] = []
	for role: CoopMode.Role in [CoopMode.Role.SERVER, CoopMode.Role.CLIENT]:
		_as(role)
		var unit := (load(path) as PackedScene).instantiate() as Enemy
		if role == CoopMode.Role.CLIENT:
			get_tree().node_added.disconnect(there._on_node_added)
		add_child(unit)
		if role == CoopMode.Role.CLIENT:
			get_tree().node_added.connect(there._on_node_added)
			CoopPuppet.new().setup(unit, 1, self)
			unit.net_link.set_physics_process(false)
		unit.set_physics_process(false)
		unit.spawn_grace = false
		unit.is_in_spawn_zone = false
		_units[-1 if role == CoopMode.Role.SERVER else 1] = unit
		pair.append(unit)
	_as(CoopMode.Role.SERVER)
	return pair


func _done(pair: Array[Enemy]) -> void:
	_as(CoopMode.Role.SERVER)
	for unit in pair:
		if is_instance_valid(unit):
			unit.queue_free()
	_units.clear()
	for thing in holder.get_children():
		thing.queue_free()
	await get_tree().process_frame
	told.clear()


## What the server said so far, on the player's machine.
func _pass_on() -> void:
	_as(CoopMode.Role.CLIENT)
	get_tree().node_added.disconnect(there._on_node_added)
	for what in told:
		here.show(what)
	told.clear()
	get_tree().node_added.connect(there._on_node_added)


func _tell_state(pair: Array[Enemy]) -> void:
	_as(CoopMode.Role.SERVER)
	var state: Array = bytes_to_var(var_to_bytes(pair[0].call(&"pack")))
	_as(CoopMode.Role.CLIENT)
	pair[1].call(&"follow", state)
	_as(CoopMode.Role.SERVER)


func _count(of: Node) -> int:
	return of.find_children("*", "GeometryInstance3D", true, false).size()


func _things(script: String) -> Array[Node]:
	return holder.get_children().filter(func(node: Node) -> bool:
		return not node.is_queued_for_deletion() and node.get_script() != null and CoopScenery.script_of(node).ends_with(script))
#endregion


#region Held
func test_grip() -> void:
	var grips := []
	hero.controlled.connect(func(what: CoopProtocol.Grip, _s: float, toward: Vector3, _v: float, _d: float) -> void: grips.append([what, toward]))
	var report := {"pos": Vector3(9.0, 0.0, 0.0), "velocity": Vector3.RIGHT, "yaw": 0.0, "clip": 0, "phase": 0.0, "hp": 100000, "max_hp": 100000,
		"flags": 0, "aim": Vector3.ZERO, "lift": Vector3.ZERO, "weapon": 0}
	hero.report(report)
	var beast := Beast.new()
	add_child(beast)
	hero.flags = CoopProtocol.HERO_DODGING
	assert_true(not hero.grab(beast), "who dodges is not caught")
	hero.flags = 0
	assert_true(hero.grab(beast) and hero.is_grabbed() and not hero.grab(beast), "a player is caught, once")
	hero.global_position = Vector3(2.0, 1.0, 0.0)
	hero.report(report)
	assert_true(hero.global_position == Vector3(2.0, 1.0, 0.0) and hero.velocity == Vector3.ZERO, "and is where it is held, whatever its machine says")
	assert_true(hero.pose()["flags"] & CoopProtocol.HERO_HELD != 0, "everybody hears that it is held")
	hero.struggle()
	assert_true(beast.torn == 1, "a press of the sword tears at the holder")
	for i in CoopHeroProxy.GRIP_PATIENCE - 1:
		hero.report(report)
	assert_true(hero.is_grabbed(), "the word may take its time to that player")
	hero.report(report)
	assert_true(not hero.is_grabbed() and grips[-1][0] == CoopProtocol.Grip.RELEASE, "but not for ever: it has slipped away")
	hero.grab(beast)
	report["flags"] = CoopProtocol.HERO_HELD
	hero.report(report)
	report["flags"] = 0
	for i in CoopHeroProxy.GRIP_SLIPS + 1:
		hero.report(report)
	assert_true(not hero.is_grabbed(), "one that was held and is no more is free at once")
	hero.grab(beast)
	hero.release_grab(Vector3(0.0, 0.0, 5.0))
	assert_true(not hero.is_grabbed() and grips[-1] == [CoopProtocol.Grip.RELEASE, Vector3(0.0, 0.0, 5.0)], "it is flung as the boss lets go")
	hero.grab(beast)
	beast.free()
	hero.report(report)
	assert_true(not hero.is_grabbed(), "a boss that is gone holds nobody")
	var packet := CoopProtocol.decode(CoopProtocol.ask(CoopProtocol.Ask.STRUGGLE, 0.0, "", ""))
	assert_true(packet["what"] == CoopProtocol.Ask.STRUGGLE, "the press travels")


class Beast extends Node:
	var torn := 0

	func struggle() -> void:
		torn += 1


## The same on the player's own machine.
func test_held_here() -> void:
	_as(CoopMode.Role.CLIENT)
	var run := CoopGuestRun.new()
	run.commander = victim
	run.take_control({"what": CoopProtocol.Grip.GRAB, "seconds": 0.0, "toward": Vector3.ZERO, "speed": 0.0, "stop": 0.0, "at": 1.0})
	assert_true(victim.is_grabbed(), "the commander is held here")
	run.keep_held(Vector3(3.0, 1.5, 0.0), true, 0.1)
	assert_true(victim.global_position == Vector3(3.0, 1.5, 0.0), "where the server has it")
	victim.by.call(&"struggle")
	assert_true(_line.asked == [CoopProtocol.Ask.STRUGGLE], "its sword asks the server")
	run.take_control({"what": CoopProtocol.Grip.RELEASE, "seconds": 0.0, "toward": Vector3(4.0, 0.0, 0.0), "speed": 0.0, "stop": 0.0, "at": 2.0})
	assert_true(not victim.is_grabbed() and victim.flung == Vector3(4.0, 0.0, 0.0), "and it is flung off")
	run.take_control({"what": CoopProtocol.Grip.GRAB, "seconds": 0.0, "toward": Vector3.ZERO, "speed": 0.0, "stop": 0.0, "at": 3.0})
	run.keep_held(Vector3.ZERO, false, 0.5)
	assert_true(victim.is_grabbed(), "one word that it is free may be old")
	run.keep_held(Vector3.ZERO, false, 0.6)
	assert_true(not victim.is_grabbed(), "a second of them is not")
	victim.refuses = true
	run.take_control({"what": CoopProtocol.Grip.GRAB, "seconds": 0.0, "toward": Vector3.ZERO, "speed": 0.0, "stop": 0.0, "at": 4.0})
	assert_true(not victim.is_grabbed() and run._hold == null, "a commander that got away here is not held")
	victim.refuses = false
	run._pinner = null
	add_child(run)
	run.set_physics_process(false)
	run._pin(5.0)
	assert_true(is_instance_valid(victim.pinned_by) and not victim.pinned_by.is_queued_for_deletion(), "it can be pinned to the spot")
	run._pin(0.0)
	assert_true(victim.pinned_by.is_queued_for_deletion(), "and let go before its time")
	# Out of the tree without its run: there is none to take down.
	run.set_script(null)
	run.queue_free()
	_as(CoopMode.Role.SERVER)
	await get_tree().process_frame
#endregion


#region Inferno
func test_inferno() -> void:
	for who: String in MOVES:
		var pair := _pair(UNITS % who)
		await get_tree().process_frame
		_tell_state(pair)
		for move: StringName in MOVES[who]:
			await _play_move(pair, who, move)
		if who == "tan_ky":
			_as(CoopMode.Role.CLIENT)
			var late := (load(UNITS % who) as PackedScene).instantiate() as Enemy
			add_child(late)
			late.set_physics_process(false)
			_as(CoopMode.Role.SERVER)
			pair[0].call(&"_begin", &"quet_co", hero)
			_tell_state([pair[0], late])
			assert_true(late.get(&"moves").raging and not late.get(&"moves").running, "tan_ky: who comes late finds it raging, and sees no half move")
			late.queue_free()
			pair[0].get(&"moves").cut()
		await _done(pair)


func _play_move(pair: Array[Enemy], who: String, move: StringName) -> void:
	var ours: Node = pair[0].get(&"moves")
	var copy: Node = pair[1].get(&"moves")
	for unit in pair:
		unit.global_position = Vector3.ZERO
		unit.rotation.y = 0.0
	# In front of it, near enough for most of its moves.
	var at := Vector3(0.0, 0.0, 6.0 if move in [&"goi_loc", &"nhay_bo", &"nung_dat"] else 3.0)
	hero.global_position = at
	victim.global_position = at
	victim.hurts = 0
	told.clear()
	var hurt := [0]
	var note := func(_info: DamageInfo) -> void: hurt[0] += 1
	hero.struck.connect(note)
	if move == &"no_lo":
		ours.heat = 3
	ours.start(move, hero)
	var played := 0
	var most := 0
	var ends := 0
	for i in 480:
		_as(CoopMode.Role.SERVER)
		ours.tick(STEP)
		if move == &"ngoi_no":
			hero.global_position.x += 0.05
			victim.global_position = hero.global_position
		if i % WORD_EVERY == 0:
			_tell_state(pair)
		copy.tick(STEP)
		pair[1].rotation.y = pair[0].rotation.y
		played += int(copy.running)
		most = maxi(most, _count(copy))
		await get_tree().process_frame
		ends += int(not ours.running)
		if ends > 6 and not copy.running:
			break
	hero.struck.disconnect(note)
	assert_true(not ours.running and not copy.running and played > 10, "%s: %s runs to its end on both sides (%d ticks there)" % [who, move, played])
	assert_true(most > 0, "%s: %s is seen there (%d pieces)" % [who, move, most])
	if move not in [&"nap_lo", &"co_tan"]:
		assert_true(hurt[0] > 0, "%s: %s reaches the player on the server" % [who, move])
	assert_true(victim.hurts == 0 and not victim.is_grabbed(), "%s: the copy of %s harms nobody" % [who, move])
	assert_true(not hero.is_grabbed(), "%s: %s has let go of the player" % [who, move])
	var twice := told.filter(func(what: Array) -> bool: return what[0] == "fx" and CoopScenery.ECHOED.keys()[what[1]] == &"inferno_fx" and what[2] != &"dust")
	assert_true(twice.is_empty(), "%s: no effect of %s is told besides (%s)" % [who, move, twice.slice(0, 2)])
	ours.start(move, hero)
	_tell_state(pair)
	for unit in get_tree().get_nodes_in_group(&"enemy"):
		if not unit in pair:
			unit.queue_free()  # whom it called up
	assert_true(copy.running, "%s: %s begins there with the server" % [who, move])
	ours.cut()
	_tell_state(pair)
	assert_true(not copy.running, "%s: a cut stops %s there" % [who, move])
	hero.release_grab()


func test_viem_long() -> void:
	var pair := _pair("res://levels/inferno/bosses/dragon_boss.tscn")
	var ours: Node = pair[0].get(&"mind")
	var copy: Node = pair[1].get(&"mind")
	for mind: Node in [ours, copy]:
		mind.set_process(false)
		mind.set_physics_process(false)
	ours._token += 1
	_tell_state(pair)
	for act in DRAGON_ACTS:
		if act == &"claws":
			for unit in pair:
				unit.call(&"wear", 2)
			ours._take_bones()
			copy._take_bones()
		ours.phase = 3 if act in [&"claws", &"laser", &"rake"] else (2 if act in [&"air_laser", &"swoop", &"shoot_gate"] else 1)
		for unit in pair:
			unit.position = Vector3(2.0, 3.6 if ours.phase == 2 else 0.0, 0.0)
			unit.rotation.y = 0.0
		hero.global_position = Vector3(2.0, 0.0, 3.0 if act != &"breath" else 5.0)
		victim.global_position = hero.global_position
		victim.hurts = 0
		told.clear()
		ours._hero = hero
		ours._begin_act(act)
		var is_over := [false, false]
		_run_act(ours, act, is_over, 0)
		var most := 0
		for i in 480:
			_as(CoopMode.Role.SERVER)
			ours._time += STEP
			if i % WORD_EVERY == 0:
				_tell_state(pair)
			_as(CoopMode.Role.CLIENT)
			copy._process(STEP)
			pair[1].rotation.y = pair[0].rotation.y
			most = maxi(most, _count(copy))
			_as(CoopMode.Role.SERVER)
			await get_tree().process_frame
			if is_over[0] and i > 20:
				break
		assert_true(is_over[0], "viem_long: %s runs to its end" % act)
		assert_true(copy._act_name == act and most > 0, "viem_long: %s is seen there (%d pieces)" % [act, most])
		assert_true(victim.hurts == 0, "viem_long: the copy of %s harms nobody" % act)
		var twice := told.filter(func(what: Array) -> bool: return what[0] == "fx" and CoopScenery.ECHOED.keys()[what[1]] == &"inferno_fx" and what[2] != &"dust")
		assert_true(twice.is_empty(), "viem_long: no effect of %s is told besides (%s)" % [act, twice.slice(0, 2)])
	ours._cut_off()
	_tell_state(pair)
	assert_true(copy._act_name == &"" and copy._glows.is_empty(), "viem_long: a cut stops it there")
	pair[1].call(&"fall_here")
	assert_true(copy.over, "viem_long: its end is played there")
	await _done(pair)


func _run_act(mind: Node, act: StringName, is_over: Array, which: int) -> void:
	match act:
		&"touch_down":
			mind._touch_down(Vector3.ZERO, 2.6, 22, 8.0)
		&"crash_down":
			mind._touch_down(Vector3.ZERO, 3.0, 26, 9.0)
		&"roar_up":
			await mind._roar_up()
		&"burn_gate":
			await mind._fire_on_gate()
		&"shoot_gate":
			await mind._beam_on_gate()
		&"air_laser":
			await mind._air_laser()
		&"swoop":
			await mind._swoop(Vector3(2.0, 0.0, -8.0), Vector3.BACK)
		_:
			await mind._do(act)
	is_over[which] = true
#endregion


#region The dark point
## Motions that a boss gives its body by a call.
func test_dark_point_bodies() -> void:
	for row: Array in [["black_dragon", &"bite"], ["brood_queen", &"claw"], ["shadow_dragon", &"bite"], ["chained_dragon", &"haul_bite"]]:
		var pair := _pair(DEMONS % [row[0], row[0]])
		await get_tree().process_frame
		told.clear()
		var body: Node = _body_of(pair[0])
		var copy: Node = _body_of(pair[1])
		body.call(&"act", row[1], 0.6)
		assert_true(told.size() == 1, "%s: a motion is told once (%s)" % [row[0], told])
		_pass_on()
		assert_true(copy.get(&"_motion") == row[1] and copy.get(&"_wind") == body.get(&"_wind"), "%s: it moves there as it does here" % row[0])
		_as(CoopMode.Role.SERVER)
		body.set(&"_seconds", 0.6)
		body.call(&"strike")
		copy.set(&"_seconds", 0.6)
		_pass_on()
		assert_true(copy.get(&"_blown") < INF, "%s: and strikes with it" % row[0])
		_as(CoopMode.Role.SERVER)
		body.call(&"let_go")
		_pass_on()
		assert_true(copy.get(&"_let_go"), "%s: and comes out of it" % row[0])
		await _done(pair)

	var pair := _pair(DEMONS % ["chained_dragon", "chained_dragon"])
	await get_tree().process_frame
	told.clear()
	var chains: Node = _body_of(pair[0]).get(&"chains")
	var copies: Node = _body_of(pair[1]).get(&"chains")
	chains.call(&"whirl", 1.0, 4.0, 1.0)
	_pass_on()
	assert_true(not (copies.get(&"_whirl") as Dictionary).is_empty(), "chained_dragon: the chains whirl there")
	_as(CoopMode.Role.SERVER)
	chains.call(&"throw_at", [Vector3(3.0, 0.3, 4.0), Vector3(-3.0, 0.3, 4.0)] as Array[Vector3], hero, 0.3)
	_pass_on()
	assert_true((copies.get(&"_swing") as Callable).is_valid(), "chained_dragon: and fly at a player")
	await _done(pair)

	pair = _pair(DEMONS % ["sacrifice_hierophant", "sacrifice_hierophant"])
	await get_tree().process_frame
	told.clear()
	var melted := [0]
	(pair[1] as SacrificeHierophant).melting.connect(func(_s: float) -> void: melted[0] += 1)
	(pair[0] as SacrificeHierophant).melt(0.5)
	_pass_on()
	assert_true(melted[0] == 1, "sacrifice_hierophant: it melts there once")
	await _done(pair)

	pair = _pair(DEMONS % ["abyss_duelist", "abyss_duelist"])
	await get_tree().process_frame
	told.clear()
	pair[0].call(&"_leave_ghost")
	assert_true(told.size() == 1 and told[0][0] == "limb", "abyss_duelist: it leaves its shape behind there (%s)" % [told])
	_pass_on()
	await _done(pair)


func test_dark_point_things() -> void:
	var pair := _pair(DEMONS % ["abyss_duelist", "abyss_duelist"])
	await get_tree().process_frame
	told.clear()
	hero.global_position = Vector3(20.0, 0.0, 0.0)
	var trap := (load(DEMONS % ["abyss_duelist", "duelist_trap"]) as PackedScene).instantiate() as DuelistTrap
	add_child(trap)
	trap.position = Vector3(5.0, 0.0, 0.0)
	var numbers := pair[0].data as AbyssDuelistData
	trap.lay(pair[0], _move(pair[0], &"backstep_trap"), numbers)
	await get_tree().process_frame
	_pass_on()
	var traps := _things("duelist_trap.gd")
	assert_true(traps.size() == 1 and (traps[0] as Node3D).position.distance_to(trap.position) < 0.1, "the seal of the Duelist lies there")
	victim.add_to_group(&"commander")
	victim.global_position = trap.global_position
	traps[0]._physics_process(numbers.trap_arm + 0.01)
	traps[0]._physics_process(0.01)
	assert_true(not (traps[0] as DuelistTrap).is_set_off(), "and does not go off by itself")
	victim.remove_from_group(&"commander")
	_as(CoopMode.Role.SERVER)
	trap.go_off()
	await _told_out()
	_pass_on()
	assert_true((traps[0] as DuelistTrap).is_set_off(), "but with the server's")
	_as(CoopMode.Role.SERVER)
	trap.free()
	await _done(pair)

	pair = _pair(DEMONS % ["shadow_dragon", "shadow_dragon"])
	await get_tree().process_frame
	told.clear()
	var hand := (load(DEMONS % ["shadow_dragon", "shadow_hand"]) as PackedScene).instantiate() as Node3D
	add_child(hand)
	hand.global_position = Vector3(4.0, 0.0, 1.0)
	hand.call(&"grip", hero, 0.5, 2.0)
	await get_tree().process_frame
	_pass_on()
	var hands := _things("shadow_hand.gd")
	assert_true(hands.size() == 1 and (hands[0] as Node3D).global_position.distance_to(Vector3(4.0, 0.0, 1.0)) < 0.1 and _count(hands[0]) > 0
			and hands[0].get(&"_grips"), "the hand of the Shadow Dragon closes there")
	_as(CoopMode.Role.SERVER)
	hand.free()
	_pass_on()
	assert_true(_things("shadow_hand.gd").is_empty(), "and is gone with the server's")
	await _done(pair)

	pair = _pair(DEMONS % ["sacrifice_hierophant", "sacrifice_hierophant"])
	await get_tree().process_frame
	told.clear()
	var priest := pair[0] as SacrificeHierophant
	var chain := (load(DEMONS % ["sacrifice_hierophant", "blood_chain"]) as PackedScene).instantiate() as BloodChain
	add_child(chain)
	chain.cast(priest, hero, _move(priest, &"blood_chain"))
	var orb := (load(DEMONS % ["sacrifice_hierophant", "blood_orb"]) as PackedScene).instantiate() as BloodOrb
	add_child(orb)
	orb.gather(Vector3(0.0, 2.0, 2.0), 0.4)
	await get_tree().process_frame
	orb.hunt(hero, priest, 0.5, priest.strike_of(1.0))
	var seal := (load(DEMONS % ["sacrifice_hierophant", "death_seal"]) as PackedScene).instantiate() as DeathSeal
	add_child(seal)
	seal.lay(priest, hero, _move(priest, &"death_seal"))
	await get_tree().process_frame
	_pass_on()
	assert_true(_things("blood_chain.gd").size() == 1, "the blood chain runs there")
	assert_true(_things("death_seal.gd").size() == 1, "the seal of death hangs there")
	var orbs := _things("blood_orb.gd")
	assert_true(orbs.size() == 1 and (orbs[0] as BloodOrb).is_hunting(), "the orb of blood hunts there")
	victim.global_position = (orbs[0] as Node3D).global_position
	orbs[0]._physics_process(0.02)
	assert_true(not orbs[0].is_queued_for_deletion(), "it does not burst before the server's has")
	_as(CoopMode.Role.SERVER)
	orb.burst(Vector3(1.0, 1.0, 1.0))
	seal.come_apart()
	await _told_out()
	_pass_on()
	assert_true(orbs[0].is_queued_for_deletion() and _things("blood_orb.gd").is_empty(), "then it does")
	_as(CoopMode.Role.SERVER)
	for thing: Variant in [chain, orb, seal]:
		if is_instance_valid(thing):
			(thing as Node).queue_free()
	await _done(pair)

	var links := (load(DEMONS % ["chained_dragon", "dragon_links"]) as PackedScene).instantiate() as DragonLinks
	add_child(links)
	links.span(Vector3(0.0, 1.0, 0.0), Vector3(6.0, 1.0, 0.0))
	there._things._tell_states()
	_pass_on()
	var spans := _things("dragon_links.gd")
	assert_true(spans.size() == 1 and (spans[0] as DragonLinks)._to.distance_to(links._to) < 0.1
			and absi((spans[0] as DragonLinks).multimesh.visible_instance_count - links.multimesh.visible_instance_count) <= 1, "a chain of the dragon spans the same way there")
	_as(CoopMode.Role.SERVER)
	there._things._tell_states()
	assert_true(told.is_empty(), "one that hangs still is told once")
	links.span(Vector3(0.0, 1.0, 0.0), Vector3(3.0, 1.0, 0.0))
	there._things._tell_states()
	_pass_on()
	for i in CoopThings.STATE_EVERY:
		here._things._physics_process(1.0 / 60.0)
	assert_true((spans[0] as DragonLinks)._to.distance_to(links._to) < 0.1, "and it follows")
	_as(CoopMode.Role.SERVER)
	links.free()
	var anchor := (load(DEMONS % ["chained_dragon", "dragon_anchor"]) as PackedScene).instantiate() as Node3D
	add_child(anchor)
	anchor.global_position = Vector3(2.0, 0.0, 5.0)
	there._things._tell_states()
	_pass_on()
	assert_true(_things("dragon_tether.gd").size() == 1 and (_things("dragon_tether.gd")[0] as Node3D).global_position.distance_to(Vector3(2.0, 0.0, 5.0)) < 0.1
			and _count(_things("dragon_tether.gd")[0]) > 0, "so does its anchor")
	_as(CoopMode.Role.SERVER)
	var wreck: Node3D = (load("res://entities/enemy/demon/boss/chained_dragon/dragon_wreck.gd") as GDScript).call(&"topple", self, anchor.get_node(^"Model"))
	anchor.free()
	there._things._tell_states()
	_pass_on()
	assert_true(_things("dragon_wreck.gd").size() == 1 and _count(_things("dragon_wreck.gd")[0]) > 0, "and what is left of it")
	if wreck != null:
		wreck.free()
	await _done([])


func _move(of: Enemy, id: StringName) -> DemonBossMove:
	return (of as DemonBoss).boss().find_move(id)


func _body_of(unit: Enemy) -> Node:
	return unit.get_node(^"Model").get_child(0)
#endregion


#region Somebody who comes late
## A client without its line: it only builds what it is told of.
class Newcomer extends CoopClient:
	func _ready() -> void:
		set_physics_process(false)


## A boss whose armour has gone stands without it for a player who comes in afterwards, and nothing flies off again.
func test_late_player() -> void:
	for path: String in ["res://entities/enemy/bulwark.tscn", "res://entities/enemy/skeletal_centipede.tscn"]:
		var pair := _pair(path)
		var boss := pair[0] as BossEnemy
		var bulwark := boss as Bulwark
		if bulwark != null:
			# The wave tells both sides which Bulwark it is: here one with armour, and a weapon that goes with it.
			bulwark.spawn_wave = GameConfig.armorless_boss_last_wave + 1
			while bulwark._pick_style() == Bulwark.Style.MACE:
				bulwark.spawn_wave += 1
			bulwark._set_style(bulwark._pick_style())
		boss.current_phase = Enums.BossPhase.EXPOSED
		boss.phase_broken = true
		boss.current_armor_hp = 0
		boss.current_core_hp = roundi(boss.max_core_hp * 0.5)
		boss.health.hp = boss.current_core_hp
		var server := CoopServer.new()
		server._units[1] = boss
		server._types[1] = CoopProtocol.UNIT_SCENES.find(path)
		var row: Dictionary = CoopProtocol.decode(CoopProtocol.spawn(1, 0.0, server._unit_row(1)))["unit"]
		server.free()
		_as(CoopMode.Role.CLIENT)
		var bar: Array = []
		var note := func(armour: int, core: int, _phase: StringName) -> void: bar.assign([armour, core])
		EventBus.boss_hp_changed.connect(note)
		var newcomer := Newcomer.new()
		add_child(newcomer)
		newcomer._add_unit(row)
		EventBus.boss_hp_changed.disconnect(note)
		var copy := newcomer.units[1].enemy as BossEnemy
		var who := path.get_file().get_basename()
		assert_true(copy.current_phase == Enums.BossPhase.EXPOSED and copy.phase_broken, "%s: its armour is gone for who comes late" % who)
		assert_true(is_equal_approx(copy.get_resist(Enums.DamageType.MAGIC), boss.get_resist(Enums.DamageType.MAGIC)), "%s: and it is hurt as on the server" % who)
		assert_true(bar.size() == 2 and bar[0] == 0 and absi(bar[1] - boss.current_core_hp) <= boss.max_core_hp / 100, "%s: its bar shows what is left (%s of %d)" % [who, bar, boss.current_core_hp])
		if copy is Bulwark:
			var bare := newcomer.get_child_count()
			assert_true((copy as Bulwark)._gear_broken and not (copy as Bulwark)._gear.held_visible() and bare == 1, "%s: its weapon is off it, with no pieces flying" % who)
		newcomer.queue_free()
		await _done(pair)
#endregion


#region The cave
func test_cave() -> void:
	var pair := _pair("res://levels/cave/enemies/units/cave_abyss.tscn")
	await get_tree().process_frame
	var abyss := pair[0]
	hero.global_position = Vector3(5.0, 0.0, 0.0)
	abyss.call(&"_mark_opening")
	abyss.call(&"_send_wave")
	abyss.call(&"_light_circles", hero)
	abyss.call(&"_darken")
	var rows: Array = abyss.call(&"pack_pieces")
	assert_true(rows.size() == 3 + 2 * (abyss.get(&"_spots") as Array).size(), "all it sets up is told (%d)" % rows.size())
	var puppet := pair[1].net_link as CoopPuppet
	puppet.set_up(bytes_to_var(var_to_bytes(rows)))
	assert_true(_match(pair), "the light, the wall, the circles and the dark are there")
	(abyss.get(&"_wave_rings") as Array)[0]["radius"] = 4.0
	abyss.call(&"_run_waves", 0.1)
	puppet.set_up(abyss.call(&"pack_pieces"))
	for i in 8:
		puppet._move_body(1.0 / 60.0)
	assert_true(_match(pair), "a wall that runs out does so there")
	abyss.call(&"_drop_marks")
	await get_tree().process_frame
	puppet.set_up(abyss.call(&"pack_pieces"))
	assert_true(puppet._pieces.size() == 2, "what is over goes (%d left)" % puppet._pieces.size())
	pair[1].is_dead = true
	puppet._move_body(0.1)
	assert_true(puppet._pieces.is_empty(), "and all of it with the boss")
	await _done(pair)

	for who: String in ["cave_crystal", "cave_priest"]:
		pair = _pair("res://levels/cave/enemies/units/%s.tscn" % who)
		await get_tree().process_frame
		pair[0].call(&"_show_ward", true)
		(pair[1].net_link as CoopPuppet).set_up(pair[0].call(&"pack_pieces"))
		assert_true(_match(pair) and (pair[1].net_link as CoopPuppet)._pieces.size() == 1, "%s: its shell is there" % who)
		pair[0].call(&"_show_ward", false)
		assert_true((pair[0].call(&"pack_pieces") as Array).is_empty(), "%s: and not when it is broken" % who)
		await _done(pair)

	pair = _pair("res://levels/cave/enemies/cave_anchor.tscn")
	await get_tree().process_frame
	var boss := Node3D.new()
	add_child(boss)
	pair[0].call(&"_draw_beam", Vector3(4.0, 2.0, 0.0))
	pair[0].set(&"kind", &"crystal")
	var state: Array = pair[0].call(&"pack")
	_as(CoopMode.Role.CLIENT)
	# The boss it feeds is known by its number; here the copy itself stands in for it.
	state[1] = ["@unit", 1, "."]
	pair[1].call(&"follow", state)
	var link: Variant = pair[1].get(&"_link")
	assert_true(pair[1].get(&"kind") == &"crystal" and is_instance_valid(link) and link.get(&"boss") == pair[1], "a crystal is a crystal there, with its line to the boss")
	assert_true(is_instance_valid(pair[1].get(&"_beam")), "and its beam on the tower")
	pair[1].call(&"roll_along", 0.1)
	pair[1].call(&"fall_here")
	assert_true(pair[1].get(&"_link") == null, "both go with it")
	boss.free()
	await _done(pair)
	await _check_cave_blows()


## The blows of the cave's bosses are drawn there too, each told once whatever it is made of, and so is what one wears.
func _check_cave_blows() -> void:
	const BLOWS := preload("res://levels/cave/enemies/boss_fx.gd")
	BLOWS.crystal_blow(self, Vector3.ZERO, 3.0)
	BLOWS.crystal_sweep(self, Vector3.ZERO, 0.4, 4.0, 120.0)
	BLOWS.tomb_blow(self, Vector3.ZERO, 3.0)
	BLOWS.iron_blow(self, Vector3.ZERO, 6.0)
	BLOWS.sparks(self, Vector3.ZERO, 5, 0.8)
	await get_tree().process_frame
	var names := told.filter(func(what: Array) -> bool: return what[0] == "fx").map(func(what: Array) -> StringName: return what[2])
	assert_true(names == [&"crystal_blow", &"crystal_sweep", &"tomb_blow", &"iron_blow", &"sparks"], "each blow is told once (%s)" % [names])
	var before := _count(holder)
	_pass_on()
	assert_true(_count(holder) > before + 10, "and drawn there (%d pieces)" % (_count(holder) - before))

	var pair := _pair("res://levels/cave/enemies/units/cave_shield.tscn")
	await get_tree().process_frame
	told.clear()
	var trail := BLOWS.run(pair[0], 1.0)
	await get_tree().process_frame
	var bare := pair[1].get_child_count()
	_pass_on()
	assert_true(pair[1].get_child_count() == bare + 1, "what it wears as it charges is on the copy")
	_as(CoopMode.Role.SERVER)
	BLOWS.end_run(trail)
	await get_tree().process_frame
	_pass_on()
	await get_tree().process_frame
	assert_true(pair[1].get_child_count() == bare, "and off it as the charge ends")
	await _done(pair)

	pair = _pair("res://levels/cave/enemies/units/cave_crystal.tscn")
	await get_tree().process_frame
	pair[0].call(&"_shape_rock")
	_tell_state(pair)
	var shards: Array = [pair[0], pair[1]].map(func(unit: Enemy) -> Mesh: return ((unit.get(&"_rock") as Node).get_child(0) as MeshInstance3D).mesh)
	assert_true(shards == [BLOWS.crystal_mesh(), BLOWS.crystal_mesh()], "the rock it throws bristles with its crystals on both")
	await _done(pair)


## Whether every piece of the server's boss stands on the copy, in the same place.
func _match(pair: Array[Enemy]) -> bool:
	var copies: Array = (pair[1].net_link as CoopPuppet)._pieces.values()
	var pieces := pair[0].get_children().filter(func(child: Node) -> bool: return child.has_meta(&"piece") and not child.is_queued_for_deletion())
	return copies.size() == pieces.size() and pieces.all(func(piece: Node3D) -> bool:
		return copies.any(func(row: Array) -> bool:
			var copy := row[0] as Node3D
			var is_there := copy.position.distance_to(piece.position) < 0.05 and copy.scale.distance_to(piece.scale) < 0.05
			return is_there and copy.get_meta(&"piece") == piece.get_meta(&"piece")))
#endregion


func test_centipede() -> void:
	var pair := _pair("res://entities/enemy/skeletal_centipede.tscn")
	await get_tree().process_frame
	var grab := pair[0].get(&"_grab") as CentipedeGrab
	hero.flags = 0
	assert_true(hero.grab(pair[0]), "the Centipede takes hold of a player")
	grab._catch(hero, 0.0)
	pair[0].set(&"_move", SkeletalCentipede.MOVE_GRAB)
	assert_true(hero.global_position.distance_to(pair[0].global_position) < 8.0 and grab.is_holding(), "who rides in its chest")
	hero.struggle()
	_tell_state(pair)
	for i in 30:
		pair[1].call(&"roll_along", 1.0 / 60.0)
	var copy := pair[1].get(&"_grab") as CentipedeGrab
	assert_true(is_equal_approx(pair[1].get(&"_ribs"), pair[0].get(&"_ribs")), "its ribs close there")
	assert_true(is_instance_valid(copy._meter) and is_equal_approx(copy._meter.fill(), snappedf(1.0 / (pair[0] as SkeletalCentipede).cdata.grab_presses, 0.01)),
			"the bar over the player shows the first press")
	while grab.is_holding():
		hero.struggle()
	assert_true(not hero.is_grabbed(), "enough of them tear it free")
	_tell_state(pair)
	assert_true(copy._meter == null, "and the bar is gone")
	await _done(pair)


#region Effects told and then changed
## The strip and the trail of the Black Dragon's breath: told once, then moved as the server's are.
func test_burning_ground_there() -> void:
	var pair := _pair(DEMONS % ["black_dragon", "black_dragon"])
	await _told_out()
	told.clear()
	var sear := DragonSear.lay(self, DemonArea.line(Vector3(2.0, 0.0, 0.0), Vector3.BACK, 6.0, 2.0))
	await _told_out()
	sear.move_to(DemonArea.line(Vector3(3.0, 0.0, 0.0), Vector3.RIGHT, 6.0, 2.0))
	sear.move_to(DemonArea.line(Vector3(4.0, 0.0, 1.0), Vector3.FORWARD, 8.0, 2.0))
	there._tell_due()
	await _told_out()
	_pass_on()
	var strips := _copies("dragon_sear.gd")
	assert_true(strips.size() == 1 and (strips[0] as Node3D).global_position.distance_to(sear.global_position) < 0.05
			and absf(angle_difference((strips[0] as Node3D).rotation.y, sear.rotation.y)) < 0.01, "the strip the breath burns lies and turns there as it does here")
	_as(CoopMode.Role.SERVER)
	sear.queue_free()
	await _told_out()
	_pass_on()
	assert_true(_copies("dragon_sear.gd").is_empty(), "and goes with the server's")

	_as(CoopMode.Role.SERVER)
	var trail := DragonTrail.start(self, 3.0, 0.4, 3.0, DemonFxLook.new())
	await _told_out()
	for i in 8:
		trail.lead_to(Vector3(i * 1.2, 0.0, 0.0))
		there._tell_due()
	var pool := DemonPool.create()
	add_child(pool)
	pool.lay(DemonArea.circle(Vector3(4.0, 0.0, 0.0), 1.5), 3.0, 0.5, false, (pair[0] as DemonBoss).strike_of(1.0),
			load("res://art/materials/black_dragon_ground.tres"))
	pool.visible = false
	await _told_out()
	_pass_on()
	var trails := _copies("dragon_trail.gd")
	var last: Vector3 = (trail._bends[-1][0] as Vector3)
	assert_true(trails.size() == 1 and (trails[0] as DragonTrail)._bends.size() > 2
			and ((trails[0] as DragonTrail)._bends[-1][0] as Vector3).distance_to(last) < 1.0, "the burning trail runs the same way there")
	var pools := _copies("demon_pool.gd")
	assert_true(pools.size() == 1 and not (pools[0] as Node3D).visible, "the unseen ground under it is unseen there too")
	_as(CoopMode.Role.SERVER)
	trail.lead_to(Vector3(12.0, 0.0, 0.0))
	trail.close()
	await _told_out()
	var calls := told.filter(func(what: Array) -> bool: return what[0] == "thing_call").map(func(what: Array) -> StringName: return what[2])
	assert_true(calls == [&"lead_to", &"close"], "what waits for the tick is told before the call after it (%s)" % [calls])
	_pass_on()
	var closed: int = (trails[0] as DragonTrail)._bends.size()
	_as(CoopMode.Role.SERVER)
	there._tell_due()
	await _told_out()
	_pass_on()
	# Closed with nothing alight it burns out and is gone at once.
	var left: Variant = trails[0]
	assert_true(not is_instance_valid(left) or left._closed and left._bends.size() <= closed, "and nothing is added after it closed")
	_as(CoopMode.Role.SERVER)
	# Closed with nothing alight it may be gone by itself already.
	if is_instance_valid(trail):
		trail.put_out()
	await _told_out()
	_pass_on()
	assert_true(_copies("dragon_trail.gd").is_empty(), "put out here, it is out there")
	_as(CoopMode.Role.SERVER)
	pool.queue_free()
	await _done(pair)


## A breath out of a mouth: it swings there as here, also from a node the pool hands out again.
func test_breaths_there() -> void:
	var mouth := Marker3D.new()
	add_child(mouth)
	mouth.global_position = Vector3(0.0, 3.0, 1.0)
	var look := DemonFxLook.new()
	told.clear()
	_as(CoopMode.Role.SERVER)
	var breath := DragonBreath.pour(self, mouth, DemonArea.line(Vector3.ZERO, Vector3.BACK, 6.0, 2.0), look, 3.0)
	await _told_out()
	breath.aim(Vector3.ZERO, Vector3.RIGHT, 7.0)
	there._tell_due()
	await _told_out()
	_pass_on()
	var first := _copies("dragon_breath.gd")
	assert_true(first.size() == 1 and absf(angle_difference((first[0] as Node3D).rotation.y, breath.rotation.y)) < 0.01, "the breath turns there as it does here")

	_as(CoopMode.Role.SERVER)
	AbyssPool.give_back(breath)
	var again := DragonBreath.pour(self, mouth, DemonArea.line(Vector3.ZERO, Vector3.BACK, 6.0, 2.0), look, 3.0)
	assert_true(again == breath, "the pool hands the same node out again")
	await _told_out()
	_pass_on()
	_as(CoopMode.Role.SERVER)
	var before: float = (first[0] as Node3D).rotation.y
	again.aim(Vector3.ZERO, Vector3.LEFT, 7.0)
	again.stop()
	await _told_out()
	_pass_on()
	var both := _copies("dragon_breath.gd")
	var second := both.filter(func(node: Node) -> bool: return node != first[0])
	assert_true(second.size() == 1 and absf(angle_difference((second[0] as Node3D).rotation.y, again.rotation.y)) < 0.01
			and (second[0] as DragonBreath)._seconds <= maxf((second[0] as DragonBreath)._age, DragonBreath.RUN_TIME), "the second breath is turned and stopped there")
	assert_true(is_equal_approx((first[0] as Node3D).rotation.y, before), "and the first one is not dragged along")

	_as(CoopMode.Role.SERVER)
	told.clear()
	DragonBreath.bloom(self, mouth, Vector3(5.0, 0.0, 5.0), 3.0, look, 0.6)
	await _told_out()
	var which := CoopScenery.ECHOED.keys().find(&"dragon_breath")
	var blooms := told.filter(func(what: Array) -> bool: return what[0] == "fx" and what[1] == which)
	assert_true(blooms.size() == 1 and blooms[0][2] == &"bloom" and blooms[0][4] != 0, "a bloom is told once, with its number")

	told.clear()
	var sent := DragonBreath.pour(self, mouth, DemonArea.line(Vector3.ZERO, Vector3.BACK, 4.0, 2.0), look, 0.6)
	there.relay.muted = true
	DragonBreath.pour(self, mouth, DemonArea.line(Vector3.ZERO, Vector3.BACK, 4.0, 2.0), look, 0.6)
	there.relay.muted = false
	await _told_out()
	var pours := told.filter(func(what: Array) -> bool: return what[0] == "fx" and what[1] == which)
	assert_true(pours.size() == 1 and pours[0][4] == there._things.number_of(sent), "one left untold does not take the number of the one before")
	get_node(^"AbyssPool").queue_free()
	mouth.queue_free()
	await _done([])


## The stream of the Shadow Dragon: its red strip, both sheets of mist and the smoke in it.
func test_shadow_stream_there() -> void:
	var pair := _pair(DEMONS % ["shadow_dragon", "shadow_dragon"])
	await _told_out()
	told.clear()
	var boss := pair[0] as ShadowDragon
	var line := DemonArea.line(Vector3.ZERO, Vector3.BACK, 8.0, 2.0)
	boss.show_stream(_move(boss, &"void_breath"), line)
	await _told_out()
	_pass_on()
	var signs := _copies("dragon_stream_sign.gd")
	var mists := _copies("demon_mist.gd")
	var smokes := _copies("umbra_smoke.gd")
	assert_true(signs.size() == 1 and mists.size() == 2 and not smokes.is_empty(), "the strip, both sheets and the smoke of the stream are there (%d, %d, %d)"
			% [signs.size(), mists.size(), smokes.size()])
	assert_true(mists.size() == 2 and is_equal_approx(mists[1].get(&"vault"), 0.35) and is_equal_approx(mists[1].get(&"density"), 0.55), "the wide sheet is as thin there")
	_as(CoopMode.Role.SERVER)
	var turned := DemonArea.line(Vector3.ZERO, Vector3.RIGHT, 8.0, 2.0)
	boss.move_stream(turned)
	there._tell_due()
	await _told_out()
	_pass_on()
	assert_true(signs.size() == 1 and absf(angle_difference((signs[0] as Node3D).rotation.y, atan2(turned.way.x, turned.way.z))) < 0.01
			and mists.size() == 2 and absf(angle_difference((mists[0] as Node3D).rotation.y, atan2(turned.way.x, turned.way.z))) < 0.01, "they turn with the head")
	_as(CoopMode.Role.SERVER)
	boss.end_stream()
	await _told_out()
	_pass_on()
	assert_true(_copies("dragon_stream_sign.gd").is_empty(), "the strip is gone when the stream ends")
	assert_true(mists.size() == 2 and is_instance_valid(mists[0]) and mists[0].get(&"pour_time") <= mists[0].get(&"_age"), "and the mist thins there")
	await _done(pair)


func test_eclipse_there() -> void:
	var pair := _pair(DEMONS % ["shadow_dragon", "shadow_dragon"])
	await _told_out()
	told.clear()
	var boss := pair[0] as ShadowDragon
	var copy := pair[1] as ShadowDragon
	victim.global_position = Vector3(6.0, 0.0, 2.0)
	boss.fall_dark(3.0)
	await _told_out()
	# On a player's machine the commander is their own.
	hero.remove_from_group(&"commander")
	victim.add_to_group(&"commander")
	_pass_on()
	var halos := find_children("*", "", true, false).filter(func(node: Node) -> bool: return node is EclipseHalo and (node as EclipseHalo).follows == victim)
	assert_true(is_equal_approx(copy.eclipse_left, 3.0) and halos.size() == 1, "the dark falls there, round the player's own commander")
	copy.roll_along(1.0)
	assert_true(copy.eclipse_left < 2.1 and copy.eclipse_left > 0.0, "and runs down there (%.2f)" % copy.eclipse_left)
	copy.roll_along(5.0)
	var sounded: Dictionary = copy.get(&"_voice").get(&"_last_at")
	assert_true(copy.eclipse_left < 0.0 and not sounded.has(&"eclipse_end"), "the player's machine does not end it by itself, nor sound its end")
	victim.remove_from_group(&"commander")
	hero.add_to_group(&"commander")

	_as(CoopMode.Role.SERVER)
	told.clear()
	boss.call(&"_on_cut", _move(boss, &"shadow_bite"))
	assert_true(boss.eclipse_left == 3.0, "another move cut short leaves the dark")
	told.clear()
	boss.call(&"_tick_eclipse", 3.5)
	var ends := told.filter(func(what: Array) -> bool: return what[0] == "limb" and what[2] == &"end_dark")
	var heard := told.filter(func(what: Array) -> bool: return what[0] == "limb" and what[2] == &"hear")
	assert_true(ends.size() == 1 and heard.is_empty() and boss.eclipse_left == 0.0, "the server ends it, told once (%s)" % [told])
	_pass_on()
	assert_true(copy.eclipse_left == 0.0 and sounded.has(&"eclipse_end"), "and it ends there, with its sound")
	await _done(pair)


## The breath of the Chained Dragon and the burning ground of the Brood Queen with its flames.
func test_chained_and_brood_there() -> void:
	var mouth := Marker3D.new()
	add_child(mouth)
	mouth.global_position = Vector3(0.0, 3.0, 1.0)
	told.clear()
	_as(CoopMode.Role.SERVER)
	var breath := IronBreath.new()
	add_child(breath)
	breath.pour(mouth, DemonArea.line(Vector3.ZERO, Vector3.BACK, 6.0, 2.0), DemonFxLook.new())
	await _told_out()
	_pass_on()
	var breaths := _copies("iron_breath.gd")
	assert_true(breaths.size() == 1, "the breath of the Chained Dragon pours there")
	_as(CoopMode.Role.SERVER)
	told.clear()
	for i in 12:
		await get_tree().process_frame
	# What an earlier case left behind may still move or go.
	assert_true(told.all(func(what: Array) -> bool: return what[0] in ["thing_gone", "thing_state"]), "its smoke is not told again (%s)" % [told])
	breath.stop()
	await _told_out()
	_pass_on()
	assert_true(breaths.size() == 1 and breaths[0].get(&"_age") >= breaths[0].get(&"run_time") + breaths[0].get(&"pour_time"), "and is cut off there")
	_as(CoopMode.Role.SERVER)
	breath.queue_free()
	mouth.queue_free()
	await _done([])

	var pair := _pair(DEMONS % ["brood_queen", "brood_queen"])
	await _told_out()
	told.clear()
	var queen := pair[0] as BroodQueen
	var pool := queen.lay_pool(DemonArea.circle(Vector3(4.0, 0.0, 4.0), 2.0), _move(queen, &"mother_breath"), 3.0)
	await _told_out()
	_pass_on()
	var pools := _copies("demon_pool.gd")
	assert_true(pools.size() == 1 and pools[0].get_children().any(func(node: Node) -> bool: return node is BroodFlames),
			"the Queen's ground burns there with its flames on it")
	assert_true(victim.hurts == 0, "none of it hurts anybody there")
	_as(CoopMode.Role.SERVER)
	pool.queue_free()
	await _done(pair)


func test_cut_charge_there() -> void:
	var pair := _pair(DEMONS % ["black_dragon", "black_dragon"])
	await _told_out()
	told.clear()
	var boss := pair[0] as DemonBoss
	boss.charge_on("Mouth", 2.0)
	await _told_out()
	_pass_on()
	var charges := pair[1].find_children("*", "", true, false).filter(func(node: Node) -> bool: return node is DemonCharge)
	assert_true(charges.size() == 1, "the light gathers in its jaws there")
	_as(CoopMode.Role.SERVER)
	boss.call(&"_drop_charges")
	await _told_out()
	_pass_on()
	assert_true(charges.size() == 1 and (charges[0] as DemonCharge)._fading >= 0.0, "and goes out when the move is cut")
	await _done(pair)


## With no co-op nothing is told and everything is drawn.
func test_effects_alone() -> void:
	_as(CoopMode.Role.NONE)
	told.clear()
	var sear := DragonSear.lay(self, DemonArea.line(Vector3.ZERO, Vector3.BACK, 6.0, 2.0))
	sear.move_to(DemonArea.line(Vector3.ZERO, Vector3.RIGHT, 6.0, 2.0))
	var breath := IronBreath.new()
	add_child(breath)
	breath.pour(self, DemonArea.line(Vector3.ZERO, Vector3.BACK, 6.0, 2.0), DemonFxLook.new())
	await _told_out()
	assert_true(told.is_empty() and sear.mesh != null and breath.mesh != null, "alone, nothing is told and all of it is there")
	sear.queue_free()
	breath.queue_free()
	_as(CoopMode.Role.SERVER)
	await _done([])


## Lets what the server holds back to the end of a tick go out.
func _told_out() -> void:
	await get_tree().process_frame
	await get_tree().process_frame


## The player's copies made by that script, wherever among them they are.
func _copies(script: String) -> Array[Node]:
	return holder.find_children("*", "", true, false).filter(func(node: Node) -> bool:
		return not node.is_queued_for_deletion() and node.get_script() != null and CoopScenery.script_of(node).ends_with(script))
#endregion


#region The Centipede
## Its roll, its tail, its hunt in the dark, its blades and its voice on a player's machine.
func test_centipede_shows() -> void:
	var pair := _pair("res://entities/enemy/skeletal_centipede.tscn")
	await _told_out()
	told.clear()
	var boss := pair[0] as SkeletalCentipede
	var copy := pair[1] as SkeletalCentipede

	boss.set(&"_roll_phase", SkeletalCentipede.RollPhase.LOOP)
	_tell_state(pair)
	_as(CoopMode.Role.CLIENT)
	copy.call(&"_update_roll_zone", 1.0)
	var zone := copy.get(&"_roll_zone") as MeshInstance3D
	assert_true(zone != null and zone.visible and (zone.global_position - copy.global_position).dot(copy.global_basis.z) > -0.1,
			"the ground it rolls over is marked there, ahead of it")
	boss.set(&"_roll_phase", SkeletalCentipede.RollPhase.NONE)
	_tell_state(pair)
	_as(CoopMode.Role.CLIENT)
	copy.call(&"_update_roll_zone", 1.0)
	assert_true(zone != null and not zone.visible, "and the mark goes when the roll is over")

	_as(CoopMode.Role.SERVER)
	for each: SkeletalCentipede in [boss, copy]:
		each.flair.wear(1, each.get(&"_body_mesh"), each.get(&"_fx"))
	there._tell_due()
	told.clear()
	var tail := copy.flair.get(&"_tail") as Node3D
	var point := Vector3(3.0, 1.0, 4.0)
	boss.flair.sting(point, 1.0)
	there._tell_due()
	await _told_out()
	_pass_on()
	assert_true(tail != null and tail.get(&"_aiming") and (tail.get(&"_point") as Vector3).distance_to(point) < 0.01, "the sting goes for the same point there")
	_as(CoopMode.Role.SERVER)
	boss.flair.sting(point, 0.5)
	for i in 10:
		boss.flair.sting_rest()
	assert_true(_limbs(&"sting_rest").size() == 1, "a tail told to rest every tick is told once (%d)" % _limbs(&"sting_rest").size())
	_pass_on()
	assert_true(tail != null and not tail.get(&"_aiming"), "after a sting of the same tick it rests there")
	_as(CoopMode.Role.SERVER)
	for i in 10:
		boss.flair.sting_trail()
	assert_true(_limbs(&"sting_trail").size() == 1, "and so is one that trails behind")
	_pass_on()
	_as(CoopMode.Role.SERVER)
	boss.flair.sting(point, 1.0)
	boss.flair.sting_rest()
	assert_true(_limbs(&"sting").size() == 1 and _limbs(&"sting_rest").size() == 1, "the next sting is told whole")
	_pass_on()
	assert_true(tail != null and not tail.get(&"_aiming"), "and the tail rests again there")

	_as(CoopMode.Role.SERVER)
	var hunt := boss.get(&"_hunt") as CentipedeHunt
	boss.set(&"_move", SkeletalCentipede.MOVE_HUNT)
	hunt.begin()
	hunt.call(&"_listen", 0.0)
	(hunt.get(&"_meter") as BossMeter).set_fill(0.6)
	hero.remove_from_group(&"commander")
	victim.add_to_group(&"commander")
	victim.global_position = copy.global_position + Vector3(5.0, 0.0, 0.0)
	_tell_state(pair)
	_as(CoopMode.Role.CLIENT)
	copy.roll_along(1.0 / 60.0)
	var seen := copy.get(&"_hunt") as CentipedeHunt
	var night := seen.get(&"_night") as CentipedeNight
	var meter := seen.get(&"_meter") as BossMeter
	assert_true(night != null and not night.is_closing(), "the night of the hunt falls there")
	assert_true(meter != null and is_equal_approx(meter.fill(), 0.6), "with the bar to stand still by")
	assert_true(night != null and (night.get(&"_spots") as Array).any(func(spot: Array) -> bool:
		return (spot[0] as Vector3).distance_to(victim.global_position + Vector3.UP) < 0.1), "and the player's own commander stays lit")
	victim.remove_from_group(&"commander")
	hero.add_to_group(&"commander")
	_as(CoopMode.Role.SERVER)
	hunt.cut()
	boss.set(&"_move", &"")
	_tell_state(pair)
	assert_true(seen.get(&"_night") == null and seen.get(&"_meter") == null, "the night and the bar go with the hunt")

	_as(CoopMode.Role.SERVER)
	there._tell_due()
	told.clear()
	var blades := boss.get(&"_fx") as CentipedeFx
	blades.play_slash(&"la1_vfx", 1.0)
	_pass_on()
	var copied := copy.get(&"_fx") as CentipedeFx
	assert_true((copied.get(&"_vfx_player") as AnimationPlayer).assigned_animation == &"la1_vfx", "the blades cut the same way there")
	_as(CoopMode.Role.SERVER)
	blades.stop_all()
	there._tell_due()
	assert_true(told.size() == 1, "stopping everything is one word (%s)" % [told])
	_pass_on()

	_as(CoopMode.Role.SERVER)
	var voice: Node = boss.get(&"_sfx")
	var calls: Array[Array] = [[&"roar"], [&"slash", true], [&"coil"], [&"roll", 0.8], [&"end_motion"], [&"spit"], [&"splash"],
			[&"stop_move"], [&"break_armor"]]
	var untold: Array[StringName] = []
	for call_of: Array in calls:
		_as(CoopMode.Role.SERVER)
		there._tell_due()
		told.clear()
		voice.callv(call_of[0], call_of.slice(1))
		there._tell_due()
		if told.size() != 1:
			untold.append(call_of[0])
		_pass_on()
	assert_true(untold.is_empty(), "each sound of it is told once (%s)" % [untold])

	_as(CoopMode.Role.CLIENT)
	copy.follow_phase(&"EXPOSED")
	assert_true(not (copy.flair.get(&"_embers") as CPUParticles3D).emitting, "the word of the phase alone takes no plates off")
	copy.drop_armour(false)
	assert_true((copy.flair.get(&"_embers") as CPUParticles3D).emitting, "the plates fly there as the armour goes")

	_as(CoopMode.Role.SERVER)
	boss.set(&"_move", SkeletalCentipede.MOVE_HUNT)
	hunt.begin()
	hunt.call(&"_listen", 0.0)
	_tell_state(pair)
	_as(CoopMode.Role.CLIENT)
	copy.is_dead = true
	copy.call(&"_play_death_anim")
	assert_true(seen.get(&"_night") == null and seen.get(&"_meter") == null, "a boss that falls in its hunt leaves no night behind")
	assert_true(victim.hurts == 0, "none of it hurts anybody there")
	_as(CoopMode.Role.SERVER)
	hunt.cut()
	await _done(pair)


func _limbs(method: StringName) -> Array:
	return told.filter(func(what: Array) -> bool: return what[0] == "limb" and what[2] == method)
#endregion


#region Effects with calls in a row, things that run by themselves, the Duelist, eggs, stakes and voices
func test_chained_calls_there() -> void:
	var look := DemonFxLook.new()
	told.clear()
	_as(CoopMode.Role.SERVER)
	var rupture := AbyssRupture.burst(self, Vector3(3.0, 0.0, 0.0), 3.0, 5, look).with_stones(3, 4).smoulder(1.6)
	var rift := DragonRift.burst(self, Vector3(-9.0, 0.0, 0.0), 3.0, 5, look).with_stones(3, 4)
	await _told_out()
	var effects := told.filter(func(what: Array) -> bool: return what[0] == "fx")
	assert_true(effects.size() == 2 and effects[0][5].size() == 2 and effects[1][5].size() == 1,
			"a rupture and a rift are each told once, with what was added to them (%d)" % effects.size())
	_pass_on()
	var cracks := _copies("abyss_rupture.gd")
	assert_true(cracks.size() == 2 and _count(cracks[0]) == _count(rupture) and _count(cracks[1]) == _count(rift), "they have as much in them there")

	_as(CoopMode.Role.SERVER)
	var from := Marker3D.new()
	var to := Marker3D.new()
	add_child(from)
	add_child(to)
	from.global_position = Vector3(1.0, 1.0, 0.0)
	to.global_position = Vector3(4.0, 1.0, 0.0)
	var beam := DemonBeam.link(self, from, to, look, 30.0)
	await _told_out()
	beam.set_lifts(Vector3.UP, Vector3.UP)
	beam.snap_off()
	await _told_out()
	_pass_on()
	var beams := _copies("demon_beam.gd")
	assert_true(beams.size() == 1 and beams[0].get(&"_left") < 1.0, "a thread snaps there too")

	for name: String in ["black_dragon", "shadow_dragon"]:
		_as(CoopMode.Role.SERVER)
		var pair := _pair(DEMONS % [name, name])
		await _told_out()
		told.clear()
		var boss := pair[0] as DemonBoss
		var script := "dragon_streams.gd" if name == "black_dragon" else "umbra_smoke.gd"
		if name == "black_dragon":
			(boss.get(&"_shown") as Array).append(DragonStreams.draw_in(boss, 5.0, look, 3.0, 8))
		else:
			boss.call(&"_lend_free", UmbraSmoke.puff(self, Vector3(2.0, 1.0, 2.0), 6, 1.0, 1.0, look, Vector3.UP, 9.0))
		await _told_out()
		_pass_on()
		# The black streams hang on the dragon's copy, the shadow smoke lies on the field.
		var drawn := _copies(script) + pair[1].find_children("*", "", true, false).filter(func(node: Node) -> bool:
			return node.get_script() != null and CoopScenery.script_of(node).ends_with(script))
		_as(CoopMode.Role.SERVER)
		boss.call(&"_drop_pictures" if name == "black_dragon" else &"_take_back")
		await _told_out()
		_pass_on()
		assert_true(drawn.size() >= 1 and drawn.all(func(node: Variant) -> bool:
			return not is_instance_valid(node) or (node as Node).is_queued_for_deletion() or not (node as Node3D).is_visible_in_tree()),
				"%s: what a cut move takes back here is gone there" % name)
		await _done(pair)
	_as(CoopMode.Role.SERVER)
	from.queue_free()
	to.queue_free()
	if has_node(^"AbyssPool"):
		get_node(^"AbyssPool").queue_free()
	await _done([])


func test_self_running_there() -> void:
	told.clear()
	_as(CoopMode.Role.SERVER)
	var ring: Node3D = (load("res://entities/enemy/demon/boss/sacrifice_hierophant/rite_ring.gd") as GDScript).new()
	add_child(ring)
	ring.call(&"write", 3.0, 1.0)
	await _told_out()
	ring.call(&"knock")
	ring.call(&"close")
	await _told_out()
	_pass_on()
	var rings := _copies("rite_ring.gd")
	assert_true(rings.size() == 1 and is_equal_approx(rings[0].get(&"_metres"), 3.0), "a ring that lasts for ever is there")
	assert_true(rings.size() == 1 and rings[0].get(&"_left") <= 0.0, "and closes with the server's")
	_as(CoopMode.Role.SERVER)
	ring.queue_free()
	await _told_out()
	_pass_on()
	assert_true(_copies("rite_ring.gd").is_empty(), "and is gone with it")

	_as(CoopMode.Role.SERVER)
	var stain := (load(DEMONS % ["shadow_dragon", "shadow_stain"]) as PackedScene).instantiate() as ShadowStain
	add_child(stain)
	stain.spread(2.0, 5.0)
	stain.close_from(6.0, 1.0)
	await _told_out()
	_pass_on()
	var stains := _copies("shadow_stain.gd")
	assert_true(stains.size() == 1 and stains[0].get(&"_close_time") > 0.0, "a call of the same tick as the making is not lost")
	_as(CoopMode.Role.SERVER)
	stain.queue_free()
	await _done([])


func test_duelist_eggs_and_stakes_there() -> void:
	var pair := _pair(DEMONS % ["abyss_duelist", "abyss_duelist"])
	await _told_out()
	told.clear()
	var boss := pair[0] as AbyssDuelist
	var copy := pair[1] as AbyssDuelist
	boss.call(&"_show_bar", 4.0)
	await _told_out()
	_pass_on()
	var sword := boss.own().sword_scene.instantiate() as DemonProp
	add_child(sword)
	_as(CoopMode.Role.CLIENT)
	copy.roll_along(2.0)
	assert_true(is_instance_valid(copy.get(&"_bar")) and is_equal_approx(copy.get(&"_bar_age"), 2.0), "the channel's bar fills there")
	assert_true(sword.get_node(^"Model").has_node(^"Steel"), "and a planted sword gets its steel")
	_as(CoopMode.Role.SERVER)
	told.clear()
	boss.call(&"_end_channel")
	_pass_on()
	assert_true(not is_instance_valid(copy.get(&"_bar")) or (copy.get(&"_bar") as Node).is_queued_for_deletion(), "the bar goes with the channel")
	_as(CoopMode.Role.SERVER)
	sword.queue_free()
	await _done(pair)

	pair = _pair(DEMONS % ["brood_queen", "dragon_egg"])
	await _told_out()
	for egg: DragonEgg in pair:
		egg.life = 10.0
	(pair[0] as DragonEgg).age = 9.0
	_tell_state(pair)
	_as(CoopMode.Role.CLIENT)
	var young := pair[1] as DragonEgg
	young._process(0.01)
	var shell: Variant = young.get(&"_shell")
	assert_true(shell != null and ShaderParams.get_param(shell, &"ripe") > 0.5, "an egg is as ripe there")
	# Its sparks and chips are the server's to show.
	young.kindle(0.01)
	var pictures := func() -> int: return find_children("*", "", true, false).filter(func(node: Node) -> bool:
		return node is AbyssSparks and (node as CPUParticles3D).one_shot and (node as CPUParticles3D).emitting).size()
	var before: int = pictures.call()
	for i in 30:
		young._process(0.05)
	assert_true(pictures.call() == before, "a copy of an egg throws no sparks of its own (%d, then %d)" % [before, pictures.call()])
	young.age = 9.1
	young.follow([9.0, 1.0, false])
	assert_true(is_equal_approx(young.age, 9.1), "and keeps its own age while the server's rounded one is close")
	young.roll_along(3.0)
	assert_true(is_instance_valid(young) and not young.is_queued_for_deletion() and not young.is_dead, "and does not hatch there")
	await _done(pair)

	pair = _pair(DEMONS % ["chained_dragon", "dragon_chain"])
	await _told_out()
	told.clear()
	var stake := pair[0] as DragonStake
	stake.dragon = null
	stake.call(&"_crack")
	_pass_on()
	assert_true((pair[1].get(&"_lean") as Vector3).is_equal_approx(stake.get(&"_lean")), "a struck stake stands as crooked there")
	assert_true(victim.hurts == 0, "none of it hurts anybody there")
	await _done(pair)


## A breath that runs out ends on both sides; only the server sounds its end, and the player hears that.
func _end_of_the_breath_is_heard_once() -> void:
	var pair := _pair(DEMONS % ["black_dragon", "black_dragon"])
	var voice := pair[0].get_node(^"Voices")
	var there_voice := pair[1].get_node(^"Voices")
	_as(CoopMode.Role.SERVER)
	voice.call(&"pour", 0.2)
	_pass_on()
	_as(CoopMode.Role.CLIENT)
	there_voice.call(&"_process", 1.0)
	var alone: bool = there_voice.get(&"_loop_left") == INF
	_as(CoopMode.Role.SERVER)
	told.clear()
	voice.call(&"_process", 1.0)
	var ends := told.filter(func(what: Array) -> bool: return what[0] == "limb" and what[2] == &"hear" and what[3][0] == &"breath_end")
	assert_true(alone and ends.size() == 1, "a breath that runs out is ended for the player by the server alone (%d)" % ends.size())
	for unit in pair:
		unit.queue_free()
	_units.clear()


func test_voices_and_camera_there() -> void:
	var told_each: Array[String] = []
	for row: Array in [["black_dragon", [[&"rage"], [&"pour", 1.0], [&"loop", &"fire_loop"], [&"end_loop"], [&"hush"]]],
			["shadow_dragon", [[&"pour", true], [&"hush"]]], ["brood_queen", [[&"wind", true]]]]:
		var pair := _pair(DEMONS % [row[0], row[0]])
		var voice := pair[0].get_node_or_null(^"Voices" if row[0] == "black_dragon" else ^"Voice")
		for call_of: Array in row[1]:
			_as(CoopMode.Role.SERVER)
			told.clear()
			if voice != null:
				voice.callv(call_of[0], call_of.slice(1))
			if told.filter(func(what: Array) -> bool: return what[0] == "limb").size() != 1:
				told_each.append("%s.%s" % [row[0], call_of[0]])
			_pass_on()
		_as(CoopMode.Role.SERVER)
		for unit in pair:
			unit.queue_free()
		_units.clear()
	assert_true(told_each.is_empty(), "each loop and cry of the dragons is told once (%s)" % [told_each])
	_end_of_the_breath_is_heard_once()
	var relay := CoopRelay.new()
	relay.listen()
	var caught: Array[Array] = []
	relay.caught.connect(func(index: int, args: Array) -> void: caught.append([index, args]))
	var kicks: Array[Vector3] = []
	var hear := func(push: Vector3) -> void: kicks.append(push)
	EventBus.camera_kick_requested.connect(hear)
	EventBus.camera_kick_requested.emit(Vector3(0.0, 0.0, 1.5))
	relay.muted = true
	if not caught.is_empty():
		relay.replay(caught[0][0], caught[0][1])
	assert_true(caught.size() == 1 and kicks.size() == 2 and kicks[1].is_equal_approx(Vector3(0.0, 0.0, 1.5)), "a kick of the camera is passed on")
	EventBus.camera_kick_requested.disconnect(hear)
	relay.free()
#endregion
