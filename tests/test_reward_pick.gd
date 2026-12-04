extends Node
## Plays the XP tracker around the reward cards at the bottom of the screen; RewardService is the
## real one. 1: one more pending pick (press several times to queue them). 2: fill some skill slots.
## 3: pause or resume, as Pause and the boss intro do (the cards turn read-only). 4: build a heal
## station (unlocks its card). Hover a card to raise it and click it to pick.

var _pending := 0
var _paused := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	EventBus.reward_pick_requested.connect(func(id: StringName, kind: StringName, level: int) -> void:
		print("reward_pick_requested ", id, " ", kind, " ", level))
	EventBus.reward_picked.connect(_on_reward_picked)
	EventBus.run_started.emit()


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	match key.keycode:
		KEY_1:
			_pending += 1
			print("pending picks: ", _pending)
			EventBus.xp_changed.emit(0.0, 2, 10.0, _pending)
		KEY_2:
			EventBus.skill_slots_changed.emit([&"whirlwind", &"", &""], [&"sharpness", &"vitality", &""],
				{&"whirlwind": 2, &"sharpness": 1, &"vitality": 3})
		KEY_3:
			_paused = not _paused
			if _paused:
				TimeManager.request_pause(TimeManager.REASON_USER)
			else:
				TimeManager.release_pause(TimeManager.REASON_USER)
			print("paused: ", _paused)
		KEY_4:
			EventBus.tower_built.emit(&"W1", &"heal_station")
			print("heal station built")


## Same order as the real run: the XP tracker counts the pick, then the slots are updated.
func _on_reward_picked(card_id: StringName, slot_kind: StringName, new_level: int) -> void:
	print("reward_picked ", card_id, " ", slot_kind, " ", new_level)
	_pending = maxi(0, _pending - 1)
	EventBus.xp_changed.emit(0.0, 2, 10.0, _pending)
