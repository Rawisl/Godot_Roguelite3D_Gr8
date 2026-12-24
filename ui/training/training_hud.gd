class_name TrainingHud
extends CanvasLayer
## The training room's own HUD over the run HUD. Top right, a button opens the skill board: every
## active and passive skill of the reward pool with its level now, then every weapon, which is in
## hand as soon as it is picked. An active skill the account has no card of is off until a chest gives
## one. Picking an active skill first asks
## which tier of its pair it takes (the low or the high one), in the same window as the slot question;
## then picking asks which of the three slots of its kind it goes into (each slot shows what sits there); RewardService.grant puts it
## there, and picking the skill already in that slot raises its level. The run pauses while the board
## or the slot question is up. On the left, the damage board lists what each hit source did to the
## dummies on its last cast and in total, with a button that starts the count again. A button beside
## the skills one leaves the room.

const ROW_FONT := preload("res://ui/theme/fonts/BeVietnamPro-SemiBold.ttf")
const BUTTON_FONT := preload("res://ui/theme/fonts/BeVietnamPro-Bold.ttf")
## The forge and shop button: its plates and word colours dress the board's skill and slot buttons.
const STALL_BUTTON := preload("res://ui/hud/parts/stall_button.tscn")

## Text colour of a damage row.
@export var row_color := Color(0.949, 0.9373, 0.902)
## On phones the round corner buttons sit where the top-right buttons are on PC: the row moves down
## this far (design pixels).
@export var phone_row_drop := 120.0
## Icon size on the board's skill buttons and the slot buttons.
@export var icon_size := 64
@export var slot_icon_size := 72
## Icon and font size on the board's weapon buttons, smaller than the skills': three to a row.
@export var weapon_icon_size := 40
@export var weapon_font_size := 17
## On phones the weapon buttons are this tall, so a finger can hit them.
@export var phone_weapon_height := 72
## Font size on the board's skill buttons and the slot buttons.
@export var card_font_size := 22
## Font size on the tier buttons, larger than the slot buttons' to fill their bigger face.
@export var tier_font_size := 44
## Ring drawn over the plain skill icons on the board and the slot buttons (palette `training_icon_ring`):
## its colour and its inner and outer edge as a share of the icon's half size. The plain icons' disc
## ends at about 0.775, so an inner edge below that leaves no gap for the button colour.
@export var icon_ring_color := Color("#D92B2B")
@export var icon_ring_inner := 0.74
@export var icon_ring_outer := 0.96
## The icon and its ring on a button that is off.
@export var off_icon_color := Color(1.0, 1.0, 1.0, 0.35)
## Keyboard focus ring on the board's buttons (palette `training_focus`).
@export var focus_color := Color("#F2EFE6")

@onready var _open_button: StallButton = %OpenSkills
@onready var _leave_button: StallButton = %Leave
@onready var _board: Control = %Board
@onready var _close_board: Button = %CloseBoard
@onready var _weapon_grid: GridContainer = %WeaponGrid
@onready var _active_grid: GridContainer = %ActiveGrid
@onready var _passive_grid: GridContainer = %PassiveGrid
@onready var _ask: Control = %SlotAsk
@onready var _ask_title: Label = %AskTitle
@onready var _slots: HBoxContainer = %Slots
@onready var _tiers: HBoxContainer = %Tiers
@onready var _cancel_ask: StallButton = %CancelAsk
@onready var _damage_rows: VBoxContainer = %DamageRows
@onready var _damage_empty: Label = %DamageEmpty
@onready var _reset_damage: StallButton = %ResetDamage
@onready var _total_value: Label = %TotalValue
@onready var _per_second_value: Label = %PerSecondValue
@onready var _dps_value: Label = %DpsValue

var _service: TrainingService
var _picked: SkillData
var _picked_level := 1
## Tier picked for _picked, or -1 for a skill without a tier pair (it keeps its card's tier).
var _picked_tier := -1
var _summary_left := 0.0
var _paused := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_board.hide()
	_ask.hide()
	if PhoneInput.enabled:
		var row := _open_button.get_parent() as Control
		row.offset_top += phone_row_drop
		row.offset_bottom += phone_row_drop
	# The top row and the reset button are pressed while the run plays, where the HUD takes focus
	# off any button: like the forge's buttons they never take it (StallButton has no focus).
	_open_button.show_offer(tr(&"training.skills"), null, -1, true)
	_leave_button.show_offer(tr(&"training.leave"), null, -1, true)
	_reset_damage.show_offer(tr(&"training.damage.reset"), null, -1, true)
	_cancel_ask.show_offer(tr(&"training.cancel"), null, -1, true)
	_cancel_ask.focus_mode = Control.FOCUS_ALL
	_open_button.pressed.connect(_open_board)
	_close_board.pressed.connect(_close_all)
	_cancel_ask.pressed.connect(_close_ask)
	_leave_button.pressed.connect(_leave)
	_reset_damage.pressed.connect(func() -> void:
		if _service != null:
			_service.reset_damage())
	for button: Button in _slots.get_children():
		_dress(button)
		_ring_icon(button)
		button.pressed.connect(_on_slot.bind(button.get_index()))
	for button: Button in _tiers.get_children():
		_dress(button)
		button.add_theme_font_size_override(&"font_size", tier_font_size)
		button.pressed.connect(_on_tier.bind(button.get_index()))
	EventBus.skill_slots_changed.connect(func(_a: Array, _p: Array, _l: Dictionary) -> void:
		if _board.visible:
			_fill_board())
	_service = get_tree().get_first_node_in_group(&"training") as TrainingService
	if _service != null:
		_service.damage_changed.connect(_show_damage)
	_show_damage([])


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel") and (_board.visible or _ask.visible):
		if _ask.visible:
			_close_ask()
		else:
			_close_all()
		get_viewport().set_input_as_handled()


func _rewards() -> RewardService:
	return get_tree().get_first_node_in_group(&"reward_service") as RewardService


## The cards the board offers: active and passive skills of the pool, no tower cards.
func _cards(kind: SkillData.Kind) -> Array[SkillData]:
	var out: Array[SkillData] = []
	var rewards := _rewards()
	if rewards == null:
		return out
	for data in rewards.get_catalog():
		if data != null and data.kind == kind and data.tower_type == &"" and not out.has(data):
			out.append(data)
	return out


func _open_board() -> void:
	_fill_board()
	_board.show()
	_hold_pause(true)


func _close_all() -> void:
	_ask.hide()
	_board.hide()
	_hold_pause(false)


func _fill_board() -> void:
	_fill_grid(_active_grid, _cards(SkillData.Kind.ACTIVE))
	_fill_grid(_passive_grid, _cards(SkillData.Kind.PASSIVE))
	_fill_weapons()


## True when the account has a card of the skill, at any tier. Only active skills come from chests.
func _is_owned(data: SkillData, owned: Array[StringName]) -> bool:
	return data.kind != SkillData.Kind.ACTIVE \
			or owned.any(func(card_id: StringName) -> bool: return SkillCard.skill_of(card_id) == data.id)


func _fill_grid(grid: GridContainer, cards: Array[SkillData]) -> void:
	for child in grid.get_children():
		grid.remove_child(child)
		child.queue_free()
	var rewards := _rewards()
	var owned := SkillCollection.owned_cards(SaveManager.get_section(SaveManager.META))
	for data in cards:
		var cell := VBoxContainer.new()
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cell.add_theme_constant_override(&"separation", 6)
		var button := Button.new()
		_dress(button)
		button.custom_minimum_size = Vector2(0, icon_size + 20)
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.icon = _plain_icon(data)
		button.expand_icon = false
		_ring_icon(button)
		button.add_theme_constant_override(&"icon_max_width", icon_size)
		var level := rewards.state.get_level(data.id) if rewards != null else 0
		button.text = tr(data.name_key) if level == 0 \
				else UiFormat.tr_fmt(&"training.skill_level", {"name": tr(data.name_key), "level": level})
		button.tooltip_text = UiFormat.plain(SkillText.description(data))
		button.focus_mode = Control.FOCUS_ALL
		if not _is_owned(data, owned):
			button.disabled = true
			button.focus_mode = Control.FOCUS_NONE
			button.text = "%s\n%s" % [tr(data.name_key), tr(&"training.locked")]
		cell.add_child(button)
		# The levels open under the skill: one button per level, each asks for a slot.
		var levels := HBoxContainer.new()
		levels.visible = false
		levels.add_theme_constant_override(&"separation", 6)
		for n in range(1, data.get_max_level() + 1):
			var pick := Button.new()
			_dress(pick)
			pick.add_theme_font_size_override(&"font_size", card_font_size - 2)
			pick.custom_minimum_size.y = 46
			pick.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			pick.text = UiFormat.tr_fmt(&"training.level", {"level": n})
			pick.focus_mode = Control.FOCUS_ALL
			pick.pressed.connect(_ask_tier.bind(data, n))
			levels.add_child(pick)
		cell.add_child(levels)
		button.pressed.connect(_toggle_levels.bind(levels))
		grid.add_child(cell)


## Every weapon of the game, the base sword first; the one in hand is greyed out. The effect is in
## the tooltip, so a button stays small.
func _fill_weapons() -> void:
	for child in _weapon_grid.get_children():
		_weapon_grid.remove_child(child)
		child.queue_free()
	var run_state := get_tree().get_first_node_in_group(&"run_state") as RunState
	if run_state == null:
		return
	for id: StringName in [RunState.BASE_WEAPON] + GameConfig.boss_drop_weapons:
		var data := load(RunState.WEAPON_DATA_PATH % id) as WeaponData
		if data == null:
			continue
		var button := Button.new()
		_dress(button)
		button.add_theme_font_size_override(&"font_size", weapon_font_size)
		button.custom_minimum_size = Vector2(0, phone_weapon_height if PhoneInput.enabled else weapon_icon_size + 12)
		button.clip_text = true
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.icon = data.icon
		button.expand_icon = false
		button.add_theme_constant_override(&"icon_max_width", weapon_icon_size)
		button.text = tr(data.name_key)
		button.tooltip_text = tr(StringName("weapon.effect." + str(data.effect_id)))
		button.disabled = id == run_state.equipped_weapon
		button.focus_mode = Control.FOCUS_ALL
		button.pressed.connect(_take_weapon.bind(id))
		_weapon_grid.add_child(button)


func _take_weapon(id: StringName) -> void:
	var run_state := get_tree().get_first_node_in_group(&"run_state") as RunState
	if run_state != null:
		run_state.equip_weapon(id)
	_close_all()


## Opens the levels of one skill and closes the others.
func _toggle_levels(levels: Control) -> void:
	var open := not levels.visible
	for grid: GridContainer in [_active_grid, _passive_grid]:
		for cell in grid.get_children():
			(cell.get_child(1) as Control).visible = false
	levels.visible = open
	if open:
		(levels.get_child(0) as Button).grab_focus.call_deferred()


## The tier question for an active skill at level: its low and high tier, in the slot question's
## window; a single tier skill (SkillData.single_tier) offers only its own tier. A passive skill has one tier and
## goes straight to the slot question.
func _ask_tier(data: SkillData, level: int) -> void:
	var rewards := _rewards()
	var config := rewards.config if rewards != null else null
	if data.kind != SkillData.Kind.ACTIVE or config == null:
		_ask_slot(data, level, -1)
		return
	_picked = data
	_picked_level = level
	var low := config.tier_of(data.id)
	# The slot buttons are filled first so the tier row takes the slot row's width: the window keeps
	# its size from one question to the next.
	_fill_slots(data)
	_tiers.custom_minimum_size.x = _slots.get_combined_minimum_size().x
	_ask_title.text = UiFormat.tr_fmt(&"training.ask_tier", {"name": tr(data.name_key)})
	for i in _tiers.get_child_count():
		var button := _tiers.get_child(i) as Button
		button.text = UiFormat.tr_fmt(&"training.tier", {"tier": _tier_name(low + i)})
		button.visible = i == 0 or not data.single_tier
	_slots.hide()
	_tiers.show()
	_ask.show()
	(_tiers.get_child(0) as Button).grab_focus.call_deferred()


func _on_tier(index: int) -> void:
	var rewards := _rewards()
	if _picked == null or rewards == null or rewards.config == null:
		return
	_ask_slot(_picked, _picked_level, rewards.config.tier_of(_picked.id) + index)


func _tier_name(tier: int) -> String:
	var names: Array = RewardConfig.Tier.keys()
	return names[clampi(tier, 0, names.size() - 1)]


## The slot question for data at level: three buttons, each with the skill that sits in that slot now.
func _ask_slot(data: SkillData, level: int, tier: int) -> void:
	_picked = data
	_picked_level = level
	_picked_tier = tier
	_tiers.hide()
	_slots.show()
	_ask_title.text = UiFormat.tr_fmt(&"training.ask", {"name": tr(data.name_key), "level": level})
	_fill_slots(data)
	_ask.show()
	(_slots.get_child(0) as Button).grab_focus.call_deferred()


## Each slot button shows the slot and the skill of data's kind that sits there now.
func _fill_slots(data: SkillData) -> void:
	var rewards := _rewards()
	var group: Array = []
	if rewards != null:
		group = rewards.state.active if data.kind == SkillData.Kind.ACTIVE else rewards.state.passive
	for i in _slots.get_child_count():
		var button := _slots.get_child(i) as Button
		var held: StringName = group[i] if i < group.size() else &""
		var held_data := rewards.find_card_data(held) if rewards != null and held != &"" else null
		button.icon = _plain_icon(held_data, rewards.state.get_tier(held) if held_data != null else 0)
		button.queue_redraw()
		button.add_theme_constant_override(&"icon_max_width", slot_icon_size)
		var held_text := tr(&"training.empty")
		if held_data != null:
			held_text = UiFormat.tr_fmt(&"training.skill_level", {"name": tr(held_data.name_key), "level": rewards.state.get_level(held)})
		button.text = "%s\n%s" % [UiFormat.tr_fmt(&"training.slot", {"slot": i + 1}), held_text]
		button.disabled = false


func _on_slot(slot: int) -> void:
	var rewards := _rewards()
	if _picked == null or rewards == null:
		return
	rewards.grant(_picked, slot, _picked_level, _picked_tier)
	_picked = null
	_close_all()


## The stall button's plates and colours on a plain Button, which keeps its own icon and text; a
## focus ring is added, since the board and the slot question are used with keys while paused.
func _dress(button: Button) -> void:
	var stall := STALL_BUTTON.instantiate() as StallButton
	for state: StringName in [&"normal", &"hover", &"pressed", &"hover_pressed", &"disabled"]:
		button.add_theme_stylebox_override(state, stall.get_theme_stylebox(state))
	var ring := StyleBoxFlat.new()
	ring.draw_center = false
	ring.set_border_width_all(3)
	ring.border_color = focus_color
	ring.set_corner_radius_all(16)
	ring.set_expand_margin_all(4)
	button.add_theme_stylebox_override(&"focus", ring)
	for colour: StringName in [&"font_color", &"font_hover_color", &"font_pressed_color", &"font_focus_color", &"font_hover_pressed_color"]:
		button.add_theme_color_override(colour, stall.ready_color)
	button.add_theme_color_override(&"font_disabled_color", stall.off_color)
	button.add_theme_color_override(&"icon_disabled_color", off_icon_color)
	button.add_theme_font_override(&"font", BUTTON_FONT)
	button.add_theme_font_size_override(&"font_size", card_font_size)
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	stall.free()


## The skill's icon without its drawn ring at a tier, or its own icon when it has no plain one.
func _plain_icon(data: SkillData, tier := 0) -> Texture2D:
	if data == null:
		return null
	return TierRing.plain_icon(data, tier) if data.icon_plain != null else data.icon


## Draws a ring over the button's icon, where Button draws it: on the left and centred in height on the
## board, centred at the top on the slot buttons.
func _ring_icon(button: Button) -> void:
	button.draw.connect(func() -> void:
		if button.icon == null:
			return
		var style := button.get_theme_stylebox(&"normal")
		var content := Rect2(Vector2.ZERO, button.size)
		if style != null:
			content = content.grow_individual(-style.get_margin(SIDE_LEFT), -style.get_margin(SIDE_TOP),
					-style.get_margin(SIDE_RIGHT), -style.get_margin(SIDE_BOTTOM))
		var icon_size := button.icon.get_size()
		var widest := button.get_theme_constant(&"icon_max_width")
		if widest > 0 and icon_size.x > widest:
			icon_size *= widest / icon_size.x
		var corner := Vector2(content.position.x, content.position.y + (content.size.y - icon_size.y) * 0.5)
		if button.icon_alignment == HORIZONTAL_ALIGNMENT_CENTER:
			corner.x = content.position.x + (content.size.x - icon_size.x) * 0.5
		if button.vertical_icon_alignment == VERTICAL_ALIGNMENT_TOP:
			corner.y = content.position.y
		var half := minf(icon_size.x, icon_size.y) * 0.5
		var width := half * (icon_ring_outer - icon_ring_inner)
		var radius := half * (icon_ring_outer + icon_ring_inner) * 0.5
		button.draw_arc(corner + icon_size * 0.5, radius, 0.0, TAU, 64,
				icon_ring_color * off_icon_color if button.disabled else icon_ring_color, width, true))


func _close_ask() -> void:
	_picked = null
	_picked_tier = -1
	_ask.hide()


func _show_damage(rows: Array) -> void:
	for child in _damage_rows.get_children():
		_damage_rows.remove_child(child)
		child.queue_free()
	_damage_empty.visible = rows.is_empty()
	var rewards := _rewards()
	for row: Dictionary in rows:
		var id: StringName = row["id"]
		var name := tr(&"training.damage.sword") if id == TrainingService.SWORD \
				else tr(&"training.damage.other") if id == TrainingService.OTHER \
				else tr(rewards.find_card_data(id).name_key) if rewards != null and rewards.find_card_data(id) != null \
				else String(id)
		_damage_rows.add_child(_line(name, str(row["total"])))
	_show_summary()


## One line of the damage board: what on the left, how much on the right.
func _line(what: String, value: String) -> HBoxContainer:
	var line := HBoxContainer.new()
	for text in [what, value]:
		var label := Label.new()
		label.text = text
		label.add_theme_font_override(&"font", ROW_FONT)
		label.add_theme_font_size_override(&"font_size", 20)
		label.add_theme_color_override(&"font_color", row_color)
		line.add_child(label)
	(line.get_child(0) as Label).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	(line.get_child(0) as Label).clip_text = true
	return line


## Total, total per second and DPS; DPS falls as the recent hits age, so it is read again often.
func _show_summary() -> void:
	var summary := _service.damage_summary() if _service != null else {"total": 0, "per_second": 0.0, "dps": 0.0}
	_total_value.text = str(summary["total"])
	_per_second_value.text = "%.1f" % summary["per_second"]
	_dps_value.text = "%.1f" % summary["dps"]


func _process(delta: float) -> void:
	_summary_left -= delta
	if _summary_left <= 0.0:
		_summary_left = 0.25
		_show_summary()


func _leave() -> void:
	_close_all()
	var run_state := get_tree().get_first_node_in_group(&"run_state") as RunState
	if run_state != null:
		run_state.end_run(&"ABANDONED")


func _hold_pause(on: bool) -> void:
	if on == _paused:
		return
	_paused = on
	if on:
		TimeManager.request_pause(TimeManager.REASON_GUIDE)
	else:
		TimeManager.release_pause(TimeManager.REASON_GUIDE)


func _exit_tree() -> void:
	_hold_pause(false)
