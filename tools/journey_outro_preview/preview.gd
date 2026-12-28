extends Node
## The journey outro alone, over the dark point as after its last boss. Open preview.tscn and press F6.
## 1 to 4 go to a land, 5 to the way home, 0 to the start; R plays it again once it is over,
## Esc closes. A key held for a second skips, as in the game. Nothing of the player's save or settings
## is read or written.

const OUTRO := preload("res://ui/screens/journey_outro.tscn")
const Outro := preload("res://ui/screens/journey_outro.gd")
const Road := preload("res://levels/intro_film/journey_road.gd")
const KEYS: Dictionary[Key, float] = {
	KEY_0: 0.0, KEY_1: Road.GATE - 0.2, KEY_2: Road.CAVE - 0.4, KEY_3: Road.FIRE - 0.4, KEY_4: Road.DARK - 2.6, KEY_5: Road.EYE_SHUTS - 0.4,
}

## The number of runs played that the film shows.
@export var runs_played := 19

var _run: Node
var _outro: Outro
var _hint: Label
var _down := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	GameState.settings_path = "user://_journey_outro_preview.cfg"
	GameConfig.online_enabled = false
	SaveManager.set_repository(LocalSaveRepository.new("user://_journey_outro_preview.json"))
	SaveManager.data = SaveManager.DEFAULT_DATA.duplicate(true)
	SaveManager.can_write = true
	SaveManager.get_section(SaveManager.PROFILE)["stats"]["total_runs"] = runs_played
	var layer := CanvasLayer.new()
	layer.layer = 100
	add_child(layer)
	_hint = Label.new()
	_hint.position = Vector2(16.0, 240.0)
	_hint.add_theme_constant_override(&"outline_size", 6)
	_hint.add_theme_color_override(&"font_outline_color", Color.BLACK)
	layer.add_child(_hint)
	# The root is still adding this scene.
	await get_tree().process_frame
	_run = (load(RunLoader.DARK_POINT_SCENE) as PackedScene).instantiate()
	get_tree().root.add_child(_run)
	get_tree().current_scene = _run
	GameState.current = GameState.AppState.RUN
	(_run.find_child("WaveManager", true, false) as WaveManager).wave_clock_enabled = false
	for frame in 30:
		await get_tree().process_frame
	_play()


func _play() -> void:
	_hint.hide()
	_outro = OUTRO.instantiate() as Outro
	_outro.wait_seconds = 0.0
	_run.add_child(_outro)
	await _outro.play(get_tree().get_first_node_in_group(&"fortress") as Node3D)
	_outro = null
	_hint.text = "R: xem lại    Esc: thoát"
	_hint.show()


## Asked for, not listened to: the film keeps every key from the rest of the game.
func _process(_delta: float) -> void:
	if Input.is_physical_key_pressed(KEY_ESCAPE):
		get_tree().quit()
	var pressed := -1.0
	for key in KEYS:
		if Input.is_physical_key_pressed(key):
			pressed = KEYS[key]
	if pressed >= 0.0 and not _down and is_instance_valid(_outro) and _outro.playing:
		_outro.time = pressed
	_down = pressed >= 0.0
	if _outro == null and _hint.visible and Input.is_physical_key_pressed(KEY_R):
		_play()
