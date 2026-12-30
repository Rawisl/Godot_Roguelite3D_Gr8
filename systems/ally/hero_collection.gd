class_name HeroCollection
extends RefCounted
## The ally hero cards of an account, read and written on the "meta" section of the save
## (SaveManager.get_section(META)): the lives of each card, and the heroes picked for the next run. A card at 0 lives is
## lost until the hero is rolled again; its row stays, or the card every account starts with (SaveManager.DEFAULT_DATA)
## would be handed out once more. Static only; whoever changes the save writes it.

const RULES: AllyRules = preload("res://data/config/ally_rules.tres")


static func lives(meta: Dictionary, id: StringName) -> int:
	return maxi(0, int(_cards(meta).get(String(id), 0)))


static func is_owned(meta: Dictionary, id: StringName) -> bool:
	return lives(meta, id) > 0


## A card that is new to the account joins the party while there is room.
static func add_lives(meta: Dictionary, id: StringName, amount: int) -> void:
	var is_new := not is_owned(meta, id)
	_cards(meta)[String(id)] = lives(meta, id) + maxi(0, amount)
	if is_new and is_owned(meta, id):
		set_in_party(meta, id, true)


## Takes one life and returns how many are left. The last one takes the card, and its place in the party.
static func lose_life(meta: Dictionary, id: StringName) -> int:
	var left := maxi(0, lives(meta, id) - 1)
	_cards(meta)[String(id)] = left
	if left == 0:
		set_in_party(meta, id, false)
	return left


## The heroes that go into the next run, in the order they were picked: only owned ones that are in the game.
static func party(meta: Dictionary) -> Array[StringName]:
	var picked: Array[StringName] = []
	var saved: Variant = meta.get("hero_party", [])
	if saved is Array:
		for entry in saved:
			var id := StringName(entry)
			if picked.size() < RULES.max_per_run and is_owned(meta, id) and AllyRoster.find(id) != null and not picked.has(id):
				picked.append(id)
	return picked


## False, with nothing changed, for a hero that is not owned or when the party is full.
static func set_in_party(meta: Dictionary, id: StringName, picked: bool) -> bool:
	var ids := party(meta)
	if picked and not ids.has(id):
		if not is_owned(meta, id) or ids.size() >= RULES.max_per_run:
			return false
		ids.append(id)
	elif not picked:
		ids.erase(id)
	meta["hero_party"] = ids.map(func(entry: StringName) -> String: return String(entry))
	return true


static func _cards(meta: Dictionary) -> Dictionary:
	if not meta.get("heroes") is Dictionary:
		meta["heroes"] = {}
	return meta["heroes"]
