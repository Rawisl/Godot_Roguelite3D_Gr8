extends Node

## Automated test runner for the reward cards loop with real nodes: RunState, GoldManager, XpTracker,
## RewardService and SkillRunner. Covers the free first pick and free reroll, paying for cards and
## rerolls, the reroll price by level, swapping a held skill out (cooldown max(A, B), locked while its
## effect runs), the tier the card brings, and a reload drawing the same cards.

const POOL_PATH := "res://data/config/reward_pool.tres"
const TRAY_SCENE: PackedScene = preload("res://ui/screens/reward_pick.tscn")

## Off when driven from the editor or godot-mcp, so results can still be read.
@export var quit_when_done := true

var passes: int = 0
var fails: int = 0
var failed_names: PackedStringArray = []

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

	await test_first_set_and_free_reroll()
	await test_first_pick_free_then_paid()
	await test_pick_loses_free_reroll()
	await test_reroll_price_follows_level()
	await test_swap_takes_chosen_slot()
	await test_swap_locked_while_effect_runs()
	await test_effect_holds_cooldown()
	await test_tier_from_card()
	await test_reload_draws_same_cards()
	await test_drawer_follows_the_set()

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

## Fills the three active slots through the cheat grant, each at level 1.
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

func test_first_set_and_free_reroll() -> void:
	print("\n--- First set and free reroll ---")
	var env := await _build()
	var offer := env.service.get_current_offer()
	assert_true(offer.size() == 3, "three cards are on the table at the start")
	assert_true(env.service.get_reroll_price() == 0, "the first reroll is free")
	assert_true(env.reroll_prices.back() == 0, "the free reroll price is sent")
	var offers_before := env.offers
	assert_true(env.service.reroll(), "the free reroll works with no gold")
	assert_true(env.service.state.rerolls_used == 1 and not env.service.state.free_reroll_left, "the free reroll is used")
	assert_true(env.offers == offers_before + 1, "a new set is sent")
	assert_true(env.service.get_reroll_price() == 50, "the next reroll costs 50 at level 1")
	assert_true(not env.service.reroll(), "with no gold the paid reroll is refused")
	env.gold.gold = 60
	assert_true(env.service.reroll() and env.gold.gold == 10, "a paid reroll takes 50 gold")
	await _teardown(env)

func test_first_pick_free_then_paid() -> void:
	print("\n--- First pick free, then paid ---")
	var env := await _build()
	var card := _first_of_kind(env, true)
	assert_true(int(card.get("price", -1)) == 0, "the first card costs nothing")
	assert_true(env.service.pick(card["id"]), "the first pick works with no gold")
	assert_true(env.service.state.picks_used == 1, "the pick is counted")
	assert_true(env.picked.back() == card["id"], "reward_picked goes out")
	assert_true(env.runner.state.active.has(card["id"]), "the skill runner has the skill in a slot")
	var next := _first_of_kind(env, true)
	var price := int(next.get("price", 0))
	assert_true(price == RewardConfig.new().card_price(int(next.get("tier", 0))) and price > 0, "the next card costs the price of its tier")
	assert_true(not env.service.pick(next["id"]), "a card the gold cannot pay is refused")
	env.gold.gold = price + 7
	assert_true(env.service.pick(next["id"]), "with the gold the card is taken")
	assert_true(env.gold.gold == 7, "exactly the card price is paid")
	await _teardown(env)

func test_pick_loses_free_reroll() -> void:
	print("\n--- A pick ends the free reroll ---")
	var env := await _build()
	env.service.pick(_first_of_kind(env, true)["id"])
	assert_true(not env.service.state.free_reroll_left, "the free reroll is gone after the first pick")
	assert_true(env.service.get_reroll_price() == 50, "the reroll now costs 50")
	await _teardown(env)

func test_reroll_price_follows_level() -> void:
	print("\n--- Reroll price by level ---")
	var env := await _build()
	env.service.pick(_first_of_kind(env, true)["id"])
	var cases := {9: 50, 10: 100, 20: 200, 40: 300, 50: 500}
	for level: int in cases:
		env.tracker.commander_level = level
		assert_true(env.service.get_reroll_price() == cases[level], "level %d: reroll %d" % [level, cases[level]])
	env.tracker.commander_level = 20
	EventBus.level_up.emit(20, 0)
	assert_true(env.reroll_prices.back() == 200, "a level up sends the new reroll price")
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
	assert_true(is_equal_approx(env.runner.get_cooldown_left(1), 999.0), "cooldown is the time left of the old skill when longer")
	_fill_actives(env)
	var second := _offer_with_swap(env)
	if not second.is_empty():
		var data := env.service.find_card_data(second["id"])
		env.runner._cooldowns[&"firebomb"] = 0.0
		env.service.pick(second["id"], 2)
		assert_true(is_equal_approx(env.runner.get_cooldown_left(2), data.get_value(&"cooldown", 1)), "cooldown is the full cooldown of the new skill when longer")
	await _teardown(env)

func test_swap_locked_while_effect_runs() -> void:
	print("\n--- Swap lock ---")
	var env := await _build()
	_fill_actives(env)
	env.service.state.picks_used = 1
	var effect := Node.new()
	env.world.add_child(effect)
	env.runner._effects[&"whirlwind"] = effect
	assert_true(env.runner.is_effect_running(0), "slot 1 has an effect on the field")
	assert_true(env.service.is_slot_locked(0) and not env.service.is_slot_locked(1), "only that slot is locked")
	var card := _offer_with_swap(env)
	env.gold.gold = 5000
	if not card.is_empty():
		assert_true(not env.service.pick(card["id"], 0), "a locked slot cannot be swapped out")
		effect.free()
		assert_true(not env.runner.is_effect_running(0), "the lock ends with the effect")
		assert_true(env.service.pick(card["id"], 0), "then the swap works")
	await _teardown(env)

func test_effect_holds_cooldown() -> void:
	print("\n--- Cooldown waits for the effect ---")
	var env := await _build()
	_fill_actives(env)
	env.runner._cooldowns[&"whirlwind"] = 5.0
	var effect := Node.new()
	env.world.add_child(effect)
	env.runner._effects[&"whirlwind"] = effect
	env.runner.tick(2.0)
	assert_true(is_equal_approx(env.runner.get_cooldown_left(0), 5.0), "no cooldown counts while the effect runs")
	effect.free()
	env.runner.tick(2.0)
	assert_true(is_equal_approx(env.runner.get_cooldown_left(0), 3.0), "it counts once the effect is gone")
	await _teardown(env)

func test_tier_from_card() -> void:
	print("\n--- Tier from the card ---")
	var env := await _build()
	var card := _first_of_kind(env, true)
	env.service.get_current_offer()[0]["tier"] = RewardConfig.new().tier_of(card["id"]) + 1
	card = env.service.get_current_offer()[0]
	env.service.pick(card["id"])
	assert_true(env.service.state.get_tier(card["id"], -1) == int(card["tier"]), "the skill keeps the tier of its card")
	assert_true(env.runner.is_high_tier(card["id"]), "the skill runner casts it at the high tier")
	await _teardown(env)

func test_reload_draws_same_cards() -> void:
	print("\n--- Reload ---")
	var env := await _build(23)
	env.service.pick(_first_of_kind(env, true)["id"])
	env.service.state.rerolls_used = 4
	var before := _ids(env.service.refresh_offer())
	var saved := env.service.state.to_dict()
	env.service.state.reset()
	env.service.state.from_dict(saved)
	assert_true(_ids(env.service.refresh_offer()) == before, "the same cards come back after a reload")
	assert_true(env.service.state.rerolls_used == 4 and not env.service.state.free_reroll_left, "rerolls and the free reroll are saved")
	await _teardown(env)

## The drawer shows the service's set with prices and badges, greys what the gold cannot pay, and
## a click on a card takes it through the service.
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
	assert_true(cards[0].visible and cards[2].visible, "the three cards are filled")
	assert_true((cards[0].get_node("Price") as Label).text == tr(&"reward.price.free"), "the first card reads free")
	assert_true(not cards[0].disabled, "a free card can be pressed")
	assert_true(not tray.roll.disabled, "the free reroll can be pressed with no gold")
	var first: Dictionary = env.service.get_current_offer()[0]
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
		var row := canvas.get_node("Catcher").get_child(0)
		assert_true(canvas.layer > 10 and (canvas.get_node("Catcher") as Control).visible, "the swap choice shows on a layer above the HUD")
		assert_true(row.get_child_count() == 3, "one choice per held active skill")
		var choice := row.get_child(1) as Button
		var name_label := choice.get_child(1) as Label
		assert_true(name_label.text == tr(&"skill.sword_wave.name"), "each choice names its skill over the icon")
		assert_true((choice.get_child(0) as TextureRect).self_modulate.v < 1.0, "the icon is darkened under the name")
		choice.pressed.emit()
		await get_tree().process_frame
		assert_true(env.service.state.active[1] == swap_card["id"], "a click on a choice swaps that slot")
	else:
		assert_true(false, "a card that needs a slot shows up in the drawer")
	await _teardown(env)

func _ids(cards: Array) -> Array:
	var out := []
	for card in cards:
		out.append(card["id"])
	return out
