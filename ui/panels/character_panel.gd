extends PanelContainer

signal closed
signal weapons_requested

## On a phone the weapon slot sits above the skills with a bright rim, so the player sees the sword
## can be swapped from here.
@export var phone_weapon_rim := Color(1, 1, 1)
@export var phone_weapon_rim_width := 3

func _ready() -> void:
	%Title.text = tr(&"hud.commander")
	%TitleIcon.texture = preload("res://art/icons/frontline_mode_icon.png")

	%CloseButton.focus_mode = Control.FOCUS_NONE
	%CloseButton.pressed.connect(closed.emit)
	%WeaponSlot.open_requested.connect(weapons_requested.emit)
	EventBus.commander_hp_changed.connect(_on_hp_changed)
	EventBus.xp_changed.connect(_on_xp_changed)
	if PhoneInput.enabled:
		_weapon_first()

func _weapon_first() -> void:
	var slot := %WeaponSlot as Button
	var title := slot.get_parent().get_node(^"WeaponTitle")
	var skills_at := slot.get_parent().get_node(^"ActiveLabel").get_index()
	slot.get_parent().move_child(title, skills_at)
	slot.get_parent().move_child(slot, skills_at + 1)
	for state: StringName in [&"normal", &"disabled"]:
		var rim := (slot.get_theme_stylebox(state) as StyleBoxFlat).duplicate() as StyleBoxFlat
		rim.border_color = phone_weapon_rim
		rim.set_border_width_all(phone_weapon_rim_width)
		slot.add_theme_stylebox_override(state, rim)

func _on_hp_changed(hp: int, maximum: int) -> void:
	%Health.text = UiFormat.tr_fmt(&"hud.ratio", {"value": hp, "max": maximum})
	%HealthBar.max_value = maximum
	%HealthBar.value = hp

func _on_xp_changed(xp: float, level: int, to_next: float, _pending: int) -> void:
	%Level.text = tr(&"character.recruit") if level == 0 else UiFormat.tr_fmt(&"hud.xp.level", {"level": level})
	if level > 0 and to_next <= 0.0:
		%Experience.text = tr(&"hud.xp.max")
		%ExperienceBar.max_value = 1.0
		%ExperienceBar.value = 1.0
		return
	%Experience.text = UiFormat.tr_fmt(&"hud.ratio", {"value": floori(xp), "max": ceili(to_next)})
	%ExperienceBar.max_value = to_next
	%ExperienceBar.value = xp
