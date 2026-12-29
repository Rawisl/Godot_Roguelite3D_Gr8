class_name BossWheelService
extends Node
## The skill wheel after a boss, with the skill cards the deck of the run lacks (BossWheelConfig). Once the boss was paid and its
## fall was seen, the game freezes, the card is drawn, paid and saved, and the HUD is asked to turn the wheel
## (EventBus.boss_wheel_opened). The skill goes free into a slot of the run: an empty one, or that of the held skill the
## player gave up for it. When the HUD is done (boss_wheel_closed) it is put there and the game goes on. The
## won card never joins the cards of the run: no reward set brings it, also not after the skill was given up.
## The tutorial run and the training room have no wheel: nothing they do reaches the account.

@export var config: BossWheelConfig = preload("res://data/config/boss_wheel_config.tres")
## Real seconds, held by a pause, between the reward of the boss and the wheel.
@export var delay := 1.6

## The wave of the boss whose wheel still has to open; 0 for none.
var _wave := 0
var _wait := 0.0
## What the open wheel gives (BossWheel.award); empty while none is open.
var _result: Dictionary = {}
## The cards won in this run: they do not come on a later wheel.
var _won: Array[StringName] = []


func _ready() -> void:
	add_to_group(&"boss_wheel_service")
	EventBus.boss_reward_paid.connect(_on_boss_reward_paid)
	EventBus.boss_wheel_closed.connect(_on_wheel_closed)
	EventBus.run_started.connect(_on_run_started)
	EventBus.run_ended.connect(_drop_waiting.unbind(2))


## Freed while the wheel is up, as when the run is left: nothing stays frozen.
func _exit_tree() -> void:
	if is_open():
		TimeManager.release_pause(TimeManager.REASON_BOSS_WHEEL)


func is_open() -> bool:
	return not _result.is_empty()


func is_waiting() -> bool:
	return _wave > 0


func _process(delta: float) -> void:
	if _wave <= 0:
		return
	_wait -= delta / maxf(Engine.time_scale, 0.001)
	if _wait <= 0.0 and _can_open():
		open(_wave)


## Draws the card for the boss of this wave, pays it and shows the wheel. The save is written before the wheel
## turns, so a game closed in the middle keeps the card.
func open(wave: int) -> void:
	_wave = 0
	if is_open():
		return
	var cards := _cards()
	var run_state := _run_state()
	var meta := SaveManager.get_section(SaveManager.META)
	var card_id := BossWheel.draw(cards, run_state.run_seed if run_state != null else 0, wave, config.chances_at(wave),
			SkillCollection.owned_cards(meta), config.unowned_chance)
	if card_id == &"":
		return
	_result = BossWheel.award(meta, card_id)
	_result["shown"] = config.shown_at(wave)
	# A blocked save keeps the card in memory; it was told to the player when it was blocked.
	if SaveManager.can_write:
		SaveManager.save_now()
	var rewards := _reward_service()
	_result["has_skill"] = rewards != null and rewards.state.active.has(SkillCard.skill_of(card_id))
	_result["slot"] = rewards.open_slot_for(card_id) if rewards != null else -1
	_result["held"] = _held_cards(rewards) if _result["slot"] == -1 and not _result["has_skill"] else []
	TimeManager.request_pause(TimeManager.REASON_BOSS_WHEEL)
	EventBus.boss_wheel_opened.emit(cards, _result)


## The last boss gives a wheel too when the hidden one is still to come: its skill can be used there. The hidden boss
## ends the run, so it gives none.
func _on_boss_reward_paid(wave: int) -> void:
	var run_state := _run_state()
	if run_state == null or run_state.is_tutorial or run_state.is_training:
		return
	if wave == GameConfig.victory_wave and not _is_hidden_boss_ahead():
		return
	if _cards().is_empty():
		return
	_wave = wave
	_wait = delay


func _is_hidden_boss_ahead() -> bool:
	var waves := get_tree().get_first_node_in_group(&"wave_manager")
	return waves != null and waves.has_method(&"is_hidden_wave_ahead") and waves.call(&"is_hidden_wave_ahead")


func _on_run_started() -> void:
	_won.clear()
	_drop_waiting()


func _drop_waiting() -> void:
	_wave = 0


## The cards on the wheel now: none of the deck of the run, and none won earlier in it.
func _cards() -> Array[StringName]:
	var rewards := _reward_service()
	if rewards == null:
		return []
	var left_out := rewards.state.pool.duplicate()
	left_out.append_array(_won)
	return config.cards_for(SkillCard.all_cards(rewards.get_catalog(), rewards.config), left_out)


## Not over a dialog, a lesson or cards risen for a quick buy, in the Hazard room, or while the commander is down: the reward cards the
## wheel leads to are away then.
func _can_open() -> bool:
	if TimeManager.is_paused or TimeManager.is_screen_over_run() or ScreenManager.has_dialog() \
			or GameState.wave_state == &"HAZARD_TRIAL":
		return false
	if BeginnerRun.is_explaining(get_tree()):
		return false
	# The sword the boss left comes first: it flies, or the commander is pulling it out.
	var swords := get_tree().get_first_node_in_group(&"sword_drops") as SwordDropManager
	if swords != null and swords.is_busy():
		return false
	var drawer := get_tree().get_first_node_in_group(&"reward_drawer") as RewardTray
	if drawer != null and drawer.is_quick_buying():
		return false
	var commander := get_tree().get_first_node_in_group(&"commander")
	return commander == null or commander.get(&"is_dead") != true


## The skill cards in the active slots, in their order.
func _held_cards(rewards: RewardService) -> Array[StringName]:
	var cards: Array[StringName] = []
	if rewards != null:
		for skill in rewards.state.active:
			cards.append(SkillCard.make_id(skill, rewards.state.get_tier(skill)))
	return cards


func _on_wheel_closed(slot: int) -> void:
	if not is_open():
		return
	var card_id: StringName = _result["card"]
	_result = {}
	_won.append(card_id)
	var rewards := _reward_service()
	if rewards != null and slot >= 0:
		rewards.take_won(card_id, slot)
	TimeManager.release_pause(TimeManager.REASON_BOSS_WHEEL)


func _run_state() -> RunState:
	return get_tree().get_first_node_in_group(&"run_state") as RunState


func _reward_service() -> RewardService:
	return get_tree().get_first_node_in_group(&"reward_service") as RewardService
