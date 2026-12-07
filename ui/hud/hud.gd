extends CanvasLayer
## Draws only from EventBus signals; never reads gameplay nodes.

func _ready() -> void:
	# F1 must still work while the run is paused, for screenshots.
	process_mode = Node.PROCESS_MODE_ALWAYS
	var cast_bar := preload("res://ui/hud/parts/cast_bar.gd").new() as Control
	cast_bar.name = "CastBar"
	$Root.add_child(cast_bar)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"toggle_hud"):
		visible = not visible
		get_viewport().set_input_as_handled()
