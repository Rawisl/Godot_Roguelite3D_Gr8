extends "res://tests/cheat_main.gd"
## Run scene for quick playtests of the campaign: the cheat panel (PageUp) as in cheat_main.tscn, in
## the campaign mode with the account's skill cards, plus a small panel for the end of the campaign:
## win the run at once, add chests or drop them next to the commander.
## Open it with F6. Nothing is written to the save, as in cheat_main.tscn.

## Chests the buttons add or drop.
@export var chest_batch := 5

var _info := Label.new()


## The campaign by its rules, the meta levels and the pool of the account, no guided run.
func _run_config() -> RunConfig:
	var config := RunLoader.build_config(RunLoader.saved_meta_levels())
	config.mode = GameModeData.load_mode(GameModeData.CAMPAIGN)
	config.start_mult *= config.mode.prestige_mult
	RunLoader.snapshot_skill_collection(config)
	return config


func _ready() -> void:
	super._ready()
	_build_campaign_panel()


func _process(_delta: float) -> void:
	var run_state := _run_state()
	var lines: Array[String] = []
	if run_state != null:
		lines.append(tr(&"debug.cheat.campaign_chests") + ": " + str(run_state.run_chests))
	_info.text = "\n".join(lines)


func _build_campaign_panel() -> void:
	var layer := CanvasLayer.new()
	layer.name = "CampaignCheat"
	layer.layer = 100
	add_child(layer)
	var box := VBoxContainer.new()
	box.anchor_left = 1.0
	box.anchor_right = 1.0
	box.offset_left = -360.0
	box.offset_right = -10.0
	box.offset_top = 340.0
	# Grows to the left when a label is wider than the box, so nothing runs off the screen.
	box.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	box.add_theme_constant_override(&"separation", 4)
	layer.add_child(box)
	for entry: Array in [
		[&"debug.cheat.campaign_win", _win_run],
		[&"debug.cheat.campaign_add_chests", _add_chests],
		[&"debug.cheat.campaign_drop_chests", _drop_chests],
	]:
		var button := Button.new()
		button.text = tr(entry[0])
		button.focus_mode = Control.FOCUS_NONE
		button.add_theme_font_size_override(&"font_size", 18)
		button.clip_text = true
		button.pressed.connect(entry[1])
		box.add_child(button)
	_info.add_theme_color_override(&"font_outline_color", Color.BLACK)
	_info.add_theme_constant_override(&"outline_size", 4)
	_info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_info.add_theme_font_size_override(&"font_size", 18)
	box.add_child(_info)


func _wave_manager() -> WaveManager:
	return get_tree().get_first_node_in_group(&"wave_manager") as WaveManager


## The campaign is won on the spot, as after the last boss, without the winning film.
func _win_run() -> void:
	var wm := _wave_manager()
	if wm != null:
		wm.debug_win_run()


func _add_chests() -> void:
	var run_state := _run_state()
	if run_state != null:
		run_state.add_chest(&"ash", chest_batch)


func _drop_chests() -> void:
	var commander := get_tree().get_first_node_in_group(&"commander") as Node3D
	if commander != null:
		EventBus.boss_chests_dropped.emit(commander.global_position + Vector3(3.0, 0.0, 0.0), &"ash", chest_batch)
