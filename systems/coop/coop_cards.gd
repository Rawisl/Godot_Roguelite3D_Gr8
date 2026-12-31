class_name CoopCards
extends RefCounted
## The passive cards as the players of a co-op run are told of them. A card does its work on its owner's machine only.
## The others build the same card on that player's fox (CoopAllyFx), which picks nobody and hurts nobody, and are told
## what the card holds (PassiveEffect.pack_state) and what it does (PassiveEffect.tell).
## Cards and moves go over the wire by their places here: a change to the order takes a new CoopProtocol.VERSION.
##
## The swords go the same way, numbered after the cards. What a sword shows of itself is told as the row of a card
## (what it has gathered) and as a move (what it leaves on the field); the others draw it on that fox (CoopAllySword).

## Card id -> "state": how many values pack_state() gives; "moves": function -> the types of its arguments.
## TYPE_OBJECT is a unit, or nobody.
const CARDS: Dictionary[StringName, Dictionary] = {
	&"kill_streak": {"state": 1, "moves": {&"hunt": [TYPE_OBJECT]}},
	&"fourth_edge": {"state": 2, "moves": {&"fire": [TYPE_VECTOR3]}},
	&"aftershock": {"state": 1, "moves": {&"blast": [TYPE_VECTOR3]}},
	&"perfect_rhythm": {"state": 0, "moves": {&"shine": [TYPE_FLOAT], &"riposte": [TYPE_OBJECT, TYPE_FLOAT]}},
	&"frost_edge": {"state": 1, "moves": {&"freeze": [TYPE_OBJECT, TYPE_BOOL], &"strike_lunge": [TYPE_OBJECT]}},
	&"corpse_blast": {"state": 0, "moves": {&"gather": [TYPE_VECTOR3, TYPE_FLOAT, TYPE_FLOAT]}},
	&"soul_harvest": {"state": 1, "moves": {&"gain": [TYPE_VECTOR3], &"open_out": [],
			&"send_soul": [TYPE_INT, TYPE_INT, TYPE_OBJECT]}},
	&"spell_echo": {"state": 1, "moves": {&"fire": [TYPE_INT, TYPE_VECTOR3, TYPE_OBJECT, TYPE_BOOL], &"charged": [],
			&"shatter": [TYPE_OBJECT]}},
	&"spirit_charge": {"state": 0, "moves": {&"burst": [TYPE_OBJECT, TYPE_INT]}},
	&"elemental_resonance": {"state": 4, "moves": {&"start": [], &"charge_magic": [], &"burst_at": [TYPE_VECTOR3, TYPE_VECTOR3]}},
}
## Moves every card has.
const EVERY_CARD: Dictionary[StringName, Array] = {&"counter": [TYPE_VECTOR3]}
## Cards the other players are not shown -> why.
const NOT_SHOWN: Dictionary[StringName, String] = {}
## Weapon id -> "state" and "moves" as for a card; "lies": the WeaponData params that add up to the seconds what a move
## leaves stays on the field, and "after" the seconds on top of those. A move lays something: where, which way round the
## vertical, then what else it takes.
const SWORDS: Dictionary[StringName, Dictionary] = {
	## Charges gathered, how far it is (DragonSwings.Stage), and whether a last blow landed since it turned.
	&"chain_lightning": {"state": 3, "moves": {}},
	## Where the fire starts, which way, and the attack speed against the plain one.
	&"burn": {"state": 0, "moves": {&"lay": [TYPE_VECTOR3, TYPE_FLOAT, TYPE_FLOAT]}, "lies": [&"ground_duration"]},
	&"swift": {"state": 0, "moves": {&"call_up": [TYPE_VECTOR3, TYPE_FLOAT]}, "lies": [&"storm_time", &"tornado_time"],
			"after": TwinTornado.GONE_AT},
	## Each unit it calls up, as it comes up: where, which way round, its number, its place in
	## CoopProtocol.UNIT_SCENES, whether it is an elite, its size and the wave its look is of (CoopHostShare).
	&"rampage": {"state": 0, "moves": {&"come": [TYPE_VECTOR3, TYPE_FLOAT, TYPE_INT, TYPE_INT, TYPE_BOOL, TYPE_FLOAT, TYPE_INT]},
			"lies": [&"ally_time"]},
}
const WEAPON_PATH := "res://data/weapons/%s.tres"
## Weapon -> which of SWORDS it is, and sword -> seconds what it leaves lies. Read from the files once: the server asks
## with every snapshot, and a player's machine nearly every physics frame.
static var _sword_by_weapon: Dictionary[StringName, StringName] = {}
static var _lies: Dictionary[StringName, float] = {}


## The card or sword at this place, &"" for none.
static func card_at(place: int) -> StringName:
	if place < 0 or place >= CARDS.size() + SWORDS.size():
		return &""
	return CARDS.keys()[place] if place < CARDS.size() else SWORDS.keys()[place - CARDS.size()]


static func place_of(card: StringName) -> int:
	return CARDS.keys().find(card) if CARDS.has(card) else CARDS.size() + SWORDS.keys().find(card)


## How many values the row of a card or sword carries.
static func state_of(card: StringName) -> int:
	return int(_entry(card)["state"])


## Whether the others are told of this move of this card. A card of NOT_SHOWN is not: there is no place for it on the wire.
static func is_told(card: StringName, move: StringName) -> bool:
	return (CARDS.has(card) or SWORDS.has(card)) and moves_of(card).has(move)


## Every move of a card, in the order of the wire.
static func moves_of(card: StringName) -> Array[StringName]:
	var moves: Array[StringName] = []
	moves.assign((_entry(card)["moves"] as Dictionary).keys() + (EVERY_CARD.keys() if CARDS.has(card) else []))
	return moves


## The types of the arguments of a move.
static func types_of(card: StringName, move: StringName) -> Array:
	return (_entry(card)["moves"] as Dictionary).get(move, EVERY_CARD.get(move, []) if CARDS.has(card) else [])


static func _entry(card: StringName) -> Dictionary:
	return CARDS[card] if CARDS.has(card) else SWORDS[card]


## Which of SWORDS a weapon is, under either of its two shapes; &"" for none.
static func sword_of(weapon_id: StringName) -> StringName:
	if _sword_by_weapon.is_empty():
		for sword: StringName in SWORDS:
			_sword_by_weapon[sword] = sword
			var form := (load(WEAPON_PATH % sword) as WeaponData).form
			if form != null:
				_sword_by_weapon[form.id] = sword
	return _sword_by_weapon.get(weapon_id, &"")


## Seconds what a move of this sword leaves stays on the field.
static func lies_for(sword: StringName) -> float:
	if not _lies.has(sword):
		var weapon := load(WEAPON_PATH % sword) as WeaponData
		var entry: Dictionary = SWORDS[sword]
		var seconds: float = entry.get("after", 0.0)
		for param: StringName in entry.get("lies", []):
			seconds += weapon.get_param(param)
		_lies[sword] = seconds
	return _lies[sword]
