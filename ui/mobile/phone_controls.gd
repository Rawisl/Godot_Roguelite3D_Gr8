extends Control
## Phone-only hit regions. The HUD cells keep drawing their live run data.

const STRIKE := preload("res://art/icons/frontline_mode_icon.png")
const DASH_ICON := preload("res://art/icons/dash_icon.png")
const WALK := [&"move_left", &"move_right", &"move_up", &"move_down"]
const SKILLS := [&"skill_1", &"skill_2", &"skill_3"]
const RIM := Color("#e5c381")
const PLATE := Color(0.09, 0.075, 0.065, 0.68)
const KNOB := Color("#665541d4")
const COMMANDER := preload("res://entities/commander/commander.gd")
## The skill stick round the held button: its ring and knob radius and the knob's travel in design
## pixels, as wide as the walking stick so a small push does not swing the aim. The knob's push maps
## onto the map round the commander: the rim of the ring is the skill's full reach. A finger must
## leave the dead zone (a share of the travel) before it aims by hand; until then the lift is a tap.
const AIM_RING := 140.0
const AIM_KNOB := 40.0
const AIM_TRAVEL := 112.0
const AIM_DEAD_ZONE := 0.3
## The corner that walks: its right and top edge, in shares of the screen. A finger anywhere in it is the middle of
## the stick until it lifts; what stands on the field under it hears nothing.
const WALK_CORNER := Vector2(0.36, 0.45)
const WALK_CORNER_PORTRAIT := Vector2(0.55, 0.70)
## Parts of the HUD whose buttons a second finger presses too (_button_under), the one on top first.
const TAPPED_PARTS: Array[NodePath] = [^"../RevivePick", ^"../RewardPick", ^"../TutorialHint", ^"../HazardGuideButton", ^"../SpeedButtons",
		^"../HazardHud", ^"../StartWaveButton", ^"../EmergencyRepair"]

## The gate button: where it sits and its phone.interact.* label (empty while hidden).
var _interact := Vector2.ZERO
var _interact_label: StringName = &""
var _aim_slot := -1
var _aim_origin := Vector2.ZERO
var _aim_drag := Vector2.ZERO
## The held skill's reach and area, and the enemy a tap would aim at (picked as the finger lands).
var _aim: SkillAim
## Where the picked enemy stood when the button went down: the aim stays there until the finger moves.
var _aim_fixed := Vector3.INF
## True once the finger moved past the dead zone: the skill then goes where the finger points.
## A slip in the first CommanderInput.AIM_GRACE seconds does not count.
var _aim_moved := false
var _aim_since := 0.0
var _cancel_at := Vector2.ZERO
var _cancel_skill := false
var _weapon_position := Vector2.ZERO
var _weapon_scale := Vector2.ONE
var _weapon_tween: Tween
var _outside_fingers: Dictionary = {}
## The finger that landed on the open field, -1 while none is down (_unhandled_input).
var _field_finger := -1
## The win has the screen (EventBus.victory_hold_changed).
var _is_won := false
var _scroll_finger := -1
var _scroll_start := Vector2.ZERO
var _scroll_initial := 0
var _swiping := false
var _suppress_mouse := false
## Where the stick rests, and where it is now: under the finger that came down in the corner.
var _stick := Vector2.ZERO
var _stick_at := Vector2.ZERO
var _attack := Vector2.ZERO
var _dash := Vector2.ZERO
## The beginner run keeps the dash off screen until it hands it over.
var _dash_hidden := false
var _drawer := Control.new()
var _panel_bodies: Dictionary[Control, ScrollContainer] = {}
var _body: ScrollContainer
@onready var _dock: VBoxContainer = $"../DrawerMotion/Dock"
var _dash_seconds := 0
var _pause := Vector2.ZERO
var _more := Vector2.ZERO
var _status_layout: Dictionary[Control, Transform2D] = {}
var _axis := Vector2.ZERO
var _factor := 1.0
## The round plates by size and colours, ready to be laid down (_plate).
var _plates: Dictionary[Array, WoodMesh] = {}
var _fingers: Dictionary[int, StringName] = {}
## The finger that came down on the stick and where it is now, kept until it lifts (-1 for none): a pause, a
## dialog or a hidden HUD lets the stick go, and the finger still on it walks on after it.
var _walk_finger := -1
var _walk_point := Vector2.ZERO
var _swap_origin := Vector2.ZERO
var _swap_delta := Vector2.ZERO
var _swap: WeaponSwap
## Fingers other than the first that came down on a button of the HUD, and which: only the first finger
## is turned into a mouse click, so with it on the stick a card could not be bought.
var _second_taps: Dictionary[int, BaseButton] = {}
## The finger the engine turns into the mouse: the first one down while no other is (-1 for none).
var _mouse_finger := -1
@onready var _skills: Control = $"../SkillBar/ActiveRow"
@onready var _passive: Control = $"../SkillBar/PassiveRow"
@onready var _weapon: Control = $"../WeaponSwapCell"
@onready var _battle_cry: Control = $"../BattleCryCell"
@onready var _supplies: SuppliesBar = $"../SuppliesBar"
@onready var _deck: WaveDeck = $"../WaveDeckSlot"
@onready var _wheel: WeaponWheel = $"../WeaponWheel"
@onready var _toasts: Control = $"../AlertLayer/ToastColumn"

func _ready() -> void:
	add_to_group(&"phone_controls")
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	for slot: SkillCell in _skills.get_children():
		slot.set_key("")
	# The dash button here is drawn by _draw, so the PC cell stays out of the way. Its own
	# process would show it again when the beginner run hands the dash over.
	var dash_cell := $"../DashCell" as Control
	dash_cell.hide()
	dash_cell.set_process(false)
	_weapon.get_node("KeyCap").hide()
	_weapon.get_node("Divider").hide()
	var motion := _dock.get_parent()
	_drawer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	motion.add_child(_drawer)
	_dock.reparent(_drawer, false)
	_dock.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_dock.alignment = BoxContainer.ALIGNMENT_BEGIN
	for panel: Control in _dock.get_children():
		panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
		var column := panel.get_node("VBoxContainer") as VBoxContainer
		var scroll := ScrollContainer.new()
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
		scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
		var content := VBoxContainer.new()
		content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		content.add_theme_constant_override("separation", column.get_theme_constant("separation"))
		var rows := column.get_children()
		column.add_child(scroll)
		scroll.add_child(content)
		for row in rows:
			# A phone has no Esc key to point at.
			if row.name == &"Foot":
				row.hide()
			if row.name != &"Heading":
				row.reparent(content, false)
		_panel_bodies[panel] = scroll
		panel.visibility_changed.connect(_refresh_drawer)
	_refresh_drawer()
	_wheel.pointer = _wheel_point
	_deck.phone_list_opened.connect(_reset)
	for part in ["StatusPlate", "FortressBar", "CommanderStatus", "XpBar", "AuraIndicator", "ChestRow", "ResourceRow",
			"EmergencyRepair", "StatusRow"]:
		var control := get_parent().get_node(part) as Control
		_status_layout[control] = control.get_transform()
	_style_speed()
	resized.connect(_layout)
	visibility_changed.connect(_reset)
	EventBus.pause_changed.connect(_reset.unbind(1))
	EventBus.state_changed.connect(_reset.unbind(2))
	EventBus.victory_hold_changed.connect(_on_victory_hold_changed)
	EventBus.skill_cooldown_changed.connect(_cooldown_changed)
	ScreenManager.dialog_context_changed.connect(_reset)
	_layout()

## Toasts are smaller on a phone: they sit by the corner buttons instead of over the fight.
var toast_scale := 0.9
## Share of the screen width the status plate (health, gold, mithril) takes in landscape.
var status_share := 0.27
## The wave's cards under the portrait: their gap to the left edge and to the plate above, in
## shares of the button unit.
var deck_edge := 0.1
var deck_gap := 0.2
## Gap above and below the commander's effects, in units.
var effects_gap := 0.08

func _layout() -> void:
	_reset()
	var area := Rect2(Vector2.ZERO, size)
	if not OS.has_feature("web"):
		var safe := Rect2(DisplayServer.get_display_safe_area())
		safe.position -= Vector2(DisplayServer.window_get_position())
		var native_to_ui := size / Vector2(DisplayServer.window_get_size()).max(Vector2.ONE)
		var clipped := area.intersection(Rect2(safe.position * native_to_ui, safe.size * native_to_ui))
		if clipped.has_area():
			area = clipped
	var portrait := area.size.y > area.size.x
	# The web page covers a portrait phone with a rotate screen; the fight must not go on behind it.
	if portrait and OS.has_feature("web") and is_visible_in_tree() and not TimeManager.is_paused and not ScreenManager.has_dialog():
		GameState.open_pause()
	var unit := minf(area.size.x * 0.14, area.size.y * 0.135)
	_factor = unit / 140.0
	var at := func(x: float, y: float) -> Vector2: return area.position + area.size * Vector2(x, y)
	_stick = at.call(0.16, 0.78 if not portrait else 0.87)
	if _walk_finger == -1:
		_stick_at = _stick
	_attack = at.call(0.915 if not portrait else 0.86, 0.795 if not portrait else 0.875)
	_dash = at.call(0.956 if not portrait else 0.921, 0.46)
	var angles := [182.0, 224.0, 267.0]
	for i in SKILLS.size():
		_place(_skills.get_child(i), _attack + Vector2.RIGHT.rotated(deg_to_rad(angles[i])) * 1.65 * unit, 0.96 * unit)
	var cry_center := _attack + Vector2(-2.75, 0.60) * unit
	_place(_battle_cry, cry_center, 124.0 * _factor)
	# Above the skills, clear of the dash button: only shown by a gate or a stall.
	_interact = _attack + Vector2(-1.95, -2.55) * unit
	var swap_center := cry_center - Vector2(unit, 0)

	_place(_weapon, swap_center, 0.89 * unit)
	# Smaller than the buttons beside it: it is not one.
	_place(_passive, swap_center - Vector2(0.86 * unit, 0), 0.6 * unit)
	_weapon_scale = _weapon.scale
	_weapon_position = _weapon.position
	_cancel_at = at.call(0.76, 0.40 if not portrait else 0.60)
	_pause = at.call(0.967 if not portrait else 0.923, 0.082 if not portrait else 0.043)
	_more = _pause - Vector2(1.02 * unit, 0)
	# Same disc size as pause and the character button: 47 px radius at _factor 1.
	_place($"../SpeedButtons", _more - Vector2(1.02 * unit, 0), 94.0 * _factor)
	_place($"../HazardHud", _pause + Vector2(0, unit), 0.82 * unit)
	# Wider than its share on PC so the health, gold and mithril numbers read on a small screen.
	var status_ratio := area.size.x * (0.49 if portrait else status_share) / 529.0
	for part: Control in _status_layout:
		var original := _status_layout[part]
		part.scale = original.get_scale() * status_ratio
		part.position = area.position + original.origin * status_ratio
	var wave_center: Vector2 = at.call(0.50, 0.14 if portrait else 0.082)
	var counter: Control = $"../WaveCounter"
	_place(counter, wave_center, area.size.x * (0.30 if portrait else 0.15))
	# The bar of the sword's rage or charge hangs under the clock, which is under the counter.
	var clock_end := (counter.get_node(^"Clock") as Control).get_rect().end.y - counter.size.y * 0.5
	for bar: Control in [$"../RageBar", $"../ThunderBar"]:
		_place(bar, wave_center + Vector2(0.0, (clock_end + 8.0 + bar.size.y * 0.5) * counter.scale.y), bar.size.x * counter.scale.x)
	# On a campaign map the button sits in the wave plate and goes with it.
	var next_wave := get_node_or_null("../StartWaveButton") as Control
	if next_wave != null:
		_place(next_wave, at.call(0.74 if portrait else 0.62, 0.14 if portrait else 0.082), 0.84 * unit)
	var weather := get_node_or_null("../WeatherChip") as Control
	if weather != null:
		_place(weather, at.call(0.86 if portrait else 0.69, 0.14 if portrait else 0.082), 0.6 * unit)
	# The potion (and the scroll, where there is one) sits over the gap between the sword swap and the taunt, in reach of
	# the thumb that fights.
	_supplies.scale = Vector2.ONE * 0.74 * unit / 84.0
	var supplies_width := _supplies.get_combined_minimum_size().x
	_supplies.global_position = swap_center + Vector2(0.5, -0.9) * unit - Vector2(supplies_width, 84.0) * 0.5 * _supplies.scale
	var plate := ($"../StatusPlate" as Control).get_global_rect()
	# The wave's cards hang under the commander's portrait against the left edge, clear of the skill
	# drawer at the bottom; their list opens downward over the field.
	_place(_deck, Vector2.ZERO, 0.84 * unit)
	var deck_rect := _deck.get_global_rect()
	var deck_at := area.position + Vector2(deck_edge * unit, plate.end.y - area.position.y + deck_gap * unit) + deck_rect.size * 0.5
	_deck.global_position += deck_at - deck_rect.get_center()
	# The commander's effects stand right of them, a lesson card under the effects.
	var effects: Control = $"../StatusRow"
	effects.global_position = Vector2(_deck.get_global_rect().end.x + deck_gap * unit, plate.end.y + effects_gap * unit)
	var effects_end := effects.position.y + effects.custom_minimum_size.y * effects.scale.y
	for hint: Control in [$"../TutorialHint", $"../BeginnerHint"]:
		hint.scale = Vector2.ONE * minf(area.size.x * (0.73 if portrait else 0.24), area.size.y * 0.5) / maxf(hint.size.x, 1)
		# Under the status plate, and high enough that the card ends above the stick.
		hint.position = at.call(0.012, 0.23 if portrait else 0.0)
		if not portrait:
			# Right of the wave's cards, which sit under the portrait.
			hint.position = Vector2(_deck.get_global_rect().end.x + deck_gap * unit, effects_end + effects_gap * unit)
	_layout_drawer(area, portrait)
	var weapon_center: CenterContainer = $"../WeaponOverlay/Center"
	var weapon_panel: Control = weapon_center.get_child(0)
	var weapon_size := weapon_panel.get_combined_minimum_size().max(Vector2.ONE)
	var weapon_zoom := minf(0.92, minf(area.size.x * 0.88 / weapon_size.x, area.size.y * 0.78 / weapon_size.y))
	weapon_center.pivot_offset = weapon_center.size * 0.5
	weapon_center.scale = Vector2.ONE * weapon_zoom
	# Top right under the round buttons, newest first and growing down, clear of the fight in the
	# middle.
	_toasts.scale = Vector2.ONE * toast_scale
	_toasts.global_position = Vector2(area.end.x - 0.12 * unit - _toasts.size.x * toast_scale, _pause.y + 0.62 * unit)
	queue_redraw()

## The speed button joins pause and the character button: a dark disc, gold rim and gold marks.
func _style_speed() -> void:
	var speed: Control = $"../SpeedButtons"
	var cycle := speed.get_node("Cycle") as Button
	var radius := cycle.custom_minimum_size.x * 0.5
	for state: StringName in [&"normal", &"hover", &"pressed", &"hover_pressed", &"disabled"]:
		var disc := StyleBoxFlat.new()
		disc.bg_color = PLATE.lightened(0.24) if state in [&"pressed", &"hover_pressed"] else PLATE
		disc.border_color = RIM if state != &"disabled" else Color(RIM, 0.45)
		disc.set_border_width_all(3)
		disc.set_corner_radius_all(ceili(radius))
		disc.anti_aliasing = true
		cycle.add_theme_stylebox_override(state, disc)
	speed.mark_color = RIM
	speed.mark_outline = Color.TRANSPARENT
	speed.refresh()

func _layout_drawer(area: Rect2, portrait: bool) -> void:
	var width := area.size.x * (0.73 if portrait else 0.32)
	var height := area.size.y * 0.66
	var zoom := width / 460.0
	_drawer.scale = Vector2.ONE * zoom
	_drawer.size = Vector2(width, height) / zoom
	_drawer.position = area.end - Vector2(width + area.size.x * 0.025, height + area.size.y * 0.035)

func _refresh_drawer() -> void:
	_body = null
	_scroll_finger = -1
	_swiping = false
	for panel: Control in _panel_bodies:
		if panel.visible:
			_body = _panel_bodies[panel]
			_body.scroll_vertical = 0
			break
	_drawer.visible = _body != null
	if _drawer.visible:
		_reset()

func _place(cell: Control, center: Vector2, diameter: float) -> void:
	cell.scale = Vector2.ONE * diameter / cell.size.x
	# A cell that bumps around its middle keeps that pivot; the scaled box still lands on center.
	cell.global_position = center - cell.size * cell.scale * 0.5 - cell.pivot_offset * (Vector2.ONE - cell.scale)

## All the plates in one draw call, then the pictures and words on them: each circle and arc handed to the canvas by
## itself is up to three. The controls are redrawn each frame the stick moves.
func _draw() -> void:
	var mesh := WoodMesh.new(get_canvas_item())
	_plate(mesh, _stick_at, 135, PLATE, 3, Color(RIM, 0.52), 64)
	_plate(mesh, _stick_at + _axis * 72 * _factor, 56, KNOB, 3, RIM)
	_plate(mesh, _attack, 103, PLATE.lightened(0.25) if _fingers.values().has(&"attack") else PLATE, 5, RIM, 64)
	if not _dash_hidden:
		_disc(mesh, _dash, 69, &"dodge")
	if not _interact_label.is_empty():
		_disc(mesh, _interact, 66, &"interact")
	_disc(mesh, _pause, 47, &"pause")
	for x: float in [-10.0, 10.0]:
		mesh.line(_pause + Vector2(x, -18) * _factor, _pause + Vector2(x, 18) * _factor, 10 * _factor, RIM)
	# The character button, as on PC: a head over shoulders opens the character panel.
	_disc(mesh, _more, 47, &"character_status")
	mesh.disc(_more + Vector2(0, -10) * _factor, 11 * _factor, RIM, 20)
	mesh.arc(_more + Vector2(0, 21) * _factor, 19 * _factor, PI, TAU, 7 * _factor, RIM, 16)
	mesh.flush()
	var icon_size := Vector2.ONE * 103 * _factor * 1.45
	draw_texture_rect(STRIKE, Rect2(_attack - icon_size * 0.5, icon_size), false)
	var font := get_theme_default_font()
	if not _interact_label.is_empty():
		var label_size := maxi(1, roundi(30 * _factor))
		var lines := tr(_interact_label).split(" ", false, 1)
		var top := -(font.get_height(label_size) * lines.size()) * 0.5 + font.get_ascent(label_size)
		draw_multiline_string(font, _interact + Vector2(-66 * _factor, top), "\n".join(lines),
				HORIZONTAL_ALIGNMENT_CENTER, 132 * _factor, label_size, 2, RIM)
	if _aim_slot >= 0:
		_plate(mesh, _aim_origin, AIM_RING, PLATE, 3, RIM, 64)
		# The dead zone: lifting inside it is a tap on the nearest enemy.
		_plate(mesh, _aim_origin, AIM_DEAD_ZONE * AIM_TRAVEL, Color.TRANSPARENT, 2, Color(RIM, 0.35), 40)
		_plate(mesh, _aim_origin + (_aim_axis() * AIM_TRAVEL * _factor if _aim_moved else Vector2.ZERO), AIM_KNOB, KNOB, 3, RIM, 40)
		_disc(mesh, _cancel_at, 65, &"cancel")
		var color := Color.ORANGE_RED if _cancel_skill else RIM
		for diagonal: Vector2 in [Vector2(1, 1), Vector2(1, -1)]:
			mesh.line(_cancel_at - diagonal * 23 * _factor, _cancel_at + diagonal * 23 * _factor, 6 * _factor, color)
		mesh.flush()
	if not _dash_hidden:
		_draw_dash(font)


## The dashing fox; while it cools down the icon dims behind the seconds left.
func _draw_dash(font: Font) -> void:
	var cooling := _dash_seconds > 0
	var icon_size := Vector2.ONE * 112 * _factor
	draw_texture_rect(DASH_ICON, Rect2(_dash - icon_size * 0.5, icon_size), false,
		Color(1, 1, 1, 0.3 if cooling else 1.0))
	if cooling:
		var px := maxi(1, roundi(46 * _factor))
		draw_string(font, _dash + Vector2(-69 * _factor, (font.get_ascent(px) - font.get_descent(px)) * 0.5),
			str(_dash_seconds), HORIZONTAL_ALIGNMENT_CENTER, 138 * _factor, px, Color.WHITE)


func _cooldown_changed(id: StringName, remaining: float, _total: float) -> void:
	if id == &"dodge":
		_dash_seconds = ceili(remaining)
		queue_redraw()

func _disc(mesh: WoodMesh, center: Vector2, radius: float, action: StringName) -> void:
	_plate(mesh, center, radius, PLATE.lightened(0.24) if _fingers.values().has(action) else PLATE, 3, RIM)


## A round plate with its rim, in design pixels. Each kind is worked out once and then laid down where it is needed.
func _plate(mesh: WoodMesh, center: Vector2, radius: float, color: Color, rim_width: float, rim: Color, corners := 48) -> void:
	var kind := [radius * _factor, color, rim_width * _factor, rim]
	if not _plates.has(kind):
		var plate := WoodMesh.new()
		if color.a > 0.0:
			plate.disc(Vector2.ZERO, radius * _factor, color, corners)
		plate.arc(Vector2.ZERO, radius * _factor, 0.0, TAU, rim_width * _factor, rim, corners)
		_plates[kind] = plate
	mesh.stamp(_plates[kind], Transform2D(0.0, center))


func _region(point: Vector2) -> StringName:
	var button := _button_at(point)
	return &"walk" if button.is_empty() and _in_walk_corner(point) else button


## The walking corner without what else is drawn in it (the wave's cards and their list).
func _in_walk_corner(point: Vector2) -> bool:
	var corner := WALK_CORNER_PORTRAIT if size.y > size.x else WALK_CORNER
	if point.x > size.x * corner.x or point.y < size.y * corner.y or _deck.phone_list_is_open():
		return false
	return not (_deck.is_visible_in_tree() and _deck.get_global_rect().has_point(get_global_transform() * point))


func _button_at(point: Vector2) -> StringName:
	if not _interact_label.is_empty() and point.distance_to(_interact) <= 68 * _factor:
		return &"interact"
	if point.distance_to(_pause) <= 61 * _factor:
		return &"pause"
	if point.distance_to(_more) <= 61 * _factor:
		return &"character_status"
	if not _dash_hidden and point.distance_to(_dash) <= 70 * _factor:
		return &"dodge"
	if _battle_cry.is_visible_in_tree() and _inside_cell(_battle_cry, point):
		return &"battle_cry"
	var plate: Rect2 = $"../StatusPlate".get_global_rect()
	if point.distance_to(plate.position + Vector2.ONE * plate.size.y * 0.45) <= plate.size.y * 0.43:
		return &"character_status"
	if point.distance_to(_stick) <= 138 * _factor:
		return &"walk"
	if point.distance_to(_attack) <= 105 * _factor:
		return &"attack"
	for i in SKILLS.size():
		var cell := _skills.get_child(i) as Control
		if cell.is_visible_in_tree() and _inside_cell(cell, point):
			return SKILLS[i]
	if _weapon.is_visible_in_tree() and _inside_cell(_weapon, point):
		return &"weapon_swap"
	return &""

func _inside_cell(cell: Control, point: Vector2) -> bool:
	var rect := cell.get_global_rect()
	return (get_global_transform() * point).distance_to(rect.get_center()) <= rect.size.x * 0.5

func _has_point(point: Vector2) -> bool:
	return is_node_ready() and not _region(point).is_empty()

## True when a press at this point of the viewport lands on one of the buttons or the stick.
func takes_press(viewport_point: Vector2) -> bool:
	return is_node_ready() and is_visible_in_tree() and _has_point(get_global_transform_with_canvas().affine_inverse() * viewport_point)

func _gui_input(event: InputEvent) -> void:
	if not event is InputEventScreenTouch or not event.pressed or event.canceled:
		return
	var action := _region(event.position)
	if action == &"walk":
		# Also when it cannot walk now (a second finger): the field under the corner never hears it.
		accept_event()
	if action.is_empty() or _fingers.values().has(action) or TimeManager.is_paused or ScreenManager.has_dialog():
		return
	accept_event()
	if _is_won and action != &"pause":
		return
	if action in SKILLS and (_aim_slot >= 0 or BeginnerRun.holds(get_tree(), action)):
		return
	_fingers[event.index] = action
	match action:
		&"pause":
			GameState.open_pause()
		&"walk":
			_walk_finger = event.index
			_walk_point = event.position
			_stick_at = _stick if event.position.distance_to(_stick) <= 138 * _factor else event.position
			_move(event.position)
		&"interact":
			_press_action(&"interact")
		&"skill_1", &"skill_2", &"skill_3":
			var held_commander := _commander()
			if held_commander != null and held_commander.is_hazard_held():
				# Waiting for the Hazard pillars: no aim, and the lift casts nothing.
				_fingers.erase(event.index)
				return
			if held_commander != null and held_commander.repress_skill(SKILLS.find(action)):
				# A second press of a running skill goes off at once and aims nothing.
				_fingers.erase(event.index)
				return
			_aim_slot = SKILLS.find(action)
			_aim_origin = get_global_transform().affine_inverse() * _skills.get_child(_aim_slot).get_global_rect().get_center()
			_aim_drag = Vector2.ZERO
			_cancel_skill = false
			_start_aim()
		&"weapon_swap":
			_animate_swap(0.82)
			_swap_origin = event.position
			_swap_delta = Vector2.ZERO
			var commander := get_tree().get_first_node_in_group(&"commander")
			_swap = commander.get_node_or_null("WeaponSwap") as WeaponSwap if commander != null else null
			if _swap != null:
				_swap.press()
		_:
			_press_action(action)
	queue_redraw()

func _animate_swap(fraction: float) -> void:
	if _weapon_tween:
		_weapon_tween.kill()
	_weapon_tween = create_tween().set_parallel(true)
	_weapon_tween.tween_property(_weapon, "position", _weapon_position + _weapon.size * _weapon_scale * (1.0 - fraction) * 0.5, 0.10)
	_weapon_tween.tween_property(_weapon, "scale", _weapon_scale * fraction, 0.10).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

func _press_action(action: StringName) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventAction.new()
		event.action = action
		event.pressed = pressed
		Input.parse_input_event(event)

## A finger that lands on the open field (no button took it) leads Blade Rain's swords: where it
## lands and where it drags meet the ground at the commander's feet (Commander.tap_point).
func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if not event.pressed:
			return
		_field_finger = event.index
	elif not (event is InputEventScreenDrag and event.index == _field_finger):
		return
	var commander := _commander()
	var camera := get_viewport().get_camera_3d()
	if commander == null or camera == null:
		return
	var hit: Variant = Plane(Vector3.UP, commander.global_position.y).intersects_ray(
			camera.project_ray_origin(event.position), camera.project_ray_normal(event.position))
	if hit is Vector3:
		commander.tap_point = hit
		commander.field_held = true

## Track the original finger even after it leaves the circular hit region.
func _input(event: InputEvent) -> void:
	# Heard here: the engine may still count the finger as one on a button and keep its lift from the field.
	if event is InputEventScreenTouch and not event.pressed and event.index == _field_finger:
		_field_finger = -1
	_follow_walk_finger(event)
	var clicks := _follow_mouse_finger(event)
	if _handle_drawer_input(event):
		get_viewport().set_input_as_handled()
		return
	if not clicks and _handle_second_tap(event):
		get_viewport().set_input_as_handled()
		return
	if not (event is InputEventScreenDrag or event is InputEventScreenTouch):
		return
	var action: StringName = _fingers.get(event.index, &"")
	if action.is_empty():
		return
	var point: Vector2 = get_global_transform_with_canvas().affine_inverse() * event.position
	if action in SKILLS:
		_aim_drag = point - _aim_origin
		_cancel_skill = point.distance_to(_cancel_at) <= 72 * _factor
		if _aim_drag.length() > AIM_DEAD_ZONE * AIM_TRAVEL * _factor and not CommanderInput.aim_in_grace(_aim_since):
			_aim_moved = true
		queue_redraw()
	if action == &"weapon_swap":
		_swap_delta = (point - _swap_origin) / _factor
		if _wheel.visible:
			_wheel.hover_at(_wheel_point())
	if event is InputEventScreenDrag:
		if action == &"walk":
			_move(point)
	elif not event.pressed or event.canceled:
		_fingers.erase(event.index)
		if action == &"walk":
			_set_axis(Vector2.ZERO)
		elif action in SKILLS:
			var commander := _commander()
			var spot: Variant = _aim_spot()
			if not event.canceled and not _cancel_skill and commander != null and spot != null and not BeginnerRun.holds(get_tree(), action):
				commander.cast_phone_skill(_aim_slot, spot)
			_end_aim()
		elif action == &"weapon_swap" and is_instance_valid(_swap):
			_animate_swap(1.0)
			if event.canceled:
				_swap.cancel()
			else:
				_swap.release()
		queue_redraw()
	get_viewport().set_input_as_handled()

## Keeps where the walking finger is, also while the stick is let go. The same finger coming down anew means its
## lift was never heard.
func _follow_walk_finger(event: InputEvent) -> void:
	if _walk_finger == -1 or not (event is InputEventScreenDrag or event is InputEventScreenTouch) or event.index != _walk_finger:
		return
	if event is InputEventScreenDrag:
		_walk_point = get_global_transform_with_canvas().affine_inverse() * event.position
	else:
		_let_stick_go()


## No finger is on the stick any more: it goes back to its place.
func _let_stick_go() -> void:
	_walk_finger = -1
	_stick_at = _stick
	queue_redraw()


## True while the stick may walk: not under a pause, a dialog, a hidden HUD or the win.
func _can_walk() -> bool:
	return is_visible_in_tree() and not _is_won and not TimeManager.is_paused and not ScreenManager.has_dialog()


## The stick was let go under a finger that never lifted: it walks on as soon as it may. The commander took the
## directions held before for old presses, so it is told to hear them again.
func _walk_on() -> void:
	if _walk_finger == -1 or _fingers.has(_walk_finger) or not _can_walk():
		return
	_fingers[_walk_finger] = &"walk"
	var commander := _commander()
	if commander != null:
		commander.command_input().free_moves()
	_move(_walk_point)


## True for a touch of the finger the engine also turns into the mouse, as it does: the first one
## down while no other is, until it lifts.
func _follow_mouse_finger(event: InputEvent) -> bool:
	var touch := event as InputEventScreenTouch
	if touch == null:
		return false
	var clicks := touch.index == _mouse_finger or (touch.pressed and _mouse_finger == -1)
	if touch.pressed and _mouse_finger == -1:
		_mouse_finger = touch.index
	elif not touch.pressed and touch.index == _mouse_finger:
		_mouse_finger = -1
	return clicks


## A second finger tapping the potion, the speed button or another button of TAPPED_PARTS presses it, while the first
## walks or aims (the first one is a click already). Like a click it counts wherever on the button it lifts: a thumb
## slips a little.
func _handle_second_tap(event: InputEvent) -> bool:
	var touch := event as InputEventScreenTouch
	# In co-op the run goes on behind an open menu.
	if touch == null or TimeManager.is_paused or ScreenManager.has_dialog() or GameState.is_menu_over_run() or TimeManager.is_screen_over_run():
		return false
	if touch.pressed:
		if _fingers.has(touch.index):
			return false
		var point: Vector2 = get_global_transform_with_canvas().affine_inverse() * touch.position
		var under := _button_under(touch.position) if _button_at(point).is_empty() else null
		if under == null:
			return false
		_second_taps[touch.index] = under
		return true
	if not _second_taps.has(touch.index):
		return false
	# Untyped: the button may be gone by now.
	var button: Variant = _second_taps[touch.index]
	_second_taps.erase(touch.index)
	if not touch.canceled and is_instance_valid(button) and _button_under(touch.position) == button:
		button.pressed.emit()
	return true


## The potion, the scroll or the button of TAPPED_PARTS on top under a point of the screen, null for none.
func _button_under(screen_point: Vector2) -> BaseButton:
	for item: StringName in [TownSupplies.POTION, TownSupplies.SCROLL]:
		var slot := _supplies.get_slot(item)
		if slot.is_visible_in_tree() and not slot.disabled \
				and slot._has_point(slot.get_global_transform_with_canvas().affine_inverse() * screen_point):
			return slot
	for path in TAPPED_PARTS:
		var part := get_node_or_null(path) as Control
		if part == null or not part.is_visible_in_tree():
			continue
		var found: BaseButton = null
		for node: Node in [part] + part.find_children("*", "BaseButton", true, false):
			var button := node as BaseButton
			if button == null or not button.is_visible_in_tree() or button.disabled or button.mouse_filter == Control.MOUSE_FILTER_IGNORE:
				continue
			if Rect2(Vector2.ZERO, button.size).has_point(button.get_global_transform_with_canvas().affine_inverse() * screen_point):
				found = button
		if found != null:
			return found
	return null


func _handle_drawer_input(event: InputEvent) -> bool:
	if not is_node_ready() or TimeManager.is_paused or ScreenManager.has_dialog():
		return false
	if event is InputEventMouse:
		return _suppress_mouse
	if not (event is InputEventScreenTouch or event is InputEventScreenDrag):
		return false
	var finger: int = event.index
	if _outside_fingers.has(finger):
		if event is InputEventScreenTouch and not event.pressed:
			var target: StringName = _outside_fingers[finger]
			_outside_fingers.erase(finger)
			if not event.canceled:
				if target == &"deck":
					_deck.close_phone_list()
				elif _drawer.visible:
					$"../PanelHost".close_all()
		return true
	if event is InputEventScreenTouch and event.pressed:
		_suppress_mouse = false
	if _deck.phone_list_is_open() and not _drawer.visible:
		if event is InputEventScreenTouch and event.pressed:
			if not _deck.phone_list_contains(event):
				_outside_fingers[finger] = &"deck"
				_suppress_mouse = true
				return true
			# Only the stack toggles the list. Entries are informational.
			if not Rect2(Vector2.ZERO, _deck.size).has_point(_deck.make_input_local(event).position):
				_suppress_mouse = true
				return true
		return false
	if not _drawer.visible:
		return false
	var local := _drawer.make_input_local(event)
	if event is InputEventScreenTouch and event.pressed:
		if not Rect2(Vector2.ZERO, _drawer.size).has_point(local.position):
			_outside_fingers[finger] = &"drawer"
			_suppress_mouse = true
			return true
		if _scroll_finger != -1:
			return true
		if not Rect2(Vector2.ZERO, _body.size).has_point(_body.make_input_local(event).position):
			return false
		_scroll_finger = finger
		_scroll_start = local.position
		_scroll_initial = _body.scroll_vertical
		_swiping = false
	elif finger == _scroll_finger:
		if event is InputEventScreenDrag:
			var dy: float = local.position.y - _scroll_start.y
			if absf(dy) > 10 or _swiping:
				_swiping = true
				_suppress_mouse = true
				_body.scroll_vertical = roundi(_scroll_initial - dy)
		else:
			_scroll_finger = -1
		return _swiping
	return false

func _wheel_point() -> Vector2:
	return _wheel.size * 0.5 + (_swap_delta * 2.0).limit_length(_wheel.outer_radius - 1.0)

func _move(point: Vector2) -> void:
	var axis := ((point - _stick_at) / (95 * _factor)).limit_length(1)
	_set_axis(axis if axis.length() >= 0.12 else Vector2.ZERO)

func _set_axis(axis: Vector2) -> void:
	_axis = axis
	var strengths := [-axis.x, axis.x, -axis.y, axis.y]
	for i in WALK.size():
		if strengths[i] > 0:
			Input.action_press(WALK[i], strengths[i])
		else:
			Input.action_release(WALK[i])
	queue_redraw()

## The win has the screen: the stick is let go and only the pause button answers.
func _on_victory_hold_changed(is_held: bool) -> void:
	_is_won = is_held
	_reset()

## Lets go of every button. The stick keeps walking under its finger where it may (a wave change, a drawer), as a
## held move key does on PC (CommanderInput._on_wave_state_changed).
func _reset() -> void:
	_end_aim()
	if _weapon_tween:
		_weapon_tween.kill()
		_weapon.scale = _weapon_scale
		_weapon.position = _weapon_position
	var walks := _walk_finger != -1 and _fingers.has(_walk_finger) and _can_walk()
	if not walks and _fingers.values().has(&"walk"):
		_set_axis(Vector2.ZERO)
	if is_instance_valid(_swap):
		_swap.cancel()
	_fingers.clear()
	if walks:
		_fingers[_walk_finger] = &"walk"
	_field_finger = -1
	queue_redraw()

## Shows the interact button by a gate; one tap on it walks through. A stall is opened by tapping
## the stall itself (TownStallPrompt), so it gets no button.
func _process(_delta: float) -> void:
	_walk_on()
	if _aim_slot >= 0:
		_show_aim()
	if _commander() != null:
		# A finger that rests on an enemy still leads the swords to it.
		_commander().field_held = _field_finger >= 0
	var label := _interact_now()
	if label != _interact_label:
		_interact_label = label
		queue_redraw()
	var dash_hidden := BeginnerRun.hides_action(get_tree(), &"dodge")
	if dash_hidden != _dash_hidden:
		_dash_hidden = dash_hidden
		queue_redraw()


## A skill button pressed: the nearest enemy in reach is picked at once (in front of the commander
## first, then behind it), its spot is kept, and the marker shows the skill's reach and where it would land. With
## no enemy in reach it goes ahead of the commander as far as it reaches. Nothing is cast until the finger lifts.
func _start_aim() -> void:
	_aim_moved = false
	_aim_since = TimeManager.real_time
	_aim_fixed = Vector3.INF
	var commander := _commander()
	_aim = SkillAim.of(commander.skill_runner, _aim_slot) if commander != null else null
	if _aim != null:
		var target := _aim.pick_target(commander, commander.aim_dir)
		if target != null:
			_aim_fixed = target.global_position
		else:
			# A short tap casts ahead, a drag still aims by hand.
			_aim_fixed = commander.global_position + commander.aim_dir * _aim.reach
	_show_aim()


func _end_aim() -> void:
	_aim_slot = -1
	_aim = null
	_aim_fixed = Vector3.INF
	_aim_moved = false
	var marker := _marker()
	if marker != null:
		marker.hide_aim()


## How far the finger pushed the skill stick, the rim at length 1, through the aim sensitivity setting.
func _aim_axis() -> Vector2:
	return (_aim_drag * SkillAim.sensitivity() / (AIM_TRAVEL * _factor)).limit_length(1.0)


## Where the held skill would land, through the skill's own clamps; null without a commander or a skill.
func _aim_spot() -> Variant:
	var commander := _commander()
	if commander == null or _aim == null:
		return null
	var from := commander.global_position
	var wish: Vector3
	if _aim.shape == SkillAim.Shape.AROUND:
		# A skill round the commander has no way to point: it is ready the moment the button is held.
		wish = from
	elif _aim_moved:
		var camera := get_viewport().get_camera_3d()
		if camera == null:
			return null
		var axis := _aim_axis()
		var forward := COMMANDER.flat_forward(camera.global_basis)
		var way := (forward.cross(Vector3.UP) * axis.x - forward * axis.y).normalized()
		wish = from + way * axis.length() * _aim.reach
	elif _aim_fixed.is_finite():
		wish = _aim_fixed
	else:
		return null
	return _aim.landing(commander.skill_runner.get_skill_id(_aim_slot), commander, wish, commander.aim_dir)


## The marker follows the finger, or stays where the picked enemy stood (ahead of the commander with nothing in
## reach) while the finger holds still.
func _show_aim() -> void:
	var marker := _marker()
	var commander := _commander()
	if marker == null or commander == null or _aim == null:
		return
	var spot: Variant = _aim_spot()
	if spot == null:
		return
	var state := SkillAimMarker.state_of(commander, _aim_slot)
	if _cancel_skill:
		state = SkillAimMarker.State.CANCEL
	marker.show_aim(_aim, commander.global_position, spot, state)


func _commander() -> COMMANDER:
	return get_tree().get_first_node_in_group(&"commander") as COMMANDER


func _marker() -> SkillAimMarker:
	return get_tree().get_first_node_in_group(&"skill_aim_marker") as SkillAimMarker


## The label of what tapping the button would do now, empty when there is no gate in reach.
func _interact_now() -> StringName:
	if not is_visible_in_tree() or TimeManager.is_paused or ScreenManager.has_dialog():
		return &""
	var gate := get_node_or_null(^"../TownGatePrompt")
	if gate != null and gate.call(&"can_interact"):
		return gate.call(&"interact_label")
	# Things on the field worked with the same button, such as a stone thrower.
	for prompt in get_tree().get_nodes_in_group(&"interact_prompt"):
		if prompt.call(&"can_interact"):
			return prompt.call(&"interact_label")
	return &""


## Tutorial cutouts follow the same positions and scale as the two drawn controls.
func attack_rect() -> Rect2:
	var half := Vector2.ONE * 106 * _factor
	return get_global_transform() * Rect2(_attack - half, half * 2)


func dash_rect() -> Rect2:
	var half := Vector2.ONE * 72 * _factor
	return get_global_transform() * Rect2(_dash - half, half * 2)


func stick_rect() -> Rect2:
	var half := Vector2.ONE * 138 * _factor
	return get_global_transform() * Rect2(_stick - half, half * 2)


func interact_rect() -> Rect2:
	if _interact_label.is_empty():
		return Rect2()
	var half := Vector2.ONE * 66 * _factor
	return get_global_transform() * Rect2(_interact - half, half * 2)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_EXIT_TREE:
		# The lift of a finger is not heard any more.
		_let_stick_go()
		_reset()
