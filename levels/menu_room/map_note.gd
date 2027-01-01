class_name MapNote
extends Node2D
## A scrap torn off the play map, lying in its lower right corner: what the chosen site is about and the start seal.
## Drawn in the units of PlayBookPage.

const HEAD := preload("res://ui/theme/fonts/BeVietnamPro-Bold.ttf")
const BODY := preload("res://ui/theme/fonts/BeVietnamPro-SemiBold.ttf")
const SCRAP := preload("res://levels/menu_room/map_scrap.gdshader")
const CELLS := preload("res://art/textures/cell_noise.png")
const RECT := Rect2(1400, 652, 600, 430)
const PAPER := Color("ecd9b0")
const RULE := Color("a47f50")
const INK := Color("38231a")
const SEAL := Color("8c2f25")
const SEAL_HOT := Color("b5402f")
const SEAL_TEXT := Color("ffe9bd")

var choice: StringName = GameModeData.CAMPAIGN
## The pointer or the keyboard is on the start seal.
var hot := false
## Some site is not open yet: the scrap says how it opens.
var sealed := false
var _paper := ColorRect.new()


static func start_rect() -> Rect2:
	return Rect2(RECT.get_center().x - 160.0, RECT.end.y - 118.0, 320, 92)


## Lays the torn paper under the words. Once, before it is shown.
func dress() -> void:
	_paper.position = RECT.position - Vector2(60, 60)
	_paper.size = RECT.size + Vector2(120, 120)
	_paper.show_behind_parent = true
	var scrap := ShaderMaterial.new()
	scrap.shader = SCRAP
	var reach := RECT.grow(30.0)
	scrap.set_shader_parameter(&"note", Vector4(reach.position.x, reach.position.y, reach.size.x, reach.size.y))
	scrap.set_shader_parameter(&"sheet_size", Vector2(PlayBookPage.SIZE))
	scrap.set_shader_parameter(&"cell_noise", CELLS)
	scrap.set_shader_parameter(&"paper", PAPER)
	scrap.set_shader_parameter(&"fibers", PlayBookPage.PARCHMENT)
	_paper.material = scrap
	add_child(_paper)


func _draw() -> void:
	var wide := RECT.size.x - 90.0
	var left := RECT.position.x + 45.0
	_draw_heading(PlayBookPage.heading_of(choice), Vector2(left, RECT.position.y + 68.0), wide)
	var text := tr(StringName("play_book.%s.text" % choice))
	var room := 142.0 if sealed else 176.0
	var letters := 36
	while letters > 22 and _tall(text, wide, letters) > room:
		letters -= 1
	var top := RECT.position.y + 112.0 + (room - _tall(text, wide, letters)) * 0.5 + BODY.get_ascent(letters)
	draw_multiline_string(BODY, Vector2(left, top), text, HORIZONTAL_ALIGNMENT_CENTER, wide, letters, -1, INK)
	if sealed:
		var hint := tr(&"play_book.unlock")
		draw_string(BODY, Vector2(left, start_rect().position.y - 22.0), hint, HORIZONTAL_ALIGNMENT_CENTER, wide, PlayBookPage.fit(BODY, hint, wide, 28), SEAL)
	_draw_start()


## The heading, with a rule and a small diamond under it.
func _draw_heading(words: String, at: Vector2, wide: float) -> void:
	draw_string(HEAD, at, words, HORIZONTAL_ALIGNMENT_CENTER, wide, PlayBookPage.fit(HEAD, words, wide, 46), SEAL)
	var y := at.y + 26.0
	var middle := at.x + wide * 0.5
	draw_line(Vector2(at.x + 70.0, y), Vector2(middle - 20.0, y), RULE, 3.0, true)
	draw_line(Vector2(middle + 20.0, y), Vector2(at.x + wide - 70.0, y), RULE, 3.0, true)
	draw_colored_polygon(PackedVector2Array([Vector2(middle, y - 10), Vector2(middle + 10, y), Vector2(middle, y + 10), Vector2(middle - 10, y)]), RULE)


func _tall(text: String, wide: float, letters: int) -> float:
	return BODY.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, wide, letters).y


func _draw_start() -> void:
	var rect := start_rect()
	if hot:
		rect = rect.grow(7.0)
	draw_colored_polygon(_brush(Rect2(rect.position + Vector2(4, 7), rect.size)), Color(INK, 0.35))
	draw_colored_polygon(_brush(rect), SEAL_HOT if hot else SEAL)
	var inner := _brush(rect.grow(-10.0))
	inner.append(inner[0])
	draw_polyline(inner, Color(SEAL_TEXT, 0.55), 2.5, true)
	var letters := 42
	draw_string(HEAD, Vector2(rect.position.x, rect.get_center().y + letters * 0.35), tr(&"play_book.start"), HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, letters, SEAL_TEXT)


## A patch with uneven ends, as a brush or a stamp leaves it.
func _brush(rect: Rect2) -> PackedVector2Array:
	var a := rect.position
	var b := rect.end
	return PackedVector2Array([Vector2(a.x + 6, a.y + 3), Vector2(lerpf(a.x, b.x, 0.5), a.y), Vector2(b.x - 5, a.y + 4), Vector2(b.x, lerpf(a.y, b.y, 0.4)),
			Vector2(b.x - 7, b.y - 3), Vector2(lerpf(a.x, b.x, 0.6), b.y), Vector2(a.x + 4, b.y - 5), Vector2(a.x, lerpf(a.y, b.y, 0.55))])
