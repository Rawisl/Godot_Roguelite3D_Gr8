extends Node
## The end of a run as it is played: the hidden boss with little HP left, in the real game.
## Open preview.tscn and press F6, walk up and kill it; the winning outro and the victory panel follow
## as in a run. R plays the outro again from where the fox stands, Esc closes. Nothing of the player's
## save or settings is read or written.

const OUTRO := preload("res://ui/screens/winning_outro.tscn")

## The number of runs played that the film shows.
@export var runs_played := 19
## HP the boss is left with, a few blows.
@export var boss_hp := 120
## Metres from the commander the boss comes out.
@export var boss_distance := 9.0

var _run: Node
var _outro: WinningOutro
var _hint: Label


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	GameState.settings_path = "user://_winning_outro_preview.cfg"
	GameConfig.online_enabled = false
	SaveManager.set_repository(LocalSaveRepository.new("user://_winning_outro_preview.json"))
	SaveManager.data = SaveManager.DEFAULT_DATA.duplicate(true)
	SaveManager.can_write = true
	SaveManager.get_section(SaveManager.PROFILE)["stats"]["total_runs"] = runs_played
	var layer := CanvasLayer.new()
	layer.layer = 100
	add_child(layer)
	_hint = Label.new()
	_hint.text = "Đánh Necromancer để vào outro.    Esc: thoát"
	# Under the HUD's own panel.
	_hint.position = Vector2(16.0, 240.0)
	_hint.add_theme_constant_override(&"outline_size", 6)
	_hint.add_theme_color_override(&"font_outline_color", Color.BLACK)
	layer.add_child(_hint)
	# The root is still adding this scene.
	await get_tree().process_frame
	_run = (load("res://main.tscn") as PackedScene).instantiate()
	get_tree().root.add_child(_run)
	get_tree().current_scene = _run
	GameState.current = GameState.AppState.RUN
	for frame in 30:
		await get_tree().process_frame
	# No mode of this map ends with the film any more; here it does.
	GameModeData.of_run(get_tree()).has_win_film = true
	_start_fight()


## The last fight of a run, as the wave manager starts it after the glitch, with the boss nearly down.
func _start_fight() -> void:
	var waves := _run.find_children("*", "WaveManager", true, false)[0] as WaveManager
	var commander := get_tree().get_first_node_in_group(&"commander") as Node3D
	waves.wave_clock_enabled = false
	waves.current_wave = GameConfig.victory_wave
	waves.waves_cleared = GameConfig.victory_wave
	# The commander is not to fall before the boss does.
	var health: HealthComponent = commander.get(&"health")
	health.max_hp = 1000000
	health.hp = health.max_hp
	waves.hazard_practice_spawn = commander.global_position + Vector3(boss_distance, 0.0, 0.0)
	waves.hidden_wave = WaveManager.HiddenWave.GLITCH
	waves._start_hidden_fight()
	waves.hazard_practice_spawn = Vector3.INF
	var boss := waves._boss_instance as Necromancer
	# Already in its second stage and past its last shield, so the next blows are the end of it.
	boss.stage = 2
	boss.last_stand_used = true
	boss.current_core_hp = mini(boss_hp, boss.max_core_hp)
	boss.health.hp = boss.current_core_hp
	EventBus.boss_hp_changed.emit(0, boss.current_core_hp, Necromancer.STAGE_2_PHASE)


func _process(_delta: float) -> void:
	if _run != null and _hint.visible:
		for node in _run.get_children():
			if node is WinningOutro:
				_watch(node as WinningOutro)


func _watch(outro: WinningOutro) -> void:
	_outro = outro
	_hint.visible = false
	await outro.finished
	_outro = null
	_hint.text = "R: xem lại outro    Esc: thoát"
	_hint.visible = true


func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo or is_instance_valid(_outro):
		return
	if key.physical_keycode == KEY_R and _hint.text.begins_with("R"):
		get_viewport().set_input_as_handled()
		_replay()
	elif key.physical_keycode == KEY_ESCAPE:
		get_tree().quit()


func _replay() -> void:
	var outro := OUTRO.instantiate() as WinningOutro
	outro.wait_seconds = 0.0
	_run.add_child(outro)
	_watch(outro)
	await outro.play(_run.find_child("Fortress", true, false) as Node3D)
	# The panel that follows the film in a run.
	EventBus.run_victory.emit(GameConfig.victory_wave, GameState.run_snapshot())
