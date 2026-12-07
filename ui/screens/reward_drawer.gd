extends Control

## Red alert mark right of the tab arrow while a card can be paid: disc colour, mark colour, centre
## in tab pixels and disc radius.
@export var alert_color := Color("d8262b")
@export var alert_mark_color := Color.WHITE
@export var alert_center := Vector2(150, 24)
@export var alert_radius := 12.0
## Gold amount above the reroll button: font size of the number and size of the gold icon after it.
@export var wallet_font_size := 36
@export var wallet_icon_size := Vector2(40, 40)

var tray := Panel.new()
var frame := StyleBoxFlat.new()
var tab := Button.new()
var roll := Button.new()
var wallet := Label.new()
var wallet_box := HBoxContainer.new()
var wallet_icon := TextureRect.new()
var cost := Label.new()
var opened := false
var motion: Tween
var spin: Tween
var spin_progress := 0.0
var available := false

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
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
	tab.accessibility_name = "Chọn thưởng"
	tab.pressed.connect(func(): _toggle(not opened))
	roll.position = Vector2(914, 180)
	roll.size = Vector2(96, 96)
	roll.disabled = true
	# The number and the gold icon, centred between the top of the drawer and the brass line.
	tray.add_child(wallet_box)
	wallet_box.position = Vector2(884, 45)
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
	_decorate()
	resized.connect(_layout)
	_layout()

func _layout() -> void:
	if motion:
		motion.kill()
	frame.shadow_size = 12 if opened else 0
	tray.scale = Vector2.ONE * minf(size.x / 1150.0, size.y / 960.0)
	tray.position = Vector2((size.x - tray.size.x * tray.scale.x) / 2, _target())

func _target() -> float:
	return size.y - (tray.size.y * tray.scale.y if opened else 0.0)

func _toggle(value: bool) -> void:
	opened = value
	tab.queue_redraw()
	tab.accessibility_name = "Thu gọn" if opened else "Chọn thưởng"
	if motion:
		motion.kill()
	motion = create_tween().set_ignore_time_scale(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	motion.tween_property(tray, "position:y", _target(), 0.26)
	motion.parallel().tween_property(frame, "shadow_size", 12 if opened else 0, 0.26)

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
	cost.position = Vector2(884, 288)
	cost.size = Vector2(156, 80)
	cost.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cost.add_theme_font_size_override("font_size", 22)
	cost.add_theme_color_override("font_color", Color("ffe2ae"))
	roll.tooltip_text = "Đổi cả ba lá"
	roll.accessibility_name = "Đổi bài"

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
	var edge := PackedVector2Array([Vector2(-32, 47), Vector2(0, 2), Vector2(210, 2), Vector2(242, 47)])
	var fill := Color("784728") if tab.is_hovered() else Color("533120")
	tab.draw_colored_polygon(edge, Color("392119") if tab.button_pressed else fill)
	if available:
		tab.draw_polyline(edge, Color("ffb34930"), 9, true)
	tab.draw_polyline(edge, Color("c99450"), 3, true)
	var dy := 6 if opened else -6
	tab.draw_polyline(PackedVector2Array([Vector2(89, 24 - dy), Vector2(105, 24 + dy), Vector2(121, 24 - dy)]), ink, 4, true)
	if available:
		_draw_alert()

## A red disc with a white exclamation mark.
func _draw_alert() -> void:
	var c := alert_center
	var r := alert_radius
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
