class_name TownStallPanel
extends PanelContainer
## Placeholder-look panel of one stall of the fortress quarter. The shop sells the run's items for
## gold; the smithy repairs weapons for Mithril. It closes on its button, the interact or pause key,
## and when the commander is no longer in the stall's reach.

const GROUP := &"town_stall_panel"
const PANEL_SIZE := Vector2(1100, 700)
const WEAPON_PATH := "res://data/weapons/%s.tres"
const ITEM_NAMES := {
	TownSupplies.POTION: &"hud.shop.potion",
	TownSupplies.SCROLL: &"hud.shop.scroll",
	TownSupplies.FULL_REPAIR: &"hud.shop.full_repair",
}
const BLOCK_KEYS := {
	TownSupplies.BLOCK_CARRY_FULL: &"hud.shop.carry_full",
	TownSupplies.BLOCK_NO_GOLD: &"hud.shop.no_gold",
	TownSupplies.BLOCK_USED: &"hud.shop.used",
	TownSupplies.BLOCK_NOTHING: &"hud.shop.nothing",
}

@export var stall: StringName = TownArea.STALL_SHOP

## One entry per row: "id", "row", "label" and the buttons.
var _rows: Array[Dictionary] = []
var _header: Label
var _none: Label


func _ready() -> void:
	add_to_group(GROUP)
	custom_minimum_size = PANEL_SIZE
	set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_MINSIZE)
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	grow_vertical = Control.GROW_DIRECTION_BOTH
	var body := VBoxContainer.new()
	body.add_theme_constant_override(&"separation", 16)
	add_child(body)
	var title := Label.new()
	title.theme_type_variation = &"HudLabel"
	title.text = tr(TownStallPrompt.NAME_KEYS[stall])
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_child(title)
	var content := VBoxContainer.new()
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override(&"separation", 20)
	body.add_child(content)
	_header = _label(content)
	_header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if stall == TownArea.STALL_SHOP:
		for item in TownSupplies.ITEMS:
			_add_row(content, item, [&"Buy"])
	else:
		for id in GameConfig.boss_drop_weapons:
			_add_row(content, id, [&"Repair", &"RepairFull"])
		_none = _label(content)
		_none.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_none.text = tr(&"hud.smithy.none")
	var close := Button.new()
	close.name = "Close"
	close.focus_mode = Control.FOCUS_NONE
	close.text = tr(&"hud.stall.close")
	close.pressed.connect(hide)
	body.add_child(close)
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
		get_viewport().set_input_as_handled()
		hide()


func _process(_delta: float) -> void:
	# A pause keeps the panel; walking away, leaving or opening the overview closes it.
	if visible and not TimeManager.is_paused and not ScreenManager.has_dialog() \
			and TownStallPrompt.stall_in_reach(get_tree()) != stall:
		hide()
	if visible:
		refresh()


func _on_requested(id: StringName) -> void:
	visible = id == stall
	if visible:
		refresh()


## Prices, counts and which buttons work. Cheap enough to run every frame while open.
func refresh() -> void:
	if stall == TownArea.STALL_SHOP:
		_refresh_shop()
	else:
		_refresh_smithy()


## The button of a row, for the shop "Buy", for the smithy "Repair" and "RepairFull".
func get_button(id: StringName, button: StringName) -> Button:
	for entry in _rows:
		if entry["id"] == id:
			return entry[button]
	return null


func _refresh_shop() -> void:
	var supplies := _supplies()
	var gold := get_tree().get_first_node_in_group(&"gold_manager") as GoldManager
	_header.text = UiFormat.tr_fmt(&"hud.shop.gold", {"gold": gold.gold if gold != null else 0})
	if supplies == null:
		return
	for entry in _rows:
		var item: StringName = entry["id"]
		var values := {"pct": roundi(GameConfig.potion_heal_pct * 100.0), "seconds": UiFormat.num(GameConfig.scroll_cast_time)}
		if item == TownSupplies.POTION:
			values.merge({"count": supplies.potions, "max": GameConfig.potion_max_carry, "key": key_text(TownSupplies.ACTION_POTION)})
		elif item == TownSupplies.SCROLL:
			values.merge({"count": supplies.scrolls, "max": GameConfig.scroll_max_carry, "key": key_text(TownSupplies.ACTION_SCROLL)})
		(entry["label"] as Label).text = UiFormat.tr_fmt(ITEM_NAMES[item], values)
		var block := supplies.block_reason(item)
		var buy: Button = entry[&"Buy"]
		buy.disabled = block != TownSupplies.BLOCK_NONE
		buy.text = tr(BLOCK_KEYS[block]) if BLOCK_KEYS.has(block) and block != TownSupplies.BLOCK_NO_GOLD \
				else UiFormat.tr_fmt(&"hud.shop.buy", {"price": TownSupplies.price(item)})
		buy.tooltip_text = tr(BLOCK_KEYS[block]) if BLOCK_KEYS.has(block) else ""


func _refresh_smithy() -> void:
	var run := _run_state()
	_header.text = UiFormat.tr_fmt(&"hud.smithy.mithril", {"mithril": run.mithril if run != null else 0})
	var shown := 0
	for entry in _rows:
		var id: StringName = entry["id"]
		var row: Control = entry["row"]
		row.visible = run != null and run.owned_weapons.has(id) and run.get_max_durability(id) > 0
		if not row.visible:
			continue
		shown += 1
		var weapon := load(WEAPON_PATH % id) as WeaponData
		(entry["label"] as Label).text = "%s   %d/%d" % [tr(weapon.name_key), run.get_durability(id), run.get_max_durability(id)]
		var block := run.repair_block_reason(id)
		var full_cost := run.repair_full_cost(id)
		var one: Button = entry[&"Repair"]
		var full: Button = entry[&"RepairFull"]
		one.text = UiFormat.tr_fmt(&"hud.smithy.repair", {"amount": GameConfig.weapon_repair_per_mithril})
		full.text = UiFormat.tr_fmt(&"hud.smithy.repair_full", {"cost": full_cost})
		one.disabled = block != RunState.BLOCK_NONE
		full.disabled = block != RunState.BLOCK_NONE or run.mithril < full_cost
	_none.visible = shown == 0


func _on_button(id: StringName, button: StringName) -> void:
	match button:
		&"Buy":
			var supplies := _supplies()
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


func _add_row(parent: Control, id: StringName, buttons: Array) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 16)
	parent.add_child(row)
	var label := _label(row)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var entry := {"id": id, "row": row, "label": label}
	for button_name: StringName in buttons:
		var button := Button.new()
		button.name = button_name
		button.focus_mode = Control.FOCUS_NONE
		button.custom_minimum_size = Vector2(230, 64)
		button.pressed.connect(_on_button.bind(id, button_name))
		row.add_child(button)
		entry[button_name] = button
	_rows.append(entry)


func _label(parent: Control) -> Label:
	var label := Label.new()
	label.theme_type_variation = &"HudLabel"
	parent.add_child(label)
	return label


static func key_text(action: StringName) -> String:
	for event in InputMap.action_get_events(action):
		var key := event as InputEventKey
		if key != null:
			return OS.get_keycode_string(key.physical_keycode if key.physical_keycode != KEY_NONE else key.keycode)
	return ""


func _supplies() -> TownSupplies:
	var commander := get_tree().get_first_node_in_group(&"commander")
	return commander.get(&"town_supplies") as TownSupplies if commander != null else null


func _run_state() -> RunState:
	return get_tree().get_first_node_in_group(&"run_state") as RunState
