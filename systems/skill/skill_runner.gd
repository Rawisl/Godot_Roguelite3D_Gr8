class_name SkillRunner
extends Node
## Active skill slots of the commander: keys 1-3, slot assignment, levels from
## reward_picked, and cooldowns in game time. Child of the commander; it never reads input
## itself, the commander passes a slot index once CommanderInput has chosen the command.
## A skill whose effect stays on the field (a TimedSkill) counts its cooldown from the cast, over the
## effect's length plus the skill's own cooldown. A skill can be swapped out while it casts or its effect
## runs: what it already sent out plays to its end. A skill swapped into a slot starts ready, with no
## cooldown.

const SKILLS: Array[SkillData] = [
	preload("res://data/skills/whirlwind.tres"),
	preload("res://data/skills/sword_wave.tres"),
	preload("res://data/skills/firebomb.tres"),
	preload("res://data/skills/blade_tempest.tres"),
	preload("res://data/skills/ground_pound.tres"),
	preload("res://data/skills/vortex_pull.tres"),
	preload("res://data/skills/gravity_well.tres"),
	preload("res://data/skills/sky_blade.tres"),
	preload("res://data/skills/triple_dash.tres"),
	preload("res://data/skills/blade_rain.tres"),
	preload("res://data/skills/lightning_strike.tres"),
	preload("res://data/skills/fox_fire.tres"),
	preload("res://data/skills/wind_step.tres"),
	preload("res://data/skills/torrent.tres"),
	preload("res://data/skills/mirror_fox.tres"),
	preload("res://data/skills/spirit_shield.tres"),
	preload("res://data/skills/phantom_echo.tres"),
	preload("res://data/skills/arcane_lance.tres"),
	preload("res://data/skills/celestial_rupture.tres"),
	preload("res://data/skills/spirit_talisman.tres"),
	preload("res://data/skills/nine_tails.tres"),
	preload("res://data/skills/soul_lantern.tres"),
	preload("res://data/skills/blood_pact.tres"),
	preload("res://data/skills/eclipse.tres"),
	preload("res://data/skills/spirit_line.tres"),
	preload("res://data/skills/mirror_array.tres"),
	preload("res://data/skills/ice_lotus.tres"),
	preload("res://data/skills/chain_bolt.tres"),
	preload("res://data/skills/star_shower.tres"),
	preload("res://data/skills/after_image.tres"),
	preload("res://data/skills/moon_beat.tres"),
	preload("res://data/skills/star_chart.tres"),
]
const SLOT_IDS: Array[StringName] = [&"skill_1", &"skill_2", &"skill_3"]
## Low tier of each skill's pair; the tier a card brought sits in the run skill state.
const REWARD_CONFIG: RewardConfig = preload("res://data/config/reward_config.tres")

## Skill cards the runner knows about. Tests may replace it.
var catalog: Array[SkillData] = SKILLS.duplicate()
var state := RunSkillState.new()
var caster: Node3D
var stat_block: StatBlock

var _cooldowns: Dictionary[StringName, float] = {}
## Game seconds no skill may be cast (lock_skills).
var _lock_left := 0.0
## Charges of the skills that keep some (STACKED_SKILLS), full until the first cast. The skill's cooldown then
## counts the next charge back: one is given back each cooldown while any is missing.
var _stacks: Dictionary[StringName, int] = {}
## Charges last told to the HUD per skill; absent until told.
var _stacks_shown: Dictionary[StringName, int] = {}
## Game seconds a stacked skill still has to wait before it can be used again, after a dash.
var _gap_left: Dictionary[StringName, float] = {}
## Meta level of each skill card the account owns above level 0 (RunConfig.skill_meta_levels), by card id.
var meta_levels: Dictionary[StringName, int] = {}
## The skills with their areas and durations grown for their meta level, by card id.
var _boosted: Dictionary[StringName, SkillData] = {}
## While true (the commander is in the Hazard Trial room) a reward pick waits here instead of
## changing anything, so the copy in the room keeps what it took in. Turning it off applies the
## waiting picks in order, onto the state restored outside the room.
var hold_picks := false:
	set(value):
		hold_picks = value
		if not value:
			var waiting := _held.duplicate()
			_held.clear()
			for apply: Callable in waiting:
				apply.call()
var _held: Array[Callable] = []
## Skills shown at their high rarity tier (effects and the cast's high_stages); the rest use the
## low tier. The skill lab sets it by hand.
var high_tier: Dictionary[StringName, bool] = {}
## The effect node of each skill cast that is still on the field.
var _effects: Dictionary[StringName, Node] = {}
## Cooldown total that replaces the skill's own while it runs out: a cast's effect length plus the skill's own.
var _cooldown_totals: Dictionary[StringName, float] = {}
## Skills that keep charges, and the most each holds. A cast uses one; the skill can be used while one is left.
const STACKED_SKILLS: Dictionary[StringName, int] = {&"ice_lotus": IceLotusSkill.MAX_STACKS, &"after_image": AfterImageSkill.MAX_STACKS}
## Share of the skill's cooldown one charge takes to come back; a skill not listed takes all of it.
const STACK_RECHARGE_SHARE: Dictionary[StringName, float] = {&"after_image": 1.0 / 3.0}
## Skills whose cooldown starts when their effect ends (TimedSkill.cooldown_from_end), while it runs.
var _from_end: Dictionary[StringName, bool] = {}
## The stars of Star Chart, kept while that skill sits in an active slot; null otherwise.
var _recorder: StarChartRecorder
## Stars in reach last told to the HUD; -1 until told.
var _charges_shown := -1
## Time left of the last skill taken out of a slot, read by skill_swapped; -1 when none.


func _ready() -> void:
	add_to_group(&"skill_runner")
	reset()
	EventBus.run_started.connect(reset)
	EventBus.reward_picked.connect(_on_reward_picked)
	EventBus.skill_removed.connect(_on_skill_removed)
	EventBus.skill_granted.connect(_on_skill_granted)
	EventBus.skill_swapped.connect(_on_skill_swapped)
	EventBus.skill_slots_changed.connect(_on_slots_changed)
	EventBus.commander_died.connect(_put_out_skill_burns)


func _exit_tree() -> void:
	if EventBus.run_started.is_connected(reset):
		EventBus.run_started.disconnect(reset)
	if EventBus.reward_picked.is_connected(_on_reward_picked):
		EventBus.reward_picked.disconnect(_on_reward_picked)
	if EventBus.skill_removed.is_connected(_on_skill_removed):
		EventBus.skill_removed.disconnect(_on_skill_removed)
	if EventBus.skill_granted.is_connected(_on_skill_granted):
		EventBus.skill_granted.disconnect(_on_skill_granted)
	if EventBus.skill_swapped.is_connected(_on_skill_swapped):
		EventBus.skill_swapped.disconnect(_on_skill_swapped)
	if EventBus.skill_slots_changed.is_connected(_on_slots_changed):
		EventBus.skill_slots_changed.disconnect(_on_slots_changed)
	if EventBus.commander_died.is_connected(_put_out_skill_burns):
		EventBus.commander_died.disconnect(_put_out_skill_burns)


## Start of a run: empty slots, no cooldowns.
func reset() -> void:
	_use_run_state_skills()
	state.reset()
	reset_meta_cache()
	_cooldowns.clear()
	_lock_left = 0.0
	_stacks.clear()
	_stacks_shown.clear()
	_gap_left.clear()
	_effects.clear()
	_cooldown_totals.clear()
	_from_end.clear()
	_sync_recorder()


func _physics_process(delta: float) -> void:
	tick(delta)


## delta is game time (scaled by TimeManager, stopped by Pause).
func tick(delta: float) -> void:
	_lock_left = maxf(0.0, _lock_left - delta)
	for skill_id in _gap_left.keys():
		_gap_left[skill_id] = maxf(0.0, _gap_left[skill_id] - delta)
	for skill_id in STACKED_SKILLS:
		if stacks_of(skill_id) < STACKED_SKILLS[skill_id] and _cooldowns.get(skill_id, 0.0) <= 0.0:
			_start_recharge(skill_id)
	if _recorder != null:
		_recorder.tick(delta)
	_refresh_charges()
	for skill_id in _from_end.keys():
		if not _effect_alive(skill_id):
			_end_effect_cooldown(skill_id)
	for skill_id in _cooldowns:
		var current: float = _cooldowns[skill_id]
		if current <= 0.0:
			continue
		var next := maxf(0.0, current - delta)
		_cooldowns[skill_id] = next
		if next == 0.0:
			_cooldown_totals.erase(skill_id)
			_give_back_stack(skill_id)
		if next == 0.0 or ceili(current) != ceili(next):
			var slot := state.active.find(skill_id)
			if slot != -1:
				_emit_cooldown(slot)


## Charges a skill with some has ready now; 0 for a skill that keeps none.
func stacks_of(skill_id: StringName) -> int:
	return int(_stacks.get(skill_id, STACKED_SKILLS.get(skill_id, 0)))


## The time the next charge of a skill takes to come back.
func recharge_of(skill_id: StringName) -> float:
	return cooldown_of(skill_id) * float(STACK_RECHARGE_SHARE.get(skill_id, 1.0))


## Starts counting the next charge back; the cooldown ring shows that count.
func _start_recharge(skill_id: StringName) -> void:
	_cooldowns[skill_id] = recharge_of(skill_id)
	_cooldown_totals[skill_id] = recharge_of(skill_id)


## A charge came back with the cooldown: the next one starts counting if any is still missing.
func _give_back_stack(skill_id: StringName) -> void:
	if not STACKED_SKILLS.has(skill_id):
		return
	_stacks[skill_id] = mini(stacks_of(skill_id) + 1, STACKED_SKILLS[skill_id])
	if stacks_of(skill_id) < STACKED_SKILLS[skill_id]:
		_start_recharge(skill_id)


## A dash skill waits for the dash and its recovery before the next press.
func _start_gap(skill_id: StringName) -> void:
	if skill_id != &"after_image" or caster == null or not caster.has_method(&"skill_dash_time"):
		return
	_gap_left[skill_id] = float(caster.call(&"skill_dash_time")) + AfterImageSkill.DASH_RECOVERY


## A cast used a charge; the cooldown starts counting the next one back unless it already does.
func _spend_stack(skill_id: StringName) -> void:
	_stacks[skill_id] = maxi(stacks_of(skill_id) - 1, 0)
	if _cooldowns.get(skill_id, 0.0) <= 0.0:
		_start_recharge(skill_id)


## Seconds into the cast from which a cut cast (a dodge) leaves the skill's effect playing on: the
## Vortex Pull circle at its widest, the Gravity Well sphere at full size, the high tier Blade Rain
## calling its great sword. INF for a skill whose effect a cut always takes away.
static func keep_after(skill_id: StringName, high: bool) -> float:
	match skill_id:
		&"vortex_pull":
			return VortexPullSkill.GROW_TIME
		&"gravity_well":
			return GravityWellSkill.FULL_TIME
		&"blade_rain":
			return BladeRainSkill.great_sword_call() if high else INF
		&"star_shower":
			# Whatever it had marked by the cut still falls.
			return 0.0
	return INF


## Set by hand in the skill lab, or the card that brought the skill came at the high tier of its pair.
func is_high_tier(skill_id: StringName) -> bool:
	if high_tier.get(skill_id, false):
		return true
	var held := _find(skill_id)
	if held != null and held.single_tier:
		return true
	var low := REWARD_CONFIG.tier_of(skill_id) if REWARD_CONFIG != null else 0
	return state.get_tier(skill_id, low) > low


## Every held skill ready at once: no cooldown left, the bar shows it ready. Debug tools use it.
func reset_cooldowns() -> void:
	for skill_id in _cooldowns:
		_cooldowns[skill_id] = 0.0
	_stacks.clear()
	_gap_left.clear()
	_cooldown_totals.clear()
	_emit_all_cooldowns()


## Puts seconds more on the cooldown of every active skill, a ready one too, up to its full cooldown. A
## skill with charges ready keeps them; only a charge already on its way back takes longer.
func delay_cooldowns(seconds: float) -> void:
	for slot in state.active.size():
		var skill_id := state.active[slot]
		var left: float = _cooldowns.get(skill_id, 0.0)
		if skill_id == &"" or (STACKED_SKILLS.has(skill_id) and left <= 0.0):
			continue
		_cooldowns[skill_id] = maxf(left, minf(left + seconds, cooldown_of(skill_id)))
		_emit_cooldown(slot)


## Keeps every active skill from being cast for that many game seconds; a longer lock already on stays. Cooldowns
## run on, and an effect already on the field goes on.
func lock_skills(seconds: float) -> void:
	_lock_left = maxf(_lock_left, seconds)


func lock_left() -> float:
	return _lock_left


## Takes seconds off the cooldown of every skill in an active slot with more than keep seconds of it left,
## never going below keep (the Soul Harvest card). A skill that gets to 0 is ready, or gives back its
## charge, as if its cooldown had run out.
func cut_cooldowns(seconds: float, keep := 0.0) -> void:
	if seconds <= 0.0:
		return
	for slot in state.active.size():
		var skill_id := state.active[slot]
		var current: float = _cooldowns.get(skill_id, 0.0)
		if skill_id == &"" or current <= maxf(keep, 0.0):
			continue
		var next := maxf(maxf(keep, 0.0), current - seconds)
		_cooldowns[skill_id] = next
		if next == 0.0:
			_cooldown_totals.erase(skill_id)
			_give_back_stack(skill_id)
		_emit_cooldown(slot)
		if next < current:
			EventBus.skill_cooldown_cut.emit(SLOT_IDS[slot] if slot < SLOT_IDS.size() else skill_id)


## True while some held skill still waits on its cooldown.
func has_cooldown_left() -> bool:
	for skill_id in _cooldowns:
		if _cooldowns[skill_id] > 0.0:
			return true
	return false


## Full cooldown of a held skill: the cooldown of the tier it is held at, whatever its level.
func cooldown_of(skill_id: StringName) -> float:
	var low := REWARD_CONFIG.tier_of(skill_id) if REWARD_CONFIG != null else 0
	var data := _find(skill_id)
	var up := 1 if is_high_tier(skill_id) and (data == null or not data.single_tier) else 0
	return REWARD_CONFIG.tier_cooldown(low + up) if REWARD_CONFIG != null else 0.0


## A value of the skill on the tier it is held at (SkillData.get_tier_value), with the meta level.
func tier_value(data: SkillData, key: StringName, level: int) -> float:
	return boosted(data).get_tier_value(key, level, is_high_tier(data.id))


## The card of a skill at the tier it is held at: the low or the high tier of its pair.
func held_card(skill_id: StringName) -> StringName:
	var low := REWARD_CONFIG.tier_of(skill_id) if REWARD_CONFIG != null else 0
	var data := _find(skill_id)
	var up := 1 if is_high_tier(skill_id) and (data == null or not data.single_tier) else 0
	return SkillCard.make_id(skill_id, low + up)


## Meta level of the card the skill is held at.
func meta_level(skill_id: StringName) -> int:
	return meta_levels.get(held_card(skill_id), 0)


## The skill with its areas and durations grown for its meta level; the skill itself at level 0.
func boosted(data: SkillData) -> SkillData:
	if data == null:
		return null
	if _boosted.values().has(data):
		return data
	var level := meta_level(data.id)
	if level <= 0:
		return data
	var card := held_card(data.id)
	if not _boosted.has(card):
		_boosted[card] = SkillCollection.CONFIG.boost(data, level)
	return _boosted[card]


## Factor of one value of a held skill from its meta level, for visuals that read the skill data on their own.
func meta_scale(skill_id: StringName, key: StringName) -> float:
	return SkillCollection.CONFIG.key_mult(skill_id, key, meta_level(skill_id))


func reset_meta_cache() -> void:
	_boosted.clear()


## True while the skill in this slot still has its effect on the field.
func is_effect_running(slot: int) -> bool:
	return _effect_alive(get_skill_id(slot))


func _effect_alive(skill_id: StringName) -> bool:
	if not _effects.has(skill_id):
		return false
	# Read as a Variant: the node may have freed itself already.
	var node: Variant = _effects[skill_id]
	if is_instance_valid(node) and (node as Node).is_inside_tree():
		return true
	_effects.erase(skill_id)
	return false


## Keeps the effect node of a cast so a second press can reach it, and lengthens the cooldown that started
## at the cast by the effect's length.
func _track(skill_id: StringName, effect: TimedSkill) -> void:
	if effect == null or SkillActor.current != null:
		return
	_effects[skill_id] = effect
	if STACKED_SKILLS.has(skill_id):
		return
	if effect.cooldown_from_end():
		_from_end[skill_id] = true
	var total := cooldown_of(skill_id) + effect.effect_length()
	_cooldowns[skill_id] = total
	_cooldown_totals[skill_id] = total
	var slot := state.active.find(skill_id)
	if slot != -1:
		_emit_cooldown(slot)


## The effect of a skill that counts its cooldown from the end is over: what is left is the skill's own
## cooldown at most, from now.
func _end_effect_cooldown(skill_id: StringName) -> void:
	_from_end.erase(skill_id)
	if _cooldowns.has(skill_id):
		_cooldowns[skill_id] = minf(_cooldowns[skill_id], cooldown_of(skill_id))
	_cooldown_totals.erase(skill_id)
	var slot := state.active.find(skill_id)
	if slot != -1:
		_emit_cooldown(slot)


## The cooldown total shown and kept as a ceiling: the lengthened total while it runs, else the skill's own.
func _total_of(data: SkillData, _level: int) -> float:
	return _cooldown_totals.get(data.id, cooldown_of(data.id))


func get_skill_id(slot: int) -> StringName:
	return state.active[slot] if _valid_slot(slot) else &""


## The SkillData in a slot, null when the slot is empty.
func get_data(slot: int) -> SkillData:
	var skill_id := get_skill_id(slot)
	return _find(skill_id) if skill_id != &"" else null


func get_level(slot: int) -> int:
	return state.get_level(get_skill_id(slot))


func get_cooldown_left(slot: int) -> float:
	var skill_id := get_skill_id(slot)
	return _cooldowns.get(skill_id, 0.0) if skill_id != &"" else 0.0


## Game seconds until the skill in the slot can be used again: its cooldown, or, for a skill that keeps charges and
## has one ready, only the wait after its dash (the cooldown is then just counting the next charge back).
func get_wait_left(slot: int) -> float:
	var skill_id := get_skill_id(slot)
	if STACKED_SKILLS.has(skill_id) and stacks_of(skill_id) > 0:
		return _gap_left.get(skill_id, 0.0)
	return get_cooldown_left(slot)


func export_state() -> Dictionary:
	return {"skills": state.to_dict().duplicate(true), "cooldowns": _cooldowns.duplicate(true), "stacks": _stacks.duplicate()}


func import_state(saved: Dictionary) -> void:
	state.from_dict(saved["skills"])
	_cooldowns.assign(saved["cooldowns"])
	_stacks.assign(saved.get("stacks", {}))
	_stacks_shown.clear()
	_sync_recorder()
	for slot in state.active.size():
		_emit_cooldown(slot)


## False for an empty slot, a skill on cooldown, while skills are locked, or when the commander cannot act:
## Commander mode, Stunned, dead.
func can_use(slot: int) -> bool:
	var skill_id := get_skill_id(slot)
	if skill_id == &"" or _lock_left > 0.0:
		return false
	var charged: bool = stacks_of(skill_id) > 0 and _gap_left.get(skill_id, 0.0) <= 0.0 if STACKED_SKILLS.has(skill_id) else _cooldowns.get(skill_id, 0.0) <= 0.0
	return charged and _caster_can_act()


## A second press of the slot's key while its effect runs, even on cooldown. True when the effect is alive
## and took the press (its repress() was called); false when it is not, does not take one, or the
## commander cannot act (same rule as can_use).
func press_again(slot: int) -> bool:
	var skill_id := get_skill_id(slot)
	if skill_id == &"" or not _caster_can_act() or not _effect_alive(skill_id):
		return false
	var effect := _effects[skill_id] as TimedSkill
	if effect == null or not effect.accepts_repress():
		return false
	effect.repress()
	return true


## Casts the skill in the slot and starts its cooldown. Returns the SkillData used, null when refused.
func activate(slot: int) -> SkillData:
	if not can_use(slot):
		return null
	var data := boosted(_find(get_skill_id(slot)))
	if data == null:
		return null
	var level := get_level(slot)
	var total := cooldown_of(data.id)
	_cooldown_totals.erase(data.id)
	if STACKED_SKILLS.has(data.id):
		_spend_stack(data.id)
		_start_gap(data.id)
	else:
		_cooldowns[data.id] = total
	_emit_cooldown(slot)
	var mult := stat_block.get_dealt_mult(&"skill_damage") if stat_block != null else 1.0
	mult *= SkillCollection.CONFIG.damage_mult(SkillCard.tier_of(held_card(data.id)), meta_level(data.id))
	_cast(data, slot, level, mult)
	return data


## Plays a cast of the other player of a co-op run, whose fox is the caster: no slot, no cooldown, no harm done.
func show_cast(skill_id: StringName, level: int, high: bool) -> void:
	var data := _find(skill_id)
	if data == null or not SkillActor.is_shown_only(caster):
		return
	high_tier[skill_id] = high
	SkillActor.play(caster, _cast.bind(data, -1, level, 1.0))


## Tells of a cast: everybody for the commander's own, only that player's effects for the other one's.
func _announce(skill_id: StringName, slot: int, level: int, origin: Vector3, radius: float) -> void:
	if SkillActor.current != null:
		SkillActor.current.call(&"show_cast_fx", skill_id, level, origin, radius)
	else:
		EventBus.skill_cast.emit(skill_id, slot, level, origin, radius)


## The skill itself, from where the caster stands and aims.
func _cast(data: SkillData, slot: int, level: int, mult: float) -> void:
	match data.id:
		&"whirlwind":
			WhirlwindSkill.cast(caster, data, level, mult, is_high_tier(data.id))
			_announce(data.id, slot, level, caster.global_position, tier_value(data, &"radius", level))
		&"sword_wave":
			SwordWaveSkill.cast(caster, data, level, mult, _aim_dir(), is_high_tier(data.id))
			_announce(data.id, slot, level, caster.global_position, tier_value(data, &"width", level))
		&"firebomb":
			var aim_point: Variant = caster.get("aim_point")
			var point := FirebombSkill.landing_point(caster, aim_point if aim_point is Vector3 else Vector3.INF, _aim_dir())
			FirebombSkill.cast(caster, data, level, mult, point, is_high_tier(data.id))
			_announce(data.id, slot, level, point, tier_value(data, &"radius", level))
		&"blade_tempest":
			_track(data.id, TimedSkill.spawn(BladeTempestSkill.new(), caster, data, level, mult, caster.global_position, is_high_tier(data.id)))
			_announce(data.id, slot, level, caster.global_position, tier_value(data, &"radius", level))
		&"ground_pound":
			GroundPoundSkill.cast(caster, data, level, mult, is_high_tier(data.id))
			_announce(data.id, slot, level, caster.global_position, tier_value(data, &"radius", level))
		&"vortex_pull":
			_track(data.id, TimedSkill.spawn(VortexPullSkill.new(), caster, data, level, mult, caster.global_position, is_high_tier(data.id)))
			_announce(data.id, slot, level, caster.global_position, tier_value(data, &"radius", level))
		&"gravity_well":
			var well := GravityWellSkill.well_point(caster.global_position, _aim_point(), tier_value(data, &"cast_range", level))
			_track(data.id, TimedSkill.spawn(GravityWellSkill.new(), caster, data, level, mult, well, is_high_tier(data.id)))
			_announce(data.id, slot, level, well, tier_value(data, &"radius", level))
		&"sky_blade":
			# The commander leaps at the same spot: it clamps its aim point the same way.
			var target := SkyLeap.clamp_target(caster.global_position, _aim_point(), _aim_dir())
			_track(data.id, TimedSkill.spawn(SkyBladeSkill.new(), caster, data, level, mult, target, is_high_tier(data.id)))
			_announce(data.id, slot, level, target, tier_value(data, &"radius", level))
		&"triple_dash":
			_track(data.id, TimedSkill.spawn(TripleDashSkill.new(), caster, data, level, mult, caster.global_position, is_high_tier(data.id)))
			_announce(data.id, slot, level, caster.global_position, tier_value(data, &"reach", level))
		&"blade_rain":
			_track(data.id, TimedSkill.spawn(BladeRainSkill.new(), caster, data, level, mult, caster.global_position, is_high_tier(data.id)))
			_announce(data.id, slot, level, caster.global_position, tier_value(data, &"radius", level))
		&"spirit_shield":
			_track(data.id, TimedSkill.spawn(SpiritShieldSkill.new(), caster, data, level, mult, caster.global_position, is_high_tier(data.id)))
			_announce(data.id, slot, level, caster.global_position, data.get_value(&"burst_radius", level))
		&"celestial_rupture":
			var strike := CelestialRuptureSkill.strike_point(caster.global_position, _aim_point(), data.get_value(&"cast_range", level))
			_track(data.id, TimedSkill.spawn(CelestialRuptureSkill.new(), caster, data, level, mult, strike, is_high_tier(data.id)))
			_announce(data.id, slot, level, strike, data.get_value(&"radius", level))
		&"arcane_lance":
			_track(data.id, TimedSkill.spawn(ArcaneLanceSkill.new(), caster, data, level, mult, caster.global_position, is_high_tier(data.id)))
			_announce(data.id, slot, level, caster.global_position, data.get_value(&"range", level))
		&"phantom_echo":
			_track(data.id, TimedSkill.spawn(PhantomEchoSkill.new(), caster, data, level, mult, caster.global_position, is_high_tier(data.id)))
			_announce(data.id, slot, level, caster.global_position, PhantomEchoSkill.OFFSET)
		&"mirror_fox":
			_track(data.id, TimedSkill.spawn(MirrorFoxSkill.new(), caster, data, level, mult, caster.global_position, is_high_tier(data.id)))
			_announce(data.id, slot, level, caster.global_position, data.get_value(&"radius", level))
		&"torrent":
			var fall := TorrentSkill.fall_point(caster.global_position, _aim_point(), data.get_value(&"cast_range", level))
			_track(data.id, TimedSkill.spawn(TorrentSkill.new(), caster, data, level, mult, fall, is_high_tier(data.id)))
			_announce(data.id, slot, level, fall, data.get_value(&"radius", level))
		&"spirit_talisman":
			_track(data.id, TimedSkill.spawn(SpiritTalismanSkill.new(), caster, data, level, mult, caster.global_position, is_high_tier(data.id)))
			_announce(data.id, slot, level, caster.global_position, data.get_value(&"radius", level))
		&"nine_tails":
			_track(data.id, TimedSkill.spawn(NineTailsSkill.new(), caster, data, level, mult, caster.global_position, is_high_tier(data.id)))
			_announce(data.id, slot, level, caster.global_position, data.get_value(&"range", level))
		&"soul_lantern":
			_track(data.id, TimedSkill.spawn(SoulLanternSkill.new(), caster, data, level, mult, caster.global_position, is_high_tier(data.id)))
			_announce(data.id, slot, level, caster.global_position, data.get_value(&"radius", level))
		&"blood_pact":
			_track(data.id, TimedSkill.spawn(BloodPactSkill.new(), caster, data, level, mult, caster.global_position, is_high_tier(data.id)))
			_announce(data.id, slot, level, caster.global_position, data.get_value(&"radius", level))
		&"eclipse":
			_track(data.id, TimedSkill.spawn(EclipseSkill.new(), caster, data, level, mult, caster.global_position, is_high_tier(data.id)))
			_announce(data.id, slot, level, caster.global_position, data.get_value(&"radius", level))
		&"spirit_line":
			_track(data.id, TimedSkill.spawn(SpiritLineSkill.new(), caster, data, level, mult, caster.global_position, is_high_tier(data.id)))
			_announce(data.id, slot, level, caster.global_position, data.get_value(&"range", level))
		&"mirror_array":
			var centre := GravityWellSkill.well_point(caster.global_position, _aim_point(), data.get_value(&"cast_range", level))
			_track(data.id, TimedSkill.spawn(MirrorArraySkill.new(), caster, data, level, mult, centre, is_high_tier(data.id)))
			_announce(data.id, slot, level, centre, data.get_value(&"radius", level))
		&"ice_lotus":
			var bud := LightningStrikeSkill.strike_point(caster.global_position, _aim_point(), data.get_value(&"cast_range", level))
			_track(data.id, TimedSkill.spawn(IceLotusSkill.new(), caster, data, level, mult, bud, is_high_tier(data.id)))
			_announce(data.id, slot, level, bud, data.get_value(&"radius", level))
		&"star_shower":
			var first := GravityWellSkill.well_point(caster.global_position, _aim_point(), data.get_value(&"cast_range", level))
			_track(data.id, TimedSkill.spawn(StarShowerSkill.new(), caster, data, level, mult, first, is_high_tier(data.id)))
			_announce(data.id, slot, level, first, data.get_value(&"radius", level))
		&"chain_bolt":
			_track(data.id, TimedSkill.spawn(ChainBoltSkill.new(), caster, data, level, mult, caster.global_position, is_high_tier(data.id)))
			# A skill thrown at a spot reports that spot (held to range) as its place, for the stars of Star Chart.
			var bolt_spot := GravityWellSkill.well_point(caster.global_position, _aim_point(), data.get_value(&"range", level))
			_announce(data.id, slot, level, bolt_spot, data.get_value(&"range", level))
		&"after_image":
			_track(data.id, TimedSkill.spawn(AfterImageSkill.new(), caster, data, level, mult, caster.global_position, is_high_tier(data.id)))
			_announce(data.id, slot, level, caster.global_position, data.get_value(&"radius", level))
		&"moon_beat":
			_track(data.id, TimedSkill.spawn(MoonBeatSkill.new(), caster, data, level, mult, caster.global_position, is_high_tier(data.id)))
			_announce(data.id, slot, level, caster.global_position, data.get_value(&"radius", level))
		&"star_chart":
			# The stars in reach are used up here, before this cast's own signal; the recorder ignores that one.
			var chart := StarChartSkill.new()
			if _recorder != null:
				chart.stars = _recorder.take_in_reach(caster.global_position)
			_track(data.id, TimedSkill.spawn(chart, caster, data, level, mult, caster.global_position, is_high_tier(data.id)))
			_announce(data.id, slot, level, caster.global_position, data.get_value(&"radius", level))
		&"wind_step":
			_track(data.id, TimedSkill.spawn(WindStepSkill.new(), caster, data, level, mult, caster.global_position, is_high_tier(data.id)))
			_announce(data.id, slot, level, caster.global_position, data.get_value(&"radius", level))
		&"fox_fire":
			_track(data.id, TimedSkill.spawn(FoxFireSkill.new(), caster, data, level, mult, caster.global_position, is_high_tier(data.id)))
			_announce(data.id, slot, level, caster.global_position, data.get_value(&"range", level))
		&"lightning_strike":
			var strike := LightningStrikeSkill.strike_point(caster.global_position, _aim_point(), data.get_value(&"cast_range", level))
			LightningStrikeSkill.cast(caster, data, level, mult, strike)
			_announce(data.id, slot, level, strike, data.get_value(&"radius", level))
		_:
			_announce(data.id, slot, level, caster.global_position, 0.0)


## Puts an active skill at an absolute level. A new skill takes the lowest empty slot.
## Returns the slot index, -1 when the card is not an owned-able active skill or no slot is free.
func set_skill_level(skill_id: StringName, new_level: int) -> int:
	var data := _find(skill_id)
	if data == null or data.kind != SkillData.Kind.ACTIVE:
		return -1
	var slot := state.active.find(skill_id)
	if slot == -1:
		slot = state.free_slot_index(SkillData.Kind.ACTIVE)
		if slot == -1:
			return -1
		state.active[slot] = skill_id
	# The slot may already hold the skill when the state is shared with the reward service.
	if not _cooldowns.has(skill_id):
		_cooldowns[skill_id] = 0.0
	state.levels[skill_id] = clampi(new_level, 1, data.get_max_level())
	_sync_recorder()
	# A level-up keeps the time left but never above the new total.
	var total := _total_of(data, state.get_level(skill_id))
	if _cooldowns.get(skill_id, 0.0) > total:
		_cooldowns[skill_id] = total
		_emit_cooldown(slot)
	return slot


## Puts an active skill into one given slot at an absolute level, for a grant outside the pick flow.
## The slot is taken over, and a skill that sat in another slot leaves that one empty.
func set_skill_slot(skill_id: StringName, slot: int, new_level: int) -> void:
	var data := _find(skill_id)
	if data == null or data.kind != SkillData.Kind.ACTIVE or not _valid_slot(slot):
		return
	var old_slot := state.active.find(skill_id)
	if old_slot != -1 and old_slot != slot:
		state.active[old_slot] = &""
	state.active[slot] = skill_id
	if not _cooldowns.has(skill_id):
		_cooldowns[skill_id] = 0.0
	state.levels[skill_id] = clampi(new_level, 1, data.get_max_level())
	_sync_recorder()
	var total := _total_of(data, state.get_level(skill_id))
	if _cooldowns.get(skill_id, 0.0) > total:
		_cooldowns[skill_id] = total
	# The reward service may have emptied the old slot already, so every slot is announced again.
	_emit_all_cooldowns()


## Takes a skill out of its slot: drops its level and cooldown.
## The reward service may have emptied the slot already, so the cleanup does not depend on finding it.
func remove_skill(skill_id: StringName) -> void:
	_cooldown_totals.erase(skill_id)
	_effects.erase(skill_id)
	_from_end.erase(skill_id)
	var slot := state.active.find(skill_id)
	if slot != -1:
		state.active[slot] = &""
		state.levels.erase(skill_id)
	_cooldowns.erase(skill_id)
	_sync_recorder()
	_emit_all_cooldowns()


func _on_skill_removed(card_id: StringName, slot_kind: StringName) -> void:
	if String(slot_kind).to_upper() != "ACTIVE":
		return
	if hold_picks:
		_held.append(remove_skill.bind(card_id))
		return
	remove_skill(card_id)


func _on_skill_granted(card_id: StringName, slot_kind: StringName, new_level: int, slot_index: int) -> void:
	if String(slot_kind).to_upper() != "ACTIVE":
		return
	if hold_picks:
		_held.append(set_skill_slot.bind(card_id, slot_index, new_level))
		return
	set_skill_slot(card_id, slot_index, new_level)


## A card swapped a held skill out of this slot: the new skill is ready at once.
func apply_swap_wait(skill_id: StringName) -> void:
	var data := _find(skill_id)
	var slot := state.active.find(skill_id)
	if data == null or slot == -1:
		return
	_cooldowns[skill_id] = 0.0
	_cooldown_totals.erase(skill_id)
	_emit_cooldown(slot)


func _on_skill_swapped(card_id: StringName, _slot_index: int) -> void:
	if hold_picks:
		_held.append(apply_swap_wait.bind(card_id))
		return
	apply_swap_wait(card_id)


func _on_reward_picked(card_id: StringName, slot_kind: StringName, new_level: int) -> void:
	if String(slot_kind).to_upper() != "ACTIVE":
		return
	if hold_picks:
		_held.append(set_skill_level.bind(card_id, new_level))
		return
	set_skill_level(card_id, new_level)


## The slots changed in the reward service, which edits the shared state itself: the stars follow, and the HUD is told
## the count again for the slot the skill may have moved to.
func _on_slots_changed(_active: Array, _passive: Array, _levels: Dictionary) -> void:
	_sync_recorder()
	_charges_shown = -1
	_stacks_shown.clear()
	# After every listener of the signal, the HUD included, has taken the new slots.
	_refresh_charges.call_deferred()


## Keeps a StarChartRecorder for as long as Star Chart sits in an active slot, and none otherwise.
func _sync_recorder() -> void:
	var held := state.active.has(StarChartRecorder.SKILL_ID)
	if held == (_recorder != null) or not is_inside_tree():
		return
	if not held:
		_recorder.queue_free()
		_recorder = null
		EventBus.star_chart_recorder_changed.emit(null)
		EventBus.skill_charges_changed.emit(StarChartRecorder.SKILL_ID, 0, 0)
		return
	_recorder = StarChartRecorder.new()
	_recorder.name = "StarChartRecorder"
	add_child(_recorder)
	_recorder.stars_changed.connect(_refresh_charges)
	EventBus.star_chart_recorder_changed.emit(_recorder)
	_charges_shown = -1
	_refresh_charges()


## Tells the HUD the charges of each held skill that keeps some, when they changed.
func _refresh_stacks() -> void:
	for skill_id in STACKED_SKILLS:
		var held := state.active.has(skill_id)
		var count := stacks_of(skill_id) if held else -1
		if _stacks_shown.get(skill_id, -2) == count:
			continue
		_stacks_shown[skill_id] = count
		EventBus.skill_charges_changed.emit(skill_id, maxi(count, 0), STACKED_SKILLS[skill_id] if held else 0)


## Tells the HUD how many stars are within reach of the commander when that changed.
func _refresh_charges() -> void:
	_refresh_stacks()
	if _recorder == null or caster == null:
		return
	var count := _recorder.count_in_reach(caster.global_position)
	if count == _charges_shown:
		return
	_charges_shown = count
	EventBus.skill_charges_changed.emit(StarChartRecorder.SKILL_ID, count, StarChartRecorder.MAX_STARS)


## The commander died: the fires its skills left on enemies go out with the skills. A fire of its sword burns on.
func _put_out_skill_burns() -> void:
	var skills: Array[StringName] = []
	skills.assign(SKILLS.map(func(data: SkillData) -> StringName: return data.id))
	for enemy in get_tree().get_nodes_in_group(&"enemy"):
		if enemy is Enemy:
			(enemy as Enemy).stop_burn_of(skills)


func _caster_can_act() -> bool:
	if caster == null:
		return true
	if caster.get("is_stunned") == true:
		return false
	return caster.get("is_dead") != true


## Direction the caster aims in; forward when the caster has none.
func _aim_dir() -> Vector3:
	var aim: Variant = caster.get("aim_dir")
	return aim if aim is Vector3 else Vector3.FORWARD


## The caster's aim point on the ground, its own position when it has none.
func _aim_point() -> Vector3:
	var at: Variant = caster.get("aim_point")
	return at if at is Vector3 and at != Vector3.INF else caster.global_position


func _find(skill_id: StringName) -> SkillData:
	for data in catalog:
		if data != null and data.id == skill_id:
			return data
	return null


func _valid_slot(slot: int) -> bool:
	return slot >= 0 and slot < state.active.size()


## Switches to the skill state of the RunState in the tree, so the reward service and this runner
## see the same slots. Without a RunState the local state stays.
func _use_run_state_skills() -> void:
	if not is_inside_tree():
		return
	var run_state := get_tree().get_first_node_in_group(&"run_state")
	if run_state == null:
		return
	var shared := run_state.get(&"skill_state") as RunSkillState
	if shared != null:
		state = shared
	if run_state.has_method(&"get_skill_meta_levels"):
		meta_levels.assign(run_state.call(&"get_skill_meta_levels"))


## Every slot shows its skill's cooldown, an empty one shows none.
func _emit_all_cooldowns() -> void:
	for slot in state.active.size():
		if state.active[slot] == &"":
			_emit_empty_cooldown(slot)
		else:
			_emit_cooldown(slot)


## An emptied slot shows no cooldown.
func _emit_empty_cooldown(slot: int) -> void:
	if _valid_slot(slot) and slot < SLOT_IDS.size():
		EventBus.skill_cooldown_changed.emit(SLOT_IDS[slot], 0.0, 0.0)


func _emit_cooldown(slot: int) -> void:
	if not _valid_slot(slot) or slot >= SLOT_IDS.size():
		return
	var skill_id := state.active[slot]
	var data := _find(skill_id)
	if data == null:
		return
	EventBus.skill_cooldown_changed.emit(SLOT_IDS[slot], _cooldowns.get(skill_id, 0.0), _total_of(data, get_level(slot)))
