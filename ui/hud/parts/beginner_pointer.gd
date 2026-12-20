class_name BeginnerPointer
extends TutorialSpotlight
## What the beginner run lights: the things a step is about stay bright in their own outline, with a
## gold edge, and the rest of the screen dims (beginner_light.gdshader). They are found the way the
## lessons' spotlight finds its places. The light stays for frame_time, goes, and comes back every
## frame_pause while the step is not done. No hand points: an arrow round the commander leads to the
## gate, the highlighted fortress or the smithy, and the Buy buttons still needed get an arrow each.
## While a step holds the clicks (BeginnerRun.holds_clicks) only the lit things take them; the hint
## card lies above this. Phones take every touch, the touch controls live
## outside: there the build service and the cards refuse what the step does not ask for.

## The shader takes this many points and shapes at most.
const MAX_POINTS := 96
const MAX_SHAPES := 8
const CURSOR_FREE_GROUP := &"frees_cursor"
## The guide's words beside an arrow, and their outline. Palette `beginner_caption`.
const CAPTION_COLOR := Color("#ffe8ac")
const CAPTION_OUTLINE := Color("#20130b")
## The words under each reminder's arrow, on a PC and on a phone.
const REMINDER_WORDS := {
	BeginnerReminders.SPEED: [&"beginner.remind.speed", &"phone.beginner.remind.speed"],
	BeginnerReminders.CALL: [&"beginner.countdown2.caption", &"phone.beginner.countdown2.caption"],
	BeginnerReminders.WEATHER: [&"beginner.weather.where", &"phone.beginner.weather"],
}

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
@export var frame_pause := 2.0
@export var weapon_cell: Control
@export var weapon_wheel: Control
@export var status_plate: Control
## The PREP clock under the wave counter, lit with the button that calls the wave early.
@export var wave_clock: Control
## The card that names the kinds of card while the first ones are taken (BeginnerCardKinds).
@export var kinds_card: Control

var _run: BeginnerRun
## The lit shapes of this frame: points, rounding, glowing edge, and the box round them.
var _lit: Array[Dictionary] = []
## Where a click goes through; empty for the lit shapes themselves.
var _clicks: Array[Rect2] = []
## The Buy buttons that get an arrow this frame.
var _buys: Array[Rect2] = []
## True once the step's light has shown: its arrows stay from then on.
var _arrows_on := false
## The side of the buttons the arrows come from.
var _buys_from := Vector2.LEFT
## What is lit, and the pausable real time it was first lit: another place starts over.
var _place: StringName = &""
var _place_at := 0.0
var _step_before: StringName = &""
var _arrows := Control.new()
var _guide_arrow := TownArrow.new()
## The arrows at the speed buttons, the early call and the weather left unused.
var _reminders: BeginnerReminders
## The words over the weapon cell while the swap is taught: the key to hold.
@onready var _hold_key := %HoldKey as Label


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
	if _run.practice.is_empty() and not _run.run_state.is_tutorial and not _run.run_state.is_training:
		_reminders = BeginnerReminders.new(_run.data)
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


## While a lit place waits for a click the third-person view lets the cursor go, as it does for a panel.
func _free_cursor(free: bool) -> void:
	if free != is_in_group(CURSOR_FREE_GROUP):
		if free:
			add_to_group(CURSOR_FREE_GROUP)
		else:
			remove_from_group(CURSOR_FREE_GROUP)


func _clear_light() -> void:
	_free_cursor(false)
	hide()
	_has_target = false
	_strength = 0.0
	_arrows_on = false
	_lit.clear()
	_clicks.clear()
	_buys.clear()
	_place = &""


func _process(delta: float) -> void:
	_remind()
	if _run.practice.is_empty() and (TimeManager.is_paused or _run.gift != &"" or _run.battle_cry_spent()
			or _run.waiting_for_health_focus()):
		_clear_light()
		return
	# The arrow to the smithy and the reminders show between lessons too, with nothing lit.
	visible = (_run.is_active() or _run.leads_to_smithy() or _reminded() != &"") and not TimeManager.is_paused \
			and _run.step != BeginnerSteps.DRINK_PAUSE
	var shapes := _lit
	find_places()
	_has_target = visible and not _lit.is_empty() and not _run.prompt_pending()
	var step_time := delta / maxf(Engine.time_scale, 0.001)
	_strength = move_toward(_strength, 1.0 if _has_target and _is_frame_due() else 0.0, step_time * fade_speed)
	_arrows_on = _arrows_on or _strength > 0.0
	# The last shapes stay while the light fades out with nothing new to show.
	_hand_to_shader(_lit if _has_target else shapes)
	if not _has_target and _strength > 0.0:
		_lit = shapes
	_arrows.queue_redraw()
	_show_hold_key()
	_free_cursor(_has_target and _run.holds_clicks())
	if visible:
		_lead_the_way(delta)


func _reminded() -> StringName:
	return _reminders.showing() if _reminders != null else &""


## Tells the reminders what shows and what was used; one may come up while nothing is lit and the fight
## moves on its own.
func _remind() -> void:
	if _reminders == null:
		return
	var chip := _weather_chip()
	var shown := {
		BeginnerReminders.SPEED: _shown(speed_buttons) and _run.allows_speed(),
		BeginnerReminders.CALL: _shown(start_button) and not (start_button as BaseButton).disabled,
		BeginnerReminders.WEATHER: _shown(chip),
	}
	var used := {
		BeginnerReminders.SPEED: TimeManager.get_time_scale() > 1,
		BeginnerReminders.WEATHER: chip != null and chip.is_tip_shown(),
	}
	var free := _lit.is_empty() and _run.overlay == BeginnerSteps.OFF and _run.gift == &"" \
			and not _run.stage.is_fight_frozen() and not TimeManager.is_paused and not ScreenManager.has_dialog()
	var before := _reminders.showing()
	_reminders.update(shown, used, free)
	if _reminders.showing() == BeginnerReminders.CALL and before != BeginnerReminders.CALL:
		_run.shorten_break(_run.data.remind_call_break)


func _weather_chip() -> WeatherChip:
	return get_tree().get_first_node_in_group(WeatherChip.GROUP) as WeatherChip


## Under what it reminds of, its arrow pointing up and the words past its tail.
func _draw_reminder(push: float) -> void:
	var target: Control = {BeginnerReminders.SPEED: speed_buttons, BeginnerReminders.CALL: start_button,
			BeginnerReminders.WEATHER: _weather_chip()}.get(_reminded())
	if not _shown(target):
		return
	var rect := _rect_of(target)
	var tip := Vector2(rect.get_center().x, rect.end.y + buy_arrow_gap - push)
	TownArrow.draw_head(_arrows, tip, Vector2.UP, buy_arrow_length, guide_color, _guide_arrow.outline)
	var words: Array = REMINDER_WORDS[_reminded()]
	var key: StringName = words[1] if PhoneInput.enabled else words[0]
	_draw_caption(Vector2(rect.get_center().x, rect.end.y + buy_arrow_gap + buy_arrow_length + 20.0 + _caption_px()), tr(key))


## Over the lit weapon cell, as bright as the light.
func _show_hold_key() -> void:
	# Gone once the key is held: the wheel is open.
	_hold_key.visible = _run.practice.is_empty() and _run.step == BeginnerSteps.WHEEL_SWAP and _strength > 0.0 \
			and not weapon_wheel.visible and not Input.is_action_pressed(&"weapon_swap")
	if not _hold_key.visible:
		return
	var key := &"phone.beginner.hold_swap_key" if PhoneInput.enabled else &"beginner.hold_swap_key"
	_hold_key.text = tr(key).format({"key": TutorialHint.cap_text(&"weapon_swap")})
	_hold_key.reset_size()
	var cell := _rect_of(weapon_cell)
	_hold_key.position = Vector2(cell.get_center().x - _hold_key.size.x * 0.5, cell.position.y - _hold_key.size.y - 12.0)
	_hold_key.modulate.a = _strength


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
	if _run.practice.is_empty() and _run.step in [BeginnerSteps.MOVE, BeginnerSteps.BUILD_ARROW, BeginnerSteps.BUILD_CANNON,
			BeginnerSteps.GIFT_MITHRIL, BeginnerSteps.GIFT_SMITHY]:
		return true
	if _run.step == BeginnerSteps.LURE:
		return fmod(since, frame_time + frame_pause) < frame_time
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
	if _run.overlay != BeginnerSteps.OFF or _run.is_quiet():
		return
	# The attack, the dash and the Battlecry of the beginner run light nothing: the fight goes on.
	if _run.practice.is_empty() and _run.step in BeginnerSteps.ON_THE_MOVE:
		return
	match _run.step:
		BeginnerSteps.MOVE:
			# The phone's joystick until the first steps; a PC has its keys beside the commander. A stall
			# opened meanwhile is left in full view.
			if PhoneInput.enabled and not _run.has_moved() and not TownStallPanel.is_any_open(get_tree()):
				_light_phone(&"stick_rect")
		BeginnerSteps.BUILD_ARROW, BeginnerSteps.BUILD_CANNON:
			_light_slot()
		BeginnerSteps.FIRST_ATTACK, BeginnerSteps.DASH:
			var attack := _run.step == BeginnerSteps.FIRST_ATTACK
			if attack:
				_light_circle(_hero_on_canvas(), freeze_radius)
			else:
				_light_swing()
				if not PhoneInput.enabled:
					_light_cell(get_parent().get_node(^"DashCell") as Control)
			if PhoneInput.enabled:
				_light_phone(&"attack_rect" if attack else &"dash_rect")
		BeginnerSteps.CARD_SKILL, BeginnerSteps.CARD_TOWER, BeginnerSteps.CARD_PASSIVE:
			_light_cards()
			if _run.practice.is_empty() and bool(reward_pick.get(&"opened")) and _shown(kinds_card):
				_light_box(kinds_card.call(&"row_of", _run.step) as Control, 8.0, 3.0)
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
				if _run.practice.is_empty() and _run.step == BeginnerSteps.COUNTDOWN2 and _shown(wave_clock):
					_light_box(wave_clock, 10.0)
		BeginnerSteps.GIFT_MITHRIL:
			# The fight goes on through the lesson, so the speed buttons always take their clicks.
			if _run.gift == &"":
				_clicks.append(_rect_of(speed_buttons))
			# On the way to the gate nothing is lit: the arrow leads there (_lead_the_way).
			if _run.mithril_repaired() or _run.walks_to_repair():
				return
			_buys_from = Vector2.DOWN
			_buys.append(_rect_of(fortress_repair))
			_clicks.append(_rect_of(fortress_repair))
			_light_cell(fortress_repair)
			_light_fortress_bar()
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
		BeginnerSteps.GIFT_SMITHY:
			if _run.gift == &"":
				_light_smithy()
		BeginnerSteps.CARD_RISE:
			_light_risen_cards()
		BeginnerSteps.CARD_MORE, BeginnerSteps.SWAP_AGAIN:
			_light_wanted_cards()
		BeginnerSteps.SWAP_PICK:
			for choice in reward_pick.call(&"get_swap_choices"):
				_light_cell(choice as Control)


## A round control of the phone, by the PhoneControls method that gives its rect.
func _light_phone(rect_of: StringName) -> void:
	var controls := get_parent().get_node_or_null(^"PhoneControls") as Control
	if controls != null:
		var rect: Rect2 = get_global_transform().affine_inverse() * (controls.call(rect_of) as Rect2)
		_light_circle(rect.get_center(), rect.size.x * 0.5)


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
	reward_pick.call(&"nag_now")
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
	var press := smithy_panel.call(&"get_button", _run.smithy_weapon(), &"RepairFull") as Control
	if press != null and press.is_visible_in_tree():
		# The button left of it mends only a part, so the arrow comes from below.
		_buys_from = Vector2.DOWN
		_buys.append(_rect_of(press))
		if _run.practice == &"trade" or _run.step == BeginnerSteps.GIFT_SMITHY:
			_clicks.append_array(_buys)
			_light_box(press, 10.0)
			_light_box(smithy_panel.get_node(^"%PurseValue").get_parent() as Control, 10.0)
			return
	_light_box(smithy_panel.get_node(^"Window") as Control, 18.0)


## Each arrow lies beside its button and breathes toward it, like the one that shows the way.
func _draw_buy_arrows() -> void:
	var push := sin(TimeManager.real_time * 4.0) * 6.0
	if _reminded() != &"":
		_draw_reminder(push)
	if _run.step == BeginnerSteps.FIRST_ATTACK and _has_target:
		_draw_attack_cue(push)
		return
	if _run.walks_to_repair():
		# Over the commander, where to go for the repair.
		_draw_caption(_hero_on_canvas() - Vector2(0.0, freeze_radius * 0.5),
				tr(&"phone.beginner.go_repair" if PhoneInput.enabled else &"beginner.go_repair.where"))
		return
	var stall := TownArea.STALL_SHOP if _run.guides_to_shop() else _run.market_target()
	# Once the smithy is in sight an arrow hangs over it too, beside the one that leads there.
	if stall == TownArea.STALL_NONE and _run.leads_to_smithy():
		stall = TownArea.STALL_SMITHY
	if stall != TownArea.STALL_NONE and not _shown(shop_panel) and not _shown(smithy_panel):
		var front := stall_prompt.stall_front(stall)
		var camera := get_viewport().get_camera_3d()
		if front.is_finite() and camera != null and TownMarkers.on_screen(camera, front, _stall_margin()):
			var tip := _on_canvas(front) + Vector2.UP * (18.0 + push)
			TownArrow.draw_head(_arrows, tip, Vector2.DOWN, buy_arrow_length * 1.5, guide_color, _guide_arrow.outline)
	# Beside a light the arrows wait for it to come the first time.
	if not _lit.is_empty() and not _arrows_on or _run.prompt_pending():
		return
	for button in _buys:
		var tip := button.get_center() + _buys_from * (button.size * 0.5 + Vector2.ONE * (buy_arrow_gap - push))
		TownArrow.draw_head(_arrows, tip, -_buys_from, buy_arrow_length, guide_color, _guide_arrow.outline)


## The arrow and caption draw on the foreground canvas, above the dim shader.
func _draw_attack_cue(push: float) -> void:
	var origin := _hero_on_canvas() + Vector2.UP * (freeze_radius + buy_arrow_gap)
	var caption := tr(&"phone.beginner.first_attack" if PhoneInput.enabled else &"beginner.first_attack.where")
	_draw_caption(origin - Vector2(0.0, buy_arrow_length + 24.0), caption)
	TownArrow.draw_head(_arrows, origin + Vector2.DOWN * push, Vector2.DOWN, buy_arrow_length, guide_color, _guide_arrow.outline)


func _caption_px() -> int:
	return 38 if PhoneInput.enabled else 34


## A line of the guide's words over the dim, its baseline centred on this point and kept on screen.
func _draw_caption(centre: Vector2, caption: String) -> void:
	var font := get_theme_default_font()
	var px := _caption_px()
	var width := font.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var at := centre - Vector2(width * 0.5, 0.0)
	at.x = clampf(at.x, 16.0, maxf(16.0, size.x - width - 16.0))
	_arrows.draw_string_outline(font, at, caption, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 10, CAPTION_OUTLINE)
	_arrows.draw_string(font, at, caption, HORIZONTAL_ALIGNMENT_LEFT, -1, px, CAPTION_COLOR)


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
	if _run.leads_to_smithy():
		if not _shown(shop_panel) and not _shown(smithy_panel):
			_guide_arrow.point_at(hero.global_position, area.smithy_point.global_position, camera, delta)
		return
	if _run.step == BeginnerSteps.GO_REPAIR or _run.walks_to_repair():
		_guide_arrow.point_at(hero.global_position, _run.stage.repair_spot(), camera, delta)
	# The trail on the ground leads the way out. A step done in an earlier run shows nothing: the beacon
	# over the gate is enough.
	if not BeginnerSteps.GATE_STEPS.has(_run.step) or _run.leads_out() or _run.is_quiet():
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
	var no_stalls := BeginnerSteps.NO_STALLS.has(step)
	if _run.practice.is_empty():
		# The stalls are open from the start of the run. Only the build lesson shuts them, and the
		# panel open as it begins, so the lit slot is not under a window.
		no_stalls = step in [BeginnerSteps.BUILD_ARROW, BeginnerSteps.BUILD_CANNON] and not _run.is_quiet()
		if no_stalls:
			shop_panel.hide()
			smithy_panel.hide()
	stall_prompt.visible = not no_stalls
	if _run.practice == &"trade":
		var target := _run.market_target()
		if target == TownArea.STALL_NONE:
			stall_prompt.hide()
		if target != TownArea.STALL_SHOP:
			shop_panel.hide()
		if target != TownArea.STALL_SMITHY:
			smithy_panel.hide()
	reward_pick.call(&"refresh")
	if BeginnerRun.holds_drawer(get_tree()):
		# A lesson the cards would hide, such as the Battlecry coming while they are looked at.
		reward_pick.call(&"collapse")
	if _run.practice.is_empty() and _step_before in BeginnerSteps.CARD_STEPS and not BeginnerSteps.CARD_LESSON.has(step):
		# The cards lesson is over: the fight comes back under the drawer.
		reward_pick.call(&"collapse")
	match step:
		BeginnerSteps.WATCH_TOWER, BeginnerSteps.CHARACTER, BeginnerSteps.WHEEL_SWAP:
			reward_pick.call(&"collapse")
		BeginnerSteps.CARD_PASSIVE:
			# The drawer comes back by itself after the look at the tower.
			if _run.practice.is_empty():
				reward_pick.call(&"expand")
		BeginnerSteps.WATCH_SIEGE, BeginnerSteps.COUNTDOWN2:
			if _step_before == BeginnerSteps.CARD_PASSIVE:
				reward_pick.call(&"collapse")
		BeginnerSteps.CARD_RISE:
			_show_affordable_cards()
		BeginnerSteps.FREE, BeginnerSteps.OFF:
			# The fight moves again: the cards would hide it. The skill swap is made in the drawer
			# itself, which stays open as the player left it.
			if _step_before in BeginnerSteps.ASIDES and _step_before != BeginnerSteps.SWAP_PICK:
				reward_pick.call(&"collapse")
		BeginnerSteps.CAST:
			if _run.practice == &"skills":
				reward_pick.call(&"collapse")
		BeginnerSteps.DRINK, BeginnerSteps.LEAVE_AGAIN:
			shop_panel.hide()
		BeginnerSteps.CALL_WAVE:
			smithy_panel.hide()
	_step_before = step
