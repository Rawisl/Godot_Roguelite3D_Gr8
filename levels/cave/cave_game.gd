extends Node
## The cave mode's run: main.tscn with the level swapped for the cavern and the spawner given the
## cave's waves (tools/cave/gen_waves.py) and monsters. Everything else is the run's own.
##
## Notes for whoever continues:
## - Waves are generated: edit tools/cave/gen_waves.py and run it, never the .tres in waves/.
## - Two bought models are git-ignored (licences forbid sharing): contents/assets/characters/rime_monsters/
##   and "enemy and boss/golem/". Without them the spiders, slimes, bats, trolls and the golem bosses
##   show as stand-in blocks, but every skill still runs.
## - Boss looks are baked by tools/cave/bake_boss_growths.tscn, portraits by tools/cave/portraits.tscn
##   (both need a window), a headless playthrough is tools/cave/playtest.tscn.
## - Previews (F6): levels/cave/enemies/preview/cave_enemy_preview.tscn. Tests: tests/test_cave_enemies_runner.tscn.

const CAVE_LEVEL := preload("res://levels/cave/cave_level.tscn")
const CaveBoss := preload("res://levels/cave/enemies/cave_boss.gd")
const BreakCutscene := preload("res://levels/cave/enemies/boss_break_cutscene.gd")
const WAVES := preload("res://levels/cave/waves/cave_wave_script.tres")
const TABLE := preload("res://levels/cave/waves/cave_wave_table.tres")
## Spawner id -> unit scene. The campaign ids are here too, so that what a boss summons comes out
## dressed for the cave.
const UNITS: Dictionary[StringName, PackedScene] = {
	&"bone_miner": preload("res://levels/cave/enemies/units/miner.tscn"),
	&"grunt": preload("res://levels/cave/enemies/units/miner.tscn"),
	&"frost_archer": preload("res://levels/cave/enemies/units/frost_archer.tscn"),
	&"archer": preload("res://levels/cave/enemies/units/frost_archer.tscn"),
	&"bone_bomber": preload("res://levels/cave/enemies/units/bomber.tscn"),
	&"suicide_squad": preload("res://levels/cave/enemies/units/bomber.tscn"),
	&"jade_guard": preload("res://levels/cave/enemies/units/jade_guard.tscn"),
	&"ice_spider": preload("res://levels/cave/enemies/units/spider.tscn"),
	&"frost_slime": preload("res://levels/cave/enemies/units/slime.tscn"),
	&"ice_bones": preload("res://levels/cave/enemies/units/ice_bones.tscn"),
	&"fallen_barbarian": preload("res://levels/cave/enemies/units/fallen_barbarian.tscn"),
	&"ice_bat": preload("res://levels/cave/enemies/units/bat.tscn"),
	&"spider_rider": preload("res://levels/cave/enemies/units/spider_rider.tscn"),
	&"haunted_armour": preload("res://levels/cave/enemies/units/haunted_armour.tscn"),
	&"frost_mage": preload("res://levels/cave/enemies/units/frost_mage.tscn"),
	&"snow_troll": preload("res://levels/cave/enemies/units/snow_troll.tscn"),
	&"ice_giant": preload("res://levels/cave/enemies/units/ice_giant.tscn"),
}
const BOSSES: Dictionary[StringName, PackedScene] = {
	&"ice_golem": preload("res://levels/cave/enemies/units/ice_golem.tscn"),
	&"cave_jailer": preload("res://levels/cave/enemies/units/cave_jailer.tscn"),
	&"cave_shield": preload("res://levels/cave/enemies/units/cave_shield.tscn"),
	&"cave_priest": preload("res://levels/cave/enemies/units/cave_priest.tscn"),
	&"cave_crystal": preload("res://levels/cave/enemies/units/cave_crystal.tscn"),
	&"cave_abyss": preload("res://levels/cave/enemies/units/cave_abyss.tscn"),
}


func _enter_tree() -> void:
	# Opened with F6 there is no run waiting: this scene is always the cave mode's.
	if not RunLoader.has_pending():
		var config := RunLoader.build_config(RunLoader.saved_meta_levels())
		config.mode = GameModeData.load_mode(GameModeData.CAVE)
		RunLoader.mode_id = GameModeData.CAVE
		RunLoader.hand_over(config)
	dress_run(self)


## Turns a run scene built on main.tscn (this one, cave_run.tscn) into the cave's: the cavern in
## place of the arena level, the commander deployed at its marker, and the cave's waves. Called from
## _enter_tree, before the run's nodes are ready. The one place that knows main.tscn's node paths.
static func dress_run(main: Node) -> void:
	var holder := main.get_node(^"LevelHolder")
	var arena_level := holder.get_node(^"Level")
	holder.remove_child(arena_level)
	arena_level.free()
	var level := CAVE_LEVEL.instantiate()
	holder.add_child(level)
	# The run scene points the spawner at the arena's marker.
	main.get_node(^"Gameplay/CommanderSpawner").set(&"deploy_point", level.get_node(^"Markers/DeployPoint"))
	dress_waves(main.get_node(^"Gameplay/WaveManager") as WaveManager)
	# Stages the armour breaks of the cave's bosses, on the arena and in the Hazard room alike.
	var stage := BreakCutscene.new()
	stage.name = "BossBreakStage"
	stage.add_to_group(CaveBoss.BREAK_STAGE)
	holder.add_child(stage)


## Gives the run's spawner the cave's waves, monsters and bosses (also used by cave_run.tscn).
static func dress_waves(waves: WaveManager) -> void:
	waves.wave_script = WAVES
	waves.wave_table = TABLE
	# The cave is past the Necromancer's story: wave 30 is the win.
	waves.hidden_boss_id = &""
	var scenes := waves.enemy_scenes.duplicate()
	scenes.merge(UNITS, true)
	waves.enemy_scenes = scenes
	var bosses := waves.boss_scenes.duplicate()
	bosses.merge(BOSSES, true)
	waves.boss_scenes = bosses
