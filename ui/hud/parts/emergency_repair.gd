extends Control
## Round repair button: only the icon, the charges as dots on an arc under it (filled or hollow, so
## nothing relies on colour alone) and a fan with the seconds while on cooldown. The button is dim
## while something is missing, and its hint lists only the missing conditions and what the repair
## heals. The repair is free and works in Commander mode only, so Frontline counts as missing. A press
## goes the same way as the repair key; a refused press shakes the button and keeps the hint up.
# TODO(kiezroth): when the three-condition Fortress repair lands, restore the Mithril cost line and the near Fortress wording in place of the Commander mode line, and dim the button from its ready state instead of the last denial

const COMMANDER := &"COMMANDER"
const SKILL_ID := &"emg_repair"
const ACTION := &"emergency_repair"

const NO_CHARGE := &"NO_CHARGE"
const NO_MITHRIL := &"NO_MITHRIL"
const NOT_COMMANDER := &"NOT_COMMANDER"
const PAUSED := &"PAUSED"
const FORTRESS_DOWN := &"FORTRESS_DOWN"
const FORTRESS_FULL := &"FORTRESS_FULL"

@export var locked_modulate := Color(1, 1, 1, 0.45)
@export var dot_color := Color(0.949, 0.937, 0.902)
@export var dot_outline_color := Color(0.059, 0.067, 0.086)
@export var dot_radius := 4.5
## Angle between two charge dots on the arc, in degrees.
@export var dot_spacing_deg := 24.0
@export var fan_color := Color(0.0, 0.0, 0.0, 0.65)
@export var flash_color := Color(0.9098, 0.7608, 0.3529)
@export var spent_color := Color(0.898, 0.282, 0.302)
## Flash when a charge is granted or the cooldown ends, in real seconds.
@export var glow_time := 0.3
## How long the hint stays after a refused press, in real seconds.
@export var hint_hold := 2.2
@export var shake_offset := 6.0
@export var spent_rise := 46.0
@export var spent_time := 0.9
## The hint: a larger title, then smaller lines, each missing condition behind a solid red cross.
@export var hint_title_size := 24
@export var hint_line_size := 18
@export var cross_size := 14.0
@export var cross_width := 4.0

## Refused presses and spent numbers shown so far.
var shake_count := 0
var spent_count := 0

var _charges := 0
var _cd_end := 0.0
var _cd_total := 0.0
var _heal_pct := 0.0
var _mithril := 0
var _hp := 0
var _max_hp := 0
var _commander_mode := false
var _paused := false
var _denied: Array[StringName] = []
var _hovered := false
## Text of the rows built last, so they are rebuilt only when it changes.
var _hint_shown := ""
var _hint_until := 0.0
var _cooling := false
var _glow := 0.0
var _glow_tween: Tween
## Set for one frame by a used charge and by a Mithril loss; the number needs both.
var _used := false
var _mithril_lost := 0
var _shake_tween: Tween

@onready var _body: Control = %Body
@onready var _face: TextureRect = %Face
@onready var _fan: Control = %Fan
@onready var _cooldown: Label = %CooldownLabel
@onready var _marks: Control = %Marks
@onready var _press: Button = %Press
@onready var _hint: PanelContainer = %Hint
@onready var _hint_rows: VBoxContainer = %HintRows

func _ready() -> void:
	_fan.draw.connect(_draw_fan)
	_marks.draw.connect(_draw_marks)
	_press.pressed.connect(_on_pressed)
	_press.mouse_entered.connect(func() -> void: _hovered = true)
	_press.mouse_exited.connect(func() -> void: _hovered = false)
	_heal_pct = GameConfig.emg_repair_base_heal_pct
	_reset()
	EventBus.run_started.connect(_reset)
	EventBus.emergency_repair_state_changed.connect(_on_state_changed)
	EventBus.skill_cooldown_changed.connect(_on_cooldown_changed)
	EventBus.emergency_repair_denied.connect(_on_denied)
	EventBus.fortress_repair_denied.connect(_on_repair_denied)
	EventBus.emergency_repair_charge_granted.connect(_on_charge_granted)
	EventBus.fortress_hp_changed.connect(_on_fortress_hp_changed)
	EventBus.mithril_changed.connect(_on_mithril_changed)
	EventBus.commander_mode_changed.connect(_on_mode_changed)
	EventBus.pause_changed.connect(_on_pause_changed)

func _process(_delta: float) -> void:
	var left := cooldown_left()
	if _cooling and left <= 0.0:
		_flash()
	_cooling = left > 0.0
	_cooldown.visible = _cooling
	_cooldown.text = str(ceili(left))
	_face.modulate = locked_modulate if not missing_reasons().is_empty() else Color.WHITE
	_hint.visible = _hovered or TimeManager.real_time < _hint_until
	if _hint.visible:
		_show_hint()
	_fan.queue_redraw()
	_marks.queue_redraw()

## Game time, so the seconds hold on Pause and follow x2 and x3.
func cooldown_left() -> float:
	return maxf(_cd_end - TimeManager.game_time, 0.0)

## What is missing now: what the HUD can see for itself, plus the reasons of the last refusal.
func missing_reasons() -> Array[StringName]:
	var reasons: Array[StringName] = _denied.duplicate()
	if (_charges <= 0 or cooldown_left() > 0.0) and not reasons.has(NO_CHARGE):
		reasons.append(NO_CHARGE)
	if _max_hp > 0 and _hp >= _max_hp and not reasons.has(FORTRESS_FULL):
		reasons.append(FORTRESS_FULL)
	if _paused and not reasons.has(PAUSED):
		reasons.append(PAUSED)
	if not _commander_mode:
		reasons.append(NOT_COMMANDER)
	return reasons

## Title, one line per missing condition, then the heal share (or that the Fortress is full).
func hint_text() -> String:
	var lines := PackedStringArray()
	for line in hint_lines():
		lines.append(line.text)
	return "\n".join(lines)

## The hint line by line: {text, missing}. The first one is the title.
func hint_lines() -> Array[Dictionary]:
	var reasons := missing_reasons()
	var lines: Array[Dictionary] = [{"text": UiFormat.tr_fmt(&"hud.emg.tip_title", {"key": tr(&"hud.emg.key")}), "missing": false}]
	if reasons.has(PAUSED):
		lines.append({"text": tr(&"hud.emg.paused"), "missing": true})
	if reasons.has(NO_CHARGE):
		lines.append({"text": tr(&"hud.emg.need_charge"), "missing": true})
	if reasons.has(NO_MITHRIL):
		lines.append({"text": UiFormat.tr_fmt(&"hud.emg.need_mithril", {"value": _mithril}), "missing": true})
	if reasons.has(NOT_COMMANDER):
		lines.append({"text": tr(&"hud.emg.commander_only"), "missing": true})
	if reasons.has(FORTRESS_FULL):
		lines.append({"text": tr(&"hud.emg.fortress_full"), "missing": true})
	else:
		lines.append({"text": UiFormat.tr_fmt(&"hud.emg.heal", {"pct": roundi(_heal_pct * 100.0)}), "missing": false})
	return lines

func _show_hint() -> void:
	var text := hint_text()
	if text == _hint_shown:
		return
	_hint_shown = text
	for row in _hint_rows.get_children():
		_hint_rows.remove_child(row)
		row.queue_free()
	var lines := hint_lines()
	for i in lines.size():
		var row := HBoxContainer.new()
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_theme_constant_override(&"separation", 8)
		if lines[i].missing:
			row.add_child(_cross())
		var label := Label.new()
		label.theme_type_variation = &"HudLabel"
		label.add_theme_font_size_override(&"font_size", hint_title_size if i == 0 else hint_line_size)
		label.text = lines[i].text
		row.add_child(label)
		_hint_rows.add_child(row)
	_hint.reset_size()

## A thick red X drawn by hand, so it does not depend on the font having the glyph.
func _cross() -> Control:
	var cross := Control.new()
	cross.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cross.custom_minimum_size = Vector2(cross_size, cross_size)
	cross.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	cross.draw.connect(func() -> void:
		var a := cross_width * 0.5
		var b := cross_size - a
		cross.draw_line(Vector2(a, a), Vector2(b, b), spent_color, cross_width, true)
		cross.draw_line(Vector2(b, a), Vector2(a, b), spent_color, cross_width, true))
	return cross

## One entry per charge slot, true for a charge left.
func dot_states() -> Array[bool]:
	var states: Array[bool] = []
	for i in GameConfig.emg_repair_charges_max:
		states.append(i < _charges)
	return states

func _reset() -> void:
	_charges = GameConfig.emg_repair_charges_start
	_cd_end = 0.0
	_cd_total = GameConfig.emergency_repair_cooldown
	_cooling = false
	_mithril = 0
	_commander_mode = false
	_denied.clear()
	_hint_until = 0.0

func _on_pressed() -> void:
	if not missing_reasons().is_empty():
		_refuse()
	# Same path as the key, so the repair side runs its own checks.
	var event := InputEventAction.new()
	event.action = ACTION
	event.pressed = true
	Input.parse_input_event(event)

func _refuse() -> void:
	_hint_until = TimeManager.real_time + hint_hold
	if _shake_tween != null and _shake_tween.is_running():
		return
	shake_count += 1
	_shake_tween = create_tween().set_ignore_time_scale().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	for x: float in [-shake_offset, shake_offset, -shake_offset * 0.5, 0.0]:
		_shake_tween.tween_property(_body, "position:x", x, 0.05)

func _flash() -> void:
	if _glow_tween != null:
		_glow_tween.kill()
	_glow = 1.0
	_glow_tween = create_tween().set_ignore_time_scale()
	_glow_tween.tween_property(self, "_glow", 0.0, glow_time)

## Runs after the frame's signals, so the order of the charge and the Mithril does not matter.
func _settle_spent() -> void:
	if _used and _mithril_lost > 0:
		_show_spent(_mithril_lost)
	_used = false
	_mithril_lost = 0

## A red "-N Mithril" rising from the button and fading out.
func _show_spent(amount: int) -> void:
	spent_count += 1
	var label := Label.new()
	label.theme_type_variation = &"HudLabel"
	label.text = UiFormat.tr_fmt(&"hud.emg.spent", {"value": amount})
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_color_override(&"font_color", spent_color)
	label.add_theme_constant_override(&"outline_size", 4)
	label.z_index = 10
	add_child(label)
	label.position = Vector2((size.x - label.get_combined_minimum_size().x) * 0.5, 0.0)
	var tween := label.create_tween().set_ignore_time_scale().set_parallel()
	tween.tween_property(label, "position:y", -spent_rise, spent_time)
	tween.tween_property(label, "modulate:a", 0.0, spent_time).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tween.chain().tween_callback(label.queue_free)

func _start_cooldown(remaining: float, total: float) -> void:
	_cd_end = TimeManager.game_time + remaining
	_cd_total = maxf(total, remaining)

## Dark fan over the face, shrinking clockwise from the top.
func _draw_fan() -> void:
	var ratio := clampf(cooldown_left() / _cd_total, 0.0, 1.0) if _cd_total > 0.0 else 0.0
	if ratio <= 0.001:
		return
	var center := _fan.size * 0.5
	var radius := minf(_fan.size.x, _fan.size.y) * 0.5
	var points := PackedVector2Array([center])
	var steps := maxi(ceili(48.0 * ratio), 2)
	var start := -PI * 0.5 + TAU * (1.0 - ratio)
	for i in steps + 1:
		points.append(center + Vector2.from_angle(start + TAU * ratio * i / steps) * radius)
	_fan.draw_colored_polygon(points, fan_color)

## Charge dots on an arc under the button, and the flash ring around it.
func _draw_marks() -> void:
	var center := _face.position + _face.size * 0.5
	var radius := _face.size.x * 0.5
	if _glow > 0.0:
		_marks.draw_arc(center, radius, 0.0, TAU, 48, Color(flash_color, _glow), 3.0, true)
	var states := dot_states()
	var spacing := deg_to_rad(dot_spacing_deg)
	# Left to right along the bottom, so spent charges empty from the right.
	var first := PI * 0.5 + spacing * (states.size() - 1) * 0.5
	for i in states.size():
		var at := center + Vector2.from_angle(first - spacing * i) * (radius + 2.0)
		_marks.draw_circle(at, dot_radius + 1.5, dot_outline_color, true, -1.0, true)
		if states[i]:
			_marks.draw_circle(at, dot_radius, dot_color, true, -1.0, true)
		else:
			_marks.draw_arc(at, dot_radius - 0.75, 0.0, TAU, 16, dot_color, 1.5, true)

## A charge going down is a repair that went through.
func _on_state_changed(charges: int, cooldown: float, heal_pct: float) -> void:
	var used := charges < _charges and cooldown > 0.0
	_charges = charges
	_heal_pct = heal_pct
	_denied.erase(NO_CHARGE)
	if cooldown > 0.0:
		_start_cooldown(cooldown, GameConfig.emergency_repair_cooldown)
	if used:
		_denied.clear()
		_used = true
		_settle_spent.call_deferred()

func _on_cooldown_changed(skill_id: StringName, remaining: float, total: float) -> void:
	if skill_id == SKILL_ID:
		_start_cooldown(remaining, total)

func _on_charge_granted(charges: int) -> void:
	_charges = charges
	_denied.erase(NO_CHARGE)
	_flash()
	EventBus.alert_requested.emit(int(Enums.AlertTier.T3), &"alert.emg_charge",
		{"value": charges, "max": GameConfig.emg_repair_charges_max})

## Refusal of the commander's repair. Mode, charges, cooldown, full HP and Pause are already seen here.
func _on_denied(reason: StringName) -> void:
	if reason == EmergencyRepair.REASON_FORTRESS_UNAVAILABLE and not _denied.has(FORTRESS_DOWN):
		_denied.append(FORTRESS_DOWN)
	_refuse()

func _on_repair_denied(reasons: Array) -> void:
	_denied.clear()
	for reason: StringName in reasons:
		# Standing near the Fortress does not unlock the repair yet; the mode line covers it.
		if reason != &"NOT_NEAR_FORTRESS":
			_denied.append(reason)
	_refuse()

func _on_fortress_hp_changed(hp: int, max_hp: int, _delta: int) -> void:
	_hp = hp
	_max_hp = max_hp
	_denied.erase(FORTRESS_FULL)
	_denied.erase(FORTRESS_DOWN)

func _on_mithril_changed(new_mithril: int, change: int) -> void:
	if change < 0:
		_mithril_lost = -change
		_settle_spent.call_deferred()
	_mithril = new_mithril
	if _mithril >= GameConfig.repair_mithril_cost:
		_denied.erase(NO_MITHRIL)

func _on_mode_changed(mode: StringName) -> void:
	_commander_mode = mode == COMMANDER

func _on_pause_changed(paused: bool) -> void:
	_paused = paused
	_denied.erase(PAUSED)
