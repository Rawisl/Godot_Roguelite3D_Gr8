extends RefCounted
## The account of a player who reaches a later map in the ordinary way: it won the maps before it, spent
## the prestige of those runs in the shop and opened the chests its bosses dropped. The cheat run scenes of
## maps 2 and 3 play on it, so a map is tried as a player would meet it. It only replaces the save data in
## memory: the scene that uses it blocks the writes and loads the real save again when it closes.

## What winning each map leaves, in the order of the maps, and what the player then buys. The prestige is
## the middle of a won run (3 to 5 bosses); the chests are those of a run with
## three bosses on the way. Balance numbers: see them again when the shop prices, the prestige or the chests of a map change.
const WON: Array[Dictionary] = [
	{"mode": GameModeData.CAMPAIGN, "prestige": 184, "chests": 16, "buys": [&"EXTRA_TOWERS", &"START_GOLD"]},
	{"mode": GameModeData.CAVE, "prestige": 251, "chests": 18, "buys": [&"CMD_HP", &"FORT_HP", &"GOLD_PCT", &"EMG_REPAIR"]},
]
## The chests are opened the same way every time.
const CHEST_SEED := 20261229


## Replaces the profile and the meta shop of the loaded save with those of a player who won the first
## maps_won maps. Call it again after the save is reloaded.
static func apply(maps_won: int) -> void:
	var profile := SaveManager.get_section(SaveManager.PROFILE)
	var meta := SaveManager.get_section(SaveManager.META)
	profile.clear()
	profile.merge((SaveManager.DEFAULT_DATA["profile"] as Dictionary).duplicate(true))
	meta.clear()
	meta.merge((SaveManager.DEFAULT_DATA["meta"] as Dictionary).duplicate(true))
	var flags := SaveManager.get_section(SaveManager.FLAGS)
	for flag: String in ["tutorial_done", "beginner_done", "training_unlocked", "campaign_done"]:
		flags[flag] = true
	var rng := RandomNumberGenerator.new()
	rng.seed = CHEST_SEED
	for i in mini(maps_won, WON.size()):
		var map := WON[i]
		profile["best_by_mode"][String(map["mode"])] = GameConfig.victory_wave
		profile["prestige_balance"] = int(profile["prestige_balance"]) + int(map["prestige"])
		_open_chests(meta, profile, GameModeData.load_mode(map["mode"]).boss_chest_id, int(map["chests"]), rng)
		for id: StringName in map["buys"]:
			_buy(meta, profile, id)


## One line on what the account holds, for the output of the run.
static func describe() -> String:
	var profile := SaveManager.get_section(SaveManager.PROFILE)
	var meta := SaveManager.get_section(SaveManager.META)
	var levels := {}
	for id: String in meta["levels"]:
		if int(meta["levels"][id]) > 0:
			levels[id] = int(meta["levels"][id])
	return "shop %s, prestige left %d, cards %s" % [levels, int(profile["prestige_balance"]),
			SkillCollection.owned_cards(meta).size()]


static func _open_chests(meta: Dictionary, profile: Dictionary, chest_id: StringName, count: int, rng: RandomNumberGenerator) -> void:
	SkillCollection.add_chests(meta, chest_id, count)
	var cards := SkillCard.all_cards(SkillRunner.SKILLS, SkillRunner.REWARD_CONFIG)
	ChestOpener.open(meta, profile, ChestData.load_chest(chest_id), count, rng, cards)
	for card in SkillCollection.owned_cards(meta):
		while SkillCollection.level_up(meta, card):
			pass


## One level of a shop item at its price, as the shop sells it.
static func _buy(meta: Dictionary, profile: Dictionary, id: StringName) -> void:
	var levels: Dictionary = meta["levels"]
	var level := int(levels.get(String(id), 0))
	var cost := MetaUpgrades.find_item(id).get_next_cost(level)
	if cost < 0 or int(profile["prestige_balance"]) < cost:
		push_warning("cheat profile: cannot buy %s at level %d" % [id, level])
		return
	profile["prestige_balance"] = int(profile["prestige_balance"]) - cost
	levels[String(id)] = level + 1
