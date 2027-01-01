extends Node2D
## Prints a piece cut out of the real level and the enemy peeking out from behind it. Origin is the pin hole.

## From the pin hole up to the foot of the picture.
const PIN_GAP := 57.0
## How a chosen picture is held over the paper: how far up, how much bigger, and where its shadow falls from it.
const HELD_UP := 20.0
const HELD_ZOOM := 0.05
const SHADOW_FALL := Vector2(17, 30)
const SHADOW := Color(0.12, 0.055, 0.025, 0.62)
## Share of the choosing in which the picture only takes on its colors. Until then it is ink on see-through paper, and
## whatever stood behind it would show through, so it is lifted and the enemies come out after that.
const SOLID := 0.36
const SOFT := preload("res://levels/menu_room/map_shadow.gdshader")
const COMIC := preload("res://levels/menu_room/map_comic.gdshader")
## Portrait, its crop, how far under the top of the picture the enemy stands, so its neck stays hidden, and how far to the
## side, as a share of the picture.
const FACES := {
	GameModeData.CAMPAIGN: ["grunt", Rect2(106, 94, 272, 260), 88.0, -0.18],
	GameModeData.CAVE: ["frost_slime", Rect2(136, 192, 182, 178), 80.0, -0.18],
	GameModeData.INFERNO: ["xich_kiem", Rect2(143, 99, 185, 184), 158.0, -0.12],
	GameModeData.DARK_POINT: ["black_dragon", Rect2(98, 0, 248, 248), 98.0, 0.17],
}
## Pictures of the size of the site's own that come out from behind it when it is chosen, the furthest back first, and
## how far behind it each one waits, as shares of the picture.
const COMPANY := {
	GameModeData.ENDLESS: {"brute": Vector2(0.0, 0.4), "archer": Vector2(0.34, 0.2), "rider": Vector2(-0.34, 0.2),
			"left": Vector2(0.27, 0.15), "right": Vector2(-0.27, 0.15)},
	GameModeData.NIGHTMARE: {"back": Vector2(0.0, 0.42), "left": Vector2(0.30, 0.22), "right": Vector2(-0.30, 0.22)},
}
## While the one in front is alone: how much bigger it is, and how far it is moved to stand in the middle.
const ALONE := {
	GameModeData.ENDLESS: Vector2(1.6, 0.0),
	GameModeData.NIGHTMARE: Vector2(1.26, -0.15),
}

var _capture: Texture2D
var _face: Texture2D
var _shadow := Node2D.new()
var _company: Array[Array] = []
var _alone := Vector2(1.0, 0.0)
var _crop: Rect2
var _sink := 0.0
var _aside := 0.0
var _bounds: Rect2
var _rise := -1.0
## The same from the moment the picture is solid: 0 lies flat and alone, 1 is held up with its enemies out.
var _up := 0.0
var _lit := false
var _opened := 1.0


func _init(id: StringName, room: Vector2) -> void:
	_capture = load("res://art/ui/play_book/map_%s.webp" % id)
	if FACES.has(id):
		var look: Array = FACES[id]
		_face = load("res://art/cards/portraits/%s.png" % look[0])
		_crop = look[1]
		_sink = look[2]
		_aside = look[3]
	for who: String in COMPANY.get(id, {}):
		_company.append([load("res://art/ui/play_book/map_%s_%s.webp" % [id, who]), COMPANY[id][who]])
	_alone = ALONE.get(id, _alone)
	var extent := _capture.get_size()
	extent *= minf(room.x / extent.x, room.y / extent.y)
	_bounds = Rect2(Vector2(-extent.x * 0.5, -extent.y - PIN_GAP), extent)
	var print_material := ShaderMaterial.new()
	print_material.shader = COMIC
	material = print_material
	var soft := ShaderMaterial.new()
	soft.shader = SOFT
	_shadow.material = soft
	_shadow.show_behind_parent = true
	_shadow.draw.connect(_draw_shadow)
	add_child(_shadow)


## rise: 0 lies printed on the paper, 1 is held up in its colors. opened: 0 is still sealed and all dark
## brown, 1 is open; on the way it flares up in its colors.
func show_state(rise: float, lit: bool, opened: float) -> void:
	if _rise == rise and _lit == lit and _opened == opened:
		return
	_lit = lit
	_opened = opened
	_rise = rise
	_up = clampf((rise - SOLID) / (1.0 - SOLID), 0.0, 1.0)
	(material as ShaderMaterial).set_shader_parameter(&"color_amount", maxf(smoothstep(0.0, SOLID, rise), sin(PI * opened)))
	(material as ShaderMaterial).set_shader_parameter(&"opened", opened)
	queue_redraw()
	_shadow.queue_redraw()


## A little too far at first, as something picked up is.
func _held() -> float:
	return 1.0 - pow(1.0 - _up, 3.0) + 0.14 * sin(_up * PI)


func _draw() -> void:
	var held := _held()
	var zoom := 1.0 + HELD_ZOOM * held + 0.09 * sin(PI * _opened)
	var middle := _bounds.get_center()
	draw_set_transform(middle * (1.0 - zoom) + Vector2(0, -HELD_UP * held), 0.0, Vector2(zoom, zoom))
	if _face != null and _up > 0.0:
		var face := Vector2(160, 160) * (0.75 + 0.25 * held)
		var base := Vector2(_bounds.size.x * _aside, _bounds.position.y + _sink + 95.0 * (1.0 - held))
		draw_texture_rect_region(_face, Rect2(base - face * Vector2(0.5, 1), face), _crop, Color(Color.WHITE, smoothstep(0.0, 0.2, _up)))
	for piece: Array in _pieces():
		draw_texture_rect(piece[0], piece[1], false, Color(Color.WHITE, piece[2]))


func _draw_shadow() -> void:
	if _up <= 0.0:
		return
	var held := _held()
	var spill := 40.0
	for piece: Array in _pieces():
		var picture: Texture2D = piece[0]
		var place: Rect2 = piece[1]
		var texels := spill * picture.get_width() / place.size.x
		_shadow.draw_texture_rect_region(picture, Rect2(place.position + SHADOW_FALL * held, place.size).grow(spill),
				Rect2(Vector2.ZERO, picture.get_size()).grow(texels), Color(SHADOW, SHADOW.a * minf(held, 1.0) * piece[2]))


## What the picture is made of, the furthest back first: texture, place, how solid it is.
func _pieces() -> Array[Array]:
	var out: Array[Array] = []
	var rect := _bounds.grow(5.0) if _lit else _bounds
	# One after the other, each a little too far and back.
	var wait := 0.32 / maxi(1, _company.size() - 1)
	for i in _company.size():
		var come := clampf((_up - wait * i) / 0.68, 0.0, 1.0)
		if come > 0.0:
			var hidden: Vector2 = _company[i][1] * (pow(1.0 - come, 2.0) - 0.16 * sin(come * PI))
			out.append([_company[i][0], Rect2(rect.position + hidden * rect.size, rect.size), smoothstep(0.0, 0.35, come)])
	if not _company.is_empty():
		var alone := 1.0 - smoothstep(0.0, 0.55, _up)
		var grown := rect.size * lerpf(1.0, _alone.x, alone)
		rect = Rect2(rect.get_center().x - grown.x * (0.5 - _alone.y * alone), rect.end.y - grown.y, grown.x, grown.y)
	out.append([_capture, rect, 1.0])
	return out
