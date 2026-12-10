extends TextureRect
## A short looping clip on an encyclopedia page, played from one sprite sheet like a GIF. The sheets
## and clips.json (frames, columns, fps of each) are made by tools/encyclopedia_clips.py from the
## frames tests/skill_shots.tscn records. It plays while the book is open over Pause too, holds the
## last frame a moment before it starts again, and shows one still frame with reduced motion on.

const FOLDER := "res://contents/assets/encyclopedia/clips/"
## Seconds the last frame stays before the clip starts again.
const LOOP_HOLD := 0.7
## Share of the clip where the still frame for reduced motion sits.
const STILL_AT := 0.45

static var _manifest: Dictionary = {}

var _sheet: Texture2D
var _atlas: AtlasTexture
var _frames := 1
var _columns := 1
var _fps := 15.0
var _frame_size := Vector2.ZERO
var _time := 0.0


## True when a clip of that name exists (its sheet and its row in clips.json).
static func has_clip(clip: String) -> bool:
	return _info(clip).size() > 0 and ResourceLoader.exists(FOLDER + clip + ".webp")


static func _info(clip: String) -> Dictionary:
	if _manifest.is_empty():
		# Loaded as a JSON resource, so an exported build carries it like any other resource.
		var json := load(FOLDER + "clips.json") as JSON if ResourceLoader.exists(FOLDER + "clips.json") else null
		if json != null and json.data is Dictionary:
			_manifest = json.data
	return _manifest.get(clip, {})


## Shows the clip; false (and nothing shown) when it does not exist.
func play(clip: String) -> bool:
	var info := _info(clip)
	_sheet = load(FOLDER + clip + ".webp") as Texture2D if has_clip(clip) else null
	if _sheet == null:
		return false
	_frames = maxi(int(info.get("frames", 1)), 1)
	_columns = clampi(int(info.get("columns", 1)), 1, _frames)
	_fps = maxf(float(info.get("fps", 15.0)), 1.0)
	var rows := ceili(float(_frames) / _columns)
	_frame_size = Vector2(_sheet.get_width() / float(_columns), _sheet.get_height() / float(rows))
	_atlas = AtlasTexture.new()
	_atlas.atlas = _sheet
	texture = _atlas
	_time = 0.0
	_show_frame(int(_frames * STILL_AT) if _still() else 0)
	return true


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	if _atlas == null or _still() or not is_visible_in_tree():
		return
	_time = fmod(_time + delta, _frames / _fps + LOOP_HOLD)
	_show_frame(mini(int(_time * _fps), _frames - 1))


func _show_frame(index: int) -> void:
	var cell := Vector2(index % _columns, index / _columns)
	_atlas.region = Rect2(cell * _frame_size, _frame_size)


func _still() -> bool:
	return GameState.get_setting(&"reduced_motion", false)
