class_name FortressPanel
extends PanelContainer
## Fortress HP, Mithril, the repair charges and the repair button, drawn from EventBus values.
## The button runs the same repair as key R through BuildService. It stays usable when
## less than one repair is missing (the extra is lost) and turns grey with one line for each
## missing condition, the same lines the HUD slot shows.

signal closed

const BUTTON_LOCK_TIME := 0.15

var _hp := 0
var _max_hp := 0
var _mithril := 0
var _charges := 0
var _cd_until := 0.0  # game time when the emergency cooldown ends
var _locked := false
var _shown_reasons: Array[StringName] = []  # the reasons the button shows now

@onready var _title: Label = %Title
@onready var _close: Button = %CloseButton
@onready var _hp_label: Label = %HpLabel
@onready var _hp_bar: ProgressBar = %HpBar
@onready var _mithril_label: Label = %MithrilLabel
@onready var _repair: PanelButton = %RepairMithril
@onready var _emg_label: Label = %EmgLabel
@onready var _emg_cd: Label = %EmgCooldown
@onready var _emg_hint: Label = %EmgHint

func _ready() -> void:
	_charges = GameConfig.emg_repair_charges_start
	_title.text = tr(&"hud.fortress")
	%TitleIcon.texture = preload("res://art/icons/fortress_icon.png")
	%TitleIcon.show()

	_close.focus_mode = Control.FOCUS_NONE
	_close.pressed.connect(closed.emit)
	_emg_hint.text = tr(&"panel.fortress.emg_hint")
	_emg_label.tooltip_text = tr(&"panel.fortress.emg_tip")
	_emg_label.mouse_filter = Control.MOUSE_FILTER_PASS
	_repair.pressed.connect(_on_repair_pressed)
	EventBus.fortress_hp_changed.connect(_on_hp_changed)
	EventBus.mithril_changed.connect(_on_mithril_changed)
	EventBus.state_changed.connect(_on_state_changed.unbind(1))
	EventBus.run_started.connect(_on_run_started)
	EventBus.emergency_repair_state_changed.connect(_on_emg_state_changed)
	EventBus.skill_cooldown_changed.connect(_on_cooldown_changed)

func open() -> void:
	refresh()

## The cooldown ends and the commander walks in or out of range without any event the panel
## hears, so while it is open the eligibility is checked every frame and the button is
## redrawn when it changes.
func _process(_delta: float) -> void:
	if not visible:
		return
	_refresh_emergency()
	if _lock_reasons() != _shown_reasons:
		_refresh_repair()

func refresh() -> void:
	_hp_label.text = UiFormat.tr_fmt(&"hud.ratio", {"value": _hp, "max": _max_hp})
	_hp_bar.max_value = maxi(1, _max_hp)
	_hp_bar.value = _hp
	_mithril_label.text = str(_mithril)
	_refresh_repair()
	_refresh_emergency()

## HP one Mithril gives back at most.
func _heal_per_mithril() -> int:
	return floori(GameConfig.emg_repair_base_heal_pct * _max_hp)

## Every reason the repair is refused now, as the repair itself lists them; empty when it can run.
func _lock_reasons() -> Array[StringName]:
	var service := get_tree().get_first_node_in_group(&"build_service") if is_inside_tree() else null
	if service != null and service.has_method(&"get_repair_denial_reasons"):
		var list: Array[StringName] = []
		list.assign(service.call(&"get_repair_denial_reasons"))
		return list
	if _hp >= _max_hp:
		return [EmergencyRepair.REASON_FORTRESS_FULL]
	if _mithril < GameConfig.repair_mithril_cost:
		return [EmergencyRepair.REASON_NO_MITHRIL]
	return []

func _reason_text(reasons: Array[StringName]) -> String:
	var lines: PackedStringArray = []
	for reason in reasons:
		var key: StringName = EmergencyRepair.REASON_TEXT_KEYS.get(reason, &"repair.reason.paused")
		lines.append(UiFormat.tr_fmt(key, {"value": _mithril}))
	return "\n".join(lines)

## Disabled first, so the label takes the right colour.
func _refresh_repair() -> void:
	var reasons := _lock_reasons()
	_shown_reasons = reasons
	_repair.disabled = not reasons.is_empty()
	var main := UiFormat.tr_fmt(&"panel.fortress.repair_mithril",
		{"cost": GameConfig.repair_mithril_cost, "pct": roundi(GameConfig.emg_repair_base_heal_pct * 100.0)})
	var text := _reason_text(reasons)
	_repair.set_lines(main, text)
	if not reasons.is_empty():
		_repair.tooltip_text = text
		return
	var missing := _max_hp - _hp
	var heal := mini(_heal_per_mithril(), missing)
	var key := &"panel.fortress.repair_overheal" if missing < _heal_per_mithril() \
		else &"panel.fortress.repair_mithril_tip"
	_repair.tooltip_text = UiFormat.tr_fmt(key, {"hp": heal})

func _refresh_emergency() -> void:
	var max_charges := GameConfig.emg_repair_charges_max
	_emg_label.text = UiFormat.tr_fmt(&"hud.ratio", {"value": _charges, "max": max_charges})
	var left := _cd_until - TimeManager.game_time
	_emg_cd.visible = left > 0.0
	_emg_cd.text = UiFormat.tr_fmt(&"panel.fortress.emg_cd", {"sec": ceili(left)})
	_emg_hint.visible = _charges < max_charges

## The repair checks every condition again when it runs, so a stale button is refused safely.
func _on_repair_pressed() -> void:
	if not _try_lock() or not _lock_reasons().is_empty():
		return
	var service := get_tree().get_first_node_in_group(&"build_service")
	if service != null and service.has_method(&"repair_fortress"):
		service.call(&"repair_fortress")
	refresh()

func _on_hp_changed(hp: int, max_hp: int, _delta: int) -> void:
	_hp = hp
	_max_hp = max_hp
	if visible:
		refresh()

func _on_mithril_changed(new_mithril: int, _delta: int) -> void:
	_mithril = new_mithril
	if visible:
		refresh()

func _on_state_changed(_new_state: StringName) -> void:
	if visible:
		refresh()

func _on_run_started() -> void:
	_mithril = 0
	if visible:
		refresh()

func _on_emg_state_changed(charges: int, _cooldown: float, _heal_pct: float) -> void:
	_charges = charges
	if visible:
		_refresh_repair()

func _on_cooldown_changed(skill_id: StringName, remaining: float, _total: float) -> void:
	if skill_id == &"emg_repair":
		_cd_until = TimeManager.game_time + remaining
		if visible:
			_refresh_repair()

func _try_lock() -> bool:
	if _locked:
		return false
	_locked = true
	_unlock_later()
	return true

func _unlock_later() -> void:
	await TimeManager.wait_real(BUTTON_LOCK_TIME)
	_locked = false
