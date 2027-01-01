extends CanvasLayer
## Draws only from EventBus signals; never reads gameplay nodes.

const PhoneControls := preload("res://ui/mobile/phone_controls.gd")

func _ready() -> void:
	# F10 must still work while the run is paused, for screenshots.
	process_mode = Node.PROCESS_MODE_ALWAYS
	# First under Root, so the bars stay behind the rest of the HUD.
	var tower_bars := TowerBarLayer.new()
	tower_bars.name = "TowerBarLayer"
	$Root.add_child(tower_bars)
	$Root.move_child(tower_bars, 0)
	# Right of the Start Wave button: out of the play area, clear of the wave deck and the toasts.
	var weather_chip := WeatherChip.new()
	weather_chip.name = "WeatherChip"
	weather_chip.anchor_left = 0.5
	weather_chip.anchor_right = 0.5
	$Root.add_child(weather_chip)
	weather_chip.offset_left = 222.0
	weather_chip.offset_top = 62.0
	if PhoneInput.enabled:
		var controls := PhoneControls.new()
		controls.name = "PhoneControls"
		$Root.add_child(controls)
		$Root.move_child(controls, %BattleCryCell.get_index() + 1)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"toggle_hud"):
		visible = not visible
		get_viewport().set_input_as_handled()
