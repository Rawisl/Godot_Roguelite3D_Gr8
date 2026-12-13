class_name RunLoader
extends RefCounted
## Builds the RunConfig of a new run while the loading screen is up, and hands it to the
## RunState of the run scene, which is created only after the loading screen is gone.
## Static only: the hand-over survives the scene change.

## The run scene, and the tutorial run's own scene: the same arena with one enemy and no wave clock.
const RUN_SCENE := "res://main.tscn"
const TUTORIAL_SCENE := "res://levels/tutorial/tutorial_run.tscn"
## The training room: the arena's front yard with skeleton dummies and every skill to try.
const TRAINING_SCENE := "res://levels/training/training_room.tscn"

## Numbers of the beginner run.
const BEGINNER_DATA := "res://data/config/beginner_run.tres"

## The player has seen the intro film: kept among the guide pages of the account.
const INTRO_FILM_SEEN := "intro_film"

static var _pending: RunConfig = null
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


## The scene the next run opens: the training room or the tutorial scene when asked for, else the
## real run.
static func scene_path() -> String:
	var training := _pending.training if _pending != null else start_training
	if training:
		return TRAINING_SCENE
	var tutorial := _pending.tutorial if _pending != null else wants_tutorial()
	return TUTORIAL_SCENE if tutorial and not lesson in PRACTICE else RUN_SCENE


static func is_run_scene(path: String) -> bool:
	return path == RUN_SCENE or path == TUTORIAL_SCENE or path == TRAINING_SCENE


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


static func tutorial_done() -> bool:
	return bool(SaveManager.get_section(SaveManager.FLAGS).get("tutorial_done", false))


## The opening ends at the last gate exit. Keep the old wave-based checks for existing saves.
static func beginner_done() -> bool:
	if BeginnerRun.is_learned(BeginnerSteps.LESSON_BASICS):
		return true
	if bool(SaveManager.get_section(SaveManager.FLAGS).get("beginner_done", false)):
		return true
	var best: Variant = SaveManager.get_section(SaveManager.PROFILE).get("best_by_start", {})
	return best is Dictionary and int((best as Dictionary).get("1", 0)) >= beginner_data().last_wave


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
	start_training = false
	return config


## The config of a run the player starts from a screen: build_config for this save, as the beginner
## run while the account has not finished it. Tools and tests that call build_config get a real run.
static func build_player_config() -> RunConfig:
	if lesson in PRACTICE and not start_training:
		var practice := build_config({})
		practice.beginner = true
		practice.start_wave = 1
		return practice
	var config := build_config(saved_meta_levels())
	if config.training or config.tutorial:
		return config
	config.late_lessons = true
	if beginner_done():
		return config
	config.beginner = true
	# The gold bought in the meta shop stays on top.
	config.starting_gold = maxi(0, config.starting_gold - GameConfig.starting_gold + beginner_data().starting_gold)
	return config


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
	return config
