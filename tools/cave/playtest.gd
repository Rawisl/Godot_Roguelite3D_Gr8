extends Node
## A headless playthrough of the cave mode that looks for breakage, not for balance:
##   godot --headless --fixed-fps 60 --path . tools/cave/playtest.tscn -- [first_wave] [last_wave]
## Every wave is called, walks for a while with the Fortress and the commander held at full health,
## and is then killed off. Reported per wave: what came, what never reached a fight, stuck events.
## The real save is never read or written.

const Bot := preload("res://tools/cave/playtest_bot.gd")


func _ready() -> void:
	SaveManager.set_repository(LocalSaveRepository.new("user://cave_playtest_save.json"))
	SaveManager.load_save()
	SaveManager.can_write = false
	var bot := Node.new()
	bot.set_script(Bot)
	get_tree().root.add_child.call_deferred(bot)
