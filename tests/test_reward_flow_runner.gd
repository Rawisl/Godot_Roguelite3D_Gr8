extends Node

## Automated test runner for the reward cards loop with real nodes: RunState, GoldManager, XpTracker,
## RewardService and SkillRunner. Covers paying for cards and
## rerolls from the first one, the reroll price by level, swapping a held skill out (the new skill starts ready, also while the old one's
## effect runs or it casts), the same swap with Ctrl+number, the tier the card brings, and a reload drawing the same cards.

const POOL_PATH := "res://data/config/reward_pool.tres"
const TRAY_SCENE: PackedScene = preload("res://ui/screens/reward_pick.tscn")

## Off when driven from the editor or godot-mcp, so results can still be read.
@export var quit_when_done := true

var passes: int = 0
var fails: int = 0
var failed_names: PackedStringArray = []

## Stands in for the commander: a level up raises its max HP the way the real one does.
class FakeCommander extends Node:
	var health := HealthComponent.new()

	func _ready() -> void:
		add_to_group(&"commander")
		add_child(health)
		health.restore_state(100.0, 100, 0.0)
		EventBus.level_up.connect(func(level: int, _picks: int) -> void: health.set_max_hp(100 + level * 10))

class Env extends RefCounted:
	var world: Node
	var run_state: RunState
	var gold: GoldManager
	var tracker: XpTracker
	var service: RewardService
	var runner: SkillRunner
	var offers := 0
	var picked: Array[StringName] = []
	var reroll_prices: Array[int] = []

	func on_offered(_cards: Array, _rerolls: int) -> void:
		offers += 1

	func on_picked(card_id: StringName, _kind: StringName, _level: int) -> void:
		picked.append(card_id)

	func on_price(price: int) -> void:
		reroll_prices.append(price)

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	print("\n=======================================================")
	print("       AUTOMATED REWARD FLOW RUNNER TEST               ")
	print("=======================================================")

	await test_first_set_and_paid_reroll()
	await test_first_pick_is_paid()
	await test_meta_head_start()
	await test_free_rerolls()
	await test_reroll_price_follows_level()
	await test_swap_takes_chosen_slot()
	await test_swap_while_effect_runs()
	await test_swap_while_casting()
	await test_cooldown_runs_with_effect()
	await test_tier_from_card()
	await test_tiers_for_every_kind()
	await test_held_skill_is_not_sold_again()
	await test_stat_card_stacks_three_times()
	await test_reload_draws_same_cards()
	await test_drawer_follows_the_set()
	await test_swap_by_keyboard()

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

func _build(seed_value: int = 11) -> Env:
	TimeManager.reset()
	var env := Env.new()
	env.world = Node.new()
	add_child(env.world)
	env.run_state = RunState.new()
	env.world.add_child(env.run_state)
	env.run_state.init_from_config(RunConfig.create_default(seed_value))
	env.gold = GoldManager.new()
	env.world.add_child(env.gold)
	env.tracker = XpTracker.new()
	env.world.add_child(env.tracker)
	env.service = RewardService.new()
	env.service.pool = load(POOL_PATH)
	env.world.add_child(env.service)
	env.runner = SkillRunner.new()
	env.world.add_child(env.runner)
	await get_tree().process_frame
	env.gold.gold = 0
	env.service.state.reset()
	EventBus.reward_offered.connect(env.on_offered)
	EventBus.reward_picked.connect(env.on_picked)
	EventBus.reward_reroll_price_changed.connect(env.on_price)
	env.service.refresh_offer()
	return env

func _teardown(env: Env) -> void:
	EventBus.reward_offered.disconnect(env.on_offered)
	EventBus.reward_picked.disconnect(env.on_picked)
	EventBus.reward_reroll_price_changed.disconnect(env.on_price)
	env.world.free()
	await get_tree().process_frame
	TimeManager.reset()

func _first_of_kind(env: Env, active: bool) -> Dictionary:
	for card in env.service.get_current_offer():
		if (card["kind"] == &"ACTIVE") == active:
			return card
	return {}

## Fills the three active slots through the cheat grant.
func _fill_actives(env: Env) -> void:
	var ids := [&"whirlwind", &"sword_wave", &"firebomb"]
	for i in ids.size():
		env.service.grant(env.service.find_card_data(ids[i]), i)

## Rerolls (free of charge in the test) until the set holds a new active card that needs a slot.
func _offer_with_swap(env: Env) -> Dictionary:
	for i in 60:
		for card in env.service.get_current_offer():
			if card.get("needs_slot", false) and card["kind"] == &"ACTIVE":
				return card
		env.service.state.rerolls_used += 1
		env.service.refresh_offer()
	return {}

func test_first_set_and_paid_reroll() -> void:
	print("\n--- First set and first reroll ---")
	var env := await _build()
	var offer := env.service.get_current_offer()
	assert_true(offer.size() == 3, "three cards are on the table at the start")
	assert_true(env.service.get_reroll_price() == 50, "the first reroll costs 50 at level 1")
	assert_true(env.reroll_prices.back() == 50, "the reroll price is sent")
	assert_true(not env.service.reroll(), "with no gold the reroll is refused")
	var offers_before := env.offers
	env.gold.gold = 60
	assert_true(env.service.reroll() and env.gold.gold == 10, "a reroll takes 50 gold")
	assert_true(env.service.state.rerolls_used == 1, "the reroll is counted")
	assert_true(env.offers == offers_before + 1, "a new set is sent")
	await _teardown(env)

func test_first_pick_is_paid() -> void:
	print("\n--- The first pick is paid ---")
	var env := await _build()
	var card := _first_of_kind(env, true)
	var price := int(card.get("price", 0))
	assert_true(price == RewardConfig.new().card_price(int(card.get("tier", 0)), SkillData.Kind.ACTIVE) and price > 0, "the first card costs the price of its tier")
	assert_true(not env.service.pick(card["id"]), "a card the gold cannot pay is refused")
	env.gold.gold = price + 7
	assert_true(env.service.pick(card["id"]), "with the gold the card is taken")
	assert_true(env.gold.gold == 7, "exactly the card price is paid")
	assert_true(env.service.state.picks_used == 1, "the pick is counted")
	assert_true(env.picked.back() == card["id"], "reward_picked goes out")
	assert_true(env.runner.state.active.has(card["id"]), "the skill runner has the skill in a slot")
	await _teardown(env)

func test_meta_head_start() -> void:
	print("\n--- Start level and free cards from the meta shop ---")
	var env := await _build()
	var config := RunConfig.create_default(11, MetaUpgrades.get_run_modifiers({"START_LEVEL": 2, "FREE_CARDS": 1}))
	env.run_state.init_from_config(config)
	env.gold.gold = 0
	var commander := FakeCommander.new()
	env.world.add_child(commander)
	EventBus.run_started.emit()
	await get_tree().process_frame
	assert_true(env.tracker.commander_level == 6, "the run starts at level 6")
	assert_true(commander.health.max_hp == 160 and commander.health.hp == 160, "the commander starts with full HP at that level")
	assert_true(env.service.state.free_picks_left == 1, "one free card waits")
	var card := _first_of_kind(env, true)
	var offer := env.service.get_current_offer()
	assert_true(offer.all(func(c: Dictionary) -> bool: return (int(c["price"]) == 0) == (int(c["tier"]) <= RewardConfig.Tier.B)),
		"only C and B cards are free")
	assert_true(env.service.pick(card["id"]), "a free card is taken with no gold")
	assert_true(env.service.state.free_picks_left == 0, "the free card is used up")
	assert_true(env.service.get_current_offer().all(func(c: Dictionary) -> bool: return int(c["price"]) > 0), "the next set is paid")
	await _teardown(env)

func test_free_rerolls() -> void:
	print("\n--- Free rerolls from the meta shop ---")
	var env := await _build()
	env.run_state.init_from_config(RunConfig.create_default(11, MetaUpgrades.get_run_modifiers({"FREE_REROLLS": 1})))
	EventBus.run_started.emit()
	await get_tree().process_frame
	# The start of the run gives its starting gold: taken away, so only a free reroll can go through.
	env.gold.gold = 0
	assert_true(env.service.state.free_rerolls_left() == 2, "the start of the run keeps the two free rerolls")
	assert_true(env.service.get_reroll_price() == 0 and env.reroll_prices.back() == 0, "the first reroll is shown free")
	assert_true(env.service.reroll() and env.gold.gold == 0, "it is made with no gold")
	env.service.state.from_dict(env.service.state.to_dict())
	assert_true(env.service.state.free_rerolls_left() == 1, "one is left after the state is saved and loaded")
	assert_true(env.service.reroll() and env.gold.gold == 0, "the second is free too")
	assert_true(env.service.state.free_rerolls_left() == 0 and env.reroll_prices.back() == 50, "the third shows its price")
	assert_true(not env.service.reroll(), "and is refused with no gold")
	env.gold.gold = 60
	assert_true(env.service.reroll() and env.gold.gold == 10, "it takes the gold")
	await _teardown(env)

func test_reroll_price_follows_level() -> void:
	print("\n--- Reroll price by level ---")
	var env := await _build()
	env.service.pick(_first_of_kind(env, true)["id"])
	var cases := {19: 50, 20: 100, 40: 150, 60: 200}
	for level: int in cases:
		env.tracker.commander_level = level
		assert_true(env.service.get_reroll_price() == cases[level], "level %d: reroll %d" % [level, cases[level]])
	env.tracker.commander_level = 20
	EventBus.level_up.emit(20, 0)
	assert_true(env.reroll_prices.back() == 100, "a level up sends the new reroll price")
	await _teardown(env)

func test_swap_takes_chosen_slot() -> void:
	print("\n--- Swap ---")
	var env := await _build()
	_fill_actives(env)
	env.service.state.picks_used = 1
	env.runner._cooldowns[&"sword_wave"] = 999.0
	var card := _offer_with_swap(env)
	assert_true(not card.is_empty(), "a new active card that needs a slot shows up")
	if card.is_empty():
		await _teardown(env)
		return
	env.gold.gold = 5000
	assert_true(not env.service.pick(card["id"]), "without a chosen slot the swap is refused")
	assert_true(env.gold.gold == 5000, "nothing is paid for a refused swap")
	assert_true(env.service.pick(card["id"], 1), "the swap into slot 2 works")
	assert_true(env.service.state.active[1] == card["id"], "the new skill sits in slot 2")
	assert_true(not env.service.state.levels.has(&"sword_wave"), "the pushed out skill loses its level")
	assert_true(env.service.state.get_level(card["id"]) == 1, "the new skill starts at level 1")
	assert_true(env.runner.get_cooldown_left(1) == 0.0, "the swapped in skill is ready at once, whatever the old one had left")
	_fill_actives(env)
	var second := _offer_with_swap(env)
	if not second.is_empty():
		env.runner._cooldowns[&"firebomb"] = 0.0
		env.service.pick(second["id"], 2)
		assert_true(env.runner.get_cooldown_left(2) == 0.0, "a skill swapped in over a ready one is ready too")
	await _teardown(env)

func test_swap_while_effect_runs() -> void:
	print("\n--- Swap during an effect ---")
	var env := await _build()
	_fill_actives(env)
	env.service.state.picks_used = 1
	var effect := Node.new()
	env.world.add_child(effect)
	env.runner._effects[&"whirlwind"] = effect
	env.runner._cooldowns[&"whirlwind"] = 9.0
	assert_true(env.runner.is_effect_running(0), "slot 1 has an effect on the field")
	var card := _offer_with_swap(env)
	env.gold.gold = 5000
	assert_true(not card.is_empty(), "a new active card needs a slot")
	if not card.is_empty():
		assert_true(env.service.pick(card["id"], 0), "a slot whose effect runs can be swapped out")
		assert_true(env.runner.get_skill_id(0) != &"whirlwind" and env.runner.get_cooldown_left(0) == 0.0, "the new skill is in the slot, ready")
		assert_true(is_instance_valid(effect) and not effect.is_queued_for_deletion(), "the old effect plays on")
		assert_true(not env.runner.is_effect_running(0), "the new skill has no effect of its own yet")
	await _teardown(env)

func test_swap_while_casting() -> void:
	print("\n--- Swap during a cast ---")
	var env := await _build()
	_fill_actives(env)
	env.service.state.picks_used = 1
	var caster := Node3D.new()
	env.world.add_child(caster)
	env.runner.caster = caster
	env.runner.set_skill_slot(&"vortex_pull", 0, 1)
	assert_true(env.runner.activate(0) != null and env.runner.is_effect_running(0), "the gathering skill is cast")
	var effect: Node = env.runner._effects[&"vortex_pull"]
	var card := _offer_with_swap(env)
	env.gold.gold = 5000
	assert_true(not card.is_empty(), "a new active card needs a slot")
	if not card.is_empty():
		assert_true(env.service.pick(card["id"], 0), "a skill still casting can be swapped out")
		assert_true(is_instance_valid(effect) and not effect.is_queued_for_deletion(), "its cast goes on")
		EventBus.skill_cast_interrupted.emit(&"vortex_pull")
		assert_true(effect.is_queued_for_deletion(), "a cut cast still takes the old effect away")
	await _teardown(env)

func test_cooldown_runs_with_effect() -> void:
	print("\n--- Cooldown counts while the effect runs ---")
	var env := await _build()
	_fill_actives(env)
	env.runner._cooldowns[&"whirlwind"] = 5.0
	var effect := Node.new()
	env.world.add_child(effect)
	env.runner._effects[&"whirlwind"] = effect
	env.runner.tick(2.0)
	assert_true(is_equal_approx(env.runner.get_cooldown_left(0), 3.0), "the cooldown counts while the effect runs")
	effect.free()
	env.runner.tick(2.0)
	assert_true(is_equal_approx(env.runner.get_cooldown_left(0), 1.0), "and goes on after it is gone")
	await _teardown(env)

func test_tier_from_card() -> void:
	print("\n--- Tier from the card ---")
	var env := await _build()
	var card := _first_of_kind(env, true)
	env.service.get_current_offer()[0]["tier"] = RewardConfig.new().tier_of(card["id"]) + 1
	card = env.service.get_current_offer()[0]
	env.gold.gold = 5000
	env.service.pick(card["id"])
	assert_true(env.service.state.get_tier(card["id"], -1) == int(card["tier"]), "the skill keeps the tier of its card")
	assert_true(env.runner.is_high_tier(card["id"]), "the skill runner casts it at the high tier")
	await _teardown(env)

## Passive and stat cards keep their tier too, and the HUD hears the tiers just before the slots.
func test_tiers_for_every_kind() -> void:
	print("\n--- Tiers of passive and stat cards ---")
	var env := await _build()
	var config := env.service.config
	var events: Array = []
	var on_tiers := func(tiers: Dictionary) -> void: events.append(["tiers", tiers])
	var on_slots := func(_a: Array, _p: Array, _l: Dictionary) -> void: events.append(["slots"])
	EventBus.skill_tiers_changed.connect(on_tiers)
	EventBus.skill_slots_changed.connect(on_slots)
	var card := _first_of_kind(env, false)
	# The passive card's slot may hold an active card: draw until it does not.
	while card.is_empty():
		env.service.state.rerolls_used += 1
		env.service.refresh_offer()
		card = _first_of_kind(env, false)
	env.gold.gold = 5000
	env.service.pick(card["id"])
	assert_true(env.service.state.get_tier(card["id"], -1) == int(card["tier"]),
		"a %s card keeps the tier of its card" % String(card["kind"]).to_lower())
	env.service.grant(env.service.find_card_data(&"kill_streak"), 0)
	assert_true(env.service.state.get_tier(&"kill_streak", -1) == config.tier_of(&"kill_streak"),
		"a passive given from the cheat panel takes the tier of its card")
	var last_tiers: Dictionary = {}
	var order_ok := not events.is_empty()
	for i in events.size():
		if events[i][0] == "slots":
			order_ok = order_ok and i > 0 and events[i - 1][0] == "tiers"
		else:
			last_tiers = events[i][1]
	assert_true(order_ok, "the tiers go out just before every slots change")
	assert_true(last_tiers.get(&"kill_streak", -1) == config.tier_of(&"kill_streak"),
		"the tiers name each skill in a slot")
	EventBus.skill_tiers_changed.disconnect(on_tiers)
	EventBus.skill_slots_changed.disconnect(on_slots)
	await _teardown(env)

## A held skill is refused with nothing paid, even with its card forced onto the table at either tier.
func test_held_skill_is_not_sold_again() -> void:
	print("\n--- A held skill is not sold again ---")
	var env := await _build()
	env.service.grant(env.service.find_card_data(&"whirlwind"), 0)
	env.service.grant(env.service.find_card_data(&"kill_streak"), 0)
	env.gold.gold = 5000
	for id: StringName in [&"whirlwind", &"kill_streak"]:
		var data := env.service.find_card_data(id)
		var low := env.service.config.tier_of(id)
		for tier in [low, low + 1]:
			env.service._offer = [RewardOfferGenerator.make_card(env.service.state, data, tier, env.service.config)]
			assert_true(not env.service.pick(id, 1) and env.gold.gold == 5000, "%s is refused at tier %d and nothing is paid" % [id, tier])
		assert_true(env.service.state.get_level(id) == 1 and env.service.state.get_tier(id) == low, "%s keeps its level and tier" % id)
	await _teardown(env)

## Stat cards still stack: three times, then no more.
func test_stat_card_stacks_three_times() -> void:
	print("\n--- Stat cards stack ---")
	var env := await _build()
	var data := env.service.find_card_data(&"vitality")
	env.gold.gold = 5000
	for want in [1, 2, 3]:
		env.service._offer = [RewardOfferGenerator.make_card(env.service.state, data, 0, env.service.config)]
		assert_true(env.service.pick(data.id) and env.service.state.get_level(data.id) == want, "purchase %d of a stat card counts" % want)
	var left := env.gold.gold
	env.service._offer = [RewardOfferGenerator.make_card(env.service.state, data, 0, env.service.config)]
	assert_true(not env.service.pick(data.id) and env.gold.gold == left, "the fourth is refused and nothing is paid")
	await _teardown(env)

func test_reload_draws_same_cards() -> void:
	print("\n--- Reload ---")
	var env := await _build(23)
	env.gold.gold = 5000
	env.service.pick(_first_of_kind(env, true)["id"])
	env.service.state.rerolls_used = 4
	var before := _ids(env.service.refresh_offer())
	var saved := env.service.state.to_dict()
	env.service.state.reset()
	env.service.state.from_dict(saved)
	assert_true(_ids(env.service.refresh_offer()) == before, "the same cards come back after a reload")
	assert_true(env.service.state.rerolls_used == 4, "rerolls are saved")
	await _teardown(env)

## The drawer shows the service's set with prices and tiers, greys what the gold cannot pay, beats its
## red mark while a card can be paid, and a click on a card takes it through the service.
func test_drawer_follows_the_set() -> void:
	print("
--- Drawer ---")
	var env := await _build()
	var tray := TRAY_SCENE.instantiate() as RewardTray
	env.world.add_child(tray)
	await get_tree().process_frame
	env.service.refresh_offer()
	await get_tree().process_frame
	assert_true(tray.is_showing() and tray.tray.visible, "the drawer holds the set")
	var cards := tray.get_cards()
	var price := int(env.service.get_current_offer()[0]["price"])
	assert_true(price > 0 and (cards[0].get_node("Price/Row/Amount") as Label).text == str(price), "the first card shows its price")
	assert_true(cards[0].disabled and tray.roll.disabled, "with no gold the first cards and the reroll are greyed out")
	assert_true(not tray.available and not tray.all_available, "with no gold the first set leaves the tab dark")
	var copies := func() -> int: return cards.filter(func(card: RewardCard) -> bool: return (card.get_node("GreyCopy") as CanvasItem).visible).size()
	tray.expand()
	assert_true(copies.call() == cards.size(), "the grey cards copy the screen as soon as the drawer opens")
	tray.collapse()
	assert_true(copies.call() == cards.size(), "and while it slides shut")
	await get_tree().create_timer(0.4, true, false, true).timeout
	assert_true(copies.call() == 0, "but not once it is shut")
	env.gold.add(5000)
	await get_tree().process_frame
	assert_true(cards[0].visible and cards[2].visible, "the three cards are filled")
	var saved_offer: Array = tray._offer
	var saved_gold: int = tray._gold
	tray._offer = [{"price": 100}, {"price": 300}, {"price": 500}]
	tray._gold = 300
	tray._refresh_enabled()
	assert_true(tray.available and not tray.all_available, "gold for some cards lights the tab but shows no red mark")
	tray._gold = 500
	tray._refresh_enabled()
	assert_true(tray.all_available, "gold for all three cards shows the red mark")
	tray._gold = 50
	tray._refresh_enabled()
	assert_true(not tray.available and not tray.all_available, "no gold for any card: no glow, no mark")
	tray._offer = saved_offer
	tray._gold = saved_gold
	tray._refresh_enabled()
	assert_true(tray.alert_center.x > 166.0, "the red mark sits further right")
	var pulses: Array[float] = []
	for i in 12:
		pulses.append(tray.neon_pulse())
		await get_tree().create_timer(tray.neon_period / 12.0, true, false, true).timeout
	assert_true(pulses.max() - pulses.min() > 0.5, "the tab's outline and arrow glow swell and fade")
	var drawn := [0]
	tray.tab.draw.connect(func() -> void: drawn[0] += 1)
	tray.tab.queue_redraw()
	await get_tree().process_frame
	await get_tree().process_frame
	assert_true(drawn[0] > 0 and tray._tab_steps.x >= 0 and tray._tab_steps.y >= 0, "the tab shows a step of its glow and of its mark")
	tray.set_process(false)
	TimeManager.set_process(false)
	tray._tab_steps = tray._steps_now()
	drawn[0] = 0
	for i in 5:
		tray.beat_alert()
		await get_tree().process_frame
	assert_true(drawn[0] == 0, "and is not drawn again within a step")
	TimeManager.set_process(true)
	tray.set_process(true)
	var phase := tray._beat_phase()
	assert_true(phase >= 0.0 and phase < 1.0, "the mark's beat runs through 0..1 on real time")
	EventBus.settings_changed.emit(&"settings", &"reduced_motion", true)
	assert_true(tray.reduced_motion, "Reduced motion stops the beat")
	assert_true(is_equal_approx(tray.neon_pulse(), 0.5), "Reduced motion holds the glow still")
	EventBus.settings_changed.emit(&"settings", &"reduced_motion", false)
	assert_true(not tray.reduced_motion, "turning it off starts the beat again")
	var first: Dictionary = env.service.get_current_offer()[0]
	env.gold.gold = int(first["price"])
	await get_tree().process_frame
	cards[0].pressed.emit()
	await get_tree().process_frame
	assert_true(env.picked.has(first["id"]), "a click on a card takes it")
	# The picked card flies on real time before the new set takes its place.
	await get_tree().create_timer(tray.fly_time + 0.3, true, false, true).timeout
	await get_tree().process_frame
	var shown := (cards[0].get_node("%Name") as Label).text
	var new_first := env.service.get_current_offer()[0]
	assert_true((cards[0].get_parent() as Control).visible and shown == tr((new_first["data"] as SkillData).name_key)
		and int(new_first.get("price", 0)) > 0, "the new set is shown after the pick")
	assert_true(cards[0].disabled, "with no gold the new cards are greyed out")
	assert_true(tray.roll.disabled, "with no gold the paid reroll is greyed out")
	env.gold.add(5000)
	await get_tree().process_frame
	assert_true(not cards[0].disabled and not tray.roll.disabled, "with gold the cards and the reroll can be pressed")
	# Full slots: a new active card opens the swap choice above the HUD, and a click on a held skill swaps it.
	_fill_actives(env)
	var swap_card := _offer_with_swap(env)
	await get_tree().process_frame
	var index := env.service.get_current_offer().find(swap_card)
	if index >= 0:
		cards[index].pressed.emit()
		await get_tree().process_frame
		var canvas := tray.get_node("SwapChoice") as CanvasLayer
		assert_true(canvas.layer > 10 and canvas.visible and not TimeManager.is_paused, "the swap choice shows on a layer above the HUD, the game going on")
		assert_true(tray.get_swap_choices().size() == 3, "one choice per held active skill")
		assert_true(tray.get_swap_choices()[1].skill_name == tr(&"skill.sword_wave.name"), "each choice names its skill")
		await _until_choice(tray)
		tray.get_swap_choices()[1].pressed.emit()
		await _until_closed(tray)
		assert_true(env.service.state.active[1] == swap_card["id"], "a click on a choice swaps that slot")
	else:
		assert_true(false, "a card that needs a slot shows up in the drawer")
	await _teardown(env)

func _until_choice(tray: RewardTray) -> void:
	for i in 300:
		if tray._swap._swap.is_waiting():
			return
		await get_tree().process_frame


func _until_closed(tray: RewardTray) -> void:
	for i in 300:
		if not tray._swap.is_asking():
			break
		await get_tree().process_frame
	await get_tree().process_frame


## Presses a number key the way a player does; true when the drawer took it, so no skill is cast by it.
func _press_number(index: int, ctrl: bool) -> bool:
	var key := InputEventKey.new()
	key.physical_keycode = RewardTray.SHORTCUT_KEYS[index]
	key.ctrl_pressed = ctrl
	key.pressed = true
	get_viewport().push_input(key, true)
	return get_viewport().is_input_handled()

## Ctrl+number while the swap choice is up names the held skill to replace, not a card of the drawer.
func test_swap_by_keyboard() -> void:
	print("\n--- Swap with Ctrl+number ---")
	var env := await _build()
	var tray := TRAY_SCENE.instantiate() as RewardTray
	env.world.add_child(tray)
	await get_tree().process_frame
	_fill_actives(env)
	env.gold.add(5000)
	var card := _offer_with_swap(env)
	await get_tree().process_frame
	var index := env.service.get_current_offer().find(card)
	assert_true(index >= 0, "a card that needs a slot is in the drawer")
	if index < 0:
		await _teardown(env)
		return
	# The slot has another number than the card, so a key read as a card would show.
	var slot := (index + 1) % 3
	var held := env.service.state.active.duplicate()
	var effect := Node.new()
	env.world.add_child(effect)
	env.runner._effects[held[slot]] = effect
	var gold := env.gold.gold
	var screen := tray.get_node("SwapChoice") as SkillSwapScreen
	assert_true(_press_number(index, true) and screen.visible, "Ctrl+number on the card opens the swap choice")
	await _until_choice(tray)
	assert_true(not tray.get_swap_choices()[slot].disabled, "a skill whose effect runs can be chosen")
	assert_true(not _press_number(slot, false) and screen.visible, "a plain number is left to the skills and the choice stays")
	await get_tree().process_frame
	assert_true(env.service.state.active == held and env.gold.gold == gold and env.picked.is_empty(), "nothing is swapped or paid so far")
	assert_true(_press_number(slot, true), "Ctrl+number on the running skill takes its place")
	await _until_closed(tray)
	assert_true(not screen.visible, "and the choice is gone")
	var want := held.duplicate()
	want[slot] = card["id"]
	assert_true(env.service.state.active == want, "the new skill takes that slot and the other two stay")
	assert_true(env.picked == [card["id"]] and env.gold.gold == gold - int(card["price"]), "only the waiting card is taken and paid once")
	await _teardown(env)

func _ids(cards: Array) -> Array:
	var out := []
	for card in cards:
		out.append(card["id"])
	return out
