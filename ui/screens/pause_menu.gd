extends MarginContainer
## Lives on GameState's pause layer while the tree is paused. A co-op run goes on behind it: there only the owner of
## the room can give the run up, for both, and everybody can leave it.

const SETTINGS_SCENE := preload("res://ui/screens/settings.tscn")
const ENCYCLOPEDIA_SCENE := preload("res://ui/screens/encyclopedia.tscn")
const DIALOG_SCENE := preload("res://ui/screens/confirm_dialog.tscn")
const BOARD_ART := preload("res://ui/screens/pause_board_art.gd")

const RELEASE_TIME := 0.52
const CHAIN_SLACK := 48.0
const GRAVITY := 2200.0
const CATCH_DELAYS := [0.0, 0.12, 0.17, 0.21, 0.08]
const SETTLE_TIME := BOARD_ART.SWAY_DURATION

var _swing_time := SETTLE_TIME
var _rest_positions := PackedVector2Array()
var _catch_times := PackedFloat32Array()
var _rest_angles := PackedFloat32Array()
var _settings_overlay: Control
var _encyclopedia_overlay: Control
## The run when the menu opened; empty outside a run (F6 on this scene).
var _snapshot: Dictionary = {}

@onready var _board: Control = %Board
@onready var _resume: Button = %Resume
@onready var _settings: Button = %Settings
@onready var _encyclopedia: Button = %Encyclopedia
@onready var _abandon: Button = %Abandon
@onready var _quit: Button = %Quit
@onready var _rows: Array[Button] = [_resume, _settings, _encyclopedia, _abandon]

func _ready() -> void:
	set_run_snapshot(GameState.run_snapshot())
	# The CoopClient; by name only, so the menu does not load all of co-op.
	var coop := CoopMode.link if CoopMode.is_client() else null
	if coop != null:
		var leave := _abandon
		if coop.get(&"is_owner"):
			leave = _quit
			_rows.append(_quit)
			_abandon.text = tr(&"menu.abandon")
			_abandon.pressed.connect(_ask.bind(&"dialog.abandon.title", &"coop.give_up_body", &"menu.abandon", Callable(coop, &"abandon")))
		else:
			_drop_last_plank()
		leave.text = tr(&"coop.leave_run")
		leave.pressed.connect(_ask.bind(&"coop.leave_run_title", &"coop.leave_run_body", &"coop.leave_run", Callable(coop, &"to_menu")))
	elif _snapshot.get("tutorial", false):
		_drop_last_plank()
		_abandon.text = tr(&"menu.exit_lesson")
		_abandon.pressed.connect(_confirm_exit_lesson)
	else:
		_rows.append(_quit)
		_abandon.text = tr(&"menu.abandon")
		_quit.text = tr(&"menu.quit")
		_abandon.pressed.connect(_confirm_end.bind(&"dialog.abandon.title", "dialog.abandon", GameState.abandon_run))
		_quit.pressed.connect(_confirm_end.bind(&"dialog.quit_run.title", "dialog.quit_run", GameState.quit_from_run))
	var last := _rows[-1]
	_board.draw.connect(func() -> void: BOARD_ART.draw_noticeboard(_board, _swing_time, last.position.y + last.pivot_offset.y - 3.0))
	resized.connect(_board.queue_redraw)
	if PhoneInput.enabled:
		resized.connect(_fit_phone_board)
		_fit_phone_board()
	_resume.text = tr(&"menu.resume")
	_settings.text = tr(&"menu.settings")
	_encyclopedia.text = tr(&"menu.encyclopedia")
	_resume.pressed.connect(GameState.resume)
	_settings.pressed.connect(_open_settings)
	_encyclopedia.pressed.connect(_open_encyclopedia)
	for button in _rows:
		# Hovering moves keyboard focus too, so only one button is ever highlighted.
		button.mouse_entered.connect(button.grab_focus)
	for i in range(_rows.size() - 1):
		_rows[i].focus_neighbor_bottom = _rows[i].get_path_to(_rows[i + 1])
		_rows[i + 1].focus_neighbor_top = _rows[i + 1].get_path_to(_rows[i])
	_resume.grab_focus()
	_drop_board()

## The fourth plank is the only way out here. Centres the shorter chains.
func _drop_last_plank() -> void:
	_quit.hide()
	var inset := (_quit.position.y - _abandon.position.y) * 0.5
	_board.offset_top += inset
	_board.offset_bottom -= inset

func _fit_phone_board() -> void:
	_board.pivot_offset = _board.size * 0.5
	_board.scale = Vector2.ONE * minf(size.x * 0.94 / _board.size.x, size.y * 0.94 / _board.size.y)

func _drop_board() -> void:
	var rest_top := _board.offset_top
	var travel := get_viewport_rect().size.y * 0.5 + _board.size.y
	for plank in _rows:
		_rest_positions.append(plank.position)
		_rest_angles.append(plank.rotation)
	var caught_at := RELEASE_TIME
	var link_fall := sqrt(2.0 * CHAIN_SLACK / GRAVITY)
	for i in _rest_positions.size():
		if i > 0:
			caught_at += float(CATCH_DELAYS[i]) + link_fall
		_catch_times.append(caught_at)
	_set_swing(0.0, rest_top, travel)
	var motion := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS).set_ignore_time_scale(true)
	motion.tween_method(_set_swing.bind(rest_top, travel), 0.0, SETTLE_TIME, SETTLE_TIME)
	motion.parallel().tween_callback(AudioManager.play.bind(&"sign_chain"))
	for caught_at_time in _catch_times:
		motion.parallel().tween_callback(AudioManager.play.bind(&"plank_impact")).set_delay(caught_at_time)

func _set_swing(time: float, rest_top: float, travel: float) -> void:
	_swing_time = time
	var fall := minf(time / RELEASE_TIME, 1.0)
	var fade := 1.0 - smoothstep(1.9, SETTLE_TIME, time)
	var top := rest_top - travel * (1.0 - fall * fall)
	_board.position.y += top - _board.offset_top
	var slack_offset := 0.0
	var ceiling := -_board.global_position.y
	for i in _rest_positions.size():
		var plank := _rows[i]
		if i > 0:
			# Uncaught planks share each released length of chain and pause together.
			var falling := maxf(time - _catch_times[i - 1] - float(CATCH_DELAYS[i]), 0.0)
			slack_offset -= maxf(CHAIN_SLACK - 0.5 * GRAVITY * falling * falling, 0.0)
		var caught := maxf(time - _catch_times[i], 0.0)
		var rebound := 5.0 * sin(caught * 20.0) * exp(-caught * 8.0) * fade
		var dy := slack_offset + rebound
		var center_y: float = _rest_positions[i].y + plank.pivot_offset.y + dy
		var drift := BOARD_ART.chain_offset(center_y, ceiling, time)
		plank.position = _rest_positions[i] + Vector2(drift, dy)
		# Each board wobbles in place as the tension reaches it; it never flips over.
		var phase := maxf(time - _catch_times[i] + 0.23, 0.0)
		plank.rotation = _rest_angles[i] + 0.07 * sin(phase * 8.0) * exp(-phase * 1.8) * fade
	_board.queue_redraw()

## Esc closes Settings or the encyclopedia first, then resumes. Settings closes through its own
## Back, so a window change not kept goes back and settings.cfg is written, the same as pressing Back.
func go_back() -> void:
	if is_instance_valid(_settings_overlay):
		_settings_overlay.go_back()
	elif is_instance_valid(_encyclopedia_overlay):
		_encyclopedia_overlay.go_back()
	else:
		GameState.resume()

func _on_settings_closed() -> void:
	if is_instance_valid(_settings_overlay):
		_settings_overlay.queue_free()
	_settings_overlay = null
	_resume.grab_focus()

## The run stays frozen while Settings is open.
func _open_settings() -> void:
	_settings_overlay = SETTINGS_SCENE.instantiate()
	_settings_overlay.is_overlay = true
	_settings_overlay.closed.connect(_on_settings_closed)
	get_parent().add_child(_settings_overlay)

## Read only: the run stays frozen while the encyclopedia is open over Pause.
func _open_encyclopedia() -> void:
	if is_instance_valid(_encyclopedia_overlay):
		return
	_encyclopedia_overlay = ENCYCLOPEDIA_SCENE.instantiate()
	_encyclopedia_overlay.closed.connect(_on_encyclopedia_closed)
	get_parent().add_child(_encyclopedia_overlay)

func _on_encyclopedia_closed() -> void:
	_encyclopedia_overlay = null
	_encyclopedia.grab_focus()

func set_run_snapshot(snapshot: Dictionary) -> void:
	_snapshot = snapshot

func _confirm_exit_lesson() -> void:
	var dialog := DIALOG_SCENE.instantiate()
	dialog.setup(&"dialog.exit_lesson.title", &"dialog.exit_lesson.body")
	dialog.set_buttons(&"menu.exit_lesson")
	dialog.confirmed.connect(GameState.exit_lesson)
	dialog.cancelled.connect(_abandon.grab_focus)
	ScreenManager.open_dialog(dialog)

## Ending the run says what it gives: the wave, defeat or survived, and the prestige.
func _confirm_end(title_key: StringName, body_prefix: String, on_confirm: Callable) -> void:
	if _snapshot.is_empty():
		_confirm(title_key, StringName(body_prefix + ".body"), on_confirm)
		return
	var survived := bool(_snapshot.get("victory_reached", false))
	_confirm(title_key, StringName(body_prefix + (".body_survived" if survived else ".body_run")), on_confirm,
		{"wave": int(_snapshot.get("wave_index", 0)), "gain": int(_snapshot.get("prestige_gain", 0))})

## A question with its own words on the button.
func _ask(title_key: StringName, body_key: StringName, button_key: StringName, on_confirm: Callable) -> void:
	var dialog := DIALOG_SCENE.instantiate()
	dialog.setup(title_key, body_key)
	dialog.set_buttons(button_key)
	dialog.confirmed.connect(on_confirm)
	ScreenManager.open_dialog(dialog)

## System dialog: not bound to PREP rules.
func _confirm(title_key: StringName, body_key: StringName, on_confirm: Callable, params: Dictionary = {}) -> void:
	var dialog := DIALOG_SCENE.instantiate()
	dialog.setup(title_key, body_key, params)
	dialog.set_buttons(&"menu.abandon" if title_key == &"dialog.abandon.title" else &"menu.quit")
	if params.has("gain"):
		dialog.set_result(&"dialog.run_recovered.gain", params.gain)
	dialog.confirmed.connect(on_confirm)
	ScreenManager.open_dialog(dialog)
