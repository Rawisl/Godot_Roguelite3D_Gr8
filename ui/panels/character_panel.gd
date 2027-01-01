extends PanelContainer

signal closed
signal weapons_requested

## The theme of the menu's screens, worn by the details of a skill.
const DETAIL_THEME := preload("res://ui/screens/wood_theme_vi.tres")

## The weapon slot wears a white dashed rim that blinks once every few seconds, on PC and phone,
## so the player sees the sword can be swapped from here (on a phone it also sits above the skills).
## Palette `weapon_slot_rim`: colour, line width, dash length (the gaps match it), inset, seconds between blinks,
## how long a blink lasts and how faint it gets.
@export var weapon_rim_color := Color(1, 1, 1)
## The dashed rim while the pointer is on the slot or it is pressed: still dashed, only gold.
@export var weapon_rim_hover_color := Color("#E8C25A")
@export var weapon_rim_width := 2.5
@export var weapon_rim_dash := 9.0
@export var weapon_rim_inset := 3.0
@export var weapon_rim_period := 1.0
@export var weapon_rim_blink := 0.45
@export var weapon_rim_low := 0.15

var _rim: Control
var _detail: SkillDetailPanel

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
	_add_weapon_rim()
	for row: Node in [%SheetSkills, %PassiveRow]:
		for node in row.find_children("*", "Control", true, false):
			var cell := node as SkillCell
			if cell != null:
				cell.enable_details()
				cell.details_requested.connect(_show_details)
	visibility_changed.connect(_close_details_when_hidden)
	visibility_changed.connect(_shut_card_drawer)
	tree_exiting.connect(_close_details)

## The details of the skill in cell, as the run holds it. The run stands still meanwhile: the dialog takes the
## commander's moves and swings away.
func _show_details(cell: SkillCell) -> void:
	# Another pause (a boss walking in) would be drawn out by this one.
	if cell.skill == null or is_instance_valid(_detail) or TimeManager.is_paused:
		return
	# A dialog that is refused after it was made leaves its parts behind.
	if ScreenManager.has_dialog() or ScreenManager.dialogs_held:
		return
	_detail = SkillDetailPanel.new()
	_detail.theme = DETAIL_THEME
	if not ScreenManager.open_dialog(_detail):
		_detail = null
		return
	# However it closes, the run goes on as it leaves the tree.
	_detail.tree_exiting.connect(TimeManager.release_pause.bind(TimeManager.REASON_SKILL_DETAIL))
	TimeManager.request_pause(TimeManager.REASON_SKILL_DETAIL)
	_detail.show_held(cell.skill, cell.tier, _meta_level(cell))

func _meta_level(cell: SkillCell) -> int:
	var runner := get_tree().get_first_node_in_group(&"skill_runner") as SkillRunner
	return runner.meta_level(cell.skill.id) if runner != null else 0

## On a phone the open drawer of the cards lies over the first skill cell.
func _shut_card_drawer() -> void:
	if not PhoneInput.enabled or not is_visible_in_tree():
		return
	var drawer := get_tree().get_first_node_in_group(&"reward_drawer") as RewardTray
	if drawer != null:
		drawer.collapse()

func _close_details_when_hidden() -> void:
	if not is_visible_in_tree():
		_close_details()

func _close_details() -> void:
	if is_instance_valid(_detail) and not _detail.is_queued_for_deletion():
		_detail.close()

func _weapon_first() -> void:
	var slot := %WeaponSlot as Button
	var title := slot.get_parent().get_node(^"WeaponTitle")
	var skills_at := slot.get_parent().get_node(^"ActiveLabel").get_index()
	slot.get_parent().move_child(title, skills_at)
	slot.get_parent().move_child(slot, skills_at + 1)

## A layer over the slot that draws the dashed rim; the slot's own border stays under it.
func _add_weapon_rim() -> void:
	_rim = Control.new()
	_rim.name = "DashedRim"
	_rim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_rim.draw.connect(_draw_weapon_rim)
	var slot := %WeaponSlot as Button
	slot.add_child(_rim)
	# Hovered or pressed, the slot keeps its quiet border (no solid gold line): only the dashes turn gold.
	var quiet := (slot.get_theme_stylebox(&"normal") as StyleBoxFlat).border_color
	for state: StringName in [&"hover", &"pressed", &"hover_pressed"]:
		var box := (slot.get_theme_stylebox(state) as StyleBoxFlat).duplicate() as StyleBoxFlat
		box.border_color = quiet
		slot.add_theme_stylebox_override(state, box)

func _process(_delta: float) -> void:
	if _rim == null or not is_visible_in_tree():
		return
	# Steady most of the time; once per period it dips to faint and back (one blink a second).
	var t := fmod(TimeManager.real_time, weapon_rim_period)
	var dip := 0.0
	if t < weapon_rim_blink:
		dip = sin(t / weapon_rim_blink * PI)
	_rim.modulate.a = lerpf(1.0, weapon_rim_low, dip)
	# Hover and press can change without a signal (a dialog over the slot): the colour is read each frame.
	_rim.queue_redraw()

## Dashes along the four sides, with rounded corners drawn as short arcs.
func _draw_weapon_rim() -> void:
	var r := Rect2(Vector2.ONE * weapon_rim_inset, _rim.size - Vector2.ONE * weapon_rim_inset * 2.0)
	var radius := 10.0
	var slot := %WeaponSlot as Button
	var colour := weapon_rim_hover_color if slot.is_hovered() or slot.button_pressed else weapon_rim_color
	var sides := [
		[r.position + Vector2(radius, 0), Vector2(r.end.x - radius, r.position.y)],
		[Vector2(r.end.x, r.position.y + radius), r.end - Vector2(0, radius)],
		[r.end - Vector2(radius, 0), Vector2(r.position.x + radius, r.end.y)],
		[Vector2(r.position.x, r.end.y - radius), r.position + Vector2(0, radius)],
	]
	for side in sides:
		_rim.draw_dashed_line(side[0], side[1], colour, weapon_rim_width, weapon_rim_dash, true, true)
	var corners := [r.position + Vector2(radius, radius), Vector2(r.end.x - radius, r.position.y + radius),
		r.end - Vector2(radius, radius), Vector2(r.position.x + radius, r.end.y - radius)]
	for i in corners.size():
		var start := PI + i * PI * 0.5
		_rim.draw_arc(corners[i], radius, start, start + PI * 0.5, 8, colour, weapon_rim_width, true)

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
