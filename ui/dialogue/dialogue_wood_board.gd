class_name DialogueWoodBoard
extends PanelContainer
## The oak conversation board: three planks with forged corners, the speaker's portrait set in
## a faceted shield on the left and their name on a plate over the top edge.
## It only draws the frame; the balloon puts the words and replies inside.

const OAK := preload("res://ui/icons/wood/settings_oak.png")
const SERIF := preload("res://ui/theme/fonts/castle_serif_vi.tres")

const INK := Color("#120a06")
const IRON := Color("#424044")
const IRON_LIT := Color("#8b868c")
const BRONZE := Color("#a97d38")
const GOLD := Color("#e8c25a")
const NAME_GOLD := Color("#ffe287")
const PLATE := Color("#2f2117")
const SHEET := Color(0.07, 0.045, 0.025, 0.62)
const PLANK_TINTS: Array[Color] = [Color(0.94, 0.92, 0.9), Color(1.04, 0.99, 0.94), Color(0.84, 0.82, 0.8)]

const CUT := 18.0
const SHIELD := Rect2(20, -38, 206, 266)
const TEXT_LEFT := 262
## Width of one copy of the oak along a plank, and where each plank starts in it.
const GRAIN := 760.0
const GRAIN_SHIFT: Array[float] = [0.0, 0.55, 0.25]

var speaker := ""
var portrait: Texture2D


func _ready() -> void:
	var pad := StyleBoxEmpty.new()
	pad.content_margin_left = TEXT_LEFT
	pad.content_margin_right = 40
	pad.content_margin_top = 38
	pad.content_margin_bottom = 24
	add_theme_stylebox_override(&"panel", pad)
	item_rect_changed.connect(queue_redraw)
	# Mirrored repeats keep the grain its own size on a long board without showing a seam.
	texture_repeat = CanvasItem.TEXTURE_REPEAT_MIRROR


func _draw() -> void:
	_draw_planks()
	_draw_sheet()
	_draw_irons()
	_draw_name_plate()
	_draw_shield()


func _draw_planks() -> void:
	var w := size.x
	var h := size.y
	var outline := PackedVector2Array([Vector2(CUT, 0), Vector2(w - CUT, 0), Vector2(w, CUT),
			Vector2(w, h - CUT), Vector2(w - CUT, h), Vector2(CUT, h), Vector2(0, h - CUT), Vector2(0, CUT)])
	draw_set_transform(Vector2(5, 9))
	draw_colored_polygon(outline, Color(0, 0, 0, 0.42))
	draw_set_transform(Vector2.ZERO)
	var step := h / 3.0
	var planks: Array[PackedVector2Array] = [
		PackedVector2Array([Vector2(CUT, 0), Vector2(w - CUT, 0), Vector2(w, CUT), Vector2(w, step),
				Vector2(0, step), Vector2(0, CUT)]),
		PackedVector2Array([Vector2(0, step), Vector2(w, step), Vector2(w, step * 2), Vector2(0, step * 2)]),
		PackedVector2Array([Vector2(0, step * 2), Vector2(w, step * 2), Vector2(w, h - CUT),
				Vector2(w - CUT, h), Vector2(CUT, h), Vector2(0, h - CUT)])]
	for i in planks.size():
		var uvs := PackedVector2Array()
		for point in planks[i]:
			uvs.append(Vector2(point.x / GRAIN + GRAIN_SHIFT[i], (point.y - step * i) / step))
		draw_colored_polygon(planks[i], PLANK_TINTS[i], uvs, OAK)
	for i in [1, 2]:
		draw_line(Vector2(0, step * i), Vector2(w, step * i), Color(INK, 0.75), 2.0, true)
		draw_line(Vector2(0, step * i + 2), Vector2(w, step * i + 2), Color(1, 0.86, 0.65, 0.14), 1.0, true)
	_outline(outline, INK, 3.0)
	draw_line(Vector2(CUT, 3), Vector2(w - CUT, 3), Color(1, 0.86, 0.65, 0.35), 1.5, true)


## A darker inlay under the words so they stay readable on the grain.
func _draw_sheet() -> void:
	var box := Rect2(TEXT_LEFT - 24, 16, size.x - TEXT_LEFT + 6, size.y - 30)
	var c := 12.0
	var points := PackedVector2Array([box.position + Vector2(c, 0), Vector2(box.end.x - c, box.position.y),
			Vector2(box.end.x, box.position.y + c), box.end - Vector2(0, c), box.end - Vector2(c, 0),
			Vector2(box.position.x + c, box.end.y), Vector2(box.position.x, box.end.y - c),
			box.position + Vector2(0, c)])
	draw_colored_polygon(points, SHEET)
	_outline(points, Color(BRONZE, 0.45), 1.2)


func _draw_irons() -> void:
	for corner: Vector2 in [Vector2.ZERO, Vector2(1, 0), Vector2.ONE, Vector2(0, 1)]:
		var at := corner * size
		var inward := Vector2.ONE - corner * 2.0
		var along := at + Vector2(46, 0) * inward
		var down := at + Vector2(0, 46) * inward
		var near := at + Vector2(CUT, 0) * inward
		var side := at + Vector2(0, CUT) * inward
		var plate := PackedVector2Array([near, along, down, side])
		draw_colored_polygon(plate, IRON)
		_outline(plate, INK, 1.5)
		draw_line(along, down, IRON_LIT, 1.5, true)
		_rivet(at + Vector2(15, 15) * inward, IRON_LIT)


func _draw_name_plate() -> void:
	if speaker.is_empty():
		return
	var font_size := 29
	var width := SERIF.get_string_size(speaker, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x + 60.0
	var left := TEXT_LEFT - 14.0
	var plate := PackedVector2Array([Vector2(left + 14, -24), Vector2(left + width - 14, -24),
			Vector2(left + width, -2), Vector2(left + width - 14, 20), Vector2(left + 14, 20),
			Vector2(left, -2)])
	draw_colored_polygon(plate, PLATE)
	draw_colored_polygon(PackedVector2Array([plate[0], plate[1], plate[2], plate[5]]), Color(1, 0.82, 0.55, 0.08))
	_outline(plate, BRONZE, 2.0)
	var baseline := -2.0 + (SERIF.get_ascent(font_size) - SERIF.get_descent(font_size)) * 0.5
	var origin := Vector2(left + 30, baseline)
	draw_string_outline(SERIF, origin, speaker, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 5, INK)
	draw_string(SERIF, origin, speaker, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, NAME_GOLD)


func _draw_shield() -> void:
	var r := SHIELD
	var mid := r.position.x + r.size.x * 0.5
	var outer := PackedVector2Array([r.position + Vector2(0, 18), Vector2(mid, r.position.y),
			Vector2(r.end.x, r.position.y + 18), Vector2(r.end.x, r.position.y + r.size.y * 0.62),
			Vector2(mid, r.end.y), Vector2(r.position.x, r.position.y + r.size.y * 0.62)])
	var center := Vector2(mid, r.position.y + r.size.y * 0.46)
	var inner := PackedVector2Array()
	for point in outer:
		inner.append(center + (point - center) * Vector2(0.85, 0.87))

	draw_set_transform(Vector2(5, 8))
	draw_colored_polygon(outer, Color(0, 0, 0, 0.45))
	draw_set_transform(Vector2.ZERO)
	# One flat shade per side, lit from the top left.
	var shades: Array[float] = [0.3, 0.1, -0.18, -0.42, -0.26, 0.02]
	for i in outer.size():
		var next := (i + 1) % outer.size()
		var shade := BRONZE.lightened(shades[i]) if shades[i] > 0.0 else BRONZE.darkened(-shades[i])
		draw_colored_polygon(PackedVector2Array([outer[i], outer[next], inner[next], inner[i]]), shade)

	draw_colored_polygon(inner, Color("#241a22"))
	if portrait != null:
		var top := inner[1].y
		var height := inner[4].y - top
		var uvs := PackedVector2Array()
		for point in inner:
			uvs.append(Vector2(0.5 + (point.x - mid) / height, (point.y - top) / height))
		draw_colored_polygon(inner, Color.WHITE, uvs, portrait)
	_outline(inner, INK, 3.0)
	_outline(inner, Color(GOLD, 0.55), 1.0)
	_outline(outer, INK, 2.5)
	for i in [0, 2, 4]:
		_rivet(outer[i].lerp(inner[i], 0.5), GOLD)


func _rivet(at: Vector2, color: Color) -> void:
	draw_circle(at, 4.5, INK, true, -1.0, true)
	draw_circle(at - Vector2(0.6, 0.8), 3.0, color, true, -1.0, true)


func _outline(points: PackedVector2Array, color: Color, width: float) -> void:
	var closed := points.duplicate()
	closed.append(points[0])
	draw_polyline(closed, color, width, true)
