extends Node
## The intro film as a new player sees it. Open preview.tscn and press F6; R plays it again, Esc closes.
## Nothing of the player's save or settings is read or written.

const FILM := preload("res://levels/intro_film/intro_film.tscn")

var _film: IntroFilm
var _hint: Label


func _ready() -> void:
	GameState.settings_path = "user://_intro_film_preview.cfg"
	GameConfig.online_enabled = false
	SaveManager.set_repository(LocalSaveRepository.new("user://_intro_film_preview.json"))
	SaveManager.data = SaveManager.DEFAULT_DATA.duplicate(true)
	SaveManager.can_write = true
	var layer := CanvasLayer.new()
	layer.layer = 100
	add_child(layer)
	_hint = Label.new()
	_hint.text = "R: xem lại intro    Esc: thoát"
	_hint.position = Vector2(16.0, 16.0)
	layer.add_child(_hint)
	_play()


func _play() -> void:
	_hint.hide()
	if _film != null:
		_film.queue_free()
	_film = FILM.instantiate() as IntroFilm
	_film.finished.connect(_hint.show)
	add_child(_film)
	_film.play()


func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	# While the film plays, keys are its own: holding one skips it.
	if key == null or not key.pressed or key.echo or not _hint.visible:
		return
	if key.physical_keycode == KEY_R:
		get_viewport().set_input_as_handled()
		_play()
	elif key.physical_keycode == KEY_ESCAPE:
		get_tree().quit()
