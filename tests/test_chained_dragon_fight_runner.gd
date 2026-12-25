extends DemonBossTest
## The chains of the Chained Dragon on the real level; its moves one by one are in test_chained_dragon_runner:
## - it hauls its anchor to the fight and drives it in; from there it walks and strikes no farther than the chain, and
##   hauls it on after a target that stays away, from a spawn zone to the commander and to the barrier
## - each stage starts with the chain that breaks, once, whatever cuts it short or skips a stage
## - a Dark Seal breaks the first chain beforehand, more do nothing; without its chains it flies by turns

const HOME_DEG := 79.0


func run() -> void:
	await test_chain()
	await test_chains_in_the_dark()
	await test_walk_in()
	await test_reach()
	await test_breaks()
	await test_armour_break()
	await test_break_effects()
	await test_notches()
	await test_flight()
	await test_death()


func wait(seconds: float) -> void:
	await until(func() -> bool: return false, seconds)


func _dragon(point: Vector3, idle: bool = true, notches: int = 0) -> ChainedDragon:
	return spawn_boss(&"chained_dragon", point, idle, notches) as ChainedDragon


func test_chain() -> void:
	await put_commander(at(30.0, HOME_DEG))
	var boss := _dragon(at(30.0, HOME_DEG + 24.0))
	await frames(4)
	var tether := boss.tether()
	assert_true(tether != null and not tether.planted, "it comes with its anchor in tow")
	await until(func() -> bool: return tether.planted, 8.0)
	assert_true(tether.planted and boss.gap_to(commander) < boss.own().plant_gap + 0.5, "and drives it in once it is near")
	var spot := tether.global_position
	assert_true(flat(spot, boss.global_position) < boss.own().trail_length + 0.6, "a chain behind itself")
	# The commander teases it round and round, just outside the chain.
	var seen := {"far": 0.0, "moved": 0.0}
	for turn in 8:
		commander.global_position = spot + Vector3.FORWARD.rotated(Vector3.UP, turn * 1.7) * 10.5 + Vector3.UP * 0.05
		await until(func() -> bool:
			seen.far = maxf(seen.far, flat(boss.global_position, spot))
			seen.moved = maxf(seen.moved, flat(tether.global_position, spot))
			return false, 1.8)
	assert_true(seen.far > 6.0 and seen.far <= boss.own().chain_length + 0.02, "it walks as far as the chain and no farther (%.2f m)" % seen.far)
	assert_true(seen.moved < 0.1, "the anchor holds")
	commander.global_position = at(30.0, HOME_DEG - 20.0) + Vector3.UP * 0.05
	await wait(1.0)
	assert_true(tether.planted, "it pulls at the chain for a while first")
	await until(func() -> bool: return not tether.planted, 4.0)
	assert_true(not tether.planted, "then a target that stays away makes it tear the anchor out")
	assert_true(boss._move_speed() < boss.data.move_speed * 0.8, "it hauls it slowly")
	var trailing := [0.0]
	await until(func() -> bool:
		trailing[0] = maxf(trailing[0], flat(boss.global_position, tether.global_position))
		return tether.planted, 14.0)
	assert_true(tether.planted and boss.gap_to(commander) < boss.own().plant_gap + 0.5 and flat(tether.global_position, spot) > 5.0, "after its target, and drives it in anew")
	assert_true(trailing[0] < 9.6, "the anchor never falls behind (%.1f m)" % trailing[0])
	await clean()
	assert_true(left("DragonTether").is_empty(), "no anchor stays without its dragon")


## The dark takes the chains to the anchor and those on its collar with the dragon.
func test_chains_in_the_dark() -> void:
	await put_commander(at(30.0, -94.0))
	var boss := await _dragon(at(40.0, 79.0))
	await wait(0.3)
	var veil := boss.get_node(^"DarkVeil") as DarkVeil
	var dark := DarknessRule.find(get_tree()).silhouette
	var links: Array[Node] = boss.tether().find_children("*", "DragonLinks", true, false)
	var ropes: Array[Node] = boss.find_children("*", "IronRope", true, false).filter(func(rope: Node3D) -> bool: return rope.is_visible_in_tree())
	assert_true(links.size() == 2 and ropes.size() >= 2 and veil.look == DarkVeil.Look.SILHOUETTE, "it stands in the dark with its chains")
	assert_true((links + ropes).all(func(chain: GeometryInstance3D) -> bool: return chain.layers != 0 and chain.material_override == dark), "all of them show as its silhouette does")
	assert_true(await until(func() -> bool: return veil.look == DarkVeil.Look.LOST, 8.0), "then it is lost in the dark")
	assert_true((links + ropes).all(func(chain: GeometryInstance3D) -> bool: return chain.layers == 0), "and so are they")
	await put_commander(boss.global_position + Vector3(4.0, 0.0, 0.0))
	await frames(6)
	assert_true(veil.look == DarkVeil.Look.LIT and (links + ropes).all(func(chain: GeometryInstance3D) -> bool: return chain.layers != 0 and chain.material_override != dark), "in the light they are iron again")
	await clean()


## From the far end of a lane.
func test_walk_in() -> void:
	await put_commander(at(14.0, HOME_DEG))
	var boss := _dragon(at(50.0, HOME_DEG))
	await until(func() -> bool: return boss.tether() != null and boss.tether().planted, 25.0)
	assert_true(boss.tether().planted and boss.gap_to(commander) < boss.own().plant_gap + 0.5, "it reaches a commander by the barrier from the spawn zone")
	commander.health.hp = 0
	await frames(3)
	boss.global_position = at(50.0, HOME_DEG)
	await until(func() -> bool: return not boss.tether().planted, 3.0)
	assert_true(flat(boss.global_position, at(50.0, HOME_DEG)) < 6.0, "carried off, it takes its anchor along")
	await until(func() -> bool: return boss.tether().planted, 25.0)
	assert_true(boss._target == barrier and boss.tether().planted and boss.gap_to(barrier) < boss.own().plant_gap + 0.5, "and the barrier")
	boss._rest = 0.0
	var hp := barrier.health.hp
	await until(func() -> bool: return barrier.health.hp < hp, 12.0)
	assert_true(barrier.health.hp < hp and flat(boss.global_position, Vector3.ZERO) > 7.5, "which it strikes from outside")
	await clean()


## Whatever it plays on the chain, no blow of its own lands past the chain and its neck.
func test_reach() -> void:
	var worst := [0.0]
	var anchor := [Vector3.ZERO]
	var on_circle := func(kind: StringName, point: Vector3, radius: float, _t: float) -> void:
		if DemonArea.is_mark(kind):
			worst[0] = maxf(worst[0], flat(point, anchor[0]) + radius)
	var on_strip := func(_k: StringName, from: Vector3, way: Vector3, reach: float, _a: float, _w: float, _t: float) -> void:
		worst[0] = maxf(worst[0], flat(from + way * reach, anchor[0]))
	EventBus.telegraph_started.connect(on_circle)
	EventBus.melee_telegraph_started.connect(on_strip)
	await put_commander(at(30.0, HOME_DEG))
	var boss := _dragon(at(30.0, HOME_DEG + 8.0))
	await until(func() -> bool: return boss.tether() != null and boss.tether().planted, 5.0)
	anchor[0] = boss.tether().global_position
	var limit := boss.tether().reach()
	for id: StringName in [&"chain_lunge", &"chain_sweep", &"binding_breath", &"chain_stakes"]:
		commander.global_position = (anchor[0] as Vector3) + at(1.0, HOME_DEG - 90.0) * 11.5 + Vector3.UP * 0.05
		commander.health.hp = 100000
		await play(boss, id)
		boss._rest = 100000.0
	assert_true(worst[0] > 9.0 and worst[0] <= limit + 0.05, "no blow leaves the circle of the chain (%.1f of %.1f m)" % [worst[0], limit])
	assert_true(flat(boss.global_position, anchor[0]) <= boss.own().chain_length + 0.02, "nor does the dragon")
	boss._target = commander
	commander.global_position = (anchor[0] as Vector3) + at(1.0, HOME_DEG - 90.0) * (limit + 2.0)
	assert_true(not boss.boss().moves.any(func(m: DemonBossMove) -> bool: return boss._may_use(m, 6.0)), "past it nothing is even tried")
	EventBus.telegraph_started.disconnect(on_circle)
	EventBus.melee_telegraph_started.disconnect(on_strip)
	await clean()


## Counts the moves a dragon starts, in order.
func _watch(boss: ChainedDragon) -> Array[StringName]:
	var played: Array[StringName] = []
	boss.move_started.connect(func(id: StringName) -> void: played.append(id))
	return played


func test_breaks() -> void:
	await put_commander(at(30.0, HOME_DEG))
	var boss := _dragon(at(30.0, HOME_DEG + 10.0))
	var played := _watch(boss)
	await frames(4)
	boss.start_move_id(&"chain_sweep", commander)
	await frames(3)
	set_hp_share(boss, 0.65)
	await frames(5)
	assert_true(boss.stage == 2 and boss.move.id == &"chain_sweep" and not boss.legs_free, "a stage starts during a move: the move runs on")
	await until(func() -> bool: return boss.legs_free, 6.0)
	assert_true(played == [&"chain_sweep", &"break_leg_chain"] and boss.legs_free and not boss.wings_free, "then the leg chain breaks")
	await frames(3)
	assert_true(boss.tether() == null and left("DragonTether").is_empty(), "and the anchor is gone")
	await until(func() -> bool: return boss.move == null, 5.0)
	boss._rest = 100000.0
	set_hp_share(boss, 0.3)
	await until(func() -> bool: return boss.wings_free and boss.move == null, 8.0)
	boss._rest = 100000.0
	assert_true(played == [&"chain_sweep", &"break_leg_chain", &"break_wing_chain"] and boss.airborne, "the last stage starts with the wing chain, and in the air")
	await wait(3.0)
	assert_true(played.size() == 3, "neither comes again")
	await clean()

	# One huge blow.
	await put_commander(at(30.0, HOME_DEG))
	boss = _dragon(at(30.0, HOME_DEG + 10.0))
	played = _watch(boss)
	await frames(4)
	boss.take_damage(DamageInfo.new(1100, Enums.DamageType.PHYSICAL, commander, 0.0, Vector3.ZERO, true))
	await until(func() -> bool: return boss.wings_free and boss.move == null, 12.0)
	boss._rest = 100000.0
	await wait(2.0)
	assert_true(boss.stage == 3 and played == [&"break_leg_chain", &"break_wing_chain"], "a blow that skips a stage breaks both, in turn (%s)" % [played])
	await clean()


## In a later wave it has armour, which breaks just as the second stage starts.
func test_armour_break() -> void:
	for damage: int in [420, 1100]:
		await put_commander(at(30.0, HOME_DEG))
		var boss := _dragon(at(30.0, HOME_DEG + 10.0))
		# spawn_boss made it one of an early wave, which come bare.
		boss.phase_broken = false
		boss.current_phase = Enums.BossPhase.ARMORED
		boss.apply_wave_scale(1.0, 1.0, 1.0, 15)
		var played := _watch(boss)
		await frames(4)
		assert_true(boss.current_armor_hp == 420 and not boss.armorless, "a later wave: it wears armour")
		boss.start_move_id(&"binding_breath", commander)
		await frames(10)
		boss.take_damage(DamageInfo.new(damage, Enums.DamageType.PHYSICAL, commander, 0.0, Vector3.ZERO, true))
		assert_true(boss.move == null and boss.current_phase == Enums.BossPhase.TRANSITION, "the armour breaks and cuts the move")
		if damage > 420:
			boss.take_damage(DamageInfo.new(600, Enums.DamageType.PHYSICAL, commander, 0.0, Vector3.ZERO, true))
		var wanted: Array[StringName] = [&"binding_breath", &"break_leg_chain"]
		if damage > 420:
			wanted.append(&"break_wing_chain")
		await until(func() -> bool: return played.size() >= wanted.size() and boss.move == null, 14.0)
		boss._rest = 100000.0
		assert_true(played == wanted and boss.legs_free and boss.wings_free == (damage > 420), "the chain still breaks after it, once (%s)" % [played])
		await clean()
	# Cut in the middle of it.
	await put_commander(at(30.0, HOME_DEG))
	var boss := _dragon(at(30.0, HOME_DEG + 10.0))
	await frames(4)
	set_hp_share(boss, 0.65)
	await until(func() -> bool: return boss.move != null and boss.move_time > 0.6, 3.0)
	boss.stop_attack_sequence()
	assert_true(not boss.legs_free and boss.tether() != null, "cut short, the chain is still whole")
	await until(func() -> bool: return boss.legs_free, 4.0)
	assert_true(boss.legs_free, "and it tears at it again")
	await until(func() -> bool: return boss.move != null and boss.move_time > 1.5, 2.0)
	boss.stop_attack_sequence()
	boss._rest = 100000.0
	await wait(1.0)
	assert_true(boss.legs_free and boss.move == null and boss._due.is_empty(), "once broken a cut changes nothing")
	await clean()


func test_break_effects() -> void:
	for id: StringName in [&"break_leg_chain", &"break_wing_chain"]:
		await put_commander(at(30.0, HOME_DEG))
		commander.status.clear()
		var boss := _dragon(at(30.0, HOME_DEG + 8.0))
		if id == &"break_wing_chain":
			boss.stage = 3
			boss.legs_free = true
		await frames(4)
		var m := boss.boss().find_move(id)
		var hp: int = commander.health.hp
		var gap := flat(commander.global_position, boss.global_position)
		boss.start_move(m, commander)
		await until(func() -> bool: return boss.move_time > m.windup * 0.9, 3.0)
		assert_true(commander.health.hp == hp, "%s: a warning first" % id)
		await until(func() -> bool: return commander.health.hp < hp, 1.0)
		await frames(2)
		var stunned: bool = commander.status.strength(StatusComponent.STUN) > 0.0
		assert_true(commander.health.hp < hp and stunned == (m.stun > 0.0), "%s: hits, and knocks down as it should" % id)
		await until(func() -> bool: return boss.move == null, 4.0)
		boss._rest = 100000.0
		assert_true(flat(commander.global_position, boss.global_position) > gap + 2.5, "%s: and throws the commander back" % id)
		await clean()


func test_notches() -> void:
	for notches: int in [1, 5]:
		await put_commander(at(30.0, HOME_DEG))
		var boss := _dragon(at(30.0, HOME_DEG + 14.0), true, notches)
		var played := _watch(boss)
		await frames(6)
		boss._target = commander
		assert_true(boss.legs_free and boss.stage == 2 and boss.tether() == null and is_equal_approx(boss.get_hp_fraction(), 1.0),
				"%d seals: it comes without the leg chain, at full HP" % notches)
		assert_true(boss._may_use(boss.boss().find_move(&"rush"), 7.0) and not boss._may_use(boss.boss().find_move(&"chain_lunge"), 7.0)
				and not boss.wings_free, "%d seals: with the moves of the second stage, no more" % notches)
		set_hp_share(boss, 0.6)
		await wait(1.0)
		assert_true(played.is_empty(), "%d seals: a chain already broken does not break again" % notches)
		set_hp_share(boss, 0.3)
		await until(func() -> bool: return boss.wings_free and boss.move == null, 6.0)
		boss._rest = 100000.0
		assert_true(played == [&"break_wing_chain"], "%d seals: the other one does" % notches)
		await clean()


func test_flight() -> void:
	await put_commander(at(30.0, HOME_DEG))
	var boss := _dragon(at(30.0, HOME_DEG + 10.0))
	await frames(3)
	boss.stage = 3
	boss.legs_free = true
	boss.wings_free = true
	boss.take_off()
	boss._target = commander
	assert_true(boss.lift > 0.8 and boss.global_position.y < 0.5, "in the air its body stays where the sword reaches")
	assert_true(not boss._may_use(boss.boss().find_move(&"rush"), 6.0) and boss._may_use(boss.boss().find_move(&"dive"), 6.0), "with the moves of the air")
	boss._mode_left = 0.0
	assert_true(boss._choose(12.0).id == &"dive", "its time in the air ends with a dive")
	var goal := commander.global_position
	await play(boss, &"dive")
	boss._rest = 100000.0
	assert_true(not boss.airborne and boss.lift == 0.0 and flat(boss.global_position, goal) < 1.5, "on the circle it showed")
	await until(func() -> bool: return boss.airborne, 11.0)
	assert_true(boss.airborne, "after a while on foot it rises again")
	await clean()


## Dead it plays its last and is gone by itself, from the chain as from the air, and hurts nobody any more.
func test_death() -> void:
	for flies: bool in [false, true]:
		await put_commander(at(30.0, HOME_DEG))
		var boss := _dragon(at(30.0, HOME_DEG + 10.0))
		await frames(4)
		if flies:
			boss.stage = 3
			boss.legs_free = true
			boss.wings_free = true
			boss.take_off()
			await wait(0.6)
		var hp: int = commander.health.hp
		var kept: Array = [boss]
		boss.kill_as_commander()
		await wait(1.0)
		assert_true(is_instance_valid(kept[0]) and boss.is_dead and boss.lift == 0.0, "it comes down before it is gone (%s)" % ("flying" if flies else "chained"))
		await until(func() -> bool: return not is_instance_valid(kept[0]), 7.0)
		assert_true(not is_instance_valid(kept[0]) and commander.health.hp == hp, "then nothing is left of it, and it hurt nobody")
		await clean()
