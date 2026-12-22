extends CanvasLayer
## Draws only from EventBus signals; never reads gameplay nodes.

const PhoneControls := preload("res://ui/mobile/phone_controls.gd")

func _ready() -> void:
	# F1 must still work while the run is paused, for screenshots.
	process_mode = Node.PROCESS_MODE_ALWAYS
	var cast_bar := preload("res://ui/hud/parts/cast_bar.gd").new() as Control
	cast_bar.name = "CastBar"
	$Root.add_child(cast_bar)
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
	EventBus.survival_started.connect(_set_wave_widgets.bind(false))
	EventBus.survival_finished.connect(_set_wave_widgets.bind(true).unbind(1))
	var survival_bar := SurvivalBar.new()
	survival_bar.name = "SurvivalBar"
	$Root.add_child(survival_bar)
	# The chests of the run, after the gold and Mithril.
	var chest_counter := ChestCounter.new()
	chest_counter.name = "ChestCounter"
	%ResourceRow.add_child(chest_counter)
	if PhoneInput.enabled:
		var controls := PhoneControls.new()
		controls.name = "PhoneControls"
		$Root.add_child(controls)
		$Root.move_child(controls, %BattleCryCell.get_index() + 1)

## The wave counter, the wave deck with its clock and the start wave button: hidden while the survival
## challenge runs, because the waves are over.
func _set_wave_widgets(shown: bool) -> void:
	for widget_name: String in ["WaveCounter", "WaveDeckSlot", "StartWaveButton"]:
		var widget := get_node_or_null("Root/" + widget_name) as CanvasItem
		if widget != null:
			widget.visible = shown


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"toggle_hud"):
		visible = not visible
		get_viewport().set_input_as_handled()
