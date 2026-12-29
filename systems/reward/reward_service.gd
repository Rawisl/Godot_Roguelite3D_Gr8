class_name RewardService
extends Node
## Uses the run's skill state from RunState, or a local one when no RunState is in the tree, and keeps
## the three reward cards that always sit on the HUD: two active cards and one passive card from the
## reward pool, drawn with the rarity odds of the commander level (RewardOfferGenerator).
## Taking a card pays its price in gold (free picks from the meta shop cover the low tiers) and a new set of three comes at once. A reroll pays the reroll
## price of the commander level for a new set. A card whose slot group is full swaps out the held skill the player chose.
## The reward cards on the HUD talk to it through EventBus only. The public functions are for tests,
## the cheat panel and internal use.

@export var pool: RewardPool
@export var config: RewardConfig = preload("res://data/config/reward_config.tres")

## Keeps the draws of the players of a co-op run apart from each other.
const SEAT_SEED := 7919

var state := RunSkillState.new()
var _offer: Array[Dictionary] = []

## In a guided set: any active skill of rank C, one the set before did not show when there is one.
const ANY_ACTIVE := &"ANY_ACTIVE"

## Sets the beginner run shows in place of the drawn ones, one per pick (BeginnerData.card_offers);
## empty in a normal run.
var _guided: Array[Dictionary] = []
var _guided_rerolls := 0
var free_practice := false
var _guided_seen: Array[StringName] = []

func _ready() -> void:
	add_to_group(&"reward_service")
	_use_run_state_skills()
	if pool == null:
		push_warning("RewardService has no reward pool")
	EventBus.run_started.connect(_on_run_started)
	EventBus.reward_offer_requested.connect(_on_offer_requested)
	EventBus.reward_pick_requested.connect(_on_pick_requested)
	EventBus.reward_swap_requested.connect(_on_swap_requested)
	EventBus.reward_reroll_requested.connect(_on_reroll_requested)
	EventBus.skill_grant_requested.connect(_on_grant_requested)
	EventBus.level_up.connect(_on_level_up)

func get_catalog() -> Array[SkillData]:
	if pool == null:
		var empty: Array[SkillData] = []
		return empty
	return pool.skills

func get_current_offer() -> Array[Dictionary]:
	return _offer

## The commander level the odds and the reroll price are read at; 1 before the first level.
func get_level() -> int:
	var tracker := get_tree().get_first_node_in_group(&"xp_tracker") if is_inside_tree() else null
	var level: Variant = tracker.get(&"commander_level") if tracker != null else null
	return maxi(1, int(level) if level != null else 1)

## Odds of C, B, A, S in percent at the commander level.
func get_odds() -> PackedFloat32Array:
	return config.odds_at(get_level()) if config != null else PackedFloat32Array()

## The reroll price of the commander level.
func get_reroll_price() -> int:
	return config.reroll_price(get_level()) if config != null and not free_practice else 0

## Shows these sets one after the other, then goes back to the usual draw.
func start_guided_offers(offers: Array[Dictionary]) -> void:
	_guided = offers.duplicate()
	_open_guided_set()
	refresh_offer()

func stop_guided_offers() -> void:
	if _guided.is_empty():
		return
	_guided.clear()
	refresh_offer()

## Guided sets still to be picked from, the one on the table among them; 0 in a normal run.
func guided_left() -> int:
	return _guided.size()

## The only card of the guided set that can be taken, empty for any.
func guided_allow() -> StringName:
	return _guided[0].get("allow", &"") if not _guided.is_empty() else &""

## False when the guided set on the table allows no more rerolls.
func can_reroll() -> bool:
	return _guided.is_empty() or _guided_rerolls > 0

func _open_guided_set() -> void:
	_guided_seen.clear()
	_guided_rerolls = int(_guided[0].get("rerolls", 0)) if not _guided.is_empty() else 0

func _draw_guided(rng: RandomNumberGenerator) -> Array[Dictionary]:
	var cards: Array[Dictionary] = []
	var taken: Array[StringName] = []
	for id: StringName in _guided[0].get("cards", []):
		var data := _draw_any_active(taken, rng) if id == ANY_ACTIVE else find_card_data(id)
		if data == null:
			continue
		taken.append(data.id)
		var card := RewardOfferGenerator.make_card(state, data, config.tier_of(data.id), config)
		if _guided[0].get("free", false):
			card.price = 0
		cards.append(card)
	return cards

func _draw_any_active(taken: Array[StringName], rng: RandomNumberGenerator) -> SkillData:
	var left: Array[SkillData] = []
	for data in get_catalog():
		if data.kind != SkillData.Kind.ACTIVE or taken.has(data.id) or config.tier_of(data.id) != 0:
			continue
		if RewardOfferGenerator.can_offer(state, data, _tower_levels()):
			left.append(data)
	var fresh := left.filter(func(data: SkillData) -> bool: return not _guided_seen.has(data.id))
	if not fresh.is_empty():
		left.assign(fresh)
	return left[rng.randi_range(0, left.size() - 1)] if not left.is_empty() else null

## The active slot a card won in the run goes into without pushing another skill out: its own when the skill is held at a
## lower tier, else a free one. -1 when there is none.
func open_slot_for(card_id: StringName) -> int:
	var skill := SkillCard.skill_of(card_id)
	var own := state.active.find(skill)
	if own != -1:
		return own if state.get_tier(skill) < SkillCard.tier_of(card_id) else -1
	return state.free_slot_index(SkillData.Kind.ACTIVE)

## Puts a card won in the run into this active slot, free and counted as no pick; another skill held there leaves. The
## set on the table stays, unless it offers the same skill.
func take_won(card_id: StringName, slot_index: int) -> void:
	var data := find_card_data(SkillCard.skill_of(card_id))
	if _put(data, slot_index, 1, SkillCard.tier_of(card_id)).is_empty():
		return
	if not _find_card(data.id).is_empty():
		refresh_offer()

## Draws the set for the current picks and rerolls and sends it with the reroll price. Same state and
## seed give the same cards, so a reload shows the set the player had.
func refresh_offer() -> Array[Dictionary]:
	var rng := RewardOfferGenerator.make_rng(_run_seed(), state.picks_used, state.rerolls_used)
	_offer = _draw_guided(rng) if not _guided.is_empty() \
			else RewardOfferGenerator.generate(state, _drawable(), rng, get_level(), config, _tower_levels())
	if free_practice:
		for card in _offer:
			card.price = 0
	EventBus.reward_offered.emit(_offer, 0)
	EventBus.reward_reroll_price_changed.emit(get_reroll_price())
	EventBus.reward_odds_changed.emit(get_odds())
	_tell_table()
	return _offer

## Co-op: the tower cards come out of one pool, so what the others have on their tables is left out.
func _drawable() -> Array[SkillData]:
	return get_catalog().filter(func(data: SkillData) -> bool: return data == null or CoopMode.may_draw(data.id))

## Co-op: tells the server which tower cards lie here now. It takes them out of the pool, or refuses one that
## somebody else was faster with (CoopGuestRun draws again then).
func _tell_table() -> void:
	if not CoopMode.is_client():
		return
	var table := 0
	for card in _offer:
		var index := TowerCards.ALL.find(card["id"])
		if index >= 0:
			table |= 1 << index
	CoopMode.ask(CoopProtocol.Ask.TABLE, table)

## Pays the reroll price for a new set. False when the gold is short.
func reroll() -> bool:
	if not can_reroll():
		return false
	if not _try_pay(get_reroll_price()):
		return false
	state.rerolls_used += 1
	if not _guided.is_empty():
		_guided_rerolls -= 1
		_guided_seen.assign(_offer.map(func(card: Dictionary) -> StringName: return card.id))
	refresh_offer()
	return true

## Takes one card of the set. slot_index is only read when the card needs a slot and its group is
## full: the held skill in that slot leaves. False, with nothing paid, when the card is not in the
## set, the gold is short, the card cannot be taken now, or the chosen slot holds a skill whose effect
## is still running.
func pick(card_id: StringName, slot_index: int = -1) -> bool:
	if guided_allow() != &"" and guided_allow() != card_id:
		return false
	var card := _find_card(card_id)
	var data := card.get("data") as SkillData
	if CoopMode.is_client() and card_id in TowerCards.ALL and data != null:
		return _pick_tower_card(card)
	if data == null or not RewardOfferGenerator.can_offer(state, data, _tower_levels()):
		return false
	var swap := _needs_swap(data)
	if swap and not _can_swap_into(data, slot_index):
		return false
	if not swap and not state.can_take(data):
		return false
	if not _try_pay(int(card.get("price", 0))):
		return false
	if swap:
		_take_by_swap(data, slot_index, int(card.get("tier", 0)))
	else:
		_take(data, int(card.get("tier", 0)))
	_count_pick(card)
	_emit_slots()
	refresh_offer()
	return true

## Co-op: the towers belong to everybody, so the server raises them. A card that has nothing left to raise by now
## (its tower fell, or is at its top level) is paid for all the same and does nothing. None is sold while the server
## cannot hear of it.
func _pick_tower_card(card: Dictionary) -> bool:
	if not CoopMode.is_heard():
		return false
	if not _try_pay(int(card.get("price", 0))):
		return false
	var data := card["data"] as SkillData
	if not RewardOfferGenerator.can_offer(state, data, _tower_levels()):
		EventBus.alert_requested.emit(int(Enums.AlertTier.T2), &"alert.tower_card_wasted", {})
	EventBus.reward_picked.emit(data.id, &"STAT", int(card.get("next_level", 1)))
	_count_pick(card)
	refresh_offer()
	return true

## Counts the pick; a card that cost nothing uses up one free pick.
func _count_pick(card: Dictionary) -> void:
	state.picks_used += 1
	_guided.pop_front()
	_open_guided_set()
	if int(card.get("price", 0)) == 0:
		state.free_picks_used += 1

## A slotted card that is not held while every slot of its group is taken.
func _needs_swap(data: SkillData) -> bool:
	if not data.is_slotted():
		return false
	if state.active.has(data.id) or state.passive.has(data.id):
		return false
	return state.free_slot_index(data.kind) == -1

func _can_swap_into(data: SkillData, slot_index: int) -> bool:
	var group := state.active if data.kind == SkillData.Kind.ACTIVE else state.passive
	if slot_index < 0 or slot_index >= group.size():
		return false
	if data.kind != SkillData.Kind.ACTIVE:
		return true
	return not is_slot_locked(slot_index)

## True while the active skill in this slot still has its effect on the field: it cannot be swapped out.
func is_slot_locked(slot_index: int) -> bool:
	var runner := get_tree().get_first_node_in_group(&"skill_runner") if is_inside_tree() else null
	return runner != null and runner.has_method(&"is_effect_running") and runner.is_effect_running(slot_index)

func _take(data: SkillData, tier: int) -> void:
	var is_new := state.get_level(data.id) == 0
	var result := state.take(data)
	if is_new:
		state.tiers[data.id] = tier
	EventBus.reward_picked.emit(data.id, result["slot_kind"], result["new_level"])

## The pushed out skill leaves first, then the new one is granted into its slot, then reward_picked
## goes out, so the skill runner has the new skill in its slot before reward_picked reaches it.
func _take_by_swap(data: SkillData, slot_index: int, tier: int) -> void:
	var result := state.swap_in(data, slot_index)
	state.tiers[data.id] = tier
	var kind: StringName = result["slot_kind"]
	var removed: StringName = result["removed"]
	if removed != &"":
		EventBus.skill_removed.emit(removed, kind)
	EventBus.skill_granted.emit(data.id, kind, result["new_level"], slot_index)
	if data.kind == SkillData.Kind.ACTIVE and removed != &"":
		EventBus.skill_swapped.emit(data.id, slot_index)
	EventBus.reward_picked.emit(data.id, kind, result["new_level"])

## Gives a card without paying or using a pick (cheat panel). A slotted card goes to slot_index of its
## group and pushes out the skill that was there; the same card in another slot moves. A stat
## card goes up by one, capped at its maximum; a held card keeps its tier, a new one takes the tier of
## its card (the low tier of the pair for an active skill). Stat cards ignore slot_index. Returns {"slot_kind", "slot_index", "new_level"},
## {} when slot_index is out of range. The set is drawn again from the new state.
## level > 0 sets the card to that level instead of one level up.
## tier >= 0 sets the skill's tier (the training room's tier question) instead of keeping or taking
## the card's own.
func grant(data: SkillData, slot_index: int, level := 0, tier := -1) -> Dictionary:
	var result := _put(data, slot_index, level, tier)
	if not result.is_empty():
		refresh_offer()
	return result

func _put(data: SkillData, slot_index: int, level: int, tier: int) -> Dictionary:
	if data == null:
		return {}
	var kind := StringName(SkillData.Kind.keys()[data.kind])
	var new_level := mini(state.get_level(data.id) + 1, data.get_max_level())
	if level > 0:
		new_level = clampi(level, 1, data.get_max_level())
	if data.is_slotted():
		var group := state.active if data.kind == SkillData.Kind.ACTIVE else state.passive
		if slot_index < 0 or slot_index >= group.size():
			return {}
		var replaced := group[slot_index]
		if replaced != &"" and replaced != data.id:
			group[slot_index] = &""
			state.levels.erase(replaced)
			state.tiers.erase(replaced)
			EventBus.skill_removed.emit(replaced, kind)
		var old_index := group.find(data.id)
		if old_index != -1:
			group[old_index] = &""
		group[slot_index] = data.id
	else:
		slot_index = -1
	if tier >= 0:
		state.tiers[data.id] = tier
	elif not state.tiers.has(data.id):
		state.tiers[data.id] = config.tier_of(data.id) if config != null else 0
	state.levels[data.id] = new_level
	EventBus.skill_granted.emit(data.id, kind, new_level, slot_index)
	_emit_slots()
	return {"slot_kind": kind, "slot_index": slot_index, "new_level": new_level}

## Looks in the reward pool first, then in the skills the runner knows that the pool does not hold.
func find_card_data(card_id: StringName) -> SkillData:
	for data in get_catalog() + SkillRunner.SKILLS:
		if data != null and data.id == card_id:
			return data
	return null

func _find_card(card_id: StringName) -> Dictionary:
	for card in _offer:
		if card.get("id") == card_id:
			return card
	return {}

## True when price is 0, or the gold manager had it and took it.
func _try_pay(price: int) -> bool:
	if free_practice:
		return true
	if price <= 0:
		return true
	var gold := get_tree().get_first_node_in_group(&"gold_manager") as GoldManager if is_inside_tree() else null
	return gold != null and gold.try_spend(price)

## True when the card of this id could be taken now: a tower upgrade needs a tower of its kind.
func can_offer_id(card_id: StringName) -> bool:
	var data := find_card_data(card_id)
	return data != null and RewardOfferGenerator.can_offer(state, data, _tower_levels())

## Levels of the standing towers by type, for the tower cards; empty without a BuildService.
func _tower_levels() -> Dictionary:
	var service := get_tree().get_first_node_in_group(&"build_service") as BuildService if is_inside_tree() else null
	return service.get_tower_levels() if service != null else {}

## The set on the table is sent again; an empty table (a new run, a reload) draws one.
func _on_offer_requested() -> void:
	if _offer.is_empty():
		refresh_offer()
		return
	if free_practice:
		for card in _offer:
			card.price = 0
	EventBus.reward_offered.emit(_offer, 0)
	EventBus.reward_reroll_price_changed.emit(get_reroll_price())
	EventBus.reward_odds_changed.emit(get_odds())

func _on_pick_requested(card_id: StringName, _kind: StringName, _level: int) -> void:
	pick(card_id)

func _on_swap_requested(card_id: StringName, slot_index: int) -> void:
	pick(card_id, slot_index)

func _on_reroll_requested() -> void:
	reroll()

func _on_grant_requested(card_id: StringName, slot_index: int) -> void:
	grant(find_card_data(card_id), slot_index)

## The reroll price and the odds follow the level; the set on the table stays.
func _on_level_up(_new_level: int, _pending: int) -> void:
	EventBus.reward_reroll_price_changed.emit(get_reroll_price())
	EventBus.reward_odds_changed.emit(get_odds())

## Switches to the skill state of the RunState in the tree. RunState may be ready after this node,
## so run_started calls it again. Without a RunState the local state stays.
func _use_run_state_skills() -> void:
	if not is_inside_tree():
		return
	var run_state := get_tree().get_first_node_in_group(&"run_state")
	if run_state == null:
		return
	var shared := run_state.get(&"skill_state") as RunSkillState
	if shared != null:
		state = shared

## The towers and the XP tracker may be set up later in the same frame, so the first set is drawn
## once the frame is over.
func _on_run_started() -> void:
	_use_run_state_skills()
	state.reset()
	_guided.clear()
	_offer = []
	_emit_slots()
	refresh_offer.call_deferred()

## Tells the HUD and the reward cards what sits in the slots. levels holds only the ids in a slot.
## The tiers go first, so a cell knows the ring colour when its skill arrives.
func _emit_slots() -> void:
	var levels: Dictionary = {}
	var tiers: Dictionary = {}
	for id in state.active + state.passive:
		if id != &"":
			levels[id] = state.get_level(id)
			tiers[id] = state.get_tier(id, config.tier_of(id) if config != null else 0)
	EventBus.skill_tiers_changed.emit(tiers)
	EventBus.skill_slots_changed.emit(state.active.duplicate(), state.passive.duplicate(), levels)

## Reads run_seed from RunState first, then from the wave manager; 0 when neither is in the tree.
func _run_seed() -> int:
	var run_state := get_tree().get_first_node_in_group(&"run_state")
	if run_state != null:
		return int(run_state.get(&"run_seed")) + CoopMode.seat * SEAT_SEED
	var node := get_tree().get_first_node_in_group(&"wave_manager")
	if node == null:
		return 0
	var value: Variant = node.get(&"run_seed")
	return int(value) if value != null else 0
