extends Node
## Exercises the Hazard event of a boss wave with the real wave manager, boss and room, and a
## stand-in Commander: the seeded roll, the trigger, the copy of the boss, the slow arena, the
## pillars and their lasers, and both ways out.

const ROOM_SCENE: PackedScene = preload("res://levels/corridor/hazard_room.tscn")

## Boss waves of a 30 wave map.
const MAP_BOSS_WAVES := 6

var passes: int = 0
var fails: int = 0
var _wm: WaveManager
var _rs: RunState
var _gold: GoldManager
var _room: HazardRoom
var _commander: StandInCommander
var _rolls: Array = []
var _exits: Array = []
var _boss_defeats := 0
var _cleared := 0


class StandInCommander extends CharacterBody3D:
	var health := HealthComponent.new()
	var is_dead := false
	var iframe := false
	var falls := 0
	var town_state: TownState
	var town_supplies: TownSupplies
	var is_dodging := false
	var _knockback_velocity := Vector3.ZERO
	var _knockback_decay := 0.0
	var _pull_velocity := Vector3.ZERO
	var _pull_decay := 0.0
	var hazard_trial_state := HazardTrialState.new()

	func _init() -> void:
		health.max_hp = 200
		add_child(health)
		hazard_trial_state.name = "HazardTrialState"
		add_child(hazard_trial_state)
		add_to_group(&"commander")

	func _end_dodge() -> void:
		is_dodging = false

	func _interrupt_attack() -> void:
		pass

	func _interrupt_skill() -> void:
		pass

	func take_damage(info: DamageInfo) -> void:
		health.take_damage(info)

	func has_iframe() -> bool:
		return iframe

	func die() -> void:
		falls += 1
		is_dead = true

	func is_in_hazard_room() -> bool:
		var room := get_tree().get_first_node_in_group(&"hazard_room") as HazardRoom
		return room != null and room.contains_point(global_position)


func _ready() -> void:
	print("\n=======================================================")
	print("              HAZARD BOSS EVENT RUNNER TEST            ")
	print("=======================================================")
	# These checks are about the rules, so the exit cinematic is skipped.
	GameConfig.hazard_exit_cinematic = false
	EventBus.hazard_event_rolled.connect(func(w: int, on: bool) -> void: _rolls.append([w, on]))
	EventBus.hazard_trial_exited.connect(func(r: StringName, _k: int, _g: int, _x: float, _m: int) -> void: _exits.append(r))
	EventBus.boss_defeated.connect(func() -> void: _boss_defeats += 1)
	EventBus.hazard_pillars_cleared.connect(func() -> void: _cleared += 1)
	await _setup()

	test_roll()
	test_pity()
	await test_certain_pull()
	await test_trigger_rules()
	await test_enter()
	await test_intro()
	await test_lasers()
	await test_pillars()
	await test_boss_died()
	await test_hero_died()
	await test_cheat_entry()
	await test_run_end_in_room()

	print("=======================================================")
	print("TEST SUMMARY: %d PASSED, %d FAILED" % [passes, fails])
	print("=======================================================\n")
	TimeManager.set_arena_scale(1.0)
	get_tree().quit(0 if fails == 0 else 1)


func assert_true(cond: bool, test_name: String) -> void:
	if cond:
		passes += 1
		print("  [PASS] %s" % test_name)
	else:
		fails += 1
		print("  [FAIL] %s" % test_name)


func _setup() -> void:
	_rs = RunState.new()
	add_child(_rs)
	_rs.run_seed = 1234
	_gold = GoldManager.new()
	add_child(_gold)
	_room = ROOM_SCENE.instantiate() as HazardRoom
	add_child(_room)
	_room.global_position = Vector3(0.0, 0.0, 200.0)
	_commander = StandInCommander.new()
	add_child(_commander)
	_commander.global_position = Vector3(-6.0, 0.0, 1.0)
	_wm = WaveManager.new()
	add_child(_wm)
	await get_tree().process_frame
	await get_tree().process_frame


## Opens boss wave `wave` with its boss on the map, out of its spawn grace, next to the commander.
func _start_boss_wave(wave: int) -> BossEnemy:
	_rs.wave_index = wave
	_wm.start_prep()
	_wm.start_combat()
	_wm._set_pending_boss(0)
	_wm._spawn_boss(wave)
	_wm.wave_state = Enums.WaveState.BOSS_COMBAT
	var boss := _wm._boss_instance as BossEnemy
	boss.spawn_grace = false
	boss.is_in_spawn_zone = false
	boss.global_position = _commander.global_position + Vector3(3.0, 0.0, 0.0)
	_commander.is_dead = false
	_commander.health.restore_state(_commander.health.max_hp, _commander.health.max_hp, 0.0)
	return boss


func _hit(target: Node, amount: int = 10) -> void:
	var info := DamageInfo.new(amount, Enums.DamageType.PHYSICAL, _commander)
	info.hit_by_commander = true
	target.call(&"take_damage", info)


func _trial() -> HazardTrial:
	return _wm.hazard_trial


## Forces the event on, lands the trigger hits and waits for the fall.
func _fall_in(boss: BossEnemy, skip_intro: bool = true) -> void:
	_trial().force_event(_wm.current_wave)
	for _i in GameConfig.hazard_trigger_hits:
		_hit(boss)
	await get_tree().physics_frame
	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().process_frame
	if skip_intro:
		_skip_intro()


## No camera in this scene reports the end of the crossing: start the fight and raise the pillars.
func _skip_intro() -> void:
	var trial := _trial()
	trial.start_fight()
	if trial.get_pillars() != null:
		trial.get_pillars().finish_rise()


func test_roll() -> void:
	var trial := _trial()
	var boss_wave := GameConfig.boss_wave_interval
	var first := trial.event_roll(boss_wave)
	assert_true(trial.event_roll(boss_wave) == first, "The roll of a wave is the same for the same seed")
	var seed_before := _wm.run_seed
	var on := 0
	for i in 1000:
		_wm.run_seed = 5000 + i
		if trial.event_roll(boss_wave):
			on += 1
	_wm.run_seed = seed_before
	assert_true(on > 60 and on < 140, "About one boss wave in ten rolls the first event (%d / 1000)" % on)
	_rolls.clear()
	trial.roll_event(boss_wave - 1)
	assert_true(_rolls.is_empty() and trial.event_wave == 0, "A normal wave never rolls the event")


## Boss waves without a fall raise the chance, and a map's worth of them never makes it certain.
func test_pity() -> void:
	var trial := _trial()
	var interval := GameConfig.boss_wave_interval
	var seed_before := _wm.run_seed
	var steps_ok := true
	var open_ok := true
	var certain_ok := true
	for run in 200:
		_wm.run_seed = 9000 + run
		trial.reset()
		var last := trial.event_chance()
		steps_ok = steps_ok and is_equal_approx(last, GameConfig.hazard_event_chance)
		for i in MAP_BOSS_WAVES:
			trial.roll_event(interval * (i + 1))
			var now := trial.event_chance()
			steps_ok = steps_ok and now - last >= GameConfig.hazard_event_step_min - 0.001 \
					and now - last <= GameConfig.hazard_event_step_max + 0.001
			last = now
		open_ok = open_ok and last < 1.0
		# The miss limit still makes a wave certain, for a lower limit than today's.
		trial._misses = GameConfig.hazard_event_max_misses
		var wave := interval * 4
		trial.roll_event(wave)
		certain_ok = certain_ok and trial.event_wave == wave
	assert_true(steps_ok, "Each missed boss wave adds its step to the chance")
	assert_true(open_ok, "A map's boss waves without a fall leave the event uncertain")
	assert_true(certain_ok, "At the miss limit the event is certain")
	var odds := trial.odds()
	assert_true(odds.on and is_equal_approx(odds.chance, 1.0) and odds.pull_hp >= GameConfig.hazard_pull_hp_min, "The cheat panel reads the certain roll")
	var pity := trial.get_pity()
	trial.reset()
	trial.set_pity(pity)
	assert_true(is_equal_approx(trial.event_chance(), 1.0), "The odds carry across a wave jump")
	_wm.run_seed = seed_before
	trial.reset()


## The certain wave pulls the pair in at the drawn HP with no hits, but only within range.
func test_certain_pull() -> void:
	var trial := _trial()
	var interval := GameConfig.boss_wave_interval
	var wave := interval * 4
	var boss := _start_boss_wave(wave)
	# The stand-in start of a wave resets the trial: set the misses after it.
	trial._misses = GameConfig.hazard_event_max_misses
	trial.roll_event(wave)
	boss.global_position = _commander.global_position + Vector3(GameConfig.hazard_trigger_range + 5.0, 0.0, 0.0)
	var start_hp := boss.health.hp
	boss.health.hp = ceili(start_hp * GameConfig.hazard_pull_hp_max) + 1
	await get_tree().physics_frame
	await get_tree().physics_frame
	assert_true(not trial.is_pull_due() and not trial._entry_pending and not trial.is_active(), "No pull while the boss is above the drawn HP")
	boss.health.hp = floori(start_hp * GameConfig.hazard_pull_hp_min)
	await get_tree().physics_frame
	await get_tree().physics_frame
	assert_true(trial.is_pull_due() and not trial._entry_pending and not trial.is_active(), "A low boss does not pull from out of range")
	boss.global_position = _commander.global_position + Vector3(3.0, 0.0, 0.0)
	await get_tree().physics_frame
	await get_tree().physics_frame
	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().process_frame
	assert_true(trial.is_active(), "In range, a low boss pulls the pair in without hits")
	assert_true(is_equal_approx(trial.event_chance(), GameConfig.hazard_event_chance), "A fall puts the chance back")
	_end_room_by_boss_death()
	await get_tree().process_frame
	await get_tree().process_frame
	trial.reset()


func test_trigger_rules() -> void:
	var trial := _trial()
	var boss := _start_boss_wave(GameConfig.boss_wave_interval)
	trial.event_wave = 0
	for _i in GameConfig.hazard_trigger_hits:
		_hit(boss)
	await get_tree().physics_frame
	assert_true(not trial.is_active() and trial.entry_refusal() == HazardTrial.REASON_NO_EVENT, "No event, no fall")
	trial.force_event(_wm.current_wave)
	trial.hits_on_boss = 0
	for _i in GameConfig.hazard_trigger_hits - 1:
		_hit(boss)
	await get_tree().physics_frame
	await get_tree().physics_frame
	assert_true(not trial.is_active() and not trial._entry_pending, "One hit short of the trigger does nothing")
	boss.global_position = _commander.global_position + Vector3(GameConfig.hazard_trigger_range + 2.0, 0.0, 0.0)
	assert_true(trial.entry_refusal() == HazardTrial.REASON_FAR, "Too far from the boss")
	boss.global_position = _commander.global_position + Vector3(3.0, 0.0, 0.0)
	TimeManager.request_pause(TimeManager.REASON_USER)
	assert_true(trial.entry_refusal() == HazardTrial.REASON_PAUSED, "Not while paused")
	TimeManager.release_pause(TimeManager.REASON_USER)
	_commander.town_state = TownState.new()
	_commander.town_state.in_town = true
	assert_true(trial.entry_refusal() == HazardTrial.REASON_STATE, "Not from inside the town")
	_commander.town_state.free()
	_commander.town_state = null
	_hit(boss)
	await get_tree().physics_frame
	await get_tree().physics_frame
	assert_true(trial._entry_pending or trial.is_active(), "The last trigger hit starts the fall")
	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().process_frame
	assert_true(trial.is_active(), "The pair is in the room")
	_end_room_by_boss_death()
	await get_tree().process_frame
	assert_true(trial.entry_refusal() != &"", "Once per boss wave")


func test_enter() -> void:
	var trial := _trial()
	var boss := _start_boss_wave(GameConfig.boss_wave_interval * 3)
	_hit(boss, 300)
	var outside := _commander.global_position
	_commander.health.hp = _commander.health.max_hp / 4
	await _fall_in(boss)
	var room_boss := trial.get_room_boss()
	assert_true(trial.is_active() and room_boss != null, "The fall spawns the room boss")
	assert_true(_commander.health.hp == ceili(_commander.health.max_hp * GameConfig.hazard_entry_min_hp_pct),
		"A commander under %.0f%% health goes in healed up to it" % (GameConfig.hazard_entry_min_hp_pct * 100.0))
	assert_true(room_boss.export_hp_state() == boss.export_hp_state() and boss.current_armor_hp < boss.max_armor_hp, "The room boss keeps the arena boss's armor, core and phase")
	assert_true(is_equal_approx(room_boss.wave_dmg_mult, boss.wave_dmg_mult * GameConfig.hazard_boss_damage_mult),
		"The room boss hits harder")
	assert_true(is_equal_approx(room_boss._get_attack_interval(), boss._get_attack_interval() * GameConfig.hazard_boss_attack_interval_mult),
		"The room boss swings more often")
	assert_true(not boss.visible and boss.away_in_hazard and not boss.can_be_targeted(), "The arena boss leaves the arena")
	assert_true(boss.take_damage(DamageInfo.true_damage(50)) == 0, "Nothing hurts the arena boss while it is away")
	assert_true(_commander.global_position.is_equal_approx(_room.get_commander_spawn().global_position), "The commander is in the room")
	assert_true(is_equal_approx(TimeManager.arena_scale, GameConfig.hazard_arena_time_scale), "The arena slows down")
	assert_true(is_equal_approx(TimeManager.arena_scale_for(boss), GameConfig.hazard_arena_time_scale)
		and is_equal_approx(TimeManager.arena_scale_for(room_boss), 1.0), "Arena time for the arena, full speed in the room")
	var pillars := trial.get_pillars()
	var orders := {}
	var heights_rise := true
	for i in pillars.pillars.size():
		var pillar := pillars.pillars[i]
		orders[pillar.order] = true
		if i > 0 and pillar.height <= pillars.pillars[i - 1].height:
			heights_rise = false
	assert_true(orders.size() == GameConfig.hazard_pillar_count and heights_rise, "Five pillars, each order once, taller with the order")
	assert_true(pillars.charging_order == 1, "Pillar 1 charges first")
	_end_room_by_boss_death()
	await get_tree().process_frame
	assert_true(_commander.global_position.is_equal_approx(outside), "Back where the commander stood")


func test_intro() -> void:
	var trial := _trial()
	var boss := _start_boss_wave(GameConfig.boss_wave_interval * 9)
	await _fall_in(boss, false)
	var room_boss := trial.get_room_boss()
	var seq := trial.get_pillars()
	var start_pos := room_boss.global_position
	for _i in 10:
		await get_tree().physics_frame
	var sunk := true
	for pillar in seq.pillars:
		sunk = sunk and not pillar.is_risen()
	assert_true(trial.is_in_intro() and room_boss.hazard_hold and seq.charging_order == 0 and sunk,
		"Until the room is shown the boss holds, the pillars wait under the floor and nothing charges")
	assert_true(room_boss.global_position.distance_to(start_pos) < 0.05, "The held boss does not move")
	var state: HazardTrialState = _commander.hazard_trial_state
	assert_true(state.is_held(), "The commander is held with the boss from the fall")
	assert_true(state.hold_face.is_equal_approx(room_boss.global_position), "The held commander turns to the room boss")
	var intro_ends := [0]
	var count_end := func() -> void: intro_ends[0] += 1
	EventBus.hazard_trial_intro_finished.connect(count_end)
	EventBus.hazard_trial_crossing_finished.emit()
	assert_true(intro_ends[0] == 0, "The intro is not over while the pillars rise")
	assert_true(not trial.is_in_intro() and seq.rising and room_boss.hazard_hold, "The room shown, the pillars rise and the boss still waits")
	assert_true(state.is_held(), "The commander still waits while the pillars rise")
	var first_up := -1.0
	var last_up := -1.0
	var elapsed := 0.0
	while seq.rising and elapsed < 10.0:
		await get_tree().physics_frame
		elapsed += get_physics_process_delta_time()
		if first_up < 0.0 and seq.get_pillar(1).is_risen():
			first_up = elapsed
		if last_up < 0.0 and seq.get_pillar(seq.pillars.size()).is_risen():
			last_up = elapsed
	assert_true(first_up >= 0.0 and last_up > first_up, "Pillar 1 is up before the last one: they rise in order")
	assert_true(not seq.rising and seq.charging_order == 1 and not room_boss.hazard_hold,
		"Once every pillar is up the first charges and the boss fights")
	assert_true(not state.is_held(), "The commander is let go together with the boss")
	assert_true(intro_ends[0] == 1, "The end of the intro is reported once")
	EventBus.hazard_trial_intro_finished.disconnect(count_end)
	_end_room_by_boss_death()
	await get_tree().process_frame


func test_lasers() -> void:
	var trial := _trial()
	var boss := _start_boss_wave(GameConfig.boss_wave_interval * 3)
	await _fall_in(boss)
	var seq := trial.get_pillars()
	var times := GameConfig.hazard_pillar_charge_times
	assert_true(is_equal_approx(seq.charge_time(), times[0]), "Round 1 charges %.1f s per pillar" % times[0])
	for _i in seq.pillars.size():
		seq._advance()
	assert_true(seq.round_index == 1 and is_equal_approx(seq.charge_time(), times[1]), "Round 2 charges %.1f s per pillar" % times[1])
	for _i in seq.pillars.size() * 2:
		seq._advance()
	assert_true(is_equal_approx(seq.charge_time(), times[times.size() - 1]), "Later rounds keep the fastest charge")
	var fresh := PillarSequence.new()
	fresh.pillars.resize(GameConfig.hazard_pillar_count)
	for i in GameConfig.hazard_pillar_count:
		var stub := HazardPillar.new()
		stub.order = i + 1
		stub.broken = i > 0
		fresh.pillars[i] = stub
	fresh._start_charge(1)
	for _i in GameConfig.hazard_pillar_count - 1:
		fresh._advance()
	assert_true(fresh.charging_order == 1 and fresh.round_index == 0 and is_equal_approx(fresh.charge_time(), times[0]),
		"With one pillar left, it takes as many shots as there were pillars to reach the next round")
	for stub in fresh.pillars:
		stub.free()
	fresh.free()
	var pillar := seq.get_pillar(1)
	var muzzle := pillar.get_muzzle()
	assert_true(absf(muzzle.y - pillar.global_position.y - HazardPillar.CORE_HEIGHT) < 0.001 and HazardPillar.CORE_HEIGHT < pillar.height,
		"The beam leaves from the core, low on the column")
	var chest := Vector3.UP * PillarSequence.AIM_HEIGHT
	var short_of := _commander.global_position - (_commander.global_position - pillar.global_position).normalized() * 2.0
	var end := seq.beam_end(pillar, _commander.global_position + chest)
	assert_true(seq.beam_hits_commander(pillar.global_position, end), "A beam aimed at the commander hits")
	var side := (_commander.global_position - pillar.global_position).cross(Vector3.UP).normalized()
	var wide := GameConfig.hazard_laser_width * 0.5 + PillarSequence.COMMANDER_RADIUS + 0.5
	assert_true(not seq.beam_hits_commander(pillar.global_position, seq.beam_end(pillar, _commander.global_position + side * wide + chest)),
		"A beam locked to the side, past its width, misses")
	assert_true(seq.beam_hits_commander(pillar.global_position, seq.beam_end(pillar, short_of + chest)), "The beam runs on past the point it aimed at")
	var flat_end := Vector2(end.x - pillar.global_position.x, end.z - pillar.global_position.z).length()
	var flat_aim := Vector2(_commander.global_position.x - pillar.global_position.x, _commander.global_position.z - pillar.global_position.z).length()
	assert_true(absf(end.y - muzzle.y) < 0.001 and flat_end > flat_aim and absf(end.distance_to(muzzle) - PillarSequence.BEAM_LENGTH) < 0.01,
		"The beam is level with the core and runs straight on past the commander")
	var high := seq.beam_end(pillar, _commander.global_position + Vector3.UP * 6.0)
	assert_true(absf(high.y - muzzle.y) < 0.001, "A target high up still gives a level beam")
	# Aim locks once, hazard_laser_lock_time before the shot, and holds while the commander moves.
	seq._advance()
	var charging := seq.get_pillar(seq.charging_order)
	seq._charge_left = GameConfig.hazard_laser_lock_time + 0.05
	await get_tree().physics_frame
	assert_true(not seq._locked and not charging._warning.visible, "No warning while the pillar only charges")
	for _i in 6:
		await get_tree().physics_frame
	var locked_end := seq._locked_end
	assert_true(seq._locked and charging._warning.visible and not charging._beam.visible, "The warning strip is laid when the aim locks")
	assert_true(absf(charging._warning.global_position.y - charging.global_position.y - HazardPillar.WARNING_LIFT) < 0.01,
		"The warning strip lies flat on the floor")
	var start := _commander.global_position
	_commander.global_position += side * 3.0
	await get_tree().physics_frame
	assert_true(seq._locked_end.is_equal_approx(locked_end) or seq.charging_order != charging.order, "The locked line does not follow the commander")
	_commander.global_position = start
	var hp := _commander.health.hp
	seq._damage_commander(pillar)
	var expected := ceili(_commander.health.max_hp * GameConfig.hazard_laser_damage_pct)
	assert_true(hp - _commander.health.hp == expected, "A beam takes %d%% of max HP" % roundi(GameConfig.hazard_laser_damage_pct * 100.0))
	_commander.iframe = true
	hp = _commander.health.hp
	seq._damage_commander(pillar)
	_commander.iframe = false
	assert_true(_commander.health.hp == hp, "Dodge and skill iframes stop the beam")
	_end_room_by_boss_death()
	await get_tree().process_frame


func test_pillars() -> void:
	var trial := _trial()
	var boss := _start_boss_wave(GameConfig.boss_wave_interval * 4)
	await _fall_in(boss)
	var seq := trial.get_pillars()
	var room_boss := trial.get_room_boss()
	assert_true(not seq.get_pillar(1).shielded and seq.get_pillar(2).shielded and seq.get_pillar(5).shielded,
			"Only the pillar next to break has no shield")
	_hit(seq.get_pillar(3), 1)
	assert_true(not seq.get_pillar(3).broken and seq.next_to_break == 1, "A cut out of order breaks nothing")
	_hit(seq.get_pillar(1), 1)
	assert_true(seq.get_pillar(1).broken and seq.next_to_break == 2, "Pillar 1 breaks with one cut")
	assert_true(not seq.get_pillar(1).shielded and not seq.get_pillar(2).shielded and seq.get_pillar(3).shielded,
			"The shield comes off the next pillar in turn")
	# A hurt boss, so a share of its HP left is not the same as a share of its max HP.
	room_boss.current_core_hp -= room_boss.max_core_hp / 4
	var before_total := room_boss.current_armor_hp + room_boss.current_core_hp
	_cleared = 0
	for order in range(2, GameConfig.hazard_pillar_count + 1):
		_hit(seq.get_pillar(order), 1)
	var after_total := room_boss.current_armor_hp + room_boss.current_core_hp
	assert_true(seq.done and _cleared == 1, "Breaking all pillars in order clears them once")
	assert_true(before_total - after_total == roundi(before_total * GameConfig.hazard_pillars_boss_hp_pct),
		"The boss loses %d%% of the HP it had left" % roundi(GameConfig.hazard_pillars_boss_hp_pct * 100.0))
	assert_true(is_equal_approx(room_boss.hazard_stun_left, GameConfig.hazard_pillars_boss_stun), "The boss is stunned")
	await get_tree().physics_frame
	assert_true(seq.charging_order == 0, "No pillar charges once they are all broken; they do not come back this fight")
	var pos := room_boss.global_position
	for _i in 10:
		await get_tree().physics_frame
	assert_true(room_boss.global_position.is_equal_approx(pos) and room_boss.hazard_stun_left < GameConfig.hazard_pillars_boss_stun,
		"A stunned boss stands still while the stun runs down")
	assert_true(room_boss.find_children("*", "StunStars", true, false).size() == 1, "Stars spin over the stunned boss")
	room_boss.hazard_stun_left = 0.01
	await get_tree().physics_frame
	await get_tree().process_frame
	assert_true(room_boss.find_children("*", "StunStars", true, false).is_empty(), "The stars go when the stun ends")
	_end_room_by_boss_death()
	await get_tree().process_frame


func test_boss_died() -> void:
	var trial := _trial()
	var boss := _start_boss_wave(GameConfig.boss_wave_interval * 5)
	await _fall_in(boss)
	var defeats := _boss_defeats
	_exits.clear()
	trial.get_room_boss().kill_as_commander()
	await get_tree().process_frame
	assert_true(_exits == [HazardTrial.BOSS_DIED], "Boss died in the room ends it with BOSS_DIED")
	assert_true(boss.is_dead and _boss_defeats == defeats + 1, "The arena boss dies as the commander's kill")
	assert_true(is_equal_approx(TimeManager.arena_scale, 1.0) and trial.get_room_boss() == null and trial.get_pillars() == null,
		"The room is cleared and the arena runs at full speed")


func test_hero_died() -> void:
	var trial := _trial()
	var boss := _start_boss_wave(GameConfig.boss_wave_interval * 6)
	await _fall_in(boss)
	var room_boss := trial.get_room_boss()
	_hit(room_boss, 400)
	var left: Dictionary = room_boss.export_hp_state()
	_exits.clear()
	var falls := _commander.falls
	_commander.health.take_damage(DamageInfo.true_damage(999999))
	await get_tree().process_frame
	assert_true(_exits == [HazardTrial.HERO_DIED], "A fall in the room ends it with HERO_DIED")
	assert_true(_commander.falls == falls + 1, "The commander goes down outside for the normal revive")
	assert_true(not boss.is_dead and boss.visible and boss.can_be_targeted(), "The arena boss comes back")
	assert_true(boss.export_hp_state() == left, "It keeps the HP the room left it with")
	assert_true(is_equal_approx(TimeManager.arena_scale, 1.0), "The arena runs at full speed again")
	_commander.is_dead = false
	_commander.health.restore_state(_commander.health.max_hp, _commander.health.max_hp, 0.0)
	boss.kill_as_commander()
	await get_tree().process_frame


## The cheat panel button: only on a boss wave with its boss on the field, and the room holds the
## boss the commander is fighting on the arena.
func test_cheat_entry() -> void:
	var trial := _trial()
	var wave := GameConfig.boss_wave_interval * 8
	_rs.wave_index = wave - 1
	_wm.start_prep()
	_wm.start_combat()
	assert_true(trial.forced_entry_refusal() != &"", "Cheat: no fall on a normal wave")
	var boss := _start_boss_wave(wave)
	_wm.wave_state = Enums.WaveState.COMBAT
	assert_true(trial.forced_entry_refusal() != &"", "Cheat: no fall before the boss fight starts")
	_wm.wave_state = Enums.WaveState.BOSS_COMBAT
	boss.global_position = _commander.global_position + Vector3(GameConfig.hazard_trigger_range + 5.0, 0.0, 0.0)
	assert_true(trial.forced_entry_refusal() == &"", "Cheat: the boss fight allows the fall from any range")
	# The arena boss is another boss than the one the wave would send: the room must follow the arena.
	var wave_path := _wm.get_boss_scene(wave).resource_path
	var other_path := ""
	for id in _wm.boss_scenes:
		if _wm.boss_scenes[id].resource_path != wave_path:
			other_path = _wm.boss_scenes[id].resource_path
	var other := (load(other_path) as PackedScene).instantiate() as BossEnemy
	_wm.add_child(other)
	other.spawn_grace = false
	other.is_in_spawn_zone = false
	other.global_position = boss.global_position
	_wm._boss_instance = other
	boss.queue_free()
	trial.force_entry()
	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().process_frame
	var room_boss := trial.get_room_boss()
	assert_true(trial.is_active() and room_boss != null and room_boss.scene_file_path == other_path,
		"Cheat: the room boss is the boss fought on the arena")
	_end_room_by_boss_death()
	await get_tree().process_frame
	await get_tree().process_frame


func test_run_end_in_room() -> void:
	var trial := _trial()
	var boss := _start_boss_wave(GameConfig.boss_wave_interval * 7)
	await _fall_in(boss)
	_exits.clear()
	EventBus.run_ended.emit(&"FORTRESS_DESTROYED", {})
	assert_true(_exits == [HazardTrial.RUN_ENDED] and not trial.is_active(), "A run that ends drops the room")
	assert_true(is_equal_approx(TimeManager.arena_scale, 1.0) and boss.visible, "The arena and its boss are back")


func _end_room_by_boss_death() -> void:
	var room_boss := _trial().get_room_boss()
	if room_boss != null:
		room_boss.kill_as_commander()
