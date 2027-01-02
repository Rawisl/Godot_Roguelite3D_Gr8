class_name StartWaveButton
extends Button
## Icon button that calls the next wave early. Waves also start by themselves when their clock runs
## out. Shown while WaveManager says the next wave can be called, also during the Hazard Trial, mouse
## only (no shortcut, no keyboard focus). Grey with the reason in the tooltip while paused, while a
## transaction dialog is open or while the tutorial waits.
## Before wave 1, with free tower turns left (they are lost when it starts), the first press only
## shakes the button and shows a note in the middle of the screen; a second press while it shows
## sends the wave. Any other press, or confirm_time, puts the note away.
## On a campaign map it sits in the wave plate (WaveCounter), where it stays and is grey while there is nothing to skip.
## A toast also warns once when the PREP clock gets down to unused_toast_at with turns left.
## In a co-op run a press is a vote: the button shows how many of the players here have given theirs.

@export var icon_texture: Texture2D:
	set(value):
		icon_texture = value
		icon = value

## Real seconds a second press is taken as the go-ahead after the note shows.
@export var confirm_time := 3.0
@export var shake_time := 0.35
@export var shake_offset := 7.0
## PREP seconds left when the unused turns toast shows.
@export var unused_toast_at := 10.0

## Px round the button that still press it on a phone once it sits in the wave plate.
@export var seated_reach := 16.0

@onready var _votes: Label = %Votes
@onready var _note: PanelContainer = %Note
@onready var _note_text: Label = %Text

var _available := false
## True once the button sits in the wave plate.
var _seated := false
## Real time until which a second press sends the wave in spite of unused turns.
var _confirm_until := -1.0
var _toast_sent := false
var _shake: Tween
var _paused := false
var _sent := false

## Forces the tutorial lock on, for tests; the tutorial itself is read from its group.
var tutorial_lock := false:
	set(value):
		tutorial_lock = value
		_refresh()

## Moves the button into slot and keeps it there.
func sit_in(slot: Control) -> void:
	if _seated:
		return
	_seated = true
	reparent(slot, false)
	scale = Vector2.ONE
	custom_minimum_size = Vector2.ZERO
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_refresh()


func _has_point(point: Vector2) -> bool:
	return Rect2(Vector2.ZERO, size).grow(seated_reach if _seated and PhoneInput.enabled else 0.0).has_point(point)


func _ready() -> void:
	focus_mode = Control.FOCUS_NONE
	pressed.connect(_request)
	EventBus.run_started.connect(_on_run_started)
	EventBus.state_changed.connect(_on_state_changed.unbind(2))
	EventBus.next_wave_available_changed.connect(_on_next_wave_available_changed)
	EventBus.pause_changed.connect(_on_pause_changed)
	EventBus.wave_votes_changed.connect(_on_votes_changed)
	_votes.hide()
	_refresh()

## A transaction dialog sends no signal, so the lock is checked every frame while the button shows.
func _process(_delta: float) -> void:
	if visible:
		_refresh()
	if _note.visible and TimeManager.real_time > _confirm_until:
		_note.hide()
	_check_unused_toast()

## A press anywhere but on the button puts the note away (and the go-ahead with it). The press still
## goes on to whatever it was for.
func _input(event: InputEvent) -> void:
	if not _note.visible:
		return
	var press: bool = (event is InputEventMouseButton and event.pressed) or (event is InputEventScreenTouch and event.pressed)
	if not press:
		return
	if _has_point(make_input_local(event).position):
		return
	_confirm_until = -1.0
	_note.hide()

## The signal is handled right away even while the tree is paused, so the lock is checked here too.
func _request() -> void:
	if _sent or _lock_reason() != &"":
		return
	var unused := _unused_turns()
	if unused > 0 and TimeManager.real_time > _confirm_until:
		_warn_unused(unused)
		return
	_confirm_until = -1.0
	_note.hide()
	_sent = true
	_refresh()
	EventBus.next_wave_requested.emit()
	if not CoopMode.is_client():
		EventBus.alert_requested.emit(int(Enums.AlertTier.T3), &"alert.next_wave_called", {})

func _lock_reason() -> StringName:
	if _paused:
		return &"hud.start_wave.paused"
	if ScreenManager.has_transaction_dialog():
		return &"hud.start_wave.dialog"
	if tutorial_lock or _tutorial_waits():
		return &"hud.start_wave.tutorial"
	return &""

## Free tower turns that wave 1 would throw away; 0 once the build window has closed, and in the
## tutorial run, which walks the player through its own build.
func _unused_turns() -> int:
	var tutorial := get_tree().get_first_node_in_group(&"tutorial") as TutorialService
	if tutorial != null and tutorial.is_active():
		return 0
	var service := get_tree().get_first_node_in_group(&"build_service") as BuildService
	if service == null or not service.is_placement_window_open():
		return 0
	return service.get_placements_left()


func _warn_unused(count: int) -> void:
	_confirm_until = TimeManager.real_time + confirm_time
	_note_text.text = UiFormat.tr_fmt(&"hud.start_wave.unused", {"count": count})
	_note.reset_size()
	# In the middle of the screen, at the HUD's scale (the phone layout scales the button).
	_note.scale = get_global_transform().get_scale()
	_note.position = get_viewport_rect().get_center() - _note.size * _note.scale / 2.0
	_note.show()
	if _shake:
		_shake.kill()
	offset_transform_enabled = true
	offset_transform_visual_only = true
	if GameState.get_setting(&"reduced_motion", false) == true:
		return
	_shake = create_tween().set_ignore_time_scale(true)
	var step := shake_time / 6.0
	for x in [shake_offset, -shake_offset, shake_offset * 0.6, -shake_offset * 0.6, shake_offset * 0.25]:
		_shake.tween_property(self, ^"offset_transform_position:x", x, step)
	_shake.tween_property(self, ^"offset_transform_position:x", 0.0, step)


## Once per run, when the opening PREP clock nears its end with turns still unused.
func _check_unused_toast() -> void:
	if _toast_sent:
		return
	var waves := get_tree().get_first_node_in_group(&"wave_manager") as WaveManager
	if waves == null or waves.wave_state != Enums.WaveState.PREP or waves.wave_timer > unused_toast_at:
		return
	var unused := _unused_turns()
	if unused <= 0 or waves.wave_timer <= 0.0:
		return
	_toast_sent = true
	EventBus.alert_requested.emit(int(Enums.AlertTier.T2), &"alert.unused_turns", {"count": unused})

## The first run tutorial keeps the button grey until the first tower stands.
func _tutorial_waits() -> bool:
	var tutorial := get_tree().get_first_node_in_group(&"tutorial") as TutorialService
	return tutorial != null and tutorial.is_wave_locked()

func _refresh() -> void:
	visible = _available or _seated
	var reason := _lock_reason() if _available else &""
	disabled = _sent or not _available or reason != &""
	tooltip_text = tr(reason) if reason != &"" else ""

func _on_run_started() -> void:
	_sent = false
	_toast_sent = false
	_confirm_until = -1.0
	_note.hide()
	_refresh()

func _on_state_changed() -> void:
	_sent = false
	_refresh()

func _on_next_wave_available_changed(available: bool) -> void:
	_available = available
	_sent = false
	_refresh()

## The server's count decides whether this player has voted: a vote that got lost can be given again.
func _on_votes_changed(given: int, players: int, has_voted: bool) -> void:
	_votes.text = "%d/%d" % [given, players]
	_votes.visible = players > 1
	_sent = has_voted
	_refresh()

func _on_pause_changed(is_paused: bool) -> void:
	_paused = is_paused
	_refresh()
