extends Control
## Fills its skill cells from the run: the round HUD cells, and the square rows of the character sheet.

## Same pool as RewardService, to find each skill's icon and name, merge results included. Active
## skills the pool does not hold yet (given from the cheat panel) are found in SkillRunner.SKILLS.
@export var pool: RewardPool

@export var passive := false

## Tier of each skill in a slot, from the last skill_tiers_changed.
var _tiers: Dictionary = {}
## True while something holds the commander's skills (Commander.silence).
var _silenced := false

func _ready() -> void:
	var cells := get_children()
	for i in cells.size():
		var cell := cells[i] as SkillCell
		cell.visible = i < (GameConfig.skill_slots_passive if passive else GameConfig.skill_slots_active)
		if not passive:
			cell.set_key(_key_text(i))
	_reset()
	EventBus.run_started.connect(_reset)
	EventBus.skill_tiers_changed.connect(func(tiers: Dictionary) -> void: _tiers = tiers)
	EventBus.skill_slots_changed.connect(_on_slots_changed)
	if not passive:
		EventBus.skill_cooldown_changed.connect(_on_cooldown_changed)
		EventBus.skill_charges_changed.connect(_on_charges_changed)
		EventBus.skill_cooldown_cut.connect(_on_cooldown_cut)

## While the commander is silenced every filled slot reads as locked, on the phone too.
func _process(_delta: float) -> void:
	if passive:
		return
	var commander := get_tree().get_first_node_in_group(&"commander")
	var left: Variant = commander.get(&"silenced_left") if commander != null else null
	var held: bool = left is float and left > 0.0
	if held == _silenced:
		return
	_silenced = held
	for cell: SkillCell in get_children():
		cell.lock_tip = &"inferno.silenced" if held else &"hud.skill.locked_tip"
		cell.set_locked(held and cell.skill != null)

## The key comes from the InputMap action, so the label follows the binding.
func _key_text(index: int) -> String:
	if index >= SkillRunner.SLOT_IDS.size():
		return ""
	var action := SkillRunner.SLOT_IDS[index]
	if not InputMap.has_action(action):
		return ""
	for event in InputMap.action_get_events(action):
		var key := event as InputEventKey
		if key != null:
			var code := key.physical_keycode if key.physical_keycode != KEY_NONE else key.keycode
			return OS.get_keycode_string(code)
	return ""

func _reset() -> void:
	for cell: SkillCell in get_children():
		cell.set_skill(null, 0)
		cell.clear_cooldown()
		cell.set_charges(0, 0)

func _on_slots_changed(active_ids: Array, passive_ids: Array, levels: Dictionary) -> void:
	var ids := passive_ids if passive else active_ids
	var cells := get_children()
	for i in cells.size():
		var id: StringName = ids[i] if i < ids.size() else &""
		var cell := cells[i] as SkillCell
		var data := _find_skill(id)
		if data == null or data != cell.skill:
			cell.clear_cooldown()
			cell.set_charges(0, 0)
		cell.tier = int(_tiers.get(id, 0))
		cell.set_skill(data, levels.get(id, 0))

func _on_cooldown_changed(skill_id: StringName, remaining: float, total: float) -> void:
	var index := SkillRunner.SLOT_IDS.find(skill_id)
	if index == -1 or index >= get_child_count():
		return
	(get_child(index) as SkillCell).start_cooldown(remaining, total)

## A passive card cut the cooldown of the skill in this slot: the slot flashes once.
func _on_cooldown_cut(skill_id: StringName) -> void:
	var index := SkillRunner.SLOT_IDS.find(skill_id)
	if index == -1 or index >= get_child_count():
		return
	(get_child(index) as SkillCell).flash_cut()

## The dots of the slot that holds the skill: how many charges it has ready out of most.
func _on_charges_changed(skill_id: StringName, count: int, most: int) -> void:
	for node in get_children():
		var cell := node as SkillCell
		if cell != null and cell.skill != null and cell.skill.id == skill_id:
			cell.set_charges(count, most)

func _find_skill(id: StringName) -> SkillData:
	var data := pool.find_skill(id) if pool != null else null
	if data != null or id == &"":
		return data
	for skill in SkillRunner.SKILLS:
		if skill.id == id:
			return skill
	return null
