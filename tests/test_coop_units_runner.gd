extends Node3D
## Automated test runner for the units of a co-op fight, with the server's unit and the client's copy of it
## in one process and the packets passed by hand:
## - every effect of a skill, a card or a weapon reaches the server's unit, and shows on the copy
## - so does what the passive cards and the swords of a boss do
## - a boss shrugs off what stuns or moves a regular unit, a tower's shot on a client does nothing
## - a skill hit out of reach or too strong is refused, one of several in a row is not
## - a decoy calls units to where it stands, a freeze that waits for no rest is let through
## - what a demon sets down is hit as what hit it, and a rock is sent back
## - a demon's blow holds every player it has hurt, a seal on the ground is set off by any of them
## - what an elite of the cave leaves is cut by whoever swings at it, and its copy with it
## - the moves of a boss show on its copy: the whirl and the thrown axe of a Bulwark, chains, a rock, a dive, clips made late
## - a clip the server holds still for a moment goes on afterwards, and a hit still stops one for a moment
## - a kill pays both players, and is a kill of the commander only for the one who made it

const GRUNT := preload("res://entities/enemy/grunt.tscn")
const BULWARK := preload("res://entities/enemy/bulwark.tscn")
const DRAGON := preload("res://entities/enemy/demon/boss/black_dragon/black_dragon.tscn")
const ALTAR := preload("res://entities/enemy/demon/boss/sacrifice_hierophant/blood_altar.tscn")
const ROCK := preload("res://entities/enemy/demon/elite/return_rock.tscn")
const CALLER := preload("res://entities/enemy/demon/meteor_caller.tscn")
const LEECH := preload("res://entities/enemy/demon/mana_leech.tscn")
const TRAP := preload("res://entities/enemy/demon/boss/abyss_duelist/duelist_trap.tscn")
const BonePile := preload("res://levels/cave/enemies/bone_pile.gd")

var passes: int = 0
var fails: int = 0
var server: CoopServer
var hero: CoopHeroProxy
var commander: Node3D
var _died: Array[Array] = []
var _own_kills := 0
var _by_sword := false


func _ready() -> void:
	server = QuietServer.new()
	hero = CoopHeroProxy.new()
	hero.flags = 0
	add_child(hero)
	commander = Node3D.new()
	add_child(commander)
	EventBus.enemy_died.connect(func(_type: StringName, _wave: int, gold: int, _xp: float, _mithril: int, _pos: Vector3,
			killer: StringName, by_hero: bool, _hazard: bool) -> void: _died.append([gold, killer, by_hero]))
	EventBus.commander_enemy_killed.connect(func(_c: Node, by_sword: bool) -> void:
		_own_kills += 1
		_by_sword = by_sword)
	test_effects()
	test_card_effects()
	test_sword_limits()
	test_boss_and_towers()
	test_skill_hits()
	test_kills()
	test_held_clip()
	test_decoy()
	test_freeze_anew()
	test_props()
	test_demon_blows()
	test_trap()
	test_cuts()
	test_boss_moves()
	print("TEST SUMMARY: %d PASSED, %d FAILED" % [passes, fails])
	server.free()
	get_tree().quit(0 if fails == 0 else 1)


func assert_true(cond: bool, test_name: String) -> void:
	if cond:
		passes += 1
		print("  [PASS] %s" % test_name)
	else:
		fails += 1
		printerr("  [FAIL] %s" % test_name)


## Takes packets, but opens no port and no run.
class QuietServer extends CoopServer:
	func _ready() -> void:
		set_physics_process(false)


## Hands the packets of a copy to the server, as the network would.
class Wire extends Node:
	var server: CoopServer
	var hero: CoopHeroProxy

	func send_effect(packet: PackedByteArray) -> void:
		server._take_effect(hero, CoopProtocol.decode(packet))

	func send_hit(id: int, info: DamageInfo) -> void:
		server._take_hit(hero, CoopProtocol.decode(CoopProtocol.hit(id, server.now, server.now, hero.global_position, info)))

	func send_taunt(id: int, seconds: float, lure: Variant) -> void:
		server._take_taunt(hero, CoopProtocol.decode(CoopProtocol.taunt(id, seconds, lure)))


#region Tests
## The wind-up of a dash stands still at its last pose; the run after it does not.
func test_held_clip() -> void:
	var unit := GRUNT.instantiate() as Enemy
	add_child(unit)
	var puppet := CoopPuppet.new()
	puppet.setup(unit, 9, self)
	var player := unit.anim_player
	var show := func(clip: int, speed: float) -> void:
		puppet.show(Vector3.ZERO, 0.0, {"clip": clip, "phase": 0.1, "speed": speed, "hp": 1.0, "status": 0})
	show.call(0, 1.0)
	show.call(0, 0.0)
	assert_true(player.speed_scale == 0.0, "a clip the server holds stands still here too")
	show.call(1, 1.4)
	assert_true(is_equal_approx(player.speed_scale, 1.4), "the next one plays again (speed %.1f)" % player.speed_scale)
	player.speed_scale = 0.0
	show.call(1, 1.4)
	assert_true(player.speed_scale == 0.0, "the pause of a hit is left to end by itself")
	player.speed_scale = 1.4
	show.call(1, 0.7)
	assert_true(is_equal_approx(player.speed_scale, 0.7), "and then the server's speed counts again")
	unit.queue_free()


func test_effects() -> void:
	var pair := _pair(GRUNT)
	var unit: Enemy = pair[0]
	var copy: Enemy = pair[1]
	copy.apply_slow(0.3, 2.0, Enums.DamageType.MAGIC, &"torrent")
	assert_true(is_equal_approx(unit.get_slow_factor(), 0.7), "a slow reaches the server's unit")
	copy.apply_slow(0.2, 2.0, -1, &"vortex")
	assert_true(unit._slows.size() == 2, "the slows of two cards stay apart")
	copy.apply_wound(0.25, 3.0)
	assert_true(is_equal_approx(unit.wound_pct, 0.25), "a wound does")
	copy.apply_burn(40.0, 4.0, Enums.DamageType.MAGIC, commander, 1.5)
	assert_true(is_equal_approx(unit.burn_per_tick, 15.0) and unit.burn_source == hero, "a burn does, from the player who lit it")
	copy.apply_skill_slide(Vector3(2.0, 0.0, 0.0), 0.3, true)
	assert_true(unit._pulled and is_equal_approx(unit._nudge_offset.x, 2.0), "a pull does")
	assert_true(copy.apply_freeze(1.0) and unit.frozen_timer > 0.0, "a freeze does")
	assert_true(not copy.apply_stun(1.0), "right after it the unit cannot be stunned, and the copy knows")
	_show(pair)
	assert_true(copy.burn_timer > 0.0 and copy.wound_timer > 0.0 and copy.get_slow_factor() < 1.0 and copy.frozen_timer > 0.0,
			"the copy shows it slowed, burning, wounded and frozen")
	unit._slows.clear()
	unit.burn_timer = 0.0
	unit.wound_timer = 0.0
	unit.frozen_timer = 0.0
	_show(pair)
	assert_true(copy.burn_timer == 0.0 and copy.wound_timer == 0.0 and copy.get_slow_factor() == 1.0 and copy.frozen_timer == 0.0
			and copy._frozen_meshes.is_empty(), "and stops showing it once it is over")
	_done(pair)

	pair = _pair(GRUNT)
	(pair[1] as Enemy).apply_displacement(Vector3.RIGHT, 2.0)
	assert_true((pair[0] as Enemy).current_state == Enums.EnemyState.STAGGER and (pair[0] as Enemy).velocity.x > 0.0, "a push staggers it")
	unit = pair[0]
	unit.spawn_grace = true
	_show(pair)
	assert_true((pair[1] as Enemy).take_damage(_skill_hit(10.0)) == 0 and unit.health.hp == unit.health.max_hp,
			"a unit still walking in takes no hit on either side")
	_done(pair)


## What the passive cards and the swords of a boss do besides damage.
func test_card_effects() -> void:
	var pair := _pair(GRUNT)
	var unit: Enemy = pair[0]
	var copy: Enemy = pair[1]
	assert_true(copy.apply_launch(2.0, 0.5) and unit.is_thrown_up() and copy.is_thrown_up(), "a throw reaches the server's unit, and the copy flies at once")
	assert_true(copy.apply_launch(2.0, 0.5), "one in the air can be thrown again")
	copy.net_link.drag(Vector3(0.3, 0.0, 0.0), 1.5, 0.01)
	assert_true(unit._pulled, "a whirlwind drags it")
	unit._pulled = false
	copy.net_link.drag(Vector3(0.3, 0.0, 0.0), 1.5, 0.01)
	assert_true(not unit._pulled, "and does not send a packet each tick")
	assert_true(copy.apply_heal_cut(1.0, 0.2, &"soul_harvest") and unit.is_heal_sealed(), "its healing is sealed")
	_done(pair)

	pair = _pair(GRUNT)
	unit = pair[0]
	copy = pair[1]
	assert_true(not copy.seems_lunging() and not copy.break_lunge(1.0), "a unit that does not charge has no charge to stop")
	unit.rush_active = true
	_show(pair)
	assert_true(copy.seems_lunging() and copy.break_lunge(1.0) and not unit.rush_active, "the copy knows a charge, and the server stops it")
	unit.grant_ward()
	var info := _skill_hit(10.0)
	info.guard_break = 3.0
	copy.take_damage(info)
	assert_true(not unit.has_ward and unit.ward_off_left > 0.0 and unit.health.hp < unit.health.max_hp, "a blow that breaks guards does so on the server")
	assert_true(HeroAlly.turn(copy, 5.0, 1.0) == null and not copy.is_ally, "a unit of the server does not change sides")
	hero.cleanses_dead = true
	unit.take_damage(DamageInfo.outgoing(99999.0, 1.0, Enums.DamageType.PHYSICAL, hero))
	assert_true(unit.cleansed, "the dead of a player with the card cannot be used again")
	hero.cleanses_dead = false
	_done(pair)

	pair = _pair(GRUNT)
	var ally := GRUNT.instantiate() as Enemy
	ally.is_ally = true
	add_child(ally)
	var before: int = (pair[0] as Enemy).health.hp
	(pair[1] as Enemy).take_damage(DamageInfo.outgoing(10.0, 1.0, Enums.DamageType.PHYSICAL, ally))
	assert_true((pair[0] as Enemy).health.hp < before and (pair[0] as Enemy).health.hit_by_commander, "what fights for a player hurts the server's units, in the player's name")
	ally.free()
	_done(pair)


## A sword may strike with two damage types at once and throw back farther than the plain one.
func test_sword_limits() -> void:
	var pair := _pair(GRUNT)
	server.run = CoopHostRun.new()
	var refused: int = server.stats["refused"]
	for damage_type: Enums.DamageType in [Enums.DamageType.PHYSICAL, Enums.DamageType.MAGIC]:
		var info := DamageInfo.outgoing(1.0, 1.0, damage_type, commander)
		info.hit_by_commander = true
		info.sword_knockback = CoopServer.STATS.sword_knockback_hit3 * 1.8
		(pair[1] as Enemy).take_damage(info)
	assert_true(server.stats["refused"] == refused, "both blows of one swing count (%s)" % [server.stats["refused_why"]])
	server.run.free()
	server.run = null
	_done(pair)


func test_boss_and_towers() -> void:
	var pair := _pair(BULWARK)
	assert_true(not (pair[1] as Enemy).apply_stun(1.0) and not (pair[1] as Enemy).apply_skill_slide(Vector3.RIGHT, 0.2),
			"a boss is not stunned or moved")
	_done(pair)
	pair = _pair(GRUNT)
	var tower := Node3D.new()
	add_child(tower)
	var shot := DamageInfo.new(50, Enums.DamageType.PHYSICAL, tower)
	assert_true((pair[1] as Enemy).take_damage(shot) == 0 and (pair[0] as Enemy).health.get_health_ratio() == 1.0,
			"a tower's shot on a client takes nothing")
	tower.free()
	_done(pair)


func test_skill_hits() -> void:
	var pair := _pair(GRUNT)
	var unit: Enemy = pair[0]
	var full := unit.health.hp
	(pair[1] as Enemy).take_damage(_skill_hit(3.0))
	(pair[1] as Enemy).take_damage(_skill_hit(3.0))
	assert_true(unit.health.hp <= full - 4, "two skill hits at once both count (%d of %d HP left)" % [unit.health.hp, full])
	assert_true(unit.is_dead == false and server.stats["refused"] == 0, "none is refused")
	(pair[1] as Enemy).health.hp = full
	(pair[1] as Enemy).take_damage(_skill_hit(999999.0))
	assert_true(server.stats["refused_why"].get(&"too_strong", 0) == 1, "an impossible one is")
	hero.position.x = CoopServer.SKILL_REACH + 5.0
	(pair[1] as Enemy).health.hp = full
	(pair[1] as Enemy).take_damage(_skill_hit(3.0))
	assert_true(server.stats["refused_why"].get(&"out_of_reach", 0) == 1, "and so is one from across the map")
	hero.position.x = 0.0
	_done(pair)


func test_kills() -> void:
	for who: Array in [[0, &"HERO"], [1, &"ALLY"]]:
		_died.clear()
		_own_kills = 0
		_by_sword = false
		var client := CoopClient.new()
		client.slot = who[0]
		client.commander = CharacterBody3D.new()
		var copy := _unit(GRUNT)
		copy.spawn_wave = 3
		var puppet := CoopPuppet.new()
		puppet.setup(copy, 5, client)
		client.units[5] = puppet
		client._run_event(CoopProtocol.decode(CoopProtocol.death(1, 1.0, 5, 0, 0, true, true)), 0.0)
		assert_true(_died.size() == 1 and _died[0][0] > 0 and _died[0][1] == who[1] and _died[0][2],
				"player %d is paid for the kill of player 0, as %s" % [who[0], who[1]])
		assert_true(_own_kills == int(who[0] == 0) and _by_sword == (who[0] == 0), "it is a kill of the commander only for the one who made it")
		assert_true(copy.is_dead and copy.current_state == Enums.EnemyState.DEAD, "the copy falls")
		client.commander.free()
		client.transport.free()
		client.free()
		copy.free()


class Decoy extends Node3D:
	func time_left() -> float:
		return 1.5


func test_decoy() -> void:
	server.run = CoopHostRun.new()
	add_child(server)
	var pair := _pair(GRUNT)
	var unit: Enemy = pair[0]
	var copy: Enemy = pair[1]
	commander.add_to_group(&"commander")
	copy.apply_commander_taunt(commander, 3.0)
	assert_true(unit.current_target == hero, "a cry calls a unit to the player")
	var decoy := Decoy.new()
	add_child(decoy)
	decoy.global_position = Vector3(4.0, 0.0, 0.0)
	copy.apply_commander_taunt(decoy, 3.0)
	var lure := unit.current_target
	assert_true(lure is CoopServer.Lure and lure.global_position.distance_to(decoy.global_position) < 0.02 and unit.taunted_by_decoy,
			"a decoy calls it to where the decoy stands, not to the player")
	copy.apply_commander_taunt(decoy, 3.0)
	assert_true(unit.current_target == lure, "asked again it stays there")
	(lure as CoopServer.Lure)._physics_process(1.4)
	assert_true(not lure.is_queued_for_deletion(), "it stands as long as the decoy")
	(lure as CoopServer.Lure)._physics_process(0.2)
	assert_true(lure.is_queued_for_deletion(), "and no longer")
	commander.remove_from_group(&"commander")
	decoy.free()
	_done(pair)
	server.run.free()
	server.run = null
	remove_child(server)


func test_freeze_anew() -> void:
	var pair := _pair(GRUNT)
	var unit: Enemy = pair[0]
	var copy: Enemy = pair[1]
	copy.apply_stun(0.5)
	unit.frozen_timer = 0.0
	assert_true(not copy.apply_freeze(1.0) and unit.frozen_timer == 0.0, "a common freeze waits for the rest after a stun")
	assert_true(copy.apply_freeze_anew(1.0) and unit.frozen_timer > 0.0, "the last blow of the ice sword does not")
	_done(pair)
	pair = _pair(BULWARK)
	assert_true(not (pair[1] as Enemy).apply_freeze_anew(1.0), "a boss is never frozen")
	_done(pair)


func test_props() -> void:
	var pair := _pair(ALTAR)
	var unit := pair[0] as DemonProp
	for each: DemonProp in [pair[0], pair[1]]:
		each.hits_to_break = 5
		each.health.max_hp = 5
		each.health.hp = 5
	hero.position.x = CoopServer.SKILL_REACH - 10.0
	(pair[1] as Enemy).take_damage(_skill_hit(30.0))
	assert_true(unit.health.hp == 4 and server.stats["refused"] == 0, "a skill from afar chips what a boss set down (%s)" % [server.stats["refused_why"]])
	hero.position.x = 0.0
	_done(pair)

	pair = _pair(ROCK)
	var caller := _unit(CALLER) as MeteorCaller
	var rock := pair[0] as ReturnRock
	rock.global_position = Vector3(1.5, 0.0, 0.0)
	rock.hang(caller, DemonArea.line(rock.global_position, Vector3.LEFT, 10.0, 2.0), 0.5)
	rock.fly(DemonStrike.new(caller, 5), caller.demon())
	(pair[1] as Enemy).take_damage(_skill_hit(5.0))
	assert_true(rock.is_going_back(), "a hit on the copy of a rock sends the server's back")
	_done(pair)
	pair = _pair(ROCK)
	rock = pair[0]
	rock.global_position = Vector3(0.5, 0.0, 0.0)
	rock.hang(caller, DemonArea.line(rock.global_position, Vector3.LEFT, 10.0, 2.0), 0.5)
	rock.fly(DemonStrike.new(caller, 5), caller.demon())
	hero.flags = CoopProtocol.HERO_SWINGING
	hero.yaw = PI * 0.5
	rock._fly_out(0.01)
	assert_true(rock.is_going_back(), "and so does a swing that is out as it arrives")
	hero.flags = 0
	caller.free()
	_done(pair)


func _grips(of: CoopHeroProxy, act: Callable) -> Array:
	var seen := []
	var note := func(what: CoopProtocol.Grip, _seconds: float, _toward: Vector3, _speed: float, _stop: float) -> void: seen.append(what)
	of.controlled.connect(note)
	act.call()
	of.controlled.disconnect(note)
	return seen


func test_demon_blows() -> void:
	var boss := _unit(DRAGON) as DemonBoss
	boss.global_position = Vector3(5.0, 0.0, 0.0)
	var other := CoopHeroProxy.new()
	other.slot = 1
	other.flags = 0
	add_child(other)
	hero.health.max_hp = 100
	hero.health.hp = 100
	other.health.max_hp = 100
	other.health.hp = 100
	other.global_position = Vector3(0.0, 0.0, 1.0)
	var m := DemonBossMove.new()
	m.id = &"test"
	m.power = 1.0
	m.pull = 2.0
	m.stun = 1.0
	m.slows = true
	m.lock = 3.0
	m.blind = 2.0
	var all := [CoopProtocol.Grip.PULL, CoopProtocol.Grip.STUN, CoopProtocol.Grip.SLOW, CoopProtocol.Grip.BLIND, CoopProtocol.Grip.LOCK]
	var area := DemonArea.circle(Vector3.ZERO, 3.0)
	var mine := []
	var theirs := _grips(other, func() -> void: mine.append_array(_grips(hero, func() -> void: boss.land(area, m))))
	assert_true(mine == all and theirs == all, "a blow pulls, stuns, slows, blinds and locks every player it hits (%s, %s)" % [mine, theirs])
	assert_true(hero.health.hp == 100 and hero.hp_left() < 100, "the HP the others see stays as the player told it")
	other.flags = CoopProtocol.HERO_DODGING
	theirs = _grips(other, func() -> void: boss.land(area, m))
	assert_true(theirs.is_empty(), "one in a dodge is left alone")
	boss.free()

	var leech := _unit(LEECH)
	server._units[1] = leech
	server._peers[7] = {"proxy": hero, "packets": 0, "hits": 0, "asks": 0}
	server._has_begun = true
	var drained := _grips(hero, func() -> void: server._on_packet(7, CoopProtocol.swing_result(1, true)))
	assert_true(drained == [CoopProtocol.Grip.DELAY], "a leech whose swing has hit there draws the cooldowns out")
	server._peers.clear()
	server._units.clear()
	leech.free()
	other.free()


func test_trap() -> void:
	var boss := _unit(DRAGON) as DemonBoss
	var other := CoopHeroProxy.new()
	other.flags = 0
	add_child(other)
	other.global_position = Vector3(30.0, 0.0, 0.0)
	var trap := TRAP.instantiate() as DuelistTrap
	trap.position = Vector3(30.0, 0.0, 0.0)
	add_child(trap)
	var m := DemonBossMove.new()
	m.size = 3.0
	m.duration = 10.0
	m.power = 1.0
	trap.lay(boss, m, AbyssDuelistData.new())
	trap._physics_process(5.0)
	assert_true(trap.is_set_off(), "the second player sets a seal off as well as the first")
	trap.free()
	other.free()
	boss.free()


func test_cuts() -> void:
	var scenery := CoopScenery.new()
	scenery.relay = CoopRelay.new()
	add_child(scenery)
	var told: Array[Array] = []
	scenery.shown.connect(func(what: Array) -> void: told.append(what))
	var other := CoopHeroProxy.new()
	other.slot = 1
	other.flags = 0
	add_child(other)
	other.global_position = Vector3(30.0, 0.0, 0.0)
	var piles: Array[Node3D] = []
	for i in 2:
		var pile := BonePile.new() as Node3D
		pile.call(&"setup", 3.0, 2, false)
		add_child(pile)
		pile.global_position = Vector3(31.0, 0.0, 0.0)
		piles.append(pile)
	piles[1].global_position.x = -31.0
	scenery._things._numbers[piles[0]] = 4
	scenery.take_swing(hero, Vector3.RIGHT)
	assert_true(piles[0].get(&"cuts_left") == 2 and told.is_empty(), "a swing far away cuts nothing")
	scenery.take_swing(other, Vector3.RIGHT)
	assert_true(piles[0].get(&"cuts_left") == 1 and piles[1].get(&"cuts_left") == 2, "that of the player next to it does")
	assert_true(told == [["thing_call", 4, &"cut", [["@hero", 1], Vector3.RIGHT]]], "and the players hear whose it was (%s)" % [told])
	scenery.take_swing(other, Vector3.RIGHT)
	assert_true(piles[0].is_queued_for_deletion() and piles[0].get(&"cut_by") == other, "the last cut scatters it, in that player's name")

	CoopMode.role = CoopMode.Role.CLIENT
	EventBus.commander_swing_struck.emit(1, Vector3.RIGHT)
	hero.global_position = Vector3(-32.0, 0.0, 0.0)
	EventBus.commander_swing_struck.emit(1, Vector3.RIGHT)
	assert_true(piles[1].get(&"cuts_left") == 2, "a copy waits for the word of the server")
	CoopMode.role = CoopMode.Role.NONE
	EventBus.commander_swing_struck.emit(1, Vector3.RIGHT)
	assert_true(piles[1].get(&"cuts_left") == 1, "in a run alone the sword cuts at once")
	hero.global_position = Vector3.ZERO
	for pile in piles:
		pile.free()
	other.free()
	scenery.relay.free()
	scenery.free()


## What the server sends, instead of a network.
class Post extends CoopTransport:
	var sent: Array[Dictionary] = []

	func send(_peer: int, bytes: PackedByteArray) -> void:
		sent.append(CoopProtocol.decode(bytes))


## Two words of the server, and time for the copy to get to where they say.
func _tell(post: Post, scenery: CoopScenery, copy: Enemy) -> int:
	post.sent.clear()
	server._tell_acts()
	server._tell_bodies()
	for packet in post.sent:
		scenery.show(packet["what"])
	for i in 6:
		copy.net_link._physics_process(1.0 / 60.0)
	return post.sent.size()


func test_boss_moves() -> void:
	var post := Post.new()
	var kept := server.transport
	server.transport = post
	server._peers[7] = {"proxy": hero}
	server._seq[7] = 0
	var scenery := CoopScenery.new()
	add_child(scenery)
	var pair := []
	scenery.unit_of = func(_id: int) -> Node: return pair[1]

	pair.assign(_pair(BULWARK))
	var boss := pair[0] as Bulwark
	var copy := pair[1] as Bulwark
	for each: Bulwark in [boss, copy]:
		each._set_style(Bulwark.Style.BUTCHER)
	_tell(post, scenery, copy)
	assert_true(_tell(post, scenery, copy) == 0, "a boss that does nothing new is told once")
	var model := copy.get_node(^"Model") as Node3D
	boss.play_spin()
	var numbers := boss.data as BossData
	for i in ceili((numbers.spin_windup + 0.3) * 60.0):
		boss._process(1.0 / 60.0)
	_tell(post, scenery, copy)
	var turned := (boss.get_node(^"Model") as Node3D).rotation.y
	assert_true(absf(turned) > 0.1 and absf(angle_difference(model.rotation.y, turned)) < 0.02, "the copy whirls with the boss (%.2f of %.2f)" % [model.rotation.y, turned])
	assert_true((copy._gear._material.get_shader_parameter(&"glow") as Color).is_equal_approx(BulwarkGear.SPIN_GLOW), "in the same glow")
	boss.stop_attack_sequence()
	_tell(post, scenery, copy)
	assert_true(absf(model.rotation.y) < 0.02 and not (copy._gear._material.get_shader_parameter(&"glow") as Color).is_equal_approx(BulwarkGear.SPIN_GLOW), "and stands still again after it")

	boss.play_axe_throw()
	for i in ceili((numbers.axe_throw_windup + 0.2) * 60.0):
		boss._process(1.0 / 60.0)
	_tell(post, scenery, copy)
	assert_true(is_instance_valid(copy._gear._flying_axe) and not copy._gear.held_visible()
			and copy._gear._flying_axe.global_position.distance_to(boss._gear._flying_axe.global_position) < 0.05, "his axe flies there too")
	boss.stop_attack_sequence()
	_tell(post, scenery, copy)
	assert_true(copy._gear.held_visible() and not is_instance_valid(copy._gear._flying_axe) or copy._gear._flying_axe.is_queued_for_deletion(), "and is back in his hand")

	boss.play_axe_rally()
	boss._rally._lean(-12.0)
	boss._rally._meter.set_fill(0.5)
	_tell(post, scenery, copy)
	assert_true(is_equal_approx(copy._show._meter.fill(), 0.5) and absf(rad_to_deg(model.rotation.x) + 12.0) < 1.0, "the meter over his head and his lean are shown")
	boss.stop_attack_sequence()
	_tell(post, scenery, copy)
	assert_true(copy._show._meter == null, "and gone with the move")
	var late := BulwarkMarch.reel_clip(boss.anim_player, Bulwark.CLIP_IDLE, 0.0, &"reel")
	assert_true(CoopPuppet.clip_names(boss.anim_player) == CoopPuppet.clip_names(copy.anim_player) and late in CoopPuppet.clip_names(copy.anim_player),
			"the clips he makes in the fight are known to both")
	_done(pair)
	server._acts.clear()
	server._bodies.clear()

	pair.assign(_pair(preload("res://entities/enemy/necromancer/necromancer.tscn")))
	assert_true(CoopPuppet.clip_names((pair[0] as Enemy).anim_player) == CoopPuppet.clip_names((pair[1] as Enemy).anim_player)
			and CoopPuppet.clip_names((pair[1] as Enemy).anim_player).has("posture/underlord_Idle_A"), "so are those of every form of the Necromancer")
	(pair[0] as Node).get_node(^"Model").set(&"visible", false)
	_tell(post, scenery, pair[1])
	assert_true(not (pair[1] as Node).get_node(^"Model").get(&"visible"), "a boss out of sight is out of sight there")
	_done(pair)
	server._acts.clear()
	server._bodies.clear()

	pair.assign(_pair(preload("res://levels/cave/enemies/units/cave_jailer.tscn")))
	var chain: Node3D = (load(CoopPuppet.CHAIN) as GDScript).new()
	(pair[0] as Node).add_child(chain)
	chain.call(&"span", Vector3.UP, Vector3(4.0, 1.0, 0.0))
	(pair[0] as Node).get_node(^"Model").set(&"position", Vector3(0.0, 2.0, 0.0))
	_tell(post, scenery, pair[1])
	var links := (pair[3] as CoopPuppet)._links
	assert_true(links.size() == 1 and (links[0].get(&"ends") as PackedVector3Array)[1].distance_to(Vector3(4.0, 1.0, 0.0)) < 0.02, "a chain it throws runs the same way there")
	assert_true(absf((pair[1] as Node).get_node(^"Model").get(&"position").y - 2.0) < 0.02, "and a leap lifts the copy")
	chain.free()
	_tell(post, scenery, pair[1])
	assert_true((pair[3] as CoopPuppet)._links.is_empty(), "the chain goes when the boss lets go of it")
	_done(pair)
	server._acts.clear()
	server._bodies.clear()

	pair.assign(_pair(preload("res://levels/cave/enemies/units/ice_golem.tscn")))
	(pair[0] as Node).call(&"_make_rock", 1.0)
	(pair[0] as Node).get(&"_rock").global_position = Vector3(3.0, 2.0, 1.0)
	_tell(post, scenery, pair[1])
	assert_true((pair[1].get(&"_rock") as Node3D).global_position.distance_to(Vector3(3.0, 2.0, 1.0)) < 0.02, "the rock of the golem is seen")
	_done(pair)
	server._acts.clear()
	server._bodies.clear()
	server._peers.clear()
	server.transport = kept
	post.free()
	scenery.free()
#endregion


#region Helpers
func _unit(scene: PackedScene) -> Enemy:
	var unit := scene.instantiate() as Enemy
	add_child(unit)
	unit.set_physics_process(false)
	unit.spawn_grace = false
	unit.is_in_spawn_zone = false
	return unit


## The server's unit and the client's copy of it, joined by a Wire.
func _pair(scene: PackedScene) -> Array:
	var unit := _unit(scene)
	# As the server does when it takes one in (CoopServer._adopt).
	if unit.has_method(&"make_all_clips"):
		unit.call(&"make_all_clips")
	server._units[1] = unit
	server.stats["refused"] = 0
	server.stats["refused_why"].clear()
	var copy := _unit(scene)
	var wire := Wire.new()
	wire.server = server
	wire.hero = hero
	add_child(wire)
	var puppet := CoopPuppet.new()
	puppet.setup(copy, 1, wire)
	return [unit, copy, wire, puppet]


func _show(pair: Array) -> void:
	(pair[3] as CoopPuppet)._show_status(CoopPuppet.status_of(pair[0]))


func _skill_hit(raw: float) -> DamageInfo:
	var info := DamageInfo.outgoing(raw, 1.0, Enums.DamageType.PHYSICAL, commander, 0.0, Vector3.RIGHT)
	info.is_skill = true
	info.hit_by_commander = true
	return info


func _done(pair: Array) -> void:
	server._units.clear()
	for i in 3:
		(pair[i] as Node).free()
#endregion
