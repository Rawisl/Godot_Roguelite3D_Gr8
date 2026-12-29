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
	await test_cave()
	await test_centipede()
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
