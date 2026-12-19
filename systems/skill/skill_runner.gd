class_name SkillRunner
extends Node
## Active skill slots of the commander: keys 1-3, slot assignment, levels from
## reward_picked, and cooldowns in game time. Child of the commander; it never reads input
## itself, the commander passes a slot index once CommanderInput has chosen the command.
## A skill whose effect stays on the field (a TimedSkill) counts its cooldown from the cast, over the
## effect's length plus the skill's own cooldown, and its slot cannot be swapped out while the effect runs. A skill swapped into a slot starts
## ready, with no cooldown.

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
## Skills whose cooldown starts when their effect ends (TimedSkill.cooldown_from_end), while it runs.
var _from_end: Dictionary[StringName, bool] = {}
## Time left of the last skill taken out of a slot, read by skill_swapped; -1 when none.


func _ready() -> void:
	add_to_group(&"skill_runner")
	reset()
	EventBus.run_started.connect(reset)
	EventBus.reward_picked.connect(_on_reward_picked)
	EventBus.skill_removed.connect(_on_skill_removed)
	EventBus.skill_granted.connect(_on_skill_granted)
	EventBus.skill_swapped.connect(_on_skill_swapped)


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


## Start of a run: empty slots, no cooldowns.
func reset() -> void:
	_use_run_state_skills()
	state.reset()
	reset_meta_cache()
	_cooldowns.clear()
	_effects.clear()
	_cooldown_totals.clear()
	_from_end.clear()


func _physics_process(delta: float) -> void:
	tick(delta)


## delta is game time (scaled by TimeManager, stopped by Pause).
func tick(delta: float) -> void:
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
		if next == 0.0 or ceili(current) != ceili(next):
			var slot := state.active.find(skill_id)
			if slot != -1:
				_emit_cooldown(slot)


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
	_cooldown_totals.clear()
	_emit_all_cooldowns()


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


## The card of a skill at the tier it is held at: the low tier of its pair, the high one after a rank up.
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


## Keeps the effect node of a cast so its slot stays locked, and lengthens the cooldown that started
## at the cast by the effect's length.
func _track(skill_id: StringName, effect: TimedSkill) -> void:
	if effect == null:
		return
	_effects[skill_id] = effect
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


func export_state() -> Dictionary:
	return {"skills": state.to_dict().duplicate(true), "cooldowns": _cooldowns.duplicate(true)}


func import_state(saved: Dictionary) -> void:
	state.from_dict(saved["skills"])
	_cooldowns.assign(saved["cooldowns"])
	for slot in state.active.size():
		_emit_cooldown(slot)


## False for an empty slot, a skill on cooldown, or when the commander cannot act:
## Commander mode, Stunned, dead.
func can_use(slot: int) -> bool:
	var skill_id := get_skill_id(slot)
	if skill_id == &"" or _cooldowns.get(skill_id, 0.0) > 0.0:
		return false
	return _caster_can_act()


## Casts the skill in the slot and starts its cooldown. Returns the SkillData used, null when refused.
func activate(slot: int) -> SkillData:
	if not can_use(slot):
		return null
	var data := boosted(_find(get_skill_id(slot)))
	if data == null:
		return null
	var level := get_level(slot)
	var total := cooldown_of(data.id)
	_cooldowns[data.id] = total
	_cooldown_totals.erase(data.id)
	_emit_cooldown(slot)
	var mult := 1.0 + (stat_block.get_mul_total(&"skill_damage") if stat_block != null else 0.0)
	mult *= SkillCollection.CONFIG.damage_mult(SkillCard.tier_of(held_card(data.id)), meta_level(data.id))
	match data.id:
		&"whirlwind":
			WhirlwindSkill.cast(caster, data, level, mult, is_high_tier(data.id))
			EventBus.skill_cast.emit(data.id, slot, level, caster.global_position, tier_value(data, &"radius", level))
		&"sword_wave":
			SwordWaveSkill.cast(caster, data, level, mult, _aim_dir(), is_high_tier(data.id))
			EventBus.skill_cast.emit(data.id, slot, level, caster.global_position, tier_value(data, &"width", level))
		&"firebomb":
			var aim_point: Variant = caster.get("aim_point")
			var point := FirebombSkill.landing_point(caster, aim_point if aim_point is Vector3 else Vector3.INF, _aim_dir())
			FirebombSkill.cast(caster, data, level, mult, point, is_high_tier(data.id))
			EventBus.skill_cast.emit(data.id, slot, level, point, tier_value(data, &"radius", level))
		&"blade_tempest":
			_track(data.id, TimedSkill.spawn(BladeTempestSkill.new(), caster, data, level, mult, caster.global_position, is_high_tier(data.id)))
			EventBus.skill_cast.emit(data.id, slot, level, caster.global_position, tier_value(data, &"radius", level))
		&"ground_pound":
			GroundPoundSkill.cast(caster, data, level, mult, is_high_tier(data.id))
			EventBus.skill_cast.emit(data.id, slot, level, caster.global_position, tier_value(data, &"radius", level))
		&"vortex_pull":
			_track(data.id, TimedSkill.spawn(VortexPullSkill.new(), caster, data, level, mult, caster.global_position, is_high_tier(data.id)))
			EventBus.skill_cast.emit(data.id, slot, level, caster.global_position, tier_value(data, &"radius", level))
		&"gravity_well":
			var well := GravityWellSkill.well_point(caster.global_position, _aim_point(), tier_value(data, &"cast_range", level))
			_track(data.id, TimedSkill.spawn(GravityWellSkill.new(), caster, data, level, mult, well, is_high_tier(data.id)))
			EventBus.skill_cast.emit(data.id, slot, level, well, tier_value(data, &"radius", level))
		&"sky_blade":
			# The commander leaps at the same spot: it clamps its aim point the same way.
			var target := SkyLeap.clamp_target(caster.global_position, _aim_point(), _aim_dir())
			_track(data.id, TimedSkill.spawn(SkyBladeSkill.new(), caster, data, level, mult, target, is_high_tier(data.id)))
			EventBus.skill_cast.emit(data.id, slot, level, target, tier_value(data, &"radius", level))
		&"triple_dash":
			_track(data.id, TimedSkill.spawn(TripleDashSkill.new(), caster, data, level, mult, caster.global_position, is_high_tier(data.id)))
			EventBus.skill_cast.emit(data.id, slot, level, caster.global_position, tier_value(data, &"reach", level))
		&"blade_rain":
			_track(data.id, TimedSkill.spawn(BladeRainSkill.new(), caster, data, level, mult, caster.global_position, is_high_tier(data.id)))
			EventBus.skill_cast.emit(data.id, slot, level, caster.global_position, tier_value(data, &"radius", level))
		&"spirit_shield":
			_track(data.id, TimedSkill.spawn(SpiritShieldSkill.new(), caster, data, level, mult, caster.global_position, is_high_tier(data.id)))
			EventBus.skill_cast.emit(data.id, slot, level, caster.global_position, data.get_value(&"burst_radius", level))
		&"celestial_rupture":
			var strike := CelestialRuptureSkill.strike_point(caster.global_position, _aim_point(), data.get_value(&"cast_range", level))
			_track(data.id, TimedSkill.spawn(CelestialRuptureSkill.new(), caster, data, level, mult, strike, is_high_tier(data.id)))
			EventBus.skill_cast.emit(data.id, slot, level, strike, data.get_value(&"radius", level))
		&"arcane_lance":
			_track(data.id, TimedSkill.spawn(ArcaneLanceSkill.new(), caster, data, level, mult, caster.global_position, is_high_tier(data.id)))
			EventBus.skill_cast.emit(data.id, slot, level, caster.global_position, data.get_value(&"range", level))
		&"phantom_echo":
			_track(data.id, TimedSkill.spawn(PhantomEchoSkill.new(), caster, data, level, mult, caster.global_position, is_high_tier(data.id)))
			EventBus.skill_cast.emit(data.id, slot, level, caster.global_position, PhantomEchoSkill.OFFSET)
		&"mirror_fox":
			_track(data.id, TimedSkill.spawn(MirrorFoxSkill.new(), caster, data, level, mult, caster.global_position, is_high_tier(data.id)))
			EventBus.skill_cast.emit(data.id, slot, level, caster.global_position, data.get_value(&"radius", level))
		&"torrent":
			var fall := TorrentSkill.fall_point(caster.global_position, _aim_point(), data.get_value(&"cast_range", level))
			_track(data.id, TimedSkill.spawn(TorrentSkill.new(), caster, data, level, mult, fall, is_high_tier(data.id)))
			EventBus.skill_cast.emit(data.id, slot, level, fall, data.get_value(&"radius", level))
		&"wind_step":
			_track(data.id, TimedSkill.spawn(WindStepSkill.new(), caster, data, level, mult, caster.global_position, is_high_tier(data.id)))
			EventBus.skill_cast.emit(data.id, slot, level, caster.global_position, data.get_value(&"radius", level))
		&"fox_fire":
			_track(data.id, TimedSkill.spawn(FoxFireSkill.new(), caster, data, level, mult, caster.global_position, is_high_tier(data.id)))
			EventBus.skill_cast.emit(data.id, slot, level, caster.global_position, data.get_value(&"range", level))
		&"lightning_strike":
			var strike := LightningStrikeSkill.strike_point(caster.global_position, _aim_point(), data.get_value(&"cast_range", level))
			LightningStrikeSkill.cast(caster, data, level, mult, strike)
			EventBus.skill_cast.emit(data.id, slot, level, strike, data.get_value(&"radius", level))
		_:
			EventBus.skill_cast.emit(data.id, slot, level, caster.global_position, 0.0)
	return data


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
