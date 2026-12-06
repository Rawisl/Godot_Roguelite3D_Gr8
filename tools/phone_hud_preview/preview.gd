extends Node
## Entry point for the standalone HUD trial. Normal runs never instantiate this node.

func _ready() -> void:
	# The full Web warm-up loads every enemy, tower and effect before revealing wave one.
	ScreenManager.warm_shaders_on_first_run = false
	_open_arena.call_deferred()

func _open_arena() -> void:
	var tree := get_tree()
	if not "--try-controls" in OS.get_cmdline_user_args():
		tree.change_scene_to_file("res://ui/screens/boot.tscn")
		return
	reparent(tree.root)
	EventBus.run_started.connect(_equip, CONNECT_DEFERRED | CONNECT_ONE_SHOT)
	GameState.current = GameState.AppState.RUN
	tree.change_scene_to_file("res://main.tscn")

func _equip() -> void:
	var tree := get_tree()
	var rewards := tree.get_first_node_in_group(&"reward_service") as RewardService
	var run := tree.get_first_node_in_group(&"run_state") as RunState
	var skills := [&"sword_wave", &"firebomb", &"whirlwind"]
	for i in skills.size():
		rewards.grant(rewards.find_card_data(skills[i]), i)
	run.grant_weapon(&"frost")
	queue_free()
