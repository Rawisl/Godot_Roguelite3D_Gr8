class_name SkillRunner
extends Node
## Active skill slots of the commander: keys 1-3, slot assignment, levels from
## reward_picked, and cooldowns in game time. Child of the commander; it never reads input
## itself, the commander passes a slot index once CommanderInput has chosen the command.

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
]
const SLOT_IDS: Array[StringName] = [&"skill_1", &"skill_2", &"skill_3"]

## Skill cards the runner knows about. Tests may replace it.
var catalog: Array[SkillData] = SKILLS.duplicate()
var state := RunSkillState.new()
var caster: Node3D
var stat_block: StatBlock

var _cooldowns: Dictionary[StringName, float] = {}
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
## The running channelled skill, if any. Its on_wave points at a runner method, not a lambda, so
## the skill and the runner do not keep each other alive.
var _channel: BladeTempestSkill
var _channel_id: StringName = &""
var _channel_level: int = 0


func _ready() -> void:
	reset()
	EventBus.run_started.connect(reset)
	EventBus.reward_picked.connect(_on_reward_picked)
	EventBus.skill_removed.connect(_on_skill_removed)
	EventBus.skill_granted.connect(_on_skill_granted)
	EventBus.run_ended.connect(_on_run_ended)


func _exit_tree() -> void:
	# The VFX still needs the end signal when the runner leaves mid-channel.
	stop_channel()
	if EventBus.run_ended.is_connected(_on_run_ended):
		EventBus.run_ended.disconnect(_on_run_ended)
	if EventBus.run_started.is_connected(reset):
		EventBus.run_started.disconnect(reset)
	if EventBus.reward_picked.is_connected(_on_reward_picked):
		EventBus.reward_picked.disconnect(_on_reward_picked)
	if EventBus.skill_removed.is_connected(_on_skill_removed):
		EventBus.skill_removed.disconnect(_on_skill_removed)
	if EventBus.skill_granted.is_connected(_on_skill_granted):
		EventBus.skill_granted.disconnect(_on_skill_granted)


## Start of a run: empty slots, no cooldowns.
func reset() -> void:
	stop_channel()
	_use_run_state_skills()
	state.reset()
	_cooldowns.clear()


func _physics_process(delta: float) -> void:
	tick(delta)


## delta is game time (scaled by TimeManager, stopped by Pause).
func tick(delta: float) -> void:
	for skill_id in _cooldowns:
		var current: float = _cooldowns[skill_id]
		if current <= 0.0:
			continue
		var next := maxf(0.0, current - delta)
		_cooldowns[skill_id] = next
		if next == 0.0 or ceili(current) != ceili(next):
			var slot := state.active.find(skill_id)
			if slot != -1:
				_emit_cooldown(slot)
	if _channel != null and (not _caster_can_act() or not _channel.tick(delta)):
		stop_channel()


func is_channeling() -> bool:
	return _channel != null


## Drops the running channel and announces it once. No-op when nothing is channelling.
func stop_channel() -> void:
	if _channel == null:
		return
	var skill_id := _channel_id
	_channel = null
	_channel_id = &""
	EventBus.skill_channel_ended.emit(skill_id)


func get_skill_id(slot: int) -> StringName:
	return state.active[slot] if _valid_slot(slot) else &""


func get_level(slot: int) -> int:
	return state.get_level(get_skill_id(slot))


func get_cooldown_left(slot: int) -> float:
	var skill_id := get_skill_id(slot)
	return _cooldowns.get(skill_id, 0.0) if skill_id != &"" else 0.0


func export_state() -> Dictionary:
	return {"skills": state.to_dict().duplicate(true), "cooldowns": _cooldowns.duplicate(true)}


func import_state(saved: Dictionary) -> void:
	# A channel started under the old slots and levels must not outlive them.
	stop_channel()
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
	var data := _find(get_skill_id(slot))
	if data == null:
		return null
	stop_channel()
	var level := get_level(slot)
	var total := data.get_value(&"cooldown", level)
	_cooldowns[data.id] = total
	_emit_cooldown(slot)
	var mult := 1.0 + (stat_block.get_mul_total(&"skill_damage") if stat_block != null else 0.0)
	match data.id:
		&"whirlwind":
			WhirlwindSkill.cast(caster, data, level, mult)
			EventBus.skill_cast.emit(data.id, slot, level, caster.global_position, data.get_value(&"radius", level))
		&"sword_wave":
			SwordWaveSkill.cast(caster, data, level, mult, _aim_dir())
			EventBus.skill_cast.emit(data.id, slot, level, caster.global_position, data.get_value(&"width", level))
		&"firebomb":
			var aim_point: Variant = caster.get("aim_point")
			var point := FirebombSkill.landing_point(caster, aim_point if aim_point is Vector3 else Vector3.INF, _aim_dir())
			FirebombSkill.cast(caster, data, level, mult, point)
			EventBus.skill_cast.emit(data.id, slot, level, point, data.get_value(&"radius", level))
		&"blade_tempest":
			_channel = BladeTempestSkill.new(caster, data, level, mult)
			_channel.on_wave = _on_channel_wave
			_channel_id = data.id
			_channel_level = level
			EventBus.skill_cast.emit(data.id, slot, level, caster.global_position, data.get_value(&"radius", level))
		&"ground_pound":
			GroundPoundSkill.cast(caster, data, level, mult)
			EventBus.skill_cast.emit(data.id, slot, level, caster.global_position, data.get_value(&"radius", level))
		&"vortex_pull":
			TimedSkill.spawn(VortexPullSkill.new(), caster, data, level, mult, caster.global_position)
			EventBus.skill_cast.emit(data.id, slot, level, caster.global_position, data.get_value(&"radius", level))
		&"gravity_well":
			var well := GravityWellSkill.well_point(caster.global_position, _aim_point(), data.get_value(&"cast_range", level))
			TimedSkill.spawn(GravityWellSkill.new(), caster, data, level, mult, well)
			EventBus.skill_cast.emit(data.id, slot, level, well, data.get_value(&"radius", level))
		&"sky_blade":
			# The commander leaps at the same spot: it clamps its aim point the same way.
			var target := SkyLeap.clamp_target(caster.global_position, _aim_point(), _aim_dir())
			TimedSkill.spawn(SkyBladeSkill.new(), caster, data, level, mult, target)
			EventBus.skill_cast.emit(data.id, slot, level, target, data.get_value(&"radius", level))
		&"triple_dash":
			TimedSkill.spawn(TripleDashSkill.new(), caster, data, level, mult, caster.global_position)
			EventBus.skill_cast.emit(data.id, slot, level, caster.global_position, data.get_value(&"reach", level))
		&"blade_rain":
			TimedSkill.spawn(BladeRainSkill.new(), caster, data, level, mult, caster.global_position)
			EventBus.skill_cast.emit(data.id, slot, level, caster.global_position, data.get_value(&"radius", level))
		_:
			EventBus.skill_cast.emit(data.id, slot, level, caster.global_position, 0.0)
	return data


func _on_channel_wave(origin: Vector3, dir: Vector3) -> void:
	EventBus.skill_wave_fired.emit(_channel_id, origin, dir, _channel_level)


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
	var total := data.get_value(&"cooldown", state.get_level(skill_id))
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
	var total := data.get_value(&"cooldown", state.get_level(skill_id))
	if _cooldowns.get(skill_id, 0.0) > total:
		_cooldowns[skill_id] = total
	# The reward service may have emptied the old slot already, so every slot is announced again.
	_emit_all_cooldowns()


## Takes a skill out of its slot: stops its channel, drops its level and cooldown.
## The reward service may have emptied the slot already, so the cleanup does not depend on finding it.
func remove_skill(skill_id: StringName) -> void:
	if _channel_id == skill_id:
		stop_channel()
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


func _on_run_ended(_end_type: StringName, _summary: Dictionary) -> void:
	stop_channel()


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
	if caster.get("is_commander_mode") == true or caster.get("is_stunned") == true:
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
	EventBus.skill_cooldown_changed.emit(SLOT_IDS[slot], _cooldowns.get(skill_id, 0.0), data.get_value(&"cooldown", get_level(slot)))
