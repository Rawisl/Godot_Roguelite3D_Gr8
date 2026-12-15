class_name BeginnerPointer
extends TutorialSpotlight
## What the beginner run lights: the things a step is about stay bright in their own outline, with a
## gold edge, and the rest of the screen dims (beginner_light.gdshader). They are found the way the
## lessons' spotlight finds its places. The light stays for frame_time, goes, and comes back every
## frame_pause while the step is not done. No hand points: an arrow round the commander leads to the
## gate or the highlighted fortress, and the Buy buttons still needed get an arrow each.
## While a step holds the clicks (BeginnerRun.holds_clicks) only the lit things take them; the hint
## card lies above this. Phones take every touch, the touch controls live
## outside: there the build service and the cards refuse what the step does not ask for.

## The shader takes this many points and shapes at most.
const MAX_POINTS := 96
const MAX_SHAPES := 8

## Half width on the ground, and height, of the light round a wall slot with its column.
@export var slot_reach := 1.0
@export var slot_light_height := 3.6
## Radius of the light round the commander and the frozen swing.
@export var freeze_radius := 190.0
## Radius of the light on the commander's buff ring after the first revive.
@export var revive_ring_radius := 80.0
## Colour of the arrows that lead somewhere, the one of the marks on the ground: it stands out from
## the sand. Palette `beginner_guide`.
@export var guide_color := Color("#12deff")
## Length of the shop's arrows, and how far from the button their tip rests.
@export var buy_arrow_length := 54.0
@export var buy_arrow_gap := 10.0
## No arrow to the gate from this near, in metres: its own sign shows there.
@export var gate_arrow_from := 4.0
## Real seconds the light stays on a place, and stays away before it reminds again.
@export var frame_time := 2.0
@export var frame_pause := 5.0
@export var weapon_cell: Control
@export var weapon_wheel: Control
@export var status_plate: Control

var _run: BeginnerRun
## The lit shapes of this frame: points, rounding, glowing edge, and the box round them.
var _lit: Array[Dictionary] = []
## Where a click goes through; empty for the lit shapes themselves.
var _clicks: Array[Rect2] = []
## The Buy buttons that get an arrow this frame.
var _buys: Array[Rect2] = []
## The side of the buttons the arrows come from.
var _buys_from := Vector2.LEFT
## What is lit, and the pausable real time it was first lit: another place starts over.
var _place: StringName = &""
var _place_at := 0.0
var _step_before: StringName = &""
var _arrows := Control.new()
var _guide_arrow := TownArrow.new()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE if PhoneInput.enabled else Control.MOUSE_FILTER_STOP
	_shader = material as ShaderMaterial
	_ring.hide()
	_ring2.hide()
	hide()
	_run = get_tree().get_first_node_in_group(BeginnerRun.GROUP) as BeginnerRun
	set_process(_run != null)
	if _run == null:
		# Only added for the beginner run; otherwise they would stay behind, out of the tree.
		_arrows.free()
		_guide_arrow.free()
		return
	_arrows.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_arrows.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_arrows.draw.connect(_draw_buy_arrows)
	_guide_arrow.fill = guide_color
	add_child(_arrows)
	add_child(_guide_arrow)
	_run.step_changed.connect(_on_beginner_step)
	if _run.practice.is_empty():
		EventBus.pause_changed.connect(_on_pause_changed)
	_run.gate_tried.connect(_light_again)
	EventBus.potion_used.connect(_light_again)
	character_panel.visibility_changed.connect(_on_character_panel)


## A guide card can pause the tree before the next HUD frame. Never leave a second
## dark layer under it or fade the previous target back in when the card closes.
func _on_pause_changed(paused: bool) -> void:
	if paused:
		_clear_light()


func _clear_light() -> void:
	hide()
	_has_target = false
	_strength = 0.0
	_lit.clear()
	_clicks.clear()
	_buys.clear()
	_place = &""


func _process(delta: float) -> void:
	if _run.practice.is_empty() and (TimeManager.is_paused or _run.battle_cry_spent() or _run.waiting_for_health_focus()):
		_clear_light()
		return
	visible = _run.is_active() and not TimeManager.is_paused and _run.step != BeginnerSteps.DRINK_PAUSE
	var shapes := _lit
	find_places()
	_has_target = visible and not _lit.is_empty() and not _run.prompt_pending()
	var step_time := delta / maxf(Engine.time_scale, 0.001)
	_strength = move_toward(_strength, 1.0 if _has_target and _is_frame_due() else 0.0, step_time * fade_speed)
	# The last shapes stay while the light fades out with nothing new to show.
	_hand_to_shader(_lit if _has_target else shapes)
	if not _has_target and _strength > 0.0:
		_lit = shapes
	_arrows.queue_redraw()
	if visible:
		_lead_the_way(delta)


func _hand_to_shader(lit: Array[Dictionary]) -> void:
	var points := PackedVector2Array()
	var shapes := PackedVector4Array()
	for shape in lit:
		var outline: PackedVector2Array = shape.points
		if shapes.size() >= MAX_SHAPES or points.size() + outline.size() > MAX_POINTS:
			break
		shapes.append(Vector4(points.size(), outline.size(), shape.round, 1.0 if shape.edge else 0.0))
		points.append_array(outline)
	_shader.set_shader_parameter(&"shape_count", shapes.size())
	points.resize(MAX_POINTS)
	shapes.resize(MAX_SHAPES)
	_shader.set_shader_parameter(&"points", points)
	_shader.set_shader_parameter(&"shapes", shapes)
	_shader.set_shader_parameter(&"size", size)
	_shader.set_shader_parameter(&"strength", _strength)


## The light comes in turns: on for frame_time, away for frame_pause.
func _is_frame_due() -> bool:
	var place := StringName("%s/%s/%s" % [_run.step, _run.overlay, _sub_place()])
	if place != _place:
		_place = place
		_light_again()
	var since := TimeManager.pausable_real_time - _place_at
	if _run.step == BeginnerSteps.LURE:
		return fmod(since, frame_time + 1.0) < frame_time
	if _run.step in [BeginnerSteps.DRINK, BeginnerSteps.SECOND_DRINK, BeginnerSteps.WALL_DAMAGE, BeginnerSteps.PARTIAL_DAMAGE, BeginnerSteps.FULL_HP, BeginnerSteps.REPAIR_RESULT, BeginnerSteps.CARD_RISE]:
		return true
	if _run.wave_manager.wait_for_early_call:
		return true
	return fmod(since, frame_time + frame_pause) < frame_time


func _light_again() -> void:
	_place_at = TimeManager.pausable_real_time


## Whether the window a step works in is open, so opening it lights what is inside right away.
func _sub_place() -> String:
	var open := [build_panel, shop_panel, smithy_panel, character_panel, weapon_wheel].map(_shown)
	return str(open) + str(reward_pick.get(&"opened"))


func _has_point(point: Vector2) -> bool:
	if _run == null or not _run.holds_clicks():
		return false
	if not _clicks.is_empty():
		return not _clicks.any(func(rect: Rect2) -> bool: return rect.has_point(point))
	return not _lit.any(func(shape: Dictionary) -> bool: return shape.box.has_point(point))


#region Shapes
func _light(points: PackedVector2Array, rounding: float, edge := true) -> void:
	var box := Rect2(points[0], Vector2.ZERO)
	for point in points:
		box = box.expand(point)
	_lit.append({"points": points, "round": rounding, "edge": edge, "box": box.grow(rounding)})


## A control with corners rounded by this much, a little room round it.
func _light_box(control: Control, rounding := 14.0, room := 5.0) -> void:
	_light_rect(_rect_of(control), rounding, room)


func _light_rect(rect: Rect2, rounding: float, room := 5.0) -> void:
	if not rect.has_area():
		return
	var radius := minf(rounding, minf(rect.size.x, rect.size.y) * 0.5)
	var inner := rect.grow(-radius)
	_light(PackedVector2Array([inner.position, Vector2(inner.end.x, inner.position.y), inner.end,
			Vector2(inner.position.x, inner.end.y)]), radius + room)


func _light_circle(at: Vector2, radius: float, edge := true) -> void:
	_light(PackedVector2Array([at]), radius, edge)


## A round cell of the HUD.
func _light_cell(control: Control, room := 5.0) -> void:
	var rect := _rect_of(control)
	if rect.has_area():
		_light_circle(rect.get_center(), minf(rect.size.x, rect.size.y) * 0.5 + room)


## An outline drawn by a control, in its own pixels.
func _light_outline(control: Control, outline: PackedVector2Array, room := 4.0) -> void:
	if not _shown(control):
		return
	var to_canvas := get_global_transform().affine_inverse() * control.get_global_transform()
	_light(to_canvas * outline, room)


## The plate behind the avatar and the bars, with its cut corners (status_plate.gd).
func _light_plate() -> void:
	var cut: float = status_plate.get(&"corner_cut")
	var end := status_plate.size
	_light_outline(status_plate, PackedVector2Array([Vector2.ZERO, Vector2(end.x - cut, 0.0), Vector2(end.x, cut),
			Vector2(end.x, end.y - cut), Vector2(end.x - cut, end.y), Vector2(0.0, end.y)]))


## The commander's HP bar: its head lies under the avatar, its end is slanted.
func _light_hp_bar() -> void:
	var bar := commander_status.get_node(^"%Bar") as HpBar
	_light_outline(bar, bar.get_outline())


## The Fortress bar ends in a slant.
func _light_fortress_bar() -> void:
	var end := fortress_bar.size
	_light_outline(fortress_bar, PackedVector2Array([Vector2.ZERO, Vector2(end.x, 0.0),
			Vector2(end.x - end.y * 0.6, end.y), Vector2(0.0, end.y)]))


func _on_canvas(world: Vector3) -> Vector2:
	return get_global_transform().affine_inverse() * get_viewport().get_camera_3d().unproject_position(world)


func _hero_on_canvas() -> Vector2:
	var hero := get_tree().get_first_node_in_group(&"commander") as Node3D
	return _on_canvas(hero.global_position + Vector3.UP * commander_lift)
#endregion


## Finds what the step lights this frame, with the clicks let through and the shop's arrows.
func find_places() -> void:
	_lit = []
	_clicks.clear()
	_buys.clear()
	_buys_from = Vector2.LEFT
	if not _run.is_active() or get_viewport().get_camera_3d() == null:
		return
	if _run.overlay == BeginnerSteps.REVIVE_BUFF:
		# The glow ring round the commander is the buff.
		_light_circle(_hero_on_canvas(), revive_ring_radius)
	if _run.overlay != BeginnerSteps.OFF:
		return
	match _run.step:
		BeginnerSteps.BUILD_ARROW, BeginnerSteps.BUILD_CANNON:
			_light_slot()
		BeginnerSteps.DASH:
			_light_swing()
			if PhoneInput.enabled:
				var controls := get_parent().get_node_or_null(^"PhoneControls") as Control
				if controls != null:
					var rect: Rect2 = controls.call(&"dash_rect")
					_light_circle(rect.get_center(), rect.size.x * 0.5)
		BeginnerSteps.CARD_SKILL, BeginnerSteps.CARD_TOWER, BeginnerSteps.CARD_PASSIVE:
			_light_cards()
		BeginnerSteps.CHARACTER:
			if _shown(character_panel):
				_light_box(character_panel, 18.0)
			else:
				_light_plate()
		BeginnerSteps.BUY_POTIONS, BeginnerSteps.BUY_SCROLL, BeginnerSteps.FULL_REPAIR:
			_light_shop()
		BeginnerSteps.DRINK, BeginnerSteps.SECOND_DRINK:
			var potion := supplies_bar.get_slot(TownSupplies.POTION)
			_light_cell(potion)
			var rect := _rect_of(potion)
			_buys_from = Vector2.DOWN if rect.get_center().y < size.y * 0.5 else Vector2.UP
			_buys.append(rect)
			_light_hp_bar()
		BeginnerSteps.WALL_DAMAGE, BeginnerSteps.PARTIAL_DAMAGE, BeginnerSteps.FULL_HP, BeginnerSteps.REPAIR_RESULT:
			_light_fortress_bar()
		BeginnerSteps.LURE, BeginnerSteps.TAUNT:
			_light_cell(get_parent().get_node(^"BattleCryCell") as Control)
		BeginnerSteps.COUNTDOWN, BeginnerSteps.COUNTDOWN2:
			if _run.wave_manager.wait_for_early_call:
				_light_cell(start_button)
				_buys_from = Vector2.DOWN
				_buys.append(_rect_of(start_button))
		BeginnerSteps.CAST:
			if PhoneInput.enabled and active_slots.get_child_count() > 0:
				_light_cell(active_slots.get_child(0) as Control)
		BeginnerSteps.REPAIR:
			_buys_from = Vector2.DOWN
			_buys.append(_rect_of(fortress_repair))
			_light_cell(fortress_repair)
			_light_fortress_bar()
		BeginnerSteps.READ_SCROLL:
			_light_cell(supplies_bar.get_slot(TownSupplies.SCROLL))
		BeginnerSteps.WHEEL_SWAP, BeginnerSteps.TAP_SWAP:
			_light_cell(weapon_cell)
			_light_cell(weapon_wheel)
		BeginnerSteps.SMITHY:
			_light_smithy()
		BeginnerSteps.CARD_RISE:
			_light_risen_cards()
		BeginnerSteps.CARD_MORE, BeginnerSteps.SWAP_AGAIN:
			_light_wanted_cards()
		BeginnerSteps.SPEED_UP:
			_buys.append(_rect_of(speed_buttons))
		BeginnerSteps.SPEED_DOWN:
			_light_box(speed_buttons, 18.0)
		BeginnerSteps.CALL_WAVE:
			# Only an arrow: the fight goes on, so nothing dims.
			_buys_from = Vector2.DOWN
			_buys.append(_rect_of(start_button))
		BeginnerSteps.SWAP_PICK:
			for choice in reward_pick.call(&"get_swap_choices"):
				_light_cell(choice as Control)


## The slot with its column of light, then the only tower of the open panel that can be picked.
func _light_slot() -> void:
	var slot := _run.guided_slot()
	var panel := build_panel as BuildPanel
	if _shown(panel) and panel.slot_id == slot.slot_id:
		_light_box(panel.get_option(BeginnerSteps.BUILDS[_run.step]), 10.0)
		return
	var corners := PackedVector2Array()
	for side: Vector3 in [Vector3(1, 0, 1), Vector3(1, 0, -1), Vector3(-1, 0, 1), Vector3(-1, 0, -1)]:
		var foot := slot.global_position + slot.global_basis * side * slot_reach
		corners.append(_on_canvas(foot))
		corners.append(_on_canvas(foot + Vector3.UP * slot_light_height))
	var hull := Geometry2D.convex_hull(corners)
	# The last point repeats the first.
	hull.remove_at(hull.size() - 1)
	_light(hull, 14.0)


## The commander and the swing frozen over it, nothing while the fight moves.
func _light_swing() -> void:
	var striker := _run.get_striker()
	if striker != null:
		_light_circle((_hero_on_canvas() + _on_canvas(striker.global_position + Vector3.UP * commander_lift)) * 0.5, freeze_radius)


func _show_affordable_cards() -> void:
	reward_pick.call(&"hop_again")
	reward_pick.call(&"show_payable")


## The drawer's tab while it is shut, then each card that can be taken and the reroll while it works.
func _light_cards() -> void:
	if not bool(reward_pick.get(&"opened")):
		_light_tab()
		return
	var rewards := get_tree().get_first_node_in_group(&"reward_service") as RewardService
	var cards: Array = reward_pick.call(&"get_cards")
	var offer := rewards.get_current_offer()
	for i in mini(offer.size(), cards.size()):
		if rewards.guided_allow() == &"" or offer[i].get("id") == rewards.guided_allow():
			_light_box(cards[i], 8.0)
			_clicks.append(_rect_of(cards[i]))
	if rewards.can_reroll():
		_light_cell(reward_pick.get(&"roll") as Control)
		_clicks.append(_rect_of(reward_pick.get(&"roll") as Control))


## The cards on their way out of the drawer; its tab when none moves (reduced motion).
func _light_risen_cards() -> void:
	var to_canvas := get_global_transform().affine_inverse()
	for rect: Rect2 in reward_pick.call(&"risen_rects"):
		_light_rect(to_canvas * rect, 8.0)
	if _lit.is_empty() and _run.practice != &"combat":
		_light_tab()
	# Nothing can be clicked yet.
	_clicks.append(Rect2())


## The drawer's tab while it is shut, then the cards the lesson asks for.
func _light_wanted_cards() -> void:
	if not bool(reward_pick.get(&"opened")):
		_light_tab()
		return
	var offer := _run.stage.rewards().get_current_offer()
	var cards: Array = reward_pick.call(&"get_cards")
	for i in mini(offer.size(), cards.size()):
		if _run.wants_card(offer[i]):
			_light_box(cards[i], 8.0)


func _light_tab() -> void:
	_light_outline(reward_pick.get(&"tab") as Control, reward_pick.call(&"tab_outline"))


## The shop's window with an arrow on each button still needed; before that nothing is lit, the
## blue route arrow leads there during the run.
func _light_shop() -> void:
	if _shown(smithy_panel):
		_clicks.append(_close_of(smithy_panel))
		return
	if not _shown(shop_panel):
		# The walk needs no clicks; a phone opens the stall with a tap.
		_clicks.append(Rect2(Vector2.ZERO, size))
		return
	for item in TownSupplies.ITEMS:
		if _run.needs(item) > 0:
			_buys.append(_rect_of(shop_panel.call(&"get_button", item, &"Buy") as Control))
	_clicks.append_array(_buys)
	_light_box(shop_panel.get_node(^"Window") as Control, 18.0)


## The smithy's window, its button that mends the boss weapon in full marked by an arrow.
func _light_smithy() -> void:
	if not _shown(smithy_panel):
		_clicks.append(Rect2(Vector2.ZERO, size))
		return
	var press := smithy_panel.call(&"get_button", _run.get_boss_weapon(), &"RepairFull") as Control
	if press != null and press.is_visible_in_tree():
		# The button left of it mends only a part, so the arrow comes from below.
		_buys_from = Vector2.DOWN
		_buys.append(_rect_of(press))
		if _run.practice == &"trade":
			_clicks.append_array(_buys)
			_light_box(press, 10.0)
			_light_box(smithy_panel.get_node(^"%PurseValue").get_parent() as Control, 10.0)
			return
	_light_box(smithy_panel.get_node(^"Window") as Control, 18.0)


## Each arrow lies beside its button and breathes toward it, like the one that shows the way.
func _draw_buy_arrows() -> void:
	var push := sin(TimeManager.real_time * 4.0) * 6.0
	var stall := TownArea.STALL_SHOP if _run.guides_to_shop() else _run.market_target()
	if stall != TownArea.STALL_NONE and not _shown(shop_panel) and not _shown(smithy_panel):
		var front := stall_prompt.stall_front(stall)
		var camera := get_viewport().get_camera_3d()
		if front.is_finite() and camera != null and TownMarkers.on_screen(camera, front, _stall_margin()):
			var tip := _on_canvas(front) + Vector2.UP * (18.0 + push)
			TownArrow.draw_head(_arrows, tip, Vector2.DOWN, buy_arrow_length * 1.5, guide_color, _guide_arrow.outline)
	for button in _buys:
		var tip := button.get_center() + _buys_from * (button.size * 0.5 + Vector2.ONE * (buy_arrow_gap - push))
		TownArrow.draw_head(_arrows, tip, -_buys_from, buy_arrow_length, guide_color, _guide_arrow.outline)


# Leave room above the shop for the whole arrow before switching from the compass.
func _stall_margin() -> float:
	return buy_arrow_length * 1.5 + 24.0 if _run.guides_to_shop() else 0.0


func _lead_the_way(delta: float) -> void:
	var area := TownArea.find(get_tree())
	var camera := get_viewport().get_camera_3d()
	var hero := get_tree().get_first_node_in_group(&"commander") as Node3D
	if area == null or camera == null or hero == null or _run.overlay == BeginnerSteps.REVIVE_PICK:
		return
	if _run.guides_to_shop():
		if not _shown(shop_panel) and not _shown(smithy_panel):
			var front := stall_prompt.stall_front(TownArea.STALL_SHOP)
			if not front.is_finite() or not TownMarkers.on_screen(camera, front, _stall_margin()):
				_guide_arrow.point_at(hero.global_position, area.shop_point.global_position, camera, delta)
		return
	if _run.step == BeginnerSteps.GO_REPAIR:
		_guide_arrow.point_at(hero.global_position, _run.stage.repair_spot(), camera, delta)
	if not BeginnerSteps.GATE_STEPS.has(_run.step):
		return
	var gate := area.inside_gate if bool(hero.call(&"is_in_town")) else area.outside_gate
	if hero.global_position.distance_to(gate.global_position) > gate_arrow_from:
		_guide_arrow.point_at(hero.global_position, gate.global_position, camera, delta)


## Closing the character panel after it stood open a moment is how the player says they have read it.
func _on_character_panel() -> void:
	if character_panel.visible:
		_panel_opened_at = TimeManager.real_time
	elif _panel_opened_at >= 0.0 and TimeManager.real_time - _panel_opened_at >= read_time:
		_panel_opened_at = -1.0
		_run.notice_character_read()


## The drawer has done its part once a tower is raised or the last card is taken, the shop once
## everything is bought, and a window left open would hide what comes next.
func _on_beginner_step(step: StringName) -> void:
	if _run.practice.is_empty() or _run.practice == &"trade" or _step_before in [BeginnerSteps.LURE, BeginnerSteps.TAP_SWAP]:
		_clear_light()
	stall_prompt.visible = not BeginnerSteps.NO_STALLS.has(step)
	if _run.practice == &"trade":
		var target := _run.market_target()
		if target == TownArea.STALL_NONE:
			stall_prompt.hide()
		if target != TownArea.STALL_SHOP:
			shop_panel.hide()
		if target != TownArea.STALL_SMITHY:
			smithy_panel.hide()
	reward_pick.call(&"refresh")
	match step:
		BeginnerSteps.WATCH_TOWER, BeginnerSteps.CHARACTER, BeginnerSteps.WHEEL_SWAP:
			reward_pick.call(&"collapse")
		BeginnerSteps.CARD_RISE:
			_show_affordable_cards()
		BeginnerSteps.FREE, BeginnerSteps.OFF:
			# The fight moves again: the cards would hide it.
			if _step_before in BeginnerSteps.ASIDES:
				reward_pick.call(&"collapse")
		BeginnerSteps.CAST:
			if _run.practice == &"skills":
				reward_pick.call(&"collapse")
		BeginnerSteps.DRINK, BeginnerSteps.LEAVE_AGAIN:
			shop_panel.hide()
		BeginnerSteps.CALL_WAVE:
			smithy_panel.hide()
	_step_before = step
