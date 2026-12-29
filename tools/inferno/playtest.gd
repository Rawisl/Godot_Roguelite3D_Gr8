extends Node
## A headless playthrough of the inferno that looks for breakage, not for balance:
##   godot --headless --fixed-fps 60 --path . tools/inferno/playtest.tscn -- [first_wave] [last_wave]
## The bot is the cave's (tools/cave/playtest_bot.gd). The real save is never read or written.

const Bot := preload("res://tools/cave/playtest_bot.gd")


func _ready() -> void:
	SaveManager.set_repository(LocalSaveRepository.new("user://inferno_playtest_save.json"))
	SaveManager.load_save()
	SaveManager.can_write = false
	var bot := Node.new()
	bot.set_script(Bot)
	bot.set(&"scene", "res://levels/inferno/inferno_run.tscn")
	get_tree().root.add_child.call_deferred(bot)
