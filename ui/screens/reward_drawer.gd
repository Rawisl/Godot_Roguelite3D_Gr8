extends Control

## Red alert mark right of the tab arrow while the gold covers every card on the table: disc colour,
## mark colour, centre in tab pixels and disc radius.
@export var alert_color := Color("d8262b")
@export var alert_mark_color := Color.WHITE
@export var alert_center := Vector2(182, 24)
@export var alert_radius := 12.0
## The mark beats while it shows: seconds per beat, the size it swells to, and a ring that spreads
## from it each beat up to this share of the radius while it fades. Reduced motion keeps it still.
@export var alert_beat_time := 1.2
@export var alert_beat_scale := 1.25
@export var alert_wave_scale := 2.3
@export var alert_wave_width := 3.0
## While a card can be paid, the tab's outline and its arrow glow like neon in their own colours,
## swelling and fading gently: seconds per pulse, glow width (pixels), glow strength at the low and
## high point of the pulse, how far the line itself always sits toward white (its bright core) and how
## much further it lifts at the high point. Reduced motion holds the glow still at its middle.
@export var neon_period := 1.6
@export var neon_glow_width := 16.0
@export var neon_glow_low := 0.35
@export var neon_glow_high := 0.8
@export var neon_core := 0.25
@export var neon_lift := 0.5
## Soft dark shadow round the tab's outline and arrow, so they stand off the ground behind the tab:
## colour, width (pixels) and layers.
@export var tab_shadow_color := Color(0, 0, 0, 0.5)
@export var tab_shadow_width := 14.0
@export var tab_shadow_layers := 3
## Steps from the glow's low point to its high one, and in a beat of the red mark: the tab is drawn again only when one
## of them moves on.
@export var neon_steps := 24
@export var alert_steps := 36
## While the drawer is shut and the gold covers every card on the table, the tab shakes hard once this has lasted
## nag_after seconds, and every hop_period seconds from then on.
## How long a shake lasts, how high it hops and how far it sways (tray pixels). Reduced motion keeps
## it still.
@export var nag_after := 8.0
@export var hop_period := 4.0
@export var hop_time := 0.9
@export var hop_height := 22.0
@export var hop_sway := 14.0
## Gold amount above the reroll button: font size of the number and size of the gold icon after it.
@export var wallet_font_size := 36
@export var wallet_icon_size := Vector2(40, 40)
## Rarity odds between the gold and the reroll button, in two rows (S and A, then B and C), each in
## the colour of its rank: font, font size and top of the block in tray pixels.
@export var odds_font: Font = preload("res://ui/theme/fonts/BeVietnamPro-Bold.ttf")
@export var odds_font_size := 19
@export var odds_top := 124.0
## On phones the tab also takes taps this far (tray pixels) above its top edge, so a thumb that
## lands just over it, clear of the system's home bar, still opens the drawer.
@export var phone_tab_reach := 22.0
## While the drawer is shut on a phone, the bottom middle of the screen this wide (share of the
## screen width) also opens it: the system's home bar lies there in landscape and eats taps on the tab.
@export var phone_bar_reach := 0.24

var _bar_reach: Button

var tray := Panel.new()
var frame := StyleBoxFlat.new()
var tab := Button.new()
var roll := Button.new()
var wallet := Label.new()
var wallet_box := HBoxContainer.new()
var wallet_icon := TextureRect.new()
var cost := Label.new()
var odds_grid := GridContainer.new()
## Odds labels by RewardConfig.Tier.
var odds_labels: Array[Label] = []
var opened := false
var motion: Tween
var spin: Tween
var spin_progress := 0.0
## At least one card can be paid: the tab glows.
var available := false
## Every card on the table can be paid: the red mark shows.
var all_available := false
var reduced_motion := false
## Since when (pausable real time) the drawer has been shut with a card it can pay, and since when
## the tab has been shaking; INF while it is still.
var _shut_since := 0.0
var _nag_from := INF
## A lesson asked for the shake (nag_now): one card that can be paid is enough until the drawer opens.
var _nag_asked := false
var _tab_rest := Vector2.ZERO
## The tab's drawing in ready pieces, so that a frame of its glow only lays them down (_draw_tab): what stands still by
## its look, and the glow by its step, both for the outline they were made for; the red mark by the step of its beat.
var _tab_edge := PackedVector2Array()
var _tab_still: Dictionary[int, WoodMesh] = {}
var _tab_neon: Dictionary[int, WoodMesh] = {}
var _tab_marks: Dictionary[int, WoodMesh] = {}
## The steps of the glow and of the beat drawn last.
var _tab_steps := Vector2i(-1, -1)
var _grain_points := PackedVector2Array()
var _grain_colors := PackedColorArray()
var _grain_indices := PackedInt32Array()

## Height kept free at the bottom of the screen (SafeArea), in the drawer's units.
var _bottom_inset := 0.0
## The same height in the tray's units, which the shut tab rises by.
var _tab_lift := 0.0


func _ready() -> void:
	# The tutorial shuts the drawer through this group while a lesson holds it.
	add_to_group(&"reward_drawer")
	mouse_filter = MOUSE_FILTER_IGNORE
	reduced_motion = GameState.get_setting(&"reduced_motion", false) == true
	EventBus.settings_changed.connect(func(_section: StringName, key: StringName, value: Variant) -> void:
		if key == &"reduced_motion":
			reduced_motion = value == true
			_tab_marks.clear()
			tab.queue_redraw())
	add_child(tray)
	tray.size = Vector2(1056, 406)
	frame.bg_color = Color("301e19")
	frame.border_color = Color("d7ac62")
	frame.set_border_width_all(3)
	frame.set_corner_radius_all(22)
	frame.shadow_size = 0
	tray.add_theme_stylebox_override("panel", frame)
	for button in [tab, roll]:
		tray.add_child(button)
		button.focus_mode = FOCUS_NONE
		button.add_theme_font_size_override("font_size", 23)
	tab.position = Vector2(423, -46)
	_tab_rest = tab.position
	tab.size = Vector2(210, 48)
	tab.accessibility_name = tr(&"reward.drawer.tab_open")
	tab.pressed.connect(func(): _toggle(not opened))
	if PhoneInput.enabled:
		_add_tab_reach()
	roll.position = Vector2(914, 196)
	roll.size = Vector2(96, 96)
	roll.disabled = true
	# The number and the gold icon, above the odds.
	tray.add_child(wallet_box)
	wallet_box.position = Vector2(884, 22)
	wallet_box.size = Vector2(156, 116)
	wallet_box.alignment = BoxContainer.ALIGNMENT_CENTER
	wallet_box.add_theme_constant_override(&"separation", 6)
	wallet_box.mouse_filter = MOUSE_FILTER_IGNORE
	wallet_box.add_child(wallet)
	wallet.size_flags_vertical = SIZE_SHRINK_CENTER
	wallet.add_theme_font_size_override("font_size", wallet_font_size)
	wallet.add_theme_color_override("font_color", Color("ffda88"))
	wallet_box.add_child(wallet_icon)
	wallet_icon.texture = preload("res://art/icons/gold_icon.png")
	wallet_icon.custom_minimum_size = wallet_icon_size
	wallet_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	wallet_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	wallet_icon.size_flags_vertical = SIZE_SHRINK_CENTER
	wallet_icon.mouse_filter = MOUSE_FILTER_IGNORE
	_build_odds()
	_decorate()
	resized.connect(_layout)
	_layout()

func _build_odds() -> void:
	tray.add_child(odds_grid)
	odds_grid.columns = 2
	odds_grid.position = Vector2(884, odds_top)
	odds_grid.size = Vector2(156, 60)
	odds_grid.add_theme_constant_override(&"h_separation", 8)
	odds_grid.add_theme_constant_override(&"v_separation", 0)
	odds_grid.mouse_filter = MOUSE_FILTER_IGNORE
	# Small text reads smoother with linear filtering when the tray is scaled.
	odds_grid.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	for i in RewardConfig.Tier.size():
		var label := Label.new()
		label.add_theme_font_override(&"font", odds_font)
		label.add_theme_font_size_override(&"font_size", odds_font_size)
		label.add_theme_color_override(&"font_color", TierRing.color(i))
		label.size_flags_horizontal = SIZE_EXPAND_FILL
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.mouse_filter = MOUSE_FILTER_IGNORE
		odds_labels.append(label)
	# Rows read S, A, then B, C.
	for tier in [RewardConfig.Tier.S, RewardConfig.Tier.A, RewardConfig.Tier.B, RewardConfig.Tier.C]:
		odds_grid.add_child(odds_labels[tier])
	show_odds(PackedFloat32Array())

## Writes the odds of C, B, A, S in percent; an empty list shows dashes.
func show_odds(odds: PackedFloat32Array) -> void:
	for tier in odds_labels.size():
		var letter: String = RewardConfig.Tier.keys()[tier]
		var value := "-" if tier >= odds.size() else "%s%%" % String.num(odds[tier], 0 if is_equal_approx(odds[tier], roundf(odds[tier])) else 1)
		odds_labels[tier].text = "%s: %s" % [letter, value]

## An invisible strip over the tab that presses it, for the taps that land a little high.
func _add_tab_reach() -> void:
	var reach := Button.new()
	reach.name = "TabReach"
	reach.flat = true
	reach.focus_mode = FOCUS_NONE
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		reach.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	reach.position = _tab_rest + Vector2(0, -phone_tab_reach)
	reach.size = Vector2(tab.size.x, phone_tab_reach)
	reach.pressed.connect(func(): _toggle(not opened))
	tray.add_child(reach)
	# Behind the tab, so the tab itself still takes its own taps.
	_bar_reach = Button.new()
	_bar_reach.name = "HomeBarReach"
	_bar_reach.flat = true
	_bar_reach.focus_mode = FOCUS_NONE
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		_bar_reach.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	_bar_reach.pressed.connect(func(): _toggle(true))
	tray.add_child(_bar_reach)
	tray.move_child(_bar_reach, tab.get_index())

func _layout() -> void:
	if motion:
		motion.kill()
	frame.shadow_size = 12 if opened else 0
	tray.scale = Vector2.ONE * minf(size.x / 1150.0, size.y / 960.0)
	# On an iPhone the home bar keeps the bottom strip for its swipe. The shut tray stays out of
	# sight under it and only the tab grows up past it; the open tray rides above it.
	_bottom_inset = SafeArea.bottom_inset(self)
	_tab_lift = _bottom_inset / maxf(tray.scale.y, 0.001)
	tray.position = Vector2((size.x - tray.size.x * tray.scale.x) / 2, _target())
	_show_tray(opened)
	_fit_tab()
	_place_bar_reach()


## Raises the shut tab above the home bar and stretches it down to the tray; the open tab sits as
## drawn. The strip that takes the taps just above the tab follows it.
func _fit_tab() -> void:
	var lift := _lift()
	tab.size = Vector2(tab.size.x, 48.0 + lift)
	tab.position = _tab_rest + Vector2(0, -lift) + _hop_offset()
	var reach := tray.get_node_or_null(^"TabReach") as Control
	if reach != null:
		reach.position = _tab_rest + Vector2(0, -phone_tab_reach - lift)
	tab.queue_redraw()


## How far the tab stands raised: the home bar's height while the drawer is shut, else 0.
func _lift() -> float:
	return 0.0 if opened else _tab_lift

## Spans the home bar's width round the tab, from the reach strip above the tab to the screen's
## bottom edge; only while the drawer is shut.
func _place_bar_reach() -> void:
	if _bar_reach == null:
		return
	_bar_reach.visible = not opened
	var width := maxf(tab.size.x, size.x * phone_bar_reach / maxf(tray.scale.x, 0.001))
	var top := _tab_rest.y - phone_tab_reach - _lift()
	_bar_reach.position = Vector2(_tab_rest.x + tab.size.x / 2 - width / 2, top)
	_bar_reach.size = Vector2(width, -top)

func _target() -> float:
	return size.y - (_bottom_inset + tray.size.y * tray.scale.y if opened else 0.0)

## The open part of the tray comes onto the screen, or has left it: a shut drawer rests just below the screen, where
## everything in it is still worked on every frame as long as it counts as visible.
func _show_tray(_on_screen: bool) -> void:
	pass

## Canvas height of the tray's top edge once the drawer is open, wherever its slide is now.
func open_top() -> float:
	return (get_global_transform_with_canvas() * Vector2(0.0, size.y - _bottom_inset - tray.size.y * tray.scale.y)).y

## Slides the tray down if it is open, as the tab would.
func collapse() -> void:
	if opened:
		_toggle(false)

## Opens the drawer as a click on its tab does.
func expand() -> void:
	if not opened:
		_toggle(true)

func _toggle(value: bool) -> void:
	if value and (TutorialService.holds_drawer(get_tree()) or BeginnerRun.holds_drawer(get_tree())):
		return
	opened = value
	_shut_since = TimeManager.pausable_real_time
	_fit_tab()
	_place_bar_reach()
	if _bar_reach != null:
		_bar_reach.visible = not opened
	tab.accessibility_name = tr(&"reward.drawer.tab_close") if opened else tr(&"reward.drawer.tab_open")
	if motion:
		motion.kill()
	motion = create_tween().set_ignore_time_scale(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	motion.tween_property(tray, "position:y", _target(), 0.26)
	motion.parallel().tween_property(frame, "shadow_size", 12 if opened else 0, 0.26)
	if opened:
		_show_tray(true)
	else:
		motion.tween_callback(_show_tray.bind(false))

func _decorate() -> void:
	tray.draw.connect(_wood)
	tab.draw.connect(_draw_tab)
	roll.draw.connect(_arrows)
	for button in [tab, roll]:
		for state in ["normal", "hover", "pressed", "disabled"]:
			var box := StyleBoxFlat.new()
			box.bg_color = Color({"normal":"533120", "hover":"784728", "pressed":"392119", "disabled":"392f2b"}[state])
			box.border_color = Color("ffdf91") if state == "hover" else Color("c99450")
			box.set_border_width_all(3)
			box.set_corner_radius_all(48)
			if button == tab:
				button.add_theme_stylebox_override(state, StyleBoxEmpty.new())
				continue
			box.shadow_color = Color("fbae423d")
			button.add_theme_stylebox_override(state, box)
		button.add_theme_color_override("font_color", Color("ffe5ab"))
	tray.add_child(cost)
	cost.position = Vector2(884, 300)
	cost.size = Vector2(156, 80)
	cost.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cost.add_theme_font_size_override("font_size", 22)
	cost.add_theme_color_override("font_color", Color("ffe2ae"))
	roll.tooltip_text = tr(&"reward.drawer.reroll_all")
	roll.accessibility_name = tr(&"reward.drawer.reroll_name")

func _wood() -> void:
	if _grain_indices.is_empty():
		_build_grain()
	RenderingServer.canvas_item_add_triangle_array(tray.get_canvas_item(), _grain_indices, _grain_points, _grain_colors)
	tray.draw_line(Vector2(883, 45), Vector2(883, 360), Color("976438"), 2)

## The wood grain as one triangle array, one draw call: as 64 antialiased polylines it took about
## 190. Each line is four rows of points, the outer two clear, for the same soft edge.
func _build_grain() -> void:
	var ink := Color("ffbb610c")
	var clear := Color(ink, 0.0)
	var offsets := PackedFloat32Array([-1.25, -0.25, 0.25, 1.25])
	for j in 64:
		var line := PackedVector2Array()
		for x in range(16, 1041, 8):
			line.append(Vector2(x, 15 + j * 6 + 2 * sin(x * 0.03 + j) + sin(x * 0.08)))
		var first := _grain_points.size()
		for i in line.size():
			var along := line[mini(i + 1, line.size() - 1)] - line[maxi(i - 1, 0)]
			var side := Vector2(-along.y, along.x).normalized()
			for row in offsets.size():
				_grain_points.append(line[i] + side * offsets[row])
				_grain_colors.append(ink if row == 1 or row == 2 else clear)
		for i in line.size() - 1:
			for band in 3:
				var a := first + i * 4 + band
				_grain_indices.append_array(PackedInt32Array([a, a + 1, a + 5, a, a + 5, a + 4]))

## All of the tab, its shadows and its neon in one draw call, put together from ready pieces.
func _draw_tab() -> void:
	var edge := tab_outline()
	if edge != _tab_edge:
		_tab_edge = edge
		_tab_still.clear()
		_tab_neon.clear()
	_tab_steps = _steps_now()
	var mesh := WoodMesh.new(tab.get_canvas_item())
	var look := 2 if tab.button_pressed else 1 if tab.is_hovered() else 0
	if not _tab_still.has(look):
		_tab_still[look] = _still_piece(Color(["533120", "784728", "392119"][look]))
	mesh.stamp(_tab_still[look], Transform2D.IDENTITY)
	if not _tab_neon.has(_tab_steps.x):
		_tab_neon[_tab_steps.x] = _neon_piece(_tab_steps.x)
	mesh.stamp(_tab_neon[_tab_steps.x], Transform2D.IDENTITY)
	if _tab_steps.y >= 0:
		if not _tab_marks.has(_tab_steps.y):
			var mark := WoodMesh.new()
			_draw_alert(mark, float(_tab_steps.y) / alert_steps)
			_tab_marks[_tab_steps.y] = mark
		mesh.stamp(_tab_marks[_tab_steps.y], Transform2D.IDENTITY)
	mesh.flush()

## The steps the tab shows now: of its glow (-1 while no card can be paid) and of the red mark's beat (-1 without it).
func _steps_now() -> Vector2i:
	if not available:
		return Vector2i(-1, -1)
	return Vector2i(roundi(neon_pulse() * neon_steps), mini(int(_beat_phase() * alert_steps), alert_steps - 1) if all_available else -1)

func _tab_arrow() -> PackedVector2Array:
	var dy := 6 if opened else -6
	return PackedVector2Array([Vector2(89, 24 - dy), Vector2(105, 24 + dy), Vector2(121, 24 - dy)])

## The tab's wood and the shadows round its outline and its arrow.
func _still_piece(wood: Color) -> WoodMesh:
	var mesh := WoodMesh.new()
	mesh.fill(_tab_edge, wood)
	_tab_shadow(mesh, _tab_edge)
	_tab_shadow(mesh, _tab_arrow())
	return mesh

## The outline and the arrow at a step of their glow, or plain for step -1.
func _neon_piece(step: int) -> WoodMesh:
	var mesh := WoodMesh.new()
	var ink := Color("ffdb8a")
	if step < 0:
		mesh.path(_tab_edge, 3, Color("c99450"))
		mesh.path(_tab_arrow(), 4, ink)
		return mesh
	var pulse := float(step) / neon_steps
	_neon_line(mesh, _tab_edge, Color("c99450"), 3, pulse)
	_neon_line(mesh, _tab_arrow(), ink, 4, pulse)
	return mesh

## Keeps the glow and the beat moving: called every frame by the tray.
func beat_alert() -> void:
	if available and not reduced_motion and is_visible_in_tree() and _steps_now() != _tab_steps:
		tab.queue_redraw()
	if opened:
		_nag_asked = false
	if opened or not _is_worth_a_shake():
		_shut_since = TimeManager.pausable_real_time
	var due := _nag_due()
	if due and _nag_from == INF:
		_nag_from = TimeManager.pausable_real_time
	elif not due:
		_nag_from = INF
	tab.position = _tab_rest + Vector2(0, -_lift()) + _hop_offset()

## Shakes the tab now and every hop_period after, as if the drawer had been left shut too long.
func nag_now() -> void:
	_nag_asked = true
	_shut_since = TimeManager.pausable_real_time - nag_after
	_nag_from = TimeManager.pausable_real_time

func _is_worth_a_shake() -> bool:
	return all_available or (_nag_asked and available)

func _nag_due() -> bool:
	if not _is_worth_a_shake() or opened or reduced_motion or not is_visible_in_tree():
		return false
	if TutorialService.holds_drawer(get_tree()) or BeginnerRun.holds_drawer(get_tree()):
		return false
	return TimeManager.pausable_real_time - _shut_since >= nag_after

## How far the tab sits from its place now: a hop with a sway that dies out, once per hop_period.
func _hop_offset() -> Vector2:
	if _nag_from == INF:
		return Vector2.ZERO
	var t := fmod(TimeManager.pausable_real_time - _nag_from, hop_period)
	if t >= hop_time:
		return Vector2.ZERO
	var share := t / hop_time
	var fade := 1.0 - share
	return Vector2(sin(share * TAU * 5.0) * hop_sway * fade, -absf(sin(share * TAU * 2.0)) * hop_height * fade)

## The tab's outline in tab pixels: up the left slant, along the top, down the right slant. While
## the drawer is shut the slants run on past the bottom of the screen, so a hopping tab still meets
## the screen's edge instead of floating over it.
func tab_outline() -> PackedVector2Array:
	var below := 0.0 if opened else hop_height * 2.0 + 8.0
	var spread := below * 32.0 / 45.0
	var lift := _lift()
	if lift <= 0.0:
		return PackedVector2Array([Vector2(-32 - spread, 47 + below), Vector2(0, 2), Vector2(210, 2),
			Vector2(242 + spread, 47 + below)])
	# Raised over the home bar: the sides drop straight down to the tray.
	return PackedVector2Array([Vector2(-32 - spread, 47 + below + lift), Vector2(-32 - spread, 47 + below),
		Vector2(0, 2), Vector2(210, 2), Vector2(242 + spread, 47 + below), Vector2(242 + spread, 47 + below + lift)])

## 0..1 through the glow's swell, on real time; Reduced motion holds it at the middle.
func neon_pulse() -> float:
	if reduced_motion:
		return 0.5
	return 0.5 - 0.5 * cos(TAU * TimeManager.real_time / neon_period)

## Wide faint dark strokes under a line: a soft shadow that each layer narrows and darkens.
func _tab_shadow(mesh: WoodMesh, points: PackedVector2Array) -> void:
	var layers := maxi(tab_shadow_layers, 1)
	var shade := tab_shadow_color
	for layer in layers:
		shade.a = tab_shadow_color.a / layers
		mesh.path(points, lerpf(tab_shadow_width, tab_shadow_width * 0.4, float(layer) / layers), shade)

## A line with a neon glow of its own colour: wide faint strokes under it, the line a little brighter
## at the swell's high point.
func _neon_line(mesh: WoodMesh, points: PackedVector2Array, colour: Color, width: float, pulse: float) -> void:
	var glow := colour
	for layer in 3:
		glow.a = lerpf(neon_glow_low, neon_glow_high, pulse) * (layer + 1) / 3.0
		mesh.path(points, lerpf(neon_glow_width, width * 1.8, layer / 2.0), glow)
	mesh.path(points, width, colour.lerp(Color.WHITE, minf(neon_core + neon_lift * pulse, 1.0)))

## 0..1 through the current beat, on real time so pause and game speed do not touch it.
func _beat_phase() -> float:
	return fmod(TimeManager.real_time, alert_beat_time) / alert_beat_time

## A red disc with a white exclamation mark, t of the way through its beat.
func _draw_alert(mesh: WoodMesh, t: float) -> void:
	var c := alert_center
	var r := alert_radius
	if not reduced_motion:
		var wave := alert_color
		wave.a *= 1.0 - t
		mesh.arc(c, r * lerpf(1.0, alert_wave_scale, t), 0.0, TAU, alert_wave_width, wave, 32)
		# A quick swell at the start of each beat, then back to rest.
		r *= lerpf(1.0, alert_beat_scale, sin(clampf(t / 0.35, 0.0, 1.0) * PI))
	mesh.disc(c, r, alert_color)
	mesh.line(c + Vector2(0, -r * 0.55), c + Vector2(0, r * 0.15), r * 0.28, alert_mark_color)
	mesh.disc(c + Vector2(0, r * 0.48), r * 0.15, alert_mark_color, 24)

func _spin_frame(progress: float) -> void:
	spin_progress = progress
	roll.queue_redraw()

func _arrows() -> void:
	var ink := Color("958471") if roll.disabled else Color("ffdf96")
	var t := spin_progress
	var factor := 1.0 - 0.32 * smoothstep(0.0, 0.24, t) + 0.52 * smoothstep(0.24, 0.7, t) - 0.2 * smoothstep(0.7, 1.0, t)
	roll.draw_set_transform(roll.size * 0.5, 2.0 * TAU * smoothstep(0.0, 1.0, t), Vector2.ONE * factor)
	var center := Vector2.ZERO
	for angle in [0.0, PI]:
		roll.draw_arc(center, 22, angle - 1.14, angle + 1.14, 32, ink, 5, true)
		var tip := center + Vector2.from_angle(angle + 1.14) * 22
		roll.draw_colored_polygon(PackedVector2Array([tip + Vector2(-9, 4).rotated(angle), tip + Vector2(5, -11).rotated(angle), tip + Vector2(11, 5).rotated(angle)]), ink)
	roll.draw_set_transform(Vector2.ZERO)
