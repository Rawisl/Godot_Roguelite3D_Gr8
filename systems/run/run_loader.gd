class_name RunLoader
extends RefCounted
## Builds the RunConfig of a new run while the loading screen is up, and hands it to the
## RunState of the run scene, which is created only after the loading screen is gone.
## Static only: the hand-over survives the scene change.
# TODO(kiezroth): once a won ice map is kept in the save, open GameModeData.DARK_POINT in mode_unlocked() only after it
# (and say so in play_book.unlock).

## The run scene, and the tutorial run's own scene: the same arena with one enemy and no wave clock.
const RUN_SCENE := "res://main.tscn"
const TUTORIAL_SCENE := "res://levels/tutorial/tutorial_run.tscn"
## The training room: the arena's front yard with skeleton dummies and every skill to try.
const TRAINING_SCENE := "res://levels/training/training_room.tscn"
## The cave mode's run: the same run on the underground map.
const CAVE_SCENE := "res://levels/cave/cave_game.tscn"
## The inferno mode's run: the same run on the ash plain.
const INFERNO_SCENE := "res://levels/inferno/inferno_game.tscn"
## The co-op scenes, which hold the run scene as a child: a player's machine and the server.
const COOP_SCENES: Array[String] = ["res://levels/coop/coop_game.tscn", "res://levels/coop/coop_server.tscn"]
## The dark point map's own run scene.
const DARK_POINT_SCENE := "res://levels/dark_point/dark_point_game.tscn"

const RUN_SCENES: Array[String] = [RUN_SCENE, CAVE_SCENE, INFERNO_SCENE, DARK_POINT_SCENE, TUTORIAL_SCENE, TRAINING_SCENE]

## Numbers of the beginner run.
const BEGINNER_DATA := "res://data/config/beginner_run.tres"

## The player has seen the intro film: kept among the guide pages of the account.
const INTRO_FILM_SEEN := "intro_film"

static var _pending: RunConfig = null
## The mode picked on the menu's mode page (GameModeData id). Kept, so Play again starts the same one.
static var mode_id: StringName = GameModeData.CAMPAIGN
## The tutorial lesson picked on the menu's lesson board (TutorialService.LESSONS id): the next run
## is the tutorial run playing it. Empty for the real run. Kept while the lesson plays, cleared
## when it ends.
static var lesson: StringName = &""
const PRACTICE := [&"trade", &"skills", &"combat", &"hazard"]


static func practice_lock(id: StringName) -> StringName:
	# Either the practice chapter or the real opening covers the skill deck.
	if id == &"combat" and not SaveManager.is_lesson_done(&"skills") and not beginner_done():
		return &"practice.need_skill"
	if id == &"hazard" and not SaveManager.has_seen_guide_page(HazardIntro.SEEN_KEY):
		return &"practice.need_event"
	return &""
## Set by the menu's training button: the next run is the training room. Used up when that run's
## config is built.
static var start_training := false
## Set when a lesson ends: the menu opens on the lesson board, so the next lesson is one click away.
static var open_lessons := false
## Set when the player, told the training room is open, picks the lobby: the menu opens without
## the lesson board.
static var lesson_to_lobby := false
## The next loading screen shows the comic of its map, as the menu does. Set by the results' next map button and used up
## by that screen, so Play again goes without.
static var wants_opening := false


## The scene the next run opens: the training room or the tutorial scene when asked for, else the
## real run on the map of its mode.
static func scene_path() -> String:
	var training := _pending.training if _pending != null else start_training
	if training:
		return TRAINING_SCENE
	var tutorial := _pending.tutorial if _pending != null else wants_tutorial()
	if tutorial and not lesson in PRACTICE:
		return TUTORIAL_SCENE
	var mode: StringName = _pending.mode.id if _pending != null else mode_id
	if lesson != &"":
		return RUN_SCENE
	return scene_of(mode)


## The run scene of a mode's map.
static func scene_of(mode: StringName) -> String:
	match mode:
		GameModeData.CAVE:
			return CAVE_SCENE
		GameModeData.INFERNO:
			return INFERNO_SCENE
		GameModeData.DARK_POINT:
			return DARK_POINT_SCENE
	return RUN_SCENE


## The comic of a story map, shown once the run is ready behind the loading card (ScreenManager.change_scene),
## so the fight follows it at once. Only fresh runs from the menu and the next map button pass here. Restarts go
## straight to run_loading without it.
static func opening_path(path: String) -> String:
	if mode_id in [GameModeData.ENDLESS, GameModeData.NIGHTMARE]:
		return ""
	return {
		RUN_SCENE: "res://levels/arena/comic/arena_intro.tscn",
		CAVE_SCENE: "res://levels/cave/comic/cave_intro.tscn",
		DARK_POINT_SCENE: "res://levels/dark_point/comic/dark_point_intro.tscn",
		INFERNO_SCENE: "res://levels/inferno/comic/inferno_intro.tscn",
	}.get(path, "")


## The map a run scene plays on, by its name in ShaderWarmupList.map_files.
static func map_of(path: String) -> StringName:
	match path:
		CAVE_SCENE:
			return &"cave"
		INFERNO_SCENE:
			return &"inferno"
		DARK_POINT_SCENE:
			return &"dark_point"
	return &"arena"


## The page of rooms, which opens its run later by itself: nothing of a run is made ready for it as it opens.
static func opens_run_later(path: String) -> bool:
	return path == COOP_SCENES[0]


static func is_run_scene(path: String) -> bool:
	return path in RUN_SCENES or path in COOP_SCENES


## The training room opens once the account has played a real run to its end.
## Open once the tutorial was played to its end, or for an account that has played real runs
## from before the room existed.
static func training_unlocked() -> bool:
	if bool(SaveManager.get_section(SaveManager.FLAGS).get("training_unlocked", false)):
		return true
	var stats: Variant = SaveManager.get_section(SaveManager.PROFILE).get("stats", {})
	return stats is Dictionary and int((stats as Dictionary).get("total_runs", 0)) > 0


## True when the next run is the tutorial run: a lesson was picked on the board.
static func wants_tutorial() -> bool:
	return lesson != &""


## The campaign is always open; the other modes open once it was won. An account that cleared the
## victory wave before the modes existed has them open too: only endless runs count there now.
static func mode_unlocked(id: StringName) -> bool:
	return not GameModeData.load_mode(id).needs_campaign or campaign_done()


static func campaign_done() -> bool:
	if bool(SaveManager.get_section(SaveManager.FLAGS).get("campaign_done", false)):
		return true
	return int(SaveManager.get_section(SaveManager.PROFILE).get("max_wave_cleared", 0)) >= GameConfig.victory_wave


## The smithy of the fortress opens with the campaign won: until then no sword wears out.
static func smithy_open() -> bool:
	return campaign_done()


static func tutorial_done() -> bool:
	return bool(SaveManager.get_section(SaveManager.FLAGS).get("tutorial_done", false))


## The opening ends at the last gate exit. Keep the old wave-based checks for existing saves.
static func beginner_done() -> bool:
	if SaveManager.has_seen_guide_page(BeginnerRun.SEEN_KEY % BeginnerSteps.LESSON_BASICS):
		return true
	if bool(SaveManager.get_section(SaveManager.FLAGS).get("beginner_done", false)):
		return true
	var best := maxi(SaveManager.best_wave(GameModeData.ENDLESS, 1), SaveManager.best_wave(GameModeData.CAMPAIGN, 1))
	return best >= beginner_data().last_wave


## True for a player who has never played: no run behind them, none cut short, and the film not seen.
## A save that could not be read says nothing about that, so its player goes straight to the notice.
static func wants_intro_film() -> bool:
	if SaveManager.load_failure != &"":
		return false
	if SaveManager.has_seen_guide_page(INTRO_FILM_SEEN) or beginner_done() or bool(SaveManager.get_section(&"run_flag").get("run_in_progress", false)):
		return false
	var stats: Variant = SaveManager.get_section(SaveManager.PROFILE).get("stats", {})
	return not (stats is Dictionary and int((stats as Dictionary).get("total_runs", 0)) > 0)


static func beginner_data() -> BeginnerData:
	return load(BEGINNER_DATA) as BeginnerData


## A run seed for a new run. Never 0, so a run built here is told apart from a default config.
static func new_seed() -> int:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	return maxi(1, rng.randi() & 0x7fffffff)


## The meta shop levels in the save, or an empty table when the save has none.
static func saved_meta_levels() -> Dictionary:
	var levels: Variant = SaveManager.get_section(&"meta").get("levels", {})
	return levels if levels is Dictionary else {}


## RunConfig of a new run from the meta shop levels. The meta upgrades are added once here and
## the config never changes afterwards. A seed of 0 draws a new one.
static func build_config(meta_levels: Dictionary, run_seed: int = 0) -> RunConfig:
	var seed_value := run_seed if run_seed != 0 else new_seed()
	var config := RunConfig.create_default(seed_value, MetaUpgrades.get_run_modifiers(meta_levels))
	config.training = start_training
	config.tutorial = not config.training and wants_tutorial()
	# Nothing is built in the training room: no free placements, so no slot lights up either.
	if config.training:
		config.tower_placements = 0
	if config.training or config.tutorial:
		_drop_free_supplies(config)
	start_training = false
	return config


## The lessons count on buying their own potion and paying their own reroll, so the run that teaches them starts
## with neither for free.
static func _drop_free_supplies(config: RunConfig) -> void:
	config.start_potions = 0
	config.free_rerolls = 0


## The config of a run the player starts from a screen: build_config for this save in the picked mode,
## as the beginner run when the mode has the tutorial and the account has not learned it yet. The
## conditional lessons may come in any mode. Tools and tests that call
## build_config get a real run by the endless rules.
static func build_player_config() -> RunConfig:
	if lesson in PRACTICE and not start_training:
		var practice := build_config({})
		practice.beginner = true
		practice.start_wave = 1
		return practice
	var config := build_config(saved_meta_levels())
	if config.training or config.tutorial:
		return config
	snapshot_skill_collection(config)
	config.mode = GameModeData.load_mode(mode_id)
	config.start_mult *= config.mode.prestige_mult
	config.late_lessons = true
	if beginner_done() or not config.mode.has_tutorial:
		return config
	config.beginner = true
	_drop_free_supplies(config)
	# The gold bought in the meta shop stays on top.
	config.starting_gold = maxi(0, config.starting_gold - GameConfig.starting_gold + beginner_data().starting_gold)
	return config


## The config every player and the server of a co-op run build from the same seed and map: no account goes into it,
## so all start alike. The rules are a copy of the map's, because they grow with the players (CoopScaling).
static func build_coop_config(run_seed: int, map: StringName = GameModeData.CAMPAIGN) -> RunConfig:
	var config := RunConfig.create_default(run_seed, MetaUpgrades.get_run_modifiers({}))
	config.mode = GameModeData.load_mode(map).duplicate() as GameModeData
	return config


## Takes the meta levels and the pool of the account's skill cards into the config, once.
static func snapshot_skill_collection(config: RunConfig) -> void:
	var meta := SaveManager.get_section(&"meta")
	config.skill_meta_levels = SkillCollection.meta_levels(meta)
	config.skill_pool = SkillCollection.run_pool(meta)


## The active skills the next run can offer, by its pool. Empty when it can offer every one: the
## training room and the lessons take no pool.
static func next_run_skills() -> Array[StringName]:
	var pool := _pending.skill_pool if _pending != null else SkillCollection.run_pool(SaveManager.get_section(&"meta"))
	var skills: Array[StringName] = []
	for card_id in pool:
		var id := SkillCard.skill_of(card_id)
		if not skills.has(id):
			skills.append(id)
	return skills


## Keeps the config for the RunState of the next run scene. A second call replaces the first.
static func hand_over(config: RunConfig) -> void:
	_pending = config


static func has_pending() -> bool:
	return _pending != null


## The config handed over by the loading screen, once. When the run scene was opened without the
## loading screen (F5 in the editor), a config is built from the save the same way.
static func take() -> RunConfig:
	var config := _pending
	_pending = null
	if config == null:
		config = build_config(saved_meta_levels())
		snapshot_skill_collection(config)
	return config
