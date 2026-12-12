extends Node
## Plays the game as a new account, to try the beginner run again and again: open
## beginner_mode.tscn and press F6 (Run Current Scene). The game runs on a save of its own that is
## emptied each time, so the real one is never read or written, and nothing is sent online.
## Normal runs never load this scene.

const PATH := "user://beginner_mode_save.json"


func _ready() -> void:
	GameConfig.online_enabled = false
	for path in [PATH, PATH.get_basename() + ".bak"]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
	SaveManager.set_repository(LocalSaveRepository.new(PATH))
	SaveManager.load_save()
	get_tree().change_scene_to_file.call_deferred("res://ui/screens/boot.tscn")
