extends Node
## Plays the game on the desktop as on a phone: open phone_mode.tscn and press F6 (Run Current
## Scene). It turns on the touch controls and the phone layouts (PhoneInput), sizes the window like
## a phone held sideways and lets the mouse act as a finger, then starts the game from its boot
## screen as usual. Normal runs never load this scene.

## Window size in pixels: 1560x720 is 19.5:9 (most phones), 1280x720 is 16:9 (the narrowest).
@export var window_size := Vector2i(1560, 720)
## The first Play starts the tutorial again, as on a new account. Only the copy in memory changes;
## starting the tutorial saves it as done again, as it does for every player.
@export var replay_tutorial := true
## A mouse click and drag acts as one finger, so the stick and the buttons answer to the mouse.
@export var mouse_as_touch := true


func _ready() -> void:
	PhoneInput.enabled = true
	Input.emulate_touch_from_mouse = mouse_as_touch
	var window := get_window()
	if window.mode == Window.MODE_WINDOWED and not window.is_embedded():
		window.size = window_size
		window.move_to_center()
	if replay_tutorial:
		SaveManager.get_section(SaveManager.FLAGS)["tutorial_done"] = false
	get_tree().change_scene_to_file.call_deferred("res://ui/screens/boot.tscn")
