class_name BossWheelService
extends Node
## The skill wheel after a boss (BossWheelConfig says which bosses have one). Once the boss was paid and its
## fall was seen, the game freezes, the card is drawn, paid and saved, and the HUD is asked to turn the wheel
## (EventBus.boss_wheel_opened). When the HUD is done (boss_wheel_closed) the card joins the cards of the run,
## a new reward set comes with it on the table at its usual price, and the game goes on.
## The tutorial run and the training room have no wheel: nothing they do reaches the account.

@export var config: BossWheelConfig = preload("res://data/config/boss_wheel_config.tres")
## Real seconds, held by a pause, between the reward of the boss and the wheel.
@export var delay := 1.6

## The row (BossWheelConfig.row_of) whose wheel still has to open; 0 for none.
var _row := 0
## The last row that gave its wheel in this run: each gives one.
var _given := 0
var _wait := 0.0
## What the open wheel gives (BossWheel.award); empty while none is open.
var _result: Dictionary = {}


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
	return _row > 0


func _process(delta: float) -> void:
	if _row <= 0:
		return
	_wait -= delta / maxf(Engine.time_scale, 0.001)
	if _wait <= 0.0 and _can_open():
		open(_row)


## Draws the card of this row's wheel, pays it and shows the wheel. The save is written before the wheel
## turns, so a game closed in the middle keeps the card.
func open(row: int) -> void:
	_row = 0
	var cards := config.cards_for(row)
	if cards.is_empty() or is_open():
		return
	var run_state := _run_state()
	var card_id := BossWheel.draw(cards, run_state.run_seed if run_state != null else 0, row)
	_result = BossWheel.award(SaveManager.get_section(SaveManager.META), card_id, config.shards)
	# A blocked save keeps the card in memory; it was told to the player when it was blocked.
	if SaveManager.can_write:
		SaveManager.save_now()
	var rewards := _reward_service()
	_result["can_buy"] = rewards != null and rewards.can_feature(card_id)
	TimeManager.request_pause(TimeManager.REASON_BOSS_WHEEL)
	EventBus.boss_wheel_opened.emit(cards, _result)


func _on_boss_reward_paid(wave: int) -> void:
	var run_state := _run_state()
	if run_state != null and (run_state.is_tutorial or run_state.is_training):
		return
	var row := config.row_of(wave)
	if row <= _given:
		return
	_given = row
	_row = row
	_wait = delay


func _on_run_started() -> void:
	_drop_waiting()
	_given = 0


func _drop_waiting() -> void:
	_row = 0


## Not over a dialog or cards risen for a quick buy, in the Hazard room, or while the commander is down: the reward cards the wheel leads
## to are away then.
func _can_open() -> bool:
	if TimeManager.is_paused or ScreenManager.has_dialog() or GameState.wave_state == &"HAZARD_TRIAL":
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


func _on_wheel_closed() -> void:
	if not is_open():
		return
	var card_id: StringName = _result["card"]
	_result = {}
	var rewards := _reward_service()
	if rewards != null:
		rewards.state.add_to_pool(card_id)
		rewards.feature_card(card_id)
	TimeManager.release_pause(TimeManager.REASON_BOSS_WHEEL)


func _run_state() -> RunState:
	return get_tree().get_first_node_in_group(&"run_state") as RunState


func _reward_service() -> RewardService:
	return get_tree().get_first_node_in_group(&"reward_service") as RewardService
