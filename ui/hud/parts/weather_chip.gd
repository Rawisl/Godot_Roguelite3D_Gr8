class_name WeatherChip
extends PanelContainer
## Small round icon beside the wave counter for the weather now on the main map. Hovering or focusing it
## shows at once what the weather does to the fight, one line per effect with a ▲ or ▼ and a colour
## that says whether it helps or hurts the player. The chip is hidden in clear weather and inside the
## Hazard Trial room, where there is no weather. It draws only from EventBus signals and never takes
## a click: the filter passes presses on, so the battle below stays playable through it. A phone has
## no hover, so there a tap on the chip opens the same list and a tap anywhere closes it. No toast
## tells of a new weather: the first time one comes, the beginner run points at this chip instead.

## The beginner run finds the chip here for its weather lesson.
const GROUP := &"weather_chip"
const WEATHER_DIR := "res://data/weather/%s.tres"
## WeatherData stat -> {locale key, true when a higher value is bad for the player}.
const EFFECTS := [
	[&"enemy_speed_mult", &"weather.fx.enemy_speed", true],
	[&"enemy_damage_mult", &"weather.fx.enemy_damage", true],
	[&"tower_range_mult", &"weather.fx.tower_range", false],
	[&"arrow_range_mult", &"weather.fx.arrow_range", false],
	[&"burn_duration_mult", &"weather.fx.burn_duration", false],
]
const BAD := Color(1.0, 0.52, 0.45)
const GOOD := Color(0.6, 0.9, 0.55)
const ICON_DIR := "res://ui/icons/weather/%s.png"
const ICON_SIZE := 52.0
const TIP_OFFSET := Vector2(16, 20)
const TIP_WIDTH := 320.0

var _weather: StringName = &""
var _in_hazard := false
var _icon: TextureRect
var _title := ""
var _tip: PanelContainer
var _tip_rows: VBoxContainer

func _ready() -> void:
	add_to_group(GROUP)
	mouse_filter = Control.MOUSE_FILTER_PASS
	focus_mode = Control.FOCUS_ALL
	mouse_default_cursor_shape = Control.CURSOR_HELP
	add_theme_stylebox_override(&"panel", StyleBoxEmpty.new())
	_icon = TextureRect.new()
	_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_icon.custom_minimum_size = Vector2(ICON_SIZE, ICON_SIZE)
	add_child(_icon)
	visible = false
	mouse_entered.connect(_on_hover.bind(true))
	focus_entered.connect(_on_hover.bind(true))
	mouse_exited.connect(_on_hover.bind(false))
	focus_exited.connect(_on_hover.bind(false))
	EventBus.weather_changed.connect(func(id: StringName, _wave: int) -> void: set_weather(id))
	EventBus.run_started.connect(func() -> void: set_weather(&""))
	EventBus.hazard_trial_entered.connect(func(_w: int, _t: Array) -> void: _set_hazard(true))
	EventBus.hazard_trial_exited.connect(func(_r, _k, _g, _x, _m) -> void: _set_hazard(false))
	set_process(false)

## Hover and focus drive the list on PC only; a touch also sends them, and a phone uses taps instead.
func _on_hover(inside: bool) -> void:
	if PhoneInput.enabled:
		return
	if inside:
		_show_tip()
	else:
		_hide_tip()

## On a phone: a tap on the chip opens or closes the list, a tap elsewhere closes it and still
## reaches whatever is there.
func _input(event: InputEvent) -> void:
	if not PhoneInput.enabled or not is_visible_in_tree():
		return
	if not event is InputEventScreenTouch or not event.pressed:
		return
	var on_chip := Rect2(Vector2.ZERO, size).has_point(get_global_transform_with_canvas().affine_inverse() * event.position)
	if on_chip:
		if _tip != null and _tip.visible:
			_hide_tip()
		else:
			_show_tip()
		get_viewport().set_input_as_handled()
	elif _tip != null and _tip.visible:
		_hide_tip()

## On a phone the tap stops at the chip: the click a touch also sends does not reach the map below.
func _gui_input(event: InputEvent) -> void:
	if PhoneInput.enabled and event is InputEventMouseButton:
		accept_event()

func set_weather(id: StringName) -> void:
	_weather = id
	_refresh()

func _set_hazard(inside: bool) -> void:
	_in_hazard = inside
	_refresh()

func _refresh() -> void:
	var data := _data()
	visible = data != null and not _in_hazard
	if data == null:
		_hide_tip()
		return
	_title = tr(data.name_key)
	var path := ICON_DIR % data.id
	_icon.texture = load(path) as Texture2D if ResourceLoader.exists(path) else null
	accessibility_name = _title
	if _tip != null and _tip.visible:
		_fill_tip(data)

func _data() -> WeatherData:
	if _weather == &"":
		return null
	var path := WEATHER_DIR % _weather
	return load(path) as WeatherData if ResourceLoader.exists(path) else null

## One entry per stat the weather changes: {"text", "bad"}. Stats left at 1 are skipped.
static func effects(data: WeatherData) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for effect in EFFECTS:
		var mult: float = data.get(effect[0])
		var percent := roundi((mult - 1.0) * 100.0)
		if percent == 0:
			continue
		var higher_is_bad: bool = effect[2]
		out.append({
			"text": "%s %s" % ["▲" if percent > 0 else "▼",
				UiFormat.tr_fmt(effect[1], {"value": "%+d" % percent})],
			"bad": (percent > 0) == higher_is_bad,
		})
	if data.hazard_key != &"":
		out.append({"text": TranslationServer.translate(data.hazard_key), "bad": true})
	return out

func _show_tip() -> void:
	var data := _data()
	if data == null or not is_visible_in_tree():
		return
	if _tip == null:
		_tip = PanelContainer.new()
		_tip.top_level = true
		_tip.z_index = 200
		_tip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_tip.add_theme_stylebox_override(&"panel", get_theme_stylebox(&"panel", &"TooltipPanel"))
		_tip_rows = VBoxContainer.new()
		_tip_rows.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_tip.add_child(_tip_rows)
		add_child(_tip)
	_fill_tip(data)
	_tip.visible = true
	_tip.reset_size()
	_place_tip()
	set_process(true)

func _fill_tip(data: WeatherData) -> void:
	_tip.reset_size()
	for row in _tip_rows.get_children():
		_tip_rows.remove_child(row)
		row.queue_free()
	_row(tr(data.name_key), Color(0.98, 0.93, 0.8), 26)
	for effect in effects(data):
		_row(effect.text, BAD if effect.bad else GOOD, 22)
	_row(tr(&"weather.fx.scope"), Color(0.8, 0.76, 0.66), 18)

func _row(text: String, color: Color, size: int) -> void:
	var label := Label.new()
	label.text = text
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	# A wrapping label with no width of its own wraps at one letter a line and stretches the panel.
	label.custom_minimum_size.x = TIP_WIDTH
	label.add_theme_color_override(&"font_color", color)
	label.add_theme_font_size_override(&"font_size", size)
	_tip_rows.add_child(label)

## True while the list of effects shows.
func is_tip_shown() -> bool:
	return _tip != null and _tip.visible

func _hide_tip() -> void:
	if _tip != null:
		_tip.visible = false
	set_process(false)

func _process(_delta: float) -> void:
	if _tip != null and _tip.visible:
		_place_tip()

## Below and right of the cursor (or of the chip when focused by keyboard), kept on screen.
func _place_tip() -> void:
	var size := _tip.get_combined_minimum_size()
	var screen := get_viewport().get_visible_rect()
	var hovered := not PhoneInput.enabled and get_global_rect().has_point(get_global_mouse_position())
	var origin := get_global_mouse_position() if hovered else global_position + Vector2(0, get_global_rect().size.y - TIP_OFFSET.y)
	var pos := origin + TIP_OFFSET
	pos.x = clampf(pos.x, screen.position.x, maxf(screen.end.x - size.x, screen.position.x))
	pos.y = clampf(pos.y, screen.position.y, maxf(screen.end.y - size.y, screen.position.y))
	_tip.global_position = pos

func _exit_tree() -> void:
	_hide_tip()
