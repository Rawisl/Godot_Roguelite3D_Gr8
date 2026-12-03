extends Node

## Automated test runner for the whole REWARD_PICK loop with real nodes: XP from enemy deaths,
## the wave manager entering and leaving REWARD_PICK, the reward service, the REWARD_PICK screen
## asking for offers one at a time, and the skill runner reacting to picks.

const POOL_PATH := "res://data/config/reward_pool.tres"
const REWARD_PICK_SCREEN: PackedScene = preload("res://ui/screens/reward_pick.tscn")
const GRUNT_ID := &"grunt"
const MAX_FRAMES := 60
const MAX_WAVES := 10
const SEEDS_TO_COMPARE := 20

## Off when driven from the editor or godot-mcp, so results can still be read.
@export var quit_when_done := true

var passes: int = 0
var fails: int = 0
var failed_names: PackedStringArray = []

## One set of real nodes plus a log of what went over EventBus.
class Env extends RefCounted:
	var world: Node
	var run_state: RunState
	var wm: WaveManager
	var service: RewardService
	var skill_runner: SkillRunner
	var tracker: Node
	## The XpTracker the case added on its own before the wave manager, or null.
	var standalone_tracker: Node
	## One letter per event: O reward_offered, P reward_picked, S skill_slots_changed.
	var log := ""
	var offer: Array = []
	var offer_pending := false
	var offered_picks_used: Array[int] = []
	var picked_ids: Array[StringName] = []
	var skips := 0
	var empty_offers := 0
	var states: Array[StringName] = []

	func connect_log() -> void:
		EventBus.reward_offered.connect(_on_offered)
		EventBus.reward_picked.connect(_on_picked)
		EventBus.skill_slots_changed.connect(_on_slots)
		EventBus.state_changed.connect(_on_state.unbind(1))

	func disconnect_log() -> void:
		EventBus.reward_offered.disconnect(_on_offered)
		EventBus.reward_picked.disconnect(_on_picked)
		EventBus.skill_slots_changed.disconnect(_on_slots)
		EventBus.state_changed.disconnect(_on_state.unbind(1))

	func _on_offered(cards: Array, _rerolls_left: int) -> void:
		log += "O"
		offer = cards
		offer_pending = true
		offered_picks_used.append(service.state.picks_used)
		if cards.is_empty():
			empty_offers += 1

	func _on_picked(card_id: StringName, slot_kind: StringName, _new_level: int) -> void:
		log += "P"
		offer_pending = false
		picked_ids.append(card_id)
		if slot_kind == &"SKIP":
			skips += 1

	func _on_slots(_active: Array, _passive: Array, _levels: Dictionary) -> void:
		log += "S"

	func _on_state(new_state: StringName) -> void:
		states.append(new_state)

func _ready() -> void:
	# REWARD_PICK pauses the tree; the runner has to keep going.
	process_mode = Node.PROCESS_MODE_ALWAYS
	print("\n=======================================================")
	print("       AUTOMATED REWARD FLOW RUNNER TEST               ")
	print("=======================================================")

	await test_three_actives_from_real_xp()
	await test_sequential_offers()
	await test_exit_after_last_pick()
	await test_zero_pending_skips()
	await test_seed_from_run_state()
	await test_empty_pool_mid_pick()
	test_cheat_grant_slots()
	await test_cheat_grant_keeps_open_offer()
	await test_cheat_grant_empties_pool()
	await tc_merge_pick_flow()
	await tc_merge_skip_keeps_recipe()
	await tc_merge_anim_blocks_input()
	await tc_merge_screen_closed_mid_effect()
	tc_shared_skill_state()
	tc_shared_merge_cooldowns()
	tc_shared_grant_cooldowns()
	tc_no_run_state_keeps_local_states()
	await tc_merge_close_resets_cards()
	await tc_offer_fewer_cards_resets_hidden()

	print("=======================================================")
	print("TEST SUMMARY: %d PASSED, %d FAILED" % [passes, fails])
	print("=======================================================\n")

	if quit_when_done:
		get_tree().quit(0 if fails == 0 else 1)

func assert_true(cond: bool, test_name: String) -> void:
	if cond:
		passes += 1
		print("  [PASS] %s" % test_name)
	else:
		fails += 1
		failed_names.append(test_name)
		printerr("  [FAIL] %s" % test_name)

## Builds the nodes under a fresh world. Options: run_state (bool, default true), seed, wm_seed,
## standalone_tracker, screen (bool, default true), pool.
func _build(opts: Dictionary = {}) -> Env:
	TimeManager.reset()
	var env := Env.new()
	env.world = Node.new()
	add_child(env.world)
	if opts.get("run_state", true):
		env.run_state = RunState.new()
		env.world.add_child(env.run_state)
		env.run_state.init_from_config(RunConfig.create_default(opts.get("seed", 0)))
	if opts.get("standalone_tracker", false):
		var tracker := XpTracker.new()
		env.world.add_child(tracker)
		env.standalone_tracker = tracker
	env.service = RewardService.new()
	env.service.pool = opts.get("pool", load(POOL_PATH))
	env.world.add_child(env.service)
	env.skill_runner = SkillRunner.new()
	env.world.add_child(env.skill_runner)
	env.wm = WaveManager.new()
	env.wm.auto_advance_summary = false
	env.wm.run_seed = opts.get("wm_seed", 0)
	env.world.add_child(env.wm)
	if opts.get("screen", true):
		env.world.add_child(REWARD_PICK_SCREEN.instantiate())
	env.tracker = env.wm.get("_xp_tracker")
	env.connect_log()
	return env

func _teardown(env: Env) -> void:
	env.disconnect_log()
	env.world.free()
	TimeManager.reset()

## Kills commander-hit grunts until the tracker holds at least this many pending picks.
func _earn_picks(env: Env, picks: int) -> void:
	var guard := 0
	while env.tracker.pending_picks < picks and guard < 1000:
		EventBus.enemy_died.emit(GRUNT_ID, Vector3.ZERO, 0, 0, false, true)
		guard += 1

## The combat part of a wave is not under test here, so the case jumps straight to SUMMARY and lets the
## wave manager take it from there.
func _advance_from_summary(env: Env) -> void:
	env.wm.wave_state = Enums.WaveState.SUMMARY
	env.wm.advance_from_summary()

## Answers each offer with the chooser (Callable: Array of cards -> card Dictionary, {} to stop)
## until the wave manager leaves REWARD_PICK. Returns the number of picks sent.
func _drive_picks(env: Env, chooser: Callable) -> int:
	var made := 0
	for frame in MAX_FRAMES:
		while env.offer_pending and env.wm.wave_state == Enums.WaveState.REWARD_PICK:
			var card: Dictionary = chooser.call(env.offer)
			env.offer_pending = false
			if card.is_empty():
				break
			EventBus.reward_pick_requested.emit(card["id"], card["kind"], card["next_level"])
			made += 1
		if env.wm.wave_state != Enums.WaveState.REWARD_PICK:
			break
		await get_tree().process_frame
	return made

## Sends one pick for the open offer and waits a frame for the screen to ask again.
func _drive_one_pick(env: Env) -> void:
	for i in MAX_FRAMES:
		if env.offer_pending:
			break
		await get_tree().process_frame
	var card := _first_card(env.offer)
	env.offer_pending = false
	EventBus.reward_pick_requested.emit(card["id"], card["kind"], card["next_level"])
	await get_tree().process_frame

func _first_card(cards: Array) -> Dictionary:
	return cards[0] if not cards.is_empty() else {}

func _active_or_first(cards: Array) -> Dictionary:
	for card in cards:
		if card["kind"] == &"ACTIVE":
			return card
	return _first_card(cards)

func _ids(cards: Array) -> Array[StringName]:
	var out: Array[StringName] = []
	for card in cards:
		out.append(card["id"])
	return out

func test_three_actives_from_real_xp() -> void:
	print("\n[TEST] three actives picked from real XP")
	var env := _build()
	await get_tree().process_frame
	var waves := 0
	var wave_ended_in_prep := true
	while waves < MAX_WAVES and env.service.state.active.count(&"") > 0:
		waves += 1
		_earn_picks(env, 3)
		var earned: int = env.tracker.pending_picks
		assert_true(earned >= 3, "tc_actives: wave %d earned %d picks from enemy deaths" % [waves, earned])
		_advance_from_summary(env)
		assert_true(env.wm.wave_state == Enums.WaveState.REWARD_PICK, "tc_actives: wave %d enters REWARD_PICK" % waves)
		var made := await _drive_picks(env, _active_or_first)
		assert_true(made == earned, "tc_actives: wave %d made %d picks for %d earned" % [waves, made, earned])
		wave_ended_in_prep = wave_ended_in_prep and env.wm.wave_state == Enums.WaveState.PREP
		await get_tree().process_frame

	var active_ids: Array[StringName] = []
	for id in env.service.state.active:
		if id != &"":
			active_ids.append(id)
	assert_true(active_ids.size() == GameConfig.skill_slots_active, "tc_actives: %d active ids in the slots (%s)" % [active_ids.size(), active_ids])
	assert_true(wave_ended_in_prep, "tc_actives: every wave leaves REWARD_PICK for PREP")
	assert_true(env.wm.wave_state == Enums.WaveState.PREP, "tc_actives: final state is PREP")
	assert_true(not TimeManager.has_pause_reason(TimeManager.REASON_REWARD_PICK), "tc_actives: REWARD_PICK pause released")

	var catalog_ids: Array[StringName] = []
	for data in env.skill_runner.catalog:
		catalog_ids.append(data.id)
	for id in active_ids:
		assert_true(catalog_ids.has(id), "tc_actives: picked active '%s' is in the SkillRunner catalog" % id)
	for slot in GameConfig.skill_slots_active:
		assert_true(env.skill_runner.state.active[slot] == env.service.state.active[slot],
			"tc_actives: SkillRunner slot %d holds the same skill as the service (%s)" % [slot, env.skill_runner.state.active[slot]])
	_teardown(env)

func test_sequential_offers() -> void:
	print("\n[TEST] offers are built one at a time")
	var env := _build()
	await get_tree().process_frame
	_earn_picks(env, 3)
	var earned: int = env.tracker.pending_picks
	_advance_from_summary(env)
	var made := await _drive_picks(env, _first_card)
	await get_tree().process_frame

	assert_true(made == earned and made >= 3, "tc_sequential: %d picks made for %d earned" % [made, earned])
	assert_true(env.log == "OPS".repeat(earned), "tc_sequential: log is offer, pick, slots per turn (%s)" % env.log)
	var expected_picks_used: Array[int] = []
	for k in earned:
		expected_picks_used.append(k)
	assert_true(env.offered_picks_used == expected_picks_used, "tc_sequential: offer k+1 arrives after picks_used == k+1 (%s)" % [env.offered_picks_used])
	assert_true(env.service.state.picks_used == earned, "tc_sequential: picks_used ends at %d" % earned)
	_teardown(env)

func test_exit_after_last_pick() -> void:
	print("\n[TEST] REWARD_PICK ends exactly after the last pick")
	for standalone in [false, true]:
		var label := "standalone tracker" if standalone else "wave manager's own tracker"
		var env := _build({"standalone_tracker": standalone})
		await get_tree().process_frame
		var owner_ok: bool = env.tracker == env.standalone_tracker if standalone else env.tracker.get_parent() == env.wm
		assert_true(owner_ok, "tc_exit (%s): wave manager uses the expected tracker" % label)
		_earn_picks(env, 3)
		var earned: int = env.tracker.pending_picks
		_advance_from_summary(env)
		assert_true(env.wm.wave_state == Enums.WaveState.REWARD_PICK, "tc_exit (%s): enters REWARD_PICK" % label)

		var stayed := true
		for k in earned:
			await _drive_one_pick(env)
			var expected := Enums.WaveState.REWARD_PICK if k < earned - 1 else Enums.WaveState.PREP
			stayed = stayed and env.wm.wave_state == expected
			assert_true(env.tracker.pending_picks == earned - k - 1, "tc_exit (%s): pending is %d after pick %d" % [label, earned - k - 1, k + 1])
		assert_true(stayed, "tc_exit (%s): still in REWARD_PICK before the last pick, PREP right after it" % label)
		assert_true(not TimeManager.has_pause_reason(TimeManager.REASON_REWARD_PICK), "tc_exit (%s): pause released" % label)
		var offers_before := env.log.count("O")
		for i in 5:
			await get_tree().process_frame
		assert_true(env.log.count("O") == offers_before, "tc_exit (%s): no offer after the last pick" % label)
		_teardown(env)

func test_zero_pending_skips() -> void:
	print("\n[TEST] no pending picks skips REWARD_PICK")
	var env := _build()
	await get_tree().process_frame
	var wave_before: int = env.wm.current_wave
	assert_true(env.tracker.pending_picks == 0, "tc_zero: no pending picks to start with")
	_advance_from_summary(env)
	assert_true(env.wm.wave_state == Enums.WaveState.PREP, "tc_zero: goes straight to PREP")
	assert_true(not env.states.has(&"REWARD_PICK"), "tc_zero: REWARD_PICK never announced")
	assert_true(env.wm.current_wave == wave_before + 1, "tc_zero: next wave reached")
	assert_true(not TimeManager.has_pause_reason(TimeManager.REASON_REWARD_PICK), "tc_zero: no REWARD_PICK pause")
	assert_true(env.log == "", "tc_zero: no offer asked")
	_teardown(env)

func _first_offer_ids(env: Env) -> Array[StringName]:
	return _ids(env.service.offer_next())

## The offer the generator makes for a seed on a fresh run state.
func _expected_ids(env: Env, run_seed: int) -> Array[StringName]:
	var rng := RewardOfferGenerator.make_rng(run_seed, 0)
	var cards := RewardOfferGenerator.generate(RunSkillState.new(), env.service.get_catalog(), rng, env.service.pool.cards_per_pick)
	return _ids(cards)

func test_seed_from_run_state() -> void:
	print("\n[TEST] offer seed comes from RunState")
	var first := _build({"seed": 12345, "wm_seed": 999, "screen": false})
	var first_ids := _first_offer_ids(first)
	assert_true(not first_ids.is_empty(), "tc_seed: the first offer has cards")
	assert_true(first_ids == _expected_ids(first, 12345), "tc_seed: RunState seed wins over the wave manager seed")
	_teardown(first)

	var again := _build({"seed": 12345, "wm_seed": 1, "screen": false})
	assert_true(_first_offer_ids(again) == first_ids, "tc_seed: same RunState seed gives the same first offer")
	_teardown(again)

	var distinct := {}
	for run_seed in range(1, SEEDS_TO_COMPARE + 1):
		var env := _build({"seed": run_seed, "screen": false})
		distinct[_first_offer_ids(env)] = true
		_teardown(env)
	assert_true(distinct.size() > 1, "tc_seed: %d seeds give %d different first offers" % [SEEDS_TO_COMPARE, distinct.size()])

	var no_run_state := _build({"run_state": false, "wm_seed": 777, "screen": false})
	assert_true(_first_offer_ids(no_run_state) == _expected_ids(no_run_state, 777), "tc_seed: without RunState the wave manager seed is used")
	_teardown(no_run_state)

	var neither := _build({"run_state": false, "screen": false})
	neither.wm.remove_from_group(&"wave_manager")
	assert_true(_first_offer_ids(neither) == _expected_ids(neither, 0), "tc_seed: without both the seed is 0")
	_teardown(neither)
	await get_tree().process_frame

func test_empty_pool_mid_pick() -> void:
	print("\n[TEST] pool runs out while picks remain")
	var only := SkillData.new()
	only.id = &"flow_test_active"
	only.kind = SkillData.Kind.ACTIVE
	only.max_level_override = 1
	var tiny := RewardPool.new()
	tiny.skills = [only]
	var env := _build({"pool": tiny})
	await get_tree().process_frame
	_earn_picks(env, 3)
	var earned: int = env.tracker.pending_picks
	_advance_from_summary(env)
	assert_true(env.wm.wave_state == Enums.WaveState.REWARD_PICK, "tc_empty: enters REWARD_PICK while one card is left")
	var made := await _drive_picks(env, _first_card)
	for i in 3:
		await get_tree().process_frame

	assert_true(made == 1, "tc_empty: one real pick made (%d)" % made)
	assert_true(env.wm.wave_state == Enums.WaveState.PREP, "tc_empty: REWARD_PICK still exits")
	assert_true(env.tracker.pending_picks == 0, "tc_empty: pending picks drained")
	assert_true(env.skips == earned - 1, "tc_empty: remaining %d turns auto-skipped (%d)" % [earned - 1, env.skips])
	assert_true(env.empty_offers == earned - 1, "tc_empty: screen told about each empty offer (%d)" % env.empty_offers)
	assert_true(env.service.state.picks_used == earned, "tc_empty: every turn counted")
	assert_true(not TimeManager.has_pause_reason(TimeManager.REASON_REWARD_PICK), "tc_empty: pause released")
	_teardown(env)

## Records the grant signals so a case can count them.
func _watch_grants(removed: Array, granted: Array) -> Array[Callable]:
	var on_removed := func(card_id: StringName, slot_kind: StringName) -> void: removed.append([card_id, slot_kind])
	var on_granted := func(card_id: StringName, slot_kind: StringName, level: int, slot: int) -> void:
		granted.append([card_id, slot_kind, level, slot])
	EventBus.skill_removed.connect(on_removed)
	EventBus.skill_granted.connect(on_granted)
	return [on_removed, on_granted]

func _unwatch_grants(handlers: Array[Callable]) -> void:
	EventBus.skill_removed.disconnect(handlers[0])
	EventBus.skill_granted.disconnect(handlers[1])

func test_cheat_grant_slots() -> void:
	print("\n[TEST] grant a card without a pick")
	var env := _build({"screen": false})
	var service := env.service
	var runner := env.skill_runner
	var removed: Array = []
	var granted: Array = []
	var handlers := _watch_grants(removed, granted)
	var pending_before: int = env.tracker.pending_picks

	EventBus.skill_grant_requested.emit(&"blade_tempest", 1)
	assert_true(service.state.active[1] == &"blade_tempest" and service.state.get_level(&"blade_tempest") == 1,
		"tc_grant: card outside the pool goes into the chosen empty slot")
	assert_true(runner.state.active[1] == &"blade_tempest" and runner.get_level(1) == 1,
		"tc_grant: SkillRunner mirrors the slot and level")
	assert_true(removed.is_empty() and granted.size() == 1 and granted[0] == [&"blade_tempest", &"ACTIVE", 1, 1],
		"tc_grant: one skill_granted, no skill_removed")
	assert_true(service.state.picks_used == 0 and env.tracker.pending_picks == pending_before and env.skips == 0 and env.picked_ids.is_empty(),
		"tc_grant: no pick used and no reward_picked sent")

	EventBus.skill_grant_requested.emit(&"whirlwind", 1)
	assert_true(service.state.active[1] == &"whirlwind" and service.state.get_level(&"blade_tempest") == 0
		and not service.state.levels.has(&"blade_tempest"),
		"tc_grant: replacing a slot drops the old skill and its level")
	assert_true(removed.size() == 1 and removed[0] == [&"blade_tempest", &"ACTIVE"],
		"tc_grant: skill_removed once for the replaced skill")
	assert_true(runner.state.active[1] == &"whirlwind" and runner.state.get_level(&"blade_tempest") == 0,
		"tc_grant: SkillRunner drops the replaced skill")

	removed.clear()
	EventBus.skill_grant_requested.emit(&"whirlwind", 2)
	assert_true(service.state.active[1] == &"" and service.state.active[2] == &"whirlwind"
		and service.state.get_level(&"whirlwind") == 2 and removed.is_empty(),
		"tc_grant: same skill moves to the other slot, +1 level, nothing removed")
	assert_true(runner.state.active[1] == &"" and runner.state.active[2] == &"whirlwind" and runner.get_level(2) == 2,
		"tc_grant: SkillRunner moves it too")

	EventBus.skill_grant_requested.emit(&"whirlwind", 2)
	EventBus.skill_grant_requested.emit(&"whirlwind", 2)
	var max_level := load("res://data/skills/whirlwind.tres").get_max_level() as int
	assert_true(service.state.get_level(&"whirlwind") == max_level and runner.get_level(2) == max_level,
		"tc_grant: a maxed card stays at max")

	granted.clear()
	EventBus.skill_grant_requested.emit(&"mastery", 0)
	EventBus.skill_grant_requested.emit(&"mastery", 2)
	assert_true(service.state.get_level(&"mastery") == 2 and granted.size() == 2 and granted[1][3] == -1,
		"tc_grant: stat card adds one stack each time and takes no slot")
	assert_true(not service.state.active.has(&"mastery") and not service.state.passive.has(&"mastery"),
		"tc_grant: stat card is in no slot")
	assert_true(service.grant(load("res://data/skills/whirlwind.tres"), 9).is_empty(),
		"tc_grant: slot out of range is refused")
	assert_true(service.state.picks_used == 0 and env.tracker.pending_picks == pending_before,
		"tc_grant: picks untouched after every grant")

	_unwatch_grants(handlers)
	_teardown(env)

func test_cheat_grant_keeps_open_offer() -> void:
	print("\n[TEST] grant while REWARD_PICK is open")
	var env := _build()
	await get_tree().process_frame
	_earn_picks(env, 2)
	var pending: int = env.tracker.pending_picks
	_advance_from_summary(env)
	for i in MAX_FRAMES:
		if env.offer_pending:
			break
		await get_tree().process_frame
	assert_true(env.wm.wave_state == Enums.WaveState.REWARD_PICK and env.offer_pending, "tc_grant_open: offer is open")
	var offers_before := env.log.count("O")
	var held_before: Array[StringName] = _ids(env.offer)
	var target: StringName = &"blade_tempest"
	EventBus.skill_grant_requested.emit(target, 0)
	await get_tree().process_frame
	assert_true(env.wm.wave_state == Enums.WaveState.REWARD_PICK, "tc_grant_open: screen stays open")
	assert_true(env.tracker.pending_picks == pending and env.service.state.picks_used == 0 and env.picked_ids.is_empty(),
		"tc_grant_open: no pick used")
	assert_true(env.log.count("O") == offers_before + 1, "tc_grant_open: offer sent again")
	assert_true(env.service.state.active[0] == target, "tc_grant_open: skill is in the slot")
	assert_true(held_before.size() == env.offer.size(), "tc_grant_open: offer still has %d cards" % held_before.size())
	_teardown(env)

func test_cheat_grant_empties_pool() -> void:
	print("
[TEST] grant takes the last card of the open offer")
	var only := SkillData.new()
	only.id = &"flow_test_active"
	only.kind = SkillData.Kind.ACTIVE
	only.max_level_override = 1
	var tiny := RewardPool.new()
	tiny.skills = [only]
	var env := _build({"pool": tiny})
	await get_tree().process_frame
	_earn_picks(env, 2)
	var pending: int = env.tracker.pending_picks
	_advance_from_summary(env)
	for i in MAX_FRAMES:
		if env.offer_pending:
			break
		await get_tree().process_frame
	assert_true(env.offer_pending and env.offer.size() == 1, "tc_grant_empty: the one card is on offer")
	var empty_before: int = env.empty_offers
	var picked_before := env.log.count("P")
	env.service.grant(only, 0)
	await get_tree().process_frame
	assert_true(env.empty_offers == empty_before + 1, "tc_grant_empty: reward_offered([]) sent")
	assert_true(env.log.count("P") == picked_before and env.skips == 0, "tc_grant_empty: no reward_picked, no skip")
	assert_true(env.service.state.picks_used == 0 and env.tracker.pending_picks == pending,
		"tc_grant_empty: picks_used and pending picks unchanged")
	_teardown(env)

## Whirlwind and Sword Wave at max level in slots 2 and 1 (slot 0 empty), both ready to merge.
func _grant_merge_ingredients(env: Env) -> void:
	var sword_wave: SkillData = load("res://data/skills/sword_wave.tres")
	var whirlwind: SkillData = load("res://data/skills/whirlwind.tres")
	for i in sword_wave.get_max_level():
		env.service.grant(sword_wave, 1)
	for i in whirlwind.get_max_level():
		env.service.grant(whirlwind, 2)

func _wait_for_offer(env: Env) -> void:
	for i in MAX_FRAMES:
		if env.offer_pending:
			break
		await get_tree().process_frame

func tc_merge_pick_flow() -> void:
	print("\n[TEST] picking the merge card")
	var env := _build()
	await get_tree().process_frame
	_grant_merge_ingredients(env)
	env.skill_runner._cooldowns[&"whirlwind"] = 4.0
	var events: Array[String] = []
	var on_removed := func(card_id: StringName, _slot_kind: StringName) -> void: events.append("R:%s" % card_id)
	var on_granted := func(card_id: StringName, _slot_kind: StringName, level: int, slot: int) -> void:
		events.append("G:%s:%d:%d" % [card_id, level, slot])
	var on_picked := func(card_id: StringName, slot_kind: StringName, level: int) -> void:
		events.append("P:%s:%s:%d" % [card_id, slot_kind, level])
	EventBus.skill_removed.connect(on_removed)
	EventBus.skill_granted.connect(on_granted)
	EventBus.reward_picked.connect(on_picked)
	_earn_picks(env, 1)
	_advance_from_summary(env)
	await _wait_for_offer(env)
	var picks_before: int = env.service.state.picks_used
	assert_true(not env.offer.is_empty() and env.offer[0]["kind"] == &"MERGE" and env.offer[0]["id"] == &"blade_tempest",
		"tc_merge_pick_flow: the offer opens with the merge card")

	EventBus.reward_pick_requested.emit(&"blade_tempest", &"MERGE", 1)
	assert_true(events == ["R:whirlwind", "R:sword_wave", "G:blade_tempest:1:1", "P:blade_tempest:ACTIVE:1"],
		"tc_merge_pick_flow: signal order is removed x2, granted, picked: %s" % [events])
	var state: RunSkillState = env.service.state
	assert_true(state.active == [&"", &"blade_tempest", &""], "tc_merge_pick_flow: service slots: %s" % [state.active])
	assert_true(not state.levels.has(&"whirlwind") and not state.levels.has(&"sword_wave") and state.get_level(&"blade_tempest") == 1,
		"tc_merge_pick_flow: ingredient levels gone, result at level 1")
	var runner: SkillRunner = env.skill_runner
	assert_true(runner.state.active == [&"", &"blade_tempest", &""], "tc_merge_pick_flow: SkillRunner slots match: %s" % [runner.state.active])
	assert_true(runner.get_level(1) == 1 and runner.get_cooldown_left(1) == 0.0, "tc_merge_pick_flow: result is level 1 and ready")
	assert_true(not runner._cooldowns.has(&"whirlwind") and not runner._cooldowns.has(&"sword_wave") and not runner.is_channeling(),
		"tc_merge_pick_flow: ingredient cooldowns cleared, nothing channeling")
	assert_true(state.picks_used == picks_before + 1, "tc_merge_pick_flow: the merge used exactly one pick")
	var slot_name := ""
	var slot_node := env.world.find_child("ActiveSlots", true, false)
	if slot_node != null and slot_node.get_child_count() > 1:
		var name_label := slot_node.get_child(1).find_child("Name", true, false) as Label
		slot_name = name_label.text if name_label != null else ""
	assert_true(slot_name == tr(&"skill.blade_tempest.name"), "tc_merge_pick_flow: the REWARD_PICK slot row names the merged skill: %s" % slot_name)
	for i in MAX_FRAMES:
		if env.wm.wave_state != Enums.WaveState.REWARD_PICK:
			break
		await get_tree().process_frame
	assert_true(env.tracker.pending_picks == 0 and env.wm.wave_state == Enums.WaveState.PREP,
		"tc_merge_pick_flow: pending picks 0 and the wave manager is in PREP")
	assert_true(env.picked_ids.count(&"blade_tempest") == 1, "tc_merge_pick_flow: one reward_picked for the merge")
	EventBus.skill_removed.disconnect(on_removed)
	EventBus.skill_granted.disconnect(on_granted)
	EventBus.reward_picked.disconnect(on_picked)
	_teardown(env)

func tc_merge_skip_keeps_recipe() -> void:
	print("\n[TEST] skipping keeps the merge card for the next offer")
	var env := _build()
	await get_tree().process_frame
	_grant_merge_ingredients(env)
	var events: Array[String] = []
	var on_removed := func(card_id: StringName, _slot_kind: StringName) -> void: events.append("R:%s" % card_id)
	var on_granted := func(card_id: StringName, _slot_kind: StringName, _level: int, _slot: int) -> void: events.append("G:%s" % card_id)
	EventBus.skill_removed.connect(on_removed)
	EventBus.skill_granted.connect(on_granted)
	_earn_picks(env, 2)
	_advance_from_summary(env)
	await _wait_for_offer(env)
	var slots_before: Array[StringName] = env.service.state.active.duplicate()
	env.offer_pending = false
	EventBus.reward_skip_requested.emit()
	await _wait_for_offer(env)
	assert_true(events.is_empty() and env.service.state.active == slots_before, "tc_merge_skip: skipping changes no slot and removes nothing")
	assert_true(env.skips == 1 and not env.offer.is_empty() and env.offer[0]["kind"] == &"MERGE", "tc_merge_skip: the next offer still opens with the merge card")
	EventBus.skill_removed.disconnect(on_removed)
	EventBus.skill_granted.disconnect(on_granted)
	_teardown(env)

func tc_merge_anim_blocks_input() -> void:
	print("
[TEST] the merge effect locks the other cards and Skip")
	var env := _build()
	await get_tree().process_frame
	_grant_merge_ingredients(env)
	var requests: Array[String] = []
	var on_pick := func(card_id: StringName, _kind: StringName, _level: int) -> void: requests.append("pick:%s" % card_id)
	var on_skip := func() -> void: requests.append("skip")
	EventBus.reward_pick_requested.connect(on_pick)
	EventBus.reward_skip_requested.connect(on_skip)
	_earn_picks(env, 1)
	_advance_from_summary(env)
	await _wait_for_offer(env)
	var cards := env.world.find_child("Cards", true, false)
	var skip := env.world.find_child("SkipButton", true, false) as Button
	var merge_card := cards.get_child(0) as RewardCard
	assert_true(not env.offer.is_empty() and env.offer[0]["kind"] == &"MERGE" and not merge_card.disabled and not skip.disabled,
		"tc_merge_anim: the merge card is first and everything is enabled")
	merge_card.pressed.emit()
	var others_locked := true
	for i in range(1, cards.get_child_count()):
		var other := cards.get_child(i) as RewardCard
		others_locked = others_locked and (other.disabled or not other.visible)
	assert_true(others_locked and skip.disabled, "tc_merge_anim: pressing the merge card locks the other cards and Skip at once")
	assert_true(not merge_card.disabled, "tc_merge_anim: the pressed card stays enabled")
	await get_tree().create_timer(0.3, true, false, true).timeout
	assert_true(requests.is_empty() and env.picked_ids.is_empty() and env.wm.wave_state == Enums.WaveState.REWARD_PICK,
		"tc_merge_anim: no request and no pick while the effect runs")
	for i in 120:
		if not env.picked_ids.is_empty():
			break
		await get_tree().create_timer(0.1, true, false, true).timeout
	assert_true(requests == ["pick:blade_tempest"], "tc_merge_anim: exactly one pick request after the effect: %s" % [requests])
	assert_true(env.picked_ids.count(&"blade_tempest") == 1 and env.picked_ids.size() == 1, "tc_merge_anim: exactly one reward_picked")
	assert_true(env.service.state.active == [&"", &"blade_tempest", &""], "tc_merge_anim: the result sits in the lower ingredient slot: %s" % [env.service.state.active])
	EventBus.reward_pick_requested.disconnect(on_pick)
	EventBus.reward_skip_requested.disconnect(on_skip)
	_teardown(env)

func tc_merge_screen_closed_mid_effect() -> void:
	print("
[TEST] the screen closes while the merge effect runs")
	var env := _build()
	await get_tree().process_frame
	_grant_merge_ingredients(env)
	var requests: Array[String] = []
	var on_pick := func(card_id: StringName, _kind: StringName, _level: int) -> void: requests.append("pick:%s" % card_id)
	EventBus.reward_pick_requested.connect(on_pick)
	_earn_picks(env, 1)
	_advance_from_summary(env)
	await _wait_for_offer(env)
	var screen := env.world.find_child("RewardPick", true, false) as Control
	var cards := env.world.find_child("Cards", true, false)
	var skip := env.world.find_child("SkipButton", true, false) as Button
	(cards.get_child(0) as RewardCard).pressed.emit()
	await get_tree().create_timer(0.2, true, false, true).timeout
	EventBus.state_changed.emit(&"PREP", GameState.wave_state)
	assert_true(screen != null and not screen.visible, "tc_merge_closed: the screen is hidden")
	await get_tree().create_timer(5.0, true, false, true).timeout
	assert_true(requests.is_empty() and env.picked_ids.is_empty(), "tc_merge_closed: no pick request and no reward_picked after the late effect: %s" % [requests])
	env.offer_pending = false
	EventBus.state_changed.emit(&"REWARD_PICK", GameState.wave_state)
	await _wait_for_offer(env)
	var all_enabled := not skip.disabled
	for card: RewardCard in cards.get_children():
		all_enabled = all_enabled and (card.visible and not card.disabled or not card.visible)
	assert_true(env.offer_pending and screen.visible and all_enabled, "tc_merge_closed: the next REWARD_PICK shows cards and Skip enabled")
	EventBus.reward_pick_requested.disconnect(on_pick)
	_teardown(env)

## Last skill_cooldown_changed per slot id, as [left, total].
func _watch_cooldowns(last: Dictionary) -> Callable:
	var on_cooldown := func(slot_id: StringName, left: float, total: float) -> void: last[slot_id] = [left, total]
	EventBus.skill_cooldown_changed.connect(on_cooldown)
	return on_cooldown

func tc_shared_skill_state() -> void:
	print("
[TEST] one skill state for the whole run")
	var env := _build({"screen": false})
	var run_state := env.run_state
	assert_true(is_same(env.service.state, run_state.skill_state), "tc_shared: the reward service uses the state of RunState")
	assert_true(is_same(env.skill_runner.state, run_state.skill_state), "tc_shared: the skill runner uses the state of RunState")

	var offer := env.service.offer_next()
	var card := _active_or_first(offer)
	assert_true(env.service.pick(card["id"], card["kind"], card["next_level"]), "tc_shared_run: a card is picked")
	env.service.offer_next()
	assert_true(env.service.skip(), "tc_shared_run: the next offer is skipped")
	assert_true(run_state.active_slots.has(card["id"]) or run_state.passive_slots.has(card["id"]) or run_state.stat_stacks.has(card["id"]),
		"tc_shared_run: RunState reads the picked card")
	assert_true(run_state.reward_picks_used == 2, "tc_shared_run: RunState counts the pick and the skip")

	assert_true(not run_state.heal_station_built, "tc_shared_run: no heal station yet")
	EventBus.tower_built.emit(&"slot_test", env.service.heal_station_data.id)
	assert_true(run_state.heal_station_built, "tc_shared_run: building the heal station sets the flag in RunState")

	var state_before := run_state.skill_state
	run_state.init_from_config(RunConfig.create_default(0))
	assert_true(is_same(run_state.skill_state, state_before) and is_same(env.service.state, state_before),
		"tc_shared_reset: a new config keeps the same state object")
	assert_true(run_state.active_slots == [&"", &"", &""] and run_state.active_slots.size() == GameConfig.skill_slots_active,
		"tc_shared_reset: slots are empty: %s" % [run_state.active_slots])
	assert_true(run_state.reward_picks_used == 0 and not run_state.heal_station_built and run_state.stat_stacks.is_empty(),
		"tc_shared_reset: picks, flag and levels are cleared")
	_teardown(env)

func tc_shared_merge_cooldowns() -> void:
	print("
[TEST] merge with the shared state updates the cooldowns")
	var env := _build({"screen": false})
	_grant_merge_ingredients(env)
	var runner: SkillRunner = env.skill_runner
	runner._cooldowns[&"whirlwind"] = 4.0
	var last: Dictionary = {}
	var on_cooldown := _watch_cooldowns(last)
	env.service.offer_next()
	assert_true(env.service.pick(&"blade_tempest", &"MERGE", 1), "tc_shared_merge: the merge card is picked")
	assert_true(last.get(&"skill_2", [-1.0, -1.0])[1] > 0.0, "tc_shared_merge: the lower ingredient slot shows the merged skill")
	assert_true(last.get(&"skill_3") == [0.0, 0.0], "tc_shared_merge: the higher slot shows no cooldown: %s" % [last.get(&"skill_3")])
	assert_true(not runner._cooldowns.has(&"whirlwind") and not runner._cooldowns.has(&"sword_wave"),
		"tc_shared_merge: the ingredient cooldowns are gone")
	assert_true(runner.state.active == [&"", &"blade_tempest", &""], "tc_shared_merge: slots: %s" % [runner.state.active])
	EventBus.skill_cooldown_changed.disconnect(on_cooldown)
	_teardown(env)

func tc_shared_grant_cooldowns() -> void:
	print("
[TEST] grant with the shared state empties the old slot display")
	var env := _build({"screen": false})
	var whirlwind: SkillData = load("res://data/skills/whirlwind.tres")
	var last: Dictionary = {}
	var on_cooldown := _watch_cooldowns(last)
	env.service.grant(whirlwind, 0)
	assert_true(last.get(&"skill_1", [-1.0, -1.0])[1] > 0.0, "tc_shared_grant: the chosen slot shows the skill")
	env.service.grant(whirlwind, 2)
	assert_true(last.get(&"skill_1") == [0.0, 0.0], "tc_shared_grant: the slot the skill left shows no cooldown: %s" % [last.get(&"skill_1")])
	assert_true(last.get(&"skill_3", [-1.0, -1.0])[1] > 0.0, "tc_shared_grant: the new slot shows the skill")
	env.skill_runner._cooldowns[&"whirlwind"] = 4.0
	assert_true(env.skill_runner._cooldowns.has(&"whirlwind"), "tc_shared_grant: whirlwind is cooling down before it is pushed out")
	var blade: SkillData = load("res://data/skills/blade_tempest.tres")
	env.service.grant(blade, 2)
	assert_true(not env.skill_runner._cooldowns.has(&"whirlwind"), "tc_shared_grant: the pushed-out skill loses its cooldown")
	assert_true(last.get(&"skill_3", [-1.0, -1.0])[0] == 0.0 and last.get(&"skill_3", [-1.0, -1.0])[1] > 0.0,
		"tc_shared_grant: the slot shows the new skill ready, not the old cooldown: %s" % [last.get(&"skill_3")])
	EventBus.skill_cooldown_changed.disconnect(on_cooldown)
	_teardown(env)

func tc_no_run_state_keeps_local_states() -> void:
	print("
[TEST] without a RunState each node keeps its own state")
	var env := _build({"run_state": false, "screen": false})
	assert_true(not is_same(env.service.state, env.skill_runner.state), "tc_local: the two states are separate objects")
	env.service.grant(load("res://data/skills/whirlwind.tres"), 1)
	assert_true(env.service.state.active[1] == &"whirlwind" and env.skill_runner.state.active[1] == &"whirlwind"
		and env.skill_runner.get_level(1) == 1, "tc_local: a grant still reaches the runner through the signals")

func tc_merge_close_resets_cards() -> void:
	print("
[TEST] closing the screen mid-effect resets the merge card")
	var env := _build()
	await get_tree().process_frame
	_grant_merge_ingredients(env)
	_earn_picks(env, 1)
	_advance_from_summary(env)
	await _wait_for_offer(env)
	var cards := env.world.find_child("Cards", true, false)
	var card := cards.get_child(0) as RewardCard
	card.pressed.emit()
	await get_tree().create_timer(0.8, true, false, true).timeout
	EventBus.state_changed.emit(&"PREP", GameState.wave_state)
	var result := card.find_child("MergeResult", true, false) as CanvasItem
	var ingredient := card.find_child("IngredientA", true, false) as CanvasItem
	var fx := card.find_child("FxLayer", true, false) as Control
	assert_true(fx.get_child_count() == 0, "tc_merge_close_reset: no dot left")
	assert_true(result.modulate == Color.WHITE and ingredient.modulate == Color.WHITE,
		"tc_merge_close_reset: result and ingredient are plain white")
	card.mouse_entered.emit()
	assert_true(not card._merging, "tc_merge_close_reset: the card is no longer merging")
	_teardown(env)

func tc_offer_fewer_cards_resets_hidden() -> void:
	print("
[TEST] an offer with fewer cards resets the hidden cards")
	var env := _build()
	await get_tree().process_frame
	_grant_merge_ingredients(env)
	_earn_picks(env, 1)
	_advance_from_summary(env)
	await _wait_for_offer(env)
	var cards := env.world.find_child("Cards", true, false)
	var merge_card := cards.get_child(0) as RewardCard
	merge_card.pressed.emit()
	await get_tree().create_timer(0.8, true, false, true).timeout
	EventBus.reward_offered.emit([], 0)
	var fx := merge_card.find_child("FxLayer", true, false) as Control
	assert_true(not merge_card.visible and fx.get_child_count() == 0 and not merge_card._merging,
		"tc_offer_fewer: the hidden merge card has its effect reset")
	_teardown(env)
