class_name TownStallPanel
extends Control
## The window of one stall of the fortress quarter. The shop sells the run's items for gold; the
## smithy repairs weapons for Mithril; the allies' stall raises the allies of the run for gold. It closes on its close button, a click or tap outside the
## window, the pause key (the hint in the footer), the interact key (not shown, players find it on
## their own), and when the commander is no longer in the quarter. A nearby interaction also ends when walking out of reach.
## In the tutorial a stall stays open until its parts are done (the close button greys out) and does
## not open again once they are (TutorialService.holds_stall, stall_finished).

const GROUP := &"town_stall_panel"
const ROW_SCENE := preload("res://ui/hud/parts/town_stall_row.tscn")
const WEAPON_PATH := "res://data/weapons/%s.tres"
const GOLD_ICON := preload("res://art/icons/gold_icon.png")
const MITHRIL_ICON := preload("res://art/icons/mithril_icon.png")
const ITEM_ICONS := {
	TownSupplies.POTION: preload("res://art/icons/ui/potion_icon.svg"),
	TownSupplies.SCROLL: preload("res://art/icons/ui/scroll_icon.svg"),
	TownSupplies.FULL_REPAIR: preload("res://art/icons/emergency_repair_icon.png"),
}
const ITEM_NAMES := {
	TownSupplies.POTION: &"hud.shop.potion",
	TownSupplies.SCROLL: &"hud.shop.scroll",
	TownSupplies.FULL_REPAIR: &"hud.shop.full_repair",
}
const ITEM_DETAILS := {
	TownSupplies.POTION: &"hud.shop.potion_desc",
	TownSupplies.SCROLL: &"hud.shop.scroll_desc",
	TownSupplies.FULL_REPAIR: &"hud.shop.full_repair_desc",
}
const ITEM_KEYS := {
	TownSupplies.POTION: TownSupplies.ACTION_POTION,
	TownSupplies.SCROLL: TownSupplies.ACTION_SCROLL,
}
const BLOCK_KEYS := {
	TownSupplies.BLOCK_CARRY_FULL: &"hud.shop.carry_full",
	TownSupplies.BLOCK_NO_GOLD: &"hud.shop.no_gold",
	TownSupplies.BLOCK_USED: &"hud.shop.used",
	TownSupplies.BLOCK_NOTHING: &"hud.shop.nothing",
}
const ALLY_BLOCK_KEYS := {
	AllySquad.BLOCK_MAX: &"hud.allies.max",
	AllySquad.BLOCK_LOST: &"hud.allies.lost",
	AllySquad.BLOCK_NO_GOLD: &"hud.shop.no_gold",
}
## Short names for keys whose engine name is long.
const KEY_SHORT := {"Escape": "Esc"}

@export var stall: StringName = TownArea.STALL_SHOP

var _opened_from_afar := false

var _rows: Array[TownStallRow] = []

@onready var _crest_icon: TextureRect = %CrestIcon
@onready var _title: Label = %Title
@onready var _purse_icon: TextureRect = %PurseIcon
@onready var _purse_value: Label = %PurseValue
@onready var _close: Button = %Close
@onready var _rows_box: VBoxContainer = %Rows
@onready var _empty: Control = %Empty
@onready var _empty_title: Label = %EmptyTitle
@onready var _empty_text: Label = %EmptyText
@onready var _close_key: Label = %CloseKey
@onready var _close_hint: Label = %CloseHint


func _ready() -> void:
	add_to_group(GROUP)
	var shop := stall == TownArea.STALL_SHOP
	var trade_lesson := RunLoader.lesson == &"trade"
	var coin: Texture2D = MITHRIL_ICON if stall == TownArea.STALL_SMITHY else GOLD_ICON
	_crest_icon.texture = coin
	_purse_icon.texture = coin
	_title.text = tr(TownStallPrompt.NAME_KEYS[stall])
	_empty_title.text = tr(&"hud.smithy.none_title")
	_empty_text.text = tr(&"hud.smithy.none")
	_close_key.text = key_text(&"pause")
	_close_hint.text = tr(&"hud.stall.close_hint")
	_close.pressed.connect(_try_close)
	($Dim as Control).gui_input.connect(_on_dim_input)
	# This lesson hands out the sword itself and holds each window until the task is done.
	if trade_lesson:
		_empty_text.hide()
		_close.hide()
	if PhoneInput.enabled or trade_lesson:
		_close_hint.get_parent().hide()
	if shop:
		for item in TownSupplies.items():
			var row := _add_row(item, [&"Buy"])
			var key := "" if trade_lesson and PhoneInput.enabled else key_text(ITEM_KEYS.get(item, &""))
			row.show_item(ITEM_ICONS[item], tr(ITEM_NAMES[item]), key)
			row.show_tag(tr(&"hud.shop.once_per_run") if item == TownSupplies.FULL_REPAIR else "")
	elif stall == TownArea.STALL_ALLIES:
		EventBus.ally_joined.connect(_add_ally)
	else:
		for id in GameConfig.boss_drop_weapons:
			var weapon := load(WEAPON_PATH % id) as WeaponData
			var row := _add_row(id, [&"Repair", &"RepairFull"])
			row.show_item(weapon.icon, tr(weapon.name_key), "")
			row.show_tag("")
	EventBus.town_stall_requested.connect(_on_requested)
	EventBus.commander_died.connect(hide)
	EventBus.run_started.connect(hide)
	EventBus.run_ended.connect(hide.unbind(2))
	hide()


static func is_any_open(tree: SceneTree) -> bool:
	for panel in tree.get_nodes_in_group(GROUP):
		if (panel as CanvasItem).visible:
			return true
	return false


func _unhandled_input(event: InputEvent) -> void:
	if not visible or event.is_echo():
		return
	if event.is_action_pressed(TownStallPrompt.ACTION) or event.is_action_pressed(&"pause"):
		if _held():
			return
		get_viewport().set_input_as_handled()
		hide()


func _process(_delta: float) -> void:
	if visible and not TimeManager.is_paused and not ScreenManager.has_dialog() and not _held():
		if not TownStallPrompt.usable_inside(get_tree()) \
				or (not _opened_from_afar and TownStallPrompt.stall_in_reach(get_tree()) != stall):
			hide()
	if visible:
		_close.disabled = _held()
		refresh()


func _on_requested(id: StringName) -> void:
	var guide := BeginnerRun.find(get_tree())
	if guide != null and not guide.allows_stall(id):
		return
	var tutorial := get_tree().get_first_node_in_group(&"tutorial") as TutorialService
	if id == TownArea.STALL_ALLIES and not AllySquad.has_allies(get_tree()):
		return
	# A stall the tutorial keeps shut opens nothing and closes nothing.
	if tutorial != null and tutorial.stall_locked(id):
		return
	visible = id == stall
	if visible:
		_opened_from_afar = TownStallPrompt.stall_in_reach(get_tree()) != stall
		refresh()


## Prices, counts and which buttons work. Cheap enough to run every frame while open.
func refresh() -> void:
	match stall:
		TownArea.STALL_SHOP:
			_refresh_shop()
		TownArea.STALL_ALLIES:
			_refresh_allies()
		_:
			_refresh_smithy()


## The panel's window on screen; the panel itself spans the whole screen for its dim.
func window_rect() -> Rect2:
	return (get_node(^"Window") as Control).get_global_rect()


## The window's own width, before any zoom from shift_window.
## The dim round the window takes every click and touch: a press there closes the window, and nothing
## under it gets the press (a phone sends the touch and a mouse press made from it).
func _on_dim_input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton or event is InputEventScreenTouch or event is InputEventScreenDrag):
		return
	get_viewport().set_input_as_handled()
	if event is InputEventMouseButton and event.pressed:
		_try_close()


func _try_close() -> void:
	if not _held():
		hide()


## True while the tutorial keeps this stall open.
func _held() -> bool:
	var guide := BeginnerRun.find(get_tree())
	if guide != null and guide.market_target() == stall:
		return true
	var tutorial := get_tree().get_first_node_in_group(&"tutorial") as TutorialService
	return tutorial != null and tutorial.holds_stall(stall)


## The close button's rect on screen, for the tutorial to point at.
func close_rect() -> Rect2:
	return _close.get_global_rect()


func window_width() -> float:
	return (get_node(^"Window") as Control).size.x


## Moves the window sideways from the middle of the screen by x pixels and zooms it round its
## middle (0 and 1 put it back), so a card beside it stays readable on a narrow screen too.
func shift_window(x: float, zoom := 1.0) -> void:
	var window := get_node(^"Window") as Control
	var half := window.custom_minimum_size.x * 0.5
	window.offset_left = -half + x
	window.offset_right = half + x
	window.pivot_offset = window.size * 0.5
	window.scale = Vector2.ONE * zoom


## The row of an item or a weapon, null when the panel has none.
func get_row(id: StringName) -> Control:
	for row in _rows:
		if row.id == id:
			return row
	return null


## The button of a row, for the shop "Buy", for the smithy "Repair" and "RepairFull".
func get_button(id: StringName, button: StringName) -> Button:
	for row in _rows:
		if row.id == id:
			return row.extra_button if button == &"RepairFull" else row.main_button
	return null


func _refresh_shop() -> void:
	var supplies := _supplies()
	var gold := get_tree().get_first_node_in_group(&"gold_manager") as GoldManager
	_purse_value.text = str(gold.gold if gold != null else 0)
	if supplies == null:
		return
	var values := {"pct": roundi(GameConfig.potion_heal_pct * 100.0), "seconds": UiFormat.num(GameConfig.scroll_cast_time)}
	for row in _rows:
		row.show_details(UiFormat.tr_fmt(ITEM_DETAILS[row.id], values))
		match row.id:
			TownSupplies.POTION:
				row.show_stock(supplies.potions, GameConfig.potion_max_carry)
			TownSupplies.SCROLL:
				row.show_stock(supplies.scrolls, GameConfig.scroll_max_carry)
			_:
				row.show_stock(0, 0)
		var block := supplies.block_reason(row.id)
		var price := TownSupplies.price(row.id)
		var buy := row.main_button
		var guide := BeginnerRun.find(get_tree())
		if guide != null and guide.market_target() == stall and guide.needs(row.id) == 0:
			buy.show_offer("", GOLD_ICON, price, false)
			row.show_notes("")
			continue
		match block:
			TownSupplies.BLOCK_NONE:
				buy.show_offer("", GOLD_ICON, price, true)
				row.show_notes("")
			TownSupplies.BLOCK_NO_GOLD:
				buy.show_offer("", GOLD_ICON, price, false, false)
				row.show_notes(tr(BLOCK_KEYS[block]))
			_:
				if BLOCK_KEYS.has(block):
					buy.show_offer(tr(BLOCK_KEYS[block]), null, -1, false)
				else:
					buy.show_offer("", GOLD_ICON, price, false)
				row.show_notes("")
		buy.tooltip_text = tr(BLOCK_KEYS[block]) if BLOCK_KEYS.has(block) else ""


func _refresh_smithy() -> void:
	var run := _run_state()
	_purse_value.text = str(run.mithril if run != null else 0)
	var shown := 0
	for row in _rows:
		var id := row.id
		row.visible = run != null and run.owned_weapons.has(id) and run.get_max_durability(id) > 0
		if not row.visible:
			continue
		shown += 1
		row.show_durability(run.get_durability(id), run.get_max_durability(id))
		var block := run.repair_block_reason(id)
		var full_cost := run.repair_full_cost(id)
		var one := row.main_button
		var full := row.extra_button
		var add_text := UiFormat.tr_fmt(&"hud.smithy.repair", {"amount": GameConfig.weapon_repair_per_mithril})
		var full_text := tr(&"hud.smithy.repair_full")
		row.show_extra(block != RunState.BLOCK_FULL)
		row.show_notes("")
		match block:
			RunState.BLOCK_FULL:
				one.show_offer(tr(&"hud.smithy.full"), null, -1, false)
			RunState.BLOCK_NO_MITHRIL:
				one.show_offer(add_text, MITHRIL_ICON, 1, false, false)
				full.show_offer(full_text, MITHRIL_ICON, full_cost, false, false)
				row.show_notes(tr(&"hud.smithy.no_mithril"))
			RunState.BLOCK_NONE:
				one.show_offer(add_text, MITHRIL_ICON, 1, true)
				var enough := run.mithril >= full_cost
				full.show_offer(full_text, MITHRIL_ICON, full_cost, enough, enough)
			_:
				one.show_offer(add_text, MITHRIL_ICON, 1, false)
				full.show_offer(full_text, MITHRIL_ICON, full_cost, false)
	_rows_box.visible = shown > 0
	_empty.visible = shown == 0


## One row for each ally, in the order of their slots. The first one of a run clears those of the run before.
func _add_ally(slot: int, data: AllyData) -> void:
	if slot == 0:
		for row in _rows:
			row.queue_free()
		_rows.clear()
	_add_row(data.id, [&"Upgrade"]).show_item(data.avatar, tr(data.name_key), "")


func _refresh_allies() -> void:
	var squad := AllySquad.find(get_tree())
	var purse := get_tree().get_first_node_in_group(&"gold_manager") as GoldManager
	_purse_value.text = str(purse.gold if purse != null else 0)
	if squad == null or squad.allies.size() != _rows.size():
		return
	for slot in _rows.size():
		var row := _rows[slot]
		var ally := squad.allies[slot]
		var block := squad.block_reason(slot)
		var price := ally.data.upgrade_cost(ally.level)
		row.show_tag(UiFormat.tr_fmt(&"hud.allies.level", {"level": ally.level}))
		row.show_track(ally.level, ally.data.max_level(), ally.data.skill_levels)
		row.show_notes("")
		match block:
			AllySquad.BLOCK_MAX:
				row.show_details(tr(&"hud.allies.max_text"))
			AllySquad.BLOCK_LOST:
				row.show_details(UiFormat.tr_fmt(&"hud.ally.lost_tip", {"name": tr(ally.data.name_key)}))
			_:
				_show_gains(row, ally)
		match block:
			AllySquad.BLOCK_NONE:
				row.main_button.show_offer("", GOLD_ICON, price, true)
			AllySquad.BLOCK_NO_GOLD:
				row.main_button.show_offer("", GOLD_ICON, price, false, false)
				row.show_notes(tr(ALLY_BLOCK_KEYS[block]))
			AllySquad.BLOCK_MAX, AllySquad.BLOCK_LOST:
				row.main_button.show_offer(tr(ALLY_BLOCK_KEYS[block]), null, -1, false)
			_:
				row.main_button.show_offer("", GOLD_ICON, price, false)


## What the next level of an ally adds, and the skill it opens.
func _show_gains(row: TownStallRow, ally: AllyHero) -> void:
	var data := ally.data
	var next := ally.level + 1
	var opened := data.skill_opened_at(next)
	var opens := ""
	if opened >= 0:
		var skill := data.skill_at(opened)
		var key := &"hud.allies.gain_skill" if skill != null else &"hud.allies.gain_skill_empty"
		opens = UiFormat.tr_fmt(key, {"key": opened + 1, "skill": tr(skill.name_key) if skill != null else ""})
	row.show_gains(UiFormat.tr_fmt(&"hud.allies.gain", {"hp": data.hp_at(next) - data.hp_at(ally.level),
			"attack": UiFormat.num(data.attack_at(next) - data.attack_at(ally.level))}), opens)


func _on_button(id: StringName, button: StringName) -> void:
	match button:
		&"Upgrade":
			EventBus.ally_upgrade_requested.emit(_rows.find(get_row(id)))
		&"Buy":
			var supplies := _supplies()
			var guide := BeginnerRun.find(get_tree())
			if guide != null and guide.market_target() == stall and guide.needs(id) == 0:
				return
			if supplies != null:
				supplies.buy(id)
		&"Repair":
			var run := _run_state()
			if run != null:
				run.repair_weapon(id)
		&"RepairFull":
			var run := _run_state()
			if run != null:
				run.repair_weapon_full(id)
	refresh()


func _add_row(id: StringName, buttons: Array) -> TownStallRow:
	var row := ROW_SCENE.instantiate() as TownStallRow
	_rows_box.add_child(row)
	row.id = id
	row.main_button.pressed.connect(_on_button.bind(id, buttons[0]))
	if buttons.size() > 1:
		row.extra_button.pressed.connect(_on_button.bind(id, buttons[1]))
	row.show_extra(buttons.size() > 1)
	_rows.append(row)
	return row


## The key bound to an action, as the panels show it. Empty when the action has no key.
static func key_text(action: StringName) -> String:
	if action == &"" or not InputMap.has_action(action):
		return ""
	for event in InputMap.action_get_events(action):
		var key := event as InputEventKey
		if key != null:
			var text := OS.get_keycode_string(key.physical_keycode if key.physical_keycode != KEY_NONE else key.keycode)
			return KEY_SHORT.get(text, text)
	return ""


func _supplies() -> TownSupplies:
	var commander := get_tree().get_first_node_in_group(&"commander")
	return commander.get(&"town_supplies") as TownSupplies if commander != null else null


func _run_state() -> RunState:
	return get_tree().get_first_node_in_group(&"run_state") as RunState
