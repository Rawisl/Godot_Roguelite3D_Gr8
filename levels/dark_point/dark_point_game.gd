extends Node
## The dark point map's run: main.tscn with its level swapped for this map and its own mode rules.
## Opened with F6 it starts a run by itself.
# TODO(kiezroth): when the ice map is on main, give the wave manager here this map's own bosses, with wave 31
# as its last boss wave; until then the wave script names the campaign's bosses.

const LEVEL := preload("res://levels/dark_point/dark_point_level.tscn")
const WAVES := preload("res://levels/dark_point/waves/dark_point_wave_script.tres")
const TABLE := preload("res://levels/dark_point/waves/dark_point_wave_table.tres")
## Spawner id -> scene: the only units of this map. The last two are never in a wave row: one is raised by a
## Corpse Pile, the other by the sacrifice rules.
const DEMONS: Dictionary[StringName, PackedScene] = {
	&"offerling": preload("res://entities/enemy/demon/offerling.tscn"),
	&"life_trader": preload("res://entities/enemy/demon/life_trader.tscn"),
	&"meteor_caller": preload("res://entities/enemy/demon/meteor_caller.tscn"),
	&"living_furnace": preload("res://entities/enemy/demon/living_furnace.tscn"),
	&"portal_warden": preload("res://entities/enemy/demon/portal_warden.tscn"),
	&"corpse_pile": preload("res://entities/enemy/demon/corpse_pile.tscn"),
	&"ward_bearer": preload("res://entities/enemy/demon/ward_bearer.tscn"),
	&"mana_leech": preload("res://entities/enemy/demon/mana_leech.tscn"),
	&"blade_breaker": preload("res://entities/enemy/demon/blade_breaker.tscn"),
	&"pillar_stalker": preload("res://entities/enemy/demon/pillar_stalker.tscn"),
	&"pile_giant": preload("res://entities/enemy/demon/pile_giant.tscn"),
	&"living_altar": preload("res://entities/enemy/demon/living_altar.tscn"),
}


func _enter_tree() -> void:
	if not RunLoader.has_pending():
		var config := RunLoader.build_config(RunLoader.saved_meta_levels())
		RunLoader.snapshot_skill_collection(config)
		config.tutorial = false
		config.mode = GameModeData.load_mode(GameModeData.DARK_POINT)
		RunLoader.mode_id = GameModeData.DARK_POINT
		RunLoader.hand_over(config)
	var holder := get_node(^"LevelHolder")
	var arena := holder.get_node(^"Level")
	holder.remove_child(arena)
	arena.free()
	var level := LEVEL.instantiate()
	holder.add_child(level)
	get_node(^"Gameplay/CommanderSpawner").set(&"deploy_point", level.get_node(^"Markers/DeployPoint"))
	dress_waves(get_node(^"Gameplay/WaveManager") as WaveManager)


## The Dark Seals under the status plate, which carries them along on a phone.
func _ready() -> void:
	var hud := find_child("Hud", true, false)
	if hud != null:
		hud.get_node(^"Root/StatusPlate").add_child(SealCounter.new())


## Gives a wave manager this map's demons and waves.
static func dress_waves(waves: WaveManager) -> void:
	waves.wave_script = WAVES
	waves.wave_table = TABLE
	waves.enemy_scenes = DEMONS
	# The hidden boss after the last wave belongs to the arena's story.
	waves.hidden_boss_id = &""
