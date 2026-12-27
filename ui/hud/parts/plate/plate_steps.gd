class_name PlateSteps
extends PlatePart
## The steps a passive card has gathered (Kill Streak, Spirit Charge), under the HP: a cell each in the card's colour,
## with a thin line under them that runs out with the time the card keeps them. A new cell flashes, a full row glows,
## and the cells fall when the steps are lost. A loud row (Kill Streak) is bigger, and every kill shows on it as a hit
## does on the HP: the row flashes and swells, the cell won shakes white, and pieces fly out of it.

@export var cell_height := 7.0
@export var time_height := 2.0
@export var cell_gap := 3.0
@export var icon_size := 20.0
@export var empty_color := Color("#0f1116", 0.8)
@export var edge_color := Color("#f4f1ea", 0.5)
@export var pop_time := 0.25
@export var fall_time := 0.35
@export var full_beat := 2.0
@export_group("Loud")
@export var loud_height := 13.0
@export var loud_icon := 25.0
@export var loud_edge := Color("#fff4ec")
@export var loud_empty := Color("#2a0a1c")
@export var flash_time := 0.13
@export var swell := 1.14
@export var swell_time := 0.22
## Seconds the cell won shakes, the pixels and how fast, and how much bigger it starts.
@export var shake_time := 0.38
@export var shake := 4.5
@export var shake_rate := 36.0
@export var starts_at := 1.7
## Pieces that fly out of a cell, their seconds, and pixels a second they fly and fall.
@export var pieces := 6
@export var piece_time := 0.5
@export var fly_speed := 120.0
@export var fall_speed := 330.0
@export_group("")

var steps := 0
var most := 0

var _share := -1.0
var _drawn_share := -1.0
var _color := Color.WHITE
var _pop := 1.0
var _fall := 1.0
var _fell := 0
var _clock := 0.0
var _calm := false
var _still := false
var _loud := false
## Seconds since the last kill, INF without one, and the cells it won: with the row full, all of them.
var _kill := INF
var _won_from := 0
var _kills := 0

@onready var _icon: TextureRect = $Icon


func _ready() -> void:
	_calm = GameState.get_setting(&"reduce_flash", false) == true
	_still = GameState.get_setting(&"reduced_motion", false) == true
	_fit()


func make_loud() -> void:
	_loud = true
	cell_height = loud_height
	icon_size = loud_icon
	time_height = 3.0
	edge_color = loud_edge
	empty_color = loud_empty
	_fit()


func _fit() -> void:
	custom_minimum_size.y = icon_size
	_icon.size = Vector2(icon_size, icon_size)
	_icon.pivot_offset = _icon.size * 0.5


func set_icon(icon: Texture2D) -> void:
	_icon.texture = icon


func show_steps(new_steps: int, new_most: int, time_share: float, color: Color) -> void:
	var changed := new_steps != steps or new_most != most or color != _color
	# With the row full a kill only gives it its time back.
	var again := new_steps == steps and new_steps >= new_most and new_most > 0 and time_share > _share + 0.01
	if _loud and (new_steps > steps or again):
		_kill = 0.0
		_kills += 1
		_won_from = 0 if again else maxi(steps, 0)
		changed = true
	if new_steps > steps:
		_pop = 0.0
	elif new_steps < steps:
		_fall = 0.0
		_fell = steps
	steps = new_steps
	most = new_most
	_share = time_share
	_color = color
	# The time comes every tick: only a change one can see is worth drawing.
	if changed or absf(_share - _drawn_share) * size.x > 0.5:
		queue_redraw()
	if changed:
		set_process(true)


func is_bursting() -> bool:
	return _kill < maxf(shake_time, piece_time)


func is_full() -> bool:
	return most > 0 and steps >= most


func _process(delta: float) -> void:
	var real := delta / maxf(Engine.time_scale, 0.001)
	_clock += real
	_pop += real / pop_time
	_fall += real / fall_time
	_kill += real
	if _loud:
		var out := maxf(0.0, 1.0 - _kill / swell_time) if not _still else 0.0
		pivot_offset = size * 0.5
		scale = Vector2.ONE * lerpf(1.0, swell, sin(out * PI * 0.5))
		_icon.scale = Vector2.ONE * (1.0 + 0.45 * out)
	queue_redraw()
	if _pop >= 1.0 and _fall >= 1.0 and not is_full() and not is_bursting():
		set_process(false)


func _paint(mesh: WoodMesh) -> void:
	if most <= 0:
		return
	_drawn_share = _share
	var left := icon_size + 5.0
	var wide := (size.x - left + cell_gap) / most - cell_gap
	var top := (size.y - cell_height - time_height - 2.0) * 0.5
	var beat := (0.5 + 0.5 * sin(_clock * TAU * full_beat)) if is_full() and not _calm else 0.0
	var white := 0.0 if _calm else maxf(0.0, 1.0 - _kill / flash_time)
	if _loud:
		# One dark ground under the whole row, so its colour stands off whatever lies behind.
		mesh.fill(_leaning(Rect2(left - 3.5, top - 3.5, size.x - left + 7.0, cell_height + 7.0)), Color(0.06, 0.02, 0.05, 0.85))
	for i in most:
		var cell := Rect2(left + i * (wide + cell_gap), top, wide, cell_height)
		mesh.fill(_leaning(cell.grow(1.0)), edge_color if not _loud or i < steps else Color(edge_color, 0.45))
		mesh.fill(_leaning(cell), Color(empty_color, 0.95))
		if i < steps and _loud:
			_draw_loud(mesh, cell, i, white, beat)
		elif i < steps:
			var fresh := maxf(0.0, 1.0 - _pop) if i == steps - 1 else 0.0
			var bright := maxf(fresh, beat * 0.55)
			mesh.shaded(_leaning(cell.grow(3.0 * fresh)), _color.lightened(0.45).lerp(Color.WHITE, bright), _color.lerp(Color.WHITE, bright * 0.6))
		elif _fall < 1.0 and i < _fell:
			var off := Vector2(0.0, 22.0 * _fall * _fall)
			mesh.fill(Transform2D(0.0, off) * _leaning(cell), Color(_color, 1.0 - _fall))
	if _share >= 0.0 and steps > 0:
		var line := Rect2(left, top + cell_height + 2.0, (size.x - left) * _share, time_height)
		mesh.fill(PackedVector2Array([line.position, line.position + Vector2(line.size.x, 0.0), line.end, line.position + Vector2(0.0, line.size.y)]),
				_color.lightened(0.3) if not _loud else Color.WHITE)
	if _loud and _kill < piece_time and not _still:
		for i in range(_won_from, steps):
			_draw_pieces(mesh, Vector2(left + i * (wide + cell_gap) + wide * 0.5, top + cell_height * 0.5), i)


## A lit cell of the loud row; one just won starts big and white and shakes into its place.
func _draw_loud(mesh: WoodMesh, cell: Rect2, i: int, white: float, beat: float) -> void:
	var fresh := maxf(0.0, 1.0 - _kill / shake_time) if i >= _won_from else 0.0
	var bright := maxf(white, beat * 0.3)
	var off := Vector2.ZERO
	if fresh > 0.0 and not _still:
		var turn := _kill * shake_rate + i * 1.7
		off = Vector2(sin(turn), cos(turn * 0.83)) * shake * fresh
		cell = cell.grow_individual(0.0, cell_height * (starts_at - 1.0) * 0.5 * fresh, 0.0, cell_height * (starts_at - 1.0) * 0.5 * fresh)
		if not _calm:
			# A blink back to its colour half way, as on the HP.
			bright = maxf(bright, fresh if sin(_kill * 30.0) > -0.35 else 0.15)
	mesh.shaded(Transform2D(0.0, off) * _leaning(cell), _color.lightened(0.16).lerp(Color.WHITE, bright), _color.lerp(Color.WHITE, bright * 0.8))


func _draw_pieces(mesh: WoodMesh, at: Vector2, i: int) -> void:
	var k := _kill / piece_time
	var color := Color.WHITE.lerp(_color, smoothstep(0.0, 0.35, k))
	color.a = 1.0 - smoothstep(0.5, 1.0, k)
	var many := pieces if _won_from > 0 or steps - _won_from <= 1 else ceili(pieces * 0.4)
	for n in many:
		var a := fmod(n * 0.377 + i * 0.219 + _kills * 0.618, 1.0)
		var b := fmod(n * 0.713 + i * 0.531 + _kills * 0.37, 1.0)
		var way := Vector2(a * 2.4 - 1.2, -0.45 - b * 0.9)
		var to := at + way * fly_speed * _kill + Vector2.DOWN * fall_speed * _kill * _kill
		var half := Vector2(4.5, 4.0) * lerpf(1.0, 0.35, k) * (0.7 + 0.7 * a)
		mesh.fill(Transform2D((a - 0.5) * 14.0 * _kill + b * 3.0, to) * PackedVector2Array([Vector2(-half.x, -half.y * 0.6), Vector2(half.x * 0.7, -half.y),
				Vector2(half.x, half.y * 0.5), Vector2(-half.x * 0.6, half.y)]), color)


func _leaning(cell: Rect2) -> PackedVector2Array:
	var off := cell.size.y * 0.3
	return PackedVector2Array([cell.position + Vector2(off, 0.0), cell.position + Vector2(cell.size.x + off, 0.0), cell.end - Vector2(off, 0.0),
			cell.position + Vector2(-off, cell.size.y)])
