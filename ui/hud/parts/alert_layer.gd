class_name AlertLayer
extends Control
## Shows alert_requested: T1 as the banner in the middle, T2 and T3 as toasts of one shape in a
## single column below the upper-right controls, on oak planks: T2 stained red with a warning mark, T3
## plain with a notice mark. At most one banner and three
## toasts at once. A new toast pushes out the oldest one that is not more urgent than itself; when
## all three are more urgent it waits, and what waits is shown by tier, then by time. The same alert
## is not shown again within repeat_gap (params "repeat" = true skips that, for countdowns).
## Lifetimes run in real time, so x2, x3 and Pause do not change them. The panels are placed in the
## scene; nothing is created here.
## Each panel has a tone mark, the main line and optional smaller lines: params "sub_key" (read with
## the same params) or params "subs", up to three {"key", "params"} entries. An alert with
## params "merge" replaces the one of the same group still on screen or waiting, and restarts its
## time, instead of stacking a second toast.
## A banner with params "tone" = &"prompt" asks the player to do something instead of warning: a bare
## "!" and an orange edge in place of the red warning triangle.
## params "hold" = true keeps an alert up until an alert of its "merge" group comes with
## params "close" = true, which takes it away (shown or waiting) and shows nothing.
## While a reminder's arrow shows (ReminderArrows) the toasts wait: the ones on screen step aside and come
## back with the time they had left, new ones are queued. The banner and an alert with params "urgent" =
## true show all the same, in the place of the oldest one that stepped aside where no other is free, and the
## arrow steps aside for them.
## A banner asked for while the wave deck draws a wave's cards waits for the draw to end: both sit in
## the top middle of the screen, and the banner would cover the cards (params "now" skips the wait).

## How long each tier stays, in real seconds.
@export var banner_time := 3.0
@export var toast_time := 6.5
## How long a new toast takes to slide in from the right, in real seconds.
@export var slide_time := 0.25
## Least time a toast that stepped aside for a reminder stays once it is back, in real seconds.
@export var back_time := 3.0
## Gap before the same alert key may show again, in real seconds.
@export var repeat_gap := 5.0
## Toasts on screen at once, T2 and T3 together.
@export var max_toasts := 3
## Widest the banner may get before its lines wrap (1920 wide layout).
@export var max_centre_width := 611.0
## Distance of the banner from the top of the screen.
@export var banner_top := 266.0
## Smallest height of a toast and the gap between two of them.
@export var toast_height := 77.0
@export var toast_gap := 12.0
## Stacks the toasts from the top of the column down, newest at the top, or from the bottom up.
@export var stack_down := false

@export_group("Toast looks")
@export var orange_style: StyleBox
@export var yellow_style: StyleBox
## Orange edge and mark of a prompt banner.
@export var toast_orange := Color(0.9608, 0.6, 0.2471)
## The toasts are oak planks, stained red for T2: their mark is cream like the words on them.
@export var toast_mark := Color("#fff7d5")

var _queue: Array[Dictionary] = []
var _last_shown: Dictionary = {}  # key -> real time it was last queued
## Found when a banner first asks, then kept: its draw_closed lets out a banner held back by the draw.
var _deck: WaveDeck
var _order := 0
## The toasts wait for a reminder's arrow to go.
var _held := false

@onready var _banner: PanelContainer = %Banner
## The banner's own look, and the orange one of a prompt banner.
var _banner_style: StyleBox
var _banner_mark_color: Color
var _prompt_style: StyleBoxFlat
@onready var _column: Control = %ToastColumn

func _ready() -> void:
	for panel in _toasts():
		panel.minimum_size_changed.connect(_layout, CONNECT_DEFERRED)
	_hide_all()
	EventBus.alert_requested.connect(_on_alert_requested)
	EventBus.run_started.connect(clear)

## Drops what is shown and what waits, for a new run.
func clear() -> void:
	_queue.clear()
	_last_shown.clear()
	_hide_all()

func _hide_all() -> void:
	for panel in _all_panels():
		panel.visible = false
		panel.set_meta(&"until", 0.0)
		panel.set_meta(&"aside", false)

func _on_alert_requested(tier: int, key: StringName, params: Dictionary) -> void:
	var now := TimeManager.real_time
	if params.get("close", false):
		_close(params.get("merge", &""))
		return
	if params.has("merge") and _merge(key, params):
		_last_shown[key] = now
		return
	if not params.get(&"repeat", params.get("repeat", false)):
		if _last_shown.has(key) and now - float(_last_shown[key]) < repeat_gap:
			return
	_last_shown[key] = now
	_order += 1
	_queue.append({"tier": clampi(tier, 1, 3), "key": key, "params": params, "order": _order})
	_pump()

func _deck_drawing() -> bool:
	if not is_instance_valid(_deck):
		_deck = get_tree().get_first_node_in_group(WaveDeck.GROUP) as WaveDeck
		if _deck == null:
			return false
		_deck.draw_closed.connect(_on_deck_closed)
	return _deck.is_drawing()

func _on_deck_closed() -> void:
	_pump()
	_layout()

func _process(_delta: float) -> void:
	var now := TimeManager.real_time
	_hold(ReminderArrows.holds_alerts(get_tree()))
	var freed := false
	for panel in _all_panels():
		if panel.visible and now >= float(panel.get_meta(&"until", 0.0)):
			panel.visible = false
			freed = true
	if freed:
		_pump()
		_layout()
	for toast in _toasts():
		if toast.visible:
			toast.position.x = _slide_offset(toast)

## Sends the toasts that can wait aside as a reminder's arrow comes, and brings them back once it has gone.
func _hold(held: bool) -> void:
	if held == _held:
		return
	_held = held
	var now := TimeManager.real_time
	for toast in _toasts():
		if held and toast.visible and not toast.get_meta(&"urgent", false):
			toast.set_meta(&"aside", true)
			toast.set_meta(&"left", float(toast.get_meta(&"until", 0.0)) - now)
			toast.visible = false
		elif not held and toast.get_meta(&"aside", false):
			toast.set_meta(&"aside", false)
			toast.set_meta(&"until", now + maxf(float(toast.get_meta(&"left")), back_time))
			toast.set_meta(&"shown_at", now)
			toast.visible = true
	_pump()
	_layout()


## True while the banner or an urgent toast is on screen.
func shows_urgent() -> bool:
	return _banner.visible or _toasts().any(func(toast: PanelContainer) -> bool:
		return toast.visible and toast.get_meta(&"urgent", false))


## Shows what fits, T1 first, then by tier, then oldest.
func _pump() -> void:
	_queue.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return a.tier < b.tier if a.tier != b.tier else a.order < b.order)
	var waiting: Array[Dictionary] = []
	for item in _queue:
		if not _try_show(item):
			waiting.append(item)
	_queue = waiting

func _try_show(item: Dictionary) -> bool:
	var tier: int = item.tier
	var panel: PanelContainer
	if tier == 1:
		if _banner.visible or (_deck_drawing() and not item.params.get("now", false)):
			return false
		panel = _banner
		_style_banner(item.params.get("tone", &"") == &"prompt")
	else:
		if _held and not item.params.get("urgent", false):
			return false
		panel = _toast_for(tier, item.params.get("urgent", false))
		if panel == null:
			return false
		_style_toast(panel, tier)
	_fill(panel, item.key, item.params)
	panel.set_meta(&"tier", tier)
	panel.set_meta(&"order", item.order)
	panel.set_meta(&"merge", item.params.get("merge", &""))
	panel.set_meta(&"urgent", item.params.get("urgent", false))
	panel.set_meta(&"until", _until(panel, item.params))
	panel.set_meta(&"shown_at", TimeManager.real_time)
	panel.visible = true
	if panel != _banner:
		# Newest toast last, which is the bottom of the column.
		_column.move_child(panel, -1)
		_layout()
	return true

## A hidden toast, or the oldest one that is not more urgent than the new tier. Null to wait. An urgent
## alert takes the place of a toast that stepped aside before it pushes out one on screen.
func _toast_for(tier: int, urgent: bool) -> PanelContainer:
	var oldest: PanelContainer = null
	var aside: PanelContainer = null
	for toast in _toasts():
		if toast.get_meta(&"aside", false):
			if aside == null or int(toast.get_meta(&"order")) < int(aside.get_meta(&"order")):
				aside = toast
			continue
		if not toast.visible:
			if visible_toast_count() < max_toasts:
				return toast
			continue
		if int(toast.get_meta(&"tier")) < tier:
			continue
		if oldest == null or int(toast.get_meta(&"order")) < int(oldest.get_meta(&"order")):
			oldest = toast
	if urgent and aside != null:
		aside.set_meta(&"aside", false)
		return aside
	return oldest

func _style_banner(prompt: bool) -> void:
	if _banner_style == null:
		_banner_style = _banner.get_theme_stylebox(&"panel")
		_banner_mark_color = (_banner.get_child(0).get_child(0) as NoticeGlyph).color
		_prompt_style = _banner_style.duplicate() as StyleBoxFlat
		_prompt_style.border_color = toast_orange
	_banner.add_theme_stylebox_override(&"panel", _prompt_style if prompt else _banner_style)
	var mark := _banner.get_child(0).get_child(0) as NoticeGlyph
	mark.bare = prompt
	mark.warning = not prompt
	mark.color = toast_orange if prompt else _banner_mark_color

func _style_toast(panel: PanelContainer, tier: int) -> void:
	var orange := tier == 2
	panel.add_theme_stylebox_override(&"panel", orange_style if orange else yellow_style)
	var mark := panel.get_child(0).get_child(0) as NoticeGlyph
	mark.warning = orange
	mark.color = toast_mark

## Stacks the toasts from the bottom of the column up. Tall ones grow the stack upwards.
func _layout() -> void:
	if stack_down:
		_layout_down()
		return
	var bottom := _column.size.y
	var toasts := _toasts()
	toasts.reverse()
	for toast in toasts:
		if not toast.visible:
			continue
		var height := maxf(toast_height, toast.get_combined_minimum_size().y)
		bottom -= height
		toast.size = Vector2(_column.size.x, height)
		toast.position = Vector2(_slide_offset(toast), bottom)
		bottom -= toast_gap

func _layout_down() -> void:
	var top := 0.0
	var toasts := _toasts()
	toasts.reverse()
	for toast in toasts:
		if not toast.visible:
			continue
		var height := maxf(toast_height, toast.get_combined_minimum_size().y)
		toast.size = Vector2(_column.size.x, height)
		toast.position = Vector2(_slide_offset(toast), top)
		top += height + toast_gap

func _slide_offset(toast: Control) -> float:
	var age := TimeManager.real_time - float(toast.get_meta(&"shown_at", 0.0))
	var left := 1.0 - clampf(age / maxf(slide_time, 0.001), 0.0, 1.0)
	return _column.size.x * left * left

## Panel > Row > [mark, Texts > [main line, smaller lines...]].
func _fill(panel: Control, key: StringName, params: Dictionary) -> void:
	var texts := panel.get_child(0).get_child(1)
	(texts.get_child(0) as Label).text = UiFormat.tr_fmt(key, params)
	var subs: Array = params.get("subs", [])
	var sub_key: StringName = params.get("sub_key", &"")
	if subs.is_empty() and sub_key != &"":
		subs = [{"key": sub_key, "params": params}]
	for i in range(1, texts.get_child_count()):
		var line := texts.get_child(i) as Label
		line.visible = i <= subs.size()
		line.text = UiFormat.tr_fmt(subs[i - 1]["key"], subs[i - 1].get("params", {})) if line.visible else ""
	panel.set_meta(&"key", key)
	if panel == _banner:
		_fit_width(panel, texts.get_children())

## Lets the lines wrap only when the alert would be wider than max_centre_width. Widths are read from
## the fonts, since a label's minimum size only updates on the next frame.
func _fit_width(panel: Control, lines: Array) -> void:
	var row := panel.get_child(0) as HBoxContainer
	var mark := row.get_child(0) as Control
	var extra := panel.get_theme_stylebox(&"panel").get_minimum_size().x + mark.custom_minimum_size.x 			+ row.get_theme_constant(&"separation")
	var widest := 0.0
	for line: Label in lines:
		if line.visible:
			var font := line.get_theme_font(&"font")
			widest = maxf(widest, font.get_string_size(line.text, HORIZONTAL_ALIGNMENT_LEFT, -1.0,
				line.get_theme_font_size(&"font_size")).x)
	var wrap := extra + widest > max_centre_width
	for line: Label in lines:
		line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if wrap else TextServer.AUTOWRAP_OFF
		line.custom_minimum_size.x = max_centre_width - extra if wrap else 0.0
	_centre_banner.call_deferred()

## The banner hangs from the top centre; after a size change it is put back in the middle.
func _centre_banner() -> void:
	_banner.reset_size()
	var half := _banner.size * 0.5
	_banner.offset_left = -half.x
	_banner.offset_right = half.x
	_banner.offset_top = banner_top
	_banner.offset_bottom = banner_top + _banner.size.y

## Updates the alert of the same group on screen (restarting its time) or waiting. False when none.
func _merge(key: StringName, params: Dictionary) -> bool:
	var group: Variant = params["merge"]
	for panel in _all_panels():
		var aside: bool = panel.get_meta(&"aside", false)
		if (panel.visible or aside) and panel.get_meta(&"merge", &"") == group:
			_fill(panel, key, params)
			panel.set_meta(&"until", _until(panel, params))
			panel.set_meta(&"left", _until(panel, params) - TimeManager.real_time)
			if aside and params.get("urgent", false):
				panel.set_meta(&"aside", false)
				panel.set_meta(&"urgent", true)
				panel.set_meta(&"shown_at", TimeManager.real_time)
				panel.visible = true
				_layout()
			return true
	for item in _queue:
		if item.params.get("merge", &"") == group:
			item.key = key
			item.params = params
			return true
	return false

## When an alert shown now on panel goes away: never for a held one.
func _until(panel: PanelContainer, params: Dictionary) -> float:
	if params.get("hold", false):
		return INF
	return TimeManager.real_time + (banner_time if panel == _banner else toast_time)


## Takes away the alerts of a merge group, on screen and waiting.
func _close(group: Variant) -> void:
	var kept: Array[Dictionary] = []
	for item in _queue:
		if item.params.get("merge", &"") != group:
			kept.append(item)
	_queue = kept
	for panel in _all_panels():
		if panel.visible and panel.get_meta(&"merge", &"") == group:
			panel.set_meta(&"until", 0.0)
		elif panel.get_meta(&"aside", false) and panel.get_meta(&"merge", &"") == group:
			panel.set_meta(&"aside", false)


## Main line of each alert on screen, banner first. For tests.
func shown_texts() -> Array[String]:
	var texts: Array[String] = []
	for panel in _all_panels():
		if panel.visible:
			texts.append((panel.get_child(0).get_child(1).get_child(0) as Label).text)
	return texts

func _toasts() -> Array[PanelContainer]:
	var toasts: Array[PanelContainer] = []
	for toast in _column.get_children():
		toasts.append(toast as PanelContainer)
	return toasts

func _all_panels() -> Array[PanelContainer]:
	var panels: Array[PanelContainer] = [_banner]
	panels.append_array(_toasts())
	return panels

func visible_toast_count() -> int:
	var count := 0
	for toast in _toasts():
		if toast.visible:
			count += 1
	return count

func is_banner_visible() -> bool:
	return _banner.visible

func waiting_count() -> int:
	return _queue.size()

## Keys of the alerts on screen now, banner first.
func shown_keys() -> Array[StringName]:
	var keys: Array[StringName] = []
	for panel in _all_panels():
		if panel.visible:
			keys.append(panel.get_meta(&"key", &""))
	return keys
