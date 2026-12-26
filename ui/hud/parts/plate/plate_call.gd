class_name PlateCall
extends PlatePart
## A ring beside the commander's name for what the last blow of a sword called up. While it is out the ring runs down
## with its time, the seconds left stand at its foot and how many there are at its shoulder, and it blinks over the
## last of them; after that, for a call that has to rest, the picture is dark behind the seconds to go and the ring
## fills again. Ready, it lights up once and goes.

## The call it shows: DRAGON or ALLIES (EventBus.sword_call_changed).
@export var call_id: StringName
@export var picture: Texture2D
@export_group("Colours")
@export var out_color := Color("#b98cff")
@export var warn_color := Color("#ff5a4d")
@export var rest_color := Color("#8d93a3")
@export var back_color := Color("#12131a", 0.92)
@export var track_color := Color("#f4f1ea", 0.28)
@export var rest_tint := Color(0.45, 0.45, 0.52, 1.0)
@export_group("")
@export var ring_width := 3.5
## Seconds before its end from which it blinks, and blinks a second.
@export var warn_time := 3.0
@export var warn_rate := 2.4
@export var ready_time := 0.9
@export var pop_time := 0.25

var phase: StringName = &"GONE"
var seconds := 0.0

var _total := 0.0
var _count := 0
var _drawn := -1.0
var _pop := 1.0
var _ready_left := 0.0
var _clock := 0.0
var _calm := false

@onready var _face: TextureRect = $Face
@onready var _number: Label = $Number
@onready var _many: Label = $Count


func _ready() -> void:
	_calm = GameState.get_setting(&"reduce_flash", false) == true
	_face.texture = picture
	visible = false
	set_process(false)
	EventBus.sword_call_changed.connect(_on_call_changed)
	EventBus.run_started.connect(clear)


func clear() -> void:
	phase = &"GONE"
	visible = false
	set_process(false)


func _on_call_changed(call: StringName, new_phase: StringName, new_seconds: float, total: float, count: int) -> void:
	if call != call_id:
		return
	var was := phase
	phase = new_phase
	seconds = new_seconds
	_total = total
	if phase != was or count > _count:
		_pop = 0.0
	_count = count
	if phase == &"GONE":
		# One that rested is ready again: say so once.
		_ready_left = ready_time if was == &"REST" else 0.0
	visible = phase != &"GONE" or _ready_left > 0.0
	set_process(visible)
	_show()


func _process(delta: float) -> void:
	var real := delta / maxf(Engine.time_scale, 0.001)
	_clock += real
	_pop = minf(1.0, _pop + real / pop_time)
	if not (TimeManager.is_paused or get_tree().paused):
		seconds = maxf(0.0, seconds - delta)
	if phase == &"GONE":
		_ready_left -= real
		if _ready_left <= 0.0:
			clear()
			return
	_show()


func _is_warning() -> bool:
	return phase == &"OUT" and seconds < warn_time


func _show() -> void:
	pivot_offset = size * 0.5
	var out := 1.0 - _pop
	scale = Vector2.ONE * (1.0 + 0.35 * out)
	modulate.a = clampf(_ready_left / ready_time * 2.0, 0.0, 1.0) if phase == &"GONE" else 1.0
	_face.modulate = rest_tint if phase == &"REST" else Color.WHITE
	_number.text = str(ceili(seconds)) if phase != &"GONE" else ""
	_number.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM if phase == &"OUT" else VERTICAL_ALIGNMENT_CENTER
	_number.offset_bottom = 5.0 if phase == &"OUT" else 0.0
	_many.text = "×%d" % _count if phase == &"OUT" and _count > 1 else ""
	var share := _share()
	if _is_warning() or phase == &"GONE" or absf(share - _drawn) > 0.008 or _pop < 1.0:
		_drawn = share
		queue_redraw()


func _share() -> float:
	if phase == &"GONE" or _total <= 0.0:
		return 1.0
	var left := clampf(seconds / _total, 0.0, 1.0)
	return left if phase == &"OUT" else 1.0 - left


func _paint(mesh: WoodMesh) -> void:
	var middle := size * 0.5
	var radius := minf(size.x, size.y) * 0.5
	var color := rest_color if phase == &"REST" else out_color
	if _is_warning():
		color = warn_color if _calm or sin(_clock * TAU * warn_rate) > 0.0 else out_color.lerp(Color.WHITE, 0.4)
	if phase == &"GONE":
		var glow := _ready_left / ready_time
		mesh.halo([_disc(middle, radius), _disc(middle, radius * (1.9 - 0.7 * glow))], PackedFloat32Array([0.8, 0.0]), out_color)
	mesh.fill(_disc(middle, radius), Color(back_color, 1.0))
	_arc(mesh, middle, radius - ring_width * 0.5 - 0.5, 1.0, track_color)
	_arc(mesh, middle, radius - ring_width * 0.5 - 0.5, _share(), color)


func _disc(at: Vector2, radius: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	for k in 28:
		points.append(at + Vector2.from_angle(TAU * k / 28.0) * radius)
	return points


## Clockwise from the top.
func _arc(mesh: WoodMesh, at: Vector2, radius: float, share: float, color: Color) -> void:
	var count := ceili(36.0 * share)
	var half := ring_width * 0.5
	for k in count:
		var a := Vector2.from_angle(-PI * 0.5 + TAU * share * k / count)
		var b := Vector2.from_angle(-PI * 0.5 + TAU * share * (k + 1.0) / count)
		mesh.fill(PackedVector2Array([at + a * (radius + half), at + b * (radius + half), at + b * (radius - half), at + a * (radius - half)]), color)
