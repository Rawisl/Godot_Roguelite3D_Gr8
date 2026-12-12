class_name TutorialSpotlight
extends Control
## While a tutorial step is shown, a hand taps on the place the step is about (HandPointer), with
## nothing dimmed, so the player keeps seeing what is round it while doing it. The dim with a gold
## ring is kept for the moments that are only read or watched, not done (the Fortress under attack,
## its bar filling). The places: the free wall slot and then the start button, the speed button,
## the reward drawer, the town gate, the arrow to the market and then its two stalls (an open
## stall panel whole, its close button too, with a second ring on the row to buy), the potion slot, and the scroll slot (the gate first while the
## commander is still inside). The fight and the skill use point nowhere: the whole field is theirs.
## It follows its target every frame (world places are projected through the active camera); a
## world place off screen puts the hole between the middle and the edge toward it. Clicks outside the
## hole are taken (TutorialService.holds_clicks), so only the place shown can be clicked; the hint
## card above it keeps its Skip button. On phones nothing is taken, the touch controls live outside.
## The dim fades in and out, a new hole closes in from the whole screen, and a hole that changes
## place glides there slowly. Hidden when the step has no place on screen, while the game is paused,
## and outside a step.

## Space around the target inside the hole, in pixels.
@export var padding := 14.0
## Hole size around a world place (wall slot, gate).
@export var world_hole := Vector2(220, 200)
## Height above the commander's feet, in metres, that the ring round the commander centres on.
@export var commander_lift := 0.8
## Hole size around a stall's building.
@export var stall_hole := Vector2(480, 480)
## Distance from the screen edge of a hole whose world place is off screen.
@export var edge_margin := 300.0
## How fast the hole slides to a new target (higher is faster).
@export var follow_speed := 6.0
## How fast the dim fades in and out (share of the full dim a second).
@export var fade_speed := 2.5
## How long, in real seconds, the character panel stays open before closing it counts as read.
@export var read_time := 0.6
## Real seconds after the ring round a stall window has come to rest before its row or button is
## ringed: the window is lit first, then the place inside it.
@export var inner_delay := 0.0
## Pixels from where the ring rests at which it already reads as still: the slide eases out, so
## its last pixels take long while nothing seems to move.
@export var rest_slack := 48.0

@export var start_button: Control
@export var speed_buttons: Control
@export var reward_pick: Control
@export var supplies_bar: SuppliesBar
@export var build_panel: Control
@export var shop_panel: Control
@export var smithy_panel: Control
@export var stall_prompt: TownStallPrompt
@export var commander_status: Control
## The commander's portrait next to the status bars; with them it opens the character panel.
@export var avatar: Control
@export var character_panel: Control
## The Fortress repair button and the Fortress health bar, for the Fortress repair step.
@export var fortress_repair: Control
@export var fortress_bar: Control
## The HUD's row of active skill cells, on the phone too: the skill step rings the one just picked.
@export var active_slots: Control

@onready var _ring: Panel = %Ring
@onready var _ring2: Panel = %Ring2

## The hand that points while the player must act.
var _hand: HandPointer
## 0..1: how much of the dim and rings show; only watch-only moments raise it.
var _frame := 0.0

var _service: TutorialService
var _hole := Rect2()
## A second place shown with the first (the two stalls of the market); empty for one place.
var _second := Rect2()
## The second ring only frames what the step changes (the health bar, the commander); the hand stays
## on the main place, the slot to press.
var _hand_on_main := false
var _hole2 := Rect2()
## How much of the dim shows, 0..1, and whether this frame has a place to show.
var _strength := 0.0
## The stall window lit now, and the real time its ring came to rest (-1 while it still moves).
var _window: Control
var _window_at := 0.0
## How much of the screen round the hole is dimmed, 0..1: the skill step leaves the field lit so the
## player sees the skill land, with only the ring on the skill.
var _dim := 1.0
var _has_target := false
## When the character panel last opened (msec), -1 while it is shut.
var _panel_opened_at := -1.0
var _shader: ShaderMaterial
var _last_step: StringName = &""
## The card picked in the skill step, and the active skills in slot order, to find its cell.
var _picked_skill: StringName = &""
var _active_ids: Array = []


## Group the hint card finds this by, to mark the step's keys only while the hand points.
const GROUP := &"tutorial_spotlight"


func _ready() -> void:
	add_to_group(GROUP)
	mouse_filter = Control.MOUSE_FILTER_IGNORE if PhoneInput.enabled else Control.MOUSE_FILTER_STOP
	_shader = material as ShaderMaterial
	hide()
	_service = get_tree().get_first_node_in_group(&"tutorial") as TutorialService
	if _service == null:
		set_process(false)
		return
	_service.step_changed.connect(_on_step_changed)
	_hand = HandPointer.new()
	add_child(_hand)
	EventBus.reward_picked.connect(func(card_id: StringName, _kind: StringName, _level: int) -> void: _picked_skill = card_id)
	EventBus.skill_slots_changed.connect(func(active: Array, _passive: Array, _levels: Dictionary) -> void: _active_ids = active)
	if character_panel != null:
		character_panel.visibility_changed.connect(_on_character_panel_toggled)


## A step done in the reward drawer, the shop or the character panel leaves it open over the next
## step, so it is closed.
func _on_step_changed(step: StringName) -> void:
	if step != TutorialService.VIEW_STATS and character_panel != null and character_panel.visible:
		character_panel.hide()
	if _last_step == TutorialService.SKILL and step != TutorialService.SKILL and reward_pick != null:
		reward_pick.call(&"collapse")
	# The shop closes after the scroll is bought, the smithy after the last repair.
	if _last_step == TutorialService.BUY_SCROLL and step != TutorialService.BUY_SCROLL and shop_panel != null:
		shop_panel.hide()
	if _last_step == TutorialService.REPAIR_BROKEN and step != TutorialService.REPAIR_BROKEN and smithy_panel != null:
		smithy_panel.hide()
	_last_step = step


## Closing the character panel after it stood open a moment is how the player says they have read
## it; a panel that flickers shut while opening does not count.
func _on_character_panel_toggled() -> void:
	if character_panel.visible:
		_panel_opened_at = TimeManager.real_time
	elif _panel_opened_at >= 0.0 and TimeManager.real_time - _panel_opened_at >= read_time:
		_panel_opened_at = -1.0
		_service.notice_character_panel_read()


func _process(delta: float) -> void:
	_second = Rect2()
	_hand_on_main = false
	var target := _target_rect() if TutorialService.is_step(_service.step) and not TimeManager.is_paused else Rect2()
	_has_target = target.has_area()
	# Real time: the fade and the glide keep their pace at x2 and while the game is slowed.
	var step_time := delta / maxf(Engine.time_scale, 0.001)
	_strength = move_toward(_strength, 1.0 if _has_target else 0.0, step_time * fade_speed)
	var lit := _service.step == TutorialService.USE_SKILL
	_dim = move_toward(_dim, 0.0 if lit else 1.0, step_time * fade_speed)
	visible = _strength > 0.0
	if not visible:
		_hole = Rect2()
		_hole2 = Rect2()
		_hand.point_at = Vector2.INF
		return
	var weight := 1.0 - exp(-step_time * follow_speed)
	if _has_target:
		_hole = _slide(_hole, target.grow(padding), weight)
		_hole2 = _slide(_hole2, _second.grow(padding), weight) if _second.has_area() else Rect2()
	var watching := _watch_only()
	_frame = move_toward(_frame, 1.0 if watching else 0.0, step_time * fade_speed)
	_shader.set_shader_parameter(&"strength", _strength * _dim * _frame)
	_ring.modulate.a = _strength * _frame
	_ring2.modulate.a = _strength * _frame
	_point_hand(watching)
	_shader.set_shader_parameter(&"hole", _vec(_hole))
	_shader.set_shader_parameter(&"hole2", _vec(_hole2))
	_shader.set_shader_parameter(&"size", size)
	_ring.position = _hole.position
	_ring.size = _hole.size
	_ring2.visible = _hole2.has_area()
	_ring2.position = _hole2.position
	_ring2.size = _hole2.size


## True for a moment that is only watched or read (the Fortress under attack, its bar filling):
## then the dim and the ring frame it, and no hand shows.
func _watch_only() -> bool:
	return _service.step == TutorialService.REPAIR_FORTRESS \
			and _service.fortress_phase in [TutorialService.FORTRESS_ATTACK, TutorialService.FORTRESS_BAR]


## The fingertip on the place to press: the inner place when there is one (a row of an open stall),
## else the middle of the place; the potion and scroll slots keep it even with a second ring. The hand comes from above for a place low on the screen.
func _point_hand(watching: bool) -> void:
	if watching or not _has_target or _strength < 0.5:
		_hand.point_at = Vector2.INF
		return
	var place := _hole2 if _hole2.has_area() and not _hand_on_main else _hole
	var tip := place.get_center()
	_hand.from_above = tip.y > size.y * 0.62
	_hand.point_at = tip


## True while the hand points at a place on screen.
func is_pointing() -> bool:
	return visible and _hand != null and _hand.point_at.is_finite()


## The hole moves toward its target instead of jumping; a new hole closes in from the whole screen.
func _slide(from: Rect2, to: Rect2, weight: float) -> Rect2:
	if not from.has_area():
		from = Rect2(Vector2.ZERO, size).grow(padding)
	return Rect2(from.position.lerp(to.position, weight), from.size.lerp(to.size, weight))


func _vec(rect: Rect2) -> Vector4:
	return Vector4(rect.position.x, rect.position.y, rect.size.x, rect.size.y)


## Takes the clicks outside the hole while the step holds them back.
func _has_point(point: Vector2) -> bool:
	if not _has_target or _service == null or not _service.holds_clicks():
		return false
	return not _hole.has_point(point) and not _hole2.has_point(point)


## Where the current step wants the player to look, in this control's pixels; empty when nowhere.
func _target_rect() -> Rect2:
	match _service.step:
		TutorialService.BUILD:
			if _shown(build_panel):
				return _rect_of(build_panel)
			if _service.has_tower():
				return _rect_of(start_button)
			return _world_rect(_free_slot_position(), world_hole)
		TutorialService.SPEED, TutorialService.SPEED_BACK:
			return _rect_of(speed_buttons)
		TutorialService.SKILL:
			return _drawer_rect()
		TutorialService.USE_SKILL:
			return _picked_cell_rect()
		TutorialService.VIEW_STATS:
			if _shown(character_panel):
				return _rect_of(character_panel)
			return _status_rect()
		TutorialService.TOWN:
			_second = _hold_button_rect()
			var area := TownArea.find(get_tree())
			return _world_rect(area.outside_gate.global_position, world_hole) if area != null and area.outside_gate != null else Rect2()
		TutorialService.STALLS:
			return _stalls_rect()
		TutorialService.BUY_POTION:
			return _shop_rect(TownSupplies.POTION)
		TutorialService.BUY_SCROLL:
			return _shop_rect(TownSupplies.SCROLL)
		TutorialService.REPAIR_SMALL:
			return _smithy_rect(&"Repair")
		TutorialService.REPAIR_BIG, TutorialService.REPAIR_BROKEN:
			return _smithy_rect(&"RepairFull")
		TutorialService.REPAIR_FORTRESS:
			# Nothing dims the attack on the walls; then the repair button, then the bar it fills.
			match _service.fortress_phase:
				TutorialService.FORTRESS_BUTTON:
					return _rect_of(fortress_repair) if _shown(fortress_repair) else Rect2()
				TutorialService.FORTRESS_BAR:
					return _rect_of(fortress_bar) if _shown(fortress_bar) else Rect2()
		TutorialService.USE_POTION:
			# Second ring: the commander's health on the top left, which the potion fills.
			_second = _status_rect()
			_hand_on_main = true
			return _rect_of(supplies_bar.get_slot(TownSupplies.POTION)) if supplies_bar != null else Rect2()
		TutorialService.USE_SCROLL:
			if _service.is_in_town():
				_second = _hold_button_rect()
				var area := TownArea.find(get_tree())
				return _world_rect(area.inside_gate.global_position, world_hole) if area != null and area.inside_gate != null else Rect2()
			# Second ring: the commander, who must stand still while the scroll is read.
			var commander := get_tree().get_first_node_in_group(&"commander") as Node3D
			if commander != null:
				_second = _world_rect(commander.global_position + Vector3.UP * commander_lift, world_hole, false)
			_hand_on_main = true
			return _rect_of(supplies_bar.get_slot(TownSupplies.SCROLL)) if supplies_bar != null else Rect2()
	return Rect2()


## The commander's status on the top left, with the avatar when it shows.
func _status_rect() -> Rect2:
	return _rect_of(commander_status).merge(_rect_of(avatar)) if _shown(avatar) else _rect_of(commander_status)


## An open stall panel whole, the shop's with a second ring on the item's row. Before that, the
## arrow that leads to the market, then the shop itself.
func _shop_rect(item: StringName) -> Rect2:
	if _shown(shop_panel):
		var row := shop_panel.call(&"get_row", item) as Control
		if row != null and _inner_ready(shop_panel):
			_second = _rect_of(row)
		return _window_of(shop_panel)
	# The smithy opened by mistake: only its close button is lit, so the way back is never held.
	if _shown(smithy_panel):
		return _close_of(smithy_panel)
	_window = null
	if stall_prompt == null:
		return Rect2()
	var arrow := get_global_transform().affine_inverse() * stall_prompt.arrow_rect()
	if arrow.has_area():
		return arrow
	return _world_rect(stall_prompt.stall_front(TownArea.STALL_SHOP), stall_hole)


## The phone's button held to use a gate, in this control's pixels; empty while it is
## hidden or without phone controls.
func _hold_button_rect() -> Rect2:
	var controls := get_node_or_null(^"../PhoneControls")
	if controls == null:
		return Rect2()
	return get_global_transform().affine_inverse() * (controls.call(&"interact_rect") as Rect2)


## The open smithy window, with a second ring on the button the step presses. Before that, the
## smithy itself, which a phone opens with a tap.
func _smithy_rect(button: StringName) -> Rect2:
	if _shown(smithy_panel):
		var press := smithy_panel.call(&"get_button", TutorialService.REPAIR_WEAPON, button) as Control
		if press != null and press.is_visible_in_tree() and _inner_ready(smithy_panel):
			_second = _rect_of(press)
		return _window_of(smithy_panel)
	# The shop opened by mistake: only its close button is lit, so the way back is never held.
	if _shown(shop_panel):
		return _close_of(shop_panel)
	_window = null
	if stall_prompt == null:
		return Rect2()
	return _world_rect(stall_prompt.stall_front(TownArea.STALL_SMITHY), stall_hole)


## True once the ring has stood still round the window for inner_delay; a window other than the
## last one starts again.
func _inner_ready(panel: Control) -> bool:
	if panel != _window:
		_window = panel
		_window_at = -1.0
	var want := _window_of(panel).grow(padding)
	var still := _strength >= 0.8 and _hole.position.distance_to(want.position) < rest_slack \
			and _hole.size.distance_to(want.size) < rest_slack
	if not still:
		_window_at = -1.0
		return false
	if _window_at < 0.0:
		_window_at = TimeManager.real_time
	return TimeManager.real_time - _window_at >= inner_delay


## The stalls still to do: on the way the arrow to the market; else the stall in reach, or the first
## one left, since a tap on it (on a phone) or the key opens it. The hand points at it alone.
func _stalls_rect() -> Rect2:
	_window = null
	if stall_prompt == null:
		return Rect2()
	var arrow := get_global_transform().affine_inverse() * stall_prompt.arrow_rect()
	if arrow.has_area():
		return arrow
	var left: Array[StringName] = []
	for stall: StringName in [TownArea.STALL_SHOP, TownArea.STALL_SMITHY]:
		if not _service.stall_finished(stall):
			left.append(stall)
	if left.is_empty():
		return Rect2()
	var near := TownStallPrompt.stall_in_reach(get_tree())
	if near in left and left[0] != near:
		left.reverse()
	return _world_rect(stall_prompt.stall_front(left[0]), stall_hole)


## A stall panel's close button, in this control's pixels.
func _close_of(panel: Control) -> Rect2:
	_window = null
	return get_global_transform().affine_inverse() * (panel.call(&"close_rect") as Rect2)


## A stall panel's window, in this control's pixels.
func _window_of(panel: Control) -> Rect2:
	return get_global_transform().affine_inverse() * (panel.call(&"window_rect") as Rect2)


## The cell of the skill picked in the skill step; empty when it is not on the bar.
func _picked_cell_rect() -> Rect2:
	var index := _active_ids.find(_picked_skill)
	if active_slots == null or index < 0 or index >= active_slots.get_child_count():
		return Rect2()
	return _rect_of(active_slots.get_child(index) as Control)


func _drawer_rect() -> Rect2:
	if reward_pick == null or not reward_pick.is_visible_in_tree():
		return Rect2()
	var tab := reward_pick.get(&"tab") as Control
	var tray := reward_pick.get(&"tray") as Control
	var rect := _rect_of(tab)
	if bool(reward_pick.get(&"opened")) and tray != null:
		rect = rect.merge(_rect_of(tray)) if rect.has_area() else _rect_of(tray)
	return rect


func _shown(control: Control) -> bool:
	return control != null and control.is_visible_in_tree()


func _rect_of(control: Control) -> Rect2:
	if not _shown(control):
		return Rect2()
	return get_global_transform().affine_inverse() * control.get_global_rect()


## A box of the given size around a world place, nothing when it is behind the camera. Off screen
## it is moved toward the place (see below), or dropped when follow is false.
func _world_rect(world: Variant, box: Vector2, follow := true) -> Rect2:
	if world == null or world == Vector3.INF:
		return Rect2()
	var camera := get_viewport().get_camera_3d()
	if camera == null or camera.is_position_behind(world):
		return Rect2()
	var at := get_global_transform().affine_inverse() * camera.unproject_position(world)
	# Off screen: the hole waits between the middle and the edge, on the way toward the place, so
	# the player knows where to walk and the hole stays clear of the HUD corners.
	var inner := Rect2(Vector2.ZERO, size).grow(-edge_margin)
	if not follow and not Rect2(Vector2.ZERO, size).has_point(at):
		return Rect2()
	if not inner.has_point(at):
		var middle := size * 0.5
		var direction := at - middle
		var half := inner.size * 0.5
		var reach := minf(half.x / maxf(absf(direction.x), 0.001), half.y / maxf(absf(direction.y), 0.001))
		at = middle + direction * minf(reach, 1.0)
	return Rect2(at - box * 0.5, box)


## The free wall slot nearest to the middle of the screen, so it is not under the hint or the HUD.
func _free_slot_position() -> Variant:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return null
	var middle := get_viewport().get_visible_rect().get_center()
	var best: Slot = null
	var best_distance := INF
	for node in get_tree().get_nodes_in_group(&"slot"):
		var slot := node as Slot
		if slot == null or not slot.is_free() or not slot.is_visible_in_tree() or camera.is_position_behind(slot.global_position):
			continue
		var distance := camera.unproject_position(slot.global_position).distance_squared_to(middle)
		if distance < best_distance:
			best = slot
			best_distance = distance
	return best.global_position if best != null else null
