class_name HeroRecruiter
extends Node
## Rolls a hero for prestige, for the ally screen it sits in. A roll checks the balance, takes the price, puts the lives
## on the card and saves in one call; a failed save puts everything back.

const RULES: AllyRules = preload("res://data/config/ally_rules.tres")

## Every hero has the same chance. Seeded by tests.
var rng := RandomNumberGenerator.new()

## True from taking the price until the signal is out, so a listener cannot roll again in the middle.
var _busy := false


func can_roll() -> bool:
	return not _busy and not AllyRoster.all().is_empty() \
			and int(SaveManager.get_section(SaveManager.PROFILE)["prestige_balance"]) >= RULES.roll_price


## The hero that was rolled, null when nothing was bought.
func roll() -> AllyData:
	if not can_roll():
		return null
	var profile := SaveManager.get_section(SaveManager.PROFILE)
	var meta := SaveManager.get_section(SaveManager.META)
	var balance := int(profile["prestige_balance"])
	var cards: Variant = meta.get("heroes", {}).duplicate()
	var party: Variant = meta.get("hero_party", []).duplicate()
	var hero := AllyRoster.all()[rng.randi_range(0, AllyRoster.all().size() - 1)]
	_busy = true
	profile["prestige_balance"] = balance - RULES.roll_price
	HeroCollection.add_lives(meta, hero.id, RULES.roll_lives)
	if SaveManager.save() != OK:
		profile["prestige_balance"] = balance
		meta["heroes"] = cards
		meta["hero_party"] = party
		_busy = false
		return null
	EventBus.prestige_balance_changed.emit(balance - RULES.roll_price)
	_busy = false
	return hero
