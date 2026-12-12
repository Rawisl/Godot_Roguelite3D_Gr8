class_name BeginnerRun
extends Node
## The beginner run: the first run of a new account is a real run, recorded like any other, whose
## waves 1 to BeginnerData.last_wave are guided. Wave 1 has its own units and no clock, the others are
## the real waves with a thinner boss, and the steps of BeginnerSteps teach the game while they are
## played. Clearing the last guided wave marks the account (SaveManager.mark_beginner_done); the run then goes on as the real one.
## A step is done when the game shows it is, however the player got there, so one done early is
## passed at once. Skipping drops the guide for this run; the last guided wave still has to be cleared.
## The lessons that wait for something to happen (BeginnerSteps.LATE_LESSONS) come once per account:
## one the beginner run never came to stays open, and shows up in a later run when its time comes.

signal step_changed(step: StringName)
## The card shown over the step around the first fall: BeginnerSteps.REVIVE_* or empty.
signal overlay_changed(overlay: StringName)

## The player tried the shut gate while the scroll is taught.
signal gate_tried

const GROUP := &"beginner_run"
## Real seconds between two answers to a try at the shut gate.
const TRY_COOLDOWN := 2.0
## Real seconds the card about the waiting buff stays before the boss weapon may take its place.
const BUFF_READ := 5.0
## Real seconds the weapon lessons wait for the boss weapon before they are passed over.
const WEAPON_WAIT := 1.0
## From this wave on the speed button always works.
const SPEED_FROM_WAVE := 3
## Real seconds the player fights on their own before the lesson about the cards that rise.
const CARD_WAIT := 4.0
## Key of a late lesson among the guide pages the account has seen.
const SEEN_KEY := "beginner/%s"

@export var wave_manager: WaveManager
@export var run_state: RunState
@export var stage: BeginnerStage
@export var data: BeginnerData

var step: StringName = BeginnerSteps.OFF
var overlay: StringName = BeginnerSteps.OFF

## The guided waves are over: they ran to their end, were skipped, or the account is past them. Only
## the late lessons are left.
var _is_over := false
## Skipped, or the run ended: no late lesson comes either.
var _is_gone := false
## The step a lesson in the fight goes back to.
var _back: StringName = BeginnerSteps.OFF
## Whether the scene of the step that runs has played to its end.
var _scene_over := false
var _walked := 0.0
var _last_position := Vector3.INF
var _dashed := false
var _drunk := 0
var _cast := false
var _repaired := false
## The character panel was opened and shut again.
var _character_read := false
var _arrived := false
var _weapon: StringName = &""
var _striker: Enemy
## The slots of the guided placements, in order.
var _slots: Array[Slot] = []
var _fell_once := false
var _buff_told := false
var _buff_told_at := INF
var _pick_at := INF
## When the last guided wave was cleared, in pausable real time.
var _cleared_at := INF
var _was_at_gate := false
var _tried_at := -INF
## When the player was first left on their own, in pausable real time.
var _free_since := INF
## The player knows how to buy a card in the fight.
var _card_told := false
## The player knows the speed button.
var _speed_told := false
## Units wave 1 began with.
var _wave_size := 0
## The next wave can be called early.
var _can_call := false
## When the word about that goes, in pausable real time.
var _call_until := INF
## A card was taken since the lesson that runs began.
var _picked := false
## The choice of the skill to give up is on screen.
var _swapping := false


func _enter_tree() -> void:
	# Before the wave manager is ready: it builds wave 1 from its script there.
	if not run_state.is_beginner:
		return
	wave_manager.wave_script = WaveScript.merged(data.wave_script, wave_manager.wave_script, data.own_waves)
	wave_manager.guided_last_wave = data.own_waves
	wave_manager.guided_boss_wave = data.last_wave
	wave_manager.guided_boss_hp_mult = data.boss_hp_mult
	wave_manager.clock_held = true


func _ready() -> void:
	set_process(false)
	stage.data = data
	if not run_state.is_beginner and not run_state.has_late_lessons:
		return
	add_to_group(GROUP)
	if run_state.is_beginner:
		wave_manager.hazard_trial.guided_wave = data.last_wave
	_is_over = not run_state.is_beginner
	# After the commander and the cards have reset themselves on the same signal.
	EventBus.run_started.connect(_begin, CONNECT_DEFERRED)
	EventBus.run_ended.connect(_stop.unbind(2))
	EventBus.wave_cleared.connect(_on_wave_cleared)
	EventBus.weapon_gained.connect(_on_weapon_gained)
	EventBus.time_scale_changed.connect(_on_time_scale_changed)
	EventBus.potion_used.connect(func() -> void: _drunk += 1)
	EventBus.skill_cast.connect(func(_id: StringName, _slot: int, _level: int, _at: Vector3, _radius: float) -> void: _cast = true)
	EventBus.fortress_repaired.connect(func(_amount: int, _left: int) -> void: _repaired = true)
	EventBus.scroll_travel_arrived.connect(func() -> void: _arrived = true)
	EventBus.commander_died.connect(_on_commander_died)
	EventBus.revive_buff_picked.connect(_on_buff_picked)
	EventBus.commander_revived.connect(_on_commander_revived)
	EventBus.town_state_changed.connect(_on_town_state_changed)
	EventBus.reward_picked.connect(_on_reward_picked)
	EventBus.next_wave_available_changed.connect(func(available: bool) -> void: _can_call = available)


func is_active() -> bool:
	return step != BeginnerSteps.OFF or overlay != BeginnerSteps.OFF


## True once only the late lessons are left, in this run or from its start.
func is_late() -> bool:
	return _is_over


func allows(action: StringName) -> bool:
	return BeginnerSteps.allows(step, action)


func holds_clicks() -> bool:
	return overlay == BeginnerSteps.OFF and BeginnerSteps.CLICKS_HELD.has(step)


## The weapon the guided boss left, empty before that.
func get_boss_weapon() -> StringName:
	return _weapon


## True once the account has come to this late lesson, in whatever run.
static func is_learned(lesson: StringName) -> bool:
	return SaveManager.has_seen_guide_page(SEEN_KEY % lesson)


static func _mark_learned(lesson: StringName) -> void:
	SaveManager.mark_guide_page_seen(SEEN_KEY % lesson)


## True while something is being explained, or is about to be: nothing else may come up over it.
func is_busy() -> bool:
	return overlay != BeginnerSteps.OFF or _pick_at != INF or (step != BeginnerSteps.OFF and step != BeginnerSteps.FREE)


## True when the guide of the tree is busy explaining.
static func is_explaining(tree: SceneTree) -> bool:
	var run := find(tree)
	return run != null and run.is_busy()


static func find(tree: SceneTree) -> BeginnerRun:
	return tree.get_first_node_in_group(GROUP) as BeginnerRun


## True when the guide of the tree holds the action back.
static func holds(tree: SceneTree, action: StringName) -> bool:
	var run := find(tree)
	return run != null and not run.allows(action)


## The reward drawer stays shut until the card steps, and after them until the player is on their own.
static func holds_drawer(tree: SceneTree) -> bool:
	var run := find(tree)
	if run == null or run._is_over:
		return false
	if not run.is_active():
		return true
	return BeginnerSteps.is_before(run.step, BeginnerSteps.FREE) and not BeginnerSteps.CARD_STEPS.has(run.step)


## True while the guide leads from step to step, until the player is on their own in wave 2. Nothing
## else asks for their attention then.
static func is_leading(tree: SceneTree) -> bool:
	var run := find(tree)
	return run != null and not run._is_over and run.is_active() and BeginnerSteps.is_before(run.step, BeginnerSteps.FREE)


## True for a card the lesson in the fight does not ask for.
static func refuses_card(tree: SceneTree, card: Dictionary) -> bool:
	var run := find(tree)
	return run != null and run.sells_one_card() and not run.wants_card(card)


## The reroll would spend the gold the lesson needs.
static func refuses_reroll(tree: SceneTree) -> bool:
	var run := find(tree)
	return run != null and run.sells_one_card()


## The drawer tells this as it asks for the skill a card takes the place of.
static func notice_swap_open(tree: SceneTree, card: Dictionary) -> void:
	var run := find(tree)
	if run == null:
		return
	run._swapping = true
	if card.get("kind") == &"ACTIVE" and not is_learned(BeginnerSteps.LESSON_SWAP) and run._can_teach():
		_mark_learned(BeginnerSteps.LESSON_SWAP)
		run._start_aside(BeginnerSteps.SWAP_CANCEL)


static func notice_swap_shut(tree: SceneTree) -> void:
	var run := find(tree)
	if run != null:
		run._swapping = false


## The held skills cannot be picked while backing out is taught.
static func holds_swap(tree: SceneTree) -> bool:
	var run := find(tree)
	return run != null and run.step == BeginnerSteps.SWAP_CANCEL


## Drops the guide where it stands and lets the wave clock go on from here.
func skip() -> void:
	if not is_active():
		return
	var was_held := wave_manager.clock_held
	_stop()
	if not was_held or wave_manager.wave_state != Enums.WaveState.PREP:
		return
	var seconds := GameConfig.post_boss_prep
	if wave_manager.waves_cleared == 0:
		seconds = GameConfig.opening_countdown
	elif wave_manager.waves_cleared >= data.last_wave:
		seconds = data.free_time_after_repair
	wave_manager.restart_prep_clock(seconds)


## Runs before the HUD and the commander read the key, so a held back key never reaches them.
func _input(event: InputEvent) -> void:
	if not is_active() or event is InputEventMouse:
		return
	if step == BeginnerSteps.READ_SCROLL and event.is_action_pressed(&"interact") and stage.town().is_near_gate():
		_try_gate()
	if step == BeginnerSteps.DASH and stage.is_fight_frozen() and event.is_action_pressed(&"dodge"):
		# The commander stood still with the rest, so the key is handed to it once it moves again.
		get_viewport().set_input_as_handled()
		stage.unfreeze()
		stage.commander().get(&"_cmd_input").register_press(&"dodge")
		return
	# A key let go always gets through, so nothing it started stays on.
	for action in BeginnerSteps.HELD:
		if event.is_action_pressed(action, true) and not allows(action):
			get_viewport().set_input_as_handled()
			return


func _begin() -> void:
	if not run_state.is_beginner:
		_wait_for_lessons()
		return
	stage.put_in_town()
	stage.protect()
	stage.weaken_hero()
	_slots = stage.guided_slots()
	# A tower built before its step is the right one too.
	stage.builds().guide_placement(_slots[0].slot_id, BeginnerSteps.BUILDS[BeginnerSteps.BUILD_ARROW])
	_go(BeginnerSteps.MOVE)
	set_process(true)


func _process(_delta: float) -> void:
	_watch_commander()
	if step == BeginnerSteps.READ_SCROLL:
		# Walking up to it counts as a try too: a phone shows no button for a gate that is shut.
		var at_gate := stage.town().is_near_gate()
		if at_gate and not _was_at_gate:
			_try_gate()
		_was_at_gate = at_gate
	if TimeManager.pausable_real_time >= _pick_at:
		_pick_at = INF
		_explain_first_pick()
	if step in [BeginnerSteps.BUY_POTIONS, BeginnerSteps.BUY_SCROLL, BeginnerSteps.FULL_REPAIR]:
		# Whatever else was bought meanwhile, the rest of the list stays within reach.
		stage.ensure_gold(_shopping_price())
	if step == BeginnerSteps.SMITHY:
		# Mithril also pays the Fortress repair, so it may be spent before the weapon is mended.
		stage.ensure_mithril(run_state.repair_full_cost(_weapon))
	_look_for_lesson()
	while step != BeginnerSteps.OFF and _is_done():
		var next := _next_step()
		if BeginnerSteps.ASIDES.has(step) and not BeginnerSteps.ASIDES.has(next):
			_end_aside()
		else:
			_go(next)


#region Lessons in the fight
## After the guided waves only the late lessons are left to watch for.
func _wait_for_lessons() -> void:
	# The lesson about changing weapons needs the first boss weapon in the pack.
	run_state.equips_boss_drop = is_learned(BeginnerSteps.LESSON_WEAPON)
	set_process(not BeginnerSteps.LATE_LESSONS.all(is_learned))


## True while the player is on their own in a fight that can be stopped.
func _can_teach() -> bool:
	var hero := stage.commander()
	if _is_gone or is_busy() or (step != BeginnerSteps.FREE and not (step == BeginnerSteps.OFF and _is_over)):
		return false
	return hero != null and not hero.get(&"is_dead") and not hero.call(&"is_in_hazard_room") \
			and wave_manager.wave_state != Enums.WaveState.BOSS_INTRO and not TimeManager.is_paused


func _look_for_lesson() -> void:
	if step == BeginnerSteps.ATTACK and _is_speed_due():
		# The fight goes on: the enemies are still far.
		_back = step
		_go(BeginnerSteps.SPEED_UP)
		return
	if not _can_teach():
		return
	if step == BeginnerSteps.FREE and _is_card_due():
		_start_aside(BeginnerSteps.CARD_RISE)
	elif step == BeginnerSteps.OFF and _weapon != &"" and wave_manager.wave_state == Enums.WaveState.PREP \
			and not is_learned(BeginnerSteps.LESSON_WEAPON):
		_go(BeginnerSteps.WHEEL_SWAP)


## The first time the gold pays for a skill card while the drawer is shut.
func _is_card_due() -> bool:
	if _card_told or wave_manager.current_wave >= data.last_wave or wave_manager.wave_state != Enums.WaveState.COMBAT:
		return false
	if TimeManager.pausable_real_time - _free_since < CARD_WAIT or stage.town().in_town:
		return false
	var drawer := get_tree().get_first_node_in_group(&"reward_drawer")
	return drawer != null and not drawer.get(&"opened") and _has_card(false)


## The first units of wave 1 are dead and the rest are still far away.
func _is_speed_due() -> bool:
	if _speed_told or overlay != BeginnerSteps.OFF or wave_manager.wave_state != Enums.WaveState.COMBAT:
		return false
	var foes := stage.living_enemies()
	if foes.is_empty() or foes.size() + wave_manager.spawn_queue.size() >= _wave_size:
		return false
	return stage.nearest_enemy_distance() > data.speed_up_from


## The speed button works where it is taught and while the player is on their own.
func _allows_speed() -> bool:
	return _is_over or wave_manager.current_wave >= SPEED_FROM_WAVE or step == BeginnerSteps.FREE \
			or BeginnerSteps.ASIDES.has(step) or (step == BeginnerSteps.ATTACK and _speed_told)


func _start_aside(lesson: StringName) -> void:
	_back = step
	stage.freeze_fight()
	_go(lesson)


func _end_aside() -> void:
	stage.unfreeze()
	step = _back
	step_changed.emit(step)


## True while the drawer sells only what a lesson in the fight asks for.
func sells_one_card() -> bool:
	return step == BeginnerSteps.CARD_MORE or step == BeginnerSteps.SWAP_AGAIN


func wants_card(card: Dictionary) -> bool:
	return _is_skill_for(card, step == BeginnerSteps.SWAP_AGAIN)


## An active skill the gold pays for, that takes the place of a held one or does not.
func _is_skill_for(card: Dictionary, swaps: bool) -> bool:
	return card.get("kind") == &"ACTIVE" and bool(card.get("needs_slot", false)) == swaps \
			and int(card.get("price", 0)) <= stage.gold().gold


func _has_card(swaps: bool) -> bool:
	return stage.rewards().get_current_offer().any(_is_skill_for.bind(swaps))


func _on_reward_picked(_id: StringName, kind: StringName, _level: int) -> void:
	_picked = true
	if step == BeginnerSteps.FREE and kind == &"ACTIVE":
		_card_told = true
#endregion


## Nothing about a fall is left to say, or it was up long enough to be read.
func _is_fall_told() -> bool:
	if stage.commander().get(&"is_dead") or _pick_at != INF:
		return false
	if overlay == BeginnerSteps.REVIVE_BUFF:
		return TimeManager.pausable_real_time - _buff_told_at >= BUFF_READ
	return overlay == BeginnerSteps.OFF


func _try_gate() -> void:
	if TimeManager.pausable_real_time - _tried_at < TRY_COOLDOWN:
		return
	_tried_at = TimeManager.pausable_real_time
	EventBus.alert_requested.emit(int(Enums.AlertTier.T2), &"hud.town.locked", {})
	gate_tried.emit()


func _watch_commander() -> void:
	var hero := stage.commander()
	if hero == null:
		return
	if step == BeginnerSteps.MOVE and _last_position.is_finite():
		_walked += hero.global_position.distance_to(_last_position)
	_last_position = hero.global_position
	# Only the dodge the lesson asks for, once the fight moves again.
	if step == BeginnerSteps.DASH and not stage.is_fight_frozen() and bool(hero.get(&"is_dodging")):
		_dashed = true


func _next_step() -> StringName:
	if step == BeginnerSteps.CARD_RISE:
		return BeginnerSteps.CARD_MORE
	if step == BeginnerSteps.SWAP_CANCEL:
		return BeginnerSteps.SWAP_AGAIN
	if step == BeginnerSteps.SWAP_AGAIN and _swapping:
		return BeginnerSteps.SWAP_PICK
	if step == BeginnerSteps.SPEED_UP:
		return BeginnerSteps.SPEED_WAIT if TimeManager.get_time_scale() > 1 and not _is_wave_over(1) else _back
	if step == BeginnerSteps.SPEED_WAIT and TimeManager.get_time_scale() > 1 and not _is_wave_over(1):
		return BeginnerSteps.SPEED_DOWN
	if BeginnerSteps.ASIDES.has(step):
		return _back
	if step == BeginnerSteps.CAST and not _cast and not stage.living_siege().is_empty():
		# The taunt ran out before a skill was used.
		return BeginnerSteps.TAUNT
	if step == BeginnerSteps.REPAIR and not _repaired and not stage.fortress().is_full():
		# Pushed off the circle before the repair.
		return BeginnerSteps.GO_REPAIR
	if BeginnerSteps.WAVE2.has(step) and wave_manager.waves_cleared >= 2:
		return BeginnerSteps.FREE
	return BeginnerSteps.next(step)


func _is_wave_over(wave: int) -> bool:
	return wave_manager.waves_cleared >= wave and wave_manager.wave_state == Enums.WaveState.PREP


func _is_done() -> bool:
	if BeginnerSteps.WAVE2.has(step) and wave_manager.waves_cleared >= 2:
		return true
	if BeginnerSteps.SCENES.has(step):
		return _scene_over
	if BeginnerSteps.CARD_STEPS.has(step):
		return stage.rewards().guided_left() < data.card_offers.size() - BeginnerSteps.CARD_STEPS.find(step)
	var in_town := stage.town().in_town
	var bag := stage.supplies()
	match step:
		BeginnerSteps.MOVE:
			return _walked >= data.move_distance
		BeginnerSteps.BUILD_ARROW, BeginnerSteps.BUILD_CANNON:
			return not guided_slot().is_free()
		BeginnerSteps.BUILD_REST:
			return stage.builds().get_placements_left() <= 0
		BeginnerSteps.COUNTDOWN, BeginnerSteps.COUNTDOWN2:
			return wave_manager.wave_state == Enums.WaveState.COMBAT
		BeginnerSteps.LEAVE_TOWN, BeginnerSteps.DEFEND_OUT, BeginnerSteps.LEAVE_AGAIN:
			return not in_town
		BeginnerSteps.WAIT_ENEMY:
			# A swing that comes while the commander dodges misses anyway: the next one is stopped.
			return _is_wave_over(1) or (stage.find_striker() != null and not stage.commander().get(&"is_dodging"))
		BeginnerSteps.DASH:
			return _dashed
		BeginnerSteps.ATTACK:
			return _is_wave_over(1)
		BeginnerSteps.CHARACTER:
			return _character_read
		BeginnerSteps.ENTER_TOWN, BeginnerSteps.LOOT_TOWN:
			return in_town
		BeginnerSteps.BUY_POTIONS:
			return needs(TownSupplies.POTION) == 0
		BeginnerSteps.BUY_SCROLL:
			return needs(TownSupplies.SCROLL) == 0
		BeginnerSteps.DRINK:
			return _drunk >= 2 or bag.potions == 0 or stage.hero_health().hp >= stage.hero_health().max_hp
		BeginnerSteps.TAUNT:
			return stage.is_siege_taunted() or stage.living_siege().is_empty()
		BeginnerSteps.CAST:
			return _cast or not stage.is_siege_taunted()
		BeginnerSteps.CLEAR_SIEGE:
			return stage.living_siege().is_empty()
		BeginnerSteps.GO_REPAIR:
			return stage.is_on_repair_spot()
		BeginnerSteps.REPAIR:
			return _repaired or stage.fortress().is_full() or not stage.is_on_repair_spot()
		BeginnerSteps.READ_SCROLL:
			# Back in the quarter by a revive does as well.
			return _arrived or in_town or bag.scrolls == 0
		BeginnerSteps.FULL_REPAIR:
			return needs(TownSupplies.FULL_REPAIR) == 0
		BeginnerSteps.FREE:
			# The boss weapon is handed over a moment after the boss falls.
			# The card about a fall goes first.
			return _is_fall_told() and _is_wave_over(data.last_wave) \
					and (_weapon != &"" or TimeManager.pausable_real_time - _cleared_at > WEAPON_WAIT)
		BeginnerSteps.WHEEL_SWAP, BeginnerSteps.TAP_SWAP:
			return _weapon == &"" or run_state.equipped_weapon == _weapon
		BeginnerSteps.SMITHY:
			return run_state.get_durability(_weapon) >= run_state.get_max_durability(_weapon)
		BeginnerSteps.CARD_MORE:
			return _picked or not _has_card(false)
		BeginnerSteps.SPEED_UP:
			return TimeManager.get_time_scale() >= TimeManager.SCALE_MAX or _is_wave_over(1) \
					or stage.nearest_enemy_distance() <= data.speed_down_at
		BeginnerSteps.SPEED_WAIT:
			return _is_wave_over(1) or TimeManager.get_time_scale() == 1 \
					or stage.nearest_enemy_distance() <= data.speed_down_at
		BeginnerSteps.SPEED_DOWN:
			return TimeManager.get_time_scale() == 1
		BeginnerSteps.CALL_WAVE:
			return not _can_call or TimeManager.pausable_real_time >= _call_until
		BeginnerSteps.SWAP_CANCEL:
			return not _swapping
		BeginnerSteps.SWAP_AGAIN:
			return _swapping or _picked or not _has_card(true)
		BeginnerSteps.SWAP_PICK:
			# Backing out once more is fine too: the player knows both ways now.
			return not _swapping
	return true


## Sets a step up and tells the HUD. The flags it waits for start over here.
func _go(next: StringName) -> void:
	step = next
	_scene_over = false
	if not _allows_speed():
		TimeManager.reset_time_scale()
	match step:
		BeginnerSteps.MOVE:
			stage.hold_gate(true)
		BeginnerSteps.BUILD_ARROW, BeginnerSteps.BUILD_CANNON:
			stage.guide_build(guided_slot(), BeginnerSteps.BUILDS[step])
		BeginnerSteps.BUILD_REST:
			stage.free_build()
		BeginnerSteps.LEAVE_TOWN, BeginnerSteps.DEFEND_OUT, BeginnerSteps.ENTER_TOWN:
			stage.hold_gate(false)
		BeginnerSteps.COUNTDOWN:
			stage.hold_gate(true)
			wave_manager.clock_held = false
			wave_manager.restart_prep_clock(data.first_wave_countdown)
		BeginnerSteps.WATCH_WAVE1:
			wave_manager.clock_held = true
			_play_wave(1, data.wave1_glide)
			_wave_size = wave_manager.spawn_queue.size() + stage.living_enemies().size()
		BeginnerSteps.DASH:
			_dashed = false
			if stage.find_striker() != null:
				_striker = stage.find_striker()
				stage.freeze_fight()
		BeginnerSteps.ATTACK:
			# However the dodge came about, the fight never stays stopped.
			stage.unfreeze()
		BeginnerSteps.CARD_SKILL:
			stage.lower_to_start_hp()
			# The cards first: the gold makes the drawer show off what it can pay for.
			stage.rewards().start_guided_offers(data.card_offers)
			stage.ensure_gold(_all_cards_price())
		BeginnerSteps.CARD_TOWER:
			stage.builds().holds_upgrades = true
			stage.ensure_gold(_card_price())
		BeginnerSteps.CARD_PASSIVE:
			stage.ensure_gold(_card_price())
		BeginnerSteps.WATCH_TOWER:
			_play_tower()
		BeginnerSteps.CHARACTER:
			_character_read = false
		BeginnerSteps.BUY_POTIONS:
			stage.hold_gate(true)
		BeginnerSteps.DRINK:
			_drunk = 0
			stage.ready_to_drink()
		BeginnerSteps.WATCH_SIEGE:
			_play_siege()
		BeginnerSteps.TAUNT:
			stage.hold_gate(true)
			stage.ready_battle_cry()
			stage.harden_siege()
		BeginnerSteps.CAST:
			_cast = false
			stage.ready_skills()
		BeginnerSteps.CLEAR_SIEGE:
			stage.soften_siege()
			stage.let_siege_die()
		BeginnerSteps.GO_REPAIR:
			stage.show_repair_spot()
			stage.hero_health().max_hit = 0
		BeginnerSteps.REPAIR:
			_repaired = false
			stage.ready_repair()
		BeginnerSteps.COUNTDOWN2:
			stage.marks.hide_circle()
			wave_manager.clock_held = false
			wave_manager.restart_prep_clock(data.second_wave_countdown)
		BeginnerSteps.WATCH_WAVE2:
			wave_manager.clock_held = true
			stage.hold_gate(false)
			_play_wave(2, data.wave2_glide)
		BeginnerSteps.WALK_TO_GATE:
			# The enemies wait where they got to until the commander is out again.
			stage.freeze_enemies()
			_play_gate_walk()
		BeginnerSteps.READ_SCROLL:
			_arrived = false
			# It stands before the gate already: the first try is the player's own.
			_was_at_gate = true
			stage.limit_roam()
		BeginnerSteps.FULL_REPAIR:
			stage.free_roam()
			stage.gold().add(data.full_repair_gold, true, false)
		BeginnerSteps.FREE:
			# From here on the waves are called as in a real run, and everything can be lost.
			stage.stop_scene()
			stage.free_roam()
			stage.unfreeze()
			stage.drop_limits()
			wave_manager.clock_held = false
			run_state.equips_boss_drop = false
			_free_since = TimeManager.pausable_real_time
		BeginnerSteps.CARD_RISE:
			_card_told = true
			_play_card_rise()
		BeginnerSteps.SPEED_UP:
			_speed_told = true
		BeginnerSteps.SPEED_WAIT:
			# Or they would shoot down the last ones before the lesson about slowing down.
			stage.freeze_towers()
		BeginnerSteps.SPEED_DOWN:
			stage.freeze_fight()
		BeginnerSteps.CALL_WAVE:
			wave_manager.clock_held = false
			wave_manager.restart_prep_clock(data.free_time_after_repair)
			_call_until = TimeManager.pausable_real_time + data.call_hint_time
		BeginnerSteps.CARD_MORE, BeginnerSteps.SWAP_CANCEL:
			_picked = false
		BeginnerSteps.WHEEL_SWAP:
			_set_overlay(BeginnerSteps.OFF)
			if _weapon != &"":
				_mark_learned(BeginnerSteps.LESSON_WEAPON)
			wave_manager.clock_held = true
			stage.teach_swap(WeaponSwap.WAY_WHEEL)
		BeginnerSteps.TAP_SWAP:
			stage.teach_swap(WeaponSwap.WAY_TAP)
		BeginnerSteps.WHEEL_DONE:
			_play_swap_back()
		BeginnerSteps.TAP_DONE:
			# This time the new weapon stays in hand.
			_play_weapon_shown()
		BeginnerSteps.LOOT_TOWN:
			stage.teach_swap(&"")
		BeginnerSteps.OFF:
			_let_go()
			_wait_for_lessons()
	step_changed.emit(step)


func _play_wave(wave: int, glide: float) -> void:
	wave_manager.start_guided_wave()
	if await stage.play_spawn_view(wave, glide):
		_scene_over = true


func _play_tower() -> void:
	if await stage.play_tower_view(&"arrow"):
		_scene_over = true


func _play_card_rise() -> void:
	if await stage.play_card_rise():
		_scene_over = true


func _play_gate_walk() -> void:
	if await stage.play_gate_walk():
		_scene_over = true


func _play_weapon_shown() -> void:
	if _weapon == &"" or await stage.play_weapon_shown():
		_scene_over = true


func _play_swap_back() -> void:
	if _weapon == &"" or await stage.play_swap_back():
		_scene_over = true


func _play_siege() -> void:
	if await stage.play_siege():
		_scene_over = true


## What every guided card set costs together, with the rerolls they allow.
func _all_cards_price() -> int:
	var rewards := stage.rewards()
	var price := 0
	for offer in data.card_offers:
		var only: StringName = offer.get("allow", RewardService.ANY_ACTIVE)
		# Any active skill comes at rank C.
		var tier := 0 if only == RewardService.ANY_ACTIVE else rewards.config.tier_of(only)
		price += rewards.config.card_price(tier) + int(offer.get("rerolls", 0)) * rewards.get_reroll_price()
	return price


## The dearest card that can be taken, so any of them can be paid.
func _card_price() -> int:
	var price := 0
	var only := stage.rewards().guided_allow()
	for card in stage.rewards().get_current_offer():
		if only != &"" and card.get("id") != only:
			continue
		price = maxi(price, int(card.get("price", 0)))
	return price


## How many of an item the step that runs still asks to buy.
func needs(item: StringName) -> int:
	var bag := stage.supplies()
	match [step, item]:
		[BeginnerSteps.BUY_POTIONS, TownSupplies.POTION]:
			return maxi(0, 2 - bag.potions)
		[BeginnerSteps.BUY_SCROLL, TownSupplies.SCROLL]:
			return maxi(0, 1 - bag.scrolls)
		[BeginnerSteps.FULL_REPAIR, TownSupplies.FULL_REPAIR]:
			return 0 if bag.repair_used or bag.block_reason(item) == TownSupplies.BLOCK_NOTHING else 1
	return 0


func _shopping_price() -> int:
	var price := 0
	for item in TownSupplies.ITEMS:
		price += TownSupplies.price(item) * needs(item)
	if step == BeginnerSteps.BUY_POTIONS and stage.supplies().scrolls == 0:
		# The whole list is in the purse from the start, the scroll of the next step too.
		price += TownSupplies.price(TownSupplies.SCROLL)
	return price


## The slot of the guided placement that runs, null in any other step.
func guided_slot() -> Slot:
	var index := BeginnerSteps.BUILDS.keys().find(step)
	return _slots[index] if index >= 0 else null


## The enemy whose swing is frozen for the dodge, null when nothing is.
func get_striker() -> Enemy:
	return _striker if stage.is_fight_frozen() and is_instance_valid(_striker) else null


## The HUD tells this when the character panel was open and is shut again.
func notice_character_read() -> void:
	_character_read = true


## Skipped, or the run ended: nothing more comes in this run.
func _stop() -> void:
	set_process(false)
	_is_gone = true
	_pick_at = INF
	_let_go()
	step_changed.emit(step)


## The guided waves are over: everything they held is let go.
func _let_go() -> void:
	TimeManager.set_slow(1.0)
	_is_over = true
	_set_overlay(BeginnerSteps.OFF)
	step = BeginnerSteps.OFF
	if is_inside_tree():
		stage.clear_all()
	wave_manager.clock_held = false


func _set_overlay(next: StringName) -> void:
	if overlay == next:
		return
	overlay = next
	overlay_changed.emit(overlay)


func _on_wave_cleared(wave: int) -> void:
	if wave == data.last_wave:
		_cleared_at = TimeManager.pausable_real_time
		SaveManager.mark_beginner_done()


## The first boss weapon of the account comes worn, so there is something to mend.
func _on_weapon_gained(id: StringName) -> void:
	if _is_gone or _weapon != &"" or is_learned(BeginnerSteps.LESSON_WEAPON):
		return
	if not _is_over and wave_manager.current_wave != data.last_wave:
		return
	_weapon = id
	run_state.set_weapon_durability(id, data.weapon_durability)


func _on_time_scale_changed(scale: int) -> void:
	if scale > 1 and is_active() and not _allows_speed():
		TimeManager.reset_time_scale.call_deferred()


#region The first fall
func _on_commander_died() -> void:
	# A lesson in the fight ends with the one it is for.
	if BeginnerSteps.ASIDES.has(step):
		_end_aside()
	if _is_gone or is_learned(BeginnerSteps.LESSON_FALL):
		return
	_fell_once = true
	_pick_at = TimeManager.pausable_real_time + GameConfig.revive_pick_delay


func _explain_first_pick() -> void:
	var revive := stage.revive()
	if step != BeginnerSteps.FREE and step != BeginnerSteps.OFF:
		return
	if revive == null or not revive.counting or revive.picked != CommanderRevive.BUFF_NONE:
		return
	_mark_learned(BeginnerSteps.LESSON_FALL)
	# More time than later falls give, over a slower fight.
	revive.give_time(data.first_pick_time)
	TimeManager.set_slow(data.first_pick_slow)
	_set_overlay(BeginnerSteps.REVIVE_PICK)


func _on_buff_picked(_id: StringName) -> void:
	if overlay != BeginnerSteps.REVIVE_PICK:
		return
	_set_overlay(BeginnerSteps.OFF)


func _on_commander_revived() -> void:
	TimeManager.set_slow(1.0)
	if step != BeginnerSteps.FREE and step != BeginnerSteps.OFF:
		return
	if not _is_gone and _fell_once and stage.revive().buff != CommanderRevive.BUFF_NONE and not _buff_told:
		_buff_told = true
		_buff_told_at = TimeManager.pausable_real_time
		_mark_learned(BeginnerSteps.LESSON_FALL)
		_set_overlay(BeginnerSteps.REVIVE_BUFF)


## The buff starts to run at the gate: told, done.
func _on_town_state_changed(inside: bool) -> void:
	if not inside and overlay == BeginnerSteps.REVIVE_BUFF:
		_set_overlay(BeginnerSteps.OFF)
#endregion
