class_name TownStallPrompt
extends Control
## The fortress quarter's stalls. Inside the quarter a beacon floats on the roof of every stall
## that is not open, and while neither building is on screen an arrow points at the market. In reach
## of one, its building gets a white outline and its key hint is written on the ground in front of it.
## The key asks for the stall's panel. A phone has no button for it: a gold ring keeps growing and
## shrinking round the stall in reach, and a tap on the stall opens it.

const ACTION := &"interact"
const NAME_KEYS := {
	TownArea.STALL_SHOP: &"hud.stall.shop",
	TownArea.STALL_SMITHY: &"hud.stall.smithy",
}
const STALLS: Array[StringName] = [TownArea.STALL_SHOP, TownArea.STALL_SMITHY]

## Beacon height over the roof spot of each stall's building.
@export var beacon_height := 0.5

var _stall: StringName = TownArea.STALL_NONE
var _text := TownMarkers.make_ground_text()
var _ring := TownMarkers.make_tap_ring()
var _beacons: Dictionary[StringName, MeshInstance3D] = {}
## Each stall's building and the roof spot its beacon sits on, found once.
var _buildings: Dictionary[StringName, MeshInstance3D] = {}
var _roofs: Dictionary[StringName, Vector3] = {}
@onready var _arrow: TownArrow = %Arrow


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for id in STALLS:
		_beacons[id] = TownMarkers.make_beacon()


func _exit_tree() -> void:
	for marker: Node3D in [_text, _ring] + _beacons.values():
		if is_instance_valid(marker):
			marker.queue_free()
	for building: MeshInstance3D in _buildings.values():
		if is_instance_valid(building):
			building.material_overlay = null


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(ACTION) and not event.is_echo() and _text.visible:
		get_viewport().set_input_as_handled()
		_open()
	elif PhoneInput.enabled and event is InputEventScreenTouch and event.pressed and _ring.visible \
			and tap_rect().has_point(event.position):
		get_viewport().set_input_as_handled()
		_open()


func _process(delta: float) -> void:
	_text.visible = false
	_ring.visible = false
	for beacon: MeshInstance3D in _beacons.values():
		beacon.visible = false
	_stall = stall_in_reach(get_tree())
	var near := _stall if not TownStallPanel.is_any_open(get_tree()) else TownArea.STALL_NONE
	for id: StringName in _buildings:
		TownMarkers.set_outline(_buildings[id], id == near and is_visible_in_tree(), delta)
	var area := TownArea.find(get_tree())
	var camera := get_viewport().get_camera_3d()
	if camera == null or not is_visible_in_tree() or not _usable_inside(get_tree()):
		return
	if not TownMarkers.park(_text, area) or not TownMarkers.park(_ring, area):
		return
	if TownStallPanel.is_any_open(get_tree()):
		return
	for i in STALLS.size():
		var id := STALLS[i]
		var point := area.get_stall_point(id)
		if point == null or not TownMarkers.park(_beacons[id], area):
			continue
		if not _buildings.has(id):
			_buildings[id] = TownMarkers.building_at(point.global_position, get_tree())
			TownMarkers.add_outline(_buildings[id])
			var toward := camera.global_basis.z.slide(Vector3.UP).normalized()
			_roofs[id] = TownMarkers.roof_over(_buildings[id], point.global_position, toward)
		if id == _stall:
			_text.text = UiFormat.tr_fmt(&"phone.interact.tap_stall", {"name": tr(NAME_KEYS[id])}) \
					if PhoneInput.enabled else TownMarkers.interact_text(ACTION, tr(NAME_KEYS[id]), &"")
			# Written facing out of the stall, the way the commander walks up to it, and kept so
			# when it steps round right next to the building.
			var front := point.global_position - _middle(id, point.global_position)
			TownMarkers.place_text(_text, front, point.global_position, camera, delta)
			_text.visible = true
			if PhoneInput.enabled:
				TownMarkers.place_tap_ring(_ring, _buildings[id], point.global_position)
				_ring.visible = true
		else:
			_beacons[id].visible = true
			TownMarkers.place_beacon(_beacons[id], _roofs[id], beacon_height, 1.7 * (i + 1))
	_lead_to_market(area, camera, delta)


## True while a stall can be opened: the key, or a tap on the stall on a phone, works now.
func can_interact() -> bool:
	return _text.visible


## Where a tap opens the stall in reach, in viewport pixels; empty while none can be tapped.
func tap_rect() -> Rect2:
	var camera := get_viewport().get_camera_3d()
	if not _ring.visible or camera == null or not _buildings.has(_stall):
		return Rect2()
	return TownMarkers.tap_rect(camera, _buildings[_stall], _ring)


## While neither stall's building is on screen, an arrow points at the market between them.
func _lead_to_market(area: TownArea, camera: Camera3D, delta: float) -> void:
	if _stall != TownArea.STALL_NONE:
		return
	var market := Vector3.ZERO
	for id in STALLS:
		var point := area.get_stall_point(id)
		if point == null:
			return
		if TownMarkers.on_screen(camera, _middle(id, point.global_position)):
			return
		market += point.global_position / STALLS.size()
	var feet := (get_tree().get_first_node_in_group(&"commander") as Node3D).global_position
	_arrow.point_at(feet, market, camera, delta)


## Where the arrow to the market is on screen this frame, empty while it is hidden.
func arrow_rect() -> Rect2:
	return _arrow.shown_rect()


## Halfway between a stall's spot and the roof its beacon sits on: the front of the building.
## INF when the stall has no spot or its building was not found yet.
func stall_front(id: StringName) -> Vector3:
	var point := TownArea.find(get_tree()).get_stall_point(id)
	if point == null or not _roofs.has(id):
		return Vector3.INF
	return (point.global_position + _roofs[id]) * 0.5


func _middle(id: StringName, spot: Vector3) -> Vector3:
	var building: MeshInstance3D = _buildings.get(id)
	if not is_instance_valid(building):
		return spot
	return (building.global_transform * building.get_aabb()).get_center()


## The stall the commander can use right now, STALL_NONE when none: it has to be inside the
## quarter, on its feet, with nothing pausing the game.
static func stall_in_reach(tree: SceneTree) -> StringName:
	if not _usable_inside(tree):
		return TownArea.STALL_NONE
	var commander := tree.get_first_node_in_group(&"commander") as Node3D
	return TownArea.find(tree).stall_at(commander.global_position)


## Inside the quarter, landed, alive and nothing pausing the game.
static func _usable_inside(tree: SceneTree) -> bool:
	var commander := tree.get_first_node_in_group(&"commander")
	var town: TownState = commander.get(&"town_state") if commander != null else null
	var area := TownArea.find(tree)
	if town == null or area == null or not town.in_town or town.is_landing():
		return false
	return not commander.is_dead and not TimeManager.is_paused and not ScreenManager.has_dialog()


func _open() -> void:
	if _stall != TownArea.STALL_NONE:
		EventBus.town_stall_requested.emit(_stall)
