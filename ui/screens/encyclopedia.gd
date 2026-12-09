extends Control
## Encyclopedia: an index on the left, a pinned sheet on the right. Opened over the main menu (on
## the dialog layer) or over Pause (on the pause layer, with the run frozen). It opens on the first
## page it can show; Back, Esc and cancel() close it at once.

signal transition_finished
signal closed

const OAK := preload("res://ui/icons/wood/noticeboard_grain.png")
const STONE := preload("res://contents/assets/environment/menu_room/textures/wall.png")
const TYPE := preload("res://ui/theme/fonts/castle_serif_vi.tres")
# Edited from xkeril's CC0 recording "Turning page (heavy paper)", freesound.org/s/856497.
const PLACE := preload("res://audio/sfx/paper_place.wav")
const STRIKE := preload("res://audio/sfx/nail_strike.wav")

const INDEX := preload("res://ui/screens/encyclopedia_index.gd").INDEX
## Index group of the weapon pages; warm_up() lays out one of them.
const WEAPON_GROUP := "panel.weapon.title"
## A local, Git-ignored flag can show every page for layout review without changing the save.
const PREVIEW_FLAG := "res://.godot/encyclopedia_preview.flag"

@onready var sheet = %Sheet
@onready var entries: VBoxContainer = %Entries
var expanded := ""
var target := ""
var target_group := ""
var target_view := 0
var moving := false
var leaving := false
var preview_all_pages := false
var groups := {}
var lists := {}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	preview_all_pages = FileAccess.file_exists(PREVIEW_FLAG)
	sheet.content.preview_all_pages = preview_all_pages
	$Title.text = tr(&"encyclopedia.bach_khoa_toan_thu")
	$Back.text = tr(&"menu.back")
	$Back.pressed.connect(go_back)
	sheet.content.view_requested.connect(_pick_view)
	for group: String in INDEX:
		var parent := _button(group, false)
		entries.add_child(parent)
		groups[group] = parent
		parent.pressed.connect(_pick_group.bind(group))
		var list := VBoxContainer.new()
		list.add_theme_constant_override("separation", 1)
		%SubEntries.add_child(list)
		lists[group] = list
		list.hide()
		for item: String in INDEX[group]:
			var child := _button(item, true)
			list.add_child(child)
			child.pressed.connect(_pick_leaf.bind(group, item))
	BookDiscovery.changed.connect(_update_index)
	_update_index()
	groups["encyclopedia.huong_dan_choi"].grab_focus()
	# open_page() right after opening wins; otherwise the sheet comes up on the first page.
	_open_first_page.call_deferred()

func _open_first_page() -> void:
	if not target.is_empty() or leaving:
		return
	for group: String in INDEX:
		if not _group_known(group):
			continue
		if INDEX[group].is_empty():
			_pick_leaf(group, group)
			return
		for item: String in INDEX[group]:
			if preview_all_pages or BookDiscovery.known(group, item):
				expanded = group
				_pick_leaf(group, item)
				return

func _button(caption: String, child: bool) -> Button:
	var b := Button.new()
	b.set_meta("caption", caption)
	b.text = tr(caption)
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.flat = true
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size.y = 58
	b.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	b.add_theme_font_override("font", TYPE)
	b.add_theme_font_size_override("font_size", 32)
	b.add_theme_constant_override("outline_size", 4)
	b.add_theme_color_override("font_outline_color", Color.BLACK)
	b.add_theme_color_override("font_color", Color("#fff1d9"))
	b.add_theme_color_override("font_focus_color", Color("#ffe3a5"))
	b.add_theme_color_override("font_pressed_color", Color("#fff0d5"))
	b.add_theme_color_override("font_hover_color", Color("#ffe19a"))
	b.draw.connect(func():
		var y := b.size.y - 4
		if b.is_hovered() or b.has_focus() or b.button_pressed:
			b.draw_rect(Rect2(Vector2.ZERO, b.size), Color("#ffc58112"))
		var inset := 16 if child else 3
		var groove := PackedVector2Array([Vector2(inset,y), Vector2(b.size.x*0.31,y-1),
			Vector2(b.size.x*0.67,y), Vector2(b.size.x-4,y-1)])
		b.draw_polyline(groove, Color("#170e09"), 4 if child else 6, true)
		b.draw_set_transform(Vector2(0, 2 if child else 3))
		b.draw_polyline(groove, Color("#957048"), 1.5, true)
		b.draw_set_transform(Vector2.ZERO)
	)
	b.mouse_entered.connect(b.queue_redraw)
	b.mouse_exited.connect(b.queue_redraw)
	return b

func _pick_group(group: String) -> void:
	if leaving:
		return
	if INDEX[group].is_empty() or not _group_known(group):
		expanded = ""
		_pick_leaf(group, group)
	else:
		expanded = "" if expanded == group else group
		$SubIndex.scroll_vertical = 0
		_update_index()

func _pick_leaf(group: String, item: String) -> void:
	if leaving:
		return
	if target != item or target_group != group:
		target_view = 0
	target = item
	target_group = group
	_update_index()
	_transition()

func _group_known(group: String) -> bool:
	if preview_all_pages:
		return true
	if INDEX[group].is_empty():
		return BookDiscovery.known(group, group)
	for item: String in INDEX[group]:
		if BookDiscovery.known(group, item):
			return true
	return false

func _update_index() -> void:
	for group: String in INDEX:
		groups[group].text = tr(group) if _group_known(group) else "???"
		var open := group == expanded
		var active := open or (expanded.is_empty() and group == target_group)
		groups[group].add_theme_color_override("font_color", Color("#ffcf78") if active else Color("#f6e5c9"))
		lists[group].visible = open
		for child: Button in lists[group].get_children():
			var item: String = child.get_meta("caption")
			child.text = tr(item) if preview_all_pages or BookDiscovery.known(group, item) else "???"
			var chosen := target_group == group and target == item
			child.add_theme_color_override("font_color", Color("#ffcf78") if chosen else Color("#fff1d9"))

func _transition() -> void:
	if moving or _at_selected_page():
		return
	moving = true
	if not sheet.visible:
		sheet.scroll.modulate.a = 0.0
		sheet.show()
		await _slide()
		# Back or Esc while the sheet comes in stops before the nails go in.
		for i in 2:
			if leaving:
				break
			_sound(STRIKE)
			await _pin(i, 1.0)
	while not leaving and not _at_selected_page():
		if sheet.scroll.modulate.a > 0.0:
			await _fade_content(0.0, 0.12)
		if leaving:
			break
		if sheet.page != target or sheet.group != target_group:
			sheet.set_page(target_group, target)
		if sheet.content.view_index != target_view:
			sheet.content.show_view(target_view)
		await _fade_content(1.0, 0.18)
		if _at_selected_page() and not leaving:
			BookDiscovery.mark_read(target_group, target)
	moving = false
	transition_finished.emit()

func _at_selected_page() -> bool:
	return sheet.page == target and sheet.group == target_group and sheet.content.view_index == target_view

func _fade_content(opacity: float, duration: float) -> void:
	var distance := 0.0 if GameState.get_setting(&"reduced_motion", false) else 24.0
	var entering := opacity > 0.0
	sheet.content_shift = distance if entering else 0.0
	var tween := create_tween().set_parallel().set_trans(Tween.TRANS_SINE)
	tween.tween_property(sheet, "content_shift", 0.0 if entering else -distance, duration)
	tween.tween_property(sheet.scroll, "modulate:a", opacity, duration)
	await tween.finished

func _pick_view(index: int) -> void:
	if leaving:
		return
	target_group = sheet.group
	target = sheet.page
	target_view = index
	_update_index()
	_transition()

func _pin(index: int, value: float) -> void:
	var tween := create_tween()
	tween.tween_method(sheet.set_pin.bind(index), float(sheet.pins[index]), value, 0.25)
	await tween.finished

## The sheet drops onto the board when the book opens.
func _slide() -> void:
	$PaperSound.stream = PLACE
	$PaperSound.pitch_scale = 1.23
	$PaperSound.play()
	var reduced: bool = GameState.get_setting(&"reduced_motion", false)
	_pose(0.0, reduced)
	var tween := create_tween()
	tween.tween_method(_pose.bind(reduced), 0.0, 1.0, 0.68)
	await tween.finished

func _pose(t: float, reduced: bool) -> void:
	var loose := 1.0 - smoothstep(0.0, 1.0, t)
	var drift := 0.0
	var drop := 0.0
	var twist := 0.0
	var curl := 0.0
	if not reduced:
		drop = loose * 0.16
		drift = loose * 0.04
		twist = loose * -0.08
		curl = loose * 0.85 + sin(t * PI) * 0.16
	sheet.pivot_offset = Vector2(sheet.size.x * 0.5, 0)
	sheet.rotation = twist
	sheet.scale = Vector2(1.0, 1.0 - curl * 0.22)
	sheet.curl = curl
	sheet.offset_left = size.x * drift
	sheet.offset_right = sheet.offset_left
	sheet.offset_top = size.y * drop
	sheet.offset_bottom = sheet.offset_top
	sheet.modulate.a = smoothstep(0.0, 0.26, t)

func _sound(clip: AudioStream) -> void:
	$Hardware.stream = clip
	$Hardware.volume_db = -4.0
	$Hardware.play()

func _draw() -> void:
	draw_texture_rect(STONE, Rect2(Vector2.ZERO,size), true, Color("#514d45"))
	var left := Rect2(size * Vector2(.017,.045), size * Vector2(.178,.90))
	var middle := Rect2(Vector2(left.end.x, left.position.y), Vector2.ZERO)
	middle.end = Vector2(size.x * .396, left.end.y)
	var rail := Rect2(Vector2(middle.end.x, left.position.y), Vector2.ZERO)
	rail.end = size * Vector2(.983, .27)
	for rect: Rect2 in [left, middle, rail]:
		draw_rect(Rect2(rect.position+Vector2(4,7),rect.size),Color("#160e0bbb"))
		draw_texture_rect(OAK,rect,true,Color("#a79580"))
		draw_rect(rect,Color("#39271d"),false,6)
		draw_rect(rect.grow(-9),Color("#a78253"),false,1.5)
		for x: float in [rect.position.x+18,rect.end.x-18]:
			for y: float in [rect.position.y+18,rect.end.y-18]:
				draw_circle(Vector2(x,y),5,Color("#312820"),true,-1,true)
				draw_circle(Vector2(x-1,y-1),3,Color("#ac9474"),true,-1,true)

func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		go_back()

## Called by ShaderWarmup on a copy built under the run's white screen and never opened: lays out
## a dropped weapon's page without the slide, sounds or read mark, so the first guide page a boss
## drop opens finds its fonts and art drawn.
func warm_up() -> void:
	leaving = true
	# _ready() gave the index the focus; the run keeps its own.
	get_viewport().gui_release_focus()
	var weapons: Array = INDEX.get(WEAPON_GROUP, [])
	if weapons.is_empty():
		return
	sheet.scroll.modulate.a = 1.0
	sheet.show()
	sheet.set_page(WEAPON_GROUP, weapons[mini(1, weapons.size() - 1)])

func go_back() -> void:
	if leaving:
		return
	# No take-down animation: the book closes on the press. Its tweens die with it.
	leaving = true
	closed.emit()
	queue_free()

## Esc on the dialog layer calls this through ScreenManager.close_top_dialog.
func cancel() -> void:
	go_back()

## Opens the sheet on one page, as if the player had picked it in the index. False when the
## page is not in the index.
func open_page(group: String, item: String) -> bool:
	if not INDEX.has(group) or (item != group and not item in INDEX[group]):
		return false
	if item != group:
		expanded = group
	_pick_leaf(group, item)
	return true
