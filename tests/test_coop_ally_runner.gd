extends Node3D
## Automated test runner for what one player sees of the other in a co-op run:
## - each of the skills, at both tiers, plays its effect from the other player's fox, and neither hurts a unit nor
##   passes for a cast of the local commander
## - damage dealt elsewhere shows on a unit as a number, on its bar and as a flash, and damage of one's own only once
## - the other fox holds that player's weapon, trails its sword and leaves the ground in a leap
## - with every weapon it holds, carries, cuts and strikes the ground as that player's own commander does, keeping the
##   pace of that player's clip
## - the other player's passive cards run beside that fox as that player's would, and do nothing but look
## - in the room the owner starts the run, and only the owner gives it up
## About half a minute.

const COMMANDER := preload("res://entities/commander/commander.tscn")
const GRUNT := preload("res://entities/enemy/grunt.tscn")
const PORT := 8794
const WEAPON_DIR := "res://data/weapons"
## Seconds between two marks the server sends.
const MARK_GAP := 1.0 / 15.0
const IDLE := &"general/Idle_A"

var passes: int = 0
var fails: int = 0
var _own_casts := 0
var _shakes := 0


## Counts what a copy of a unit would send to the server.
class Wire extends Node:
	var sent := 0

	func send_effect(_packet: PackedByteArray) -> void:
		sent += 1

	func send_hit(_id: int, _info: DamageInfo) -> void:
		sent += 1

	func send_taunt(_id: int, _seconds: float) -> void:
		sent += 1

	## [card, move, args] of each move a card of this player told.
	var moves: Array = []

	func tell_card(card: StringName, move: StringName, args: Array) -> void:
		moves.append([card, move, args])


func _ready() -> void:
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = WorldBoundaryShape3D.new()
	floor_body.add_child(shape)
	add_child(floor_body)
	var camera := Camera3D.new()
	camera.position = Vector3(0.0, 14.0, 12.0)
	camera.rotation_degrees.x = -50.0
	add_child(camera)
	EventBus.skill_cast.connect(func(_id: StringName, _s: int, _l: int, _o: Vector3, _r: float) -> void: _own_casts += 1)
	EventBus.screen_shake_requested.connect(func(_i: float, _s: StringName) -> void: _shakes += 1)
	await test_skills()
	await test_hits()
	await test_passives()
	await test_card_looks()
	await test_card_moves()
	await test_weapon_swings()
	await test_ally_swords()
	await test_ally_sword_lightning()
	await test_ally_sword_fields()
	await test_ally_cut_sounds()
	await test_ally_every_sword()
	await test_ally_sword_pace()
	await test_ally_sword_forms()
	await test_marks_from_snapshots()
	await test_spell_snatching()
	await test_spirit_foxes()
	await test_dash_trail()
	await test_room()
	print("TEST SUMMARY: %d PASSED, %d FAILED" % [passes, fails])
	get_tree().quit(0 if fails == 0 else 1)


func assert_true(cond: bool, test_name: String) -> void:
	if cond:
		passes += 1
		print("  [PASS] %s" % test_name)
	else:
		fails += 1
		printerr("  [FAIL] %s" % test_name)


func _pose(more := {}) -> Dictionary:
	var pose := {"velocity": Vector3.ZERO, "aim": Vector3(4.0, 0.0, 0.0), "lift": Vector3.ZERO, "weapon": 0, "clip": 255, "phase": 0.0,
		"hp": 80, "max_hp": 100, "flags": 0}
	pose.merge(more, true)
	return pose


func _copy_of_unit(at: Vector3, wire: Node) -> CoopPuppet:
	var unit := GRUNT.instantiate() as Enemy
	add_child(unit)
	unit.global_position = at
	var puppet := CoopPuppet.new()
	puppet.setup(unit, 7, wire)
	return puppet


func test_skills() -> void:
	print("[TEST] the other player's skills")
	var me := COMMANDER.instantiate() as CharacterBody3D
	me.position = Vector3(-9.0, 0.0, 0.0)
	add_child(me)
	var ally := CoopAlly.new()
	add_child(ally)
	ally.setup(1, "Ban")
	ally.show_pose(Vector3.ZERO, PI * 0.5, _pose())
	var wire := Wire.new()
	add_child(wire)
	var puppets: Array[CoopPuppet] = [_copy_of_unit(Vector3(2.0, 0.0, 0.0), wire), _copy_of_unit(Vector3(4.0, 0.0, 0.5), wire)]
	await get_tree().physics_frame
	await get_tree().physics_frame
	var health: int = me.get(&"health").hp
	var silent := PackedStringArray()
	# Once more with a sword of an element, whose own cuts the slashing skills borrow.
	for weapon: StringName in [&"sword_base", &"frost"]:
		ally.show_pose(Vector3.ZERO, PI * 0.5, _pose({"weapon": CoopProtocol.WEAPONS.find(weapon)}))
		for data in SkillRunner.SKILLS:
			for high: bool in [false, true]:
				var before := _things(ally)
				ally.fx.cast(data.id, 1, high)
				# Some start their effect a moment later, or take the place of the last one.
				var is_new := func() -> bool: return _things(ally).any(func(id: int) -> bool: return not id in before)
				var shows := false
				for frame in 14:
					await get_tree().physics_frame
					shows = shows or is_new.call()
				if data.id == &"sky_blade":
					await get_tree().create_timer(SkyBladeSkill.DEFAULT_CUT + 0.2).timeout
					shows = shows or is_new.call()
				if not shows:
					silent.append("%s %s %s" % [weapon, data.id, high])
	assert_true(silent.is_empty(), "all %d skills show at both tiers, with a plain sword and one of an element (silent: %s)" % [SkillRunner.SKILLS.size(), silent])
	await get_tree().create_timer(9.0).timeout
	assert_true(wire.sent == 0, "none of them touches a unit (%d did)" % wire.sent)
	assert_true(puppets.all(func(p: CoopPuppet) -> bool: return p.enemy.health.hp == p.enemy.health.max_hp), "nor takes HP off one here")
	assert_true(_own_casts == 0 and me.get(&"health").hp == health, "none passes for a cast of the local commander")
	assert_true(_shakes == 0, "none shakes this player's camera (%d did)" % _shakes)
	assert_true(SkillActor.current == null, "afterwards the local commander acts again")

	ally.fx.cast(&"blade_tempest", 1, false)
	await get_tree().physics_frame
	var running := ally.fx._skills().size()
	EventBus.skill_cast_interrupted.emit(&"blade_tempest")
	assert_true(ally.fx._skills().size() == running, "a cast this player breaks off leaves the other one's alone")
	ally.fx.cut(&"blade_tempest", false)
	await get_tree().physics_frame
	assert_true(ally.fx._skills().size() < running, "and the other one's own cut ends it")

	(me.get(&"skill_runner") as SkillRunner).set_skill_slot(&"whirlwind", 0, 1)
	(me.get(&"skill_runner") as SkillRunner).activate(0)
	assert_true(_own_casts == 1, "a cast of one's own is still told to everybody")

	ally.show_pose(Vector3.ZERO, 0.0, _pose({"weapon": CoopProtocol.WEAPONS.find(&"frost"), "lift": Vector3(0.0, 2.5, 0.0)}))
	assert_true(is_instance_valid(ally.fx._weapon_model) and ally._model.position.y == 2.5, "it holds that player's weapon and leaves the ground in a leap")
	me.queue_free()
	ally.queue_free()
	for puppet in puppets:
		puppet.enemy.queue_free()
	await get_tree().process_frame


## What is on the field of the other player's effects, by instance.
func _things(ally: CoopAlly) -> Array:
	return ally.fx._fx.find_children("*", "", true, false).map(func(node: Node) -> int: return node.get_instance_id())


func test_hits() -> void:
	print("[TEST] damage from elsewhere")
	var server := CoopServer.new()
	var hero := CoopHeroProxy.new()
	hero.slot = 1
	add_child(hero)
	var unit := GRUNT.instantiate() as Enemy
	add_child(unit)
	unit.spawn_grace = false
	unit.health.damaged.connect(server._note_loss.bind(7))
	unit.health.take_damage(DamageInfo.new(5, Enums.DamageType.PHYSICAL))
	unit.health.take_damage(DamageInfo.new(6, Enums.DamageType.PHYSICAL))
	server._landing = true
	unit.health.take_damage(DamageInfo.new(4, Enums.DamageType.PHYSICAL, hero))
	server._landing = false
	var rows: Array = CoopProtocol.decode(CoopProtocol.hits(1, 0.0, server._lost))["rows"]
	assert_true(rows.size() == 2 and rows[0]["amount"] == 11 and rows[0]["from"] == CoopServer.NO_TARGET
			and rows[1]["amount"] == 4 and rows[1]["from"] == 1, "the server adds up what a unit lost, by whose it was (%s)" % [rows])
	unit.queue_free()

	var client := CoopClient.new()
	var wire := Wire.new()
	add_child(wire)
	var puppet := _copy_of_unit(Vector3.ZERO, wire)
	client.units[7] = puppet
	client.slot = 1
	var seen: Array = []
	puppet.enemy.health.damaged.connect(func(amount: int, _info: DamageInfo) -> void: seen.append(amount))
	client._show_hits(rows)
	assert_true(seen == [11], "a player sees what others did and not one's own twice (%s)" % [seen])
	client.slot = 0
	client._show_hits(rows)
	assert_true(seen == [11, 11, 4], "the other player sees both (%s)" % [seen])
	client.free()
	server.free()
	puppet.enemy.queue_free()
	hero.queue_free()
	await get_tree().process_frame


## A fox of the other player with this card list, and this player's commander.
func _pair(me_at: Vector3) -> Array:
	var me := COMMANDER.instantiate() as CharacterBody3D
	me.position = me_at
	add_child(me)
	var ally := CoopAlly.new()
	add_child(ally)
	ally.setup(1, "Ban")
	ally.show_pose(Vector3.ZERO, PI * 0.5, _pose())
	return [me, ally]


func _arguments(card: StringName, move: StringName, unit: Enemy) -> Array:
	var args: Array = []
	for type: int in CoopCards.types_of(card, move):
		match type:
			TYPE_OBJECT:
				args.append(unit)
			TYPE_VECTOR3:
				args.append(Vector3(2.0, 0.0, 0.0))
			TYPE_FLOAT:
				args.append(1.0)
			TYPE_INT:
				args.append(1)
			TYPE_BOOL:
				args.append(true)
	return args


func _frames(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


func test_passives() -> void:
	print("[TEST] the other player's passive cards")
	var pair := _pair(Vector3(-9.0, 0.0, 0.0))
	var me: CharacterBody3D = pair[0]
	var ally: CoopAlly = pair[1]
	var wire := Wire.new()
	add_child(wire)
	CoopMode.start(CoopMode.Role.CLIENT, wire)
	var puppets: Array[CoopPuppet] = [_copy_of_unit(Vector3(2.0, 0.0, 0.0), wire), _copy_of_unit(Vector3(4.0, 0.0, 0.5), wire)]
	await _frames(2)
	var steps := [0]
	var count_step := func(_c: StringName, _l: int, _m: int, _t: float, _k: Color) -> void: steps[0] += 1
	EventBus.card_steps_changed.connect(count_step)
	var shakes := _shakes
	var health: int = me.get(&"health").hp
	for card: StringName in CoopCards.CARDS:
		var state: Array[int] = []
		state.resize(int(CoopCards.CARDS[card]["state"]))
		ally.fx.set_cards([[card, 1, state]])
		await _frames(2)
		for move in CoopCards.moves_of(card):
			ally.fx.card_move(card, move, _arguments(card, move, puppets[0].enemy))
		await get_tree().create_timer(2.0).timeout
		var copy := ally.fx._passives.get_effect(card)
		assert_true(copy != null and copy.is_copy() and not copy.is_physics_processing(), "%s is built on the other fox as a copy" % card)
		assert_true(ally.fx._passives.fx._felt["weight"] == -1, "%s: no hit stop on this screen" % card)
	assert_true(wire.sent == 0 and wire.moves.is_empty(), "no card of the other player sends anything (%d, %d)" % [wire.sent, wire.moves.size()])
	assert_true(puppets.all(func(p: CoopPuppet) -> bool: return p.enemy.health.hp == p.enemy.health.max_hp) and me.get(&"health").hp == health,
			"nor takes HP off anybody")
	assert_true(_shakes == shakes and steps[0] == 0, "nor shakes this camera or writes on this HUD (%d, %d)" % [_shakes - shakes, steps[0]])
	assert_true(SkillActor.current == null, "afterwards the local commander acts again")

	ally.fx.set_cards([[&"kill_streak", 1, [0]]])
	await _frames(2)
	var card := ally.fx._passives.get_effect(&"kill_streak") as KillStreakPassive
	card.hit_circle(Vector3(2.0, 0.0, 0.0), 3.0, card.sword_hit_info(100.0, Vector3.FORWARD))
	assert_true(wire.sent == 0, "a circle a copy strikes reaches nobody (%d)" % wire.sent)
	var bolt := PassiveBolt.send(ally, card.sword_hit_info(100.0, Vector3.RIGHT), ally.global_position, Vector3.RIGHT, null, null)
	bolt.hits = 2
	await _frames(40)
	assert_true(wire.sent == 0, "nor does its shot (%d)" % wire.sent)
	var own := PassiveBolt.send(me, DamageInfo.new(5, Enums.DamageType.PHYSICAL, me), me.global_position, Vector3.RIGHT, null, null)
	own.distance = 14.0
	await _frames(60)
	assert_true(wire.sent > 0, "while the same shot of this player's commander does (%d)" % wire.sent)

	card._rests[0] = 1.4
	var rests: float = card._rests[0]
	await _frames(20)
	assert_true(absf((rests - card._rests[0]) - 20.0 / 60.0) < 1.5 / 60.0, "a copy ticks once a tick (%.3f s in 20)" % (rests - card._rests[0]))

	var flying := PassiveBolt.send(ally, card.sword_hit_info(100.0, Vector3.BACK), ally.global_position, Vector3.BACK, null, null)
	EventBus.commander_swing_started.emit({"combo_step": 1, "direction": Vector3.FORWARD, "reach": 2.2, "arc_deg": 120.0, "speed": 1.0, "strike_in": 0.1, "length": 0.4})
	EventBus.skill_granted.emit(&"fourth_edge", &"passive", 1, 0)
	EventBus.enemy_died.emit(&"grunt", 1, 0, 0.0, 0, Vector3.ZERO, &"HERO", true, false)
	EventBus.telegraph_started.emit(&"test", ally.global_position, 3.0, 1.0)
	EventBus.commander_died.emit()
	await _frames(2)
	assert_true(ally.fx._passives.get_effect(&"fourth_edge") == null and card.fox_count() > 0 and is_instance_valid(flying),
			"what this player swings, takes, kills or falls to changes nothing of the other's")
	assert_true((me.get(&"passive_runner") as PassiveRunner).has_card(&"fourth_edge"), "and this player's own cards still hear it")
	EventBus.telegraph_cancelled.emit(&"test", ally.global_position)

	var client := CoopClient.new()
	client.units[7] = puppets[1]
	client.slot = 0
	client.allies[1] = ally
	card._hunts.clear()
	client._show_card_move(ally, &"kill_streak", &"hunt", [999])
	client._show_card_move(ally, &"kill_streak", &"hunt", [0])
	var gone := GRUNT.instantiate() as Enemy
	client._fallen[8] = [gone, 1.0]
	gone.free()
	client._show_card_move(ally, &"kill_streak", &"hunt", [8])
	assert_true(card._hunts.is_empty(), "a move at a unit this machine does not have, or at nobody, is dropped")
	client._show_card_move(ally, &"kill_streak", &"hunt", [7])
	assert_true(card._hunts.size() == 1 and card._hunts[0]["prey"] == puppets[1].enemy, "one at a unit it has goes for that unit")
	card._rests[1] = 1.4
	client._kill_unit({"id": 7, "killer": 1, "how": CoopProtocol.DEATHS.find(&"HERO"), "by_hero": true, "by_sword": true})
	assert_true(is_equal_approx(card._rests[1], 1.4 - card.value(&"kill_cut")), "the other player's kill brings its foxes on (%.2f from 1.40)" % card._rests[1])
	card._hunts.clear()
	client._show_card_move(ally, &"kill_streak", &"hunt", [7])
	assert_true(card._hunts.size() == 1, "a unit that has just died is still found")
	client.free()

	var sender := CoopClient.new()
	var line := PartyLine.new()
	sender.transport.free()
	sender.transport = line
	var told := _copy_of_unit(Vector3(6.0, 0.0, 0.0), wire)
	sender.tell_card(&"kill_streak", &"hunt", [told.enemy])
	var lone := GRUNT.instantiate() as Enemy
	sender.tell_card(&"kill_streak", &"hunt", [lone])
	sender.tell_card(&"kill_streak", &"counter", [Vector3(1.0, 0.0, 1.0)])
	assert_true(line.sent.size() == 2 and line.sent[0]["args"] == [7] and line.sent[1]["move"] == &"counter",
			"a move goes out with the number of its unit, one at a unit the others lack does not (%s)" % [line.sent])
	lone.free()
	sender.free()
	line.free()

	(me.get(&"passive_runner") as PassiveRunner).set_card_level(&"kill_streak", 1)
	var mine := (me.get(&"passive_runner") as PassiveRunner).get_effect(&"kill_streak") as KillStreakPassive
	mine.hunt(puppets[0].enemy)
	assert_true(wire.moves == [[&"kill_streak", &"hunt", [puppets[0].enemy]]], "one pounce of this player's fox is told once (%s)" % [wire.moves])
	CoopMode.stop()
	mine.hunt(puppets[0].enemy)
	assert_true(wire.moves.size() == 1, "and alone nothing is told")

	# Through the client's own way out: a card the others are not told of yet still marks what it answers here.
	var out := CoopClient.new()
	var pipe := PartyLine.new()
	out.transport.free()
	out.transport = pipe
	CoopMode.start(CoopMode.Role.CLIENT, out)
	var runner := me.get(&"passive_runner") as PassiveRunner
	var marked := 0
	for data in PassiveRunner.PASSIVES:
		runner.set_card_level(data.id, 1)
		runner.fx._counter_at = -INF
		runner.get_effect(data.id).counter_foe(puppets[0].enemy)
		marked += int(runner.fx._counter_at > -INF)
	CoopMode.stop()
	assert_true(marked == PassiveRunner.PASSIVES.size(), "every card still marks what it answers (%d of %d)" % [marked, PassiveRunner.PASSIVES.size()])
	assert_true(pipe.sent.size() == CoopCards.CARDS.size() and pipe.sent.all(func(packet: Dictionary) -> bool: return CoopCards.CARDS.has(packet.get("card", &""))),
			"only a card the others are shown says so, in a packet the server can read (%d sent)" % pipe.sent.size())
	pipe.sent.clear()
	out.tell_card(&"no_such_card", &"counter", [Vector3.ZERO])
	out.tell_card(&"frost_edge", &"no_such_move", [])
	assert_true(pipe.sent.is_empty(), "and nothing is sent for a card or a move with no place on the wire")
	out.free()
	pipe.free()
	EventBus.card_steps_changed.disconnect(count_step)
	me.queue_free()
	ally.queue_free()
	for puppet in puppets:
		puppet.enemy.queue_free()
	told.enemy.queue_free()
	wire.queue_free()
	await get_tree().create_timer(0.5).timeout


## A fresh copy of card on the other fox holding state, and no other card. The runner and its looks stay.
func _held(ally: CoopAlly, card: StringName, state: Array = []) -> PassiveEffect:
	if ally.fx._passives != null:
		ally.fx._passives.reset()
		ally.fx._cards = []
	ally.fx.set_cards([[card, 1, state]])
	return ally.fx._passives.get_effect(card)


## The shock rings that show from now for that many ticks, each counted once.
func _rings(looks: PassiveCardFx, ticks: int) -> int:
	var seen := {}
	for i in ticks + 1:
		for piece: Dictionary in looks.bursts._thrown.get(&"shock", {"pieces": []})["pieces"]:
			seen[piece["seed"]] = true
		if i < ticks:
			await get_tree().physics_frame
	return seen.size()


func _shots(ally: CoopAlly) -> Array:
	return ally.get_parent().get_children().filter(func(node: Node) -> bool: return node is PassiveBolt and node.caster == ally)


func test_card_looks() -> void:
	print("[TEST] what the other player's cards show")
	var pair := _pair(Vector3(-9.0, 0.0, 0.0))
	var me: CharacterBody3D = pair[0]
	var ally: CoopAlly = pair[1]
	var wire := Wire.new()
	add_child(wire)
	CoopMode.start(CoopMode.Role.CLIENT, wire)
	var unit := _copy_of_unit(Vector3(3.0, 0.0, 0.0), wire)
	var other := _copy_of_unit(Vector3(4.0, 0.0, 1.0), wire)
	await _frames(2)

	# What it has gathered, shown at once to somebody who joins in the middle, and kept until the owner says otherwise.
	var card := _held(ally, &"aftershock", [2])
	var looks := ally.fx._passives.fx
	assert_true(is_equal_approx(looks._feet_target, 2.0 / card.value(&"hits")), "Aftershock: the cracks reach as far as its swings (%.2f)" % looks._feet_target)
	card = _held(ally, &"fourth_edge", [0, 1])
	assert_true(is_equal_approx(looks._growth_goal, 0.35 * (card.value(&"swings") - 1.0)) and looks._ready_to_go,
			"Guard Breaker: a primed blade is at its longest and ready (%.2f)" % looks._growth_goal)
	card = _held(ally, &"frost_edge", [2])
	await _frames(2)
	assert_true(looks.props.shards._pieces.size() == 2, "Frost Circle: two shards turn (%d)" % looks.props.shards._pieces.size())
	card = _held(ally, &"soul_harvest", [3])
	await _frames(2)
	assert_true(looks.props.souls._pieces.size() == 3, "Soul Snatcher: three souls turn (%d)" % looks.props.souls._pieces.size())
	card = _held(ally, &"spell_echo", [5])
	var hung := looks.props.blades._pieces.map(func(piece: Dictionary) -> bool: return float(piece["age"]) >= 0.0)
	assert_true(hung == [true, false, true], "Spell Snatcher: the small and the big blade hang (%s)" % [hung])
	card = _held(ally, &"elemental_resonance", [int(_held(ally, &"elemental_resonance", [0, 0, 0, 0]).value(&"charge_hits")), 1, 0, 0])
	var orbs: Dictionary = looks.props.orbs._state
	assert_true(orbs["filled"] == [1.0, 1.0] and not orbs["joined"], "Elemental Resonance: both orbs are full (%s)" % [orbs])
	var drifted: Array = []
	for one: Array in [[&"aftershock", [2]], [&"fourth_edge", [1, 0]], [&"frost_edge", [1]], [&"soul_harvest", [3]], [&"spell_echo", [0]],
			[&"elemental_resonance", [0, 0, 1, 0]], [&"elemental_resonance", [0, 0, 0, 1]], [&"kill_streak", [1]], [&"kill_streak", [0]]]:
		card = _held(ally, one[0], one[1])
		# Nor does a kill or a hit of the owner change it.
		ally.fx.on_kill()
		ally.fx._swing(0)
		ally.fx.strike(unit.enemy)
		for i in 100:
			ally.fx._passives._physics_process(0.1)
		if card.pack_state() != one[1]:
			drifted.append([one[0], card.pack_state()])
	assert_true(drifted.is_empty(), "a copy left alone for 10 s holds what it was told (%s)" % [drifted])

	# A sword that strikes with two damage types is told of twice.
	ally.fx.set_cards([[&"frost_edge", 1, [3]], [&"spirit_charge", 1, []]])
	var frost := ally.fx._passives.get_effect(&"frost_edge") as FrostEdgePassive
	var spirit := ally.fx._passives.get_effect(&"spirit_charge") as SpiritChargePassive
	ally.fx._swing(0)
	ally.fx.strike(unit.enemy)
	ally.fx.strike(unit.enemy)
	assert_true(frost.layers_of(unit.enemy) == 1 and spirit.swords_in(unit.enemy) == 1,
			"one swing that hits twice leaves one layer and one sword (%d, %d)" % [frost.layers_of(unit.enemy), spirit.swords_in(unit.enemy)])
	for i in 4:
		ally.fx._swing(i + 1)
		ally.fx.strike(unit.enemy)
	var stacks := int(frost.value(&"stacks"))
	assert_true(frost.layers_of(unit.enemy) == stacks - 1, "a copy stops short of freezing (%d of %d)" % [frost.layers_of(unit.enemy), stacks])
	assert_true(spirit.swords_in(unit.enemy) >= int(spirit.value(&"swords")), "and its swords wait for the word to burst")
	ally.fx.card_move(&"frost_edge", &"freeze", [unit.enemy, true])
	var ice: Dictionary = looks.props.shards._cold[unit.enemy.get_instance_id()]
	assert_true(frost.layers_of(unit.enemy) == 0 and ice["slam"] >= 0.0 and is_equal_approx(ice["stay"], frost.value(&"freeze")),
			"then the ice closes and stands as long as the freeze")
	ally.fx.card_move(&"frost_edge", &"freeze", [other.enemy, false])
	assert_true(looks.props.shards._cold[other.enemy.get_instance_id()]["stay"] == 0.0, "on a unit the freeze does not hold, no ice stands")
	ally.fx.card_move(&"spirit_charge", &"burst", [unit.enemy, int(spirit.value(&"swords"))])
	ally.fx._swing(0)
	ally.fx.strike(unit.enemy)
	assert_true(spirit.swords_in(unit.enemy) == 0, "the hit that burst them, told after the burst, sticks nothing")
	await get_tree().create_timer(0.3).timeout
	ally.fx._swing(1)
	ally.fx.strike(unit.enemy)
	assert_true(spirit.swords_in(unit.enemy) == 1, "the next one does")

	_held(ally, &"frost_edge", [3])
	ally.fx.card_move(&"frost_edge", &"strike_lunge", [unit.enemy])
	assert_true(looks.props.shards._pieces.size() == 2, "a shard that flies at a lunge leaves two (%d)" % looks.props.shards._pieces.size())

	_held(ally, &"aftershock", [0])
	ally.fx.card_move(&"aftershock", &"blast", [Vector3(3.0, 0.0, 0.0)])
	assert_true(looks._cracks.size() == 1, "Aftershock: the ground breaks where the owner's did")
	_held(ally, &"corpse_blast")
	looks.bursts.clear()
	ally.fx.card_move(&"corpse_blast", &"gather", [Vector3(3.0, 0.0, 0.0), 100.0, 1.0])
	assert_true(await _rings(looks, 6) == 0, "Cleansing Fire: the body draws in first")
	assert_true(await _rings(looks, 30) == 1, "and then opens in fire")
	_held(ally, &"fourth_edge", [0, 0])
	ally.fx.card_move(&"fourth_edge", &"fire", [Vector3.RIGHT])
	assert_true(_shots(ally).size() == 1, "Guard Breaker: its wave flies from the other fox")
	assert_true(ally.fx._passives.fx.skill_effects() == ally.fx._fx, "in the colours of that fox's sword")
	await get_tree().create_timer(1.0).timeout

	_held(ally, &"soul_harvest", [0])
	looks.bursts.clear()
	for i in 3:
		ally.fx.card_move(&"soul_harvest", &"send_soul", [i, 3, unit.enemy])
	var places := _shots(ally).map(func(bolt: PassiveBolt) -> Vector2:
		return Vector2(bolt.global_position.x - ally.global_position.x, bolt.global_position.z - ally.global_position.z))
	assert_true(places.size() == 3 and places.all(func(at: Vector2) -> bool: return absf(at.length() - 0.8) < 0.01) \
			and absf((places[0] as Vector2).distance_to(places[1]) - (places[1] as Vector2).distance_to(places[2])) < 0.01,
			"Soul Snatcher: the souls leave evenly round the fox, whatever it holds by then (%s)" % [places])
	await get_tree().create_timer(1.0).timeout
	# By itself: a soul that strikes throws a ring of its own.
	looks.bursts.clear()
	ally.fx.card_move(&"soul_harvest", &"open_out", [])
	var rings: int = await _rings(looks, 20)
	assert_true(rings == 2, "one burst of light opens, a ring and its echo (%d)" % rings)

	# A cast broken before the copy's blade arrives.
	_held(ally, &"spell_echo", [7])
	looks.bursts.clear()
	ally.fx.card_move(&"spell_echo", &"fire", [0, Vector3.RIGHT, unit.enemy, true])
	ally.fx.card_move(&"spell_echo", &"shatter", [unit.enemy])
	rings = await _rings(looks, 60)
	assert_true(rings == 1, "Spell Snatcher: the broken cast shows once (%d)" % rings)
	unit._status |= CoopProtocol.UNIT_CHANNELING
	looks.bursts.clear()
	ally.fx.card_move(&"spell_echo", &"fire", [0, Vector3.RIGHT, unit.enemy, true])
	rings = await _rings(looks, 60)
	assert_true(rings == 0, "and the copy's blade does not say so by itself (%d)" % rings)
	unit._status = 0

	ally.fx.set_cards([[&"perfect_rhythm", 1, []]])
	ally.fx._swing(0)
	var band := ally.fx._trail.support_color
	looks.bursts.clear()
	ally.fx.card_move(&"perfect_rhythm", &"shine", [0.12])
	ally.fx._swing(1)
	assert_true(ally.fx._trail.support_color == looks.rhythm_color and looks._swing["color"] == looks.rhythm_color, "Riposte: the swing turns gold")
	ally.fx.strike(unit.enemy)
	ally.fx.strike(other.enemy)
	rings = await _rings(looks, 30)
	assert_true(rings == 1, "and its hit flashes once (%d)" % rings)
	ally.fx._swing(2)
	assert_true(ally.fx._trail.support_color == band, "the next swing has the sword's own colour")
	ally.fx.card_move(&"perfect_rhythm", &"riposte", [unit.enemy, 100.0])
	# The cuts come a moment later, counted in drawn frames, which a busy machine has fewer of than ticks.
	var is_cut := func() -> bool: return looks.bursts._live.any(func(entry: Dictionary) -> bool: return entry["key"] == &"parry_cut")
	var left := 0.5
	while left > 0.0 and not is_cut.call():
		await get_tree().process_frame
		left -= get_process_delta_time()
	assert_true(is_cut.call(), "a parry cuts across the attacker")

	_held(ally, &"elemental_resonance", [0, 0, 0, 0])
	ally.fx.card_move(&"elemental_resonance", &"start", [])
	looks.bursts.clear()
	ally.fx.card_move(&"elemental_resonance", &"burst_at", [Vector3(3.0, 0.0, 0.0), Vector3.RIGHT])
	rings = await _rings(looks, 60)
	var resonance := ally.fx._passives.get_effect(&"elemental_resonance") as ElementalResonancePassive
	assert_true(looks.props.orbs._state["joined"] and resonance.is_active() and rings >= 2,
			"Elemental Resonance: it joins its orbs and bursts, the bursts spreading by themselves (%d)" % rings)
	assert_true(wire.sent == 0 and wire.moves.is_empty(), "and none of it reaches the server (%d, %d)" % [wire.sent, wire.moves.size()])

	CoopMode.stop()
	me.queue_free()
	ally.queue_free()
	unit.enemy.queue_free()
	other.enemy.queue_free()
	wire.queue_free()
	await get_tree().create_timer(0.5).timeout


## Each card of this player does its thing, and the other machine gets it as it went over the line.
func test_card_moves() -> void:
	print("[TEST] what this player's cards tell of")
	var pair := _pair(Vector3(1.0, 0.0, 0.0))
	var me: CharacterBody3D = pair[0]
	var ally: CoopAlly = pair[1]
	me.set_physics_process(false)
	var wire := Wire.new()
	add_child(wire)
	var sender := CoopClient.new()
	var line := PartyLine.new()
	sender.transport.free()
	sender.transport = line
	var receiver := CoopClient.new()
	var unit := _copy_of_unit(Vector3(3.0, 0.0, 0.0), wire)
	receiver.units[7] = unit
	await _frames(2)
	CoopMode.start(CoopMode.Role.CLIENT, sender)
	var runner := me.get(&"passive_runner") as PassiveRunner
	runner.reset()
	var swing := {"combo_step": 2, "direction": Vector3.FORWARD, "reach": 2.2, "arc_deg": 120.0, "speed": 1.0, "strike_in": 0.1,
			"length": 0.4, "rhythm_gap": 0.0, "rushed": false}
	var does := {
		&"aftershock": func(card: AftershockPassive) -> void:
			card.charge = int(card.value(&"hits")) - 1
			card.on_sword_hit(1, Vector3.FORWARD, [unit.enemy]),
		&"corpse_blast": func(card: CorpseBlastPassive) -> void:
			unit.enemy.is_dead = true
			card.on_hit_landed(unit.enemy, card.sword_hit_info(100.0, Vector3.FORWARD))
			unit.enemy.is_dead = false,
		&"elemental_resonance": func(card: ElementalResonancePassive) -> void:
			card.hits = int(card.value(&"charge_hits"))
			card.on_skill_cast(&"test", Vector3.ZERO)
			card.on_swing_struck(1, Vector3.FORWARD),
		&"fourth_edge": func(card: FourthEdgePassive) -> void:
			card.primed = true
			card.on_swing_started(swing)
			card.on_swing_struck(1, Vector3.RIGHT),
		&"frost_edge": func(card: FrostEdgePassive) -> void:
			for i in int(card.value(&"stacks")):
				card.chill(unit.enemy)
			unit._status |= CoopProtocol.UNIT_LUNGING
			card.guard()
			unit._status = 0,
		&"perfect_rhythm": func(card: PerfectRhythmPassive) -> void:
			card.on_swing_started(swing)
			card.riposte(unit.enemy, 100.0),
		&"soul_harvest": func(card: SoulHarvestPassive) -> void:
			card.on_enemy_killed(Vector3(2.0, 0.0, 0.0))
			card.release(),
		&"spell_echo": func(card: SpellEchoPassive) -> void:
			card.on_skill_cast(&"test", Vector3.ZERO)
			card.on_sword_hit(1, Vector3.RIGHT, [unit.enemy])
			card.shatter(unit.enemy),
		&"spirit_charge": func(card: SpiritChargePassive) -> void:
			for i in int(card.value(&"swords")):
				card.on_sword_hit(1, Vector3.RIGHT, [unit.enemy]),
	}
	var expected := {
		&"aftershock": [&"blast"],
		&"corpse_blast": [&"gather"],
		&"elemental_resonance": [&"charge_magic", &"start", &"burst_at"],
		&"fourth_edge": [&"fire"],
		&"frost_edge": [&"freeze", &"strike_lunge", &"counter"],
		&"perfect_rhythm": [&"shine", &"riposte"],
		&"soul_harvest": [&"gain", &"send_soul", &"open_out"],
		&"spell_echo": [&"charged", &"fire", &"shatter"],
		&"spirit_charge": [&"burst"],
	}
	for card: StringName in does:
		unit.enemy.health.hp = unit.enemy.health.max_hp
		runner.set_card_level(card, 1)
		line.sent.clear()
		does[card].call(runner.get_effect(card))
		var told := line.sent.map(func(packet: Dictionary) -> StringName: return packet["move"])
		# A counter may come with what answers it.
		var wanted: Array = expected[card]
		var kept := told.filter(func(move: StringName) -> bool: return move != &"counter" or wanted.has(&"counter"))
		assert_true(kept == wanted, "%s tells what it does, once each (%s)" % [card, told])
		var packets := line.sent.duplicate()
		runner.remove_card(card)
		var copy := _held(ally, card, _zeros(card))
		for packet in packets:
			receiver._show_card_move(ally, card, packet["move"], packet["args"])
		assert_true(copy.is_copy() and SkillActor.current == null, "%s: the copy does the same" % card)
		await _frames(2)
	assert_true(does.size() == CoopCards.CARDS.size() - 1, "every card but the foxes is tried (%d)" % does.size())

	runner.set_card_level(&"corpse_blast", 1)
	line.sent.clear()
	unit.enemy.is_dead = true
	var fire := runner.get_effect(&"corpse_blast") as CorpseBlastPassive
	for i in 30:
		fire.on_hit_landed(unit.enemy, fire.sword_hit_info(100.0, Vector3.FORWARD))
	unit.enemy.is_dead = false
	assert_true(line.sent.size() <= CoopServer.CARD_MOVES_PER_SECOND, "thirty bodies at once stay within what the server passes on (%d)" % line.sent.size())

	CoopMode.stop()
	sender.free()
	receiver.free()
	line.free()
	me.queue_free()
	ally.queue_free()
	unit.enemy.queue_free()
	wire.queue_free()
	await get_tree().create_timer(0.5).timeout


func _zeros(card: StringName) -> Array[int]:
	var state: Array[int] = []
	state.resize(int(CoopCards.CARDS[card]["state"]))
	return state


## The clips of a whole combo with that weapon, as this player's own commander plays them.
func _combo_of(commander: CharacterBody3D, weapon_id: StringName) -> Array[StringName]:
	var path: String = CoopAllyFx.COMMANDER.WEAPON_DATA_PATH % weapon_id
	commander.call(&"_swap_weapon_model", load(path) if ResourceLoader.exists(path) else null)
	commander.call(&"_bring_up_sword_fx")
	var clips: Array[StringName] = []
	for hit in 7:
		clips.append(commander.call(&"_swing_clip", hit + 1))
	return clips


func test_weapon_swings() -> void:
	print("[TEST] swings of a weapon that moves its own way")
	var pair := _pair(Vector3(-9.0, 0.0, 0.0))
	var me: CharacterBody3D = pair[0]
	var ally: CoopAlly = pair[1]
	me.set_physics_process(false)
	var wire := Wire.new()
	add_child(wire)
	CoopMode.start(CoopMode.Role.CLIENT, wire)
	var unit := _copy_of_unit(Vector3(3.0, 0.0, 0.0), wire)
	await _frames(2)

	var lost: Array = []
	var twin: Array[StringName] = []
	var twin_id := &""
	for weapon_id: StringName in CoopProtocol.WEAPONS:
		var clips := _combo_of(me, weapon_id)
		if String(clips[0]).begins_with("combo/Twin"):
			twin = clips
			twin_id = weapon_id
		ally.fx.follow(&"idle", false, weapon_id)
		for hit in clips.size():
			ally.fx._struck[0] = true
			ally.fx.follow(clips[hit], false, weapon_id)
			var swung := ally.fx._struck.is_empty()
			# The same clip in the next frame is the same swing.
			ally.fx._struck[0] = true
			ally.fx.follow(clips[hit], false, weapon_id)
			if not swung or ally.fx._struck.is_empty() or ally.fx._step != hit:
				lost.append([weapon_id, hit, clips[hit], ally.fx._step])
	assert_true(lost.is_empty(), "with every weapon each hit of the combo is one swing, the right one (%s)" % [lost])
	var doubled: Array[StringName] = [&"a", &"b", &"c", &"b", &"d"]
	assert_true(CoopAllyFx.step_of(doubled, &"b", 2) == 3 and CoopAllyFx.step_of(doubled, &"b", 0) == 1
			and CoopAllyFx.step_of(doubled, &"b", 4) == 1 and CoopAllyFx.step_of(doubled, &"x", 0) == -1,
			"a clip that stands at two hits is taken for the one that comes next")

	assert_true(not twin.is_empty(), "a weapon swings two swords")
	# Swords, not ice: a copy of Frost Circle holds one layer until it is told of the freeze.
	ally.fx.set_cards([[&"spirit_charge", 1, []]])
	var spirit := ally.fx._passives.get_effect(&"spirit_charge") as SpiritChargePassive
	ally.fx.follow(&"idle", false, twin_id)
	for hit in 2:
		ally.fx.follow(twin[hit], false, twin_id)
		ally.fx.strike(unit.enemy)
	assert_true(spirit.swords_in(unit.enemy) == 2, "two swings of the two swords stick two swords (%d)" % spirit.swords_in(unit.enemy))

	var ice := _combo_of(me, &"frost")
	ally.fx.follow(&"idle", false, &"frost")
	for hit in 7:
		ally.fx.follow(ice[hit], false, &"frost")
	ally.fx._contact.visible = true
	var cuts: Array = []
	var spark := CutSpy.new()
	spark.cuts = cuts
	ally.fx._contact.free()
	ally.fx._contact = spark
	ally.fx.add_child(spark)
	ally.fx.strike(unit.enemy)
	var expected: Vector3 = Basis(Vector3.UP, ally.yaw) * CoopAllyFx.COMMANDER.CUT_AXIS[6]
	assert_true(cuts.size() == 1 and (cuts[0] as Vector3).is_equal_approx(expected), "the sparks of the ice sword's last blow lie along its cut (%s)" % [cuts])

	CoopMode.stop()
	me.queue_free()
	ally.queue_free()
	unit.enemy.queue_free()
	wire.queue_free()
	await get_tree().create_timer(0.5).timeout


## Every weapon there is, read off the folder.
func _weapons() -> Array[StringName]:
	var found: Array[StringName] = []
	for file in DirAccess.get_files_at(WEAPON_DIR):
		var path := file.trim_suffix(".remap")
		if path.ends_with(".tres"):
			found.append(StringName(path.get_basename()))
	return found


func _weapon(weapon_id: StringName) -> WeaponData:
	return load(CoopAllyFx.COMMANDER.WEAPON_DATA_PATH % weapon_id) as WeaponData


## The commander holds the weapon as they would in a run: the other form of a sword is turned into from it.
func _arm(commander: CharacterBody3D, weapon_id: StringName) -> void:
	for base in _weapons():
		var form := _weapon(base).form
		if form != null and form.id == weapon_id:
			commander.call(&"_apply_weapon", base)
			commander.call(&"_take_in_hand", form, true)
			return
	commander.call(&"_apply_weapon", weapon_id)


func _clip_pose(ally: CoopAlly, weapon_id: StringName, clip: StringName, phase: float, more := {}) -> Dictionary:
	var pose := _pose({"weapon": CoopProtocol.WEAPONS.find(weapon_id), "clip": ally._clips.find(String(clip)), "phase": phase})
	pose.merge(more, true)
	return pose


## Shows the fox at that place of the clip, with the next mark told where mark is not negative.
func _show_at(ally: CoopAlly, weapon_id: StringName, clip: StringName, phase: float, mark := -1.0, mark_in := 0.0, more := {}) -> void:
	ally.show_pose(Vector3.ZERO, PI * 0.5, _clip_pose(ally, weapon_id, clip, phase, more), mark, mark_in)


## Takes the fox through a whole clip as the marks of a player bring it.
func _swing_through(ally: CoopAlly, weapon_id: StringName, clip: StringName, meshes := {}) -> void:
	# Trails of the swing before may still be fading.
	var old: Array = ally.fx._trail.get_children()
	for step in 6:
		_show_at(ally, weapon_id, clip, step / 5.0, minf((step + 1) / 5.0, 1.0), MARK_GAP)
		for frame in 4:
			await get_tree().physics_frame
			for node in ally.fx._trail.get_children():
				if node is MeshInstance3D and not node in old:
					meshes[node.get_instance_id()] = true


## The names of what each hand holds.
func _in_hands(fox: Node) -> Array:
	var hands: Array = []
	for group: StringName in [&"weapon_mount", &"weapon_mount_left"]:
		for node in get_tree().get_nodes_in_group(group):
			if fox.is_ancestor_of(node):
				hands.append(node.get_children().map(func(child: Node) -> String: return String(child.name)))
				break
	return hands


func _carried_as(fox: Node) -> Array:
	var sway := fox.find_child("FoxBodySway", true, false) as FoxBodySway
	var carry := fox.find_child("FoxSwordCarry", true, false) as FoxSwordCarry
	return [sway.carry.resource_path if sway.carry != null else "-", carry.carry.resource_path if carry.carry != null else "-",
			snappedf(carry.blade_length, 0.001)]


func _scene_of(node: Node) -> String:
	return "" if node == null else node.scene_file_path


## A blow to the ground, keeping the attack speed it was told.
class SlamSpy extends SwordSlam:
	var rates: Array[float] = []

	func launch(_from: Vector3, _way: Vector3, _distance: float, rate: float) -> void:
		rates.append(rate)

	func is_playing() -> bool:
		return false

	func front() -> Vector3:
		return Vector3.ZERO


func _spy_slams(effects: SwordFx) -> SlamSpy:
	var spy := SlamSpy.new()
	for slam in effects._slams:
		slam.visible = false
	effects._slams.assign([spy])
	return spy


func test_ally_swords() -> void:
	print("[TEST] every weapon in the hands of the other fox")
	var pair := _pair(Vector3(-9.0, 0.0, 0.0))
	var me: CharacterBody3D = pair[0]
	var ally: CoopAlly = pair[1]
	me.set_physics_process(false)
	await _frames(2)

	var weapons := _weapons()
	var unsent := weapons.filter(func(id: StringName) -> bool: return not id in CoopProtocol.WEAPONS)
	assert_true(weapons.size() >= 7 and unsent.is_empty(), "the protocol can tell of all %d weapons (%s)" % [weapons.size(), unsent])

	var held: Array = []
	var carried: Array = []
	var coloured: Array = []
	var effects_of: Array = []
	var cuts_wrong: Array = []
	var slams_wrong: Array = []
	var two_handed := 0
	for weapon_id in weapons:
		_arm(me, weapon_id)
		ally.show_pose(Vector3.ZERO, PI * 0.5, _pose({"weapon": CoopProtocol.WEAPONS.find(weapon_id)}))
		await _frames(2)
		var mine := _in_hands(me)
		var theirs := _in_hands(ally._model)
		if mine != theirs:
			held.append([weapon_id, mine, theirs])
		if theirs.size() == 2 and not theirs[1].is_empty() and "OffHand" in theirs[1]:
			two_handed += 1
		if _carried_as(me) != _carried_as(ally._model):
			carried.append([weapon_id, _carried_as(me), _carried_as(ally._model)])
		var trail: Node = me.get(&"_combo_trail")
		if not (ally.fx._trail.support_color as Color).is_equal_approx(trail.get(&"support_color")):
			coloured.append([weapon_id, trail.get(&"support_color"), ally.fx._trail.support_color])
		var effects := ally.sword_effects()
		if _scene_of(effects) != _scene_of(me.call(&"sword_effects") as SwordFx):
			effects_of.append([weapon_id, _scene_of(me.call(&"sword_effects") as SwordFx), _scene_of(effects)])

		var cuts: Array = []
		var spy: SlamSpy = null
		if effects != null:
			effects.cut_begun.connect(func(path: Dictionary, _last: bool) -> void: cuts.append(path))
			spy = _spy_slams(effects)
		for hit in 7:
			var clip: StringName = me.call(&"_swing_clip", hit + 1)
			var animation := ally._player.get_animation(clip)
			var path: Dictionary = effects._paths.get(clip, {}) if effects != null else ally.fx._trail._paths.get(clip, {})
			var meshes := {}
			var had := cuts.size()
			var had_slams := spy.rates.size() if spy != null else 0
			await _swing_through(ally, weapon_id, clip, meshes)
			var made := cuts.size() - had if effects != null else meshes.size()
			var wanted := int(path.has("tip"))
			if made != wanted or (effects != null and not meshes.is_empty()) or ally.fx._step != hit:
				cuts_wrong.append([weapon_id, hit + 1, clip, made, wanted, meshes.size(), ally.fx._step + 1])
			if spy == null:
				continue
			var lands := int(hit == 6 or animation.has_meta(&"floor_point"))
			if spy.rates.size() - had_slams != lands:
				slams_wrong.append([weapon_id, hit + 1, clip, spy.rates.size() - had_slams, lands])
		if spy != null:
			spy.free()
	assert_true(held.is_empty(), "each weapon is in the hands it is in on its owner's screen (%s)" % [held])
	assert_true(two_handed >= 1, "one of them comes in two, one in each hand (%d)" % two_handed)
	assert_true(carried.is_empty(), "it is carried the same way (%s)" % [carried])
	assert_true(coloured.is_empty(), "its trail has the same colour (%s)" % [coloured])
	assert_true(effects_of.is_empty(), "a sword of an element has the same effects (%s)" % [effects_of])
	assert_true(cuts_wrong.is_empty(), "each swing that cuts leaves one trail, on the right hit (%s)" % [cuts_wrong])
	assert_true(slams_wrong.is_empty(), "each blow that meets the ground does so once, no other (%s)" % [slams_wrong])

	ally.show_pose(Vector3.ZERO, PI * 0.5, _pose({"weapon": CoopProtocol.WEAPONS.find(&"sword_base")}))
	assert_true(_in_hands(ally._model) == [[], []] or _in_hands(ally._model)[1].is_empty(), "nothing is left of the last weapon (%s)" % [_in_hands(ally._model)])
	me.queue_free()
	ally.queue_free()
	await get_tree().create_timer(0.5).timeout


## The row of the lightning sword as the server passes it on: charges, stage, and whether a second last blow comes next.
func _lightning(ally: CoopAlly, charges: int, stage: int, second := 0) -> void:
	ally.fx.set_cards([[&"chain_lightning", 1, [charges, stage, second]]])


## The dragons, storm and bolts the other fox carries; null before it has held the lightning sword.
func _dragons_of(ally: CoopAlly) -> DragonSwings:
	return ally.fx._sword.swings


## Great columns of lightning on their way or just fallen: the one that turns the sword and the storm's.
func _columns(ally: CoopAlly) -> int:
	return _dragons_of(ally)._great_bolts._due.size() if _dragons_of(ally) != null else 0


## Takes the fox through one swing and counts what it brings: dragons that come out, waves of a blow brought down on
## the ground, waves of a dragon's strike and the columns of a storm, and whether a storm came up.
func _sword_swing(ally: CoopAlly, weapon_id: StringName, clip: StringName) -> Dictionary:
	_show_at(ally, weapon_id, IDLE, 0.0)
	await _frames(2)
	var swings := _dragons_of(ally)
	var got := {"dragons": 0, "slams": 0, "waves": 0, "columns": 0, "storm": false}
	var ages := {}
	var shocks: Array[ThunderShock] = [swings._slam]
	for dragon in swings.dragons:
		dragon.let_go()
		ages[dragon] = dragon.age() if dragon.is_out() else INF
		shocks.append(dragon._shock)
	for shock in shocks:
		shock._age = 99.0
	swings._great_bolts._left = 0
	swings._great_bolts._fallen = 0
	for step in 6:
		_show_at(ally, weapon_id, clip, step / 5.0, minf((step + 1) / 5.0, 1.0), MARK_GAP * 2.0)
		for frame in 9:
			await get_tree().physics_frame
			for dragon in swings.dragons:
				if dragon.is_out():
					if dragon.age() < ages[dragon]:
						got["dragons"] += 1
					ages[dragon] = dragon.age()
			got["storm"] = got["storm"] or swings._storm.is_out()
	got["slams"] = int(swings._slam._age < 99.0)
	got["waves"] = shocks.slice(1).filter(func(shock: ThunderShock) -> bool: return shock._age < 99.0).size()
	got["columns"] = swings._great_bolts._left + swings._great_bolts._fallen
	return got


## A whole combo with the clips the sword in hand swings, one row for each hit.
func _sword_combo(ally: CoopAlly, weapon_id: StringName, key: String) -> Array:
	var row: Array = []
	_show_at(ally, weapon_id, IDLE, 0.0)
	for clip in CoopAllyFx.combo_of(ally.sword_effects()):
		row.append((await _sword_swing(ally, weapon_id, clip))[key])
		# The dragons of this swing are gone before the next one is counted.
		await get_tree().create_timer(2.5).timeout
	return row


func test_ally_sword_lightning() -> void:
	print("[TEST] the lightning sword of the other fox")
	var base := &"chain_lightning"
	var big := &"thunder_greatsword"
	var great := _weapon(big)
	var pair := _pair(Vector3(-40.0, 0.0, 0.0))
	var me: CharacterBody3D = pair[0]
	var ally: CoopAlly = pair[1]
	me.set_physics_process(false)
	var wire := Wire.new()
	add_child(wire)
	var unit := _copy_of_unit(Vector3(1.5, 0.0, 0.0), wire)
	var pulls: Array = []
	var pull := func(height: float, _rise: float, _time: float) -> void: pulls.append(height)
	EventBus.camera_pull_back_requested.connect(pull)
	var shakes := _shakes
	_show_at(ally, base, IDLE, 0.0)
	_lightning(ally, 0, 0)
	await _frames(2)
	assert_true(_dragons_of(ally) != null and not _dragons_of(ally).is_on(), "the dragons are ready once the sword is in its hand")

	var row := await _sword_combo(ally, base, "dragons")
	assert_true(row == [0, 0, 0, 0, 0, 0, 1], "with nothing gathered only the last blow brings a dragon (%s)" % [row])
	_lightning(ally, 0, 1)
	var full := await _sword_swing(ally, base, &"Combo7_1")
	assert_true(full["dragons"] == 1 and full["waves"] == 1, "once it is full every swing does, which strikes with a wave (%s)" % [full])
	assert_true(_dragons_of(ally)._body.is_crackling(), "and lightning jumps on their body")

	_show_at(ally, base, IDLE, 0.0)
	var had := _columns(ally)
	_lightning(ally, 0, 2)
	assert_true(_columns(ally) == had, "the word that it turned brings no bolt while the fox holds the long sword")
	_show_at(ally, big, IDLE, 0.0)
	assert_true(_columns(ally) == had + 1, "the bolt strikes as they take the greatsword (%d)" % (_columns(ally) - had))
	_show_at(ally, big, IDLE, 0.1)
	_lightning(ally, 0, 2)
	assert_true(_columns(ally) == had + 1 and _dragons_of(ally)._body.is_blazing(), "once, and the blaze stays round them")
	await get_tree().create_timer(1.0).timeout

	row = await _sword_combo(ally, big, "dragons")
	assert_true(row == [1, 1, 0, 1, 1, 0, 1], "every cut of the greatsword brings a dragon, a blow on the ground none (%s)" % [row])
	row = await _sword_combo(ally, big, "slams")
	assert_true(row == [0, 0, 1, 0, 0, 1, 0], "which sends a wave instead (%s)" % [row])
	# Their word once a blow of the greatsword has landed, then as after turning anew: the first one again.
	_lightning(ally, 0, 2, 1)
	_lightning(ally, 0, 2, 0)
	var clips := CoopAllyFx.combo_of(ally.sword_effects())
	var last := await _sword_swing(ally, big, clips[-1])
	assert_true(last["storm"] and last["dragons"] == 1 and last["columns"] == 0, "the last blow comes down with a dragon out of a storm (%s)" % [last])
	await get_tree().create_timer(3.0).timeout
	_lightning(ally, 0, 2, 1)
	last = await _sword_swing(ally, big, clips[-1])
	assert_true(last["dragons"] == 2 and last["columns"] == roundi(great.get_param(&"storm_bolts")),
			"the second one with two dragons and the columns (%s)" % [last])
	await get_tree().create_timer(3.0).timeout

	had = _columns(ally)
	_show_at(ally, &"burn", IDLE, 0.0)
	assert_true(not _dragons_of(ally)._body.is_blazing() and not _dragons_of(ally)._body.is_crackling(), "another sword in hand takes the lightning off them")
	_show_at(ally, big, IDLE, 0.0)
	assert_true(_columns(ally) == had and _dragons_of(ally)._body.is_blazing(), "back in hand it is on them again, with no second bolt")
	_lightning(ally, 0, 3)
	_dragons_of(ally).tick(10.0)
	await _frames(20)
	assert_true(_dragons_of(ally).is_on() and _dragons_of(ally)._body._falter > 0.5, "running out it flickers, and only theirs ends it")
	_show_at(ally, base, IDLE, 0.0)
	_lightning(ally, 0, 0)
	assert_true(not _dragons_of(ally).is_on(), "which the long sword again says")

	# The word that it is over mostly comes before the pose that shows the long sword again.
	_lightning(ally, 0, 2)
	_show_at(ally, big, IDLE, 0.0)
	_lightning(ally, 0, 0)
	var body := _dragons_of(ally)._body
	assert_true(body.is_blazing(), "the word that it is over leaves the greatsword blazing")
	_show_at(ally, base, IDLE, 0.0)
	assert_true(body.visible and not body.is_blazing() and not body.is_crackling(), "and it flares out as they take the long sword")
	await _frames(6)
	var age := body._age
	_lightning(ally, 0, 0)
	assert_true(body._phase == ThunderBody.Phase.GO_OUT and body._age >= age, "the same word again leaves that one flare to play out")

	# And the pose first, the word after.
	_lightning(ally, 0, 2)
	_show_at(ally, big, IDLE, 0.0)
	_show_at(ally, base, IDLE, 0.0)
	assert_true(body._phase == ThunderBody.Phase.GO_OUT, "with the pose ahead of the word it flares out too")
	await _frames(6)
	age = body._age
	_lightning(ally, 0, 0)
	assert_true(body._phase == ThunderBody.Phase.GO_OUT and body._age >= age, "and the word after it starts no second one")

	_lightning(ally, 1, 0)
	assert_true(_dragons_of(ally)._body.is_crackling(), "one charge gathered shows on them")
	_show_at(ally, base, IDLE, 0.0, -1.0, 0.0, {"flags": CoopProtocol.HERO_AWAY})
	await _frames(2)
	assert_true(_nodes_of(ally.fx, DragonSwings).is_empty(), "off the field nothing of it is left")
	_show_at(ally, base, IDLE, 0.0)
	await _frames(2)
	assert_true(_dragons_of(ally) != null and _dragons_of(ally)._body.is_crackling(), "and back it is gathered as before")
	_show_at(ally, base, IDLE, 0.0, -1.0, 0.0, {"flags": CoopProtocol.HERO_DEAD})
	await _frames(2)
	assert_true(_nodes_of(ally.fx, DragonSwings).is_empty(), "nor when they fall")
	_show_at(ally, base, IDLE, 0.0)
	await _frames(2)
	assert_true(_dragons_of(ally) != null and _dragons_of(ally)._body.is_crackling(), "up again they have it still")
	assert_true(wire.sent == 0 and unit.enemy.health.hp == unit.enemy.health.max_hp, "no unit is hurt by any of it")
	assert_true(pulls.is_empty() and _shakes == shakes and Engine.time_scale == 1.0, "and this screen is left alone (%s)" % [pulls])

	# The two words may come either way round, and somebody who comes in late hears of it turned already.
	for late_case: Array in [["sword first", 1], ["word first", 1], ["late, word first", 0], ["late, sword first", 0]]:
		var other := CoopAlly.new()
		add_child(other)
		other.setup(2, "Sau")
		match late_case[0]:
			"sword first":
				_show_at(other, base, IDLE, 0.0)
				_lightning(other, 0, 1)
				_show_at(other, big, IDLE, 0.0)
				_lightning(other, 0, 2)
			"word first":
				_show_at(other, base, IDLE, 0.0)
				_lightning(other, 0, 1)
				_lightning(other, 0, 2)
				_show_at(other, big, IDLE, 0.0)
			"late, word first":
				_lightning(other, 0, 2)
				_show_at(other, big, IDLE, 0.0)
			"late, sword first":
				_show_at(other, big, IDLE, 0.0)
				_lightning(other, 0, 2)
		assert_true(_columns(other) == late_case[1] and _dragons_of(other)._body.is_blazing(), "%s: %d bolt (%d)" % [late_case[0], late_case[1], _columns(other)])
		other.queue_free()
	# One who came in while it was great sees the bolt every time after.
	var later := CoopAlly.new()
	add_child(later)
	later.setup(2, "Sau")
	_lightning(later, 0, 2)
	_show_at(later, big, IDLE, 0.0)
	_lightning(later, 0, 0)
	_show_at(later, base, IDLE, 0.0)
	_lightning(later, 0, 1)
	_lightning(later, 0, 2)
	_show_at(later, big, IDLE, 0.0)
	assert_true(_columns(later) == 1 and _dragons_of(later)._body.is_blazing(), "who came in while it was great sees it turn the next time (%d)" % _columns(later))
	later.queue_free()

	# The list comes again whenever any card of theirs changes: what the sword shows goes on as it was.
	var steady := CoopAlly.new()
	add_child(steady)
	steady.setup(2, "Vung")
	_show_at(steady, base, IDLE, 0.0)
	_lightning(steady, 1, 0)
	await _frames(12)
	var on_them := _dragons_of(steady)._body
	var gathered_for := on_them._age
	steady.fx.set_cards([[&"frost_edge", 1, [1]], [&"chain_lightning", 1, [1, 0, 0]]])
	assert_true(gathered_for > 0.0 and on_them._age >= gathered_for, "another card changing leaves the lightning gathering as it was")
	_show_at(steady, big, IDLE, 0.0)
	_lightning(steady, 0, 3)
	_dragons_of(steady).tick(2.0)
	var flicker := on_them._falter
	steady.fx.set_cards([[&"frost_edge", 1, [2]], [&"chain_lightning", 1, [0, 3, 0]]])
	await _frames(2)
	assert_true(flicker > 0.4 and on_them._falter >= flicker, "and running out is not counted again from the start (%.2f to %.2f)" % [flicker, on_them._falter])
	steady.queue_free()

	var burning := CoopAlly.new()
	add_child(burning)
	burning.setup(3, "Lua")
	_show_at(burning, &"burn", IDLE, 0.0)
	_lightning(burning, 0, 1)
	_show_at(burning, base, IDLE, 0.0)
	assert_true(_dragons_of(burning).is_on() and _dragons_of(burning)._body.is_crackling(), "told before they hold it, it shows as they take it")
	burning.queue_free()

	EventBus.camera_pull_back_requested.disconnect(pull)
	me.queue_free()
	ally.queue_free()
	unit.enemy.queue_free()
	wire.queue_free()
	await get_tree().create_timer(0.5).timeout


## The one block of ice a fox of the other player or this commander has round each enemy.
func _blocks_of_ice() -> int:
	var total := 0
	for ice: IceBlocks in get_tree().get_nodes_in_group(IceBlocks.GROUP):
		total += ice.count()
	return total


## Whether any sound of under is playing.
func _is_sounding(under: Node) -> bool:
	return under.find_children("*", "AudioStreamPlayer", true, false).any(func(node: Node) -> bool: return node.playing) \
			or under.find_children("*", "AudioStreamPlayer3D", true, false).any(func(node: Node) -> bool: return node.playing)


## The nodes a sword leaves on the field, under the other fox.
func _fire_of(ally: CoopAlly) -> BurningGround:
	var found := _nodes_of(ally, BurningGround)
	return found[0] if not found.is_empty() else null


func _storm_of(ally: CoopAlly) -> SwordTornadoes:
	var found := _nodes_of(ally, SwordTornadoes)
	# The one that runs: the one built with the sword waits beside those called up before this player came.
	for node: SwordTornadoes in found:
		if node.is_out():
			return node
	return found[0] if not found.is_empty() else null


## The fire, the whirlwinds and the ice another player's sword leaves.
func test_ally_sword_fields() -> void:
	print("[TEST] the fire, the whirlwinds and the ice of the other fox")
	var pair := _pair(Vector3(-40.0, 0.0, 0.0))
	var me: CharacterBody3D = pair[0]
	var ally: CoopAlly = pair[1]
	me.set_physics_process(false)
	var wire := Wire.new()
	add_child(wire)
	var near := _copy_of_unit(Vector3(1.5, 0.0, 0.3), wire)
	var far := _copy_of_unit(Vector3(9.0, 0.0, 0.0), wire)
	var burn := _weapon(&"burn")
	var swift := _weapon(&"swift")
	await _frames(2)

	_show_at(ally, &"burn", IDLE, 0.0)
	var at := Vector3(0.4, 0.0, 0.0)
	ally.fx.sword_move(&"burn", &"lay", [at, PI * 0.5, 1.25], 0.0, 1)
	var fire := _fire_of(ally)
	assert_true(fire != null and fire.get_parent() == ally and fire.count() == 1, "their fire is laid under their fox")
	if fire != null:
		var strip: Object = fire._strips[0]
		assert_true(strip.stands.origin.is_equal_approx(at) and strip.stands.basis.z.is_equal_approx(Vector3.RIGHT)
				and strip.turns == BurningGround.arms_of(burn), "where and which way it was, with every arm of it")
		ally.fx.sword_move(&"burn", &"lay", [at, PI * 0.5, 1.25], 0.0, 1)
		assert_true(fire.count() == 1, "told again, as after a lost line, it is laid once")
		ally.fx.sword_move(&"burn", &"lay", [at, 0.0, 1.0], burn.get_param(&"ground_duration") - 1.0, 2)
		assert_true(fire.count() == 2 and is_equal_approx(fire._strips[1].age, burn.get_param(&"ground_duration") - 1.0),
				"one that has burnt a while has only the rest of its time")
		ally.fx.sword_move(&"burn", &"lay", [at, 0.0, 1.0], burn.get_param(&"ground_duration") + 0.1, 3)
		assert_true(fire.count() == 2, "one that is over is not laid")
		_show_at(ally, &"sword_base", IDLE, 0.0)
		await get_tree().create_timer(1.3).timeout
		assert_true(fire.count() == 1, "another sword in hand takes none of it away, and each ends in its own time (%d)" % fire.count())
		_show_at(ally, &"burn", IDLE, 0.0, -1.0, 0.0, {"flags": CoopProtocol.HERO_DEAD})
		await _frames(2)
		assert_true(fire.count() == 0, "it goes out when they fall")
	_show_at(ally, &"burn", IDLE, 0.0)

	_show_at(ally, &"swift", IDLE, 0.0)
	assert_true(_storm_of(ally) != null and not _storm_of(ally).is_out(), "their whirlwinds are built as the sword is taken, not as the blow lands")
	ally.fx.sword_move(&"swift", &"call_up", [Vector3.ZERO, PI * 0.5], 0.0, 4)
	var storm := _storm_of(ally)
	assert_true(storm != null and storm.is_out(), "their whirlwinds are called up")
	if storm != null:
		await get_tree().create_timer(swift.get_param(&"storm_time") + 0.5).timeout
		var ways: Array = storm._runs.map(func(run: Object) -> Vector3: return run.way)
		var wanted: Array = []
		for i in roundi(swift.get_param(&"tornado_count")):
			wanted.append(Vector3.RIGHT.rotated(Vector3.UP, deg_to_rad(swift.get_param(&"tornado_angle")) + TAU * i / swift.get_param(&"tornado_count")))
		assert_true(ways.size() == wanted.size() and range(ways.size()).all(func(i: int) -> bool: return (ways[i] as Vector3).is_equal_approx(wanted[i])),
				"as many of them, along the same ways (%s)" % [ways])
		assert_true(near.enemy.global_position.is_equal_approx(Vector3(1.5, 0.0, 0.3)) and not near.enemy.is_thrown_up() and near._dragged == Vector3.ZERO,
				"they neither throw nor carry a unit off")
		# One run from the start and one told late, stepped by hand so that both have had the same time to the tick.
		var step := 1.0 / Engine.physics_ticks_per_second
		var pair_of: Array[SwordTornadoes] = []
		var others: Array[CoopAlly] = []
		for late_by: float in [0.0, 66.0 * step]:
			var other := CoopAlly.new()
			add_child(other)
			other.setup(2, "Sau")
			_show_at(other, &"swift", IDLE, 0.0)
			other.fx.sword_move(&"swift", &"call_up", [Vector3.ZERO, PI * 0.5], late_by, 4)
			others.append(other)
			pair_of.append(_storm_of(other))
			pair_of[-1].set_physics_process(false)
		for i in 66:
			pair_of[0].tick(step)
		var places: Array = pair_of.map(func(node: SwordTornadoes) -> Vector3: return node._runs[0].at if not node._runs.is_empty() else Vector3.INF)
		assert_true(pair_of[1]._runs.size() == pair_of[0]._runs.size() and (places[0] as Vector3).distance_to(places[1]) < 0.1,
				"who comes in late finds them where they are (%s)" % [places])
		for other in others:
			other.queue_free()
		_show_at(ally, &"sword_base", IDLE, 0.0)
		assert_true(storm.is_out(), "another sword in hand leaves them running")
		_show_at(ally, &"swift", IDLE, 0.0, -1.0, 0.0, {"flags": CoopProtocol.HERO_AWAY})
		await _frames(2)
		assert_true(_storm_of(ally) == null, "off the field none is left")
	_show_at(ally, &"swift", IDLE, 0.0)

	_show_at(ally, &"frost", IDLE, 0.0)
	near.enemy.frozen_timer = 1.0
	far.enemy.frozen_timer = 1.0
	var clips := CoopAllyFx.combo_of(ally.sword_effects())
	await _swing_through(ally, &"frost", clips[-1])
	await _frames(3)
	assert_true(_blocks_of_ice() == 1, "their last blow closes ice round the frozen within reach only (%d)" % _blocks_of_ice())
	var second := CoopAlly.new()
	add_child(second)
	second.setup(2, "Bang")
	_show_at(second, &"frost", IDLE, 0.0)
	await _swing_through(second, &"frost", clips[-1])
	await _frames(3)
	assert_true(_blocks_of_ice() == 1, "two who freeze one unit close one block round it (%d)" % _blocks_of_ice())
	second.queue_free()
	near.enemy.frozen_timer = 0.0
	await _frames(3)
	assert_true(_blocks_of_ice() == 0, "which breaks as the unit thaws")
	near.enemy.frozen_timer = 1.0
	await _swing_through(ally, &"frost", clips[-1])
	await _frames(3)
	_show_at(ally, &"sword_base", IDLE, 0.0)
	await _frames(2)
	assert_true(_blocks_of_ice() == 1, "another sword in hand leaves the ice till the thaw")
	_show_at(ally, &"sword_base", IDLE, 0.0, -1.0, 0.0, {"flags": CoopProtocol.HERO_DEAD})
	await _frames(2)
	assert_true(_blocks_of_ice() == 0, "it goes when they fall")
	near.enemy.frozen_timer = 0.0
	assert_true(wire.sent == 0 and near.enemy.health.hp == near.enemy.health.max_hp, "no unit is hurt or frozen by any of it, and nothing is said of one")

	# Far from this player's own fox nothing of theirs is heard; near it is.
	for case: Array in [[Vector3(-40.0, 0.0, 0.0), false], [Vector3(3.0, 0.0, 0.0), true]]:
		me.global_position = case[0]
		var other := CoopAlly.new()
		add_child(other)
		other.setup(2, "Xa")
		_show_at(other, &"swift", IDLE, 0.0)
		other.fx.sword_move(&"swift", &"call_up", [Vector3.ZERO, 0.0], 0.0, 9)
		await _frames(2)
		assert_true(_is_sounding(_storm_of(other)) == case[1] if _storm_of(other) != null else false, "their whirlwinds are heard: %s" % case[1])
		_show_at(other, &"frost", IDLE, 0.0)
		near.enemy.frozen_timer = 1.0
		await _swing_through(other, &"frost", clips[-1])
		near.enemy.frozen_timer = 0.0
		await _frames(3)
		var ice := _nodes_of(other, IceBlocks)
		assert_true(not ice.is_empty() and _is_sounding(ice[0]) == case[1], "and their ice as it breaks: %s" % case[1])
		other.queue_free()
		await get_tree().create_timer(2.5).timeout

	me.queue_free()
	ally.queue_free()
	near.enemy.queue_free()
	far.enemy.queue_free()
	wire.queue_free()
	await get_tree().create_timer(0.5).timeout


## Watches the players of the skill sounds for so many seconds and counts the plays of each list of sounds.
func _plays(sfx: Node, lists: Array, seconds: float) -> Array:
	var seen := {}
	var until := seconds
	while until > 0.0:
		for player: AudioStreamPlayer in sfx._players:
			if player.playing:
				seen[player.get_meta(&"play_id")] = player.stream
		await get_tree().physics_frame
		until -= get_physics_process_delta_time()
	return lists.map(func(list: Array) -> int: return seen.values().filter(func(stream: AudioStream) -> bool: return stream in list).size())


func _quiet(sfx: Node) -> void:
	for player: AudioStreamPlayer in sfx._players:
		player.stop()


## The sounds of a skill that cuts with the sword, cast by the other fox.
## Every sword there is, through all its blows among copies of units: none of them is touched, and from past earshot
## nothing of it is heard.
func test_ally_every_sword() -> void:
	print("[TEST] every sword of the other fox")
	var swords: Array = Array(DirAccess.get_files_at("res://data/weapons")).map(
			func(file: String) -> StringName: return StringName(file.get_slice(".", 0)))
	var laid := 100
	for far: bool in [false, true]:
		var pair := _pair(Vector3(60.0 if far else -6.0, 0.0, 0.0))
		var me: CharacterBody3D = pair[0]
		var ally: CoopAlly = pair[1]
		me.set_physics_process(false)
		var wire := Wire.new()
		add_child(wire)
		var units: Array[CoopPuppet] = [_copy_of_unit(Vector3(1.5, 0.0, 0.0), wire), _copy_of_unit(Vector3(2.5, 0.0, 1.0), wire)]
		var pulls: Array = []
		var pull := func(height: float, _rise: float, _time: float) -> void: pulls.append(height)
		EventBus.camera_pull_back_requested.connect(pull)
		var shakes := _shakes
		await _frames(2)
		var stood: Array = units.map(func(unit: CoopPuppet) -> Vector3: return unit.enemy.global_position)
		var touched: Array = []
		var heard := {}
		var iced := 0
		for sword: StringName in swords:
			var weapon := _weapon(sword)
			var freezes := weapon.get_param(&"freeze_duration") > 0.0
			_show_at(ally, sword, IDLE, 0.0)
			_lightning(ally, 0, 2 if weapon.get_param(&"slam_every") > 0.0 else 1)
			if freezes:
				for unit in units:
					unit.enemy.frozen_timer = 30.0
			for clip in CoopAllyFx.combo_of(ally.sword_effects()):
				for step in 6:
					_show_at(ally, sword, clip, step / 5.0, minf((step + 1) / 5.0, 1.0), MARK_GAP)
					for frame in 4:
						await get_tree().physics_frame
						if _is_sounding(ally):
							heard[sword] = true
			laid += 1
			if sword == &"burn":
				ally.fx.sword_move(sword, &"lay", [Vector3(1.0, 0.0, 0.0), PI * 0.5, 1.0], 0.0, laid)
			elif sword == &"swift":
				ally.fx.sword_move(sword, &"call_up", [Vector3.ZERO, PI * 0.5], 0.0, laid)
			for frame in 180:
				await get_tree().physics_frame
				if _is_sounding(ally):
					heard[sword] = true
				iced = maxi(iced, _blocks_of_ice())
				# The frozen thaw near the end, so the ice is seen to break.
				if freezes and frame == 120:
					for unit in units:
						unit.enemy.frozen_timer = 0.0
			for i in units.size():
				var enemy := units[i].enemy
				if enemy.health.hp < enemy.health.max_hp or enemy.is_thrown_up() or units[i]._dragged != Vector3.ZERO \
						or enemy.frozen_timer > 0.0 or enemy.global_position.distance_to(stood[i]) > 0.05:
					touched.append(sword)
		assert_true(swords.size() >= 7 and touched.is_empty() and wire.sent == 0, "no sword touches a copy of a unit (%s)" % [touched])
		assert_true(pulls.is_empty() and _shakes == shakes and Engine.time_scale == 1.0, "nor this screen (%s)" % [pulls])
		assert_true(iced > 0, "the frozen wear ice meanwhile")
		if not far:
			# A sound plays by the real clock: waiting game seconds does not end it where frames are fixed.
			ally.fx._trail._swing_audio.stop()
			var clip: StringName = CoopAllyFx.combo_of(null)[0]
			var was_heard := false
			for step in 6:
				_show_at(ally, &"sword_base", clip, step / 5.0, minf((step + 1) / 5.0, 1.0), MARK_GAP, {"flags": CoopProtocol.HERO_AWAY})
				for frame in 4:
					await get_tree().physics_frame
					was_heard = was_heard or ally.fx._trail._swing_audio.playing
			assert_true(not ally.visible and not was_heard, "one who is away swings without a sound, however near")
		if far:
			assert_true(heard.is_empty(), "from past earshot no player of theirs sounds (%s)" % [heard.keys()])
		else:
			assert_true(heard.has(&"chain_lightning") and heard.has(&"swift") and heard.has(&"frost"), "from near they are heard (%s)" % [heard.keys()])
		EventBus.camera_pull_back_requested.disconnect(pull)
		for node: Node in [me, ally, wire, units[0].enemy, units[1].enemy]:
			node.queue_free()
		await _frames(2)


func test_ally_cut_sounds() -> void:
	print("[TEST] the sword the other fox's skills cut with")
	var pair := _pair(Vector3(3.0, 0.0, 0.0))
	var me: CharacterBody3D = pair[0]
	var ally: CoopAlly = pair[1]
	me.set_physics_process(false)
	# Without a screen AudioManager makes none.
	var sfx: Node = preload("res://audio/skill_sfx.gd").new()
	add_child(sfx)
	_arm(me, &"frost")
	_show_at(ally, &"burn", IDLE, 0.0)
	await _frames(2)
	var mine: Array = (me.call(&"sword_effects") as SwordFx).swing_sounds
	var theirs: Array = ally.sword_effects().swing_sounds
	var cast := func() -> void: sfx._on_skill_cast(&"triple_dash", -1, 1, Vector3.ZERO, 0.0)
	var cuts := 0
	for cue: Dictionary in sfx.cues[&"triple_dash"]:
		cuts += int(cue.get("blade", false))
	_quiet(sfx)
	cast.call()
	SkillActor.play(ally, cast)
	var got := await _plays(sfx, [mine, theirs], 2.0)
	assert_true(cuts >= 3 and got == [cuts, cuts], "each cuts with their own sword, and theirs takes none of mine away (%s of %d)" % [got, cuts])

	_quiet(sfx)
	var gone := CoopAlly.new()
	add_child(gone)
	gone.setup(2, "Di")
	_show_at(gone, &"burn", IDLE, 0.0)
	var other: Array = gone.sword_effects().swing_sounds
	SkillActor.play(gone, cast)
	gone.free()
	got = await _plays(sfx, [mine, other], 2.0)
	assert_true(got[0] == 0 and got[1] <= 1, "one who has left cuts with no sword, never with mine (%s)" % [got])

	var moment := func() -> void: sfx._on_skill_moment(&"phantom_echo", &"slash", Vector3.ZERO)
	for case: Array in [[Vector3(-40.0, 0.0, 0.0), 0], [Vector3(3.0, 0.0, 0.0), 1]]:
		me.global_position = case[0]
		_quiet(sfx)
		await get_tree().create_timer(0.3).timeout
		SkillActor.play(ally, moment)
		got = await _plays(sfx, [theirs, mine], 0.3)
		assert_true(got == [case[1], 0], "a moment of theirs is heard from near only, with their sword (%s)" % [got])
	sfx.queue_free()
	me.queue_free()
	ally.queue_free()
	await get_tree().create_timer(0.5).timeout


## Every node of a script under root.
func _nodes_of(root: Node, script: Script) -> Array:
	return root.find_children("*", "", true, false).filter(func(node: Node) -> bool:
		return is_instance_of(node, script) and not node.is_queued_for_deletion())


func test_ally_sword_pace() -> void:
	print("[TEST] the pace of the other player's swing")
	var pair := _pair(Vector3(-9.0, 0.0, 0.0))
	var me: CharacterBody3D = pair[0]
	var ally: CoopAlly = pair[1]
	me.set_physics_process(false)
	await _frames(2)
	_arm(me, &"frost")
	var clip: StringName = me.call(&"_swing_clip", 1)
	var other: StringName = me.call(&"_swing_clip", 2)
	var last: StringName = me.call(&"_swing_clip", 7)
	_show_at(ally, &"frost", IDLE, 0.0)
	var effects := ally.sword_effects()
	var cuts: Array = []
	if effects != null:
		effects.cut_begun.connect(func(path: Dictionary, _is_last: bool) -> void: cuts.append(path))
	var length := ally._player.get_animation(clip).length
	var turns_at: float = (effects._paths[clip] as Dictionary).t0 if effects != null else length * 0.3

	# The owner raises a heavy sword slowly and brings it down fast; a mark is taken of it 15 times a second.
	var marks: Array[float] = []
	var at := 0.0
	while at < length:
		marks.append(at / length)
		at += MARK_GAP * (0.3 if at < turns_at else 2.8)
	marks.append(1.0)
	var shown := 0.0
	var was := 0.0
	var back := 0
	var fastest := 0.0
	while shown < (marks.size() - 1) * MARK_GAP:
		var a := mini(floori(shown / MARK_GAP), marks.size() - 2)
		var phase := lerpf(marks[a], marks[a + 1], shown / MARK_GAP - a)
		_show_at(ally, &"frost", clip, phase, marks[a + 1], (a + 1) * MARK_GAP - shown)
		await get_tree().process_frame
		shown += get_process_delta_time()
		if ally._player.is_playing():
			back += int(ally._player.current_animation_position < was - 0.001)
			was = ally._player.current_animation_position
			fastest = maxf(fastest, ally._player.get_playing_speed())
	assert_true(back == 0, "a heavy swing never runs backwards on this screen (%d times)" % back)
	assert_true(cuts.size() == 1, "so it leaves one trail (%d)" % cuts.size())
	assert_true(fastest > 1.5 and fastest <= 8.0, "it runs as fast as the marks do, no more than 8 (%.2f)" % fastest)

	_show_at(ally, &"frost", IDLE, 0.0)
	assert_true(ally._player.speed_scale == 1.0, "standing runs at its own speed again")
	_show_at(ally, &"frost", other, 0.1, 0.1, MARK_GAP)
	await _frames(2)
	var had := cuts.size()
	_show_at(ally, &"frost", other, 0.9, 0.9, MARK_GAP)
	assert_true(ally._player.current_animation_position >= ally._player.get_animation(other).length * 0.85, "a fox that fell behind jumps ahead")
	await _frames(3)
	assert_true(cuts.size() == had + 1, "and still leaves its trail (%d)" % (cuts.size() - had))

	# A clip held still, then another.
	_show_at(ally, &"frost", clip, 0.0, 0.0, MARK_GAP)
	await _frames(3)
	_show_at(ally, &"frost", other, 0.0)
	await _frames(4)
	assert_true(ally._player.current_animation_position > 0.0, "a new clip runs at once after one held still")
	_show_at(ally, &"frost", other, 0.1, 0.5, 0.0)
	assert_true(ally._player.get_playing_speed() <= 8.0 and ally._player.get_playing_speed() > 0.0, "no time left to the mark does not throw the speed (%.1f)" % ally._player.get_playing_speed())

	# A clip that is over before the last mark is told.
	_show_at(ally, &"frost", clip, 0.5, 1.0, 0.01)
	await get_tree().create_timer(0.4).timeout
	had = cuts.size()
	_show_at(ally, &"frost", clip, 0.7, 0.8, MARK_GAP)
	await _frames(3)
	assert_true(not ally._player.is_playing() and cuts.size() == had, "a clip that ran out stays at its end, it is not played again")

	# The same swing made again.
	ally.fx._struck[0] = true
	_show_at(ally, &"frost", clip, 0.0, 0.1, MARK_GAP)
	assert_true(ally.fx._struck.is_empty(), "the same clip from its start is a new swing")
	await _swing_through(ally, &"frost", clip)
	assert_true(cuts.size() == had + 1, "with its own trail (%d)" % (cuts.size() - had))

	# A blow to the ground, cut before it lands, then one at either end of the speeds.
	var spy := _spy_slams(effects) if effects != null else null
	var floor_time: float = ally._player.get_animation(last).get_meta(&"floor_time", 0.0)
	var floor_at := floor_time / ally._player.get_animation(last).length
	_show_at(ally, &"frost", last, 0.05, 0.1, MARK_GAP)
	await _frames(2)
	_show_at(ally, &"frost", IDLE, 0.0)
	await _frames(40)
	assert_true(spy != null and spy.rates.is_empty(), "a blow cut before it lands does not strike the ground")
	for pace: float in [0.0, 1.0]:
		_show_at(ally, &"frost", IDLE, 0.0)
		_show_at(ally, &"frost", last, 0.05, 0.05, MARK_GAP)
		await _frames(2)
		# Past the floor at once: with no speed, then as fast as it may run.
		_show_at(ally, &"frost", last, minf(floor_at + 0.02, 0.98), floor_at + 0.02 if pace == 0.0 else 1.0, MARK_GAP if pace == 0.0 else 0.001)
		await _frames(3)
	assert_true(spy != null and spy.rates.size() == 2 and spy.rates.all(func(rate: float) -> bool: return rate >= 0.5 and rate <= 2.5),
			"its effect is told a speed between 0.5 and 2.5 (%s)" % [spy.rates if spy != null else []])
	if spy != null:
		spy.free()
	me.queue_free()
	ally.queue_free()
	await get_tree().create_timer(0.5).timeout


func test_ally_sword_forms() -> void:
	print("[TEST] a sword that turns into another, and what this player hears of it")
	var pair := _pair(Vector3(100.0, 0.0, 0.0))
	var me: CharacterBody3D = pair[0]
	var ally: CoopAlly = pair[1]
	me.set_physics_process(false)
	var wire := Wire.new()
	add_child(wire)
	var unit := _copy_of_unit(Vector3(1.5, 0.0, 0.0), wire)
	await _frames(2)
	var told: Array = []
	var charge := func(_c: int, _n: int, _s: float, _t: float) -> void: told.append("charge")
	var rage := func(_v: int, _m: int) -> void: told.append("rage")
	EventBus.sword_charge_changed.connect(charge)
	EventBus.sword_rage_changed.connect(rage)
	var shakes := _shakes

	var base := &""
	var big := &""
	for weapon_id in _weapons():
		if _weapon(weapon_id).form != null:
			base = weapon_id
			big = _weapon(weapon_id).form.id
	assert_true(base == &"chain_lightning" and big == &"thunder_greatsword", "one sword turns into another (%s, %s)" % [base, big])

	var seen := func() -> Array: return [_in_hands(ally._model), _carried_as(ally._model), ally.fx._trail.support_color, _scene_of(ally.sword_effects())]
	_show_at(ally, base, IDLE, 0.0)
	var small: Array = seen.call()
	var first := ally.sword_effects()
	_show_at(ally, big, IDLE, 0.0)
	var large: Array = seen.call()
	assert_true(large[1] != small[1] and large[3] != small[3], "the big form is held and carried another way, with its own effects")
	assert_true(large[2] == small[2] and large[2] == CoopAllyFx.COMMANDER.PALETTES[base].band, "in the colour of the sword it came from")
	assert_true(first != null and is_instance_valid(first) and not first.is_queued_for_deletion(), "what still shows of the small one plays out")
	_show_at(ally, base, IDLE, 0.0)
	assert_true(seen.call() == small, "and back again it is as before")
	await get_tree().create_timer(SwordFx.RETIRE_TIME + 0.3).timeout
	var left := ally.fx.get_children().filter(func(node: Node) -> bool: return node is SwordFx)
	assert_true(left.size() == 1 and left[0] == ally.sword_effects(), "the ones laid aside are gone (%d)" % left.size())

	var late := CoopAlly.new()
	add_child(late)
	late.setup(2, "Sau")
	_show_at(late, big, IDLE, 0.0)
	assert_true(late.fx._trail.support_color == CoopAllyFx.COMMANDER.PALETTES[base].band, "who comes in late sees the big form in that colour too")
	late.queue_free()

	EventBus.settings_changed.emit(&"settings", &"reduce_flash", true)
	assert_true(ally.sword_effects() != null and not ally.sword_effects().visible, "reduced flashing hides them")
	_show_at(ally, big, IDLE, 0.0)
	assert_true(ally.sword_effects() != null and not ally.sword_effects().visible, "a sword taken in hand then too")
	EventBus.settings_changed.emit(&"settings", &"reduce_flash", false)
	assert_true(ally.sword_effects() != null and ally.sword_effects().visible, "and back")

	var swing := ally.sword_effects().get_node_or_null(^"SwingSound") as AudioStreamPlayer if ally.sword_effects() != null else null
	var clip: StringName = &"combo/Great_1"
	var heard: Array = []
	for case: Array in [[Vector3(100.0, 0.0, 0.0), 0], [Vector3(3.0, 0.0, 0.0), 0], [Vector3(3.0, 0.0, 0.0), CoopProtocol.HERO_AWAY]]:
		me.global_position = case[0]
		_show_at(ally, big, IDLE, 0.0)
		if swing != null:
			swing.stop()
		_show_at(ally, big, clip, 0.0, 1.0, 0.15, {"flags": case[1]})
		await get_tree().create_timer(0.2).timeout
		heard.append(swing != null and swing.playing)
	assert_true(heard == [false, true, false], "its swings are heard from near only, and not of a fox that is away (%s)" % [heard])
	_show_at(ally, big, IDLE, 0.0)

	ally.fx.strike(unit.enemy)
	await _frames(1)
	assert_true(ally.sword_effects() != null and ally.sword_effects()._sprays[-1].places() == 1, "a hit of theirs sprays off the unit")
	assert_true(wire.sent == 0 and unit.enemy.health.hp == unit.enemy.health.max_hp, "no unit is hurt by any of it")
	assert_true(_shakes == shakes and Engine.time_scale == 1.0, "nothing shakes or holds this screen")
	assert_true(told.is_empty(), "and the HUD hears nothing (%s)" % [told])

	EventBus.sword_charge_changed.disconnect(charge)
	EventBus.sword_rage_changed.disconnect(rage)
	me.queue_free()
	ally.queue_free()
	unit.enemy.queue_free()
	wire.queue_free()
	await get_tree().create_timer(0.5).timeout


func test_marks_from_snapshots() -> void:
	print("[TEST] the next mark of the other player's clip reaches their fox")
	var ally := CoopAlly.new()
	add_child(ally)
	ally.setup(1, "Ban")
	var client := CoopClient.new()
	client.slot = 0
	client.allies = {1: ally} as Dictionary[int, CoopAlly]
	var clip := &"combo/Great_1"
	var mark := func(at: float, name: StringName, phase: float) -> Dictionary:
		var hero := _clip_pose(ally, &"frost", name, phase, {"slot": 1, "pos": Vector3.ZERO, "yaw": 0.0})
		return {"at": at, "heroes": [hero], "units": {}}
	client._snapshots.assign([mark.call(1.0, clip, 0.3), mark.call(1.1, clip, 0.5)])
	client._show(1.02)
	var length := ally._player.get_animation(clip).length
	assert_true(absf(ally._player.current_animation_position - 0.34 * length) < 0.02 and absf(ally._player.get_playing_speed() - 0.16 * length / 0.08) < 0.05,
			"between two marks of a clip it heads for the later one, there on time (%.2f at %.2f)" % [ally._player.current_animation_position, ally._player.get_playing_speed()])
	var speed := ally._player.get_playing_speed()
	client._snapshots.assign([mark.call(1.1, clip, 0.5), mark.call(1.2, &"combo/Great_2", 0.1)])
	client._show(1.12)
	assert_true(String(ally._player.assigned_animation) == String(clip) and ally._player.get_playing_speed() == speed,
			"before another clip it goes on at the speed it has")
	client._show(1.18)
	assert_true(String(ally._player.assigned_animation) == "combo/Great_2" and ally._player.get_playing_speed() == 1.0, "then takes up the next one")
	client.free()
	ally.queue_free()
	await get_tree().process_frame


## The sparks of a hit, keeping which way each cut lay.
class CutSpy extends "res://art/vfx/fox_commander/combo7_hit_fx.gd":
	var cuts: Array

	func spawn_hit(_at: Vector3, dir: Vector3) -> void:
		cuts.append(dir)


func test_spell_snatching() -> void:
	print("[TEST] Spell Snatcher on a caster of the server")
	var me := COMMANDER.instantiate() as CharacterBody3D
	add_child(me)
	me.set_physics_process(false)
	var wire := Wire.new()
	add_child(wire)
	CoopMode.start(CoopMode.Role.CLIENT, wire)
	var archer := (load("res://entities/enemy/archer.tscn") as PackedScene).instantiate() as Enemy
	add_child(archer)
	archer.global_position = Vector3(4.0, 0.0, 0.0)
	var puppet := CoopPuppet.new()
	puppet.setup(archer, 9, wire)
	archer.spawn_grace = false
	await _frames(2)
	var runner := me.get(&"passive_runner") as PassiveRunner
	runner.reset()
	runner.set_card_level(&"spell_echo", 1)
	var card := runner.get_effect(&"spell_echo") as SpellEchoPassive
	card.on_skill_cast(&"test", Vector3.ZERO)
	wire.moves.clear()
	var full := card.blade_count()
	card.snatch()
	assert_true(full == 3 and card.blade_count() == full and wire.moves.is_empty(), "at an archer that draws nothing the blades wait (%d)" % card.blade_count())
	puppet._status |= CoopProtocol.UNIT_CHANNELING
	card.snatch()
	var aimed := wire.moves.filter(func(move: Array) -> bool: return move[1] == &"fire" and move[2][2] == archer)
	assert_true(card.blade_count() == 0 and aimed.size() == full, "all fly at one the server says is drawing its shot (%d left, %d at it)" % [card.blade_count(), aimed.size()])

	runner.reset()
	CoopMode.stop()
	me.queue_free()
	archer.queue_free()
	wire.queue_free()
	await get_tree().create_timer(0.5).timeout


## Keeps what a client would have put on the line.
class ErrorCounter extends Logger:
	var count := 0

	func _log_error(_function: String, _file: String, _line: int, _code: String, _rationale: String, _editor_notify: bool,
			error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
		count += int(error_type == ERROR_TYPE_SCRIPT)


class PartyLine extends CoopTransport:
	var sent: Array[Dictionary] = []

	func send(_peer: int, bytes: PackedByteArray) -> void:
		sent.append(CoopProtocol.decode(bytes))


func test_spirit_foxes() -> void:
	print("[TEST] the other player's spirit foxes")
	var pair := _pair(Vector3(-9.0, 0.0, 0.0))
	var me: CharacterBody3D = pair[0]
	var ally: CoopAlly = pair[1]
	var wire := Wire.new()
	add_child(wire)
	var near := _copy_of_unit(Vector3(5.0, 0.0, 0.0), wire)
	var far := _copy_of_unit(Vector3(-4.0, 0.0, 6.0), wire)
	var sounds: Array = []
	var hear := func(id: StringName, _at: Vector3, _v: int) -> void: sounds.append(id)
	EventBus.sfx_requested.connect(hear)
	var foxes := func() -> Array: return ally.find_children("*", "SpiritFox", true, false)
	ally.fx.set_cards([[&"kill_streak", 1, [0]]])
	await _frames(4)
	var card := ally.fx._passives.get_effect(&"kill_streak") as KillStreakPassive
	var pack := int(card.value(&"foxes"))
	assert_true(pack == 2 and foxes.call().size() == pack and card.fox_count() == pack, "its foxes run beside the other fox (%d)" % foxes.call().size())
	await _frames(30)
	assert_true(foxes.call().all(func(fox: SpiritFox) -> bool: return fox.charge == 0.0), "dim while the owner's do not fight along")
	ally.fx.set_cards([[&"kill_streak", 1, [1]]])
	await _frames(30)
	assert_true(foxes.call().all(func(fox: SpiritFox) -> bool: return fox.charge > 0.0), "and brighter once they do")
	ally.fx.card_move(&"kill_streak", &"hunt", [near.enemy])
	ally.fx.card_move(&"kill_streak", &"hunt", [far.enemy])
	var out: Array = foxes.call().filter(func(fox: SpiritFox) -> bool: return fox.is_pouncing())
	assert_true(out.size() == 2 and card._hunts[0]["prey"] == near.enemy and card._hunts[1]["prey"] == far.enemy,
			"two pounces close together take two foxes, each at its unit (%d)" % out.size())
	assert_true(sounds.has(&"assassin_dash"), "from near they are heard")
	await get_tree().create_timer(1.5).timeout
	assert_true(card._hunts.is_empty() and foxes.call().all(func(fox: SpiritFox) -> bool: return not fox.is_pouncing()), "and they come home")
	assert_true(sounds.has(&"sword_hit_bone"), "after the bite")

	me.global_position = Vector3(-60.0, 0.0, 0.0)
	sounds.clear()
	ally.fx.card_move(&"kill_streak", &"hunt", [near.enemy])
	await get_tree().create_timer(1.0).timeout
	assert_true(sounds.is_empty(), "from far nothing is heard (%s)" % [sounds])

	ally.fx.card_move(&"kill_streak", &"hunt", [near.enemy])
	ally.fx.card_move(&"kill_streak", &"hunt", [far.enemy])
	near.enemy.is_dead = true
	far.enemy.queue_free()
	await get_tree().create_timer(1.5).timeout
	assert_true(card._hunts.is_empty(), "a unit that dies or goes while a fox is on its way breaks nothing")

	ally.show_pose(Vector3.ZERO, 0.0, _pose({"flags": CoopProtocol.HERO_AWAY}))
	await _frames(2)
	assert_true(foxes.call().is_empty(), "a fox in the quarter takes its spirit foxes with it")
	ally.show_pose(Vector3.ZERO, 0.0, _pose())
	await _frames(2)
	assert_true(foxes.call().size() == pack, "and has them again when it is back")
	ally.fx.card_move(&"kill_streak", &"hunt", [near.enemy])
	ally.show_pose(Vector3.ZERO, 0.0, _pose({"flags": CoopProtocol.HERO_DEAD}))
	await _frames(2)
	card = ally.fx._passives.get_effect(&"kill_streak") as KillStreakPassive
	assert_true(foxes.call().size() == pack and card._hunts.is_empty(), "beside a fallen fox they stay, and hunt no more")
	ally.show_pose(Vector3.ZERO, 0.0, _pose({"flags": CoopProtocol.HERO_AWAY}))
	await _frames(2)
	assert_true(foxes.call().is_empty(), "a fallen fox that goes to the quarter leaves none behind")
	ally.show_pose(Vector3.ZERO, 0.0, _pose())
	await _frames(2)
	ally.fx.set_cards([[&"kill_streak", 3, [0]]])
	await _frames(2)
	card = ally.fx._passives.get_effect(&"kill_streak") as KillStreakPassive
	assert_true(foxes.call().size() == int(card.value(&"foxes")) and ally.fx._passives.get_effect(&"kill_streak").level == 3, "a higher level keeps them")
	ally.fx.set_cards([])
	await _frames(2)
	assert_true(foxes.call().is_empty(), "and dropping the card takes them away")

	# A fox that has bitten is gone in fire for a while: one still burning out stays, one that is out comes back for the hunt.
	ally.fx.set_cards([[&"kill_streak", 1, [0]]])
	await _frames(2)
	card = ally.fx._passives.get_effect(&"kill_streak") as KillStreakPassive
	var first := card._foxes[card._next]
	var second := card._foxes[(card._next + 1) % card._foxes.size()]
	first._presence = SpiritFox.Presence.VANISHING
	ally.fx.card_move(&"kill_streak", &"hunt", [near.enemy])
	assert_true(card._hunts.size() == 1 and card._hunts[0]["fox"] == second, "a fox burning out is not sent")
	ally.fx.set_cards([])
	await _frames(2)
	ally.fx.set_cards([[&"kill_streak", 1, [0]]])
	await _frames(2)
	card = ally.fx._passives.get_effect(&"kill_streak") as KillStreakPassive
	first = card._foxes[card._next]
	first._presence = SpiritFox.Presence.GONE
	ally.fx.card_move(&"kill_streak", &"hunt", [near.enemy])
	assert_true(card._hunts.size() == 1 and card._hunts[0]["fox"] == first and first.is_pouncing() and first._presence != SpiritFox.Presence.GONE,
			"one that is gone is back for its pounce")
	await get_tree().create_timer(1.5).timeout

	var others: Array[CoopAlly] = []
	for i in 4:
		var one := CoopAlly.new()
		add_child(one)
		one.setup(2 + i % 3, "B%d" % i)
		one.show_pose(Vector3(i * 2.0, 0.0, 3.0), 0.0, _pose())
		others.append(one)
	var spent := func() -> float:
		var started := Time.get_ticks_usec()
		for i in 120:
			await get_tree().process_frame
		return (Time.get_ticks_usec() - started) / 120000.0
	var without: float = await spent.call()
	for one in others:
		one.fx.set_cards([[&"kill_streak", 1, [0]]])
	await _frames(4)
	var with_cards: float = await spent.call()
	print("  FRAME 4 allies: %.2f ms without spirit foxes, %.2f ms with 8" % [without, with_cards])

	EventBus.sfx_requested.disconnect(hear)
	for one in others:
		one.queue_free()
	me.queue_free()
	ally.queue_free()
	near.enemy.queue_free()
	wire.queue_free()
	await get_tree().process_frame


func _until(what: Callable, limit := 6.0) -> bool:
	while limit > 0.0 and not what.call():
		await get_tree().create_timer(0.1).timeout
		limit -= 0.1
	return what.call()


## One player's line, without a game behind it.
class Guest extends CoopTransport:
	var slot := -1
	var room := {}
	var over := &""

	func _ready() -> void:
		super()
		opened.connect(func() -> void: send(SERVER, CoopProtocol.hello("Guest", "", randi() | 1)))
		packet_received.connect(_hear)

	func _hear(_peer: int, bytes: PackedByteArray) -> void:
		var packet := CoopProtocol.decode(bytes)
		var kind: int = packet.get("kind", 0)
		if kind == CoopProtocol.Kind.WELCOME:
			slot = packet["slot"]
		elif kind == CoopProtocol.Kind.ROOM:
			room = packet
		elif kind == CoopProtocol.Kind.SIGNAL and CoopRelay.SIGNALS[packet["index"]] == &"run_ended":
			over = packet["args"][0]

	func wish(what: CoopProtocol.Ask, number := 0.0) -> void:
		send(SERVER, CoopProtocol.ask(what, number, "", ""))


func test_dash_trail() -> void:
	print("[TEST] the trail after a dodge")
	var errors := ErrorCounter.new()
	OS.add_logger(errors)
	var pair := _pair(Vector3(1.0, 0.0, 0.0))
	var me: CharacterBody3D = pair[0]
	var ally: CoopAlly = pair[1]
	me.set_physics_process(false)
	await _frames(2)
	var lines := func() -> Array: return ally.find_children("DodgeSpeedLines", "", true, false)
	var shown := func() -> bool: return lines.call().size() == 1 and (lines.call()[0] as Node3D).visible
	var hold := func(flags: int, frames: int) -> void:
		for i in frames:
			ally.show_pose(Vector3.ZERO, PI * 0.5, _pose({"flags": flags}))
			await get_tree().process_frame
	await hold.call(CoopProtocol.HERO_DODGING, 30)
	assert_true(not shown.call(), "in the other player's dodge there is no trail yet")
	await hold.call(CoopProtocol.HERO_RECOVERING, 30)
	assert_true(shown.call(), "it follows them while the dodge recharges")
	await get_tree().create_timer(0.3).timeout
	await hold.call(0, 30)
	assert_true(not shown.call(), "and fades out once the dodge is ready")
	for gone: int in [CoopProtocol.HERO_AWAY, CoopProtocol.HERO_DEAD]:
		await hold.call(CoopProtocol.HERO_RECOVERING, 30)
		await hold.call(CoopProtocol.HERO_RECOVERING | gone, 30)
		await get_tree().create_timer(0.3).timeout
		assert_true(lines.call().size() == 1 and not (lines.call()[0] as Node3D).visible,
				"none for a fox that is %s" % ["off the field" if gone == CoopProtocol.HERO_AWAY else "down"])

	var mine := me.find_child("Model", true, false).find_child("DodgeSpeedLines", false, false) as Node3D
	assert_true(mine != null, "this player's own trail still hangs behind its model")

	var client := CoopClient.new()
	var line := PartyLine.new()
	client.transport.free()
	client.transport = line
	client.commander = me
	var told: Array = []
	for state: Array in [[1.0, false], [0.0, false], [1.0, true]]:
		me.set(&"_dodge_cooldown_timer", state[0])
		me.set(&"is_dodging", state[1])
		line.sent.clear()
		client._send_pose()
		told.append(int(line.sent[0]["pose"]["flags"]) & CoopProtocol.HERO_RECOVERING != 0)
	me.set(&"_dodge_cooldown_timer", 0.0)
	me.set(&"is_dodging", false)
	assert_true(told == [true, false, false], "a player's pose says so only while their dodge recharges (%s)" % [told])
	client.free()

	var bare := Node.new()
	add_child(bare)
	var trail := DodgeTrail.new()
	bare.add_child(trail)
	trail.set_active(true)
	for i in 5:
		await get_tree().process_frame
	trail.set_active(false)
	for i in 5:
		await get_tree().process_frame
	assert_true(not trail.is_processing(), "a trail with no model to hang behind does nothing")

	bare.queue_free()
	me.queue_free()
	ally.queue_free()
	await get_tree().process_frame
	OS.remove_logger(errors)
	assert_true(errors.count == 0, "and no script error in any of it (%d)" % errors.count)


func test_room() -> void:
	print("[TEST] the room before the run")
	var server := CoopServer.new()
	server.port = PORT
	add_child(server)
	assert_true(not server.run.is_open, "the room is open before the map is loaded")
	var guests: Array[Guest] = []
	for i in 2:
		var guest := Guest.new()
		add_child(guest)
		guest.join("ws://127.0.0.1:%d" % PORT)
		await _until(func() -> bool: return guest.slot >= 0)
		guests.append(guest)
	var a := guests[0]
	var b := guests[1]
	await _until(func() -> bool: return not b.room.is_empty())
	assert_true(a.room["owner"] == a.slot and b.room["owner"] == a.slot and not a.room["begun"], "who came first owns the room, and the run waits")
	assert_true(await _until(func() -> bool: return a.room["server_load"] == 100, 30.0) and server.run.is_open, "the players hear when the server has it")
	a.wish(CoopProtocol.Ask.LOADED, 1.0)
	b.wish(CoopProtocol.Ask.LOADED, 0.4)
	assert_true(await _until(func() -> bool: return a.room["loads"] == {a.slot: 100, b.slot: 40}), "and how far each of them is (%s)" % [a.room["loads"]])
	b.send(CoopTransport.SERVER, CoopProtocol.ping(1, 164))
	assert_true(await _until(func() -> bool: return a.room["pings"].get(b.slot) == 164), "and what ping the other has (%s)" % [a.room["pings"]])
	a.wish(CoopProtocol.Ask.BEGIN)
	await get_tree().create_timer(0.4).timeout
	assert_true(not server._has_begun, "nobody can start it while one is still loading")
	b.wish(CoopProtocol.Ask.LOADED, 1.0)
	b.wish(CoopProtocol.Ask.BEGIN)
	await get_tree().create_timer(0.4).timeout
	assert_true(server.is_all_loaded() and not server._has_begun, "somebody else cannot start it")
	a.close_with(CoopProtocol.leave())
	assert_true(await _until(func() -> bool: return b.room["owner"] == b.slot), "when the owner leaves the room goes to who is left")
	b.wish(CoopProtocol.Ask.BEGIN)
	assert_true(await _until(func() -> bool: return b.room["begun"]) and server._has_begun, "who then starts it, alone if need be")
	var c := Guest.new()
	add_child(c)
	c.join("ws://127.0.0.1:%d" % PORT)
	assert_true(await _until(func() -> bool: return not c.room.is_empty()) and c.room["begun"], "somebody who comes later goes straight into the run")
	c.wish(CoopProtocol.Ask.ABANDON)
	await get_tree().create_timer(0.4).timeout
	assert_true(not server.run.ended, "only the owner can give the run up")
	b.wish(CoopProtocol.Ask.ABANDON)
	assert_true(await _until(func() -> bool: return c.over == &"ABANDONED" and b.over == &"ABANDONED"), "and then it ends for both")
	server._closing = true
	for guest: Guest in [b, c]:
		guest.close()
