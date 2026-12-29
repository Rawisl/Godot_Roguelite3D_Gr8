extends Node
## The inferno's run: main.tscn with the level swapped for the lost field and the spawner given the
## inferno's waves (tools/inferno/gen_waves.py) and monsters. Everything else is the run's own.
##
## Waves are generated: edit tools/inferno/gen_waves.py and run it, never the .tres in waves/.
## Which waves bring a boss is drawn for each run (BossSchedule); the inferno's six are in the pool of
## its mode (data/config/game_modes/inferno.tres).

const LEVEL := preload("res://levels/inferno/inferno_level.tscn")
const WAVES := preload("res://levels/inferno/waves/inferno_wave_script.tres")
const TABLE := preload("res://levels/inferno/waves/inferno_wave_table.tres")
## Spawner id -> unit scene.
const UNITS: Dictionary[StringName, PackedScene] = {
	&"fire_slime": preload("res://levels/inferno/enemies/units/fire_slime.tscn"),
	&"cinder_spider": preload("res://levels/inferno/enemies/units/cinder_spider.tscn"),
	&"ash_wolf": preload("res://levels/inferno/enemies/units/ash_wolf.tscn"),
	&"cinder_beetle": preload("res://levels/inferno/enemies/units/cinder_beetle.tscn"),
	&"ember_wasp": preload("res://levels/inferno/enemies/units/ember_wasp.tscn"),
	&"spore_fiend": preload("res://levels/inferno/enemies/units/spore_fiend.tscn"),
	&"magma_crab": preload("res://levels/inferno/enemies/units/magma_crab.tscn"),
	&"flame_elemental": preload("res://levels/inferno/enemies/units/flame_elemental.tscn"),
	&"ember_golem": preload("res://levels/inferno/enemies/units/ember_golem.tscn"),
	&"crimson_elemental": preload("res://levels/inferno/enemies/units/crimson_elemental.tscn"),
	&"fire_golem": preload("res://levels/inferno/enemies/units/fire_golem.tscn"),
	&"lava_elemental": preload("res://levels/inferno/enemies/units/lava_elemental.tscn"),
	&"basalt_golem": preload("res://levels/inferno/enemies/units/basalt_golem.tscn"),
}

## Named here, so it is read with the map: the dragon loads it as it is made, and stood the game still for a sixth of
## a second as it came.
const DRAGON_MIND := preload("res://levels/inferno/bosses/dragon_fight_moves.gd")

## Boss id -> scene.
const BOSSES: Dictionary[StringName, PackedScene] = {
	&"vac_lua": preload("res://levels/inferno/bosses/units/vac_lua.tscn"),
	&"hoa_son": preload("res://levels/inferno/bosses/units/hoa_son.tscn"),
	&"thiet_quyen": preload("res://levels/inferno/bosses/units/thiet_quyen.tscn"),
	&"xich_kiem": preload("res://levels/inferno/bosses/units/xich_kiem.tscn"),
	&"tan_ky": preload("res://levels/inferno/bosses/units/tan_ky.tscn"),
	&"viem_long": preload("res://levels/inferno/bosses/dragon_boss.tscn"),
}


func _enter_tree() -> void:
	# Opened with F6 there is no run waiting: this scene is always the inferno mode's.
	if not RunLoader.has_pending():
		var config := RunLoader.build_config(RunLoader.saved_meta_levels())
		RunLoader.snapshot_skill_collection(config)
		config.mode = GameModeData.load_mode(GameModeData.INFERNO)
		RunLoader.mode_id = GameModeData.INFERNO
		RunLoader.hand_over(config)
	dress_run(self)


## Turns a run scene built on main.tscn into the inferno's: the level in place of the arena, the
## commander deployed at its marker, and the inferno's waves. Called from _enter_tree, before the
## run's nodes are ready.
static func dress_run(main: Node) -> void:
	var holder := main.get_node(^"LevelHolder")
	var arena_level := holder.get_node(^"Level")
	holder.remove_child(arena_level)
	arena_level.free()
	var level := LEVEL.instantiate()
	holder.add_child(level)
	# The run scene points the spawner at the arena's marker.
	main.get_node(^"Gameplay/CommanderSpawner").set(&"deploy_point", level.get_node(^"Markers/DeployPoint"))
	dress_waves(main.get_node(^"Gameplay/WaveManager") as WaveManager)


static func dress_waves(waves: WaveManager) -> void:
	waves.wave_script = WAVES
	waves.wave_table = TABLE
	# Past the Necromancer's story: the last wave is the win.
	waves.hidden_boss_id = &""
	var scenes := waves.enemy_scenes.duplicate()
	scenes.merge(UNITS, true)
	waves.enemy_scenes = scenes
	var bosses := waves.boss_scenes.duplicate()
	bosses.merge(BOSSES, true)
	waves.boss_scenes = bosses
