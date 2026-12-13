class_name IntroFilmWaking
extends CanvasLayer
## The end of the intro film: the player opens the eyes inside the first run. It lives under the root,
## so it stays black from the last picture of the film until the run stands, then opens twice a
## little and the third time for good, each time sharper. The run waits meanwhile.

signal finished

## When the lids move, in seconds after the run is there: [opens from, open at, closes from, shut at, how far].
const BLINKS: Array[Array] = [[0.2, 1.5, 1.8, 3.0, 0.22], [3.5, 5.0, 5.5, 7.0, 0.46]]
const OPEN_FROM := 7.6
const OPEN_AT := 11.4
const SHARP_AT := 12.2
## What a skipped film leaves: straight to the last opening, faster.
const SHORT_FROM := 7.2
## Over the HUD, under the pause menu and the screen fades.
const LAYER := 40

const MATERIAL := preload("res://art/materials/intro_film_eyes.tres")

var time := 0.0
var _waiting := true
var _cover: ColorRect


static func create(skipped: bool) -> IntroFilmWaking:
	var waking := IntroFilmWaking.new()
	waking.time = SHORT_FROM if skipped else 0.0
	return waking


func _ready() -> void:
	layer = LAYER
	process_mode = Node.PROCESS_MODE_ALWAYS
	_cover = ColorRect.new()
	_cover.material = MATERIAL
	_cover.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_cover)
	_show()


func _process(delta: float) -> void:
	if _waiting:
		# The run is there once it is the screen and the change has faded in.
		if GameState.current != GameState.AppState.RUN:
			return
		TimeManager.request_pause(TimeManager.REASON_INTRO_FILM)
		_waiting = ScreenManager.is_fading()
		return
	if TimeManager.has_pause_reason(TimeManager.REASON_USER):
		return
	if GameState.current != GameState.AppState.RUN:
		_end()
		return
	var before := time
	time += delta
	for start: float in [BLINKS[0][0], BLINKS[1][0], OPEN_FROM]:
		if before < start and time >= start:
			EventBus.sfx_requested.emit(&"film_heartbeat", Vector3.ZERO, -1)
	_show()
	if time >= SHARP_AT:
		_end()


func _exit_tree() -> void:
	TimeManager.release_pause(TimeManager.REASON_INTRO_FILM)


## How far the lids are apart, 0 to 1.
static func opening(moment: float) -> float:
	for blink in BLINKS:
		if moment < float(blink[3]):
			return float(blink[4]) * smoothstep(blink[0], blink[1], moment) * (1.0 - smoothstep(blink[2], blink[3], moment))
	return smoothstep(OPEN_FROM, OPEN_AT, moment)


## How blurred the world is, 1 worst.
static func blur(moment: float) -> float:
	if moment < float(BLINKS[0][3]):
		return 1.0 - 0.2 * smoothstep(0.2, 1.8, moment)
	if moment < float(BLINKS[1][3]):
		return 0.73 - 0.26 * smoothstep(3.5, 5.5, moment)
	return 0.43 * (1.0 - smoothstep(7.8, SHARP_AT, moment))


func _show() -> void:
	MATERIAL.set_shader_parameter(&"opening", opening(time))
	MATERIAL.set_shader_parameter(&"blur", blur(time))
	MATERIAL.set_shader_parameter(&"light", 0.75 + 0.25 * smoothstep(7.0, 11.0, time))


func _end() -> void:
	finished.emit()
	queue_free()
