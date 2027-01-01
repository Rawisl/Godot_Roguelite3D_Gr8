extends "res://tests/passive_lab.gd"
## Battle lab. Run with F6. The passive lab in the game's own third-person view, with everything of a fight on one panel: three active
## skills, the ten passive cards and the six swords, on enemies that fight back.
## The mouse turns the view, WASD moves, the left button attacks, 1-3 cast, Space dodges and T changes between third person and
## the view from above, as in a run. H opens and shuts the panel; the cursor is free while it is open, or while Alt is held.
## G fills the bar of Ma Kiếm or of Lôi Kiếm, F plays the last blow, R the combo without end, B drops the enemies again, K, J and L are those of the
## passive lab.

## Skills in the slots at the start, by their place in SkillRunner.SKILLS.
const FIRST_SKILLS: Array[int] = [0, 1, 2]
## Nodes in it free the cursor (CameraRig).
const FREES_CURSOR := &"frees_cursor"

var _is_ready := false

@onready var _view_rig: CameraRig = $CameraRig
@onready var _slot_picks: Array[OptionButton] = [%CastPick, %CastPick2, %CastPick3]


func _ready() -> void:
	super()
	_is_ready = true
	for slot in FIRST_SKILLS.size():
		_set_slot(FIRST_SKILLS[slot], slot)
	_panel.add_to_group(FREES_CURSOR)
	_toggle_panel()
	# The view of the runs, but towards the enemies of the lab.
	_view_rig.corridor_chase = _view_rig.corridor_chase.duplicate()
	_view_rig.corridor_chase.start_yaw_deg = 0.0
	_view_rig.toggle_view()


## The rig shows the lab, not the camera of the other labs.
func _set_view(_view_wanted: View) -> void:
	pass


func _set_cast(index: int) -> void:
	if _is_ready:
		_set_slot(index, 0)


## Puts a skill in a slot. One that is in another slot changes places with the one it takes the place of.
func _set_slot(index: int, slot: int) -> void:
	var runner := _runner()
	var id := _skill_ids[index]
	var old := runner.get_skill_id(slot)
	if old == id:
		return
	var other := runner.state.active.find(id)
	for held: StringName in [old, id]:
		if held != &"" and runner.state.active.has(held):
			runner.remove_skill(held)
	runner.set_skill_slot(id, slot, 1)
	if other >= 0 and old != &"":
		runner.set_skill_slot(old, other, 1)
	for i in _slot_picks.size():
		_slot_picks[i].select(_skill_ids.find(runner.get_skill_id(i)))
	_announce_slots()


## Fills the bar of the sword in hand: the rage of Ma Kiếm, or the charge that turns Lôi Kiếm into a greatsword.
func _fill_rage() -> void:
	super()
	var swings: DragonSwings = _commander._dragon_swings
	if SWORDS[_sword] == &"chain_lightning" and not _commander.is_greatsword():
		for i in 2:
			swings.charge(_commander._held_weapon)


func _toggle_panel() -> void:
	super()
	if _panel.visible:
		_panel.add_to_group(FREES_CURSOR)
	elif _panel.is_in_group(FREES_CURSOR):
		_panel.remove_from_group(FREES_CURSOR)


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	# T is the rig's here.
	if key != null and key.keycode == KEY_T:
		return
	super(event)
	if key != null and key.pressed and not key.echo and key.keycode == KEY_B:
		_spawn_crowd()


func _build_skill_rows() -> void:
	super()
	for slot in range(1, _slot_picks.size()):
		for data in SkillRunner.SKILLS:
			_slot_picks[slot].add_item(tr(data.name_key))
		_slot_picks[slot].item_selected.connect(_set_slot.bind(slot))
	(%HighTier as CheckButton).toggled.connect(func(on: bool) -> void:
		for id in _skill_ids:
			_runner().high_tier[id] = on)
