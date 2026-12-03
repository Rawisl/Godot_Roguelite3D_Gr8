class_name WeaponSlot
extends Button
## The equipped weapon next to the skill slots: its name, its effect and how many of the run's
## weapons are owned. A click asks for the weapon panel in every wave state. The ring with the
## seconds left shows the weapon change cooldown, or else the cooldown of the weapon in hand (Chain
## Lightning). A change refused by the cooldown shakes the slot.
# TODO(kiezroth): with the new HUD slot, draw the durability border from weapon_durability_changed
# (keep the swap cooldown and the shake), the card flying in on weapon_gained, and the weapon wheel on
# weapon_wheel_requested(open, commit): on commit call RunState.equip_weapon(hovered), then close.
# While the wheel is open in the third-person view the cursor has to be shown, and captured again
# when it closes.

signal open_requested

const PREP := &"PREP"
const HIDDEN_STATE := &"REWARD_PICK"

## Every weapon a run can own, base sword first. Its size is the total in "n/6".
@export var weapons: Array[WeaponData] = []

var _owned: Array[StringName] = []
var _equipped: StringName = RunState.BASE_WEAPON
var _state: StringName = PREP
var _cd_end := 0.0
var _cd_total := 0.0
var _swap_end := 0.0
var _swap_total := 0.0
var _shake: Tween

@onready var _placeholder: Control = %Placeholder
@onready var _icon: TextureRect = %Icon
@onready var _sweep: CooldownSweep = %Sweep
@onready var _cooldown: Label = %CooldownLabel
@onready var _name: Label = %NameLabel
@onready var _effect: Label = %EffectLabel
@onready var _count: Label = %CountLabel
@onready var _row: Control = $Row
@onready var _row_x: float = $Row.offset_left

func _ready() -> void:
	focus_mode = Control.FOCUS_NONE
	pressed.connect(_on_pressed)
	if GameState.wave_state != &"":
		_state = GameState.wave_state
	_fit_width()
	_reset()
	EventBus.run_started.connect(_reset)
	EventBus.weapon_equipped.connect(_on_equipped)
	EventBus.weapon_gained.connect(_on_gained)
	EventBus.state_changed.connect(_on_state_changed.unbind(1))
	EventBus.skill_cooldown_changed.connect(_on_cooldown_changed)
	EventBus.weapon_swap_denied.connect(_on_swap_denied.unbind(2))

func _reset() -> void:
	_owned = [RunState.BASE_WEAPON]
	_equipped = RunState.BASE_WEAPON
	_cd_end = 0.0
	_cd_total = 0.0
	_swap_end = 0.0
	_swap_total = 0.0
	_show()

## The slot takes the width of the longest weapon text, once, so a long name never pushes the
## sword or the text and the slot keeps its size when the weapon changes.
func _fit_width() -> void:
	var widest := 0.0
	for data in weapons:
		if data == null:
			continue
		_name.text = tr(data.name_key)
		_effect.text = tr(StringName("weapon.effect." + str(data.effect_id)))
		_count.text = UiFormat.tr_fmt(&"hud.weapon.count", {"value": weapons.size(), "max": weapons.size()})
		widest = maxf(widest, _row.get_combined_minimum_size().x)
	custom_minimum_size.x = maxf(custom_minimum_size.x, widest + _row.offset_left - _row.offset_right)

func _process(_delta: float) -> void:
	var left := maxf(_swap_end - TimeManager.game_time, 0.0)
	var total := _swap_total
	if left <= 0.0 and _equipped == &"chain_lightning":
		left = maxf(_cd_end - TimeManager.game_time, 0.0)
		total = _cd_total
	_sweep.ratio = left / total if total > 0.0 else 0.0
	_sweep.visible = left > 0.0
	_cooldown.visible = left > 0.0
	_cooldown.text = str(ceili(left))

func _show() -> void:
	visible = _state != HIDDEN_STATE
	var data := _find(_equipped)
	_name.text = tr(data.name_key) if data != null else ""
	_effect.text = tr(StringName("weapon.effect." + str(data.effect_id))) if data != null else ""
	_count.text = UiFormat.tr_fmt(&"hud.weapon.count", {"value": _owned.size(), "max": weapons.size()})
	_icon.texture = data.icon if data != null else null
	_icon.visible = _icon.texture != null
	# The drawn sword keeps the spot until the weapon has its own icon.
	_placeholder.visible = not _icon.visible
	tooltip_text = tr(&"hud.weapon.change_tip")

func _on_pressed() -> void:
	open_requested.emit()

func _on_equipped(weapon_id: StringName) -> void:
	_equipped = weapon_id
	if not _owned.has(weapon_id):
		_owned.append(weapon_id)
	_show()

func _on_gained(weapon_id: StringName) -> void:
	if _owned.has(weapon_id):
		return
	_owned.append(weapon_id)
	_show()
	var data := _find(weapon_id)
	if data != null:
		EventBus.alert_requested.emit(int(Enums.AlertTier.T2), &"alert.weapon_gained", {"name": tr(data.name_key)})

func _on_state_changed(new_state: StringName) -> void:
	_state = new_state
	_show()

func _on_cooldown_changed(skill_id: StringName, remaining: float, total: float) -> void:
	if skill_id == RunState.SWAP_COOLDOWN_ID:
		_swap_end = TimeManager.game_time + remaining
		_swap_total = maxf(total, remaining)
	elif skill_id == &"chain_lightning":
		_cd_end = TimeManager.game_time + remaining
		_cd_total = maxf(total, remaining)

func _on_swap_denied() -> void:
	if _shake != null:
		_shake.kill()
	_row.position.x = _row_x
	_shake = create_tween()
	for offset in [6.0, -6.0, 4.0, 0.0]:
		_shake.tween_property(_row, "position:x", _row_x + offset, 0.05)

func _find(id: StringName) -> WeaponData:
	for data in weapons:
		if data != null and data.id == id:
			return data
	return null
