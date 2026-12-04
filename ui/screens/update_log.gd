class_name UpdateLog
extends Control
## Update log dialog over the main menu: one version per page, the newest first. The arrows follow
## the dots: ">" goes on to the next, older version and "<" back to the newer one (right and left
## keys too); the page slides in from the side it came from, or swaps at once with Reduced motion. The tick stores the newest
## version so the menu stops opening the log on launch until a newer one ships. Close, Esc and a
## click on the dimmed backdrop close it.

signal section_read

const PAPER := preload("res://ui/screens/update_log_paper.gd")
const SLIDE_TIME := 0.24
## How far a page starts from its resting place when it slides in, in px.
const SLIDE_OFFSET := 115.0
const BOLD_FONT := preload("res://ui/theme/fonts/BeVietnamPro-Bold.ttf")
const SECTION_FONT := preload("res://ui/theme/fonts/notice_heading_vi.tres")
const BODY_FONT := preload("res://ui/theme/fonts/BeVietnamPro-Regular.ttf")
const SECTION_TITLE_SIZE := 36
const LINE_SIZE := 25
const SUB_LINE_SIZE := 22
## Sub lines start this far right of the main lines, in px.
const SUB_INDENT := 40

## Section title and bold count colors, by section id.
@export var new_color := Color(0.247, 0.478, 0.165)
@export var qol_color := Color(0.184, 0.396, 0.522)
@export var bug_color := Color(0.635, 0.251, 0.165)
@export var gfx_color := Color(0.494, 0.298, 0.596)
@export var sub_text_color := Color(0.227, 0.208, 0.157)
## Band behind each section title, box behind its lines, and the page dots.
@export var band_style: StyleBox
@export var box_style: StyleBox
@export var dot_on_style: StyleBox
@export var dot_off_style: StyleBox

## Set once the menu opened the log by itself, so coming back from a run does not open it again.
static var auto_opened_this_launch := false

var entries: Array[UpdateLogEntry] = []
## 0 = newest.
var page := 0

var _opened_paper: Button
var _sub_lines: Array[Control] = []
var _reduced_motion := false
var _slide_tween: Tween
## Resting x of each sliding node, taken before the slide moved it.
var _slide_rest: Dictionary[Control, float] = {}

@onready var _banner: Label = %Banner
@onready var _game_en: Label = %GameEn
@onready var _game_vi: Label = %GameVi
@onready var _close: Button = %Close
@onready var _scroll: ScrollContainer = %Scroll
@onready var _older: Button = %Older
@onready var _newer: Button = %Newer
@onready var _head: Control = %Head
@onready var _page_title: Label = %PageTitle
@onready var _page_date: Label = %PageDate
@onready var _dots: HBoxContainer = %Dots
@onready var _sections: GridContainer = %Sections
@onready var _skip: CheckBox = %Skip
@onready var _esc_hint: Label = %EscHint


func _ready() -> void:
	_game_en.text = tr(&"update_log.game_en")
	_game_vi.text = tr(&"menu.title")
	_skip.text = tr(&"update_log.skip")
	_esc_hint.text = tr(&"update_log.esc_hint")
	_close.tooltip_text = tr(&"menu.back")
	_older.tooltip_text = tr(&"update_log.older")
	_newer.tooltip_text = tr(&"update_log.newer")
	_reduced_motion = GameState.get_setting(&"reduced_motion", false) == true
	%DetailBack.pressed.connect(_return_to_papers)
	%More.toggled.connect(_show_sub_lines)
	_close.pressed.connect(close)
	_older.pressed.connect(older)
	_newer.pressed.connect(newer)
	_skip.toggled.connect(_on_skip_toggled)
	%Dim.gui_input.connect(_on_dim_input)
	for button: Button in [_close, _older, _newer]:
		button.mouse_entered.connect(button.grab_focus)
	if entries.is_empty():
		entries = UpdateLogEntry.load_latest()
	show_entries(entries)
	_close.grab_focus()


## The menu opens the log by itself once per launch while the newest version is not skipped.
static func should_auto_open(latest_version: String, skipped: String) -> bool:
	if auto_opened_this_launch or latest_version.is_empty():
		return false
	return latest_version != skipped


## Esc on the dialog layer calls this through ScreenManager.close_top_dialog.
func cancel() -> void:
	if %Detail.visible:
		_return_to_papers()
	else:
		close()


func close() -> void:
	queue_free()


## Shows list from the newest page; the tick follows what the save already holds.
func show_entries(list: Array[UpdateLogEntry]) -> void:
	if %Detail.visible:
		_return_to_papers()
	entries = list
	var skipped := SaveManager.get_update_log_skipped()
	_skip.set_pressed_no_signal(not entries.is_empty() and skipped == entries[0].version)
	if entries.is_empty():
		_banner.text = ""
		return
	_banner.text = UiFormat.tr_fmt(&"update_log.banner",
		{"version": entries[0].version, "name": tr(entries[0].name_key)})
	page = -1
	show_page(0, false)


func older() -> void:
	show_page(page + 1)


func newer() -> void:
	show_page(page - 1)


## Out of range does nothing. Pages run left to right like the dots, newest first, so going older
## slides in from the right and going newer from the left.
func show_page(index: int, animate: bool = true) -> void:
	if %Detail.visible or index < 0 or index >= entries.size() or index == page:
		return
	var from_left := index < page
	page = index
	var entry := entries[page]
	_page_title.text = UiFormat.tr_fmt(&"update_log.page_title",
		{"version": entry.version, "name": tr(entry.name_key)})
	_page_date.text = entry.date
	_older.disabled = page >= entries.size() - 1
	_newer.disabled = page <= 0
	_build_dots()
	_build_sections(entry)
	_scroll.scroll_vertical = 0
	if animate and not _reduced_motion:
		_slide_in.call_deferred(from_left)


func _input(event: InputEvent) -> void:
	if %Detail.visible:
		return
	if event.is_action_pressed(&"ui_left"):
		newer()
	elif event.is_action_pressed(&"ui_right"):
		older()
	else:
		return
	get_viewport().set_input_as_handled()


## The first dot is the newest version, the dots after it are older ones.
func _build_dots() -> void:
	for child in _dots.get_children():
		_dots.remove_child(child)
		child.queue_free()
	for i in entries.size():
		var dot := Panel.new()
		dot.custom_minimum_size = Vector2(13, 13)
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		dot.add_theme_stylebox_override(&"panel", dot_on_style if i == page else dot_off_style)
		_dots.add_child(dot)


func _build_sections(entry: UpdateLogEntry) -> void:
	for child in _sections.get_children():
		_sections.remove_child(child)
		child.queue_free()
	for section in entry.sections(true):
		var color := _section_color(section.id)
		var key := "%s/%s" % [entry.version, section.id]
		var block := Control.new()
		block.custom_minimum_size = Vector2(290, 190)
		block.mouse_filter = Control.MOUSE_FILTER_IGNORE
		block.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		block.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		var title := PAPER.new()
		title.name = "SectionTitle"
		title.text = tr(section.title_key)
		title.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		title.disabled = section.items.is_empty()
		title.description = tr(&"update_log.paper.empty" if title.disabled else StringName("update_log.paper." + String(section.id)))
		title.tooltip_text = title.description
		title.ink = color
		var slot := _sections.get_child_count()
		title.tilt = deg_to_rad([-3.2, 2.0, 1.7, -2.7][slot])
		title.stamp = ["N", "Q", "B", "G"][slot]
		title.flat = true
		title.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		title.unread = not title.disabled and not SaveManager.has_read_update_section(key)
		title.add_theme_font_override(&"font", SECTION_FONT)
		title.add_theme_font_size_override(&"font_size", 31)
		var clear := StyleBoxEmpty.new()
		for state in [&"normal", &"hover", &"pressed", &"hover_pressed", &"disabled", &"focus"]:
			title.add_theme_stylebox_override(state, clear)
		block.add_child(title)
		title.pressed.connect(_open_section.bind(title, section, key))
		_sections.add_child(block)


func _open_section(paper: Button, section: Dictionary, key: String) -> void:
	if %Detail.visible:
		return
	_opened_paper = paper
	_sub_lines.clear()
	for line in %DetailLines.get_children():
		%DetailLines.remove_child(line)
		line.queue_free()
	var color := _section_color(section.id)
	%DetailTitle.text = paper.text
	%DetailTitle.add_theme_font_override(&"font", SECTION_FONT)
	%DetailTitle.add_theme_color_override(&"font_color", color)
	for item: UpdateLogItem in section.items:
		%DetailLines.add_child(_line(_main_line_text(item, color), LINE_SIZE, 0, Color.TRANSPARENT))
		for sub in item.sub_keys:
			var line := _line("+ " + _tint_bold(tr(sub), color), SUB_LINE_SIZE, SUB_INDENT, sub_text_color)
			%DetailLines.add_child(line)
			_sub_lines.append(line)
	%More.visible = not _sub_lines.is_empty()
	%More.set_pressed_no_signal(false)
	_show_sub_lines(false)
	%Foot.hide()
	%Panel.hide()
	%Detail.show()
	%DetailScroll.scroll_vertical = 0
	%DetailBack.grab_focus()
	if paper.get("unread"):
		SaveManager.mark_update_section_read(key)
		paper.set("unread", false)
		section_read.emit()


func _show_sub_lines(expanded: bool) -> void:
	for line in _sub_lines:
		line.visible = expanded
	%More.text = tr(&"update_log.less" if expanded else &"update_log.more")


func _return_to_papers() -> void:
	%Detail.hide()
	%Foot.show()
	%Panel.show()
	if is_instance_valid(_opened_paper):
		_opened_paper.grab_focus()
	_opened_paper = null


func _main_line_text(item: UpdateLogItem, color: Color) -> String:
	var text := _tint_bold(tr(item.text_key), color)
	if item.count <= 0:
		return "- " + text
	return "- [b][color=#%s]%d[/color][/b] %s" % [color.to_html(false), item.count, text]


## Keywords marked [b] in a locale text take the section color, like the counts.
func _tint_bold(text: String, color: Color) -> String:
	return text.replace("[b]", "[b][color=#%s]" % color.to_html(false)).replace("[/b]", "[/color][/b]")


## A transparent color keeps the theme's text color.
func _line(bbcode: String, font_size: int, indent: int, color: Color) -> Control:
	var label := RichTextLabel.new()
	label.bbcode_enabled = true
	label.fit_content = true
	label.scroll_active = false
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.mouse_filter = Control.MOUSE_FILTER_PASS
	label.add_theme_font_size_override(&"normal_font_size", font_size)
	label.add_theme_font_size_override(&"bold_font_size", font_size)
	label.add_theme_font_override(&"normal_font", BODY_FONT)
	label.add_theme_font_override(&"bold_font", BOLD_FONT)
	if color.a > 0.0:
		label.add_theme_color_override(&"default_color", color)
	label.text = bbcode
	if indent == 0:
		return label
	var margin := MarginContainer.new()
	margin.add_theme_constant_override(&"margin_left", indent)
	margin.add_child(label)
	return margin


func _section_color(id: StringName) -> Color:
	match id:
		&"new":
			return new_color
		&"qol":
			return qol_color
		&"bug":
			return bug_color
	return gfx_color


## Runs after the containers placed the new page, so the slide starts from the resting place.
## A slide still running is put back to rest first, so two quick page turns never stack offsets.
func _slide_in(from_left: bool) -> void:
	if _slide_tween:
		_slide_tween.kill()
		for node: Control in _slide_rest:
			node.position.x = _slide_rest[node]
			node.modulate.a = 1.0
	var offset := -SLIDE_OFFSET if from_left else SLIDE_OFFSET
	_slide_tween = create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	for node: Control in [_head, _sections]:
		var rest := node.position.x
		_slide_rest[node] = rest
		node.position.x = rest + offset
		node.modulate.a = 0.0
		_slide_tween.tween_property(node, "position:x", rest, SLIDE_TIME)
		_slide_tween.tween_property(node, "modulate:a", 1.0, SLIDE_TIME)


func _on_skip_toggled(on: bool) -> void:
	if entries.is_empty():
		return
	SaveManager.set_update_log_skipped(entries[0].version if on else "")


func _on_dim_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click == null or not click.pressed or click.button_index != MOUSE_BUTTON_LEFT:
		return
	cancel()
