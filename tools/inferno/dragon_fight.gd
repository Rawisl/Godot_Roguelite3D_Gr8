extends "res://levels/inferno/inferno_run.gd"
## The fight with Viêm Long, all three phases, on the inferno map with the real commander (open
## dragon_fight.tscn and press F6). No waves come and nothing is saved.
##   F2 F3 F4  start at phase 1, 2 or 3        F5  the whole fight over again
##   PageUp    the cheat panel: invincible, skills, levels
## Under tools/, so no build takes it. The numbers are placeholders to try the fight with.

const Moves := preload("res://tools/inferno/dragon_fight_moves.gd")

var fight: Moves


func _start_run() -> void:
	super()
	var waves := get_tree().get_first_node_in_group(&"wave_manager") as WaveManager
	waves.clock_held = true
	waves.wave_clock_enabled = false
	# The commander and the navigation map come in during the first frames.
	for i in 10:
		await get_tree().physics_frame
	waves.process_mode = Node.PROCESS_MODE_DISABLED
	# The notice that this run is not saved; a playtest never is.
	ScreenManager.close_all_dialogs()
	fight = Moves.new()
	fight.name = "DragonFight"
	add_child(fight)
