extends CanvasLayer
## Draws only from EventBus signals; never reads gameplay nodes.

const PhoneControls := preload("res://ui/mobile/phone_controls.gd")

func _ready() -> void:
	# F1 must still work while the run is paused, for screenshots.
	process_mode = Node.PROCESS_MODE_ALWAYS
	var cast_bar := preload("res://ui/hud/parts/cast_bar.gd").new() as Control
	cast_bar.name = "CastBar"
	$Root.add_child(cast_bar)
	if PhoneInput.enabled:
		var controls := PhoneControls.new()
		controls.name = "PhoneControls"
		$Root.add_child(controls)
		$Root.move_child(controls, %WeaponSwapCell.get_index() + 1)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"toggle_hud"):
		visible = not visible
		get_viewport().set_input_as_handled()
