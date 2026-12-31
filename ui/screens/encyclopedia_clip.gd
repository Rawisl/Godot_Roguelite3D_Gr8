extends TextureRect
## A short looping clip on an encyclopedia page, played from one sprite sheet like a GIF. The sheets
## and clips.json (frames, columns, fps of each) are made by tools/encyclopedia_clips.py from the
## frames tests/skill_shots.tscn records. It plays while the book is open over Pause too, holds the
## last frame a moment before it starts again, and shows one still frame with reduced motion on.
## Sheets load on a worker thread when the page opens and are let go with the page: the boot
## preload skips the clips folder (web_shader_warmup.tres), so they never sit in memory unread.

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
## Sheet still loading on a worker thread; empty once it is on screen.
var _pending := ""
var _frame := -1
var _reduced_motion := false


## True when a clip of that name exists (its sheet and its row in clips.json).
## On the web the clips come in a pack of their own, fetched the first time a page asks for one; until then there is none.
static func has_clip(clip: String) -> bool:
	if not ScreenManager.level_packs.is_here(LevelPacks.CLIPS):
		# Typed by itself: ScreenManager is a scene, so a list written into the call would arrive untyped and be refused.
		var clips: Array[StringName] = [LevelPacks.CLIPS]
		ScreenManager.level_packs.want(clips)
		return false
	return _info(clip).size() > 0 and ResourceLoader.exists(FOLDER + clip + ".webp")


static func _info(clip: String) -> Dictionary:
	if _manifest.is_empty():
		# Loaded as a JSON resource, so an exported build carries it like any other resource.
		var json := load(FOLDER + "clips.json") as JSON if ResourceLoader.exists(FOLDER + "clips.json") else null
		if json != null and json.data is Dictionary:
			_manifest = json.data
	return _manifest.get(clip, {})


## Shows the clip; false (and nothing shown) when it does not exist. A sheet not in memory yet
## loads on a worker thread and shows once it is there, so opening a page never stalls a frame.
func play(clip: String) -> bool:
	if not has_clip(clip):
		return false
	var path := FOLDER + clip + ".webp"
	_pending = ""
	if ResourceLoader.has_cached(path) or ResourceLoader.load_threaded_request(path, "Texture2D") != OK:
		return _show_sheet(clip, load(path) as Texture2D)
	_pending = clip
	return true


func _show_sheet(clip: String, sheet: Texture2D) -> bool:
	_sheet = sheet
	if _sheet == null:
		return false
	var info := _info(clip)
	_frames = maxi(int(info.get("frames", 1)), 1)
	_columns = clampi(int(info.get("columns", 1)), 1, _frames)
	_fps = maxf(float(info.get("fps", 15.0)), 1.0)
	var rows := ceili(float(_frames) / _columns)
	_frame_size = Vector2(_sheet.get_width() / float(_columns), _sheet.get_height() / float(rows))
	_atlas = AtlasTexture.new()
	_atlas.atlas = _sheet
	texture = _atlas
	_time = 0.0
	_frame = -1
	_reduced_motion = _still()
	_show_frame(int(_frames * STILL_AT) if _reduced_motion else 0)
	return true


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _exit_tree() -> void:
	# A finished worker load is collected so the loader lets go of the sheet with the page.
	var path := FOLDER + _pending + ".webp"
	if not _pending.is_empty() and ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_LOADED:
		ResourceLoader.load_threaded_get(path)
	_pending = ""


func _process(delta: float) -> void:
	if not _pending.is_empty():
		_poll_sheet()
		return
	if _atlas == null or _reduced_motion or not is_visible_in_tree():
		return
	_time = fmod(_time + delta, _frames / _fps + LOOP_HOLD)
	_show_frame(mini(int(_time * _fps), _frames - 1))


func _poll_sheet() -> void:
	var path := FOLDER + _pending + ".webp"
	var status := ResourceLoader.load_threaded_get_status(path)
	if status == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		return
	var clip := _pending
	_pending = ""
	_show_sheet(clip, ResourceLoader.load_threaded_get(path) as Texture2D if status == ResourceLoader.THREAD_LOAD_LOADED else null)


## The atlas region only changes when the frame does: 15 fps clips, and none while the last frame holds.
func _show_frame(index: int) -> void:
	if index == _frame:
		return
	_frame = index
	var cell := Vector2(index % _columns, index / _columns)
	_atlas.region = Rect2(cell * _frame_size, _frame_size)


func _still() -> bool:
	return GameState.get_setting(&"reduced_motion", false)
