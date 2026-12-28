extends "res://levels/inferno/inferno_run.gd"
## The fight with Viêm Long, all three phases, on the inferno map with the real commander (open
## dragon_fight.tscn and press F6). No waves come and nothing is saved.
##   F2 F3 F4  start at phase 1, 2 or 3        F5  the whole fight over again
##   PageUp    the cheat panel: invincible, skills, levels
## Both sides are at their strength on the last wave, 18: the commander has the level they have by then.
## The shares of health the dragon's blows take are still placeholders.
## Under tools/, so no build takes it.

const Moves := preload("res://tools/inferno/dragon_playtest.gd")
const BOSS := preload("res://levels/inferno/bosses/dragon_boss.tscn")

## The map's last wave.
const WAVE := 18
## The commander's usual level at the start of wave 18 (tools/balance/model.py).
const LEVEL := 44
## Gold to buy cards with before the fight: a middling set of skills (3 000 of what a run earns by then).
const GOLD := 3000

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
	var levels := get_tree().get_first_node_in_group(&"xp_tracker") as XpTracker
	while levels.commander_level < LEVEL and $CheatPanel.add_level():
		pass
	var hero := get_tree().get_first_node_in_group(&"commander")
	hero.health.heal(hero.health.max_hp)
	$CheatPanel._add_gold_without_earned_count($CheatPanel._gold_manager(), GOLD)
	# The notice that this run is not saved; a playtest never is.
	for i in 3:
		await get_tree().process_frame
	ScreenManager.close_all_dialogs()
	fight = Moves.new()
	fight.name = "DragonFight"
	var dragon := BOSS.instantiate()
	dragon.mind = fight
	var by_look: float = GameConfig.boss_hp_by_look[&"viem_long"]
	waves.apply_wave_scale_to(dragon, WAVE, GameConfig.boss_hp_scale[WAVE - 1] * by_look * GameModeData.of_run(get_tree()).boss_hp_mult)
	add_child(dragon)
