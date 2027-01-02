extends DemonBossTest
## The fight of the Shadow Dragon on the real level; its blows one by one are in test_shadow_dragon_runner, the fight
## it leads by itself in test_shadow_dragon_alone_runner:
## - what single moves add: a slow, a hold, locked skills, a trail, a zone that slows, two seconds out of reach
## - the copies: they bite and break, have no eyes, hide in the dark while the true dragon's eyes stay
## - changing places, the eclipse, the stages, a copy more for each notch, the armour break

## An opening between two lanes: the lamps of a lane would light what is to be in the dark.
const HOME_DEG := 132.0


## Every cue moves the camera here, not only those of one or two moves: how each is felt is under test.
var _whole_feel := load("res://data/bosses/demon/shadow_dragon_feel.tres") as BossFeel


func run() -> void:
	_whole_feel.shaking.clear()
	await test_slows()
	await test_sink()
	await test_lock()
	await test_follow()
	await test_sky()
	await test_split()
	await test_pack()
	await test_lost_copy()
	await test_narrow_way()
	await test_whole_out_of_the_dark()
	await test_slip()
	await test_dark()
	await test_swap()
	await test_eclipse()
	await test_choices()
	await test_armour()
	await test_feel()
	await test_death()
	await test_steps()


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


## Nothing of the dragon's body stays apart or under the ground once it stands again.
func _is_whole(model: ShadowDragonModel) -> bool:
	return model._dive == 0.0 and model._gone == 0.0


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
	await wait(0.5)
	assert_true(_is_whole(boss._body), "all of it out of the ground")
	await clean()


func test_lock() -> void:
	var boss := await _meet(10.0)
	var runner := get_tree().get_first_node_in_group(&"skill_runner") as SkillRunner
	boss.start_move_id(&"void_breath", commander)
	await until(func() -> bool: return runner.lock_left() > 0.0, 3.0)
	assert_true(runner.lock_left() > 2.0, "the breath locks the skills for a few seconds")
	runner.reset()
	await clean()


## The head goes after the commander, no faster and no further than its neck gives, and needs time to turn back.
func test_follow() -> void:
	var boss := await _meet(11.0)
	var numbers := boss.dragon()
	var m := boss.own().find_move(&"void_breath")
	boss.start_move(m, commander)
	await until(func() -> bool: return boss.move_time > m.windup + 0.1, 3.0)
	var line := boss._stream
	assert_true(flat(line.origin, boss.global_position) > 5.0, "the strip begins under its mouth, not under its body")
	var middle := boss.neck_foot()
	var seen := {"most": 0.0, "pace": 0.0, "jump": 0.0, "pace_before": boss.aim_pace}
	var walk := func(degrees: float, seconds: float) -> void:
		var spot := middle + boss._facing().rotated(Vector3.UP, deg_to_rad(degrees)) * 6.0
		commander.global_position = Vector3(spot.x, commander.global_position.y, spot.z)
		await until(func() -> bool:
			seen.most = maxf(seen.most, absf(boss.aim_deg))
			seen.pace = maxf(seen.pace, absf(boss.aim_pace))
			seen.jump = maxf(seen.jump, absf(boss.aim_pace - seen.pace_before))
			seen.pace_before = boss.aim_pace
			return boss.move == null, seconds)
	await walk.call(100.0, 2.4)
	print("follow: %s aim %.1f" % [seen, boss.aim_deg])
	assert_true(absf(boss.aim_deg - numbers.aim_most) < 1.5 and seen.most <= numbers.aim_most + 0.01, "it follows as far as its neck goes and no further")
	assert_true(rad_to_deg(boss._facing().angle_to(line.way)) > 55.0, "and the strip with it")
	assert_true(seen.pace <= numbers.aim_speed + 0.01 and seen.pace > 20.0, "never faster than it can")
	# until() runs at four times the speed, and may see two steps as one; a snap would be all of its speed at once.
	assert_true(seen.jump <= numbers.aim_gain * 4.0 / Engine.physics_ticks_per_second * 3.0, "it gathers speed and loses it, never all at once")
	await walk.call(-30.0, 0.35)
	assert_true(boss.aim_deg > 40.0, "it takes a while to turn back")
	await walk.call(-30.0, 1.7)
	assert_true(boss.aim_deg < 30.0, "but it does")
	await until(func() -> bool: return boss.move == null, 5.0)
	assert_true(left("DragonStreamSign").is_empty(), "its red strip goes with it")
	await clean()
	assert_true(m.duration == 5.0 and numbers.aim_most == 60.0, "five seconds, sixty degrees to either side")


## It is in the air while it breathes on the ground under it, and the landing hurts once more on a smaller circle.
func test_sky() -> void:
	var boss := await _meet(4.0)
	var numbers := boss.dragon()
	var m := boss.own().find_move(&"sky_breath")
	var end := m.windup + m.duration
	boss.start_move(m, commander)
	await until(func() -> bool: return boss.move_time > end - 0.1, 5.0)
	assert_true(boss._body.position.y > numbers.sky_lift * 0.8, "it hangs in the air")
	await until(func() -> bool: return boss.move_time > end + 0.1, 5.0)
	var hp: int = commander.health.hp
	await until(func() -> bool: return boss.move_time > end + numbers.landing_windup - 0.1, 5.0)
	assert_true(commander.health.hp == hp, "a pause before it lands")
	await until(func() -> bool: return boss.move == null, 5.0)
	assert_true(commander.health.hp < hp and boss.lift == 0.0 and boss._body.position.y < 0.3, "and the landing hurts")
	await clean()
	for spot: Array in [[6.0, true, false], [8.6, false, false]]:
		boss = await _meet(spot[0])
		hp = commander.health.hp
		boss.start_move(m, commander)
		await until(func() -> bool: return boss.move_time > end + 0.1, 5.0)
		var after: int = commander.health.hp
		await until(func() -> bool: return boss.move == null, 5.0)
		assert_true((after < hp) == spot[1] and (commander.health.hp < after) == spot[2], "at %.1f m: breath %s, landing %s" % spot)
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
	assert_true(on_floor, "on open ground")
	var three: Array[Node3D] = [boss, copies[0], copies[1]]
	var least := INF
	for i in 3:
		least = minf(least, flat(three[i].global_position, three[(i + 1) % 3].global_position))
	print("split: least gap %.1f m" % least)
	assert_true(least > 7.0, "far enough apart to be told from each other")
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
	# It comes together out of splinters first.
	await wait(0.8)
	var eyes := boss.find_child("Eyes", true, false) as Node3D
	var none := copy.find_child("ShadowDragonModel", true, false).find_child("Eyes", true, false) as Node3D
	assert_true(eyes.is_visible_in_tree() and not none.is_visible_in_tree(), "only the true one has red eyes")
	var whole := _shown_meshes(copy)
	# Light over the spines and the eyes are the true one's alone.
	assert_true(whole >= 2 and _shown_meshes(boss) == whole + 2, "else they have the same body")
	commander.global_position = at(31.0, HOME_DEG - 60.0)
	await until(func() -> bool: return boss.lost_in_dark, 8.0)
	assert_true(boss.lost_in_dark and copy.in_dark and _shown_meshes(boss) == 1 and eyes.is_visible_in_tree(), "in the dark its eyes are all that shows")
	var veil := copy.get_node(^"DarkVeil")
	assert_true(_shown_meshes(copy) == 0 and (veil.get_node(^"Eyes") as MeshInstance3D).mesh == null, "and nothing of a copy")
	commander.global_position = at(31.0, HOME_DEG)
	await until(func() -> bool: return not copy.in_dark, 3.0)
	assert_true(_shown_meshes(copy) == whole and _shown_meshes(boss) == whole + 2, "in the light both show whole again")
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
	await wait(0.4)
	assert_true(_is_whole(boss._body), "whole again where it came to stand")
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
	assert_true(left("ShadowStain").size() == 1 and is_equal_approx((rule._hero_lights.values()[0] as LightZone).radius, full), "a ring shows how little light will be left")
	await until(func() -> bool: return (rule._hero_lights.values()[0] as LightZone).radius < 4.1, 3.0)
	assert_true((rule._hero_lights.values()[0] as LightZone).radius < 4.1, "then the light draws in to four metres")
	await wait(3.0)
	assert_true((rule._hero_lights.values()[0] as LightZone).radius < 4.1, "for some seconds")
	assert_true(await until(func() -> bool: return is_equal_approx((rule._hero_lights.values()[0] as LightZone).radius, full), 6.0), "and grows back")
	boss.start_move_id(&"eclipse", commander)
	await until(func() -> bool: return (rule._hero_lights.values()[0] as LightZone).radius < 4.1, 4.0)
	boss.stop_attack_sequence()
	assert_true(await until(func() -> bool: return is_equal_approx((rule._hero_lights.values()[0] as LightZone).radius, full), 2.0), "at once when it is cut short")
	boss.start_move_id(&"eclipse", commander)
	await until(func() -> bool: return (rule._hero_lights.values()[0] as LightZone).radius < 4.1, 4.0)
	boss.kill_as_commander()
	assert_true(await until(func() -> bool: return is_equal_approx((rule._hero_lights.values()[0] as LightZone).radius, full), 2.0), "or the dragon dies")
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
	assert_true(names.call().size() == 11, "eleven moves")
	assert_true(open.call(4.0).size() == 7 and not open.call(4.0).has(&"split"), "seven of them in the first stage")
	assert_true(not open.call(9.0).has(&"shadow_bite") and open.call(9.0).has(&"void_breath"), "each at its range")
	assert_true(open.call(4.0).has(&"sky_breath") and not open.call(4.0).has(&"void_breath") and not open.call(9.0).has(&"sky_breath"), "from above on who is near, along a strip on who is far")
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


## It falls, comes apart and is gone, its copies with it; nobody is hurt by any of it.
func test_death() -> void:
	var boss := await _meet(8.0)
	boss._add_copy(at(31.0, HOME_DEG - 14.0))
	await wait(0.8)
	var hits := count_hits()
	var body := boss._body
	boss.kill_as_commander()
	await wait(boss.FALL_TIME)
	assert_true(is_instance_valid(boss) and boss.is_dead and body.rig.place("Body").origin.y < 1.3, "it lies on the ground")
	assert_true(left("ShadowDouble").all(func(copy: Enemy) -> bool: return copy.is_dead), "its copies are gone by then")
	await wait(0.35 + boss.GO_TIME * 0.6)
	assert_true(body._gone > 0.35 and body._gone < 1.0, "it comes apart")
	assert_true(await until(func() -> bool: return not is_instance_valid(boss), 4.0), "and is gone")
	await wait(1.5)
	assert_true(hits.is_empty() and left("ShadowStain").is_empty() and left("UmbraSmoke").is_empty(), "nothing of it stays, nobody was hurt")
	await clean()


## A foot stays where it was put down while the body goes over it, and comes after when the body turns.
func test_steps() -> void:
	var boss := await _meet(20.0)
	var gait := boss._body._gait
	var landed := {}
	gait.landed.connect(func(foot: String, _at: Vector3, _force: float) -> void: landed[foot] = landed.get(foot, 0) + 1)
	var seen := {"slid": 0.0, "before": {}}
	await until(func() -> bool:
		for foot in DragonGait.ORDER:
			var spot: Vector3 = gait._spots[foot]
			if gait._swings[foot] < 0.0 and seen.before.has(foot):
				seen.slid = maxf(seen.slid, flat(spot, seen.before[foot]))
			if gait._swings[foot] < 0.0:
				seen.before[foot] = spot
			else:
				seen.before.erase(foot)
		return false, 5.0)
	print("steps: %s slid %.3f" % [landed, seen.slid])
	assert_true(landed.size() == 4 and landed.values().all(func(times: int) -> bool: return times >= 2), "all four feet take their steps")
	assert_true(seen.slid < 0.01, "and none slides while it stands")
	await clean()


## What a move makes the player feel: [real seconds the game held still, stops, shakes of the camera, strongest of them].
func _felt(id: StringName, metres: float, leaves: bool) -> Dictionary:
	var boss := await _meet(metres)
	var felt := {"still": 0.0, "stops": 0, "shakes": 0, "most": 0.0}
	var on_shake := func(trauma: float, _source: StringName) -> void:
		felt.shakes += 1
		felt.most = maxf(felt.most, trauma)
	EventBus.screen_shake_requested.connect(on_shake)
	boss.start_move_id(id, commander)
	var was := false
	var from := 0.0
	while boss.move != null:
		if leaves and boss.move_time > boss.move.windup * 0.6:
			commander.global_position = at(31.0, HOME_DEG - 60.0)
		if TimeManager.is_hit_stopped() != was:
			was = not was
			if was:
				felt.stops += 1
				from = Time.get_ticks_usec() / 1000000.0
			else:
				felt.still += Time.get_ticks_usec() / 1000000.0 - from
		await get_tree().process_frame
	await frames(3)
	EventBus.screen_shake_requested.disconnect(on_shake)
	await clean()
	return felt


## A heavy blow holds the game for a moment when it hits and shakes the camera more than once; one that misses is felt less,
## and with flashes reduced nothing stops.
func test_feel() -> void:
	var bitten := await _felt(&"shadow_bite", 4.0, false)
	var missed := await _felt(&"shadow_bite", 4.0, true)
	print("feel: bite %s, missed %s" % [bitten, missed])
	assert_true(bitten.stops == 1 and bitten.still > 0.04 and missed.stops == 0, "the game holds still for a bite that hits, not for one that misses")
	assert_true(missed.most < bitten.most * 0.7, "which shakes less, too")
	var torn := await _felt(&"rend", 6.0, false)
	print("feel: rend %s" % torn)
	assert_true(torn.stops >= 1 and torn.still < 0.4 and torn.shakes >= 5, "three tears are felt one after the other, and the game does not stand still for them")
	var landed := await _felt(&"sky_breath", 3.0, false)
	print("feel: sky breath %s" % landed)
	assert_true(landed.stops >= 1 and landed.most > 0.6 and landed.shakes >= 8, "a landing is the heaviest of all, after a tremor")
	var poured := await _felt(&"void_breath", 10.0, false)
	print("feel: breath %s" % poured)
	assert_true(poured.stops <= 1 and poured.shakes >= 12, "a breath trembles as long as it lasts and stops the game once at most")
	var before: Variant = GameState.get_setting(&"reduce_flash", false)
	EventBus.settings_changed.emit(&"settings", &"reduce_flash", true)
	var calm := await _felt(&"shadow_bite", 4.0, false)
	EventBus.settings_changed.emit(&"settings", &"reduce_flash", before)
	assert_true(calm.stops == 0 and calm.most < bitten.most * 0.7, "with flashes reduced nothing stops and it shakes half as much")


## Runs the commander for some game seconds at five metres a second, turning round every so many (0 for never), and tells
## what its copies did: [share of the time one of them was ahead, share two bodies lay over each other, least and mean gap].
func _hunted(notches: int, seconds: float, turns_every: float) -> Dictionary:
	var boss := await _meet(8.0, notches)
	commander.set_physics_process(false)
	await play(boss, &"split")
	var seen := {"ahead": 0.0, "over": 0.0, "low": INF, "mean": 0.0, "slips": 0}
	var clock := [0.0, HOME_DEG, 0]
	var were_under := {}
	await until(func() -> bool:
		var delta := get_physics_process_delta_time()
		clock[0] += delta
		var side := -1.0 if turns_every > 0.0 and fposmod(clock[0], turns_every * 2.0) >= turns_every else 1.0
		var before := commander.global_position
		clock[1] += side * rad_to_deg(5.0 * delta / 31.0)
		commander.global_position = at(31.0, clock[1]) + Vector3.UP * 0.05
		var way := commander.global_position - before
		var bodies: Array[Node3D] = [boss]
		for copy in boss.copies():
			if copy.is_under() and not were_under.get(copy, false):
				seen.slips += 1
			were_under[copy] = copy.is_under()
			if copy.visible:
				bodies.append(copy)
		var least := INF
		var is_ahead := false
		for i in bodies.size():
			for j in range(i + 1, bodies.size()):
				least = minf(least, flat(bodies[i].global_position, bodies[j].global_position))
			var to := (bodies[i].global_position - commander.global_position) * Vector3(1.0, 0.0, 1.0)
			is_ahead = is_ahead or (i > 0 and to.length() < 14.0 and to.angle_to(way) < deg_to_rad(50.0))
		clock[2] += 1
		seen.ahead += 1.0 if is_ahead else 0.0
		if least < INF:
			seen.low = minf(seen.low, least)
			seen.mean += least
			seen.over += 1.0 if least < 3.0 else 0.0
		return false, seconds)
	for key: String in ["ahead", "over", "mean"]:
		seen[key] /= clock[2]
	commander.set_physics_process(true)
	await clean()
	print("pack n%d turns %.0f: %s" % [notches, turns_every, seen])
	return seen


## The copies come out ahead of a commander that runs instead of trailing behind it, and keep off each other without a
## collision between them.
func test_pack() -> void:
	var straight := await _hunted(0, 12.0, 0.0)
	assert_true(straight.ahead > 0.25 and straight.slips > 0, "a copy left behind comes up ahead of a commander that runs on")
	var turning := await _hunted(0, 12.0, 3.0)
	assert_true(turning.ahead > 0.3 and turning.mean > 5.0 and turning.over < 0.15, "one that turns back meets another, and they are spread out")
	var many := await _hunted(3, 12.0, 3.0)
	assert_true(many.ahead > 0.7 and many.over < 0.5, "five of them close every way and lie over each other less than half the time")

	var boss := await _meet(6.0, 1)
	await play(boss, &"split")
	var enemies := 1 << 2
	assert_true(boss.copies().all(func(copy: ShadowDouble) -> bool:
		return copy.collision_layer == enemies and copy.collision_mask & enemies == 0), "nothing of one stops another")
	assert_true(boss.copies().all(func(copy: ShadowDouble) -> bool: return is_equal_approx(copy.pace(), boss._move_speed())), "they walk at the pace of the true one")
	await clean()


## A copy that breaks and is gone while no other one thinks leaves the pack all the same: the rest still get their places.
func test_lost_copy() -> void:
	var boss := await _meet(8.0)
	boss._add_copy(at(31.0, HOME_DEG + 20.0))
	boss._add_copy(at(31.0, HOME_DEG - 20.0))
	var copies := boss.copies()
	assert_true(await until(func() -> bool: return boss.pack._goals.size() == 2, 3.0), "both copies have a place")
	var other := copies[1]
	other.settle = 60.0
	copies[0].health.take_damage(DamageInfo.true_damage(1000))
	assert_true(await until(func() -> bool: return left("ShadowDouble").size() == 1, 5.0), "one is gone while the other stands still")
	boss._add_copy(at(31.0, HOME_DEG + 25.0))
	var fresh := boss.copies()[1]
	other.settle = 0.0
	assert_true(await until(func() -> bool: return boss.pack._goals.has(fresh), 3.0), "a copy that comes after it gets a place")
	assert_true(boss.pack._sides.size() == 2 and boss.pack._goals.size() == 2 and boss.pack._bearings.size() == 2, "and the pack holds only those that stand")
	await clean()


## What it does while it is a silhouette in the dark holds once it is lit: come together there, it is whole in the light.
func test_whole_out_of_the_dark() -> void:
	var boss := await _meet(4.0)
	var spot := boss.global_position
	var veil := boss.get_node(^"DarkVeil") as DarkVeil
	var gone := func() -> float: return ShaderParams.get_param(boss._body._skin, &"gone")
	boss._body.shatter(0.2)
	await until(func() -> bool: return boss._body._gone >= 1.0, 2.0)
	assert_true(veil.look == DarkVeil.Look.LIT and is_equal_approx(gone.call(), 1.0), "taken apart in the light, its skin is gone")
	await put_commander(at(30.0, -94.0))
	assert_true(await until(func() -> bool: return veil.look == DarkVeil.Look.SILHOUETTE, 2.0), "it is a silhouette in the dark")
	boss._body.gather(0.2)
	await until(func() -> bool: return boss._body._gone <= 0.0, 2.0)
	await put_commander(spot + Vector3(4.0, 0.0, 0.0))
	await frames(6)
	assert_true(veil.look == DarkVeil.Look.LIT and is_zero_approx(gone.call()), "back in the light its skin is whole")
	await clean()


## Where the way in is narrow the copies crowd, and still every one of them comes near enough to bite.
func test_narrow_way() -> void:
	var lane := (level.get_node(^"LaneCurve2") as Path3D).curve
	await put_commander(lane.sample_baked(28.0))
	var boss := spawn_boss(&"shadow_dragon", lane.sample_baked(6.0)) as ShadowDragon
	await frames(2)
	for i in 3:
		boss._add_copy(lane.sample_baked(9.0 + i * 0.5) + Vector3(0.0, 0.0, (i - 1) * 3.0), 1.0)
	var copies := boss.copies()
	var came: Dictionary[int, bool] = {}
	await until(func() -> bool:
		for i in copies.size():
			if is_instance_valid(copies[i]) and flat(copies[i].global_position, commander.global_position) <= boss.own().attack_range:
				came[i] = true
		return came.size() == 3, 14.0)
	assert_true(came.size() == 3, "in a narrow lane all three copies come within reach of the commander (%d)" % came.size())
	await clean()


## Under the ground a copy cannot be hit or seen; it comes up whole, with a stain there first.
func test_slip() -> void:
	var boss := await _meet(8.0)
	boss._add_copy(at(31.0, HOME_DEG + 20.0))
	var copy := boss.copies()[0]
	await wait(1.4)
	var hits: int = copy.health.hp
	copy.slip()
	await until(func() -> bool: return not copy.visible, 2.0)
	await frames(2)
	copy.take_damage(sword_hit(1))
	assert_true(not copy.visible and not copy.can_be_targeted() and copy.is_hidden_from_towers() and copy.health.hp == hits, "under the ground nothing reaches it")
	var there := copy.global_position
	assert_true(left("ShadowStain").any(func(patch: Node3D) -> bool: return flat(patch.global_position, there) < 0.1), "a stain shows where it comes up")
	assert_true(flat(there, commander.global_position) > 5.0, "not on top of the commander")
	await until(func() -> bool: return not copy.is_under(), 3.0)
	await frames(2)
	copy.take_damage(sword_hit(1))
	assert_true(copy.visible and copy.can_be_targeted() and copy.health.hp < hits and copy.collision_layer != 0, "and there it can be fought again")
	copy.slip()
	await until(func() -> bool: return not copy.visible, 2.0)
	boss.kill_as_commander()
	await frames(3)
	assert_true(not is_instance_valid(copy) or copy.is_dead, "it goes with the dragon from under the ground too")
	await clean()
