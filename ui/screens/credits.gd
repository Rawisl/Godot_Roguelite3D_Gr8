extends Control
## Credits dialog over the main menu, in the castle frame of the other menu boards: a hanging sign
## with the title, then the game name, the team with what each member made, every outside asset
## with its licence (from GameCredits), the thanks line and the Godot Engine licence. Each section
## heading sits on a parchment band. The list scrolls up slowly on its own; scrolling it by hand
## (wheel, drag, scroll bar, arrow or page keys) pauses that for a moment. With Reduced motion it
## never scrolls on its own. Close, Back and Esc close it.

const SCROLL_SPEED := 40.0  # px per second
## How long auto scroll waits after the player scrolled by hand.
const RESUME_DELAY := 2.5
const START_DELAY := 1.5
## One arrow key press scrolls this far; page keys scroll one view height.
const KEY_STEP := 60
const HEADING_SIZE := 34
const NAME_SIZE := 32
const NOTE_SIZE := 21
const SERIF := preload("res://ui/theme/fonts/castle_serif_vi.tres")
## Notes are long lines in mixed case, so they use the plain sans font instead of the small caps.
const NOTE_FONT := preload("res://ui/theme/fonts/BeVietnamPro-Regular.ttf")
## Parchment text under the section bands.
const BAND_TEXT := Color("#4a2108")
## Names in warm cream and notes in a softer parchment gold, both on the dark sheet.
const NAME_COLOR := Color("#fbf1d6")
const NOTE_COLOR := Color("#dcc396")
const OUTLINE_COLOR := Color("#120c07")

## Parchment band behind each section heading.
@export var band_style: StyleBox
## Team cards: role in small gold over the name, on a dark plate with a gold top edge (palette
## `credits_team_card`).
@export var card_color := Color("#1a120b", 0.55)
@export var card_edge := Color("#c9502f")
@export var role_color := Color("#e8c25a")
@export var card_width := 400.0
## Gap between the logos of a row.
@export var logo_gap := 36.0

@onready var _title: Label = %Title
@onready var _scroll: ScrollContainer = %Scroll
@onready var _list: VBoxContainer = %List
@onready var _close: Button = %Close
@onready var _back: Button = %Back

var _scroll_pos := 0.0
var _hold := START_DELAY
var _reduced_motion := false


func _ready() -> void:
	_title.text = tr(&"credits.title")
	_back.text = tr(&"menu.back")
	_close.tooltip_text = tr(&"menu.back")
	_close.pressed.connect(close)
	_back.pressed.connect(close)
	CapsText.apply(self)
	for button: Button in [_close, _back]:
		button.mouse_entered.connect(button.grab_focus)
	_reduced_motion = GameState.get_setting(&"reduced_motion", false) == true
	_scroll.get_v_scroll_bar().scrolling.connect(_pause_auto_scroll)
	_scroll.gui_input.connect(_on_scroll_input)
	_build_list()
	_back.grab_focus()


## Esc on the dialog layer calls this through ScreenManager.close_top_dialog.
func cancel() -> void:
	close()


func close() -> void:
	queue_free()


func _process(delta: float) -> void:
	if _reduced_motion:
		return
	if _hold > 0.0:
		_hold = maxf(0.0, _hold - delta)
		_scroll_pos = _scroll.scroll_vertical
		return
	var max_scroll := _max_scroll()
	if _scroll_pos >= max_scroll:
		return
	_scroll_pos = minf(max_scroll, _scroll_pos + SCROLL_SPEED * delta)
	_scroll.scroll_vertical = int(_scroll_pos)


## Arrow and page keys scroll the list; Up and Down never move focus off Back.
func _unhandled_input(event: InputEvent) -> void:
	var step := 0
	if event.is_action_pressed(&"ui_up", true):
		step = -KEY_STEP
	elif event.is_action_pressed(&"ui_down", true):
		step = KEY_STEP
	elif event.is_action_pressed(&"ui_page_up", true):
		step = -int(_scroll.size.y)
	elif event.is_action_pressed(&"ui_page_down", true):
		step = int(_scroll.size.y)
	if step == 0:
		return
	scroll_by(step)
	get_viewport().set_input_as_handled()


## Scrolls the list by hand and pauses auto scroll.
func scroll_by(pixels: int) -> void:
	_scroll.scroll_vertical = clampi(_scroll.scroll_vertical + pixels, 0, int(_max_scroll()))
	_pause_auto_scroll()


func _max_scroll() -> float:
	return maxf(0.0, _list.size.y - _scroll.size.y)


func _on_scroll_input(event: InputEvent) -> void:
	if event is InputEventMouseButton or event is InputEventPanGesture or event is InputEventScreenDrag:
		_pause_auto_scroll()


func _pause_auto_scroll() -> void:
	_hold = RESUME_DELAY


func _build_list() -> void:
	_add_label(tr(&"update_log.game_en"), NOTE_SIZE + 4).add_theme_font_override(&"font", SERIF)
	_add_label(tr(&"menu.title"), HEADING_SIZE + 22)
	_add_label(tr(&"credits.subtitle"), NOTE_SIZE, true)
	for section in GameCredits.SECTIONS:
		_add_gap(30)
		_add_band(tr(section.title))
		if section.has("logos"):
			_add_logos(section.logos)
			continue
		if section.get("team", false):
			_add_team(section.entries)
			continue
		for entry: Dictionary in section.entries:
			_add_gap(14)
			_add_label(_text(entry.name), NAME_SIZE)
			if entry.has("by"):
				_add_label(_text(entry.by), NOTE_SIZE, true)
			var licence := String(entry.get("licence", ""))
			if not licence.is_empty():
				var line := licence if not entry.has("url") else "%s\n%s" % [licence, entry.url]
				_add_label(line, NOTE_SIZE, true)
	_add_gap(48)
	_add_label(tr(&"credits.thanks"), HEADING_SIZE + 4)
	# The full Godot licence text is long, so it comes after the thanks.
	_add_gap(48)
	_add_band(tr(&"credits.section.engine"))
	_add_gap(8)
	_add_label(Engine.get_license_text(), NOTE_SIZE - 3, true)
	_add_gap(int(_scroll.custom_minimum_size.y * 0.5))


## Locale keys of the data start with "credits."; names and licences are shown as written.
func _text(value: Variant) -> String:
	var text := String(value)
	return tr(StringName(text)) if text.begins_with("credits.") else text


## Cream names in the castle serif on the dark sheet; dim lines are gold notes in the plain font.
func _add_label(text: String, font_size: int, dim := false) -> Label:
	var label := Label.new()
	label.text = text
	label.theme_type_variation = &"LightHeading"
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override(&"font_size", font_size)
	label.add_theme_color_override(&"font_color", NOTE_COLOR if dim else NAME_COLOR)
	label.add_theme_color_override(&"font_outline_color", OUTLINE_COLOR)
	label.add_theme_constant_override(&"outline_size", 2 if dim else 5)
	if dim:
		label.add_theme_font_override(&"font", NOTE_FONT)
	_list.add_child(label)
	return label


## The mentor's line, then one card per member, role over name, in centred rows.
## Logos side by side, centred; a file that is missing is left out.
func _add_logos(entries: Array) -> void:
	var logos := HBoxContainer.new()
	logos.alignment = BoxContainer.ALIGNMENT_CENTER
	logos.mouse_filter = Control.MOUSE_FILTER_IGNORE
	logos.add_theme_constant_override(&"separation", int(logo_gap))
	for entry: Dictionary in entries:
		if not ResourceLoader.exists(entry.path):
			continue
		var texture: Texture2D = load(entry.path)
		var height := float(entry.height)
		var logo := TextureRect.new()
		logo.texture = texture
		logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		if entry.get("pixel", false):
			logo.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		logo.custom_minimum_size = Vector2(height * texture.get_width() / texture.get_height(), height)
		logo.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
		logos.add_child(logo)
	if logos.get_child_count() > 0:
		_add_gap(18)
		_list.add_child(logos)
	else:
		logos.free()


func _add_team(entries: Array) -> void:
	var cards := HFlowContainer.new()
	cards.alignment = FlowContainer.ALIGNMENT_CENTER
	cards.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cards.add_theme_constant_override(&"h_separation", 14)
	cards.add_theme_constant_override(&"v_separation", 14)
	for entry: Dictionary in entries:
		if entry.get("mentor", false):
			_add_gap(16)
			_list.add_child(_team_card(entry, card_width * 2.0 + 14.0))
		else:
			cards.add_child(_team_card(entry, card_width))
	_add_gap(14)
	_list.add_child(cards)


func _team_card(entry: Dictionary, width: float) -> PanelContainer:
	var card := PanelContainer.new()
	card.custom_minimum_size.x = width
	card.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var plate := StyleBoxFlat.new()
	plate.bg_color = card_color
	plate.border_width_top = 4
	plate.border_color = card_edge
	plate.set_content_margin_all(16)
	plate.content_margin_left = 20
	card.add_theme_stylebox_override(&"panel", plate)
	var rows := VBoxContainer.new()
	rows.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rows.add_theme_constant_override(&"separation", 6)
	var role := Label.new()
	role.text = _text(entry.get("by", "")).to_upper()
	role.add_theme_font_override(&"font", NOTE_FONT)
	role.add_theme_font_size_override(&"font_size", NOTE_SIZE)
	role.add_theme_color_override(&"font_color", role_color)
	var name := Label.new()
	name.text = _text(entry.name)
	name.theme_type_variation = &"LightHeading"
	# The same castle serif, size and outline as every other name in the list.
	name.add_theme_font_size_override(&"font_size", NAME_SIZE)
	name.add_theme_color_override(&"font_color", NAME_COLOR)
	name.add_theme_color_override(&"font_outline_color", OUTLINE_COLOR)
	name.add_theme_constant_override(&"outline_size", 5)
	rows.add_child(role)
	rows.add_child(name)
	card.add_child(rows)
	return card


## Section heading on a parchment band, centred in the list.
func _add_band(text: String) -> void:
	var band := PanelContainer.new()
	band.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if band_style != null:
		band.add_theme_stylebox_override(&"panel", band_style)
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override(&"font_size", HEADING_SIZE)
	label.add_theme_color_override(&"font_color", BAND_TEXT)
	band.add_child(label)
	_list.add_child(band)


## Spacer that lets the wheel and drags through to the ScrollContainer.
func _add_gap(height: int) -> void:
	var gap := Control.new()
	gap.custom_minimum_size.y = height
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_list.add_child(gap)


## For tests: every line of text the list shows.
func get_text() -> String:
	var lines := PackedStringArray()
	for child in _list.get_children():
		if child is Label:
			lines.append((child as Label).text)
		elif child is PanelContainer and child.get_child(0) is Label:
			lines.append((child.get_child(0) as Label).text)
		elif child is Container:
			for label in child.find_children("*", "Label", true, false):
				lines.append((label as Label).text)
	return "\n".join(lines)
