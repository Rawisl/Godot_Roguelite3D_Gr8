extends Node
## Entry point for the standalone HUD trial. Normal runs never instantiate this node.

func _ready() -> void:
	_open_arena.call_deferred()

func _open_arena() -> void:
	var tree := get_tree()
	if not "--try-controls" in OS.get_cmdline_user_args():
		tree.change_scene_to_file("res://ui/screens/boot.tscn")
		return
	reparent(tree.root)
	# A save that has not played the tutorial opens it, as the first Play does; the trial loadout
	# is only for the normal run.
	var scene := RunLoader.scene_path()
	if scene == RunLoader.RUN_SCENE:
		EventBus.run_started.connect(_equip, CONNECT_DEFERRED | CONNECT_ONE_SHOT)
	else:
		queue_free()
	GameState.current = GameState.AppState.RUN
	ScreenManager.show_loading()
	ScreenManager.change_scene(scene)

func _equip() -> void:
	var tree := get_tree()
	var rewards := tree.get_first_node_in_group(&"reward_service") as RewardService
	var run := tree.get_first_node_in_group(&"run_state") as RunState
	var skills := [&"sword_wave", &"firebomb", &"whirlwind"]
	for i in skills.size():
		rewards.grant(rewards.find_card_data(skills[i]), i)
	run.grant_weapon(&"frost")
	queue_free()
