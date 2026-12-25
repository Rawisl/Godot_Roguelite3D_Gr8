class_name PlateLevel
extends PlatePart
## The commander's level at the left end of the HP: a gold diamond, as on the standard of the run's results
## (run_board.gd), with the number on its dark middle. Its rim fills with the XP of the level, clockwise from the top.
## On a level up the rim runs full, the whole thing shakes, and the number jumps up big before it settles. Runs on real
## time.

@export_group("Colours")
## Gold of the XP, a little lighter than in the panel at the top left, as it is smaller.
@export var xp_color := Color("#ffc83d")
@export var light_color := Color("#fff3c4")
## The rim where the XP has not come yet, and the lines along it.
@export var track_color := Color("#6e4a14")
@export var rim_color := Color("#e2b56a")
@export var ink_color := Color("#12111a")
@export var edge_color := Color("#140b0d", 0.95)
@export_group("Shape")
## Half its width, how much of that its dark middle takes, and the width of the line along both.
@export var half := 27.0
@export var ink_share := 0.69
@export var line_width := 2.0
@export var number_size := 20
## Size of the word that stands there at the level cap.
@export var cap_size := 13
@export_group("Level up")
@export var fill_time := 0.3
@export var shake_time := 0.75
## Degrees it shakes, and how fast.
@export var shake_turn := 15.0
@export var shake_rate := 38.0
@export var swell := 1.18
## How big the number gets, and the seconds it stays so and takes to settle.
@export var number_grows := 2.6
@export var number_stays := 0.35
@export var number_settles := 0.35
@export var ring_out := 26.0
@export_group("")
## Share of the way to a new value the rim goes in a second.
@export var follow_rate := 7.0

const CORNERS: Array[Vector2] = [Vector2.UP, Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT]
## How light each side of the rim is, from the top clockwise, as if lit from the upper left.
const SIDES: Array[float] = [0.12, -0.14, -0.05, 0.3]

var level := 0

var _share := 0.0
var _filled := 0.0
var _capped := false
## Seconds since the level up, INF without one.
var _since := INF
var _still := false
var _calm := false

@onready var _number: Label = $Number


func _ready() -> void:
	pivot_offset = size * 0.5
	_number.pivot_offset = _number.size * 0.5
	_read_settings()
	EventBus.settings_changed.connect(_read_settings.unbind(3))
	EventBus.xp_changed.connect(_on_xp_changed)
	EventBus.level_up.connect(_on_level_up)
	EventBus.run_started.connect(reset)
	reset()


func _read_settings() -> void:
	_still = GameState.get_setting(&"reduced_motion", false) == true
	_calm = GameState.get_setting(&"reduce_flash", false) == true


func reset() -> void:
	level = 0
	_share = 0.0
	_filled = 0.0
	_capped = false
	_since = INF
	_settle()


## Share of the rim that is filled now.
func filled() -> float:
	return _filled


func is_celebrating() -> bool:
	return _since < _length()


func _on_xp_changed(xp: float, new_level: int, to_next: float, _pending: int) -> void:
	level = new_level
	_capped = level > 0 and to_next <= 0.0
	_share = 1.0 if _capped else clampf(xp / to_next, 0.0, 1.0) if to_next > 0.0 else 0.0
	_show_level()
	set_process(true)


func _on_level_up(new_level: int, _pending: int) -> void:
	level = new_level
	_since = 0.0
	_show_level()
	set_process(true)


func _show_level() -> void:
	_number.text = tr(&"hud.xp.max") if _capped else str(level)
	var written := cap_size if _capped else number_size
	if _number.get_theme_font_size(&"font_size") != written:
		_number.add_theme_font_size_override(&"font_size", written)


func _length() -> float:
	return maxf(shake_time, number_stays + number_settles)


func _process(delta: float) -> void:
	var real := delta / maxf(Engine.time_scale, 0.001)
	if _since < fill_time and not _capped:
		# The level gained runs the rim to its end first; what is left over comes from the start again.
		_filled = move_toward(_filled, 1.0, real / fill_time)
		if _since + real >= fill_time:
			_filled = 0.0
	else:
		_filled = lerpf(_filled, _share, 1.0 - exp(-follow_rate * real))
	_since += real
	if not is_celebrating():
		_since = INF
		if absf(_filled - _share) < 0.002:
			_filled = _share
			_settle()
			return
	_move()
	queue_redraw()


func _settle() -> void:
	set_process(false)
	_show_level()
	_move()
	queue_redraw()


func _move() -> void:
	var left := clampf(1.0 - _since / shake_time, 0.0, 1.0)
	var amount := 0.0 if _still else left * left
	rotation_degrees = sin(_since * shake_rate) * shake_turn * amount if amount > 0.0 else 0.0
	scale = Vector2.ONE * lerpf(1.0, swell, amount)
	var grown := 1.0
	if _since < number_stays + number_settles and not _still:
		var in_time := ease(clampf(_since / 0.12, 0.0, 1.0), 0.4)
		var out_time := smoothstep(number_stays, number_stays + number_settles, _since)
		grown = lerpf(1.0, number_grows, in_time * (1.0 - out_time))
	_number.scale = Vector2.ONE * grown
	# Upright however the rest turns.
	_number.rotation = -rotation
	_number.modulate = Color.WHITE.lerp(light_color, clampf(grown - 1.0, 0.0, 1.0))


func _paint(mesh: WoodMesh) -> void:
	var middle := size * 0.5
	var up := clampf(1.0 - _since / shake_time, 0.0, 1.0)
	if up > 0.0:
		_draw_burst(mesh, middle, up)
	var white := 0.0 if _calm else up * up
	var ink := half * ink_share
	mesh.fill(_gem(middle, half + 2.5), edge_color)
	mesh.fill(_gem(middle, half), rim_color.lerp(light_color, up))
	_draw_rim(mesh, middle, half - line_width, ink, 1.0, track_color, 0.0)
	_draw_rim(mesh, middle, half - line_width, ink, _filled, xp_color, white)
	mesh.fill(_gem(middle, ink), rim_color.lerp(light_color, up))
	mesh.fill(_gem(middle, ink - line_width), ink_color)


## The rim between two diamonds, a share of the way round from the top.
func _draw_rim(mesh: WoodMesh, at: Vector2, outer: float, inner: float, share: float, color: Color, white: float) -> void:
	for side in 4:
		var end := clampf(share * 4.0 - side, 0.0, 1.0)
		if end <= 0.0:
			return
		var from := CORNERS[side]
		var to := from.lerp(CORNERS[(side + 1) % 4], end)
		var shade := color.lightened(SIDES[side]) if SIDES[side] > 0.0 else color.darkened(-SIDES[side])
		shade = shade.lerp(Color.WHITE, white)
		mesh.band_piece(at + from * outer, at + to * outer, at + to * inner, at + from * inner, shade, shade)


## A diamond of light that runs out, with short rays at its sides.
func _draw_burst(mesh: WoodMesh, at: Vector2, up: float) -> void:
	var out := 1.0 - up
	var glow := half + 8.0 + ring_out * 0.6 * out
	mesh.halo([_gem(at, half), _gem(at, glow), _gem(at, glow + 14.0)], PackedFloat32Array([0.85 * up, 0.4 * up, 0.0]), xp_color)
	if _still:
		return
	for k in 12:
		var way := Vector2.from_angle(TAU * (k + 0.5) / 12.0)
		var from := at + way * (half * 0.85 + ring_out * ease(out, 0.4))
		mesh.line(from, from + way * 13.0 * up, 4.0 * up + 0.5, Color(light_color, up))


static func _gem(at: Vector2, radius: float) -> PackedVector2Array:
	return PackedVector2Array([at + Vector2.UP * radius, at + Vector2.RIGHT * radius, at + Vector2.DOWN * radius, at + Vector2.LEFT * radius])
