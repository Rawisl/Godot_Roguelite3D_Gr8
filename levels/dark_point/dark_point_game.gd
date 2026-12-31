extends Node
## The dark point map's run: run_base.tscn with this map for its level and its own mode rules.
## Opened with F6 it starts a run by itself.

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
## Boss id -> scene. Which of them a boss wave sends is the mode's (GameModeData.boss_pool); HIDDEN_BOSS is the one
## of WAVE ???.
const BOSSES: Dictionary[StringName, PackedScene] = {
	&"black_dragon": preload("res://entities/enemy/demon/boss/black_dragon/black_dragon.tscn"),
	&"brood_queen": preload("res://entities/enemy/demon/boss/brood_queen/brood_queen.tscn"),
	&"abyss_duelist": preload("res://entities/enemy/demon/boss/abyss_duelist/abyss_duelist.tscn"),
	&"shadow_dragon": preload("res://entities/enemy/demon/boss/shadow_dragon/shadow_dragon.tscn"),
	&"sacrifice_hierophant": preload("res://entities/enemy/demon/boss/sacrifice_hierophant/sacrifice_hierophant.tscn"),
	&"chained_dragon": preload("res://entities/enemy/demon/boss/chained_dragon/chained_dragon.tscn"),
	&"demon_lord": preload("res://entities/enemy/demon/boss/demon_lord/demon_lord.tscn"),
}
const HIDDEN_BOSS := &"demon_lord"
const BOSS_DATA := "res://data/bosses/demon/%s.tres"
## The end of the campaign: the whole way there and home again.
const WIN_FILM := preload("res://ui/screens/journey_outro.tscn")
## The ground whose cracks can be looked into.
const CRACKED: Array[ShaderMaterial] = [
	preload("res://art/materials/dark_point_floor.tres"),
	preload("res://art/materials/dark_point_road.tres"),
	preload("res://art/materials/dark_point_claws.tres"),
	preload("res://art/materials/dark_point_paving.tres"),
	preload("res://art/materials/dark_point_drag.tres"),
	preload("res://art/materials/dark_point_lane_glow.tres"),
]


func _enter_tree() -> void:
	if not RunLoader.has_pending():
		RunLoader.hand_over(new_config())
	lay_level(self)


## A run of this mode with the meta levels and skill cards of the account.
static func new_config() -> RunConfig:
	var config := RunLoader.build_config(RunLoader.saved_meta_levels())
	RunLoader.snapshot_skill_collection(config)
	config.tutorial = false
	config.mode = GameModeData.load_mode(GameModeData.DARK_POINT)
	RunLoader.mode_id = GameModeData.DARK_POINT
	return config


## Lays this map under a run_base.tscn, with its waves. Call it as main enters the tree.
static func lay_level(main: Node) -> void:
	var holder := main.get_node(^"LevelHolder")
	# A test may lay the map under a main.tscn, which comes with the arena in it.
	var arena := holder.get_node_or_null(^"Level")
	if arena != null:
		holder.remove_child(arena)
		arena.free()
	look_into_cracks(not PhoneInput.enabled)
	DemonScene.read_all()
	# Named here, so they are read with the map and not as the run ends.
	main.set_meta(GameState.DEFEAT_FILM, DarkFall)
	main.set_meta(GameState.WIN_FILM, WIN_FILM)
	var level := LEVEL.instantiate()
	holder.add_child(level)
	main.get_node(^"Gameplay/CommanderSpawner").set(&"deploy_point", level.get_node(^"Markers/DeployPoint"))
	dress_waves(main.get_node(^"Gameplay/WaveManager") as WaveManager)


## The cracks with walls that turn with the camera cost too much on a phone: there they are only lit.
static func look_into_cracks(deep: bool) -> void:
	for material in CRACKED:
		material.set_shader_parameter(&"parallax", 1.0 if deep else 0.0)


func _ready() -> void:
	dress_hud(self)


## The Dark Seals and the black spots carried under the status plate, which carries them along on a phone; the names of this map's bosses for
## the parts of the HUD that show one; and the smear of a blinded commander. The line that shows a wave's way on other maps
## goes: here the roads and their crystals do (LaneGuide).
static func dress_hud(main: Node) -> void:
	main.add_child(BlindVeil.new())
	var hud := main.find_child("Hud", true, false)
	if hud == null:
		return
	for line in hud.find_children("*", "EnemyRoute", true, false):
		line.queue_free()
	hud.get_node(^"Root/StatusPlate").add_child(SealCounter.new())
	hud.get_node(^"Root/StatusPlate").add_child(SparkCounter.new())
	for node in hud.find_children("*", "Control", true, false):
		if node.get(&"bosses") is Array[BossData]:
			node.set(&"bosses", boss_list())


static func boss_list() -> Array[BossData]:
	var list: Array[BossData] = []
	for id in BOSSES:
		list.append(load(BOSS_DATA % id) as BossData)
	return list


## Gives a wave manager this map's demons and waves.
static func dress_waves(waves: WaveManager) -> void:
	waves.wave_script = WAVES
	waves.wave_table = TABLE
	waves.enemy_scenes = DEMONS
	waves.boss_scenes = BOSSES
	waves.bulwark_scene = BOSSES[&"black_dragon"]
	waves.boss_data = load(BOSS_DATA % &"black_dragon") as BossData
	# Behind the win of the last wave, as the Necromancer is on the arena.
	waves.hidden_boss_id = HIDDEN_BOSS
	waves.hidden_boss_scene = BOSSES[HIDDEN_BOSS]
