extends Node3D
## Run headless: godot --headless res://tests/test_ally_hero_runner.tscn
## The ally heroes: the cards of the account, rolling them for prestige and picking who comes along; how a hero keeps to
## its zone and fights by itself, how the player sends it or lets it hunt all over the map; its skills
## and the levels that open them, its stall, its lives, and the HUD and the ally screen. Nothing is written to disk.

const COMMANDER := preload("res://entities/commander/commander.tscn")
const GRUNT := preload("res://entities/enemy/grunt.tscn")
const HUD := preload("res://ui/hud/hud.tscn")
const SCREEN := preload("res://ui/screens/ally_screen.tscn")
const KNIGHT := &"ally_swordmaster"
const ARCHER := &"ally_archer"
const ZONE := 6.0

var _passed := 0
var _failed := 0
var _commander: CharacterBody3D
var _squad: AllySquad
var _gold: GoldManager
var _joined: Array[int] = []
var _save := MemorySaveRepository.new()


## Keeps the envelope in memory; fail_with makes every write fail with that error.
class MemorySaveRepository extends SaveRepository:
	var stored: Dictionary = {}
	var fail_with: Error = OK

	func has_data() -> bool:
		return not stored.is_empty()

	func load_data() -> Dictionary:
		last_error = OK if has_data() else ERR_FILE_NOT_FOUND
		return stored.duplicate(true)

	func save_data(envelope: Dictionary) -> Error:
		if fail_with == OK:
			stored = envelope.duplicate(true)
		return fail_with


func _ready() -> void:
	SaveManager.set_repository(_save)
	SaveManager.load_save()
	# The notice of a failed save would take the keys.
	EventBus.save_failed.disconnect(Callable(ScreenManager, &"_on_save_failed"))
	_lay_ground()
	_commander = COMMANDER.instantiate()
	add_child(_commander)
	_gold = GoldManager.new()
	add_child(_gold)
	_squad = AllySquad.new()
	add_child(_squad)
	EventBus.ally_joined.connect(func(slot: int, _data: AllyData) -> void: _joined.append(slot))
	await _wait(0.2)
	test_cards()
	test_roll()
	test_who_comes()
	await test_zone()
	await test_send()
	await test_placing()
	await test_auto()
	await test_rest()
	await test_skills()
	await test_heroes()
	await test_keep_away()
	await test_enemies()
	await test_upgrade()
	await test_stall()
	await test_fall_and_return()
	await test_last_life()
	await test_hud()
	await test_screen()
	print("TEST SUMMARY: %d PASSED, %d FAILED" % [_passed, _failed])
	get_tree().quit(1 if _failed > 0 else 0)


func assert_true(ok: bool, what: String) -> void:
	if ok:
		_passed += 1
		print("  [PASS] ", what)
	else:
		_failed += 1
		printerr("  [FAIL] ", what)


func _wait(seconds: float) -> void:
	for i in ceili(seconds * Engine.physics_ticks_per_second):
		await get_tree().physics_frame


func _lay_ground() -> void:
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	(shape.shape as BoxShape3D).size = Vector3(300, 1, 300)
	shape.position.y = -0.5
	floor_body.add_child(shape)
	add_child(floor_body)
	var camera := Camera3D.new()
	add_child(camera)
	camera.look_at_from_position(Vector3(0, 30, 24), Vector3.ZERO)


func _knight() -> AllyHero:
	return _squad.allies[0]


func _meta() -> Dictionary:
	return SaveManager.get_section(SaveManager.META)


## One hero alone, fresh, with its zone round at, and the commander out of the way unless hero_at says where.
func _fresh(at: Vector3, hero_at := Vector3(-100, 0, 0), id := KNIGHT, lives := 9) -> AllyHero:
	for node in get_tree().get_nodes_in_group(&"enemy"):
		node.free()
	_commander.town_state.in_town = false
	_commander.global_position = hero_at
	_meta()["heroes"][String(id)] = lives
	_squad.bring([id])
	var hero := _knight()
	hero.global_position = at
	hero.fighter.set_home(at)
	await _wait(0.1)
	return hero


func _grunt(at: Vector3, stands := true, hp := 100000) -> Enemy:
	var unit := GRUNT.instantiate() as Enemy
	unit.position = at
	add_child(unit)
	unit.spawn_grace = false
	unit.is_in_spawn_zone = false
	unit.health.max_hp = hp
	unit.health.hp = hp
	unit.set_physics_process(not stands)
	return unit


func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func test_cards() -> void:
	print("\n--- Cards ---")
	var meta := {}
	HeroCollection.add_lives(meta, ARCHER, 3)
	assert_true(HeroCollection.lives(meta, ARCHER) == 3 and HeroCollection.party(meta) == [ARCHER], "a new card has three lives and joins the party")
	HeroCollection.add_lives(meta, ARCHER, 3)
	assert_true(HeroCollection.lives(meta, ARCHER) == 6, "the same hero again adds three lives")
	HeroCollection.add_lives(meta, KNIGHT, 1)
	HeroCollection.add_lives(meta, &"ally_mage", 3)
	assert_true(HeroCollection.party(meta) == [ARCHER, KNIGHT], "two heroes fill the party")
	assert_true(not HeroCollection.set_in_party(meta, &"ally_mage", true), "a third one is refused")
	assert_true(HeroCollection.set_in_party(meta, ARCHER, false) and HeroCollection.set_in_party(meta, &"ally_mage", true)
			and HeroCollection.party(meta) == [KNIGHT, &"ally_mage"], "and comes in once a place is free")
	assert_true(not HeroCollection.set_in_party(meta, &"ally_healer", true), "a hero that is not owned cannot come")
	assert_true(HeroCollection.lose_life(meta, KNIGHT) == 0 and not HeroCollection.is_owned(meta, KNIGHT)
			and HeroCollection.party(meta) == [&"ally_mage"], "the last life takes the card and the place in the party")
	meta["heroes"]["ally_mage"] = 4.0
	assert_true(HeroCollection.lives(meta, &"ally_mage") == 4, "lives read back from a file count the same")


func test_roll() -> void:
	print("\n--- Rolling ---")
	var recruiter := HeroRecruiter.new()
	add_child(recruiter)
	var profile := SaveManager.get_section(SaveManager.PROFILE)
	var before: Dictionary = _meta()["heroes"].duplicate()
	profile["prestige_balance"] = 299
	assert_true(recruiter.roll() == null and int(profile["prestige_balance"]) == 299 and _meta()["heroes"] == before, "299 prestige rolls nothing")
	profile["prestige_balance"] = 700
	_save.fail_with = ERR_CANT_CREATE
	assert_true(recruiter.roll() == null and int(profile["prestige_balance"]) == 700 and _meta()["heroes"] == before, "a save that fails gives everything back")
	_save.fail_with = OK
	var hero := recruiter.roll()
	assert_true(hero != null and int(profile["prestige_balance"]) == 400, "a roll costs 300 prestige")
	assert_true(HeroCollection.lives(_meta(), hero.id) == int(before.get(String(hero.id), 0)) + 3, "and puts three lives on the card")
	assert_true(int(_save.stored["data"]["meta"]["heroes"][String(hero.id)]) == HeroCollection.lives(_meta(), hero.id), "it is saved at once")
	var extra := AllyRoster.find(KNIGHT).duplicate() as AllyData
	extra.id = &"ally_extra"
	AllyRoster.all().append(extra)
	profile["prestige_balance"] = 300 * 200
	var seen: Dictionary[StringName, bool] = {}
	for i in 200:
		seen[recruiter.roll().id] = true
	assert_true(seen.size() == 6 and seen.has(&"ally_extra"), "every hero can come, one added to the list too")
	AllyRoster.all().erase(extra)
	_meta()["heroes"] = before
	_meta()["hero_party"] = [String(KNIGHT)]
	recruiter.free()


func test_who_comes() -> void:
	print("\n--- Who comes along ---")
	assert_true(RunLoader.build_config({}, 5).allies.is_empty(), "a config built for tools, lessons or co-op takes no ally")
	SaveManager.get_section(SaveManager.FLAGS)["beginner_done"] = true
	assert_true(RunLoader.build_player_config().allies == [KNIGHT], "a run started from the menu takes the party")
	var run := RunState.new()
	var config := RunLoader.build_config({}, 5)
	config.allies = [KNIGHT]
	run.init_from_config(config)
	assert_true(run.get_allies() == [KNIGHT], "the run hands on the allies of its config")
	run.free()
	_joined.clear()
	_squad.bring([&"ally_healer", KNIGHT])
	assert_true(_squad.allies.size() == 1, "a hero without a card stays at home")
	_joined.clear()
	_squad.bring([KNIGHT, KNIGHT, KNIGHT])
	assert_true(_squad.allies.size() == 2 and _joined == [0, 1], "a run takes two allies at most")
	var knight := _knight()
	assert_true(BattleSide.is_hero_side(knight) and not knight.is_in_group(&"enemy"), "an ally is on the commander's side")
	assert_true(BattleSide.foes(get_tree(), false).has(knight), "enemy blows look for it")
	for hero in AllyRoster.all():
		assert_true(hero.skills.size() == 3 and hero.skill_cooldowns.size() == 3 and hero.skill_levels == PackedInt32Array([1, 5, 10]),
				"%s has three skill slots, opened at levels 1, 5 and 10" % hero.id)
		var total := 0
		for cost in hero.upgrade_costs:
			total += cost
		assert_true(hero.max_level() == 10 and total == 5000, "and ten levels for 5000 gold in all")


func test_zone() -> void:
	print("\n--- Fighting by itself ---")
	var knight := await _fresh(Vector3.ZERO)
	var farthest := 0.0
	var walked := 0.0
	for i in 8:
		var before := knight.global_position
		await _wait(0.5)
		walked += _flat(before, knight.global_position)
		farthest = maxf(farthest, _flat(knight.global_position, Vector3.ZERO))
	assert_true(walked > 1.0 and farthest <= ZONE, "with nobody to fight it strolls inside its zone (%.1f m, %.1f out)" % [walked, farthest])
	var far := _grunt(Vector3(20, 0, 0))
	await _wait(1.0)
	assert_true(knight.fighter.target == null and far.health.hp == far.health.max_hp, "an enemy far from its zone is left alone")
	var near := _grunt(Vector3(4, 0, 0))
	await _wait(3.0)
	assert_true(near.health.hp < near.health.max_hp, "an enemy in its zone is fought")
	assert_true(near.hit_by_commander, "its hits count as the commander's")
	# The enemy runs off: the chase ends at the leash.
	farthest = 0.0
	var came_back := false
	for i in 300:
		near.global_position.x += 0.075
		await get_tree().physics_frame
		farthest = maxf(farthest, _flat(knight.global_position, Vector3.ZERO))
		came_back = came_back or knight.fighter.is_returning
	assert_true(farthest > ZONE and farthest < 10.5 and came_back, "a chase out of the zone is given up (%.1f m out)" % farthest)
	await _wait(1.5)
	assert_true(_flat(knight.global_position, Vector3.ZERO) <= ZONE, "and it walks back into its zone")


func test_send() -> void:
	print("\n--- Sending it ---")
	var knight := await _fresh(Vector3.ZERO)
	EventBus.ally_move_requested.emit(0, get_viewport().get_camera_3d().unproject_position(Vector3(-10, 0, 2)))
	assert_true(_flat(knight.fighter.home, Vector3(-10, 0, 2)) < 0.2, "dropping its icon on the field moves its zone there")
	await _wait(3.0)
	assert_true(_flat(knight.global_position, Vector3(-10, 0, 2)) <= ZONE, "it walks to the new zone")
	_squad.send(0, Vector3(-6, 0, 2))
	var nearest := INF
	for i in 90:
		await get_tree().physics_frame
		nearest = minf(nearest, _flat(knight.global_position, Vector3(-6, 0, 2)))
	assert_true(nearest < 1.0, "a short way too: it goes to the very spot at once (%.1f m)" % nearest)
	assert_true(not _squad.send(3, Vector3.ZERO) and not _squad.send(0, Vector3.INF), "a wrong slot or place is refused")
	var zone := Area3D.new()
	zone.add_to_group(&"spawn_zone")
	var shape := CollisionShape3D.new()
	shape.name = "CollisionShape3D"
	shape.shape = BoxShape3D.new()
	(shape.shape as BoxShape3D).size = Vector3(6, 6, 6)
	zone.add_child(shape)
	zone.position = Vector3(30, 0, 0)
	add_child(zone)
	assert_true(not _squad.send(0, Vector3(30, 0, 0)), "it cannot be sent into a closed spawn zone")
	zone.free()


func _key(action: StringName) -> void:
	var event := InputMap.action_get_events(action)[0].duplicate() as InputEventKey
	event.pressed = true
	_squad._input(event)


func _button_event(button: MouseButton) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = button
	event.pressed = true
	_squad._input(event)


func test_placing() -> void:
	print("\n--- Choosing the spot by key ---")
	await _fresh(Vector3.ZERO)
	_meta()["heroes"][String(ARCHER)] = 9
	_squad.bring([KNIGHT, ARCHER])
	var keys := AllySquad.PLACE_KEYS.map(func(action: StringName) -> int: return (InputMap.action_get_events(action)[0] as InputEventKey).physical_keycode)
	var hud_key := (InputMap.action_get_events(&"toggle_hud")[0] as InputEventKey).physical_keycode
	assert_true(keys == [KEY_F1, KEY_F2] and hud_key == KEY_F10, "F1 and F2 are the two heroes, and F10 hides the HUD")
	_key(&"ally_2")
	assert_true(_squad.placing == 1, "a key starts choosing the spot of its hero")
	_key(&"ally_1")
	assert_true(_squad.placing == 0, "the other key goes over to the other hero")
	_key(&"ally_1")
	assert_true(_squad.placing == AllySquad.NOBODY, "the same key gives it up")
	_key(&"ally_1")
	_button_event(MOUSE_BUTTON_RIGHT)
	assert_true(_squad.placing == AllySquad.NOBODY, "so does the right button")
	_key(&"ally_1")
	_squad._show_spot(Vector3.ZERO)
	assert_true(_squad._foot.visible, "a mark shows where it will stand")
	EventBus.ally_view_requested.emit(0, false)
	assert_true(not _squad._foot.visible, "which goes with the choice")
	assert_true(_squad.placing == AllySquad.NOBODY and _squad.watched == 0, "looking at the hero ends the choice")
	_squad.watch(AllySquad.NOBODY)
	_squad.set_auto(1, true)
	_key(&"ally_2")
	var at := _squad._ground_under(1, get_viewport().get_mouse_position())
	_button_event(MOUSE_BUTTON_LEFT)
	assert_true(_flat(_squad.allies[1].fighter.home, at) < 0.3 and _squad.placing == AllySquad.NOBODY, "a click sends the hero there")
	assert_true(not _squad.allies[1].fighter.is_hunting, "to keep to that spot")


func test_auto() -> void:
	print("\n--- Hunting on its own ---")
	var hero := await _fresh(Vector3.ZERO)
	var far := _grunt(Vector3(30, 0, 0))
	await _wait(0.5)
	assert_true(hero.fighter.target == null, "without Auto an enemy far off is left alone")
	var told: Array = []
	var hear := func(slot: int, on: bool) -> void: told.append([slot, on])
	EventBus.ally_auto_changed.connect(hear)
	EventBus.ally_auto_requested.emit(0, true)
	await _wait(7.0)
	assert_true(told == [[0, true]] and far.health.hp < far.health.max_hp, "with Auto it goes and fights it")
	EventBus.ally_auto_requested.emit(0, false)
	await _wait(7.0)
	assert_true(_flat(hero.global_position, Vector3.ZERO) <= ZONE and hero.fighter.target == null, "Auto off brings it back to its zone")
	_squad.set_auto(0, true)
	await _wait(1.0)
	_squad.send(0, Vector3(-8, 0, 0))
	assert_true(not hero.fighter.is_hunting and told.back() == [0, false], "sending it somewhere turns Auto off")
	far.free()
	_squad.set_auto(0, true)
	await _wait(4.0)
	assert_true(_flat(hero.global_position, Vector3(-8, 0, 0)) <= ZONE, "with nobody left to hunt it waits at its zone")

	await _fresh(Vector3.ZERO)
	_meta()["heroes"][String(ARCHER)] = 9
	_squad.bring([KNIGHT, ARCHER])
	var near := _grunt(Vector3(-95, 0, 8))
	var other := _grunt(Vector3(-85, 0, 8))
	for slot in 2:
		_squad.set_auto(slot, true)
	await _wait(0.5)
	var first := _squad.allies[0].fighter
	var second := _squad.allies[1].fighter
	assert_true(first.target != null and second.target != null and first.target != second.target, "two hunters go for two different enemies")
	var kept := [first.target, second.target]
	await _wait(2.0)
	assert_true([first.target, second.target] == kept, "and stay on them")
	near.free()
	await _wait(0.6)
	assert_true(first.target == other and second.target == other, "the last enemy is fought by both")
	other.global_position = Vector3(-60, 0, 8)
	first.set_hunting(true)
	first.think(0.1)
	_squad.allies[0].set_physics_process(false)
	for i in 40:
		first.think(0.1)
	assert_true(first.target == null, "one it gets no nearer to is given up")
	other.free()
	EventBus.ally_auto_changed.disconnect(hear)


func test_rest() -> void:
	print("\n--- Resting ---")
	var hero := await _fresh(Vector3.ZERO)
	_squad.set_rest(0, true)
	assert_true(not hero.wants_rest, "without a quarter there is nowhere to rest")
	var area := TownArea.new()
	for spot: StringName in [&"outside_gate", &"revive_point"]:
		var marker := Marker3D.new()
		marker.position = Vector3(-8, 0, 0) if spot == &"outside_gate" else Vector3(-30, 0, 0)
		area.add_child(marker)
		area.set(spot, marker)
	add_child(area)
	var told: Array = []
	var hear := func(slot: int, on: bool) -> void: told.append([slot, on])
	EventBus.ally_rest_changed.connect(hear)
	var near := _grunt(Vector3(3, 0, 0))
	await _wait(0.5)
	_squad.set_auto(0, true)
	hero.health.hp = 100
	EventBus.ally_rest_requested.emit(0, true)
	await _wait(0.2)
	assert_true(told == [[0, true]] and not hero.is_inside and hero.fighter.target == null, "told to rest it leaves the fight and walks to the gate")
	await _wait(2.5)
	assert_true(hero.is_inside and _flat(hero.global_position, Vector3(-30, 0, 0)) < 2.0, "there it goes inside")
	assert_true(not BattleSide.foes(get_tree(), false).has(hero), "where no enemy looks for it")
	var before := hero.health._precise_hp
	hero.take_damage(DamageInfo.new(50, Enums.DamageType.PHYSICAL, near))
	await _wait(5.0)
	var healed := hero.health._precise_hp - before
	assert_true(absf(healed - hero.health.max_hp * 0.05) < 0.5, "it gets back 1%% of its HP a second (%.1f of %d in 5 s)" % [healed, hero.health.max_hp])
	EventBus.ally_rest_requested.emit(0, false)
	assert_true(not hero.is_inside and _flat(hero.global_position, Vector3(-8, 0, 0)) < 2.5 and hero.fighter.is_hunting, "called back it comes out at the gate and hunts on")
	_squad.set_rest(0, true)
	await _wait(3.0)
	_squad.send(0, Vector3.ZERO)
	assert_true(not hero.wants_rest and not hero.is_inside, "sending it somewhere ends the rest")
	_squad.set_rest(0, true)
	hero.take_damage(DamageInfo.new(100000, Enums.DamageType.PHYSICAL))
	assert_true(hero.is_dead and not hero.wants_rest and told.back() == [0, false], "a fall on the way ends it too")
	EventBus.ally_rest_changed.disconnect(hear)
	area.free()


func test_skills() -> void:
	print("\n--- Skills ---")
	var knight := await _fresh(Vector3.ZERO)
	knight.set_level(10)
	knight.set_physics_process(false)
	var cast: Array[StringName] = []
	var hear := func(_caster: Node3D, id: StringName, _level: int, _dir: Vector3) -> void: cast.append(id)
	EventBus.ally_skill_cast.connect(hear)
	var near := _grunt(Vector3(2.5, 0, 0))
	await _wait(0.1)
	for index in 2:
		var hp := near.health.hp
		knight.aim_dir = Vector3.RIGHT
		knight.cast(index)
		await _wait(0.6)
		assert_true(near.health.hp < hp, "%s hurts an enemy" % knight.data.skills[index].id)
		assert_true(knight._busy_left(SkillRunner.SLOT_IDS[index]) > 1.0, "and has to cool down")
	knight.cast(2)
	await _wait(0.1)
	var own := knight.health.hp
	var foe := near.health.hp
	knight.take_damage(DamageInfo.new(30, Enums.DamageType.PHYSICAL, near))
	assert_true(knight.health.hp == own and near.health.hp < foe, "Spirit Shield blocks a blow and sends it back")
	assert_true(not _commander.shield.active, "the commander's own shield is left alone")
	assert_true(cast == [&"whirlwind", &"sword_wave", &"spirit_shield"], "each cast is announced once")
	assert_true(knight._busy_left(&"dodge") == INF and knight._busy_left(&"battle_cry") == INF, "it has no dodge and no Battlecry")
	EventBus.ally_skill_cast.disconnect(hear)
	knight = await _fresh(Vector3.ZERO)
	knight.set_level(10)
	_grunt(Vector3(2.5, 0, 0))
	cast.clear()
	EventBus.ally_skill_cast.connect(hear)
	await _wait(3.0)
	assert_true(cast.size() >= 3, "by itself it uses its skills too (%s)" % [cast])
	knight = await _fresh(Vector3.ZERO)
	_grunt(Vector3(2.5, 0, 0))
	cast.clear()
	await _wait(3.0)
	assert_true(cast == [&"whirlwind"], "at level 1 only the first one (%s)" % [cast])
	EventBus.ally_skill_cast.disconnect(hear)
	var open: Array = []
	for level in range(1, 11):
		knight.set_level(level)
		open.append([0, 1, 2].filter(func(i: int) -> bool: return knight._busy_left(SkillRunner.SLOT_IDS[i]) != INF).size())
	assert_true(open == [1, 1, 1, 1, 2, 2, 2, 2, 2, 3], "the second opens at level 5 and the third at 10 (%s)" % [open])
	var healer := await _fresh(Vector3.ZERO, Vector3(-100, 0, 0), &"ally_healer")
	healer.set_level(10)
	healer.data = healer.data.duplicate()
	healer.data.skills = [healer.data.skills[0], healer.data.skills[1], null] as Array[SkillData]
	healer.cast(2)
	assert_true(healer._busy_left(&"skill_3") == INF and not healer.is_using_skill, "an empty slot does nothing")


func test_heroes() -> void:
	print("\n--- Every hero's basic attack ---")
	for data in AllyRoster.all():
		var hero := await _fresh(Vector3.ZERO, Vector3(-100, 0, 0), data.id)
		var near := _grunt(Vector3(4, 0, 0))
		await _wait(3.0)
		assert_true(near.health.hp < near.health.max_hp and near.hit_by_commander, "%s hurts an enemy by itself" % data.id)
		if data.shot == null:
			continue
		assert_true(hero.global_position.distance_to(near.global_position) >= data.keep_away - 0.6, "and keeps its distance")


func test_keep_away() -> void:
	print("\n--- Stepping back ---")
	var archer := await _fresh(Vector3.ZERO, Vector3(-100, 0, 0), ARCHER)
	var near := _grunt(Vector3(1.5, 0, 0))
	var farthest := 0.0
	for i in 40:
		await _wait(0.1)
		farthest = maxf(farthest, _flat(archer.global_position, Vector3.ZERO))
	assert_true(_flat(archer.global_position, near.global_position) > 3.5, "a hero that shoots steps back from an enemy close by")
	assert_true(farthest <= ZONE + 0.3, "without leaving its zone (%.1f m)" % farthest)


func test_enemies() -> void:
	print("\n--- Enemies against it ---")
	var knight := await _fresh(Vector3.ZERO)
	knight.set_physics_process(false)
	var wild := _grunt(Vector3(2.0, 0, 0), false)
	var hp := knight.health.hp
	var aimed := false
	for i in 40:
		wild._start_hero_chase()
		await _wait(0.1)
		aimed = aimed or wild.current_target == knight
	assert_true(aimed and knight.health.hp < hp, "an enemy goes for it and hurts it")
	hp = knight.health.hp
	knight.take_damage(DamageInfo.new(10, Enums.DamageType.PHYSICAL, _commander))
	assert_true(knight.health.hp == hp, "its own side does not hurt it")


func test_upgrade() -> void:
	print("\n--- Levels for gold ---")
	var knight := await _fresh(Vector3.ZERO)
	var data := knight.data
	_gold.gold = 5000
	assert_true(not _squad.upgrade(0) and _squad.block_reason(0) == AllySquad.BLOCK_UNAVAILABLE, "outside the quarter nothing is sold")
	_commander.town_state.in_town = true
	_gold.gold = data.upgrade_cost(1) - 1
	assert_true(not _squad.upgrade(0) and knight.level == 1 and _squad.block_reason(0) == AllySquad.BLOCK_NO_GOLD, "too little gold buys nothing")
	_gold.gold = data.upgrade_cost(1) + 7
	var hp := knight.health.max_hp
	var attack := knight.get_attack()
	EventBus.ally_upgrade_requested.emit(0)
	assert_true(knight.level == 2 and _gold.gold == 7, "a level costs its gold")
	assert_true(knight.health.max_hp > hp and knight.get_attack() > attack, "and makes it tougher and stronger")
	_gold.gold = 5000 - data.upgrade_cost(1)
	while _squad.upgrade(0):
		pass
	assert_true(knight.level == 10 and _gold.gold == 0 and _squad.block_reason(0) == AllySquad.BLOCK_MAX, "5000 gold in all takes it to the highest level")
	knight.take_damage(DamageInfo.new(1000000, Enums.DamageType.PHYSICAL))
	knight.respawn_left = 0.05
	await _wait(0.3)
	assert_true(not knight.is_dead and knight.level == 10, "a fall in the same run keeps the level")
	knight = await _fresh(Vector3.ZERO)
	_commander.town_state.in_town = true
	_gold.gold = 1000
	knight.take_damage(DamageInfo.new(1000000, Enums.DamageType.PHYSICAL))
	assert_true(knight.is_dead and _squad.upgrade(0) and knight.level == 2 and knight.is_dead, "one on its way back can be raised too")
	_commander.town_state.in_town = false


func test_stall() -> void:
	print("\n--- The stall ---")
	var area := TownArea.new()
	var stall := (load("res://levels/arena/town/ally_stall.tscn") as PackedScene).instantiate() as AllyStall
	area.add_child(stall)
	area.ally_stall = stall
	area.position = Vector3(-100, 0, 0)
	add_child(area)
	assert_true(area.stall_at(stall.spot().global_position) == TownArea.STALL_ALLIES, "the commander reaches it from its spot")
	assert_true(not area.get_stall_models(TownArea.STALL_ALLIES).is_empty() and area.obstacles() == [stall.shape()], "it can be clicked and is walked round")
	var hud := HUD.instantiate()
	add_child(hud)
	await get_tree().process_frame
	var panel := hud.get_node("%AllyPanel") as TownStallPanel
	_squad.bring([])
	_commander.global_position = stall.spot().global_position
	_commander.town_state.in_town = true
	EventBus.town_stall_requested.emit(TownArea.STALL_ALLIES)
	assert_true(not panel.visible, "without an ally it does not open")
	_meta()["heroes"][String(ARCHER)] = 2
	_squad.bring([KNIGHT, ARCHER])
	EventBus.town_stall_requested.emit(TownArea.STALL_ALLIES)
	assert_true(panel.visible and panel.get_row(KNIGHT) != null and panel.get_row(ARCHER) != null, "it opens with a row for each ally")
	_gold.gold = 0
	panel.refresh()
	assert_true(panel.get_button(ARCHER, &"Upgrade").disabled, "the button waits for the gold")
	_gold.gold = 150
	panel.refresh()
	panel.get_button(ARCHER, &"Upgrade").pressed.emit()
	assert_true(_squad.allies[1].level == 2 and _squad.allies[0].level == 1 and _gold.gold == 50, "a press raises that ally and takes the gold")
	var row := panel.get_row(ARCHER)
	var gains := row.get_node("%Gains") as RichTextLabel
	assert_true(gains.visible and gains.text.count("[b]") == 2 and not row.get_node("%Details").visible, "a row marks the HP and the attack a level adds")
	assert_true(not row.get_node("%Unlock").visible, "with nothing to open at level 3")
	_squad.allies[1].set_level(4)
	panel.refresh()
	assert_true(row.get_node("%Unlock").visible, "and a bright plate for the skill level 5 opens")
	hud.free()
	area.free()
	_commander.town_state.in_town = false


func test_fall_and_return() -> void:
	print("\n--- Fall and return ---")
	var knight := await _fresh(Vector3.ZERO, Vector3(-100, 0, 0), KNIGHT, 3)
	var fell: Array = []
	EventBus.ally_fell.connect(func(slot: int, seconds: float) -> void: fell.append([slot, seconds]))
	knight.global_position = Vector3(5, 0, 0)
	knight.take_damage(DamageInfo.new(100000, Enums.DamageType.PHYSICAL))
	assert_true(knight.is_dead and fell == [[0, 60.0]], "struck down, it is out for 60 seconds")
	assert_true(knight.lives == 2 and int(_save.stored["data"]["meta"]["heroes"][String(KNIGHT)]) == 2, "one life is off its card, in the save as well")
	assert_true(not BattleSide.foes(get_tree(), false).has(knight), "nobody fights it meanwhile")
	_squad.send(0, Vector3(-6, 0, 0))
	knight.respawn_left = 0.5
	await _wait(0.3)
	assert_true(knight.is_dead, "it stays down until its time is over")
	await _wait(0.4)
	assert_true(not knight.is_dead and knight.visible and knight.health.hp == knight.health.max_hp, "then it is back at full HP")
	assert_true(_flat(knight.global_position, Vector3(-6, 0, 0)) < 1.0, "in the zone it was given")


func test_last_life() -> void:
	print("\n--- The last life ---")
	var knight := await _fresh(Vector3.ZERO, Vector3(-100, 0, 0), KNIGHT, 1)
	knight.take_damage(DamageInfo.new(100000, Enums.DamageType.PHYSICAL))
	knight.respawn_left = 0.1
	await _wait(2.0)
	assert_true(knight.is_dead and not knight.visible, "without a life left it does not come back")
	assert_true(not HeroCollection.is_owned(_meta(), KNIGHT), "its card is gone")
	_commander.town_state.in_town = true
	_gold.gold = 1000
	assert_true(not _squad.upgrade(0) and _squad.block_reason(0) == AllySquad.BLOCK_LOST, "it cannot be raised")
	_commander.town_state.in_town = false
	_squad.set_auto(0, true)
	assert_true(not _squad.send(0, Vector3.ZERO) and not knight.fighter.is_hunting, "sent or told to hunt")


func test_hud() -> void:
	print("\n--- HUD ---")
	var hud := HUD.instantiate()
	add_child(hud)
	await get_tree().process_frame
	var strip := hud.get_node("%AllyStrip")
	assert_true(not strip.visible, "no portrait without an ally")
	_gold.reset()
	await _fresh(Vector3.ZERO)
	var face := strip.portrait(0) as AllyPortrait
	assert_true(strip.visible and face != null and strip.get_child_count() == 1, "one portrait for each ally")
	var plate := (hud.get_node("%AllyPlates") as AllyPlates).plate(0)
	await get_tree().process_frame
	assert_true(plate.visible and plate.level() == 1, "a plate with its level stands over its head")
	var avatar := hud.get_node("%CommanderStatus").get_node("%Avatar") as Control
	assert_true(face.global_position.y >= avatar.get_global_rect().end.y - 2.0, "under the commander's avatar, outside it")
	var asked: Array = []
	var ask := func(slot: int, on: bool) -> void: asked.append([slot, on])
	var sent: Array = []
	var send := func(slot: int, at: Vector2) -> void: sent.append([slot, at])
	EventBus.ally_auto_requested.connect(ask)
	EventBus.ally_move_requested.connect(send)
	_click(face, Vector2(60, 260), true)
	_move(face, Vector2(500, 400))
	assert_true(face.get_node("%Ghost").visible, "the face follows the mouse while it is dragged")
	_click(face, Vector2(500, 400), false)
	assert_true(sent == [[0, Vector2(500, 400)]] and asked.is_empty(), "a drop on the field sends the ally there")
	_click(face, Vector2(60, 260), true)
	_click(face, Vector2(60, 260), false)
	assert_true(sent.size() == 1 and asked.is_empty(), "a single click does nothing")
	_click(face, Vector2(60, 260), true, true)
	_click(face, Vector2(60, 260), false)
	assert_true(asked.is_empty(), "nor does a double click")
	var button := face.get_node("%Mode") as Button
	button.pressed.emit()
	assert_true(asked == [[0, true]] and _knight().fighter.is_hunting and face.mode() == AllyPortrait.Mode.AUTO, "the button lets it hunt")
	var rests: Array = []
	var rest := func(slot: int, on: bool) -> void: rests.append([slot, on])
	EventBus.ally_rest_requested.connect(rest)
	button.pressed.emit()
	assert_true(rests == [[0, true]], "a second press asks for a rest")
	EventBus.ally_rest_changed.emit(0, true)
	assert_true(face.mode() == AllyPortrait.Mode.REST, "which the button shows")
	button.pressed.emit()
	assert_true(asked.size() == 2, "the next one has it hunt again")
	EventBus.ally_rest_changed.emit(0, false)
	EventBus.ally_rest_requested.disconnect(rest)
	_squad.send(0, Vector3.ZERO)
	assert_true(face.mode() == AllyPortrait.Mode.MANUAL, "and a drop on the field has it keep to that spot")
	asked.clear()
	var seen: Array = []
	var see := func(slot: int, hero: Node3D) -> void: seen.append([slot, hero])
	EventBus.ally_view_changed.connect(see)
	sent.clear()
	_click(face, Vector2(60, 260), true)
	await _wait(0.3)
	assert_true(seen.is_empty(), "a short press on the face does not move the camera")
	await _wait(0.4)
	assert_true(seen == [[0, _knight()]], "half a second on it has the camera follow the ally")
	_move(face, Vector2(500, 400))
	_click(face, Vector2(500, 400), false)
	assert_true(sent.is_empty(), "and letting go then sends nobody anywhere")
	Input.action_press(&"move_right")
	await _wait(0.1)
	Input.action_release(&"move_right")
	assert_true(seen.back() == [-1, null], "walking with the commander brings the camera back")
	seen.clear()
	Input.action_press(&"ally_1")
	EventBus.ally_key_pressed.emit(0)
	await _wait(0.3)
	assert_true(seen.is_empty(), "a short press of the key does not move the camera")
	await _wait(0.4)
	assert_true(seen == [[0, _knight()]], "half a second on it looks at the ally as well")
	Input.action_press(&"move_right")
	EventBus.town_state_changed.emit(true)
	await _wait(0.7)
	Input.action_release(&"move_right")
	assert_true(seen.size() == 1, "and stays on it whatever the commander does")
	Input.action_release(&"ally_1")
	await _wait(0.1)
	assert_true(seen.back() == [-1, null], "until the key is let go")
	seen.clear()
	Input.action_press(&"ally_1")
	EventBus.ally_key_pressed.emit(0)
	await _wait(0.2)
	Input.action_release(&"ally_1")
	await _wait(0.6)
	assert_true(seen.is_empty(), "a key let go early never does")
	Input.action_press(&"ally_1")
	EventBus.ally_key_pressed.emit(0)
	await _wait(0.2)
	EventBus.ally_placing_changed.emit(AllySquad.NOBODY)
	await _wait(0.6)
	Input.action_release(&"ally_1")
	assert_true(seen.is_empty(), "nor does one whose spot was clicked meanwhile")
	EventBus.ally_view_changed.disconnect(see)
	EventBus.ally_upgraded.emit(0, 4, 400)
	assert_true(plate.level() == 4, "the plate follows the level")
	_knight().respawn_left = 60.0
	_knight().is_dead = true
	await get_tree().process_frame
	await get_tree().process_frame
	assert_true(not plate.visible, "and goes while the ally is down")
	_knight().is_dead = false
	EventBus.ally_lives_changed.emit(0, 2)
	EventBus.ally_fell.emit(0, 60.0)
	assert_true(face.is_fallen() and face.seconds_left() == 60, "a fallen ally counts down from 60")
	EventBus.ally_lives_changed.emit(0, 0)
	EventBus.ally_fell.emit(0, -1.0)
	assert_true(face.is_lost() and face.seconds_left() == 0, "one without a life left does not count")
	sent.clear()
	_click(face, Vector2(60, 260), true)
	_move(face, Vector2(500, 400))
	_click(face, Vector2(500, 400), false)
	assert_true(not button.visible and sent.is_empty(), "and takes no orders")
	EventBus.ally_auto_requested.disconnect(ask)
	EventBus.ally_move_requested.disconnect(send)
	hud.queue_free()


func test_screen() -> void:
	print("\n--- The heroes in the tavern ---")
	_meta()["heroes"] = {String(KNIGHT): 3, String(ARCHER): 3, "ally_mage": 1}
	_meta()["hero_party"] = [String(KNIGHT)]
	SaveManager.get_section(SaveManager.PROFILE)["prestige_balance"] = 300
	var screen := SCREEN.instantiate() as AllyScreen
	screen.blink_time = 0.02
	screen.board_time = 0.1
	screen.appear_after = 0.0
	screen.guest_stays = 0.1
	add_child(screen)
	await get_tree().process_frame
	var stage := screen.stage
	assert_true(stage.ids() == [KNIGHT], "only the party is in the tavern")
	var rows := screen.get_node("%Rows").get_children()
	assert_true(rows.size() == AllyRoster.all().size() and (rows[0] as AllyRow).id == AllyRoster.all()[0].id, "the list has every hero")
	var info := screen.get_node("%Info") as AllyInfo
	screen.open_card(KNIGHT)
	assert_true(info.visible and (info.get_node("%Stats") as StatPentagon).entries.size() == 5 and info.get_node("%Skills").get_child_count() == 3, "a press on one shows its numbers and skills")
	assert_true(AllyRoster.all().all(func(hero: AllyData) -> bool: return tr(hero.description_key) != String(hero.description_key)), "each has a description")
	screen.open_card(&"ally_tanker")
	await _wait(0.4)
	var chart := info.get_node("%Stats") as StatPentagon
	assert_true(is_equal_approx(chart.shares[0], 1.0) and chart.shares[1] < 1.0, "the shape reaches the corner where a hero is the best")
	screen.open_card(&"ally_healer")
	assert_true((info.get_node("%Join") as Button).disabled, "one the account has not cannot be picked")
	screen.pick(&"ally_healer")
	assert_true(screen.draft == [KNIGHT], "nor by any other way")
	screen.pick(ARCHER)
	assert_true(screen.is_changed() and HeroCollection.party(_meta()) == [KNIGHT] and stage.figure(ARCHER) == null, "picking one neither saves nor calls it")
	screen.pick(&"ally_mage")
	assert_true(screen.draft == [KNIGHT, ARCHER], "not a third one")
	screen.confirm()
	await _wait(1.6)
	assert_true(HeroCollection.party(_meta()) == [KNIGHT, ARCHER] and not info.visible, "confirm saves the party")
	assert_true(stage.figure(ARCHER) != null and stage.figure(ARCHER).visible, "and calls it to the tavern")
	assert_true(stage.figure(ARCHER).position.distance_to(stage.figure(KNIGHT).position) > 1.0, "each hero at a place of its own")
	assert_true(String(stage.figure(ARCHER)._anim.current_animation).begins_with("simulation/"), "where it passes the time")
	screen.pick(KNIGHT)
	screen.confirm()
	await _wait(1.4)
	assert_true(HeroCollection.party(_meta()) == [ARCHER] and stage.ids() == [ARCHER], "one that is left out goes")
	stage.lineup_camera.make_current()
	await get_tree().process_frame
	screen._look_under(stage.lineup_camera.unproject_position(Vector3(-3.3, 2.4, -15.55)))
	assert_true(screen._on == AllyScreen.BOARD, "the quest board can be pointed at, past the heroes")
	await _wait(0.3)
	assert_true(is_equal_approx(_board_light(stage), stage.glow_pointed), "which lights it up more")
	var name_tag := screen.get_node("%BoardTag") as Control
	assert_true(name_tag.is_visible_in_tree(), "its name stands over it")
	screen._look_under(name_tag.get_rect().get_center())
	assert_true(screen._on == AllyScreen.BOARD, "and can be pressed as well")
	assert_true((screen.get_node("%Purse") as Label).text == "300" and (screen.get_node("%Price") as Label).text == str(AllyScreen.RULES.roll_price), "the purse stands next to the price of a roll")
	assert_true(not (screen.get_node("%Short") as Control).visible, "nothing is missing with just enough")
	screen._look_under(stage.lineup_camera.unproject_position(stage.figure(ARCHER).to_global(Vector3.UP * 0.6)))
	assert_true(screen._on == ARCHER, "and each hero")
	await _wait(0.3)
	assert_true(is_equal_approx(_board_light(stage), stage.glow_waiting), "the board goes on glowing by itself")
	screen.roll(0)
	assert_true(not screen.is_rolling(), "nothing is rolled away from the board")
	await screen.go_to_board()
	await _wait(0.6)
	assert_true(screen.is_at_board() and not stage.figure(ARCHER).visible and not (screen.get_node("%Side") as Control).visible, "on the way to the board the heroes vanish")
	assert_true(is_zero_approx(_board_light(stage)) and not name_tag.visible, "and its light and name with them")
	var counts := {}
	var clear := true
	var crooked := true
	for i in 60:
		stage.hang_posters()
		counts[stage.posters().size()] = true
		var sheets_now := stage.posters()
		for a in sheets_now.size():
			var at := sheets_now[a].position
			clear = clear and absf(at.x + 3.07) < 0.88 and absf(at.y - 2.15) < 0.5
			for other in range(a + 1, sheets_now.size()):
				var apart := (sheets_now[other].position - at).abs()
				clear = clear and (apart.x > 0.2 or apart.y > 0.34)
		var heights := sheets_now.map(func(sheet: HeroPoster) -> float: return sheet.position.y)
		crooked = crooked and heights.max() - heights.min() > 0.1
	assert_true(counts.size() == 3 and counts.has(2) and counts.has(4), "two to four sheets hang there")
	assert_true(clear, "each of them on the board and clear of the others")
	assert_true(crooked, "and never in a row")
	stage.board_camera.make_current()
	await get_tree().process_frame
	var last := stage.posters().size() - 1
	screen._look_under(stage.board_camera.unproject_position(stage.posters()[last].global_position))
	assert_true(screen._sheet == last, "each sheet can be pointed at")
	await _wait(0.3)
	var pointed := stage.posters()[last]
	var lifted := (pointed.get_node("%Sheet") as Node3D).global_position.z
	assert_true(stage.posters().all(func(sheet: HeroPoster) -> bool: return sheet == pointed or sheet.global_position.z < lifted - 0.04), "and comes out in front of the others")
	var lives := _all_lives()
	var sheets := stage.posters().size()
	screen._press()
	await _wait(0.3)
	assert_true(screen.is_rolling() and stage.is_taking() and stage.guest() == null, "a press on it reaches out for the sheet")
	assert_true(not (screen.get_node("%Balance") as Control).visible, "with no purse in sight")
	assert_true(stage._arm.is_visible_in_tree() and not stage.fox().visible, "through the eyes of the fox")
	await _wait(1.4)
	assert_true(stage.posters().size() == sheets - 1 and stage._taken != null and stage._taken.position.distance_to(stage.hold_at) < 0.05, "it takes that one down and holds it close")
	assert_true(stage._arm.paw_at().distance_to(stage._taken.global_position) < 0.5, "in its paw")
	while stage.is_taking():
		await get_tree().process_frame
	await _wait(0.2)
	assert_true(stage._taken == null and stage.guest() != null, "and once it is burnt the one hero comes in")
	while screen.is_rolling():
		await get_tree().process_frame
	assert_true(stage.guest() == null and screen.is_at_board() and stage.posters().size() >= 2, "then fresh sheets hang there")
	assert_true(_all_lives() == lives + 3 and int(SaveManager.get_section(SaveManager.PROFILE)["prestige_balance"]) == 0, "the roll was paid and its lives are on the card")
	screen.roll(0)
	assert_true(not screen.is_rolling(), "without prestige no sheet is taken")
	var short := screen.get_node("%Short") as Label
	assert_true(short.visible and short.text.contains("300") and (screen.get_node("%Purse") as Label).self_modulate == screen.short_color, "and the screen tells how much is missing")
	SaveManager.get_section(SaveManager.PROFILE)["prestige_balance"] = 300
	screen.roll(0)
	screen._hurry = true
	await _wait(0.3)
	assert_true(stage.guest() != null and stage._taken == null and stage.posters().size() < 4, "a press skips to the hero")
	while screen.is_rolling():
		await get_tree().process_frame
	var left := [0]
	screen.closed.connect(func() -> void: left[0] += 1)
	screen.close()
	await _wait(0.9)
	assert_true(left[0] == 0 and not screen.is_at_board() and stage.figure(ARCHER).is_visible_in_tree() and not stage.fox().visible, "back goes to the heroes first, who appear again")
	screen.close()
	assert_true(left[0] == 1, "and then to the menu")
	await _wait(0.6)
	assert_true(not stage.figure(ARCHER).visible, "where they vanish")
	screen.queue_free()


func _board_light(stage: AllyStage) -> float:
	return stage._glow.get_shader_parameter(&"strength")


func _all_lives() -> int:
	var sum := 0
	for id: String in _meta()["heroes"]:
		sum += int(_meta()["heroes"][id])
	return sum


func _click(face: AllyPortrait, at: Vector2, pressed: bool, twice := false) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = pressed
	event.double_click = twice
	event.global_position = at
	(face.get_node("%Face") as Control).gui_input.emit(event)


func _move(face: AllyPortrait, at: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.global_position = at
	(face.get_node("%Face") as Control).gui_input.emit(event)
