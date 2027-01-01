class_name ArenaLoadingCard
extends Control

## Each illustration is loaded when its card shows and let go when the card hides: five full-screen
## prints held at once took about 18 MB of a phone browser's memory for the whole run.
const ENTRIES := [
	{
		"key": "fallen",
		"art": "res://ui/screens/arena_loading/fallen.png",
		"ink": Color("#332623"),
		"light": Color("#ead1a4"),
	},
	{
		"key": "bulwark",
		"art": "res://ui/screens/arena_loading/bulwark.png",
		"ink": Color("#1f2a38"),
		"light": Color("#d1d9d1"),
	},
	{
		"key": "bomb_squad",
		"art": "res://ui/screens/arena_loading/bomb_squad.png",
		"ink": Color("#3a1625"),
		"light": Color("#f2b375"),
	},
	{
		"key": "sword_training",
		"art": "res://ui/screens/arena_loading/sword_training.png",
		"ink": Color("#351c29"),
		"light": Color("#f3c695"),
	},
	{
		"key": "surrounded",
		"art": "res://ui/screens/arena_loading/surrounded.png",
		"ink": Color("#382418"),
		"light": Color("#edc283"),
		# Leave room above and below the fox so the whole ring fits in the print.
		"width": 0.55,
	},
]

## The print and the sheet under it rock between two frames, a comic boil that says the game is
## still working: each frame tilts them a little and nudges the sheet, swapped every boil_time.
const BOIL_TIME := 0.22
## Tilt of the print and of the sheet in each frame, in degrees, and the sheet's nudge in pixels.
const PANEL_TILT := [-0.5, 0.45]
const BACKING_TILT := [1.6, 1.1]
const BACKING_NUDGE := [Vector2(14, 12), Vector2(10, 16)]

@onready var _panel: Control = %Panel
@onready var _backing: ColorRect = %Backing
@onready var _art: TextureRect = %Art
@onready var _title: Label = %Title
@onready var _fact: Label = %Fact
@onready var _stamp: Control = %Stamp
## How far the download and the warm-up behind the card are.
@onready var progress: LoadProgress = %LoadProgress

var _entry_index := -1
var _boil_time := 0.0
var _boil_frame := -1


func _ready() -> void:
	_stamp.draw.connect(_draw_stamp)
	_stamp.resized.connect(_stamp.queue_redraw)
	visibility_changed.connect(func() -> void:
		set_process(is_visible_in_tree())
		if not visible:
			_art.texture = null)
	set_process(is_visible_in_tree())


func _process(delta: float) -> void:
	_boil_time += delta
	var frame := int(_boil_time / BOIL_TIME) % 2
	if frame != _boil_frame:
		_set_boil_frame(frame)


## Which of the two boil frames shows now, 0 or 1; -1 before the first. For tests.
func get_boil_frame() -> int:
	return _boil_frame


func _set_boil_frame(frame: int) -> void:
	_boil_frame = frame
	_panel.pivot_offset = _panel.size * 0.5
	_panel.rotation_degrees = PANEL_TILT[frame]
	_backing.pivot_offset = _backing.size * 0.5
	_backing.rotation_degrees = BACKING_TILT[frame]
	_backing.anchor_left = _panel.anchor_left
	_backing.anchor_right = _panel.anchor_right
	_backing.offset_left = BACKING_NUDGE[frame].x
	_backing.offset_right = BACKING_NUDGE[frame].x
	_backing.offset_top = BACKING_NUDGE[frame].y
	_backing.offset_bottom = BACKING_NUDGE[frame].y


func show_random_entry() -> void:
	# Choose one entry and keep its illustration and seal together.
	_entry_index = (randi() % ENTRIES.size()) if _entry_index < 0 else (_entry_index + 1) % ENTRIES.size()
	var entry: Dictionary = ENTRIES[_entry_index]
	var width: float = entry.get("width", 0.9)
	_panel.anchor_left = (1.0 - width) * 0.5
	_panel.anchor_right = (1.0 + width) * 0.5
	_art.texture = load(entry["art"]) as Texture2D
	var print_material := _art.material as ShaderMaterial
	print_material.set_shader_parameter("ink", entry["ink"])
	print_material.set_shader_parameter("highlight", entry["light"])
	var key: String = entry["key"]
	_backing.color = Color(entry["ink"], 0.6)
	_set_boil_frame(0)
	_title.text = tr("loading.%s.title" % key)
	_fact.text = tr("loading.%s.fact" % key)
	_stamp.queue_redraw()
	modulate.a = 1.0
	show()


func _draw_stamp() -> void:
	var scale_factor := minf(_stamp.size.x, _stamp.size.y) / 122.0
	_stamp.draw_set_transform(_stamp.size * 0.5, -0.18, Vector2.ONE * scale_factor)
	var ink := Color("#894b38")
	_stamp.draw_arc(Vector2.ZERO, 52.0, 0.0, TAU, 64, ink, 3.0, true)
	_stamp.draw_arc(Vector2.ZERO, 44.0, 0.0, TAU, 64, ink, 1.0, true)
	match ENTRIES[_entry_index]["key"]:
		"fallen":
			_stamp.draw_polyline([Vector2(-24, 23), Vector2(-18, 18), Vector2(-18, -10),
				Vector2(-11, -20), Vector2(0, -24), Vector2(11, -20), Vector2(18, -10),
				Vector2(18, 18), Vector2(24, 23), Vector2(-24, 23)], ink, 3.6, true)
			_stamp.draw_line(Vector2(0, -13), Vector2(0, 11), ink, 3.6, true)
			_stamp.draw_line(Vector2(-8, -5), Vector2(8, -5), ink, 3.6, true)
		"bulwark":
			_stamp.draw_polyline([Vector2(0, -29), Vector2(25, -19), Vector2(21, 8),
				Vector2(0, 29), Vector2(-21, 8), Vector2(-25, -19), Vector2(0, -29)], ink, 3.6, true)
			_stamp.draw_polyline([Vector2(4, -19), Vector2(-6, -4), Vector2(6, 2),
				Vector2(-2, 20)], ink, 3.6, true)
		"bomb_squad":
			_stamp.draw_arc(Vector2(-5, 5), 20.0, 0.0, TAU, 36, ink, 3.6, true)
			_stamp.draw_polyline([Vector2(7, -11), Vector2(14, -22),
				Vector2(22, -22)], ink, 3.6, true)
			_stamp.draw_line(Vector2(22, -32), Vector2(22, -26), ink, 3.0, true)
			_stamp.draw_line(Vector2(28, -24), Vector2(33, -26), ink, 3.0, true)
		"sword_training":
			_stamp.draw_polyline([Vector2(-6, 12), Vector2(-5, -20), Vector2(0, -30),
				Vector2(5, -20), Vector2(6, 12)], ink, 3.6, true)
			_stamp.draw_line(Vector2(-15, 12), Vector2(15, 12), ink, 3.6, true)
			_stamp.draw_line(Vector2(0, 12), Vector2(0, 28), ink, 3.6, true)
		"surrounded":
			_stamp.draw_line(Vector2(-16, 26), Vector2(-16, -24), ink, 3.6, true)
			_stamp.draw_polyline([Vector2(-16, -24), Vector2(-4, -28), Vector2(9, -23),
				Vector2(23, -26), Vector2(23, -3), Vector2(9, 0), Vector2(-4, -5),
				Vector2(-16, -1)], ink, 3.6, true)
