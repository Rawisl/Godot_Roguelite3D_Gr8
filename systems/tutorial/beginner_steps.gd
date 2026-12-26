class_name BeginnerSteps
extends RefCounted
## The steps of the beginner run in order, and what the player may press in each. Only data:
## BeginnerRun walks through them, BeginnerStage sets the scenes, the HUD reads their texts
## (beginner.<step>.*).

const OFF := &""
# Before wave 1, inside the quarter.
const MOVE := &"move"
const BUILD_ARROW := &"build_arrow"
const BUILD_CANNON := &"build_cannon"
## Free turns past those two, bought in the meta shop: any slot, any tower.
const BUILD_REST := &"build_rest"
const LEAVE_TOWN := &"leave_town"
# Wave 1.
const FIRST_ATTACK := &"first_attack"
const VIEW := &"view"
const VIEW_BACK := &"view_back"
const LURE_APPROACH := &"lure_approach"
const LURE := &"lure"
const LURE_WAIT := &"lure_wait"
const LURE_CLEAR := &"lure_clear"
const SUPPLY_FLIGHT := &"supply_flight"
const SUPPLY_REST := &"supply_rest"
const COUNTDOWN := &"countdown"
const WATCH_WAVE1 := &"watch_wave1"
const WAIT_ENEMY := &"wait_enemy"
## The fight goes on until the second group of the wave comes near: the dash is handed over then.
const WAIT_DASH := &"wait_dash"
const DASH := &"dash"
const ATTACK := &"attack"
# Cards: any skill, then a tower upgrade, then a passive.
const CARD_SKILL := &"card_skill"
const CARD_TOWER := &"card_tower"
const WATCH_TOWER := &"watch_tower"
const CARD_PASSIVE := &"card_passive"
const CHARACTER := &"character"
# The quarter: shop, potions, then the siege.
const ENTER_TOWN := &"enter_town"
const BUY_POTIONS := &"buy_potions"
const BUY_SCROLL := &"buy_scroll"
const DRINK := &"drink"
# Extra pauses for the practice lessons and the two repair sequences.
const DRINK_PAUSE := &"drink_pause"
const SECOND_DRINK := &"second_drink"
const SMITHY_DONE := &"smithy_done"
const WEAPON_ARRIVAL := &"weapon_arrival"
const WALL_DAMAGE := &"wall_damage"
const PARTIAL_DAMAGE := &"partial_damage"
const VISIT_SMITHY := &"visit_smithy"
const FULL_HP := &"full_hp"
const REPAIR_RESULT := &"repair_result"
const CLOSE_CARDS := &"close_cards"
const WATCH_SIEGE := &"watch_siege"
const DEFEND_OUT := &"defend_out"
const TAUNT := &"taunt"
const CLEAR_SIEGE := &"clear_siege"
const GO_REPAIR := &"go_repair"
const REPAIR := &"repair"
# Wave 2.
const COUNTDOWN2 := &"countdown2"
const WATCH_WAVE2 := &"watch_wave2"
## The first enemy of wave 2 comes within reach of the Battlecry, which is then handed over.
const WAIT_CRY := &"wait_cry"
const WALK_TO_GATE := &"walk_to_gate"
const READ_SCROLL := &"read_scroll"
const FULL_REPAIR := &"full_repair"
const LEAVE_AGAIN := &"leave_again"
## Waves 2 to 5 on their own: nothing to show.
const FREE := &"free"
# After the boss.
const WHEEL_SWAP := &"wheel_swap"
const WHEEL_DONE := &"wheel_done"
const TAP_SWAP := &"tap_swap"
const TAP_DONE := &"tap_done"
const LOOT_TOWN := &"loot_town"
const SMITHY := &"smithy"
## Where the call of the next wave was taught. It shows nothing now: the call has its reminder
## (PlayReminders), and the step only sets the break up.
const CALL_WAVE := &"call_wave"

# Lessons in the middle of a fight, which stands still for most of them; the run goes on where it was.
## The first card the gold can pay rises out of the drawer, then one is bought.
const CARD_RISE := &"card_rise"
const CARD_MORE := &"card_more"
## Practice offers the fourth card. Real runs start at the slot choice.
const SWAP_AGAIN := &"swap_again"
const SWAP_PICK := &"swap_pick"
## Lessons that come when something happens in the run, whatever step runs, once for an account: the
## Mithril handed over once the Fortress has lost a fifth of its HP, with a hand at the emergency repair for a moment; the
## potion handed over once the first boss has come in; and the word that a weapon broke and is
## mended at the smithy.
const GIFT_MITHRIL := &"gift_mithril"
const GIFT_POTION := &"gift_potion"
const BROKEN_WEAPON := &"broken_weapon"
## The first time the smithy opens with a weapon to mend: Mithril, then a hand at its full repair.
const GIFT_SMITHY := &"gift_smithy"
## The Recall Scroll handed over after the weapon broke, to go back to the market with.
const GIFT_SCROLL := &"gift_scroll"
const TRIGGERS: Array[StringName] = [GIFT_MITHRIL, GIFT_POTION, BROKEN_WEAPON, GIFT_SMITHY, GIFT_SCROLL]
## Lessons where a hand points at the button a thing handed over is used with for BeginnerData.hand_time, and
## which are done then, pressed or not: nothing goes dark, nothing stops and nothing is held back.
const HAND_STEPS: Array[StringName] = [GIFT_MITHRIL, GIFT_SMITHY]
## The account has mended a weapon at the smithy once: a broken weapon needs no card about the smithy.
const LESSON_REPAIRED := &"weapon_repaired"
const ASIDES: Array[StringName] = TRIGGERS + [SWAP_PICK]

## What flies from the middle of the screen to its place on the HUD as it is handed over.
const GIFT_DASH := &"dodge"
const GIFT_BATTLE_CRY := &"battle_cry"
const GIFT_ITEM_MITHRIL := &"mithril"
const GIFT_ITEM_POTION := &"potion"
## Not handed over: the weapon that broke shows in the middle of the screen, then flies to its cell.
const GIFT_BROKEN := &"broken"
const GIFT_ITEM_SCROLL := &"scroll"
const GIFT_ITEM_MITHRIL_PACK := &"mithril_pack"
## Things for the bag: they fly to the HUD over the fight in full view, which goes on with every key free.
const ITEM_GIFTS: Array[StringName] = [GIFT_ITEM_POTION, GIFT_ITEM_SCROLL, GIFT_ITEM_MITHRIL, GIFT_ITEM_MITHRIL_PACK]
## Not a thing handed over: the smithy that mends the weapon that broke, shown the same way.
const GIFT_SMITHY_CARD := &"smithy_card"

# One checkpoint for the whole opening, earned once the Battlecry is handed over and the cards are learned.
const LESSON_BASICS := &"basics"
## The cards lesson is done (CARD_LESSON).
const LESSON_CARDS := &"cards"

# Lessons that wait for something to happen. One an account never came to stays open after the
# guided waves and shows up in a later run.
const LESSON_FALL := &"first_fall"
const LESSON_SWAP := &"skill_swap"
const LESSON_WEAPON := &"boss_weapon"
const LATE_LESSONS: Array[StringName] = [LESSON_FALL, LESSON_SWAP, LESSON_WEAPON]

## Shown over the step that runs, around the first fall of the commander.
const REVIVE_PICK := &"revive_pick"
const REVIVE_BUFF := &"revive_buff"

## The cards are not in it: they come as soon as the gold pays for one (CARD_LESSON).
## The attack is shown once the first group of wave 1 comes near, the dash once its second group does.
const ORDER: Array[StringName] = [MOVE, BUILD_ARROW, BUILD_CANNON, BUILD_REST, LEAVE_TOWN, COUNTDOWN,
	WATCH_WAVE1, WAIT_ENEMY, FIRST_ATTACK, WAIT_DASH, DASH, ATTACK, COUNTDOWN2, WATCH_WAVE2, WAIT_CRY, TAUNT, FREE,
	WHEEL_SWAP, TAP_DONE, CALL_WAVE]
## The practice lessons replay parts of the longer opening they were made from.
const PRACTICE_ORDER: Array[StringName] = [MOVE, BUILD_ARROW, BUILD_CANNON, BUILD_REST, LEAVE_TOWN, FIRST_ATTACK, COUNTDOWN,
	WATCH_WAVE1, WAIT_ENEMY, DASH, ATTACK, CARD_RISE, CARD_SKILL, CARD_PASSIVE, CARD_TOWER, WATCH_TOWER, CHARACTER,
	ENTER_TOWN, BUY_POTIONS, BUY_SCROLL, DRINK, WATCH_SIEGE, DEFEND_OUT, TAUNT, CLEAR_SIEGE, GO_REPAIR, REPAIR,
	COUNTDOWN2, WATCH_WAVE2,
	WALK_TO_GATE, READ_SCROLL, FULL_REPAIR, FULL_HP, LEAVE_AGAIN, FREE,
	WHEEL_SWAP, WHEEL_DONE, TAP_SWAP, TAP_DONE, LOOT_TOWN, SMITHY, CALL_WAVE]
## The step the opening is learned at: once it is done, a new run does not play the opening again.
const OPENING_END := TAUNT

## Leave a moment to see the result before the next instruction. Cinematics, the Battlecry
## zone, the last siege kill and the HP highlight already have their own timing.
const AFTER_ACTION: Array[StringName] = [
	CARD_TOWER, CHARACTER, ENTER_TOWN, BUY_POTIONS, BUY_SCROLL, DRINK,
	REPAIR, FULL_REPAIR, FREE, WHEEL_SWAP, LOOT_TOWN, SMITHY, CALL_WAVE,
]


## What the guide can hold back. Pause is never held.
const HELD: Array[StringName] = [&"move_up", &"move_down", &"move_left", &"move_right", &"dodge",
	&"attack", &"battle_cry", &"skill_1", &"skill_2", &"skill_3", &"weapon_swap", &"emergency_repair",
	&"slot_highlight_toggle", &"use_potion", &"use_scroll", &"interact", &"character_status",
	&"show_ranges", &"toggle_hud"]
const _WALK: Array[StringName] = [&"move_up", &"move_down", &"move_left", &"move_right", &"dodge"]
const _FIGHT: Array[StringName] = _WALK + [&"attack"]
const _SKILLS: Array[StringName] = [&"skill_1", &"skill_2", &"skill_3"]

## The keys a step lets through. A step that is not listed holds nothing back.
const KEYS := {
	# The stalls take their key from the start.
	MOVE: _WALK + [&"interact"],
	BUILD_ARROW: [],
	BUILD_CANNON: [],
	BUILD_REST: _WALK + [&"slot_highlight_toggle", &"show_ranges", &"interact"],
	LEAVE_TOWN: _WALK + [&"interact"],
	VIEW: _WALK,
	VIEW_BACK: _WALK,
	LURE_APPROACH: _WALK,
	LURE: _WALK + [&"battle_cry"],
	LURE_WAIT: _WALK,
	LURE_CLEAR: _WALK,
	SUPPLY_FLIGHT: _WALK,
	SUPPLY_REST: _WALK,
	FIRST_ATTACK: [&"attack"],
	COUNTDOWN: _FIGHT,
	WATCH_WAVE1: [],
	WAIT_ENEMY: _FIGHT,
	WAIT_DASH: _FIGHT,
	DASH: _WALK,
	ATTACK: _FIGHT,
	CARD_SKILL: [],
	CARD_TOWER: [],
	WATCH_TOWER: [],
	CARD_PASSIVE: [],
	CHARACTER: [&"character_status"],
	ENTER_TOWN: _WALK + [&"interact"],
	BUY_POTIONS: _WALK + [&"interact"],
	BUY_SCROLL: _WALK + [&"interact"],
	DRINK: [&"use_potion"],
	DRINK_PAUSE: [],
	SECOND_DRINK: [&"use_potion"],
	SMITHY_DONE: [],
	WEAPON_ARRIVAL: [],
	WALL_DAMAGE: [],
	PARTIAL_DAMAGE: [],
	VISIT_SMITHY: _WALK + [&"interact"],
	FULL_HP: [],
	REPAIR_RESULT: [],
	CLOSE_CARDS: [],
	WATCH_SIEGE: [],
	DEFEND_OUT: _WALK + [&"interact"],
	TAUNT: [&"battle_cry"],
	CLEAR_SIEGE: _FIGHT + _SKILLS,
	GO_REPAIR: _WALK,
	REPAIR: [&"emergency_repair"],
	COUNTDOWN2: [],
	WATCH_WAVE2: [],
	WAIT_CRY: _FIGHT + _SKILLS,
	GIFT_POTION: [],
	BROKEN_WEAPON: [],
	GIFT_SCROLL: [],
	WALK_TO_GATE: [],
	READ_SCROLL: _WALK + [&"interact", &"use_scroll"],
	FULL_REPAIR: _WALK + [&"interact"],
	LEAVE_AGAIN: _WALK + [&"interact"],
	WHEEL_SWAP: _WALK + [&"weapon_swap"],
	WHEEL_DONE: _FIGHT,
	TAP_SWAP: _WALK + [&"weapon_swap"],
	TAP_DONE: _FIGHT,
	CARD_RISE: [],
	CARD_MORE: [],
	SWAP_AGAIN: [],
	SWAP_PICK: [],
}

## Steps that only take a click on the place they light.
const CLICKS_HELD: Array[StringName] = [BUILD_ARROW, BUILD_CANNON, VIEW, VIEW_BACK, WATCH_WAVE1, CARD_SKILL, CARD_TOWER,
	WATCH_TOWER, CARD_PASSIVE, CHARACTER, BUY_POTIONS, BUY_SCROLL, DRINK, DRINK_PAUSE, SECOND_DRINK, SMITHY_DONE, WEAPON_ARRIVAL, WALL_DAMAGE, PARTIAL_DAMAGE, FULL_HP, REPAIR_RESULT, WATCH_SIEGE, WATCH_WAVE2,
	WALK_TO_GATE, READ_SCROLL, FULL_REPAIR, CARD_RISE, CARD_MORE, SWAP_AGAIN,
	COUNTDOWN2, TAUNT, GIFT_POTION, BROKEN_WEAPON, GIFT_SCROLL]
## Lessons of the opening the open reward drawer would hide: it shuts as they begin and stays shut
## through them, as it does through a step that takes only the click it lights.
const SHUTS_DRAWER: Array[StringName] = [FIRST_ATTACK, DASH, TAUNT]
## Steps that sell skill cards, in the order of BeginnerData.card_offers; until wave 2 is over the
## drawer stays shut outside them, so the gold a step hands over is spent on what the step is about.
const CARD_STEPS: Array[StringName] = [CARD_SKILL, CARD_PASSIVE, CARD_TOWER]
## The cards lesson of the beginner run, in order. It stops the fight the first time the gold pays for a
## card in a break between waves, from the first countdown on, and is learned as a whole (LESSON_CARDS).
const CARD_LESSON: Array[StringName] = [CARD_RISE, CARD_SKILL, CARD_PASSIVE, CARD_TOWER, WATCH_TOWER]
## Steps of the beginner run each account sees once. Done in an earlier run, a step only keeps the run
## going: nothing is shown, lit, frozen or held back.
## A step is learned only once it is over: a run left in the middle of one teaches it again.
const ONCE_STEPS: Array[StringName] = [MOVE, BUILD_ARROW, BUILD_CANNON, BUILD_REST, LEAVE_TOWN, COUNTDOWN,
	WATCH_WAVE1, WAIT_ENEMY, FIRST_ATTACK, DASH, ATTACK, COUNTDOWN2, WATCH_WAVE2, WAIT_CRY, TAUNT, CALL_WAVE]
## Of those, the ones that end at once when done before; the others wait for the fight. The wait for the dash
## is not learned itself: it goes with the dash it leads to (BeginnerRun._set_quiet).
const ONCE_SKIPPED: Array[StringName] = [MOVE, BUILD_ARROW, BUILD_CANNON, BUILD_REST, FIRST_ATTACK, WAIT_DASH, DASH, TAUNT,
	CALL_WAVE]
## Of those, the ones a real run never shows any more, as if done before: the break before wave 2 runs
## on its clock and the call has its reminder instead.
const ALWAYS_QUIET: Array[StringName] = [COUNTDOWN2, CALL_WAVE]
## Steps of the beginner run that go on with the fight: nothing stops, nothing is lit, the keys stay
## free. The attack shows its key for a moment; the dash and the Battlecry are only handed over.
const ON_THE_MOVE: Array[StringName] = [FIRST_ATTACK, DASH, TAUNT]
## The tower each guided placement takes, on the slots BeginnerStage.guided_slots gives.
const BUILDS := {BUILD_ARROW: &"arrow", BUILD_CANNON: &"cannon"}
## Steps inside the quarter that are not about its stalls: nothing leads to them or opens them. In the
## beginner run only the build lesson shuts them (BeginnerPointer).
const NO_STALLS: Array[StringName] = [MOVE, BUILD_ARROW, BUILD_CANNON, BUILD_REST, LEAVE_TOWN, DRINK, DRINK_PAUSE, SECOND_DRINK, SMITHY_DONE, WEAPON_ARRIVAL, WALL_DAMAGE, PARTIAL_DAMAGE, FULL_HP, REPAIR_RESULT,
	WATCH_SIEGE, DEFEND_OUT, LEAVE_AGAIN]
## Steps that only show something; they end by themselves.
const SCENES: Array[StringName] = [WATCH_WAVE1, WATCH_TOWER, WATCH_SIEGE, WALL_DAMAGE, PARTIAL_DAMAGE, WATCH_WAVE2,
	WALK_TO_GATE, WHEEL_DONE, TAP_DONE, CARD_RISE]
## Steps of wave 2, played while its enemies stand still; dropped should the wave be cleared anyway.
const WAVE2: Array[StringName] = [WALK_TO_GATE, READ_SCROLL, FULL_REPAIR, FULL_HP, LEAVE_AGAIN]
## Steps that walk through the gate: an arrow leads there.
const GATE_STEPS: Array[StringName] = [LEAVE_TOWN, ENTER_TOWN, DEFEND_OUT, LEAVE_AGAIN, LOOT_TOWN]


## The parts of the progress bar on the hint card.
const CHAPTERS: Array[Array] = [
	[MOVE, BUILD_ARROW, BUILD_CANNON, BUILD_REST, LEAVE_TOWN],
	[COUNTDOWN, WATCH_WAVE1, WAIT_ENEMY, FIRST_ATTACK, WAIT_DASH, DASH, ATTACK],
	[CARD_RISE, CARD_SKILL, CARD_PASSIVE, CARD_TOWER, WATCH_TOWER],
	[WATCH_SIEGE, CLEAR_SIEGE, GIFT_MITHRIL],
	[COUNTDOWN2, WATCH_WAVE2, WAIT_CRY, TAUNT],
	[WHEEL_SWAP, WHEEL_DONE, TAP_SWAP, TAP_DONE, CALL_WAVE],
]


## The chapter a step belongs to, from 0; -1 for none.
static func chapter_of(step: StringName) -> int:
	for i in CHAPTERS.size():
		if CHAPTERS[i].has(step):
			return i
	return -1


## The camera tip is part of the opening but outside ORDER.
static func is_basic(step: StringName) -> bool:
	var index := ORDER.find(step)
	return step == VIEW or (index >= 0 and index <= ORDER.find(OPENING_END))


static func next(step: StringName, in_practice := false) -> StringName:
	var order := PRACTICE_ORDER if in_practice else ORDER
	var index := order.find(step) + 1
	return order[index] if index < order.size() else OFF


## True when step comes before other in the run. A lesson in a fight counts as the step it stops.
static func is_before(step: StringName, other: StringName) -> bool:
	var at := FREE if ASIDES.has(step) else step
	return ORDER.find(at) < ORDER.find(other)


static func allows(step: StringName, action: StringName) -> bool:
	if not HELD.has(action) or not KEYS.has(step):
		return true
	return (KEYS[step] as Array).has(action)
