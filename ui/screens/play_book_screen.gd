class_name PlayBookScreen
extends Control
## The six destinations and start seal on the unfolded map, plus the back plank.

## The mode to play. The menu starts the run.
signal picked(mode: StringName)
signal closed

const PAGE_SOUND := preload("res://audio/sfx/paper_place.wav")
const OPEN_SOUND := preload("res://audio/sfx/maximize_006.wav")
## The sites that open: seconds before the first, from one to the next, and how long each takes.
const OPEN_WAIT := 0.45
const OPEN_STEP := 0.4
const OPEN_TIME := 0.95
const BACK := preload("res://ui/screens/parts/wood_back_button.tscn")

## Set before it enters the tree.
var room: MenuRoom
## The story route and both independent challenges.
var modes: Dictionary[StringName, PlayBookButton] = {}
var start: PlayBookButton
var back: Button
var _book: PlayBook
var _sound := AudioStreamPlayer.new()
var _open_sound := AudioStreamPlayer.new()
var _opening: Tween
var _busy := false
var _leaving := false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_book = room.play_book
	_sound.bus = &"UI"
	_sound.stream = PAGE_SOUND
	add_child(_sound)
	_open_sound.bus = &"UI"
	_open_sound.stream = OPEN_SOUND
	_open_sound.max_polyphony = 3
	add_child(_open_sound)
	for id in PlayBookPage.PINS:
		var site := _add_button(StringName("mode_" + id), tr(GameModeData.load_mode(id).name_key))
		site.pressed.connect(choose.bind(id))
		modes[id] = site
	start = _add_button(&"start", tr(&"play_book.start"))
	start.pressed.connect(_on_start)
	back = BACK.instantiate() as Button
	back.pressed.connect(close)
	add_child(back)
	resized.connect(_fit_screen)
	SaveManager.save_loaded.connect(_refresh)
	_refresh()
	start.grab_focus()
	if not _book.page_now.held.is_empty():
		_show_new_sites()


## True while the sites that opened are being shown, and a moment longer.
func is_busy() -> bool:
	return _busy


## The sites opened by the last run open one after the other. Then the pin goes on to the first of them.
func _show_new_sites() -> void:
	_busy = true
	while ScreenManager.is_fading():
		await get_tree().process_frame
		if not is_inside_tree():
			return
	_opening = create_tween().set_parallel()
	var after := OPEN_WAIT
	for id: StringName in _book.page_now.held:
		_opening.tween_callback(_ring_open.bind(1.0 + (after - OPEN_WAIT) * 0.16)).set_delay(after + OPEN_TIME * 0.24)
		_opening.tween_method(_book.page_now.open_site.bind(id), 0.0, 1.0, OPEN_TIME).set_delay(after)
		after += OPEN_STEP
	_opening.chain().tween_callback(_end_opening)


func _ring_open(pitch: float) -> void:
	_open_sound.pitch_scale = pitch
	_open_sound.play()


func _end_opening() -> void:
	_opening.kill()
	_opening = null
	var next: StringName = _book.page_now.held.keys().front()
	_book.page_now.held.clear()
	choose(next)
	start.grab_focus()
	await get_tree().create_timer(0.9).timeout
	_busy = false


## Any press shows the rest of the sites open at once.
func _input(event: InputEvent) -> void:
	if _opening == null or not event.is_pressed() or event.is_echo():
		return
	if event is InputEventMouseButton or event is InputEventKey or event is InputEventJoypadButton or event is InputEventScreenTouch:
		get_viewport().set_input_as_handled()
		_end_opening()


## Esc and the plank.
func go_back() -> void:
	close()


func close() -> void:
	if _leaving:
		return
	_leaving = true
	closed.emit()


func choice() -> StringName:
	return _book.page_now.choice


## Previewing a landmark does not commit a run.
func choose(id: StringName) -> void:
	if _leaving or not modes.has(id) or not _book.page_now.is_open(id):
		return
	_sound.play()
	_book.select_mode(id)
	_refresh()


func _on_start() -> void:
	if _leaving or not _book.page_now.is_open(choice()):
		return
	_leaving = true
	picked.emit(choice())


func _add_button(place: StringName, words: String) -> PlayBookButton:
	var button := PlayBookButton.new(place, words)
	button.light_changed.connect(_light)
	add_child(button)
	return button


## Update the hit areas and arrow keys when a destination or unlock changes.
func _refresh() -> void:
	if _book.page_now == null:
		return
	for id in modes:
		modes[id].set_sealed(not _book.page_now.is_open(id))
	# Another account's save can close the site that was chosen.
	if modes[choice()].disabled:
		_book.select_mode(GameModeData.CAMPAIGN, true)
	_lay_buttons()
	_link_focus()
	_light()
	_book.page_now.redraw()
	if get_viewport().gui_get_focus_owner() == null:
		start.grab_focus()


## The arrow keys pass over the sites that are not open yet.
func _link_focus() -> void:
	var campaign := modes[GameModeData.CAMPAIGN]
	var cave := modes[GameModeData.CAVE]
	var inferno := modes[GameModeData.INFERNO]
	var dark_point := modes[GameModeData.DARK_POINT]
	var endless := modes[GameModeData.ENDLESS]
	var nightmare := modes[GameModeData.NIGHTMARE]
	var is_open := func(site: Button) -> bool: return not site.disabled
	var upper: Array[Control] = []
	upper.assign([campaign, cave, endless, nightmare].filter(is_open))
	# The start seal lies on the note in the lower right corner, under the challenges.
	var lower: Array[Control] = []
	lower.assign([dark_point, inferno, start].filter(is_open))
	_link(campaign, null, lower[0], null, null)
	_link(cave, null, start if inferno.disabled else inferno, null, null)
	_link(endless, null, start, null, null)
	_link(nightmare, null, start, null, null)
	_link(dark_point, campaign, back, null, null)
	_link(inferno, campaign if cave.disabled else cave, back, null, null)
	_link(start, upper.back(), back, null, null)
	_link(back, lower[0], null, null, lower[0])
	for line: Array[Control] in [upper, lower]:
		for i in line.size():
			line[i].focus_neighbor_left = line[i].get_path_to(line[maxi(0, i - 1)])
			line[i].focus_neighbor_right = line[i].get_path_to(line[mini(line.size() - 1, i + 1)])


func _link(from: Control, up: Control, down: Control, left: Control, right: Control) -> void:
	from.focus_neighbor_top = from.get_path_to(up if up != null else from)
	from.focus_neighbor_bottom = from.get_path_to(down if down != null else from)
	from.focus_neighbor_left = from.get_path_to(left if left != null else from)
	from.focus_neighbor_right = from.get_path_to(right if right != null else from)


func _fit_screen() -> void:
	if not _leaving:
		room.view_camera().fov = room.book_fov()
		_lay_buttons()


## The buttons lie where the camera sees their places on the paper.
func _lay_buttons() -> void:
	for id in modes:
		_lay(modes[id], PlayBookPage.mode_rect(id))
	_lay(start, MapNote.start_rect())


func _lay(button: PlayBookButton, rect: Rect2) -> void:
	var camera := room.view_camera()
	var to_here := get_global_transform_with_canvas().affine_inverse()
	var corners := PackedVector2Array()
	for at: Vector2 in [rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)]:
		corners.append(to_here * camera.unproject_position(_book.point_at(at)))
	button.lie_on(corners)


## The page lights up the button under the pointer, or else the one with the keyboard on it.
func _light() -> void:
	if _book == null or _book.page_now == null:
		return
	var lit := &""
	for button: PlayBookButton in modes.values() + [start]:
		if button != null and button.is_lit and (lit == &"" or button.is_hovered()):
			lit = button.place
	_book.page_now.hot = lit
