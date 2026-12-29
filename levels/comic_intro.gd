extends Control
## A skippable comic shown before a story map: one picture per page, its dialogue fading in word by
## word over a synthesized voice blip. Each map's script fills pages in _init.
## Left click, ui_accept or ui_right shows the whole line, then turns the page; right click or ui_left
## goes back; ui_cancel or the Skip button ends it.

signal finished

const FONT := preload("res://ui/theme/fonts/BeVietnamPro-Bold.ttf")
const GOLD := Color("ffc570")
## The page is laid out at this size and scaled to fit the window.
const PAGE_SIZE := Vector2(1280, 720)
## Where the picture sits on the page; a strip of the same size is cut from each picture.
const ART_RECT := Rect2(0, 42, 1280, 595)
const TEXT_ORIGIN := Vector2(223, 599)
const TEXT_SIZE := 25
const TEXT_WIDTH := 810.0
## Seconds added before the next word after a sentence and after a comma.
const SENTENCE_PAUSE := 0.18
const COMMA_PAUSE := 0.08
## How far the film holes jump between their two frames, the bottom row against the top one.
const FILM_JUMP := 6.0
## Fields of a page, in order.
const ART := 0
const CROP_Y := 1
const SPEAKER := 2
const LINE := 3
## Per speaker: fundamental frequency and relative strengths of the second and third harmonics.
const VOICE_TONES := {
	&"narrator": Vector3(165, 0.12, 0.18),
	&"guard": Vector3(247, 0.52, 0.16),
	&"soldier": Vector3(147, 0.32, 0.42),
	&"fox": Vector3(330, 0.24, 0.26),
	&"scout": Vector3(294, 0.45, 0.08),
	&"hollow_king": Vector3(98, 0.55, 0.44),
	&"mage": Vector3(262, 0.30, 0.20),
	&"mystery": Vector3(82, 0.60, 0.50),
}

@export_range(0.04, 0.4, 0.01) var seconds_per_word := 0.12
@export_range(0.05, 0.5, 0.01) var word_fade_seconds := 0.20
## Seconds each of the two frames of the film holes stays.
@export_range(0.05, 1.0, 0.01) var film_frame_seconds := 0.25

## [picture, top of the strip cut from it, speaker id, locale key of the line] per page.
var pages: Array[Array] = []
var page := 0
var voice := AudioStreamPlayer.new()
var _speech_box := _make_speech_box()
var _tones := {}
var _next_sound := 0
var _word_pattern := RegEx.create_from_string(r"\S+")
var _words: Array[RegExMatch] = []
var _positions := PackedVector2Array()
var _starts := PackedFloat64Array()
var _elapsed := 0.0
var _duration := 0.0
var _film_shift := 0.0
var _film_timer := Timer.new()

@onready var artwork: Node2D = $Artwork


func _ready() -> void:
	_add_skip_button()
	voice.bus = &"SFX"
	add_child(voice)
	artwork.draw.connect(_draw_artwork)
	resized.connect(artwork.queue_redraw)
	_start_film()
	_start_page()


## Not in _process: processing means the line is still fading in.
func _start_film() -> void:
	add_child(_film_timer)
	_film_timer.timeout.connect(_step_film)
	if not GameState.get_setting(&"reduced_motion", false):
		_film_timer.start(film_frame_seconds)


func _step_film() -> void:
	_film_shift = FILM_JUMP - _film_shift
	queue_redraw()


func _add_skip_button() -> void:
	var skip := Button.new()
	skip.name = "Skip"
	skip.text = tr(&"reward.skip") + "  »"
	skip.add_theme_font_override("font", FONT)
	skip.add_theme_font_size_override("font_size", 20)
	skip.focus_mode = Control.FOCUS_NONE
	add_child(skip)
	skip.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	skip.offset_left = -162
	skip.offset_right = -24
	skip.offset_top = 14
	skip.offset_bottom = 62
	skip.pressed.connect(_finish)


## A short blip in the speaker's pitch, made once per speaker.
func _make_tone(tone: Vector3) -> AudioStreamWAV:
	var clip := AudioStreamWAV.new()
	clip.format = AudioStreamWAV.FORMAT_8_BITS
	clip.mix_rate = 16000
	var samples := PackedByteArray()
	samples.resize(roundi(clip.mix_rate * 0.082))
	for i in samples.size():
		var t := float(i) / clip.mix_rate
		var phase := TAU * tone.x * t
		var wave := sin(phase) + tone.y * sin(2 * phase) + tone.z * sin(3 * phase)
		var envelope := smoothstep(0.0, 0.004, t) * (1.0 - smoothstep(0.012, 0.082, t))
		samples[i] = roundi(38.0 * tanh(wave * 1.6) * envelope) & 255
	clip.data = samples
	return clip


func _start_page() -> void:
	voice.stop()
	var speaker: StringName = pages[page][SPEAKER]
	if not _tones.has(speaker):
		_tones[speaker] = _make_tone(VOICE_TONES[speaker])
	voice.stream = _tones[speaker]
	_next_sound = 0
	artwork.queue_redraw()
	_lay_out_line(tr(pages[page][LINE]))
	_elapsed = 0.0
	_duration = 0.0 if _starts.is_empty() else _starts[-1] + word_fade_seconds
	set_process(_duration > 0.0)
	queue_redraw()


## Places every word of the line, wrapped to TEXT_WIDTH, and sets when each one starts to show.
func _lay_out_line(line: String) -> void:
	_words = _word_pattern.search_all(line)
	_positions.clear()
	_starts.clear()
	var start := 0.0
	var cursor := Vector2.ZERO
	var space := FONT.get_string_size(" ", HORIZONTAL_ALIGNMENT_LEFT, -1, TEXT_SIZE).x
	for word in _words:
		var text := word.get_string()
		var width := FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, TEXT_SIZE).x
		var new_line := word.get_start() > 0 and line[word.get_start() - 1] == "\n"
		if new_line or cursor.x + width > TEXT_WIDTH:
			cursor.x = 0
			cursor.y += FONT.get_height(TEXT_SIZE)
		_positions.append(cursor)
		_starts.append(start)
		cursor.x += width + space
		start += seconds_per_word
		if text.right(1) in [".", "!", "?", "…"]:
			start += SENTENCE_PAUSE
		elif text.ends_with(","):
			start += COMMA_PAUSE


func _process(delta: float) -> void:
	_elapsed += delta
	if _next_sound < _starts.size() and _elapsed >= _starts[_next_sound]:
		_next_sound = _starts.bsearch(_elapsed, false)
		if _elapsed < _duration:
			voice.play()
	if _elapsed >= _duration:
		set_process(false)
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT:
			_turn(1)
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			_turn(-1)
	elif event is InputEventScreenTouch and event.pressed and not ProjectSettings.get_setting("input_devices/pointing/emulate_mouse_from_touch"):
		accept_event()
		_turn(1)


func _input(event: InputEvent) -> void:
	# A dialog opened over the comic keeps the keys. The pointer goes on to _gui_input and the Skip button.
	if ScreenManager.has_dialog() or event is InputEventMouse or event is InputEventScreenTouch \
			or event is InputEventScreenDrag or event is InputEventGesture:
		return
	# The run is ready behind the comic: no key may reach it.
	get_viewport().set_input_as_handled()
	if not event.is_pressed() or event.is_echo():
		return
	if event.is_action_pressed("ui_cancel"):
		_finish()
	elif event.is_action_pressed("ui_accept") or event.is_action_pressed("ui_right"):
		_turn(1)
	elif event.is_action_pressed("ui_left"):
		_turn(-1)


func _finish() -> void:
	if not visible:
		return
	voice.stop()
	set_process(false)
	set_process_input(false)
	_film_timer.stop()
	hide()
	finished.emit()


## Processing means the line is still fading in: a step forward then only shows the rest of it.
func _turn(step: int) -> void:
	if step > 0 and is_processing():
		voice.stop()
		set_process(false)
		_elapsed = _duration
		queue_redraw()
		return
	if step < 0 and page == 0:
		return
	if page + step == pages.size():
		_finish()
		return
	page += step
	_start_page()


## Draws on canvas in page coordinates, the page scaled and centred in the window.
func _fit_page(canvas: CanvasItem) -> void:
	var zoom := minf(size.x / PAGE_SIZE.x, size.y / PAGE_SIZE.y)
	canvas.draw_set_transform((size - PAGE_SIZE * zoom) / 2, 0, Vector2.ONE * zoom)


func _draw_artwork() -> void:
	_fit_page(artwork)
	var crop := Rect2(Vector2(0, pages[page][CROP_Y]), ART_RECT.size)
	artwork.draw_texture_rect_region(pages[page][ART], ART_RECT, crop)


func _draw() -> void:
	_fit_page(self)
	_draw_film_holes()
	_draw_speech_box()
	_draw_dialogue()
	_draw_page_marks()


func _draw_film_holes() -> void:
	for x in range(5, int(PAGE_SIZE.x), 32):
		draw_rect(Rect2(x + _film_shift, 12, 19, 11), Color("242b32"))
		draw_rect(Rect2(x - _film_shift, 696, 19, 11), Color("242b32"))


## Shared by the speech box and the speaker's name plate.
func _make_speech_box() -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = Color("091019f5")
	box.border_color = Color("b48c59")
	box.set_border_width_all(2)
	box.set_corner_radius_all(16)
	box.shadow_size = 8
	return box


func _draw_speech_box() -> void:
	draw_style_box(_speech_box, Rect2(176, 536, 928, 137))
	draw_style_box(_speech_box, Rect2(520, 513, 240, 44))
	var speaker := tr("comic.speaker.%s" % pages[page][SPEAKER])
	draw_string(FONT, Vector2(520, 543), speaker, HORIZONTAL_ALIGNMENT_CENTER, 240, 21, GOLD)


func _draw_dialogue() -> void:
	for i in _words.size():
		if _elapsed < _starts[i]:
			break
		var opacity := smoothstep(0.0, word_fade_seconds, _elapsed - _starts[i])
		draw_string(FONT, TEXT_ORIGIN + _positions[i], _words[i].get_string(),
				HORIZONTAL_ALIGNMENT_LEFT, -1, TEXT_SIZE, Color(1, 1, 1, opacity))


## One dot per page, and the chevrons once the line is fully shown.
func _draw_page_marks() -> void:
	var first_dot := PAGE_SIZE.x * 0.5 - 8 * (pages.size() - 1)
	for i in pages.size():
		draw_circle(Vector2(first_dot + 16 * i, 655), 3.5, GOLD if i == page else Color("555862"))
	if is_processing():
		return
	for x in [1050, 1062]:
		draw_polyline(PackedVector2Array([Vector2(x, 628), Vector2(x + 8, 637), Vector2(x, 646)]), GOLD, 4, true)
