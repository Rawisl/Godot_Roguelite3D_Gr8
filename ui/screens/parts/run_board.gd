extends Control
## Gilt battle standard behind the results. Static art stays cached as the swords move.

const GOLD := Color("#e2b56a")
const BRASS := Color("#987142")
const INK := Color("#12111a")
const TYPE := preload("res://ui/theme/fonts/castle_serif_vi.tres")

@export var won := false:
	set(value):
		won = value
		queue_redraw()


func _draw() -> void:
	var center := size.x * 0.5
	var top := 65.0
	var base := size.y - 10.0
	var tint := Color("#124f50") if won else Color("#6b1f2c")
	var rim := _outline(0, top, base)
	# The top fades into ink below the wave number.
	draw_colored_polygon(_outline(-6, top + 5, base + 7), Color(0, 0, 0, 0.48))
	draw_colored_polygon(rim, INK)
	var line := minf(base, 430.0)
	var cap := PackedVector2Array([rim[0], rim[1], rim[2], Vector2(size.x, line), Vector2(0, line), rim[7]])
	draw_polygon(cap, PackedColorArray([tint, tint, tint, INK, INK, tint]))
	var rng := RandomNumberGenerator.new()
	rng.seed = 37
	# Flecks of gold around the crossed blades, clear of the title.
	for i in 62:
		var x := rng.randf_range(28.0, size.x - 28.0)
		var y := rng.randf_range(top + 12.0, 208.0)
		if y < 135.0 or absf(x - center) > size.x * 0.32:
			draw_circle(Vector2(x, y), rng.randf_range(0.8, 2.6), Color(GOLD, rng.randf_range(0.15, 0.6)), true, -1, true)
	for inset in [0, 8]:
		var path := _outline(inset, top, base)
		path.append(path[0])
		draw_polyline(path, GOLD if inset == 0 else BRASS, 3.0 if inset == 0 else 1.5, true)
	for side in [-1.0, 1.0]:
		draw_set_transform(Vector2(center, top), 0, Vector2(side, 1))
		# Tapered rays behind the crest.
		for i in 3:
			var x := 282.0 - 48.0 * i
			var y := -8.0 + 27.0 * i
			var points := PackedVector2Array([Vector2(38, 12), Vector2(x, y), Vector2(x - 33, y + 15), Vector2(46, 57)])
			draw_colored_polygon(PackedVector2Array([points[0], points[1] + Vector2.DOWN * 3, points[2] + Vector2.DOWN * 3, points[3]]), Color("#301818"))
			draw_polygon(points, PackedColorArray([BRASS, GOLD, BRASS, Color("#543427")]))
			draw_line(points[0], points[1], Color("#ffe0a1"), 2.0, true)
		# Fine lines end in a small diamond on each side of the standard.
		var mid := center - 48
		draw_line(Vector2(308, 31), Vector2(mid, 31), BRASS, 2.0, true)
		_gem(Vector2(300, 31), 7)
		draw_line(Vector2(24, base - top), Vector2(140, base - top), GOLD, 4.0, true)
	draw_set_transform(Vector2.ZERO)
	_gem(Vector2(center, base), 15)


func _outline(d: float, top: float, base: float) -> PackedVector2Array:
	var right := size.x - d
	var cut := 32 - d * 0.5
	return PackedVector2Array([Vector2(d + cut, top + d), Vector2(right - cut, top + d),
		Vector2(right, top + d + cut), Vector2(right, base - d - cut), Vector2(right - cut, base - d),
		Vector2(d + cut, base - d), Vector2(d, base - d - cut), Vector2(d, top + d + cut)])


func _gem(at: Vector2, radius: float) -> void:
	for r in [radius, radius * 0.6]:
		draw_colored_polygon(PackedVector2Array([at + Vector2.UP * r, at + Vector2.RIGHT * r,
			at + Vector2.DOWN * r, at + Vector2.LEFT * r]), GOLD if r == radius else INK)


static func plate(pad_x: float, pad_y: float) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#09091488")
	style.border_color = Color("#ac8a575f")
	style.set_border_width_all(2)
	style.set_corner_radius_all(12)
	style.corner_detail = 1
	style.content_margin_left = pad_x
	style.content_margin_right = pad_x
	style.content_margin_top = pad_y
	style.content_margin_bottom = pad_y
	return style


static func add_medal(row: HBoxContainer, side: float) -> void:
	var medal := TextureRect.new()
	medal.texture = preload("res://ui/icons/medal.png")
	medal.custom_minimum_size = Vector2.ONE * side
	medal.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	medal.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	medal.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(medal)
	row.move_child(medal, 0)


static func button_style(button: Button, primary: bool) -> void:
	button.add_theme_font_override(&"font", TYPE)
	button.add_theme_font_size_override(&"font_size", 46 if PhoneInput.enabled else 37)
	button.custom_minimum_size.y = 110 if PhoneInput.enabled else 86
	var fill := Color("#e6b760") if primary else Color("#272330")
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		var face := plate(16, 8)
		face.bg_color = fill
		face.border_color = Color("#ffe4a2") if primary else BRASS
		if state == "hover":
			face.bg_color = fill.lightened(0.1)
		elif state != "normal":
			face.bg_color = fill.darkened(0.18)
		button.add_theme_stylebox_override(state, face)
	for key in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
		button.add_theme_color_override(key, Color("#28180e") if primary else Color("#ffebc9"))
	var focus := plate(0, 0)
	focus.draw_center = false
	focus.border_color = Color("#baa06f")
	focus.set_expand_margin_all(5)
	focus.set_border_width_all(3)
	button.add_theme_stylebox_override(&"focus", focus)
