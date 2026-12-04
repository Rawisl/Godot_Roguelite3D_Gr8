class_name StartWaveButton
extends Button
## Icon button that calls the next wave early. Waves also start by themselves when their clock runs
## out. Shown while WaveManager says the next wave can be called, also during the Hazard Trial, mouse
## only (no shortcut, no keyboard focus). Grey with the reason in the tooltip while paused, while a
## transaction dialog is open or while the tutorial waits.

@export var icon_texture: Texture2D:
	set(value):
		icon_texture = value
		icon = value

var _available := false
var _paused := false
var _sent := false

## Forces the tutorial lock on, for tests; the tutorial itself is read from its group.
var tutorial_lock := false:
	set(value):
		tutorial_lock = value
		_refresh()

func _ready() -> void:
	focus_mode = Control.FOCUS_NONE
	pressed.connect(_request)
	EventBus.run_started.connect(_on_run_started)
	EventBus.state_changed.connect(_on_state_changed.unbind(2))
	EventBus.next_wave_available_changed.connect(_on_next_wave_available_changed)
	EventBus.pause_changed.connect(_on_pause_changed)
	_refresh()

## A transaction dialog sends no signal, so the lock is checked every frame while the button shows.
func _process(_delta: float) -> void:
	if visible:
		_refresh()

## The signal is handled right away even while the tree is paused, so the lock is checked here too.
func _request() -> void:
	if _sent or _lock_reason() != &"":
		return
	_sent = true
	_refresh()
	EventBus.next_wave_requested.emit()
	EventBus.alert_requested.emit(int(Enums.AlertTier.T3), &"alert.next_wave_called", {})

func _lock_reason() -> StringName:
	if _paused:
		return &"hud.start_wave.paused"
	if ScreenManager.has_transaction_dialog():
		return &"hud.start_wave.dialog"
	if tutorial_lock or _tutorial_waits():
		return &"hud.start_wave.tutorial"
	return &""

## The first run tutorial keeps the button grey until both starter towers stand.
func _tutorial_waits() -> bool:
	var tutorial := get_tree().get_first_node_in_group(&"tutorial") as TutorialService
	return tutorial != null and tutorial.is_wave_locked()

func _refresh() -> void:
	visible = _available
	var reason := _lock_reason()
	disabled = _sent or reason != &""
	tooltip_text = tr(reason) if reason != &"" else ""

func _on_run_started() -> void:
	_sent = false
	_refresh()

func _on_state_changed() -> void:
	_sent = false
	_refresh()

func _on_next_wave_available_changed(available: bool) -> void:
	_available = available
	_sent = false
	_refresh()

func _on_pause_changed(is_paused: bool) -> void:
	_paused = is_paused
	_refresh()
