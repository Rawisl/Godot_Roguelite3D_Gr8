class_name TownStallPrompt
extends Control
## The fortress quarter's stalls. Inside the quarter a beacon floats on the roof of every stall
## that is not open. In reach of one, its key hint is written on the ground in front of it. In the
## trade lesson an arrow in the guide's colour points at the stall it asks for while that is off screen.
## Until the campaign is won the smithy is shut: it carries no beacon, and the ground before it says when it opens.
## The allies' stall says nothing at all in a run without allies.
## Click or tap a visible stall from anywhere inside the quarter. The key and the phone's
## extra tap ring still target the stall in walking reach.

const ACTION := &"interact"
const SHUT_OUT := 1.9
const NAME_KEYS := {
	TownArea.STALL_SHOP: &"hud.stall.shop",
	TownArea.STALL_SMITHY: &"hud.stall.smithy",
	TownArea.STALL_ALLIES: &"hud.stall.allies",
}

## Beacon height over the roof spot of each stall's building.
@export var beacon_height := 0.5
## The trade lesson's arrow, in the colour of the beginner run's guide (palette `beginner_guide`).
@export var guide_color := Color("#12deff")

var _stall: StringName = TownArea.STALL_NONE
var _text := TownMarkers.make_ground_text()
var _ring := TownMarkers.make_tap_ring()
var _beacons: Dictionary[StringName, MeshInstance3D] = {}
## Each stall's building and the roof spot its beacon sits on, found once.
var _buildings: Dictionary[StringName, GeometryInstance3D] = {}
var _roofs: Dictionary[StringName, Vector3] = {}
## Every model of each stall, its building first: what a click opens it by and what gets the outline.
var _models: Dictionary[StringName, Array] = {}
var _arrow := TownArrow.new()


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_arrow.fill = guide_color
	add_child(_arrow)
	for id in TownArea.STALLS:
		_beacons[id] = TownMarkers.make_beacon()


func _exit_tree() -> void:
	for marker: Node3D in [_text, _ring] + _beacons.values():
		TownMarkers.drop(marker)
	for models: Array in _models.values():
		for model: Variant in models:
			if is_instance_valid(model):
				(model as GeometryInstance3D).material_overlay = null


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(ACTION) and not event.is_echo() and _text.visible:
		_open(_stall)
		return
	if event is InputEventMouseButton:
		if PhoneInput.enabled or not event.pressed or event.button_index != MOUSE_BUTTON_LEFT:
			return
	elif event is InputEventScreenTouch:
		if not event.pressed or event.canceled:
			return
	else:
		return
	if not is_visible_in_tree() or not usable_inside(get_tree()) or TownStallPanel.is_any_open(get_tree()) \
			or TownPrompt.covers(get_tree(), event.position):
		return
	var target := _stall_at_screen(event.position)
	if _is_shut(target):
		get_viewport().set_input_as_handled()
		EventBus.alert_requested.emit(int(Enums.AlertTier.T3), &"hud.smithy.locked", {})
		return
	if target == TownArea.STALL_NONE and _ring.visible and tap_rect().has_point(event.position):
		target = _stall
	_open(target)


## Test each building in local space so a rotated roof does not claim empty screen corners.
func _stall_at_screen(position_px: Vector2) -> StringName:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return TownArea.STALL_NONE
	var start := camera.project_ray_origin(position_px)
	var end := start + camera.project_ray_normal(position_px) * camera.far
	var nearest := INF
	var target := TownArea.STALL_NONE
	for id: StringName in _models:
		if not _allowed(id) and not _is_shut(id):
			continue
		for model: Variant in _models[id]:
			if not is_instance_valid(model) or not model.is_visible_in_tree():
				continue
			var building := model as GeometryInstance3D
			var hit: Variant = TownMarkers.box_of(building).intersects_segment(building.to_local(start), building.to_local(end))
			if hit == null:
				continue
			var distance := start.distance_squared_to(building.to_global(hit))
			if distance < nearest:
				nearest = distance
				target = id
	return target


func _process(delta: float) -> void:
	_text.visible = false
	_ring.visible = false
	for beacon: MeshInstance3D in _beacons.values():
		beacon.visible = false
	_stall = stall_in_reach(get_tree())
	var guide := BeginnerRun.find(get_tree())
	var guided := guide != null and guide.market_target() != TownArea.STALL_NONE
	if not _allowed(_stall) and not _is_shut(_stall):
		_stall = TownArea.STALL_NONE
	var area := TownArea.find(get_tree())
	var camera := get_viewport().get_camera_3d()
	if camera == null or not is_visible_in_tree() or not usable_inside(get_tree()) \
			or TownStallPanel.is_any_open(get_tree()):
		for id: StringName in _models:
			_set_outline(id, false, delta)
		return
	if not TownMarkers.park(_text, area) or not TownMarkers.park(_ring, area):
		return
	for i in TownArea.STALLS.size():
		var id := TownArea.STALLS[i]
		var point := area.get_stall_point(id)
		if point == null or not TownMarkers.park(_beacons[id], area):
			continue
		if not _buildings.has(id):
			_models[id] = area.get_stall_models(id)
			_buildings[id] = _models[id][0] if not _models[id].is_empty() else null
			for model: GeometryInstance3D in _models[id]:
				TownMarkers.add_outline(model)
			var toward := camera.global_basis.z.slide(Vector3.UP).normalized()
			_roofs[id] = TownMarkers.roof_over(_buildings[id], point.global_position, toward)
		if _is_shut(id) and id != _stall or not _is_shut(id) and (not _allowed(id) or guided and id != _stall):
			continue
		if id == _stall:
			_text.text = _words(id)
			# Written facing out of the stall, the way the commander walks up to it, and kept so
			# when it steps round right next to the building.
			var front := point.global_position - _middle(id, point.global_position)
			# The long words of the shut smithy lie further out, where its walls do not hide them.
			var out := front.slide(Vector3.UP).normalized() * SHUT_OUT if _is_shut(id) else Vector3.ZERO
			TownMarkers.place_text(_text, front, point.global_position + out, camera, delta)
			_text.visible = true
			if PhoneInput.enabled and not _is_shut(id):
				TownMarkers.place_tap_ring(_ring, _buildings[id], point.global_position)
				_ring.visible = true
		else:
			_beacons[id].visible = true
			TownMarkers.place_beacon(_beacons[id], _roofs[id], beacon_height, 1.7 * (i + 1))
	_update_outlines(get_viewport().get_mouse_position(), delta)
	if guided:
		var target := area.get_stall_point(guide.market_target())
		if target != null and not TownMarkers.on_screen(camera, target.global_position):
			_arrow.point_at(guide.stage.commander().global_position, target.global_position, camera, delta)


func _allowed(id: StringName) -> bool:
	if id == TownArea.STALL_ALLIES and not AllySquad.has_allies(get_tree()):
		return false
	var guide := BeginnerRun.find(get_tree())
	return not _is_shut(id) and (guide == null or guide.allows_stall(id))


## The smithy before the campaign is won. The lessons and the training room have it open.
func _is_shut(id: StringName) -> bool:
	if id != TownArea.STALL_SMITHY or RunLoader.smithy_open():
		return false
	var run_state := get_tree().get_first_node_in_group(&"run_state") as RunState
	return run_state != null and not run_state.is_tutorial and not run_state.is_training


func _words(id: StringName) -> String:
	if _is_shut(id):
		return tr(&"hud.smithy.locked_sign").c_unescape()
	if PhoneInput.enabled:
		return UiFormat.tr_fmt(&"phone.interact.tap_stall", {"name": tr(NAME_KEYS[id])})
	return TownMarkers.interact_text(ACTION, tr(NAME_KEYS[id]), &"")


func _update_outlines(pointer: Vector2, delta: float) -> void:
	var hovered := TownArea.STALL_NONE
	if not PhoneInput.enabled and get_viewport().gui_get_hovered_control() == null:
		hovered = _stall_at_screen(pointer)
	# On phones the outline is part of the mesh, so the camera clips it with the building.
	for id: StringName in _models:
		_set_outline(id, _allowed(id) and (PhoneInput.enabled or id == hovered), delta)


func _set_outline(id: StringName, shown: bool, delta: float) -> void:
	for model: Variant in _models[id]:
		if is_instance_valid(model):
			TownMarkers.set_outline(model as GeometryInstance3D, shown, delta)


## True while the nearby interaction hint is shown.
func can_interact() -> bool:
	return _text.visible and not _is_shut(_stall)


## Where a tap opens the stall in reach, in viewport pixels; empty while none can be tapped.
func tap_rect() -> Rect2:
	var camera := get_viewport().get_camera_3d()
	if not _ring.visible or camera == null or not _buildings.has(_stall):
		return Rect2()
	return TownMarkers.tap_rect(camera, _buildings[_stall], _ring)


## Where the trade lesson's arrow is on screen this frame, empty while it is hidden.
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
	var building: GeometryInstance3D = _buildings.get(id)
	if not is_instance_valid(building):
		return spot
	return (building.global_transform * TownMarkers.box_of(building)).get_center()


## The stall the commander can use right now, STALL_NONE when none: it has to be inside the
## quarter, on its feet, with nothing pausing the game.
static func stall_in_reach(tree: SceneTree) -> StringName:
	if not usable_inside(tree):
		return TownArea.STALL_NONE
	var commander := tree.get_first_node_in_group(&"commander") as Node3D
	return TownArea.find(tree).stall_at(commander.global_position)


## Inside the quarter, landed, alive and nothing pausing the game.
static func usable_inside(tree: SceneTree) -> bool:
	var commander := tree.get_first_node_in_group(&"commander")
	var town: TownState = commander.get(&"town_state") if commander != null else null
	var area := TownArea.find(tree)
	if town == null or area == null or not town.in_town or town.is_landing():
		return false
	return not commander.is_dead and not TimeManager.is_paused and not ScreenManager.has_dialog() \
			and not DialogueBalloon.any_open(tree)


func _open(id: StringName) -> void:
	if id != TownArea.STALL_NONE and _allowed(id):
		get_viewport().set_input_as_handled()
		EventBus.town_stall_requested.emit(id)
