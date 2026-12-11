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
## Gold amount above the reroll button: font size of the number and size of the gold icon after it.
@export var wallet_font_size := 36
@export var wallet_icon_size := Vector2(40, 40)
## Rarity odds between the gold and the reroll button, in two rows (S and A, then B and C), each in
## the colour of its rank: font, font size and top of the block in tray pixels.
@export var odds_font: Font = preload("res://ui/theme/fonts/BeVietnamPro-Bold.ttf")
@export var odds_font_size := 19
@export var odds_top := 124.0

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

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	reduced_motion = GameState.get_setting(&"reduced_motion", false) == true
	EventBus.settings_changed.connect(func(_section: StringName, key: StringName, value: Variant) -> void:
		if key == &"reduced_motion":
			reduced_motion = value == true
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
	tab.size = Vector2(210, 48)
	tab.accessibility_name = tr(&"reward.drawer.tab_open")
	tab.pressed.connect(func(): _toggle(not opened))
	roll.position = Vector2(914, 196)
	roll.size = Vector2(96, 96)
	roll.disabled = true
	# The number and the gold icon, centred between the top of the drawer and the brass line.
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

func _layout() -> void:
	if motion:
		motion.kill()
	frame.shadow_size = 12 if opened else 0
	tray.scale = Vector2.ONE * minf(size.x / 1150.0, size.y / 960.0)
	tray.position = Vector2((size.x - tray.size.x * tray.scale.x) / 2, _target())

func _target() -> float:
	return size.y - (tray.size.y * tray.scale.y if opened else 0.0)

## Slides the tray down if it is open, as the tab would.
func collapse() -> void:
	if opened:
		_toggle(false)

func _toggle(value: bool) -> void:
	if value and TutorialService.holds_drawer(get_tree()):
		return
	opened = value
	tab.queue_redraw()
	tab.accessibility_name = tr(&"reward.drawer.tab_close") if opened else tr(&"reward.drawer.tab_open")
	if motion:
		motion.kill()
	motion = create_tween().set_ignore_time_scale(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	motion.tween_property(tray, "position:y", _target(), 0.26)
	motion.parallel().tween_property(frame, "shadow_size", 12 if opened else 0, 0.26)
	# Closing again before the slide ends kills the tween, so a cut-short opening plays nothing.
	if value:
		motion.finished.connect(_on_opened, CONNECT_ONE_SHOT)

## Called each time the drawer has finished opening; the tray plays its cards' entrance from here.
func _on_opened() -> void:
	pass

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
	var brass := Color("d6a35f")
	for j in 64:
		var grain := PackedVector2Array()
		for x in range(16, 1041, 8):
			grain.append(Vector2(x, 15 + j * 6 + 2 * sin(x * 0.03 + j) + sin(x * 0.08)))
		tray.draw_polyline(grain, Color("ffbb610c"), 1.5, true)
	tray.draw_line(Vector2(883, 45), Vector2(883, 360), Color("976438"), 2)
	tray.draw_line(Vector2(905, 161), Vector2(1019, 161), brass, 1)

func _draw_tab() -> void:
	var ink := Color("ffdb8a")
	var edge := tab_outline()
	var fill := Color("784728") if tab.is_hovered() else Color("533120")
	tab.draw_colored_polygon(edge, Color("392119") if tab.button_pressed else fill)
	var dy := 6 if opened else -6
	var arrow := PackedVector2Array([Vector2(89, 24 - dy), Vector2(105, 24 + dy), Vector2(121, 24 - dy)])
	_tab_shadow(edge)
	_tab_shadow(arrow)
	if available:
		_neon_line(edge, Color("c99450"), 3)
		_neon_line(arrow, ink, 4)
		if all_available:
			_draw_alert()
	else:
		tab.draw_polyline(edge, Color("c99450"), 3, true)
		tab.draw_polyline(arrow, ink, 4, true)

## A red disc with a white exclamation mark.
## Keeps the beat moving: called every frame by the tray while the mark shows.
func beat_alert() -> void:
	if available and not reduced_motion and is_visible_in_tree():
		tab.queue_redraw()

## The tab's outline in tab pixels: up the left slant, along the top, down the right slant.
func tab_outline() -> PackedVector2Array:
	return PackedVector2Array([Vector2(-32, 47), Vector2(0, 2), Vector2(210, 2), Vector2(242, 47)])

## 0..1 through the glow's swell, on real time; Reduced motion holds it at the middle.
func neon_pulse() -> float:
	if reduced_motion:
		return 0.5
	return 0.5 - 0.5 * cos(TAU * TimeManager.real_time / neon_period)

## Wide faint dark strokes under a line: a soft shadow that each layer narrows and darkens.
func _tab_shadow(points: PackedVector2Array) -> void:
	var layers := maxi(tab_shadow_layers, 1)
	var shade := tab_shadow_color
	for layer in layers:
		shade.a = tab_shadow_color.a / layers
		tab.draw_polyline(points, shade, lerpf(tab_shadow_width, tab_shadow_width * 0.4, float(layer) / layers), true)

## A line with a neon glow of its own colour: wide faint strokes under it, the line a little brighter
## at the swell's high point.
func _neon_line(points: PackedVector2Array, colour: Color, width: float) -> void:
	var pulse := neon_pulse()
	var glow := colour
	for layer in 3:
		glow.a = lerpf(neon_glow_low, neon_glow_high, pulse) * (layer + 1) / 3.0
		tab.draw_polyline(points, glow, lerpf(neon_glow_width, width * 1.8, layer / 2.0), true)
	tab.draw_polyline(points, colour.lerp(Color.WHITE, minf(neon_core + neon_lift * pulse, 1.0)), width, true)

## 0..1 through the current beat, on real time so pause and game speed do not touch it.
func _beat_phase() -> float:
	return fmod(TimeManager.real_time, alert_beat_time) / alert_beat_time

func _draw_alert() -> void:
	var c := alert_center
	var r := alert_radius
	if not reduced_motion:
		var t := _beat_phase()
		var wave := alert_color
		wave.a *= 1.0 - t
		tab.draw_arc(c, r * lerpf(1.0, alert_wave_scale, t), 0.0, TAU, 32, wave, alert_wave_width, true)
		# A quick swell at the start of each beat, then back to rest.
		r *= lerpf(1.0, alert_beat_scale, sin(clampf(t / 0.35, 0.0, 1.0) * PI))
	tab.draw_circle(c, r, alert_color, true, -1.0, true)
	tab.draw_line(c + Vector2(0, -r * 0.55), c + Vector2(0, r * 0.15), alert_mark_color, r * 0.28, true)
	tab.draw_circle(c + Vector2(0, r * 0.48), r * 0.15, alert_mark_color, true, -1.0, true)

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
