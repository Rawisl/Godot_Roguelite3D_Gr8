class_name SelectionController
extends Node
## Picks towers and slots with a ray on the click layer only, so walls and faded
## meshes never block a click. GUI controls get the mouse first because picking
## runs in _unhandled_input. Also reports what is under the mouse for hover feedback.
## Nothing is picked or hovered while the CameraRig holds the cursor captured (third-person
## view), because the mouse position is then the middle of the screen; hold the free-cursor key
## (Alt) to click a slot.

signal selection_cleared
signal fortress_selected
signal hovered_changed(node: Node)

const CLICK_LAYER := 1 << 6
const ENEMY_LAYER := 1 << 2
const RAY_LENGTH := 300.0
const MAX_HITS := 4
const FORTRESS_ID := &"FORTRESS"

var selected_slot: StringName = &""
var hovered: Node = null

var _mode: StringName = &"FRONTLINE"
## The arena overview used from inside the fortress quarter: it selects as Commander mode does.
var _town_overview := false
var _rings_visible := false
## The player's own switch for the slot rings (action slot_highlight_toggle, G). Off at
## the start of every run.
var rings_toggled := false
## Slots lit in Frontline because the commander stands within slot_wheel_range of them.
var _near_slots: Array[Slot] = []
var _hovered_slot: Slot = null
var _selected_ring: Slot = null

func _ready() -> void:
	# Building is allowed while paused in PREP.
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group(&"selection_controller")
	hovered_changed.connect(_on_hovered_changed)
	EventBus.state_changed.connect(_on_state_changed.unbind(1))
	EventBus.commander_mode_changed.connect(_on_mode_changed)
	EventBus.town_state_changed.connect(_on_town_state_changed)
	EventBus.run_started.connect(_on_run_started)
	EventBus.slot_selected.connect(_sync_rings.unbind(1))
	EventBus.tutorial_completed.connect(_sync_rings)
	selection_cleared.connect(_sync_rings)
	_sync_rings.call_deferred()

## Hover follows the same order as clicks: tower, then slot, then enemy.
func _process(_delta: float) -> void:
	var node: Node = null
	if not _is_cursor_locked() and not _is_mouse_over_ui():
		node = pick_under_mouse()
		if node == null:
			node = _pick_enemy()
	if node != hovered:
		hovered = node
		hovered_changed.emit(node)
	_update_near_slots()

func _unhandled_input(event: InputEvent) -> void:
	if _is_cursor_locked():
		return
	if PhoneInput.enabled and event is InputEventScreenTouch and event.pressed and not TimeManager.is_paused and not ScreenManager.has_dialog() and GameState.wave_state != &"HAZARD_TRIAL":
		var target := _pick_at(event.position)
		var slot := target as Slot
		if target is Tower:
			slot = _slot_of(target)
		var wheel := get_tree().get_first_node_in_group(&"slot_wheel") as SlotWheel
		if slot != null and (_can_select() or (wheel != null and wheel.nearest_slot() == slot)):
			if _can_select():
				open_slot_panel(slot)
			else:
				wheel.press_key()
			get_viewport().set_input_as_handled()
			return
	if PhoneInput.enabled and event is InputEventMouseButton and event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if event.is_action_pressed(&"slot_highlight_toggle"):
		toggle_rings()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed(&"select") and _can_select():
		var node := pick_under_mouse()
		_select(node)
		if node != null:
			get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"cancel") and selected_slot != &"":
		clear_selection()
		get_viewport().set_input_as_handled()

## True while the camera rig keeps the mouse captured, so the pointer is not under the player's hand.
func _is_cursor_locked() -> bool:
	var rig := get_tree().get_first_node_in_group(&"camera_rig") as CameraRig
	return rig != null and rig.is_cursor_captured()

func pick_under_mouse() -> Node:
	return _pick_at(get_viewport().get_mouse_position())

func _pick_at(mouse: Vector2) -> Node:
	var viewport := get_viewport()
	var cam := viewport.get_camera_3d()
	if cam == null:
		return null
	var from := cam.project_ray_origin(mouse)
	var query := PhysicsRayQueryParameters3D.create(
		from, from + cam.project_ray_normal(mouse) * RAY_LENGTH, CLICK_LAYER)
	query.collide_with_areas = true
	query.collide_with_bodies = false
	var space := cam.get_world_3d().direct_space_state
	var exclude: Array[RID] = []
	var best: Node = null
	var best_rank := 99
	for i in MAX_HITS:
		query.exclude = exclude
		var hit := space.intersect_ray(query)
		if hit.is_empty():
			break
		exclude.append(hit.rid)
		var owner_node := (hit.collider as Node).get_parent()
		var rank := _rank(owner_node)
		if rank < best_rank:
			best = owner_node
			best_rank = rank
	return best

func clear_selection() -> void:
	_set_selected_ring(null)
	if selected_slot == &"":
		return
	selected_slot = &""
	selection_cleared.emit()

func _pick_enemy() -> Enemy:
	var viewport := get_viewport()
	var cam := viewport.get_camera_3d()
	if cam == null:
		return null
	var mouse := viewport.get_mouse_position()
	var from := cam.project_ray_origin(mouse)
	var query := PhysicsRayQueryParameters3D.create(
		from, from + cam.project_ray_normal(mouse) * RAY_LENGTH, ENEMY_LAYER)
	var hit := cam.get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return null
	var enemy := hit.collider as Enemy
	return enemy if enemy != null and not enemy.is_dead else null

func _is_mouse_over_ui() -> bool:
	return get_viewport().gui_get_hovered_control() != null

func _select(node: Node) -> void:
	if node is Tower:
		_select_tower(_slot_of(node))
	elif node is Slot:
		_select_slot(node as Slot)
	elif node is Fortress:
		select_fortress()
	else:
		clear_selection()

## Also used by the HUD Mithril button, so both open the Fortress panel the same way. Not from
## inside the Hazard Trial.
func select_fortress() -> void:
	if GameState.wave_state == &"HAZARD_TRIAL":
		return
	selected_slot = FORTRESS_ID
	_set_selected_ring(null)
	fortress_selected.emit()

func _select_slot(slot: Slot) -> void:
	if slot.state == Enums.SlotState.OCCUPIED:
		_select_tower(slot)
	elif _can_operate():
		selected_slot = slot.slot_id
		_set_selected_ring(slot)
		EventBus.slot_selected.emit(slot.slot_id)

func _select_tower(slot: Slot) -> void:
	if slot == null:
		return
	selected_slot = slot.slot_id
	_set_selected_ring(null)
	EventBus.tower_selected.emit(slot.slot_id)

## Frontline: opens the dock panel of a slot the slot key picked, as a click does in Commander mode.
func open_slot_panel(slot: Slot) -> void:
	if GameState.wave_state != &"HAZARD_TRIAL":
		_select_slot(slot)

## One golden ring at a time: the empty slot picked for building.
func _set_selected_ring(slot: Slot) -> void:
	if is_instance_valid(_selected_ring):
		_selected_ring.set_selected(false)
	_selected_ring = slot
	if slot != null:
		slot.set_selected(true)

## Slot rings glow white under the mouse; uses the hover pick above, only while rings show.
func _on_hovered_changed(_node: Node) -> void:
	_update_slot_hover()

func _update_slot_hover() -> void:
	var slot := hovered as Slot if is_instance_valid(hovered) else null
	if not _rings_visible or (slot != null and not slot.is_free()):
		slot = null
	if slot == _hovered_slot:
		return
	if is_instance_valid(_hovered_slot):
		_hovered_slot.set_hovered(false)
	_hovered_slot = slot
	if slot != null:
		slot.set_hovered(true)

func _rank(node: Node) -> int:
	if node is Tower:
		return 0
	# An empty slot counts while the rings show or in Commander mode; otherwise the
	# Fortress roof under it stays clickable.
	if node is Slot:
		return 2 if _rings_visible or _is_remote_view() or not (node as Slot).is_free() else 99
	# Wall slots sit on the Fortress roof, so the Fortress loses to any slot that counts.
	if node is Fortress:
		return 3
	return 99

func _slot_of(node: Node) -> Slot:
	var p := node.get_parent()
	while p != null and not (p is Slot):
		p = p.get_parent()
	return p as Slot

## Left click is the attack in Frontline, which uses the slot wheel, so only Commander mode
## selects by click, in PREP or combat. Nothing is picked from inside the Hazard Trial.
func _can_select() -> bool:
	return _is_remote_view() and GameState.wave_state != &"HAZARD_TRIAL"

func _is_prep() -> bool:
	var service := _service()
	return service != null and service.is_prep()

## Building actions are allowed now (any wave phase, not paused, not in the Hazard Trial).
func _can_operate() -> bool:
	var service := _service()
	return service != null and service.can_operate()

func _service() -> BuildService:
	return get_tree().get_first_node_in_group(&"build_service") as BuildService

## G switches the rings on and off for the rest of the run.
func toggle_rings() -> void:
	rings_toggled = not rings_toggled
	_sync_rings()

func _set_rings_visible(v: bool) -> void:
	_rings_visible = v
	get_tree().call_group(&"slot", &"set_buildable_visible", v)
	_update_slot_hover()

## The rings show while the player switched them on, while a slot is picked for building (the
## Build panel is open) and while the tutorial waits for the starter towers.
func _sync_rings() -> void:
	var service := _service()
	var tutorial := service != null and service.is_tutorial_pending()
	var building := selected_slot != &"" and selected_slot != FORTRESS_ID
	_set_rings_visible(rings_toggled or building or tutorial)

func _on_state_changed(_new_state: StringName) -> void:
	_sync_rings()

func _on_run_started() -> void:
	rings_toggled = false
	_sync_rings()

## In Frontline the slots within slot_wheel_range of the commander stay lit even with
## the rings switched off, to show which slots the wheel can open.
func _update_near_slots() -> void:
	var near: Array[Slot] = []
	var commander := get_tree().get_first_node_in_group(&"commander") as Node3D
	if _mode != &"COMMANDER" and commander != null and _can_operate() \
			and not (commander.has_method(&"is_in_town") and commander.is_in_town()):
		var reach := GameConfig.slot_wheel_range
		for node in get_tree().get_nodes_in_group(&"slot"):
			var slot := node as Slot
			if slot == null or not slot.is_visible_in_tree():
				continue
			var d := slot.global_position - commander.global_position
			d.y = 0.0
			if d.length_squared() <= reach * reach:
				near.append(slot)
	if near == _near_slots:
		return
	for slot in _near_slots:
		if is_instance_valid(slot) and not near.has(slot):
			slot.set_ring_near(false)
	for slot in near:
		slot.set_ring_near(true)
	_near_slots = near

## Commander mode, or the overview opened from inside the fortress quarter.
func _is_remote_view() -> bool:
	return _mode == &"COMMANDER" or _town_overview

func _on_town_state_changed(_inside: bool, overview: bool) -> void:
	_town_overview = overview

func _on_mode_changed(mode: StringName) -> void:
	_mode = mode
