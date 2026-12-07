extends Node
## Plays the reward cards at the bottom of the screen with the real RewardService and a gold manager.
## 1: add 500 gold. 2: raise the commander level by 10 (odds and reroll price). 3: pause or resume, as
## Pause and the boss intro do (the cards turn read-only). Hover a card to raise it, click it to take
## it, use the buttons to reroll or fold the cards. Take three active cards to see the swap choice.

var _paused := false
var _gold: GoldManager
var _tracker: XpTracker


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_gold = GoldManager.new()
	add_child(_gold)
	_tracker = XpTracker.new()
	add_child(_tracker)
	EventBus.reward_pick_requested.connect(func(id: StringName, kind: StringName, level: int) -> void:
		print("reward_pick_requested ", id, " ", kind, " ", level))
	EventBus.reward_picked.connect(func(id: StringName, kind: StringName, level: int) -> void:
		print("reward_picked ", id, " ", kind, " ", level))
	EventBus.run_started.emit()


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	match key.keycode:
		KEY_1:
			_gold.add(500)
			print("gold: ", _gold.gold)
		KEY_2:
			_tracker.commander_level += 10
			EventBus.level_up.emit(_tracker.commander_level, 0)
			print("level: ", _tracker.commander_level)
		KEY_3:
			_paused = not _paused
			if _paused:
				TimeManager.request_pause(TimeManager.REASON_USER)
			else:
				TimeManager.release_pause(TimeManager.REASON_USER)
			print("paused: ", _paused)
