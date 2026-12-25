extends "res://tests/cheat_main.gd"
## Boss test scene: one button per boss, and one that pulls the fight into the Hazard Trial. Open
## boss_test.tscn and press F6.
## A boss comes out next to the commander without escorts, with the numbers of its own wave and
## through the wave manager's real boss flow, so its intro, bar, phases and death are the game's.
## Map 1 bosses fight on the arena, map 2 bosses in the cave: a button of the other map reloads the
## scene on that map first. The Hazard room only opens when its button is pressed.
## The commander, the Fortress and the towers take no damage. PageUp opens the cheat panel, which
## can switch that off and gives skills and levels. Nothing is saved, as in cheat_main.tscn.

## [button text, boss id, wave it fights with]. The wave picks the variant of Bulwark and Centipede.
const ARENA_BOSSES: Array = [
	["Bulwark: Chùy (wave 5)", &"bulwark", 5],
	["Bulwark: Khiên (wave 15)", &"bulwark", 15],
	["Bulwark: Đồ tể (wave 25)", &"bulwark", 25],
	["Rết: Nọc xanh (wave 10)", &"skeletal_centipede", 10],
	["Rết: Nọc tím (wave 20)", &"skeletal_centipede", 20],
	["Rết: Nọc lửa (wave 30)", &"skeletal_centipede", 30],
	["Necromancer (boss ẩn)", &"necromancer", 30],
]
const CAVE_BOSSES: Array = [
	["Cai Ngục (wave 5)", &"cave_jailer", 5],
	["Băng Thạch (wave 10)", &"ice_golem", 10],
	["Khiên Mộ (wave 15)", &"cave_shield", 15],
	["Tinh Thạch (wave 20)", &"cave_crystal", 20],
	["Chủ Tế (wave 25)", &"cave_priest", 25],
	["Chủ Vực (wave 30)", &"cave_abyss", 30],
]
const CAVE_GAME := "res://levels/cave/cave_game.gd"
const HIDDEN_BOSS := &"necromancer"

## Metres between the commander and the spot where a boss comes out.
@export var boss_distance: float = 12.0

## Kept across the reload that changes the map.
static var on_cave := false
static var _waiting: Array = []

var _buttons: Array[Button] = []
var _hazard_button := Button.new()
var _status := Label.new()


func _enter_tree() -> void:
	if on_cave:
		load(CAVE_GAME).dress_run(self)
	super()


func _run_config() -> RunConfig:
	RunLoader.mode_id = GameModeData.CAVE if on_cave else GameModeData.CAMPAIGN
	var config := RunLoader.build_config(RunLoader.saved_meta_levels())
	config.mode = GameModeData.load_mode(RunLoader.mode_id)
	RunLoader.snapshot_skill_collection(config)
	return config


func _ready() -> void:
	super()
	_build_panel()


func _start_run() -> void:
	super()
	var waves := _waves()
	# The commander, the Fortress and the towers take no damage; the panel keeps it on for new ones.
	$CheatPanel.set_invincible(true)
	# Only the buttons start a wave.
	waves.clock_held = true
	waves.wave_clock_enabled = false
	# The wave 30 bosses must not win the run.
	waves._victory_handled = true
	waves.hidden_wave = WaveManager.HiddenWave.DONE
	if not _waiting.is_empty():
		var entry := _waiting
		_waiting = []
		# The commander and the navigation map come in during the first frames.
		for i in 10:
			await get_tree().physics_frame
		call_boss(entry)


## Takes away the boss on the field and brings out the one of entry, on its own map.
func call_boss(entry: Array) -> void:
	if not can_call_boss():
		return
	if on_cave != CAVE_BOSSES.has(entry):
		on_cave = not on_cave
		_waiting = entry
		get_tree().reload_current_scene()
		return
	var id: StringName = entry[1]
	var wave: int = entry[2]
	var waves := _waves()
	var fortress := get_tree().get_first_node_in_group(&"fortress") as Node3D
	if waves.is_hidden_wave_active():
		EventBus.hidden_wave_ended.emit()
	waves.hidden_wave = WaveManager.HiddenWave.DONE
	waves.current_wave = wave
	var run_state := _run_state()
	run_state.waves_cleared = wave - 1
	run_state.victory_reached = false
	# With a spot set the boss wave has no escorts and its boss fights at once.
	waves.hazard_practice_spawn = _boss_spot(fortress)
	waves.start_prep()
	if id == HIDDEN_BOSS:
		# As after the fake victory: the wave is over and its boss is still to come.
		waves._latest_started_wave = wave
		waves.waves_cleared = wave
		waves.hidden_wave = WaveManager.HiddenWave.FAKE_VICTORY
		waves._on_hidden_victory_closed()
		return
	waves.start_guided_wave()
	# The roll of this wave must not open the room by itself.
	waves.hazard_trial.event_wave = 0
	EventBus.hazard_event_rolled.emit(wave, false)


## Pulls the commander and the boss on the field into the Hazard room, whatever the roll said.
func start_hazard() -> void:
	_waves().hazard_trial.force_entry()


func can_call_boss() -> bool:
	var waves := _waves()
	return waves != null and not _run_state().is_run_ended() and _commander() != null \
			and waves.wave_state != Enums.WaveState.BOSS_INTRO \
			and waves.hidden_wave != WaveManager.HiddenWave.GLITCH \
			and not waves.hazard_trial.is_active() and not waves.hazard_trial._entry_pending


## The walkable spot boss_distance from the commander, on the side the enemies come from.
func _boss_spot(fortress: Node3D) -> Vector3:
	var commander := _commander()
	var spot := commander.global_position + fortress.global_basis.x.normalized() * boss_distance
	var map := commander.get_world_3d().navigation_map
	if NavigationServer3D.map_get_iteration_id(map) != 0:
		spot = NavigationServer3D.map_get_closest_point(map, spot)
	spot.y = 0.0
	return spot


## Runs on a timer that also ticks while the boss intro pauses the game.
func _refresh() -> void:
	var waves := _waves()
	if waves == null:
		return
	var locked := not can_call_boss()
	for button in _buttons:
		button.disabled = locked
	var refusal := waves.hazard_trial.forced_entry_refusal()
	_hazard_button.disabled = refusal != &""
	if waves.hazard_trial.is_active():
		_status.text = "Đang trong Hazard Trial"
	elif refusal == HazardTrial.REASON_USED:
		_status.text = "Boss này đã vào Hazard rồi: gọi lại boss để vào tiếp"
	elif waves.is_hidden_wave_active():
		_status.text = "Necromancer không có Hazard Trial"
	elif refusal != &"":
		_status.text = "Hazard Trial: gọi boss ra trước"
	else:
		_status.text = "Hazard Trial: sẵn sàng"


func _build_panel() -> void:
	var layer := CanvasLayer.new()
	layer.name = "BossTest"
	layer.layer = 99
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(layer)
	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	panel.offset_left = 12.0
	layer.add_child(panel)
	var box := VBoxContainer.new()
	panel.add_child(box)
	_add_title(box, "MAP 1")
	for entry: Array in ARENA_BOSSES:
		_buttons.append(_add_button(box, Button.new(), entry[0], call_boss.bind(entry)))
	_add_title(box, "MAP 2")
	for entry: Array in CAVE_BOSSES:
		_buttons.append(_add_button(box, Button.new(), entry[0], call_boss.bind(entry)))
	_add_title(box, "HAZARD")
	_add_button(box, _hazard_button, "Kích hoạt Hazard Trial", start_hazard)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.custom_minimum_size.x = 230.0
	_status.add_theme_font_size_override(&"font_size", 13)
	box.add_child(_status)
	var timer := Timer.new()
	timer.wait_time = 0.1
	timer.autostart = true
	timer.timeout.connect(_refresh)
	layer.add_child(timer)


func _add_title(box: VBoxContainer, text: String) -> void:
	var label := Label.new()
	label.text = text
	box.add_child(label)


func _add_button(box: VBoxContainer, button: Button, text: String, pressed: Callable) -> Button:
	button.text = text
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.add_theme_font_size_override(&"font_size", 15)
	# Space is the dodge, and GameState drops focus during a run.
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(pressed)
	box.add_child(button)
	return button


func _waves() -> WaveManager:
	return get_tree().get_first_node_in_group(&"wave_manager") as WaveManager


func _commander() -> Node3D:
	return get_tree().get_first_node_in_group(&"commander") as Node3D
