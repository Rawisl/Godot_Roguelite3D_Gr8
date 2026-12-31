class_name WaveDeck
extends Control
## The wave deck at the top of the HUD. When a wave starts spawning, its enemy types are drawn as
## small face-down cards in a grid hanging under the deck with "Wave N" above them, two a row (three
## when a fifth card would start a third row and the wider grid still keeps clear of the screen
## middle), filled left to right, top to bottom. They turn over one by one showing only the picture
## and the count (the curse card last), then break into neon dots that fly into the deck, which
## pulses. Nothing in the draw takes a click: every click goes through to the battle, so the draw
## never pauses the game or takes input away from it; it runs on real time that Pause stops.
##
## The deck keeps one card per enemy type: a later wave with the same type adds to it. Its number
## is how many of that type are still left, alive or waiting to spawn, and goes down as they die;
## at 0 the card leaves. A curse card belongs to the wave that drew it, shows that wave, never
## merges and leaves when the last unit of that wave is gone. When a wave is cleared, whatever the
## deck still counted for it goes too, such as units the victory wave dropped before they spawned. The deck shows three stacked backs
## and how many cards it holds; hovering it drops the list of cards below it. An empty deck is
## hidden; after being empty it shows again when the dots of the next draw land in it.
##
## The composition comes from EventBus.wave_preview_ready, sent for a wave before it starts; the
## deck keeps it until EventBus.wave_started names that wave. Units are counted down from their
## own wave label, so the Hazard Trial room's units never touch the deck.
## On a campaign map (GameModeData.campaign_map) no wave is numbered: the draw has no title and a curse card no wave.

## Emitted when the draw of a wave is over (the dots reached the deck), for tests.
signal draw_finished(wave_index: int)
## The draw left the screen, landed or cut short: is_drawing() is false from here.
signal draw_closed
signal phone_list_opened

## The deck of the HUD, for the alert banner to wait on its draw.
const GROUP := &"wave_deck"

const PORTRAITS := "res://art/cards/portraits/%s.png"
const CURSE_ICONS := "res://art/icons/curse_%s_icon.png"
const CARD_FONT := preload("res://ui/theme/fonts/BeVietnamPro-Bold.ttf")

## Every weapon in the game, to know whether a boss still drops one.
@export var weapons: Array[WeaponData] = []
## Most enemy cards drawn for one wave.
@export var max_draw := 5
## Most cards in the hover list; older curse cards go first when there are more.
@export var max_list := 8
## Gap between two drawn cards, in pixels.
@export var draw_gap := 8.0
## Size of one drawn card, in pixels; the drawn cards show only their picture.
@export var draw_card_size := Vector2(64, 90)
## Cards a row in the grid under the deck, and the wider row used when the grid would get a third
## row and still stays draw_centre_clearance left of the screen middle.
@export var draw_columns := 2
@export var draw_wide_columns := 3
@export var draw_centre_clearance := 40.0
## Seconds between two cards turning over, and after the last one before they fly.
@export var flip_gap := 0.45
@export var hold_time := 1.4
## Seconds for the dots to reach the deck.
@export var fly_time := 0.55
@export var dot_radius := 9.0

@export_group("Colours")
## Neon colour of the dots and of the deck's pulse (wave_deck_dot in art/palette.md).
@export var dot_color := Color("#6FF2FF")
## Number on the deck and its outline (wave_deck_count, wave_deck_count_outline).
@export var count_color := Color("#D1A152")
@export var count_outline := Color("#1A0F0A")
## "Wave N" over the drawn cards and its outline (wave_deck_title, wave_deck_title_outline).
@export var title_color := Color("#F2E2C2")
@export var title_outline := Color("#140D0A")
## Background of the hover list (wave_deck_list); its border is the card back's.
@export var list_color := Color("#21170FF0")
@export_group("")
## Size of the deck and of one stacked back in it.
@export var back_size := Vector2(66, 88)
## Offset between two stacked backs.
@export var stack_step := Vector2(9, 6)
## Height of one row in the hover list.
@export var row_height := 46.0

## Enemy id -> {count: int, boss: bool, order: int}: one card per type, in the order it came.
var _types: Dictionary = {}
## Curse cards still held, oldest first: {wave: int, id: StringName}.
var _curses: Array[Dictionary] = []
## Wave -> {enemy id: units of that wave and type not gone yet}: a wave's curse card leaves when
## its units are all gone, and a cleared wave takes what is left of its counts off the cards.
var _wave_left: Dictionary = {}
## Wave -> {composition, is_boss, curse}, kept from wave_preview_ready until the wave starts.
var _plans: Dictionary = {}
## Unit instance id -> [enemy id, wave], for the units counted down when they go.
var _tracked: Dictionary = {}
var _order := 0
var _owned_weapons := 1
var _reduced_motion := false
## True while a draw fills an empty deck: it stays hidden until the dots land.
var _wait_for_landing := false

var _stack: Control
var _count_label: Label
var _list: PanelContainer
var _rows: VBoxContainer
var _show: Control
## "Wave N" over the draw, null on a campaign map.
var _show_title: Label
var _show_cards: Array[FlipCard] = []
var _show_wave := 0
var _show_tween: Tween
var _warm_draw: Control
var _pulse_tween: Tween


func _ready() -> void:
	custom_minimum_size = Vector2(110, 114)
	mouse_filter = Control.MOUSE_FILTER_PASS
	_build_stack()
	_build_list()
	_reduced_motion = GameState.get_setting(&"reduced_motion", false) == true
	EventBus.settings_changed.connect(func(_section: StringName, key: StringName, value: Variant) -> void:
		if key == &"reduced_motion":
			_reduced_motion = value == true)
	EventBus.wave_preview_ready.connect(_on_wave_preview_ready)
	EventBus.wave_started.connect(_on_wave_started)
	EventBus.wave_cleared.connect(_on_wave_cleared)
	EventBus.enemy_spawned.connect(_track)
	EventBus.weapon_gained.connect(func(_id: StringName) -> void: _owned_weapons += 1)
	EventBus.run_started.connect(reset)
	add_to_group(ShaderWarmup.UI_GROUP)
	add_to_group(GROUP)
	if PhoneInput.enabled:
		z_index = 1
		_list.resized.connect(_place_mobile_list)
	else:
		mouse_entered.connect(_set_list_open.bind(true))
		mouse_exited.connect(_set_list_open.bind(false))
	_refresh()


## Drops every card and every pending draw, for a new run.
func reset() -> void:
	_finish_show(false)
	_types.clear()
	_curses.clear()
	_wave_left.clear()
	_plans.clear()
	_tracked.clear()
	_order = 0
	_owned_weapons = 1
	_refresh()


## Units of an enemy type the deck still counts; 0 when it holds no card for it.
func count_of(enemy_id: StringName) -> int:
	return int(_types[enemy_id]["count"]) if _types.has(enemy_id) else 0


## Enemy ids of the cards held, boss first, then in the order they came.
func type_ids() -> Array[StringName]:
	var ids: Array[StringName] = []
	for id: StringName in _types:
		ids.append(id)
	ids.sort_custom(func(a: StringName, b: StringName) -> bool:
		if _types[a]["boss"] != _types[b]["boss"]:
			return _types[a]["boss"]
		return _types[a]["order"] < _types[b]["order"])
	return ids


## Waves whose curse card the deck holds, oldest first.
func curse_waves() -> Array[int]:
	var waves: Array[int] = []
	for curse in _curses:
		waves.append(curse["wave"])
	return waves


## Cards held: one per enemy type plus one per curse card.
func held_count() -> int:
	return _types.size() + _curses.size()


## True while the deck itself is on the HUD: it hides while empty.
func is_shown() -> bool:
	return _stack.visible


## True while a wave's cards are in the middle of the screen.
func is_drawing() -> bool:
	return _show != null


## Skips the rest of the draw: the cards go at once and only the dots fly in.
func skip_draw() -> void:
	if _show == null or _show_cards.is_empty():
		return
	if _show_tween != null:
		_show_tween.kill()
	_scatter()


## Rows of the hover list as shown: [title, number text] each.
func list_rows() -> Array[Array]:
	var rows: Array[Array] = []
	for entry in _list_entries():
		rows.append([entry["title"], entry["number"]])
	return rows


func _on_wave_preview_ready(wave_index: int, composition: Dictionary, is_boss: bool,
		modifier_id: StringName) -> void:
	_plans[wave_index] = {"composition": composition.duplicate(), "is_boss": is_boss, "curse": modifier_id}


func _on_wave_started(wave_index: int, _is_boss: bool) -> void:
	for wave: int in _plans.keys():
		if wave < wave_index:
			_plans.erase(wave)
	if not _plans.has(wave_index):
		return
	var plan: Dictionary = _plans[wave_index]
	_plans.erase(wave_index)
	# A wave called early while the last draw still runs: that one goes straight to the deck.
	_finish_show(true)
	var was_empty := held_count() == 0
	var drawn: Array[Dictionary] = []
	var total := 0
	var left: Dictionary = _wave_left.get(wave_index, {})
	var composition: Dictionary = plan["composition"]
	# On a boss wave the plan lists the boss first.
	var boss_id: StringName = composition.keys()[0] if plan["is_boss"] and not composition.is_empty() else &""
	for id: StringName in composition:
		var amount := int(composition[id])
		if amount <= 0:
			continue
		total += amount
		left[id] = int(left.get(id, 0)) + amount
		var boss := id == boss_id
		var merged := _types.has(id)
		if merged:
			_types[id]["count"] = int(_types[id]["count"]) + amount
		else:
			_types[id] = {"count": amount, "boss": boss, "order": _order, "wave": wave_index}
			_order += 1
		drawn.append({"id": id, "boss": boss, "merged": merged})
	# Boss first, then in the order the wave lists them.
	drawn.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["boss"] and not b["boss"])
	drawn = drawn.slice(0, max_draw)
	if total > 0:
		_wave_left[wave_index] = left
	var curse: StringName = plan["curse"]
	if curse != &"" and total > 0:
		_curses.append({"wave": wave_index, "id": curse})
		drawn.append({"id": curse, "curse": true})
	_wait_for_landing = was_empty and not drawn.is_empty()
	_refresh()
	if not drawn.is_empty():
		_start_show(wave_index, drawn)


func _track(node: Node) -> void:
	var enemy := node as Enemy
	if enemy == null or enemy.in_hazard_room or enemy.data == null or enemy.spawn_wave <= 0:
		return
	var key := enemy.get_instance_id()
	if _tracked.has(key):
		return
	_tracked[key] = [enemy.data.id, enemy.spawn_wave]
	# Counted on reaching DEAD (the body may stay a moment for its fall); leaving the tree covers
	# units removed without dying, such as a cull.
	enemy.state_changed.connect(func(new_state: Enums.EnemyState, _old: Enums.EnemyState) -> void:
		if new_state == Enums.EnemyState.DEAD:
			_gone(key))
	enemy.tree_exiting.connect(_gone.bind(key))


func _gone(key: int) -> void:
	if not _tracked.has(key):
		return
	var info: Array = _tracked[key]
	_tracked.erase(key)
	var id: StringName = info[0]
	var wave: int = info[1]
	var left: Dictionary = _wave_left.get(wave, {})
	# A unit the deck never counted (no card for its type in its wave) leaves the counts alone.
	if int(left.get(id, 0)) <= 0:
		return
	left[id] = int(left[id]) - 1
	_take(id, 1)
	if left.values().all(func(amount: int) -> bool: return amount <= 0):
		_drop_wave(wave)
	_refresh()


## Every wave up to wave_index is over: what the deck still counted for them is gone too.
func _on_wave_cleared(wave_index: int) -> void:
	for wave: int in _wave_left.keys():
		if wave > wave_index:
			continue
		var left: Dictionary = _wave_left[wave]
		for id: StringName in left:
			_take(id, int(left[id]))
		_drop_wave(wave)
	_refresh()


func _take(id: StringName, amount: int) -> void:
	if amount <= 0 or not _types.has(id):
		return
	_types[id]["count"] = int(_types[id]["count"]) - amount
	if int(_types[id]["count"]) <= 0:
		_types.erase(id)


func _drop_wave(wave: int) -> void:
	_wave_left.erase(wave)
	_curses = _curses.filter(func(curse: Dictionary) -> bool: return curse["wave"] != wave)


# ---------------------------------------------------------------- deck and hover list

func _build_stack() -> void:
	_stack = Control.new()
	_stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stack.size = custom_minimum_size
	_stack.pivot_offset = custom_minimum_size * 0.5
	add_child(_stack)
	var look: CardLook = FlipCard.BACK_LOOK
	for i in 3:
		var back := Panel.new()
		back.mouse_filter = Control.MOUSE_FILTER_IGNORE
		back.add_theme_stylebox_override(&"panel", _box(look.paper, look.border, 3, 8))
		back.size = back_size
		back.position = Vector2(8, 4) + stack_step * float(i)
		_stack.add_child(back)
	_count_label = Label.new()
	_count_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_count_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_count_label.add_theme_font_override(&"font", CARD_FONT)
	_count_label.add_theme_font_size_override(&"font_size", 34)
	_count_label.add_theme_color_override(&"font_color", count_color)
	_count_label.add_theme_color_override(&"font_outline_color", count_outline)
	_count_label.add_theme_constant_override(&"outline_size", 8)
	_count_label.position = Vector2(8, 4) + stack_step * 2.0
	_count_label.size = back_size
	_stack.add_child(_count_label)


func _build_list() -> void:
	_list = PanelContainer.new()
	_list.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_list.add_theme_stylebox_override(&"panel", _box(list_color, FlipCard.BACK_LOOK.border, 2, 10, 8))
	_list.position = Vector2(0, custom_minimum_size.y + 6)
	_list.visible = false
	add_child(_list)
	_rows = VBoxContainer.new()
	_rows.add_theme_constant_override(&"separation", 4)
	_rows.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_list.add_child(_rows)


func _gui_input(event: InputEvent) -> void:
	if PhoneInput.enabled and event is InputEventScreenTouch and event.pressed:
		_set_list_open(not _list.visible and not BeginnerRun.holds_panels(get_tree()))
		accept_event()

func phone_list_is_open() -> bool:
	return _list.is_visible_in_tree()

func phone_list_contains(event: InputEventScreenTouch) -> bool:
	return Rect2(Vector2.ZERO, size).has_point(make_input_local(event).position) or Rect2(Vector2.ZERO, _list.size).has_point(_list.make_input_local(event).position)

func close_phone_list() -> void:
	_set_list_open(false)

## Opens away from the nearer screen edge: down when the deck sits in the top half.
func _place_mobile_list() -> void:
	var top_half := get_global_rect().get_center().y < get_viewport_rect().size.y * 0.5
	_list.position = Vector2(0, size.y + 6) if top_half else Vector2(0, -_list.size.y - 6)

func _set_list_open(open: bool) -> void:
	_list.visible = open and _stack.visible
	if PhoneInput.enabled and _list.visible:
		phone_list_opened.emit()
		_list.reset_size()
		_place_mobile_list()


func _refresh() -> void:
	if _count_label == null:
		return
	var held := held_count()
	_count_label.text = str(held)
	_stack.visible = held > 0 and not _wait_for_landing
	for i in _stack.get_child_count() - 1:
		# One back per card up to three, so a small deck looks small.
		(_stack.get_child(i) as Control).visible = i < maxi(held, 1)
	for row in _rows.get_children():
		_rows.remove_child(row)
		row.queue_free()
	for entry in _list_entries():
		_rows.add_child(_make_row(entry))
	if not _stack.visible:
		_list.visible = false
	_list.reset_size()


## The cards of the hover list, at most max_list: enemy types (boss first), then curse cards,
## the oldest curse cards dropped first when there are too many.
func _list_entries() -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	for id in type_ids():
		var boss: bool = _types[id]["boss"]
		entries.append({"kind": FlipCard.Kind.BOSS if boss else FlipCard.Kind.ENEMY,
				"title": _name(id, boss, _types[id]["wave"]), "number": "×%d" % count_of(id),
				"icon": _portrait(id, _types[id]["wave"] if boss else 0)})
	var curses := _curses.duplicate()
	var room := maxi(max_list - entries.size(), 0)
	curses = curses.slice(maxi(curses.size() - room, 0))
	for curse in curses:
		entries.append({"kind": FlipCard.Kind.CURSE,
				"title": tr("wave_card.curse.%s.name" % curse["id"]),
				"number": "" if _hides_wave() else UiFormat.tr_fmt(&"hud.wave_value", {"wave": curse["wave"]}),
				"icon": _curse_icon(curse["id"])})
	return entries.slice(0, max_list)


func _make_row(entry: Dictionary) -> Control:
	var look: CardLook = FlipCard.LOOKS[entry["kind"]]
	var row := PanelContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_stylebox_override(&"panel", _box(look.paper, look.border, 2, 6, 4))
	row.custom_minimum_size = Vector2(230, row_height)
	var line := HBoxContainer.new()
	line.add_theme_constant_override(&"separation", 8)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(line)
	var icon := TextureRect.new()
	icon.texture = entry["icon"]
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	icon.custom_minimum_size = Vector2.ONE * (row_height - 10.0)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_child(icon)
	var title := _row_label(entry["title"], 17, look.title_ink)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	line.add_child(title)
	line.add_child(_row_label(entry["number"], 18, look.count_ink))
	return row


func _row_label(text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_override(&"font", CARD_FONT)
	label.add_theme_font_size_override(&"font_size", font_size)
	label.add_theme_color_override(&"font_color", color)
	return label


func _pulse() -> void:
	if _pulse_tween != null:
		_pulse_tween.kill()
	_pulse_tween = _real_tween()
	_stack.scale = Vector2.ONE * 1.15
	# The pulse lights the deck up in the dots' colour.
	var glow := Color.WHITE + dot_color * 0.8
	glow.a = 1.0
	_stack.modulate = glow
	_pulse_tween.tween_property(_stack, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_pulse_tween.parallel().tween_property(_stack, "modulate", Color.WHITE, 0.45)


# ---------------------------------------------------------------- the draw

func _start_show(wave_index: int, drawn: Array[Dictionary]) -> void:
	# A wave called early while the last draw still runs: that one goes straight to the deck.
	_finish_show(true)
	_show_wave = wave_index
	_show = Control.new()
	_show.name = "Draw"
	_show.top_level = true
	# Pause stops the draw; the HUD itself keeps running while paused.
	_show.process_mode = Node.PROCESS_MODE_PAUSABLE
	_show.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_show)
	var screen := get_viewport_rect().size
	_show.position = Vector2.ZERO
	_show.size = screen
	var deck_rect := get_global_rect()
	var left := deck_rect.position.x
	var top := deck_rect.end.y + 4.0
	_show_title = null if _hides_wave() else _add_title(wave_index, Vector2(left, top))
	if _show_title != null:
		top += _show_title.size.y + 4.0
	var columns := draw_grid_columns(drawn.size(), left, screen.x)
	var spots: Array[Vector2] = []
	for i in drawn.size():
		var cell := Vector2(i % columns, floorf(float(i) / float(columns)))
		spots.append(Vector2(left, top) + cell * (draw_card_size + Vector2.ONE * draw_gap) - _draw_margin())
	_show_cards = []
	var first := _add_draw_card(drawn[0], spots[0], 0.0)
	var turned := 0.0 if _reduced_motion else flip_gap * (drawn.size() - 1) + first.flip_time
	_show_tween = _real_tween(_show)
	_show_tween.tween_interval(turned + hold_time)
	_show_tween.tween_callback(_scatter)
	# One card a frame after the first: each card builds two viewports, and a whole wave of them
	# at once held up the frame the wave started in. A card is built long before its turn to flip.
	var show := _show
	var tween := _show_tween
	# Pause stops the draw, so the wait is counted on the clock pause stops too.
	var started := TimeManager.pausable_real_time
	for i in range(1, drawn.size()):
		await get_tree().process_frame
		# Ended, replaced or skipped meanwhile: the cards left are not drawn.
		if _show != show or _show_tween != tween:
			return
		var waited := TimeManager.pausable_real_time - started
		_add_draw_card(drawn[i], spots[i], maxf(flip_gap * i - waited, 0.0))


func _hides_wave() -> bool:
	return GameModeData.of_run(get_tree()).campaign_map


func _add_title(wave_index: int, at: Vector2) -> Label:
	var title := Label.new()
	title.text = UiFormat.tr_fmt(&"hud.wave_value", {"wave": wave_index})
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title.add_theme_font_override(&"font", CARD_FONT)
	title.add_theme_font_size_override(&"font_size", 22)
	title.add_theme_color_override(&"font_color", title_color)
	title.add_theme_color_override(&"font_outline_color", title_outline)
	title.add_theme_constant_override(&"outline_size", 6)
	_show.add_child(title)
	title.size = Vector2(320, 28)
	title.position = at
	return title


func _add_draw_card(entry: Dictionary, spot: Vector2, delay: float) -> FlipCard:
	var card := _make_card(entry)
	card.position = spot
	_show.add_child(card)
	if _reduced_motion:
		card.angle = 0.0
	else:
		card.flip_up(delay)
	_show_cards.append(card)
	return card


## ShaderWarmup builds one drawn card of each kind under the run's white screen, so the first
## wave does not build their viewports, fonts and pictures cold. end_warm_up() takes them away.
func warm_up() -> void:
	end_warm_up()
	_warm_draw = Control.new()
	_warm_draw.name = "WarmDraw"
	_warm_draw.top_level = true
	_warm_draw.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_warm_draw)
	for kind: FlipCard.Kind in [FlipCard.Kind.ENEMY, FlipCard.Kind.BOSS, FlipCard.Kind.CURSE]:
		var card := FlipCard.new()
		card.card_size = draw_card_size
		card.margin = _draw_margin()
		card.picture_only = true
		card.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.kind = kind
		card.title = "Wave"
		card.count = 1
		card.portrait = _portrait(&"grunt")
		card.angle = 0.0
		_warm_draw.add_child(card)


func end_warm_up() -> void:
	if is_instance_valid(_warm_draw):
		_warm_draw.queue_free()
	_warm_draw = null


## Room around a drawn card for its near edge when it turns.
func _draw_margin() -> Vector2:
	# The near edge of a small card needs less room when it turns.
	return Vector2.ONE * ceilf(draw_card_size.x * 0.35)


## Cards a row in the draw grid for count cards: draw_columns, or draw_wide_columns when the
## narrow grid would need a third row and the wider one, starting at left, stays clear of the
## middle of a screen screen_width wide.
func draw_grid_columns(count: int, left: float, screen_width: float) -> int:
	var columns := maxi(1, draw_columns)
	if ceili(float(count) / float(columns)) <= 2 or draw_wide_columns <= columns:
		return columns
	var wide_width := draw_card_size.x * draw_wide_columns + draw_gap * (draw_wide_columns - 1)
	if left + wide_width <= screen_width * 0.5 - draw_centre_clearance:
		return draw_wide_columns
	return columns


func _make_card(entry: Dictionary) -> FlipCard:
	var card := FlipCard.new()
	card.card_size = draw_card_size
	card.margin = _draw_margin()
	card.picture_only = true
	# Clicks go through the cards to the battle behind them.
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if entry.get("curse", false):
		var curse: StringName = entry["id"]
		card.kind = FlipCard.Kind.CURSE
		card.title = tr("wave_card.curse.%s.name" % curse)
		card.traits = tr("wave_card.curse.%s.desc" % curse)
		card.portrait = _curse_icon(curse)
		return card
	var id: StringName = entry["id"]
	card.kind = FlipCard.Kind.BOSS if entry["boss"] else FlipCard.Kind.ENEMY
	card.title = _name(id, entry["boss"], _show_wave)
	card.count = count_of(id)
	card.traits = _boss_note(id, _show_wave) if entry["boss"] else _traits(id)
	card.portrait = _portrait(id, _show_wave if entry["boss"] else 0)
	return card


## The cards break into neon dots that fly into the deck; the deck pulses when they land.
func _scatter() -> void:
	if _show == null:
		return
	var target := _stack.get_global_rect().get_center() - _show.global_position
	var tween := _real_tween(_show).set_parallel()
	for card in _show_cards:
		var centre := card.position + card.size * 0.5
		tween.tween_property(card, "modulate:a", 0.0, 0.18)
		var dot := GlowDot.new()
		dot.color = dot_color
		dot.radius = dot_radius
		dot.position = centre - Vector2.ONE * dot_radius
		_show.add_child(dot)
		tween.tween_property(dot, "position", target - Vector2.ONE * dot_radius, fly_time) \
				.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		tween.tween_property(dot, "scale", Vector2.ONE * 0.5, fly_time)
	if _show_title != null:
		tween.tween_property(_show_title, "modulate:a", 0.0, 0.18)
	_show_cards.clear()
	_show_tween = tween
	tween.chain().tween_callback(_finish_show.bind(true))


## Takes the draw off the screen; landed pulses the deck and reports the draw as finished.
func _finish_show(landed: bool) -> void:
	if _show == null:
		return
	if _show_tween != null:
		_show_tween.kill()
	_show_tween = null
	_show.queue_free()
	_show = null
	_show_title = null
	_show_cards.clear()
	_wait_for_landing = false
	_refresh()
	draw_closed.emit()
	if landed:
		_pulse()
		draw_finished.emit(_show_wave)


# ---------------------------------------------------------------- helpers

## A boss is named by the look its wave gives it, or by its own key: its data reuses the name key of
## its stand-in enemy.
func _name(id: StringName, boss: bool, wave: int) -> String:
	if not boss:
		return EnemyTraits.display_name(id)
	var look := BossLooks.of(id, wave)
	return tr("enemy.%s" % id if look == &"" else BossLooks.look_name_key(look))


func _traits(id: StringName) -> String:
	var names := PackedStringArray()
	for trait_id in EnemyTraits.of(id):
		names.append(EnemyTraits.label(trait_id))
	return ", ".join(names)


## A boss card says that the boss leaves a sword, while one is still left to find.
func _boss_note(id: StringName, wave: int) -> String:
	var run := get_tree().get_first_node_in_group(&"run_state") as RunState
	# The deck shows the boss still to be beaten.
	var order := run.run_bosses_defeated + 1 if run != null else 1
	if _owned_weapons < weapons.size() and GameModeData.of_run(get_tree()).leaves_sword(order, wave, BossLooks.run_schedule()):
		return tr("wave_card.boss_drop")
	return _traits(id)


## wave is the one a boss comes with, 0 for any other enemy.
func _portrait(id: StringName, wave := 0) -> Texture2D:
	var look := BossLooks.of(id, wave) if wave > 0 else &""
	var path := PORTRAITS % (id if look == &"" else look)
	return load(path) as Texture2D if ResourceLoader.exists(path) else null


func _curse_icon(id: StringName) -> Texture2D:
	var path := CURSE_ICONS % id
	return load(path) as Texture2D if ResourceLoader.exists(path) else null


func _box(fill: Color, border: Color, width: int, radius: int, padding := 0) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = border
	box.set_border_width_all(width)
	box.set_corner_radius_all(radius)
	box.set_content_margin_all(padding)
	return box


## A tween on real time, unaffected by the game speed; on a pausable node Pause stops it.
func _real_tween(node: Node = self) -> Tween:
	return node.create_tween().set_ignore_time_scale(true)


## One neon dot: a bright core in a soft halo, drawn around the middle of its rect.
class GlowDot extends Control:
	var color := Color.WHITE
	var radius := 8.0

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		size = Vector2.ONE * radius * 2.0
		pivot_offset = size * 0.5

	func _draw() -> void:
		var middle := Vector2.ONE * radius
		for i in 6:
			var layer := color
			layer.a = 0.12 * float(i + 1) / 6.0
			draw_circle(middle, radius * lerpf(2.6, 1.0, float(i) / 6.0), layer)
		draw_circle(middle, radius, color)
		draw_circle(middle, radius * 0.5, Color.WHITE)
