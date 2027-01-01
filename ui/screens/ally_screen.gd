class_name AllyScreen
extends Control
## The ally heroes of the account, in the tavern of the main menu. A list on the left has every hero; a press on one opens
## its card, which picks it for the party of the next run or leaves it out. Confirm saves the party and has it come to the
## tavern, where each hero passes the time somewhere. A press on the quest board goes up to it, and the heroes vanish. A press on any of its sheets rolls a hero for prestige: through the eyes of the fox the sheet is taken down and
## burnt, then the door opens and the hero walks in, without a word about it. A press hurries that along. Opened from the
## main menu, which hands over the room.

signal closed

const STAGE := preload("res://levels/menu_room/ally_stage.tscn")
## How far a click reaches into the room.
const REACH := 60.0
const BOARD := &"board"
const ROW := preload("res://ui/screens/parts/ally_row.tscn")
const RULES: AllyRules = preload("res://data/config/ally_rules.tres")

## The purse when it has too little.
@export var short_color := Color("ff6a57")
## How much the purse swells when a sheet cannot be paid.
@export var purse_swell := 1.12
## Seconds the camera takes between the heroes and the board, of the blink between the board and the door, until the
## heroes appear on the way to them, and that the hero who came stands there.
@export var board_time := 1.0
@export var blink_time := 0.18
@export var appear_after := 0.5
@export var guest_stays := 1.6

## The tavern (menu_room.gd); null in a test, which has the stage alone.
var room: Node3D
var stage: AllyStage

## The party as it is picked in the list, saved by confirm(); and the hero whose card is open, empty for none.
var draft: Array[StringName] = []
var _open: StringName = &""
## What the mouse or the keyboard is on: a hero, BOARD, or nothing; and which sheet, -1 for none.
var _on: StringName = &""
var _sheet := -1
var _at_board := false
## True on the way between two views.
var _moving := false
var _rolling := false
## Set by a press while a hero comes in.
var _hurry := false

@onready var _recruiter: HeroRecruiter = %Recruiter
## What is in the purse and what a roll costs, side by side.
@onready var _balance: Control = %Balance
@onready var _purse: Label = %Purse
@onready var _price: Label = %Price
@onready var _short: Label = %Short
@onready var _board_tag: Control = %BoardTag
@onready var _back: Button = %Back
@onready var _tag: Control = %Tag
@onready var _tag_name: Label = %TagName
@onready var _tag_lives: Label = %TagLives
@onready var _dark: ColorRect = %Dark
@onready var _side: Control = %Side
@onready var _rows: Control = %Rows
@onready var _party_title: Label = %PartyTitle
@onready var _confirm: Button = %Confirm
@onready var _info: AllyInfo = %Info


func _ready() -> void:
	stage = STAGE.instantiate() as AllyStage
	(room if room != null else self).add_child(stage)
	if room != null:
		room.show_notes(false)
	_back.pressed.connect(close)
	SaveManager.save_loaded.connect(_start_over)
	_confirm.pressed.connect(confirm)
	_info.join_pressed.connect(pick)
	for hero in AllyRoster.all():
		var row := ROW.instantiate() as AllyRow
		_rows.add_child(row)
		row.pressed.connect(open_card.bind(hero.id))
	_tag.hide()
	draft = _party()
	refresh()
	stage.summon(draft, appear_after if room != null else 0.0)


func _exit_tree() -> void:
	if is_instance_valid(room):
		room.show_notes(true)
	if is_instance_valid(stage):
		stage.queue_free()


## Back from the board to the heroes, and from them to the menu.
func close() -> void:
	if _rolling or _moving:
		return
	if _at_board:
		leave_board()
	else:
		_moving = true
		_point_at(&"")
		_side.hide()
		stage.light_board(0.0)
		stage.vanish()
		closed.emit()


func is_at_board() -> bool:
	return _at_board


func is_rolling() -> bool:
	return _rolling


func _party() -> Array[StringName]:
	return HeroCollection.party(SaveManager.get_section(SaveManager.META))


## Another save was read: what was picked before means nothing to it.
func _start_over() -> void:
	draft = _party()
	refresh()
	if not _at_board:
		stage.summon(draft, 0.0)


func refresh() -> void:
	var meta := SaveManager.get_section(SaveManager.META)
	var heroes := AllyRoster.all()
	for index in heroes.size():
		var hero := heroes[index]
		(_rows.get_child(index) as AllyRow).show_hero(hero, HeroCollection.lives(meta, hero.id), draft.has(hero.id), hero.id == _open)
	_party_title.text = UiFormat.tr_fmt(&"allies.party", {"count": draft.size(), "max": RULES.max_per_run})
	_confirm.disabled = not is_changed()
	_info.visible = _open != &""
	if _open != &"":
		_info.show_hero(AllyRoster.find(_open), HeroCollection.lives(meta, _open), draft.has(_open), draft.size() >= RULES.max_per_run)
	var purse := int(SaveManager.get_section(SaveManager.PROFILE)["prestige_balance"])
	var missing := RULES.roll_price - purse
	_purse.text = str(purse)
	_purse.self_modulate = short_color if missing > 0 else Color.WHITE
	_price.text = str(RULES.roll_price)
	_short.visible = missing > 0
	_short.text = UiFormat.tr_fmt(&"allies.short", {"count": missing})
	_balance.reset_size()


## True while the list has another party than the save, in whichever order.
func is_changed() -> bool:
	var saved := _party()
	return saved.size() != draft.size() or draft.any(func(id: StringName) -> bool: return not saved.has(id))


## Opens the card of a hero, or closes it when it is open already.
func open_card(id: StringName) -> void:
	_open = &"" if id == _open else id
	AudioManager.play(&"menu_select")
	refresh()


## Picks a hero for the party in the list, or leaves it out. Nothing is saved, and nobody comes, before confirm().
func pick(id: StringName) -> void:
	if draft.has(id):
		draft.erase(id)
	elif draft.size() < RULES.max_per_run and HeroCollection.is_owned(SaveManager.get_section(SaveManager.META), id):
		draft.append(id)
	else:
		return
	AudioManager.play(&"menu_select")
	refresh()


## Saves the party, and has it come to the tavern.
func confirm() -> void:
	if _moving or _at_board or not is_changed():
		return
	var meta := SaveManager.get_section(SaveManager.META)
	for id in _party():
		HeroCollection.set_in_party(meta, id, false)
	for id in draft:
		HeroCollection.set_in_party(meta, id, true)
	SaveManager.save()
	AudioManager.play(&"level_up")
	_open = &""
	refresh()
	stage.summon(_party(), 0.15)


## The camera goes up to the board, and the heroes vanish on the way.
func go_to_board() -> void:
	if _at_board or _moving:
		return
	_point_at(&"")
	_at_board = true
	_side.hide()
	refresh()
	stage.light_board(0.0)
	stage.vanish()
	await _travel(stage.board_camera)


## Back to the heroes, who appear on the way.
func leave_board() -> void:
	_point_at_sheet(-1)
	_at_board = false
	refresh()
	stage.light_board(stage.glow_waiting)
	stage.summon(_party(), appear_after)
	await _travel(stage.lineup_camera)
	_side.show()


func _travel(camera: Camera3D) -> void:
	_moving = true
	if room != null:
		await room.glide_to_view(camera, board_time)
	else:
		await get_tree().create_timer(board_time).timeout
	_moving = false


## Rolls a hero for a sheet, whichever it is; it is saved before the paw moves. Without the prestige the sheet only swings.
func roll(sheet: int) -> void:
	if _rolling or _moving or not _at_board or sheet < 0 or sheet >= stage.posters().size():
		return
	var hero := _recruiter.roll()
	if hero == null:
		AudioManager.play(&"plank_impact")
		stage.posters()[sheet].refuse()
		_flash_purse()
		return
	_rolling = true
	_hurry = false
	_point_at_sheet(-1)
	_balance.hide()
	_back.hide()
	stage.take_poster(sheet)
	while stage.is_taking() and not _hurry:
		_view(stage.eyes)
		await get_tree().process_frame
	await _blink(func() -> void:
		stage.end_taking(sheet)
		stage.light_for_guest()
		_view(stage.guest_camera))
	_hurry = false
	AudioManager.play(&"plank_impact")
	if room != null:
		await room.open_for_guest()
	stage.bring_guest(hero)
	while stage.guest().is_moving() and not _hurry:
		await get_tree().process_frame
	stage.hurry_guest()
	_hurry = false
	AudioManager.play(&"level_up")
	stage.guest().flourish()
	var left := guest_stays
	while left > 0.0 and not _hurry:
		await get_tree().process_frame
		left -= get_process_delta_time()
	await _blink(func() -> void:
		stage.end_guest()
		_balance.show()
		_back.show()
		draft = _party()
		refresh()
		if room != null:
			room.shut_door()
		_view(stage.board_camera))
	_rolling = false


## Points out what is missing: the purse next to the price swells for a moment.
func _flash_purse() -> void:
	_balance.pivot_offset = Vector2(_balance.size.x, 0.0)
	var swell := create_tween().set_trans(Tween.TRANS_SINE)
	swell.tween_property(_balance, ^"scale", Vector2.ONE * purse_swell, 0.1)
	swell.tween_property(_balance, ^"scale", Vector2.ONE, 0.2)


func _view(camera: Camera3D) -> void:
	if room != null:
		room.cut_to_view(camera)


func _unhandled_input(event: InputEvent) -> void:
	if ScreenManager.has_dialog():
		return
	var leaves := event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(&"pause")
	var click := event as InputEventMouseButton
	var pressed := click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT
	if _rolling:
		if leaves or pressed or event.is_action_pressed(&"ui_accept"):
			_hurry = true
			get_viewport().set_input_as_handled()
		return
	if _moving:
		return
	if leaves:
		get_viewport().set_input_as_handled()
		if _open != &"":
			open_card(_open)
		else:
			close()
	elif event is InputEventMouseMotion:
		_look_under((event as InputEventMouseMotion).position)
	elif pressed:
		_look_under(click.position)
		_press()
	elif event.is_action_pressed(&"ui_left") or event.is_action_pressed(&"ui_right"):
		_step(1 if event.is_action_pressed(&"ui_right") else -1)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"ui_accept"):
		_press()
		get_viewport().set_input_as_handled()


func _process(_delta: float) -> void:
	# The mouse went from the room onto the list, which keeps its moves to itself.
	var over := get_viewport().gui_get_hovered_control()
	if over != null and _side.is_ancestor_of(over):
		_point_at(&"")
	var figure := stage.figure(_on)
	_tag.visible = figure != null and not _at_board
	# The open card lies over the board.
	_board_tag.visible = not _at_board and not _moving and _open == &""
	if _tag.visible:
		_put_over(_tag, figure.head())
	if _board_tag.visible:
		_put_over(_board_tag, stage.board_top())


func _put_over(tag: Control, spot: Vector3) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera != null:
		tag.position = (camera.unproject_position(spot) - Vector2(tag.size.x * 0.5, tag.size.y)).round()


func _press() -> void:
	if _at_board:
		roll(_sheet)
	elif _on == BOARD:
		go_to_board()
	elif _on != &"":
		open_card(_on)
	elif _open != &"":
		open_card(_open)


## Points at what lies under a place on the screen.
func _look_under(at: Vector2) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var from := camera.project_ray_origin(at)
	var to := from + camera.project_ray_normal(at) * REACH
	if _at_board:
		_point_at_sheet(stage.poster_on(from, to))
		return
	var hero := stage.hero_on(from, to)
	var on_board := stage.board_on(from, to) or (_board_tag.visible and _board_tag.get_rect().has_point(at))
	_point_at(hero if hero != &"" else BOARD if on_board else &"")


func _point_at_sheet(sheet: int) -> void:
	if sheet == _sheet:
		return
	var sheets := stage.posters()
	if _sheet >= 0 and _sheet < sheets.size():
		sheets[_sheet].point(false)
	_sheet = sheet
	if sheet >= 0:
		sheets[sheet].point(true)
		AudioManager.play(&"menu_select")
	_show_hand(sheet >= 0)


func _show_hand(on: bool) -> void:
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if on else Control.CURSOR_ARROW
	Input.set_default_cursor_shape(Input.CURSOR_POINTING_HAND if on else Input.CURSOR_ARROW)


func _point_at(what: StringName) -> void:
	if what == _on:
		return
	if what == BOARD or _on == BOARD:
		for sheet in stage.posters():
			sheet.point(what == BOARD)
		if not _at_board:
			stage.light_board(stage.glow_pointed if what == BOARD else stage.glow_waiting)
	_on = what
	_show_hand(what != &"")
	var hero := AllyRoster.find(what)
	if hero != null:
		_tag_name.text = tr(hero.name_key)
		_tag_lives.text = str(HeroCollection.lives(SaveManager.get_section(SaveManager.META), what))
		_tag.reset_size()
	if what != &"":
		AudioManager.play(&"menu_select")


## The keyboard goes along the heroes from left to right after the board, or along the sheets on it.
func _step(way: int) -> void:
	if _at_board:
		_point_at_sheet(posmod(_sheet + way, stage.posters().size()) if _sheet >= 0 else 0)
		return
	var stops := stage.ids()
	stops.push_front(BOARD)
	var at := stops.find(_on)
	_point_at(stops[posmod(at + way, stops.size())] if at >= 0 else BOARD)


## The screen goes dark for a moment, in which change happens.
func _blink(change: Callable) -> void:
	_moving = true
	var out := create_tween()
	out.tween_property(_dark, ^"color:a", 1.0, blink_time)
	out.tween_callback(change)
	out.tween_property(_dark, ^"color:a", 0.0, blink_time)
	await out.finished
	_moving = false
