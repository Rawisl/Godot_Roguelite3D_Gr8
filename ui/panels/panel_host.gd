class_name PanelHost
extends Control
## Shows one panel at a time. Build, Tower and heal station panels open from a click in Commander
## mode, in PREP or combat, and close when the player switches to Frontline or enters the Hazard
## Trial. In Frontline the slot key opens them in the top-down view (the third-person view uses the slot wheel). While paused they stay open, read only.

## A tower built from this data opens the heal station panel instead of the Tower panel.
@export var heal_station_data: TowerData = preload("res://data/towers/heal_station.tres")

@onready var _build_panel: BuildPanel = %BuildPanel
@onready var _tower_panel: TowerPanel = %TowerPanel
@onready var _selection: SelectionController = %SelectionController
@onready var _ring: RangeRing = %RangeRing
@onready var _fortress_panel: FortressPanel = %FortressPanel
@onready var _heal_panel: HealStationPanel = %HealStationPanel
@onready var _weapon_panel: WeaponPanel = %WeaponPanel
@onready var _character: PanelContainer = %CharacterPanel

var _slide: Tween
var _mode: StringName = &"FRONTLINE"

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_panel.visible = false
	_tower_panel.visible = false
	_build_panel.closed.connect(close_all)
	_build_panel.preview_requested.connect(_on_preview_requested)
	_build_panel.preview_cleared.connect(_ring.hide_ring)
	_tower_panel.closed.connect(close_all)
	_heal_panel.visible = false
	_heal_panel.closed.connect(close_all)
	_selection.selection_cleared.connect(close_all)
	_fortress_panel.visible = false
	_fortress_panel.closed.connect(close_all)
	_weapon_panel.hide()
	_weapon_panel.closed.connect(_return_to_character)
	_weapon_panel.tree_exiting.connect(_release_weapon_pause)
	_character.weapons_requested.connect(_show_weapons)
	_character.closed.connect(close_all)
	%CommanderStatus.details_requested.connect(_toggle_character)
	for panel in [_character, _build_panel, _tower_panel, _heal_panel, _fortress_panel]:
		panel.visibility_changed.connect(_on_drawer_visibility.bind(panel))
	EventBus.run_started.connect(close_all)
	_selection.fortress_selected.connect(_show_fortress)
	EventBus.slot_selected.connect(_on_slot_selected)
	EventBus.tower_selected.connect(_on_tower_selected)
	EventBus.tower_built.connect(_on_tower_built)
	EventBus.tower_upgraded.connect(_on_tower_upgraded)
	EventBus.tower_sold.connect(_on_tower_sold)
	EventBus.tower_destroyed.connect(_on_tower_destroyed)
	EventBus.hazard_trial_entered.connect(close_all.unbind(2))
	EventBus.commander_mode_changed.connect(_on_mode_changed)
	EventBus.town_state_changed.connect(_on_town_state_changed)
	# A fall closes whatever is open, which also gives back the weapon pick pause.
	EventBus.commander_died.connect(close_all)
	EventBus.next_wave_requested.connect(close_all)

## Runs before GameState in the tree order, so Esc closes the panel before opening Pause.
## While the pause menu is open, Esc belongs to it.
func _unhandled_input(event: InputEvent) -> void:
	if TimeManager.has_pause_reason(TimeManager.REASON_USER):
		return
	if event.is_action_pressed(&"character_status") and _toggle_character():
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed(&"pause") and _any_open():
		close_all()
		get_viewport().set_input_as_handled()

func _input(event: InputEvent) -> void:
	if not _weapon_panel.visible or ScreenManager.has_dialog() or TimeManager.has_pause_reason(TimeManager.REASON_USER):
		return
	if event.is_action_pressed(&"pause") or event.is_action_pressed(&"ui_cancel"):
		_return_to_character()
		get_viewport().set_input_as_handled()
	elif event is InputEventKey or event is InputEventJoypadButton or event is InputEventJoypadMotion:
		if event.is_action(&"ui_accept"):
			return
		_weapon_panel.navigate(event)
		get_viewport().set_input_as_handled()

func _return_to_character() -> void:
	_hide_panels()
	_character.show()

func _release_weapon_pause() -> void:
	if _weapon_panel.visible:
		TimeManager.release_pause(TimeManager.REASON_WEAPON_PICK)

func _toggle_character() -> bool:
	if not is_visible_in_tree() or ScreenManager.has_dialog() or TimeManager.has_pause_reason(TimeManager.REASON_USER):
		return false
	if GameState.wave_state not in [&"PREP", &"COMBAT", &"BOSS_COMBAT", &"HAZARD_TRIAL"]:
		return false
	var commander := get_tree().get_first_node_in_group(&"commander")
	if commander != null and commander.get(&"is_dead") == true:
		return false
	var opening := not (_character.visible or _weapon_panel.visible)
	close_all()
	_character.visible = opening
	return true

func close_all() -> void:
	_hide_panels()
	_selection.clear_selection()

## Closes the panels of a slot, a tower or the Fortress; the Character panel stays.
func close_slot_panels() -> void:
	if _build_panel.visible or _tower_panel.visible or _heal_panel.visible or _fortress_panel.visible:
		close_all()

func _hide_panels() -> void:
	_character.hide()
	_build_panel.visible = false
	_tower_panel.visible = false
	_heal_panel.visible = false
	_fortress_panel.visible = false
	if _weapon_panel.visible:
		_weapon_panel.hide()
		%WeaponOverlay.hide()
		TimeManager.release_pause(TimeManager.REASON_WEAPON_PICK)
	_ring.hide_ring()

func _any_open() -> bool:
	return _character.visible or _build_panel.visible or _tower_panel.visible or _heal_panel.visible or _fortress_panel.visible or _weapon_panel.visible

func _show_build(slot_id: StringName) -> void:
	_hide_panels()
	_build_panel.visible = true
	_build_panel.open(slot_id)

func _show_tower(slot_id: StringName) -> void:
	_hide_panels()
	_tower_panel.visible = true
	_tower_panel.open(slot_id)
	_show_tower_ring(slot_id)

func _show_tower_ring(slot_id: StringName) -> void:
	var service := _service()
	if service == null:
		return
	var info := service.get_tower_info(slot_id)
	if info.is_empty() or info.range <= 0.0:
		_ring.hide_ring()
		return
	var tower_data := info.data as TowerData
	_ring.show_at(service.get_slot_position(slot_id), info.range, false, null, tower_data.min_range if tower_data != null else 0.0)

## Only selections made by SelectionController (a click, or the slot key) open the Build panel.
func _on_slot_selected(slot_id: StringName) -> void:
	if _selection.selected_slot != slot_id:
		return
	if _build_panel.visible and _build_panel.slot_id == slot_id:
		close_all()
		return
	_show_build(slot_id)

func _on_tower_selected(slot_id: StringName) -> void:
	if _tower_or_heal_open(slot_id):
		close_all()
		return
	_show_selected_tower(slot_id)

## The panel stays open after a transaction: building switches to the new tower.
func _on_tower_built(slot_id: StringName, _type: StringName) -> void:
	if _build_panel.visible and slot_id == _build_panel.slot_id:
		_show_selected_tower(slot_id)

func _on_tower_upgraded(slot_id: StringName, _type: StringName, _level: int) -> void:
	if _tower_panel.visible and slot_id == _tower_panel.slot_id:
		_show_tower_ring(slot_id)

## Selling switches back to the Build panel of the now empty slot.
func _on_tower_sold(slot_id: StringName) -> void:
	if _tower_or_heal_open(slot_id):
		_show_build(slot_id)

func _on_tower_destroyed(slot_id: StringName) -> void:
	if _tower_or_heal_open(slot_id):
		close_all()

func _tower_or_heal_open(slot_id: StringName) -> bool:
	return (_tower_panel.visible and slot_id == _tower_panel.slot_id) \
			or (_heal_panel.visible and slot_id == _heal_panel.slot_id)

## Frontline has no remote panels: on switching, Build and Tower close and the Fortress panel stays.
func _on_mode_changed(mode: StringName) -> void:
	_mode = mode
	if mode != &"COMMANDER" and (_build_panel.visible or _tower_panel.visible or _heal_panel.visible):
		close_all()

## Leaving the overview of the fortress quarter takes the remote panels with it.
func _on_town_state_changed(_inside: bool, overview: bool) -> void:
	if not overview and (_build_panel.visible or _tower_panel.visible or _heal_panel.visible):
		close_all()

func _on_preview_requested(slot_id: StringName, type: StringName, radius: float, blocked: bool, min_radius: float) -> void:
	var service := _service()
	if service == null:
		_ring.hide_ring()
		return
	# Barricade and heal station have no attack range: the ring stays hidden but the ghost still shows.
	var tower_scene := service.tower_scenes.get(type) as PackedScene
	_ring.show_at(service.get_slot_position(slot_id), radius, blocked, tower_scene, min_radius)

func _service() -> BuildService:
	return get_tree().get_first_node_in_group(&"build_service") as BuildService

func _show_fortress() -> void:
	if _fortress_panel.visible:
		close_all()
		return
	_hide_panels()
	_fortress_panel.visible = true
	_fortress_panel.open()

## Heal stations get their own panel; every other tower gets the Tower panel.
func _show_selected_tower(slot_id: StringName) -> void:
	if _is_heal_station(slot_id):
		_show_heal_station(slot_id)
	else:
		_show_tower(slot_id)

func _is_heal_station(slot_id: StringName) -> bool:
	var service := _service()
	if service == null:
		return false
	var info := service.get_tower_info(slot_id)
	return not info.is_empty() and (info.data as TowerData).id == heal_station_data.id

func _show_heal_station(slot_id: StringName) -> void:
	_hide_panels()
	_heal_panel.visible = true
	_heal_panel.open(slot_id)
	var service := _service()
	if service != null:
		_ring.show_at(service.get_slot_position(slot_id), _heal_panel.get_heal_range())

## Opened from the weapon slot. Clearing the selection first closes a tower or slot panel.
func _show_weapons() -> void:
	if _weapon_panel.visible:
		return
	_selection.clear_selection()
	_hide_panels()
	%WeaponOverlay.show()
	TimeManager.request_pause(TimeManager.REASON_WEAPON_PICK)
	_weapon_panel.visible = true
	_weapon_panel.open()

func _on_drawer_visibility(panel: Control) -> void:
	if not is_inside_tree():
		return
	if not panel.visible:
		return
	if _slide:
		_slide.kill()
	var motion: Control = %DrawerMotion
	motion.position.x = maxf(panel.size.x, panel.get_combined_minimum_size().x) + 80.0
	_slide = create_tween().set_ignore_time_scale().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_slide.tween_property(motion, "position:x", 0.0, 0.22)
