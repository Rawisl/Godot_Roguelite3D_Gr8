class_name PlateHpBar
extends PlatePart
## The HP on the commander's plate: a red bar cut into cells. What a hit takes off turns white and shakes where it was,
## cell by cell, while the whole bar flashes and swells; then it breaks from its right end and the pieces fall away.
## Runs on real time. The number lies over it.

@export var cells := 10
@export_group("Colours")
@export var rim_color := Color("#fff4ec")
@export var edge_color := Color("#1a0608", 0.9)
@export var track_color := Color("#3a0d12", 0.94)
@export var line_color := Color("#7a2a30", 0.8)
@export var top_color := Color("#ff6a57")
@export var bottom_color := Color("#c5141f")
@export var shine_color := Color(1.0, 1.0, 1.0, 0.34)
@export var lost_color := Color("#ffffff")
@export var piece_color := Color("#ff4a3d")
## The rim while the HP is low.
@export var low_color := Color("#ff3b30")
@export_group("Shape")
@export var rim := 2.0
@export var corner := 8.0
@export var cell_gap := 2.0
@export_group("Hit")
## Seconds the lost part shakes, then the seconds a cell takes to break up and by how much each waits for the one
## to its right.
@export var shake_time := 0.42
@export var break_time := 0.5
@export var break_step := 0.035
## Pixels it shakes and how fast, pixels a second the pieces fly and fall, and pieces a cell breaks into.
@export var shake := 5.0
@export var shake_rate := 34.0
@export var fly_speed := 115.0
@export var fall_speed := 330.0
@export var pieces := 3
@export var flash_time := 0.12
@export var swell := 1.07
@export var swell_time := 0.2
## Seconds the number takes to run to the new value, and the fill to grow back.
@export var count_time := 0.28
@export var heal_time := 0.3
@export_group("")
## Beats a second of the rim while the HP is low.
@export var low_beat := 1.5

const MOST_LOST := 10


## What one hit took off, from the share left to the share before it.
class Lost:
	var from := 0.0
	var to := 0.0
	var age := 0.0
	var own := 0.0


var _hp := 0
var _max := 0
var _low := false
## Share that is drawn red now; behind _share() while it grows back.
var _filled := 0.0
var _lost: Array[Lost] = []
var _flash := 0.0
var _swell := 0.0
var _beat := 0.0
var _shown_hp := 0.0
var _seeds := 0
var _still := false
var _calm := false

@onready var _number: Label = $Number


func _ready() -> void:
	_read_settings()
	EventBus.settings_changed.connect(_read_settings.unbind(3))


func _read_settings() -> void:
	_still = GameState.get_setting(&"reduced_motion", false) == true
	_calm = GameState.get_setting(&"reduce_flash", false) == true
	queue_redraw()


## Forgets the last value: the next one shows without an effect.
func reset() -> void:
	_max = 0
	_lost.clear()
	_flash = 0.0
	_swell = 0.0


func set_hp(hp: int, max_hp: int, low: bool) -> void:
	var before := _share()
	var fresh := _max <= 0
	var hurt := hp < _hp
	_hp = maxi(hp, 0)
	_max = max_hp
	_low = low
	var now := _share()
	if fresh:
		_filled = now
		_shown_hp = _hp
	elif hurt and now < before - 0.0001:
		_take_off(now, before)
	_filled = minf(_filled, now)
	set_process(true)
	queue_redraw()


## True while something on it moves.
func is_moving() -> bool:
	return not _lost.is_empty() or _flash > 0.0 or _swell > 0.0 or _low or _filled < _share() or roundi(_shown_hp) != _hp


func lost_parts() -> int:
	return _lost.size()


func _share() -> float:
	return clampf(float(_hp) / _max, 0.0, 1.0) if _max > 0 else 0.0


func _take_off(from: float, to: float) -> void:
	var part := Lost.new()
	part.from = from
	part.to = to
	_seeds += 1
	part.own = fmod(_seeds * 0.618, 1.0)
	_lost.append(part)
	if _lost.size() > MOST_LOST:
		_lost.pop_front()
	_flash = 0.0 if _calm else 1.0
	_swell = 0.0 if _still else 1.0


func _process(delta: float) -> void:
	var real := delta / maxf(Engine.time_scale, 0.001)
	_flash = maxf(0.0, _flash - real / flash_time)
	_swell = maxf(0.0, _swell - real / swell_time)
	for part in _lost:
		part.age += real
	_lost = _lost.filter(func(part: Lost) -> bool: return part.age < _life(part))
	_filled = move_toward(_filled, _share(), real / heal_time)
	_shown_hp = move_toward(_shown_hp, _hp, maxf(absf(_shown_hp - _hp), 6.0) * real / count_time * 1.6)
	if _low:
		_beat += real * low_beat
	_number.text = UiFormat.tr_fmt(&"hud.ratio", {"value": roundi(_shown_hp), "max": _max})
	pivot_offset = size * 0.5
	scale = Vector2.ONE * lerpf(1.0, swell, sin(_swell * PI * 0.5))
	queue_redraw()
	if not is_moving():
		set_process(false)


func _life(part: Lost) -> float:
	return shake_time + break_time + break_step * cells * (part.to - part.from)


func _paint(mesh: WoodMesh) -> void:
	var whole := Rect2(Vector2.ZERO, size)
	var beat := maxf(0.0, sin(_beat * TAU)) if _low and not _calm else (1.0 if _low else 0.0)
	mesh.fill(_round(whole.grow(1.5), corner + 1.5), edge_color)
	mesh.fill(_round(whole, corner), rim_color.lerp(low_color, beat * 0.85))
	mesh.fill(_round(whole.grow(-rim), corner - rim), track_color)
	var white := _flash * _flash
	var wide := (size.x - rim * 2.0) / cells
	for i in range(floori(_filled * cells) + 1, cells):
		var x := rim + wide * i
		mesh.fill(_slice(x - cell_gap * 0.5, x + cell_gap * 0.5, rim), line_color)
	for i in cells:
		var piece := _cut(0.0, _filled, i)
		if piece.y > piece.x:
			_draw_red(mesh, piece, white)
	for part in _lost:
		_draw_lost(mesh, part)


## The part of cell i between two shares of the bar, in pixels; empty where it ends before it begins.
func _cut(from: float, to: float, i: int) -> Vector2:
	var run := size.x - rim * 2.0
	var wide := run / cells
	var left := rim + wide * i + (cell_gap * 0.5 if i > 0 else 0.0)
	var right := rim + wide * (i + 1) - (cell_gap * 0.5 if i < cells - 1 else 0.0)
	return Vector2(maxf(left, rim + run * from), minf(right, rim + run * to))


func _draw_red(mesh: WoodMesh, piece: Vector2, white: float) -> void:
	mesh.shaded(_slice(piece.x, piece.y, rim), top_color.lerp(Color.WHITE, white), bottom_color.lerp(Color.WHITE, white))
	var shine := _slice(piece.x, piece.y, rim + 1.5, 0.42)
	mesh.shaded(shine, shine_color, Color(shine_color, shine_color.a * 0.25))


func _draw_lost(mesh: WoodMesh, part: Lost) -> void:
	var last := ceili(part.to * cells - 0.001) - 1
	for i in range(floori(part.from * cells + 0.001), last + 1):
		var piece := _cut(maxf(part.from, _filled), part.to, i)
		if piece.y <= piece.x:
			continue
		var breaks := part.age - shake_time - (last - i) * break_step
		if breaks < 0.0:
			var calms := 1.0 - clampf(part.age / shake_time, 0.0, 1.0)
			var turn := part.age * shake_rate + (i * 1.7 + part.own) * TAU
			var off := Vector2(sin(turn), cos(turn * 0.83 + i)) * shake * (0.35 + 0.65 * calms) if not _still else Vector2.ZERO
			var color := lost_color if not _calm else piece_color.lerp(lost_color, 0.45)
			# A blink back to red half way, so it reads as a flash and not as an empty cell.
			if not _calm and sin(part.age * 26.0) < -0.35 and part.age > 0.08:
				color = piece_color.lerp(lost_color, 0.35)
			mesh.fill(Transform2D(0.0, off) * _slice(piece.x, piece.y, rim - 1.0), color)
		elif breaks < break_time:
			if _still:
				mesh.fill(_slice(piece.x, piece.y, rim), Color(piece_color, 1.0 - breaks / break_time))
			else:
				_draw_pieces(mesh, piece, breaks, i, part.own)


## A cell in pieces: each flies its own way, turns, falls and goes out.
func _draw_pieces(mesh: WoodMesh, cell: Vector2, age: float, i: int, own: float) -> void:
	var k := age / break_time
	var high := size.y - rim * 2.0
	var color := lost_color.lerp(piece_color, smoothstep(0.0, 0.45, k))
	color.a = 1.0 - smoothstep(0.55, 1.0, k)
	for n in pieces:
		var a := fmod((n * 0.377 + i * 0.219 + own) * 1.0, 1.0)
		var b := fmod(n * 0.713 + i * 0.531 + own * 1.7, 1.0)
		var at := Vector2(lerpf(cell.x, cell.y, (n + 0.5) / pieces), rim + high * (0.3 + 0.4 * b))
		var way := Vector2(a * 1.6 - 0.35, -0.55 - b)
		at += way * fly_speed * age + Vector2.DOWN * fall_speed * age * age
		var half := Vector2(maxf(cell.y - cell.x, 7.0) / pieces, high * 0.5) * lerpf(0.95, 0.4, k) * (0.75 + 0.5 * a)
		var turn := Transform2D((a - 0.5) * 9.0 * age + b, at)
		mesh.fill(turn * PackedVector2Array([Vector2(-half.x, -half.y * 0.6), Vector2(half.x * 0.7, -half.y), Vector2(half.x, half.y * 0.5),
				Vector2(-half.x * 0.6, half.y)]), color)


## A box with round corners.
static func _round(box: Rect2, radius: float) -> PackedVector2Array:
	var r := clampf(radius, 0.0, minf(box.size.x, box.size.y) * 0.5)
	var points := PackedVector2Array()
	var middles := [box.end - Vector2(r, r), Vector2(box.position.x + r, box.end.y - r), box.position + Vector2(r, r), Vector2(box.end.x - r, box.position.y + r)]
	for quarter in 4:
		for k in 5:
			points.append(middles[quarter] + Vector2.from_angle((quarter + k / 4.0) * PI * 0.5) * r)
	return points


## The inside of the bar between two of its columns, inset pixels from its edge, down to a share of its height.
func _slice(left: float, right: float, inset: float, down := 1.0) -> PackedVector2Array:
	var r := maxf(corner - inset, 0.0)
	var top := PackedVector2Array()
	var bottom := PackedVector2Array()
	var columns := PackedFloat32Array([left])
	for step: float in [0.3, 1.0]:
		if inset + r * step > left and inset + r * step < right:
			columns.append(inset + r * step)
	for step: float in [1.0, 0.3]:
		if size.x - inset - r * step > left and size.x - inset - r * step < right:
			columns.append(size.x - inset - r * step)
	columns.append(right)
	var high := size.y - inset * 2.0
	for x in columns:
		var into := r - minf(maxf(x - inset, 0.0), maxf(size.x - inset - x, 0.0))
		var drop := r - sqrt(maxf(r * r - into * into, 0.0)) if into > 0.0 else 0.0
		top.append(Vector2(x, inset + drop))
		bottom.append(Vector2(x, maxf(inset + drop, inset + (high - drop) * down)))
	bottom.reverse()
	top.append_array(bottom)
	return top
