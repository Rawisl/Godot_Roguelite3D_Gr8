class_name CoopCards
extends RefCounted
## The passive cards as the players of a co-op run are told of them. A card does its work on its owner's machine only.
## The others build the same card on that player's fox (CoopAllyFx), which picks nobody and hurts nobody, and are told
## what the card holds (PassiveEffect.pack_state) and what it does (PassiveEffect.tell).
## Cards and moves go over the wire by their places here: a change to the order takes a new CoopProtocol.VERSION.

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


## The card at this place, &"" for none.
static func card_at(place: int) -> StringName:
	return CARDS.keys()[place] if place >= 0 and place < CARDS.size() else &""


static func place_of(card: StringName) -> int:
	return CARDS.keys().find(card)


## Whether the others are told of this move of this card. A card of NOT_SHOWN is not: there is no place for it on the wire.
static func is_told(card: StringName, move: StringName) -> bool:
	return CARDS.has(card) and moves_of(card).has(move)


## Every move of a card, in the order of the wire.
static func moves_of(card: StringName) -> Array[StringName]:
	var moves: Array[StringName] = []
	moves.assign((CARDS[card]["moves"] as Dictionary).keys() + EVERY_CARD.keys())
	return moves


## The types of the arguments of a move.
static func types_of(card: StringName, move: StringName) -> Array:
	return (CARDS[card]["moves"] as Dictionary).get(move, EVERY_CARD.get(move, []))
