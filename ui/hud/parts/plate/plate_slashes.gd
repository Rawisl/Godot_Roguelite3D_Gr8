class_name PlateSlashes
extends PlatePart
## How far the chain of swings has come toward the sword's last blow: a stroke for each swing before it, each taller
## than the one before, and a blade point for the blow itself, in the sword's colour. The chain is felt: with every
## swing the row grows and jolts harder, the new stroke jumps up, and once the next swing is the blow the whole row
## trembles and its point glows. They fly apart as it is struck. They fade while the chain waits, and drop when it is
## lost. Ma Kiếm's last blow waits for its rage instead: a small bar that fills.

@export var stroke := Vector2(8.0, 18.0)
@export var stroke_gap := 4.0
## Pixels a stroke's top leans to the right.
@export var lean := 5.5
## Height of the first stroke and of the last, as shares of the stroke's.
@export var first_high := 0.72
@export var last_high := 1.3
## Half the width and height of the last blow's point.
@export var point := Vector2(12.0, 15.0)
@export var rage_width := 96.0
@export var empty_color := Color("#0f1116", 0.78)
@export var edge_color := Color("#f4f1ea", 0.55)
@export var pop_time := 0.22
@export var burst_time := 0.55
## Breaths a second of the point while the blow is ready.
@export var ready_beat := 2.6
@export var waiting_alpha := 0.45
@export_group("Chain")
## How much bigger the row is with the chain full, and as the blow is struck.
@export var grows := 1.42
@export var blow_grows := 1.75
## Seconds a jolt lasts, how fast it shakes, and the pixels and degrees of the first swing's jolt and of the last one's.
@export var jolt_time := 0.34
@export var jolt_rate := 40.0
@export var jolt_off := Vector2(2.0, 6.5)
@export var jolt_turn := Vector2(2.0, 9.0)
## How much bigger the row gets for a moment with a swing, and the newest stroke.
@export var jolt_swell := 0.2
@export var stroke_jump := 0.9
## Pixels the row trembles while the blow is ready.
@export var tremble := 1.5
@export_group("")

var _swings := 0
var _last := 0
var _hold := 0.0
var _hold_most := 0.0
var _rage := 0
var _rage_most := 0
var _rage_lit := 0.0
var _color := Color.WHITE
var _light := Color.WHITE
var _clock := 0.0
## Seconds since the newest stroke lit up, and since the blow was struck, as shares of their times.
var _pop := 1.0
var _burst := 1.0
## Share of its size the row has grown with the chain, and what is left of the jolt of the last swing.
var _grown := 0.0
var _jolt := 0.0
var _calm := false
var _still := false


func _ready() -> void:
	_read_settings()
	EventBus.settings_changed.connect(_read_settings.unbind(3))
	EventBus.sword_combo_changed.connect(show_swings)
	EventBus.sword_rage_changed.connect(show_rage)


func _read_settings() -> void:
	_calm = GameState.get_setting(&"reduce_flash", false) == true
	_still = GameState.get_setting(&"reduced_motion", false) == true


func set_colors(color: Color, light: Color) -> void:
	_color = color
	_light = light
	queue_redraw()


func reset() -> void:
	show_swings(0, _last, 0.0)
	_burst = 1.0
	_jolt = 0.0


func show_swings(swings: int, last_blow: int, hold: float) -> void:
	if last_blow > 0 and swings >= last_blow and _swings < last_blow:
		_burst = 0.0
		_jolt = 1.0
	elif swings > _swings:
		_pop = 0.0
		_jolt = 1.0
	_swings = swings
	_hold = hold
	_hold_most = hold
	if last_blow != _last:
		_last = last_blow
		_fit()
	set_process(true)
	queue_redraw()


func show_rage(value: int, most: int) -> void:
	if value > _rage:
		_pop = 0.0
		_jolt = 1.0
	elif _rage_most > 0 and _rage >= _rage_most and value < _rage:
		_burst = 0.0
		_jolt = 1.0
	_rage = value
	if most != _rage_most:
		_rage_most = most
		_rage_lit = _full()
		_jolt = 0.0
		_fit()
	set_process(true)
	queue_redraw()


## True once the next swing is the last blow.
func is_ready_to_blow() -> bool:
	return _rage >= _rage_most if _rage_most > 0 else _last > 0 and _swings == _last - 1


## How far the chain has come, 0 to 1.
func chain() -> float:
	if _rage_most > 0:
		return _full()
	return clampf(float(_swings) / (_last - 1), 0.0, 1.0) if _last > 1 else 0.0


## How big the row stands now; 1 without a chain.
func row_scale() -> float:
	return place.get_scale().x


func _full() -> float:
	return clampf(float(_rage) / _rage_most, 0.0, 1.0) if _rage_most > 0 else 0.0


func _fit() -> void:
	var wide := rage_width if _rage_most > 0 else (_last - 1) * (stroke.x + stroke_gap) + point.x * 2.0 + lean
	custom_minimum_size = Vector2(wide, maxf(stroke.y, point.y * 2.0) - 2.0)
	visible = _rage_most > 0 or _last > 0


func _process(delta: float) -> void:
	var real := delta / maxf(Engine.time_scale, 0.001)
	_clock += real
	_pop += real / pop_time
	_burst += real / burst_time
	_jolt = maxf(0.0, _jolt - real / jolt_time)
	_grown = lerpf(_grown, chain(), 1.0 - exp(-11.0 * real))
	_rage_lit = move_toward(_rage_lit, _full(), real * 3.0)
	if not (TimeManager.is_paused or get_tree().paused):
		_hold = maxf(0.0, _hold - delta)
	if _pop >= 1.0 and _burst >= 1.0 and _jolt <= 0.0 and _hold <= 0.0 and not is_ready_to_blow() and is_equal_approx(_rage_lit, _full()) \
			and absf(_grown - chain()) < 0.004:
		_grown = chain()
		set_process(false)
	_move()
	queue_redraw()


## Grows from its left end and its foot, so it never lies over the name or the HP.
func _move() -> void:
	var by := lerpf(1.0, grows, _grown)
	var off := Vector2.ZERO
	var turn := 0.0
	if not _still:
		var struck := maxf(0.0, 1.0 - _burst)
		by = maxf(by, lerpf(1.0, blow_grows, struck)) * (1.0 + jolt_swell * _jolt * _jolt)
		var hard := 1.0 if struck > 0.0 else chain()
		var swing := _clock * jolt_rate
		off = Vector2(sin(swing), cos(swing * 0.83)) * lerpf(jolt_off.x, jolt_off.y, hard) * _jolt
		turn = sin(swing * 0.91) * deg_to_rad(lerpf(jolt_turn.x, jolt_turn.y, hard)) * _jolt
		if is_ready_to_blow():
			off += Vector2(sin(_clock * 47.0), cos(_clock * 39.0)) * tremble
	var foot := Vector2(0.0, size.y)
	place = Transform2D(turn, Vector2.ONE * by, 0.0, foot + off) * Transform2D(0.0, -foot)


func _paint(mesh: WoodMesh) -> void:
	if _rage_most > 0:
		_draw_rage(mesh)
	else:
		_draw_swings(mesh)


func _draw_swings(mesh: WoodMesh) -> void:
	var foot := size.y * 0.5 + stroke.y * 0.5
	var waits := lerpf(waiting_alpha, 1.0, _hold / _hold_most) if _hold_most > 0.0 and _swings > 0 else 1.0
	var struck := _burst < 1.0
	for i in _last - 1:
		var tall := lerpf(first_high, last_high, float(i) / maxf(_last - 2.0, 1.0))
		var at := Vector2(i * (stroke.x + stroke_gap) + (stroke.x + lean) * 0.5, foot - stroke.y * tall * 0.5)
		var lit := i < _swings and not struck
		var newest := maxf(0.0, 1.0 - _pop) if lit and i == _swings - 1 else 0.0
		var grown := Vector2(1.0, tall) * (1.0 + stroke_jump * newest)
		mesh.fill(_stroke(at, grown, 1.5), Color(edge_color, edge_color.a * (waits if lit else 0.8)))
		mesh.fill(_stroke(at, grown, 0.0), empty_color)
		if lit:
			mesh.shaded(_stroke(at, grown, 0.0), Color(_light.lerp(Color.WHITE, newest), waits), Color(_color.lerp(Color.WHITE, newest), waits))
		if struck:
			var fly := _burst * _burst
			var gone := Transform2D(0.0, Vector2(4.0 + i * 3.0, -26.0) * _burst) * _stroke(at, grown * (1.0 - 0.6 * fly), 0.0)
			mesh.fill(gone, Color(_light.lerp(_color, _burst), 1.0 - fly))
	_draw_point(mesh, Vector2((_last - 1) * (stroke.x + stroke_gap) + point.x + lean * 0.5, size.y * 0.5), is_ready_to_blow(), waits)


func _draw_rage(mesh: WoodMesh) -> void:
	var middle := size.y * 0.5
	var box := Rect2(0.0, middle - 5.0, size.x - point.x * 2.0 + 2.0, 10.0)
	mesh.fill(PlateHpBar._round(box.grow(1.5), 6.0), edge_color)
	mesh.fill(PlateHpBar._round(box, 5.0), Color(empty_color, 0.95))
	if _rage_lit > 0.02:
		var lit := box.grow(-1.0)
		lit.size.x = maxf(lit.size.x * _rage_lit, 6.0)
		mesh.shaded(PlateHpBar._round(lit, 4.0), _light.lerp(Color.WHITE, maxf(0.0, 1.0 - _pop)), _color)
	_draw_point(mesh, Vector2(size.x - point.x, middle), is_ready_to_blow(), 1.0)


## The blade point of the last blow; ready, it glows and breathes, and it bursts into a star as the blow is struck.
func _draw_point(mesh: WoodMesh, at: Vector2, is_ready: bool, alpha: float) -> void:
	var breath := (0.5 + 0.5 * sin(_clock * TAU * ready_beat)) if is_ready and not _calm else 0.6
	if is_ready:
		mesh.halo([_diamond(at, 1.0), _diamond(at, 1.35 + 0.2 * breath), _diamond(at, 1.9 + 0.5 * breath)],
				PackedFloat32Array([0.95, 0.5, 0.0]), Color(_color, alpha))
	if _burst < 1.0:
		var out := 1.0 - _burst
		for k in 10:
			var way := Vector2.from_angle(TAU * k / 10.0 + 0.2)
			var from := at + way * lerpf(8.0, 30.0, _burst)
			mesh.line(from, from + way * 16.0 * out, 4.5 * out + 0.5, Color(_light.lerp(Color.WHITE, out), out))
	var grown := 1.0 + (0.18 * breath if is_ready else 0.0) + 0.6 * maxf(0.0, 1.0 - _burst)
	mesh.fill(_diamond(at, grown + 0.16), Color(edge_color, maxf(edge_color.a, 0.95 if is_ready else 0.0)))
	mesh.fill(_diamond(at, grown), empty_color)
	if is_ready or _burst < 1.0:
		mesh.shaded(_diamond(at, grown * 0.92), _light.lerp(Color.WHITE, breath * 0.6), _color)
	else:
		mesh.fill(_diamond(at, grown * 0.5), Color(_color, 0.55))


func _stroke(at: Vector2, grown: Vector2, out: float) -> PackedVector2Array:
	var half := stroke * 0.5 * grown + Vector2(out, out)
	var off := lean * 0.5 * grown.y
	return PackedVector2Array([at + Vector2(-half.x + off, -half.y), at + Vector2(half.x + off, -half.y), at + Vector2(half.x - off, half.y),
			at + Vector2(-half.x - off, half.y)])


func _diamond(at: Vector2, grown: float) -> PackedVector2Array:
	return PackedVector2Array([at + Vector2(0.0, -point.y) * grown, at + Vector2(point.x, 0.0) * grown, at + Vector2(0.0, point.y) * grown,
			at + Vector2(-point.x, 0.0) * grown])
