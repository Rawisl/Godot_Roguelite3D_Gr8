class_name WaveProgress
extends Control
## A bar with cut corners, drawn like the plate it sits on. It fills to show how far a campaign map has come:
## every wave is the same share of it, and it never goes back. The fill runs on real time.
## A small boss skull marks each place where a boss was met (add_mark). When the hidden boss comes the fill breaks up
## (corrupt) and is red from then on; that runs on game time, like the glitch over the whole screen.

## Cut corner of the bar and the width of its line, in px.
@export var chamfer := 7.0
@export var line_width := 3.0
## Seconds the fill takes to reach a new value.
@export var fill_time := 0.45
@export_group("Colours")
@export var line_colour := Color("#fce3bc")
@export var trough_colour := Color("#1f1815")
@export var fill_colour := Color("#e8c25a")
## The upper half of the fill is this much lighter.
@export_range(0.0, 1.0) var shine := 0.25
## The fill once the hidden boss is there, and the bits of noise on the way to it.
@export var corrupt_colour := Color("#e5484d")
@export var noise_colour := Color("#8cffe6")
@export_group("Boss marks")
@export var mark_icon: Texture2D
@export var mark_size := 22.0
## Seconds a mark takes to pop up.
@export var mark_time := 0.35
@export_group("Noise")
## Seconds one picture of the noise stands, how many bands the fill breaks into and how far they slip, in px.
@export var noise_step := 0.05
@export var noise_bands := 5
@export var noise_slip := 14.0

## Where the fill is heading, 0 to 1.
var target := 0.0

var _shown := 0.0
var _tween: Tween
## Where bosses were met, 0 to 1, and how far each mark has grown.
var _marks: Dictionary[float, float] = {}
var _corrupt := false
var _noise_time := 0.0
var _noise_left := 0.0
var _noise_next := 0.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	set_process(false)


## Moves the fill on to share (0 to 1); a smaller one than before is left out.
func advance_to(share: float) -> void:
	var next := clampf(share, 0.0, 1.0)
	if next <= target:
		return
	target = next
	_stop()
	_tween = create_tween().set_ignore_time_scale().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_tween.tween_method(_show_share, _shown, target, fill_time)


## Marks share (0 to 1) as a place where a boss was met.
func add_mark(share: float) -> void:
	if _marks.has(share):
		return
	_marks[share] = 0.0
	var pop := create_tween().set_ignore_time_scale().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	pop.tween_method(_grow_mark.bind(share), 0.0, 1.0, mark_time)


func marks() -> Array[float]:
	return _marks.keys()


## The hidden boss is coming: the full bar breaks up for seconds of game time and comes back red.
func corrupt(seconds: float) -> void:
	advance_to(1.0)
	_corrupt = true
	_noise_time = maxf(seconds, 0.0)
	_noise_left = _noise_time
	_noise_next = 0.0
	set_process(_noise_left > 0.0)
	queue_redraw()


func is_corrupt() -> bool:
	return _corrupt


func is_noisy() -> bool:
	return _noise_left > 0.0


## Empties the bar at once, for a new run.
func reset() -> void:
	_stop()
	_marks.clear()
	_corrupt = false
	_noise_left = 0.0
	set_process(false)
	target = 0.0
	_show_share(0.0)


func _stop() -> void:
	if _tween != null:
		_tween.kill()


func _process(delta: float) -> void:
	_noise_left = maxf(0.0, _noise_left - delta)
	_noise_next -= delta
	if _noise_left <= 0.0:
		set_process(false)
		queue_redraw()
	elif _noise_next <= 0.0:
		_noise_next = noise_step
		queue_redraw()


func _grow_mark(grown: float, share: float) -> void:
	if _marks.has(share):
		_marks[share] = grown
		queue_redraw()


func _show_share(share: float) -> void:
	_shown = share
	queue_redraw()


func _draw() -> void:
	var room := Rect2(Vector2.ZERO, size).grow(-line_width * 0.5)
	var outline := _cut_rect(room, chamfer)
	draw_colored_polygon(outline, trough_colour)
	var inside := room.grow(-line_width * 0.5)
	var filled := Rect2(inside.position, Vector2(inside.size.x * _shown, inside.size.y))
	var top := Rect2(filled.position, Vector2(filled.size.x, filled.size.y * 0.5))
	# How much of the fill has turned: all of it once the noise is over.
	var turned := 0.0 if not _corrupt else 1.0 - _noise_left / maxf(_noise_time, 0.001)
	var noisy: bool = is_noisy() and GameState.get_setting(&"reduce_flash", false) != true
	if noisy:
		_draw_noise(inside, filled, turned)
	else:
		var colour := fill_colour.lerp(corrupt_colour, turned)
		_draw_part(inside, filled, colour)
		_draw_part(inside, top, colour.lightened(shine))
	outline.append(outline[0])
	draw_polyline(outline, line_colour, line_width, true)
	for share in _marks:
		_draw_mark(share, _marks[share])


## One picture of the noise: bands of the fill that slip sideways, more and more of them red, and stray bits.
func _draw_noise(inside: Rect2, filled: Rect2, turned: float) -> void:
	var height := inside.size.y / maxi(1, noise_bands)
	for band in noise_bands:
		var slip := _rng.randf_range(-noise_slip, noise_slip)
		var part := Rect2(filled.position + Vector2(slip, height * band), Vector2(filled.size.x, height))
		_draw_part(inside, part, corrupt_colour if _rng.randf() < turned else fill_colour)
	for bit in noise_bands:
		var at := Vector2(_rng.randf_range(0.0, inside.size.x), _rng.randf_range(0.0, inside.size.y))
		var part := Rect2(inside.position + at, Vector2(_rng.randf_range(4.0, 22.0), _rng.randf_range(2.0, 5.0)))
		_draw_part(inside, part, noise_colour if bit % 2 == 0 else trough_colour)


## A skull on the bar with a dark edge, so it reads on every colour of the fill.
func _draw_mark(share: float, grown: float) -> void:
	if mark_icon == null or grown <= 0.0:
		return
	var half := mark_size * 0.5
	var at := Vector2(clampf(size.x * share, half, size.x - half), size.y * 0.5)
	for edge in [4.0, 0.0]:
		var side: float = (mark_size + edge) * grown
		draw_texture_rect(mark_icon, Rect2(at - Vector2.ONE * side * 0.5, Vector2.ONE * side), false,
				Color(0.0, 0.0, 0.0, 0.8) if edge > 0.0 else Color.WHITE)


## The part of the bar's inside that lies in part.
func _draw_part(inside: Rect2, part: Rect2, colour: Color) -> void:
	if part.size.x < 0.5:
		return
	var corners := PackedVector2Array([part.position, Vector2(part.end.x, part.position.y), part.end, Vector2(part.position.x, part.end.y)])
	for shape in Geometry2D.intersect_polygons(_cut_rect(inside, chamfer), corners):
		draw_colored_polygon(shape, colour)


static func _cut_rect(rect: Rect2, cut: float) -> PackedVector2Array:
	var a := rect.position
	var b := rect.end
	return PackedVector2Array([Vector2(a.x + cut, a.y), Vector2(b.x - cut, a.y), Vector2(b.x, a.y + cut), Vector2(b.x, b.y - cut),
			Vector2(b.x - cut, b.y), Vector2(a.x + cut, b.y), Vector2(a.x, b.y - cut), Vector2(a.x, a.y + cut)])
