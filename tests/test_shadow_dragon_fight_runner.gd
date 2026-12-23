extends DemonBossTest
## The fight of the Shadow Dragon on the real level; its blows one by one are in test_shadow_dragon_runner, the fight
## it leads by itself in test_shadow_dragon_alone_runner:
## - what single moves add: a slow, a hold, locked skills, a trail, a zone that slows, two seconds out of reach
## - the copies: they bite and break, have no eyes, hide in the dark while the true dragon's eyes stay
## - changing places, the eclipse, the stages, a copy more for each notch, the armour break

const HOME_DEG := 79.0


func run() -> void:
	await test_slows()
	await test_sink()
	await test_lock()
	await test_split()
	await test_dark()
	await test_swap()
	await test_eclipse()
	await test_choices()
	await test_armour()


## The dragon in place, with the commander so many metres further along the crossway.
func _meet(metres: float, notches: int = 0) -> ShadowDragon:
	await put_commander(at(31.0, HOME_DEG))
	commander.status.clear()
	return spawn_boss(&"shadow_dragon", at(31.0, HOME_DEG + rad_to_deg(metres / 31.0)), true, notches) as ShadowDragon


func wait(seconds: float) -> void:
	await until(func() -> bool: return false, seconds)


func _slow() -> float:
	return commander.status.strength(StatusComponent.SLOW)


func test_slows() -> void:
	var boss := await _meet(3.0)
	await play(boss, &"shadow_bite")
	assert_true(_slow() > 0.3, "the bite slows")
	await clean()

	boss = await _meet(6.0)
	boss.start_move_id(&"shadow_hands", commander)
	assert_true(await until(func() -> bool: return _slow() > 0.9, 3.0), "a hand that catches the commander holds on")
	# Another slow must not draw the hold out.
	commander.apply_slow_status()
	assert_true(await until(func() -> bool: return _slow() < 0.9, 1.5), "for a moment only")
	await clean()
	boss = await _meet(6.0)
	boss.start_move_id(&"shadow_hands", commander)
	await until(func() -> bool: return _slow() > 0.9, 3.0)
	boss.kill_as_commander()
	await frames(3)
	assert_true(_slow() < 0.9, "and lets go when the dragon dies")
	await clean()

	boss = await _meet(4.0)
	await play(boss, &"night_veil")
	assert_true(_slow() > 0.3 and left("NightVeil").size() == 1, "the veil of night slows who is in it")
	assert_true(not boss._may_use(boss.own().find_move(&"night_veil"), 3.0), "one at a time")
	commander.global_position = at(31.0, HOME_DEG - 40.0)
	await wait(1.0)
	assert_true(_slow() == 0.0, "and lets go past its edge")
	assert_true(await until(func() -> bool: return left("NightVeil").is_empty(), 7.0), "it lifts by itself")
	await clean()

	boss = await _meet(5.0)
	var from := boss.global_position
	boss.start_move_id(&"shadow_dash", commander)
	await until(func() -> bool: return boss.move == null, 6.0)
	var way := (at(31.0, HOME_DEG) - from).normalized()
	assert_true((boss.global_position - at(31.0, HOME_DEG)).dot(way) > 1.5, "the dash ends past the commander")
	assert_true(flat(commander.global_position, at(31.0, HOME_DEG)) < 1.0, "without shoving it along")
	commander.status.clear()
	await wait(0.8)
	assert_true(left("DemonPool").size() == 1 and _slow() > 0.3, "its trail slows")
	assert_true(await until(func() -> bool: return left("DemonPool").is_empty(), 6.0), "for a while")
	await clean()


func test_sink() -> void:
	var boss := await _meet(8.0)
	var from := boss.global_position
	boss.start_move_id(&"shadow_sink", commander)
	assert_true(left("ShadowStain").size() == 1, "it melts into a stain")
	await until(func() -> bool: return boss.sunk, 2.0)
	await frames(2)
	var went := boss.move_time
	var hp: int = boss.health.hp
	assert_true(not boss.visible and not boss.can_be_targeted() and boss.is_hidden_from_towers(), "gone: nothing sees or targets it")
	boss.take_damage(sword_hit(50))
	boss.lose_current_hp_share(0.5)
	assert_true(boss.health.hp == hp and boss._hurt_shapes[0].disabled, "nothing hurts it")
	var here := boss.global_position
	assert_true(left("ShadowStain").any(func(patch: Node3D) -> bool: return flat(patch.global_position, here) < 0.1), "a stain shows where it will rise")
	await until(func() -> bool: return not boss.sunk, 4.0)
	assert_true(absf(boss.move_time - went - 2.0) < 0.25, "two seconds later it is back")
	assert_true(flat(boss.global_position, from) > 3.0 and flat(boss.global_position, commander.global_position) < 3.5, "somewhere else, near the commander")
	await frames(2)
	boss.take_damage(sword_hit(50))
	assert_true(boss.visible and boss.can_be_targeted() and boss.health.hp < hp and not boss._hurt_shapes[0].disabled, "and can be fought again")
	await clean()


func test_lock() -> void:
	var boss := await _meet(6.0)
	var runner := get_tree().get_first_node_in_group(&"skill_runner") as SkillRunner
	boss.start_move_id(&"void_breath", commander)
	await until(func() -> bool: return runner.lock_left() > 0.0, 3.0)
	assert_true(runner.lock_left() > 2.0, "the breath locks the skills for a few seconds")
	runner.reset()
	await clean()


func _copies_after(notches: int) -> int:
	var boss := await _meet(6.0, notches)
	await play(boss, &"split")
	var number := boss.copies().size()
	await clean()
	return number


func test_split() -> void:
	var boss := await _meet(6.0)
	boss.start_move_id(&"split", commander)
	assert_true(left("ShadowStain").size() == 4 and boss.copies().is_empty(), "stains open where they will stand")
	await until(func() -> bool: return boss.move == null, 4.0)
	var copies := boss.copies()
	assert_true(copies.size() == 2, "it splits off two copies")
	var on_floor := copies.all(func(copy: ShadowDouble) -> bool: return flat(copy.global_position, boss.floor_spot(copy.global_position)) < 1.0)
	assert_true(on_floor and flat(copies[0].global_position, copies[1].global_position) > 1.5, "on open ground, apart")
	assert_true(not boss._may_use(boss.own().find_move(&"split"), 5.0), "it does not split again while they stand")
	boss.set_physics_process(false)
	var hp: int = commander.health.hp
	var at_first := flat(copies[0].global_position, commander.global_position)
	await until(func() -> bool: return commander.health.hp < hp, 8.0)
	assert_true(commander.health.hp < hp, "the copies come and bite")
	assert_true(at_first > 2.0 and flat(copies[0].global_position, commander.global_position) < boss.own().attack_range + 0.5, "walking up to the commander")
	var victim := copies[0]
	victim.take_damage(sword_hit(9999))
	assert_true(not victim.is_dead, "one hit does not break a copy")
	victim.take_damage(sword_hit(1))
	await frames(3)
	assert_true(boss.copies().size() == 1, "the second does")
	boss.set_physics_process(true)
	boss.kill_as_commander()
	await frames(3)
	assert_true(left("ShadowDouble").all(func(copy: Enemy) -> bool: return copy.is_dead), "the rest go with the dragon")
	await clean()

	boss = await _meet(6.0)
	var m := boss.own().find_move(&"split")
	for moment: float in [m.windup * 0.5, m.windup + 0.1]:
		boss.start_move(m, commander)
		await until(func() -> bool: return boss.move_time > moment, 3.0)
		boss.stop_attack_sequence()
		await frames(2)
		assert_true(boss.copies().is_empty() and left("ShadowStain").is_empty(), "cut short after %.1f s no copy stays" % moment)
	await clean()
	assert_true(await _copies_after(1) == 3 and await _copies_after(3) == 5, "a copy more for each notch")
	assert_true(await _copies_after(8) == 5, "up to a limit")


func _shown_meshes(unit: Node) -> int:
	var number := 0
	for mesh: MeshInstance3D in unit.find_child("Model", false, false).find_children("*", "MeshInstance3D", true, false):
		number += 1 if mesh.layers != 0 and mesh.is_visible_in_tree() else 0
	return number


func test_dark() -> void:
	var boss := await _meet(6.0)
	boss.set_physics_process(false)
	boss._add_copy(at(31.0, HOME_DEG + 14.0))
	var copy := boss.copies()[0]
	copy.set_physics_process(false)
	await frames(6)
	var eyes := boss.find_child("Eyes", true, false) as Node3D
	var none := copy.find_child("ShadowDragonModel", true, false).find_child("Eyes", true, false) as Node3D
	assert_true(eyes.is_visible_in_tree() and not none.is_visible_in_tree(), "only the true one has red eyes")
	var whole := _shown_meshes(copy)
	assert_true(whole > 10 and _shown_meshes(boss) == whole + 1, "else they look the same")
	commander.global_position = at(31.0, HOME_DEG - 60.0)
	await until(func() -> bool: return boss.lost_in_dark, 8.0)
	assert_true(boss.lost_in_dark and copy.in_dark and _shown_meshes(boss) == 1 and eyes.is_visible_in_tree(), "in the dark its eyes are all that shows")
	var veil := copy.get_node(^"DarkVeil")
	assert_true(_shown_meshes(copy) == 0 and (veil.get_node(^"Eyes") as MeshInstance3D).mesh == null, "and nothing of a copy")
	commander.global_position = at(31.0, HOME_DEG)
	await until(func() -> bool: return not copy.in_dark, 3.0)
	assert_true(_shown_meshes(copy) == whole and _shown_meshes(boss) == whole + 1, "in the light both show whole again")
	await clean()


func test_swap() -> void:
	var boss := await _meet(5.0)
	boss._target = commander
	var m := boss.own().find_move(&"swap")
	set_hp_share(boss, 0.4)
	await frames(2)
	assert_true(not boss._may_use(m, 5.0), "nobody to change places with")
	boss._add_copy(at(31.0, HOME_DEG - 10.0))
	var copy := boss.copies()[0]
	copy.set_physics_process(false)
	boss._lent.clear()
	assert_true(boss._may_use(m, 5.0), "with a copy it may")
	var mine := boss.global_position
	var its := copy.global_position
	boss.start_move(m, commander)
	assert_true(left("ShadowStain").size() == 2, "a stain shows under both")
	await until(func() -> bool: return boss.move == null, 4.0)
	assert_true(flat(boss.global_position, its) < 0.5 and flat(copy.global_position, mine) < 0.5, "they change places")
	assert_true(boss._rest <= boss.own().quick_rest, "and its next move comes soon")
	boss._rest = 100000.0
	boss.start_move(m, commander)
	copy.take_damage(sword_hit(1))
	copy.take_damage(sword_hit(1))
	var here := boss.global_position
	await until(func() -> bool: return boss.move == null, 4.0)
	assert_true(flat(boss.global_position, here) < 0.5, "a copy that broke meanwhile takes it nowhere")
	await clean()


func test_eclipse() -> void:
	var rule := DarknessRule.find(get_tree())
	var full: float = rule.data.commander_light
	var boss := await _meet(6.0)
	await frames(3)
	boss.start_move_id(&"eclipse", commander)
	await until(func() -> bool: return boss.move_time > 0.8, 3.0)
	assert_true(left("ShadowStain").size() == 1 and is_equal_approx(rule._commander_zone.radius, full), "a ring shows how little light will be left")
	await until(func() -> bool: return rule._commander_zone.radius < 4.1, 3.0)
	assert_true(rule._commander_zone.radius < 4.1, "then the light draws in to four metres")
	await wait(3.0)
	assert_true(rule._commander_zone.radius < 4.1, "for some seconds")
	assert_true(await until(func() -> bool: return is_equal_approx(rule._commander_zone.radius, full), 6.0), "and grows back")
	boss.start_move_id(&"eclipse", commander)
	await until(func() -> bool: return rule._commander_zone.radius < 4.1, 4.0)
	boss.stop_attack_sequence()
	assert_true(await until(func() -> bool: return is_equal_approx(rule._commander_zone.radius, full), 2.0), "at once when it is cut short")
	boss.start_move_id(&"eclipse", commander)
	await until(func() -> bool: return rule._commander_zone.radius < 4.1, 4.0)
	boss.kill_as_commander()
	assert_true(await until(func() -> bool: return is_equal_approx(rule._commander_zone.radius, full), 2.0), "or the dragon dies")
	await clean()
	boss = await _meet(6.0)
	rule._lit = true
	var hp: int = commander.health.hp
	assert_true(not boss._can_eclipse(), "on a lit map it is never picked")
	await play(boss, &"eclipse")
	assert_true(boss.eclipse_left <= 0.0 and commander.health.hp == hp and left("ShadowStain").is_empty(), "and would do nothing")
	rule._lit = false
	await clean()


func test_choices() -> void:
	var boss := await _meet(4.0)
	boss._target = commander
	var names := func() -> Array: return boss.own().moves.map(func(m: DemonBossMove) -> StringName: return m.id)
	var open := func(gap: float) -> Array: return names.call().filter(func(id: StringName) -> bool: return boss._may_use(boss.own().find_move(id), gap))
	assert_true(names.call().size() == 10, "ten moves")
	assert_true(open.call(4.0).size() == 7 and not open.call(4.0).has(&"split"), "seven of them in the first stage")
	assert_true(not open.call(9.0).has(&"shadow_bite") and open.call(9.0).has(&"void_breath"), "each at its range")
	set_hp_share(boss, 0.45)
	await frames(2)
	assert_true(boss.stage == 2 and open.call(4.0).has(&"split") and not open.call(4.0).has(&"eclipse"), "it splits in the second")
	set_hp_share(boss, 0.2)
	await frames(2)
	assert_true(boss.stage == 3 and open.call(4.0).has(&"eclipse"), "the eclipse comes in the last")
	await clean()


func test_armour() -> void:
	var boss := await _meet(5.0)
	boss.apply_wave_scale(1.0, 1.0, 1.0, 15)
	set_hp_share(boss, 1.0)
	assert_true(boss.max_armor_hp > 0, "in a later wave it wears armour")
	boss.start_move_id(&"shadow_hands", commander)
	await until(func() -> bool: return boss.move_time > 0.5, 2.0)
	boss.take_damage(sword_hit(boss.current_armor_hp * 5))
	assert_true(boss.current_phase == Enums.BossPhase.TRANSITION and boss.move == null, "the break cuts its move")
	await wait(3.0)
	await frames(2)
	assert_true(boss.stage == 2 and boss.current_phase == Enums.BossPhase.EXPOSED, "and opens the second stage")
	await clean()
