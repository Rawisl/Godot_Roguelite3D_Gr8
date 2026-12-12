class_name SelectionController
extends Node
## Picks a free WALL slot with a ray on the click layer only, so walls and faded meshes never block
## a click. It only happens while the opening PREP window is open and a free placement is left: then
## a left click on such a slot replaces the attack and opens the Build panel; anywhere else it is
## still the attack. GUI controls get the mouse first because picking runs in _unhandled_input.
## Nothing is picked or hovered while the CameraRig holds the cursor captured (third-person
## view); hold the free-cursor key (Alt) to click a slot. The orthographic view always shows it.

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

var _rings_visible := false
## The player's own switch for the slot rings (action slot_highlight_toggle, G). The rings show by
## default while a tower can be placed; this hides them. Reset at the start of every run.
var rings_hidden := false
var _hovered_slot: Slot = null
var _selected_ring: Slot = null

func _ready() -> void:
	# Building is allowed while paused in PREP.
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group(&"selection_controller")
	hovered_changed.connect(_on_hovered_changed)
	EventBus.state_changed.connect(_on_state_changed.unbind(1))
	EventBus.run_started.connect(_on_run_started)
	EventBus.slot_selected.connect(_sync_rings.unbind(1))
	EventBus.tower_placements_changed.connect(_on_placements_changed.unbind(1))
	selection_cleared.connect(_sync_rings)
	_sync_rings.call_deferred()

## Hover follows the same order as clicks: tower, then slot, then enemy.
func _process(_delta: float) -> void:
	# A finger has no hover; a tap is picked in _unhandled_input, so the per-frame rays are skipped.
	if PhoneInput.enabled:
		return
	var node: Node = null
	if not _is_cursor_locked() and not _is_mouse_over_ui():
		node = pick_under_mouse()
		if node == null:
			node = _pick_enemy()
	if node != hovered:
		hovered = node
		hovered_changed.emit(node)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"slot_highlight_toggle"):
		toggle_rings()
		get_viewport().set_input_as_handled()
		return
	if _is_cursor_locked():
		return
	# A phone tap picks at the finger, and the mouse event Godot emulates from it is dropped.
	if PhoneInput.enabled and event is InputEventScreenTouch and event.pressed and _can_select() 			and not ScreenManager.has_dialog():
		var tapped := _pick_at(event.position)
		if tapped is Slot:
			_select_slot(tapped as Slot)
			get_viewport().set_input_as_handled()
			return
	if PhoneInput.enabled and event is InputEventMouseButton and event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if event.is_action_pressed(&"select") and _can_select():
		var node := pick_under_mouse()
		if node is Slot:
			_select_slot(node as Slot)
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
	var cam := get_viewport().get_camera_3d()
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

func _select_slot(slot: Slot) -> void:
	if not slot.is_free() or not _can_place():
		return
	selected_slot = slot.slot_id
	_set_selected_ring(slot)
	EventBus.slot_selected.emit(slot.slot_id)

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

## Only a free WALL slot is picked, and only while a tower can be placed. A tower, the Fortress or
## a ruined slot never takes the click, so it stays the attack.
func _rank(node: Node) -> int:
	if node is Slot and (node as Slot).is_free() and _can_place() and _service().is_slot_open((node as Slot).slot_id):
		return 2
	return 99

## Left click is the attack in Frontline, so nothing is picked by click until the build window
## (opening PREP, a free placement left) takes it over. Nothing is picked inside the Hazard Trial.
func _can_select() -> bool:
	return _can_place()

func _can_place() -> bool:
	var service := _service()
	return service != null and service.can_place_now()

func _service() -> BuildService:
	return get_tree().get_first_node_in_group(&"build_service") as BuildService

## G hides or shows the slot rings while a tower can still be placed.
func toggle_rings() -> void:
	rings_hidden = not rings_hidden
	_sync_rings()

func _set_rings_visible(v: bool) -> void:
	_rings_visible = v
	var service := _service()
	for slot: Slot in get_tree().get_nodes_in_group(&"slot"):
		slot.set_buildable_visible(v and (service == null or service.is_slot_open(slot.slot_id)))
	_update_slot_hover()

## The rings show while a tower can be placed (the opening PREP window with a turn left) unless
## the player hid them with G; they go away for good when wave 1 starts.
func _sync_rings() -> void:
	var service := _service()
	var open := service != null and service.is_placement_window_open() and service.get_placements_left() > 0
	_set_rings_visible(open and not rings_hidden)

func _on_state_changed(_new_state: StringName) -> void:
	_sync_rings()

func _on_placements_changed() -> void:
	# The window closing (wave 1 starts) or the last turn spent drops the panel and the rings.
	var service := _service()
	if selected_slot != &"" and selected_slot != FORTRESS_ID 			and (service == null or service.get_placements_left() <= 0):
		clear_selection()
	_sync_rings()

func _on_run_started() -> void:
	rings_hidden = false
	_sync_rings.call_deferred()
