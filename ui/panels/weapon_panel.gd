class_name WeaponPanel
extends PanelContainer
## The run's weapons: the owned ones with range and effect numbers, the others locked as boss
## drops. Picking a row equips it at once, in every wave state. RunState decides what is refused
## (a broken weapon, the swap cooldown, Pause) and the rows show it. Each owned weapon shows its
## durability and a button that repairs it for Mithril.
# TODO(kiezroth): the new panel layout (PNL-21) is W12-MH11: Mithril in the header, the anvil icon
# on the repair button, the "-1 Mithril" number, and a refused pick shaking its card.

signal closed

## Every weapon a run can own, in the order of the rows.
@export var weapons: Array[WeaponData] = []
## Base sword range; the panel shows it times the weapon's range_mult.
@export var stats: CharacterStats

var _owned: Array[StringName] = [RunState.BASE_WEAPON]
var _equipped: StringName = RunState.BASE_WEAPON

@onready var _title: Label = %Title
@onready var _close: Button = %CloseButton
@onready var _hint: Label = %Hint
@onready var _rows: GridContainer = %Rows

func _ready() -> void:
	_title.text = tr(&"panel.weapon.title")
	%TitleIcon.texture = preload("res://art/icons/weapons/base_icon.png")

	_close.pressed.connect(closed.emit)
	var rows := _rows.get_children()
	for i in rows.size():
		(rows[i] as WeaponRow).pressed.connect(_on_row_pressed.bind(i))
		(rows[i] as WeaponRow).repair_pressed.connect(_on_repair_pressed.bind(i))
	EventBus.run_started.connect(_on_run_started)
	EventBus.weapon_equipped.connect(_on_equipped)
	EventBus.weapon_gained.connect(_on_gained)
	EventBus.weapon_durability_changed.connect(_on_durability_changed)
	EventBus.mithril_changed.connect(_on_state_changed.unbind(2))
	EventBus.state_changed.connect(_on_state_changed.unbind(1))

func open() -> void:
	_sync_from_run()
	refresh()
	for row: WeaponRow in _rows.get_children():
		if row.visible and row.button_pressed and not row.disabled:
			row.grab_focus()
			return
	_close.grab_focus()

func navigate(event: InputEvent) -> void:
	var scroll := _rows.get_parent() as ScrollContainer
	for action in [&"ui_page_up", &"ui_page_down"]:
		if event.is_action_pressed(action, true):
			var direction := -1 if action == &"ui_page_up" else 1
			scroll.scroll_vertical += direction * roundi(scroll.size.y)
			return
	for action in [&"ui_left", &"ui_right", &"ui_up", &"ui_down"]:
		if not event.is_action_pressed(action, true):
			continue
		var owner := get_viewport().gui_get_focus_owner()
		if owner == null or not is_ancestor_of(owner):
			_close.grab_focus()
			return
		var side: Side = {&"ui_left": SIDE_LEFT, &"ui_right": SIDE_RIGHT,
			&"ui_up": SIDE_TOP, &"ui_down": SIDE_BOTTOM}[action]
		var next := owner.find_valid_focus_neighbor(side)
		if next != null and is_ancestor_of(next):
			next.grab_focus()
		return

func refresh() -> void:
	var rs := _run_state()
	var cooldown := rs.weapon_swap_cd if rs != null else 0.0
	_hint.visible = cooldown > 0.0
	_hint.text = UiFormat.tr_fmt(&"hud.weapon.cooldown", {"seconds": ceili(cooldown)})
	var rows := _rows.get_children()
	for i in rows.size():
		var row := rows[i] as WeaponRow
		row.visible = i < weapons.size()
		if not row.visible:
			continue
		var data := weapons[i]
		var block := rs.equip_block_reason(data.id) if rs != null else RunState.BLOCK_NONE
		row.show_weapon(data, _owned.has(data.id), data.id == _equipped, block,
			_range_text(data), _effect_text(data))
		if rs != null:
			row.show_durability(_owned.has(data.id), rs.get_durability(data.id), rs.get_max_durability(data.id),
				rs.repair_block_reason(data.id), GameConfig.weapon_repair_per_mithril)

func _range_text(data: WeaponData) -> String:
	var base_range := stats.sword_range if stats != null else 0.0
	return UiFormat.tr_fmt(&"panel.weapon.range", {"range": format_number(base_range * data.range_mult)})

## The numbers come from the weapon's params: each key as it is, and key_x100 as a whole percent.
func _effect_text(data: WeaponData) -> String:
	var values := {}
	for key in data.params:
		var value: float = data.params[key]
		values[str(key)] = format_number(value)
		values[str(key) + "_x100"] = roundi(value * 100.0)
	return UiFormat.tr_fmt(StringName("weapon.%s.desc" % data.id), values)

## Whole numbers without ".0" (3 s, not 3.0 s), others with up to two decimals.
static func format_number(value: float) -> String:
	if is_equal_approx(value, roundf(value)):
		return str(roundi(value))
	return String.num(value, 2)

func _run_state() -> RunState:
	return get_tree().get_first_node_in_group(&"run_state") as RunState

## RunState holds the list; the panel reads it again each time it opens.
func _sync_from_run() -> void:
	var rs := _run_state()
	if rs == null:
		return
	_owned = rs.owned_weapons.duplicate()
	_equipped = rs.equipped_weapon

func _on_row_pressed(index: int) -> void:
	var data := weapons[index]
	var rs := _run_state()
	if rs != null:
		rs.equip_weapon(data.id)
	refresh()

func _on_repair_pressed(index: int) -> void:
	var rs := _run_state()
	if rs != null:
		rs.repair_weapon(weapons[index].id)
	refresh()

func _on_run_started() -> void:
	_owned = [RunState.BASE_WEAPON]
	_equipped = RunState.BASE_WEAPON
	if visible:
		refresh()

func _on_equipped(weapon_id: StringName) -> void:
	_equipped = weapon_id
	if not _owned.has(weapon_id):
		_owned.append(weapon_id)
	if visible:
		refresh()

func _on_gained(weapon_id: StringName) -> void:
	if not _owned.has(weapon_id):
		_owned.append(weapon_id)
	if visible:
		refresh()

func _on_durability_changed(_weapon_id: StringName, _value: int, _max_value: int) -> void:
	if visible:
		refresh()

func _on_state_changed(_new_state: StringName = &"") -> void:
	if visible:
		refresh()
