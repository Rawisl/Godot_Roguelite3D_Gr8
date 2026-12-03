class_name StartWaveButton
extends Button
## Calls the next wave early. Waves also start by themselves when their clock runs out; the button
## is there during the opening countdown, once a normal wave is old enough (in combat or in PREP) and
## in the PREP after a boss. Shown while WaveManager says the next wave can be called, never in the
## Hazard Trial room, mouse only (no shortcut, no keyboard focus). Grey with the reason while paused
## or while a transaction dialog is open. Until the Hazard Trial of this wave is used, a small line
## above it reminds the player; it never blocks the button.

var _available := false
var _paused := false
var _sent := false
var _next_wave := 1
var _next_is_boss := false
var _state: StringName = &""
var _hazard_used := false

## Forces the tutorial lock on, for tests; the tutorial itself is read from its group.
var tutorial_lock := false:
	set(value):
		tutorial_lock = value
		_refresh()

@onready var _hazard_hint: Label = %HazardHint

func _ready() -> void:
	focus_mode = Control.FOCUS_NONE
	pressed.connect(_request)
	EventBus.run_started.connect(_on_run_started)
	EventBus.state_changed.connect(_on_state_changed.unbind(1))
	EventBus.wave_started.connect(_on_wave_started.unbind(1))
	EventBus.next_wave_available_changed.connect(_on_next_wave_available_changed)
	EventBus.wave_preview_ready.connect(_on_wave_preview_ready)
	EventBus.pause_changed.connect(_on_pause_changed)
	EventBus.hazard_trial_exited.connect(_on_hazard_exited)
	_hazard_hint.text = tr(&"hud.start_wave.hazard_hint")
	_set_next_wave(1)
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

func _set_next_wave(wave: int) -> void:
	_next_wave = wave
	_next_is_boss = wave % GameConfig.boss_wave_interval == 0
	_refresh_text()

func _refresh_text() -> void:
	text = tr(&"hud.start_wave.boss" if _next_is_boss else &"hud.start_wave")

func _refresh() -> void:
	visible = _available and _state != &"HAZARD_TRIAL"
	# The Hazard Trial is only offered in PREP, while the button also shows during a wave.
	var in_wave := _state == &"COMBAT" or _state == &"BOSS_COMBAT"
	_hazard_hint.visible = visible and not _hazard_used and not in_wave
	var reason := _lock_reason()
	disabled = _sent or reason != &""
	tooltip_text = tr(reason) if reason != &"" else ""

func _on_run_started() -> void:
	_sent = false
	_hazard_used = false
	_set_next_wave(1)

## Back in PREP from the room keeps the wave's Hazard Trial used; a new wave's PREP clears it.
func _on_state_changed(new_state: StringName) -> void:
	if new_state == &"PREP" and _state != &"HAZARD_TRIAL":
		_hazard_used = false
	_state = new_state
	_sent = false
	_refresh()

func _on_next_wave_available_changed(available: bool) -> void:
	_available = available
	_sent = false
	_refresh()

## The wave that just started is done by the next PREP, so the button names the one after it.
func _on_wave_started(wave_index: int) -> void:
	_set_next_wave(wave_index + 1)

func _on_wave_preview_ready(wave_index: int, _composition: Dictionary, is_boss: bool, _modifier_id: StringName) -> void:
	_next_wave = wave_index
	_next_is_boss = is_boss
	_refresh_text()

func _on_pause_changed(is_paused: bool) -> void:
	_paused = is_paused
	_refresh()

func _on_hazard_exited(_result: StringName, _kills: int, _gold: int, _xp: float, _mithril: int) -> void:
	_hazard_used = true
	_refresh()
