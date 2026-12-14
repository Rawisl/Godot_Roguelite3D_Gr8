extends Control
## The low-poly war board behind the centred ConfirmDialog, the login form and the run end, in the
## materials of the menu's castle frame: softly faceted stone inside a hewn timber frame with iron corner
## plates, a war banner behind the title and a shield crest over the top edge. Draws round its parent
## PanelContainer, outside its own rect, so it adds nothing to the layout. dress() puts it on a panel
## and plank_button() makes the buttons on it.

const OUTLINE := Color("#140d09")
const TIMBER := Color("#6b4830")
const STONE := Color("#3d3833")
const IRON := Color("#54545a")
const BOLT := Color("#b09c80")
const BANNER := Color("#93271f")
const GOLD := Color("#d9a94a")
const INK := Color("#2a1608")
## Cream words with a dark edge, as on the menu's castle boards.
const CREAM := Color("#fbf1d6")
const HALO := Color("#1c100a")
const TITLE_FONT := preload("res://ui/theme/fonts/castle_serif_vi.tres")
## Crest marks.
const MARK_WARNING := &"WARNING"
const MARK_NOTICE := &"NOTICE"
const MARK_ACCOUNT := &"ACCOUNT"
const MARK_VICTORY := &"VICTORY"
const MARK_DEFEAT := &"DEFEAT"
const BEAM := 30.0
const CUT := 26.0

## The row holding the title: the banner hangs behind it.
var heading: Control
## What the crest shows.
var mark := MARK_WARNING:
	set(value):
		mark = value
		queue_redraw()
## Cloth of the banner.
var banner_color := BANNER:
	set(value):
		banner_color = value
		queue_redraw()


## Puts a board behind a PanelContainer in place of its own style; heading gets the banner. The
## margins keep the content off the timber and clear of the crest.
static func dress(card: PanelContainer, title_row: Control, crest: StringName,
		margins := Vector4(62, 72, 62, 58)) -> Control:
	var room := StyleBoxEmpty.new()
	room.content_margin_left = margins.x
	room.content_margin_top = margins.y
	room.content_margin_right = margins.z
	room.content_margin_bottom = margins.w
	card.add_theme_stylebox_override(&"panel", room)
	var art: Control = load("res://ui/screens/war_board_art.gd").new()
	art.heading = title_row
	art.mark = crest
	card.add_child(art)
	card.move_child(art, 0)
	return art


## Cream words on a flat chamfered plank of this colour. side is the room left and right of the words.
static func plank_button(button: Button, tone: Color, font_size: int, side := 46.0, straps := true) -> void:
	var room := StyleBoxEmpty.new()
	room.content_margin_left = side
	room.content_margin_right = side
	room.content_margin_top = 8
	room.content_margin_bottom = 12
	for state: StringName in [&"normal", &"hover", &"pressed", &"hover_pressed", &"focus", &"disabled"]:
		button.add_theme_stylebox_override(state, room)
	write(button, TITLE_FONT, font_size, CREAM, 6)
	for colour: StringName in [&"font_focus_color", &"font_hover_color", &"font_pressed_color",
			&"font_hover_pressed_color"]:
		button.add_theme_color_override(colour, CREAM)
	button.add_theme_color_override(&"font_disabled_color", Color(CREAM, 0.5))
	var plank := Plank.new()
	plank.tone = tone
	plank.straps = straps
	button.add_child(plank)


static func write(control: Control, font: Font, font_size: int, colour: Color, halo: int) -> void:
	if font != null:
		control.add_theme_font_override(&"font", font)
	control.add_theme_font_size_override(&"font_size", font_size)
	control.add_theme_color_override(&"font_color", colour)
	control.add_theme_color_override(&"font_outline_color", HALO)
	control.add_theme_constant_override(&"outline_size", halo)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	show_behind_parent = true
	item_rect_changed.connect(queue_redraw)
	heading.item_rect_changed.connect(queue_redraw)


func _draw() -> void:
	var card := get_parent() as Control
	var board := Rect2(-position, card.size)
	draw_colored_polygon(_chamfer(board.grow(5).abs(), CUT + 4, Vector2(0, 12)), Color(0, 0, 0, 0.45))
	draw_colored_polygon(_chamfer(board.grow(5), CUT + 4), OUTLINE)
	var inner := board.grow(-BEAM)
	_facets(self, inner.grow(4), STONE, 170.0, 0.018, 11)
	# The four beams, mitred at the corners.
	var outer := _chamfer(board, CUT)
	var hole := _chamfer(inner, CUT * 0.5)
	var lights := [0.16, -0.08, -0.22, 0.02]
	for side in 4:
		var a := side * 2
		var quad := PackedVector2Array([outer[a], outer[a + 1], hole[a + 1], hole[a]])
		_beam(quad, TIMBER.lightened(lights[side]) if lights[side] > 0 else TIMBER.darkened(-lights[side]), 31 + side)
		var corner := PackedVector2Array([outer[a + 1], outer[(a + 2) % 8], hole[(a + 2) % 8], hole[a + 1]])
		draw_colored_polygon(corner, TIMBER.darkened(0.18))
	outer.append(outer[0])
	hole.append(hole[0])
	draw_polyline(hole, OUTLINE, 5.0, true)
	for corner: Vector2 in [board.position, Vector2(board.end.x, board.position.y), board.end,
			Vector2(board.position.x, board.end.y)]:
		_gusset(corner, (board.get_center() - corner).sign())
	_banner(board)
	_crest(Vector2(board.get_center().x, board.position.y + 8.0))


func _chamfer(rect: Rect2, cut: float, shift := Vector2.ZERO) -> PackedVector2Array:
	var a := rect.position + shift
	var b := rect.end + shift
	return PackedVector2Array([
		Vector2(a.x + cut, a.y), Vector2(b.x - cut, a.y), Vector2(b.x, a.y + cut), Vector2(b.x, b.y - cut),
		Vector2(b.x - cut, b.y), Vector2(a.x + cut, b.y), Vector2(a.x, b.y - cut), Vector2(a.x, a.y + cut)])


## Flat-shaded triangles over a rect: a jittered grid, the same every time for one seed.
static func _facets(canvas: CanvasItem, rect: Rect2, base: Color, cell: float, spread: float, seed_value: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var columns := maxi(1, roundi(rect.size.x / cell))
	var rows := maxi(1, roundi(rect.size.y / cell))
	var step := rect.size / Vector2(columns, rows)
	var points: Array[Vector2] = []
	for y in rows + 1:
		for x in columns + 1:
			var jitter := Vector2(rng.randf_range(-0.3, 0.3), rng.randf_range(-0.3, 0.3)) * step
			# The border stays straight.
			if x == 0 or x == columns:
				jitter.x = 0.0
			if y == 0 or y == rows:
				jitter.y = 0.0
			points.append(rect.position + step * Vector2(x, y) + jitter)
	for y in rows:
		for x in columns:
			var i := y * (columns + 1) + x
			var quad := [points[i], points[i + 1], points[i + columns + 2], points[i + columns + 1]]
			var turn := rng.randi() % 2
			for half in 2:
				var tri := PackedVector2Array([quad[turn], quad[(turn + 1 + half) % 4], quad[(turn + 2 + half) % 4]])
				var shade := rng.randf_range(-spread, spread)
				canvas.draw_colored_polygon(tri, base.lightened(shade) if shade > 0 else base.darkened(-shade))


## One hewn beam: the face split into a few long facets along its length.
func _beam(quad: PackedVector2Array, base: Color, seed_value: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var parts := maxi(2, roundi(quad[0].distance_to(quad[1]) / 140.0))
	var last_out := quad[0]
	var last_in := quad[3]
	for i in range(1, parts + 1):
		var t := float(i) / parts
		var lean := 0.0 if i == parts else rng.randf_range(-0.04, 0.04)
		var out := quad[0].lerp(quad[1], t + lean)
		var into := quad[3].lerp(quad[2], t - lean)
		var shade := rng.randf_range(0.0, 0.03)
		draw_colored_polygon(PackedVector2Array([last_out, out, into]), base.lightened(shade))
		draw_colored_polygon(PackedVector2Array([last_out, into, last_in]), base.darkened(shade))
		last_out = out
		last_in = into
	draw_line(quad[0], quad[1], base.lightened(0.25), 3.0, true)


## A forged plate over a corner, in two facets, with three bolts.
func _gusset(corner: Vector2, way: Vector2) -> void:
	var at := func(x: float, y: float) -> Vector2: return corner + Vector2(x, y) * way
	var plate := PackedVector2Array([at.call(22, -4), at.call(86, -4), at.call(70, 34), at.call(34, 34),
		at.call(34, 70), at.call(-4, 86), at.call(-4, 22)])
	draw_colored_polygon(plate, IRON)
	draw_colored_polygon(PackedVector2Array([at.call(22, -4), at.call(86, -4), at.call(70, 34), at.call(34, 34)]),
		IRON.lightened(0.14))
	plate.append(plate[0])
	draw_polyline(plate, OUTLINE, 3.0, true)
	for spot: Vector2 in [Vector2(18, 16), Vector2(62, 15), Vector2(15, 62)]:
		var centre: Vector2 = at.call(spot.x, spot.y)
		draw_circle(centre + Vector2(1, 2), 7.0, OUTLINE)
		draw_circle(centre, 6.0, BOLT.darkened(0.25), true, -1.0, true)
		draw_colored_polygon(PackedVector2Array([centre + Vector2(-5, -1), centre + Vector2(0, -5),
			centre + Vector2(4, -2), centre]), BOLT.lightened(0.25))


func _banner(board: Rect2) -> void:
	var top := heading.global_position - global_position
	var middle := top.y + heading.size.y * 0.5
	var half := heading.size.y * 0.5 + 12.0
	var left := board.position.x - 26.0
	var right := board.end.x + 26.0
	for side: float in [-1.0, 1.0]:
		var edge := left if side < 0 else right
		var inward := -side
		# The swallow-tailed end and the fold that joins it to the face.
		draw_colored_polygon(PackedVector2Array([
			Vector2(edge - inward * 34, middle - half + 16), Vector2(edge + inward * 62, middle - half + 16),
			Vector2(edge + inward * 62, middle + half + 16), Vector2(edge - inward * 34, middle + half + 16),
			Vector2(edge - inward * 6, middle + 16)]), banner_color.darkened(0.45))
		draw_colored_polygon(PackedVector2Array([
			Vector2(edge + inward * 14, middle + half), Vector2(edge + inward * 62, middle + half),
			Vector2(edge + inward * 62, middle + half + 16)]), OUTLINE)
	var face := Rect2(left + 14, middle - half, right - left - 28, half * 2)
	draw_rect(face.grow(4), OUTLINE)
	_facets(self, face, banner_color, 160.0, 0.022, 5)
	for y: float in [face.position.y + 7, face.end.y - 7]:
		draw_line(Vector2(face.position.x, y), Vector2(face.end.x, y), GOLD, 3.0, true)


func _crest(at: Vector2) -> void:
	var shield := PackedVector2Array([at + Vector2(-48, -46), at + Vector2(0, -56), at + Vector2(48, -46),
		at + Vector2(42, 8), at + Vector2(0, 46), at + Vector2(-42, 8)])
	var rim := PackedVector2Array()
	for point in shield:
		rim.append(at + (point - at) * 1.14 + Vector2(0, 1))
	draw_colored_polygon(rim, OUTLINE)
	var centre := at + Vector2(0, -8)
	for i in shield.size():
		draw_colored_polygon(PackedVector2Array([centre, shield[i], shield[(i + 1) % shield.size()]]),
			[GOLD.lightened(0.28), GOLD.lightened(0.08), GOLD.darkened(0.2), GOLD.darkened(0.32),
				GOLD.darkened(0.08), GOLD.lightened(0.16)][i])
	match mark:
		MARK_WARNING:
			_shape(at, [-9, -34, 9, -34, 4, 6, -4, 6])
			_shape(at, [0, 11, 8, 19, 0, 27, -8, 19])
		MARK_NOTICE:
			_shape(at, [0, -38, 9, -29, 0, -20, -9, -29])
			_shape(at, [-6, -12, 6, -12, 6, 26, -6, 26])
		MARK_ACCOUNT:
			# A helmed head over shoulders.
			_shape(at, [-13, -34, 0, -40, 13, -34, 14, -16, 6, -6, -6, -6, -14, -16])
			_shape(at, [-10, 1, 10, 1, 24, 12, 20, 24, -20, 24, -24, 12])
			draw_rect(Rect2(at + Vector2(-9, -25), Vector2(18, 4)), GOLD.lightened(0.28))
		MARK_VICTORY:
			# A crown.
			_shape(at, [-25, -30, -12, -12, 0, -36, 12, -12, 25, -30, 20, 8, -20, 8])
			_shape(at, [-20, 13, 20, 13, 18, 22, -18, 22])
		MARK_DEFEAT:
			# A blade broken in two.
			_shape(at, [-6, -40, 0, -46, 6, -40, 6, -12, -1, -17, -6, -9])
			_shape(at, [-6, -1, -1, -9, 6, -4, 6, 8, -6, 8])
			_shape(at, [-21, 8, 21, 8, 21, 15, -21, 15])
			_shape(at, [-4, 15, 4, 15, 4, 29, -4, 29])


## One inked piece of a crest mark, from x, y pairs around the crest's centre.
func _shape(at: Vector2, pairs: Array) -> void:
	var points := PackedVector2Array()
	for i in range(0, pairs.size(), 2):
		points.append(at + Vector2(pairs[i], pairs[i + 1]))
	draw_colored_polygon(points, INK)


## The face of a button on the board: a chamfered flat plank with iron end straps. Sits
## behind its Button and follows its hover, focus and press.
class Plank extends Control:
	const OAK := Color("#8a5e36")
	const CRIMSON := Color("#8e2a20")
	const FOCUS := Color("#ffd98a")

	var tone := OAK
	## Iron bands near both ends; off on a button too small for them.
	var straps := true

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		show_behind_parent = true
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var button := get_parent() as Button
		# A Button redraws on every change of hover, focus, press and disabled.
		button.draw.connect(queue_redraw)

	func _draw() -> void:
		var button := get_parent() as Button
		var down := button.button_pressed or button.get_draw_mode() == BaseButton.DRAW_PRESSED
		var base := tone
		if button.disabled:
			base = base.darkened(0.4)
		elif button.is_hovered() or button.has_focus():
			base = base.lightened(0.12)
		if down:
			base = base.darkened(0.12)
		var rect := Rect2(Vector2(0, 3 if down else 0), size - Vector2(0, 6))
		var face := _octagon(rect, 16.0)
		draw_colored_polygon(_octagon(rect.grow(5), 19.0), OUTLINE)
		if not down:
			draw_colored_polygon(_octagon(Rect2(rect.position + Vector2(0, 8), rect.size), 16.0), base.darkened(0.55))
		# One flat colour, so the words on it stay easy to read.
		draw_colored_polygon(face, base)
		draw_line(face[0] + Vector2(0, 2), face[1] + Vector2(0, 2), base.lightened(0.18), 3.0, true)
		for x: float in ([rect.position.x + 18, rect.end.x - 30] if straps else []):
			draw_rect(Rect2(x - 1, rect.position.y, 14, rect.size.y), OUTLINE)
			draw_rect(Rect2(x + 1, rect.position.y, 10, rect.size.y), IRON)
			for y: float in [rect.position.y + 14, rect.end.y - 14]:
				draw_circle(Vector2(x + 6, y), 3.5, BOLT, true, -1.0, true)
		if button.has_focus():
			var ring := _octagon(rect.grow(9), 22.0)
			ring.append(ring[0])
			draw_polyline(ring, FOCUS, 3.0, true)

	func _octagon(rect: Rect2, cut: float) -> PackedVector2Array:
		var a := rect.position
		var b := rect.end
		return PackedVector2Array([Vector2(a.x + cut, a.y), Vector2(b.x - cut, a.y), Vector2(b.x, a.y + cut),
			Vector2(b.x, b.y - cut), Vector2(b.x - cut, b.y), Vector2(a.x + cut, b.y), Vector2(a.x, b.y - cut),
			Vector2(a.x, a.y + cut)])
