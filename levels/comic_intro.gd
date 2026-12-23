extends Control

signal finished

const FONT := preload("res://ui/theme/fonts/BeVietnamPro-Bold.ttf")
const GOLD := Color("ffc570")
@export_range(0.04, 0.4, 0.01) var seconds_per_word := 0.12
@export_range(0.05, 0.5, 0.01) var word_fade_seconds := 0.20

const TEXT_SIZE := 25
const TEXT_WIDTH := 810.0
# Fundamental frequency and relative strengths of the second and third harmonics.
const VOICE_TONES := {
    "Lời dẫn": Vector3(165, 0.12, 0.18),
    "Lính gác": Vector3(247, 0.52, 0.16),
    "Người lính": Vector3(147, 0.32, 0.42),
    "Chỉ huy Cáo": Vector3(330, 0.24, 0.26),
    "Lính trinh sát": Vector3(294, 0.45, 0.08),
    "Vua Rỗng": Vector3(98, 0.55, 0.44),
}
var voice := AudioStreamPlayer.new()
var _tones := {}
var _next_sound := 0
var pages: Array
var crop_offsets: Array[int]
var page := 0
var _word_pattern := RegEx.create_from_string(r"\S+")
var _words: Array[RegExMatch]
var _positions := PackedVector2Array()
var _starts := PackedFloat64Array()
var _elapsed := 0.0
var _duration := 0.0
@onready var artwork: Node2D = $Artwork


func _ready() -> void:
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
    voice.bus = &"SFX"
    add_child(voice)
    artwork.draw.connect(_draw_artwork)
    resized.connect(artwork.queue_redraw)
    _start_page()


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
    var speaker: String = pages[page][1]
    if not _tones.has(speaker):
        _tones[speaker] = _make_tone(VOICE_TONES.get(speaker, VOICE_TONES["Lời dẫn"]))
    voice.stream = _tones[speaker]
    _next_sound = 0
    artwork.queue_redraw()
    var line: String = pages[page][2]
    _words = _word_pattern.search_all(line)
    _positions.clear()
    _starts.clear()
    _elapsed = 0.0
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
            start += 0.18
        elif text.ends_with(","):
            start += 0.08
    _duration = 0.0 if _starts.is_empty() else _starts[-1] + word_fade_seconds
    set_process(_duration > 0.0)
    queue_redraw()


func _process(delta: float) -> void:
    _elapsed += delta
    if _next_sound < _starts.size() and _elapsed >= _starts[_next_sound]:
        _next_sound = _starts.bsearch(_elapsed, false)
        if _elapsed < _duration:
            voice.play()
    if _elapsed >= _duration:
        set_process(false)
    queue_redraw()


func _draw_dialogue() -> void:
    for i in _words.size():
        if _elapsed < _starts[i]:
            break
        var opacity := smoothstep(0.0, word_fade_seconds, _elapsed - _starts[i])
        draw_string(FONT, Vector2(223, 599) + _positions[i], _words[i].get_string(),
            HORIZONTAL_ALIGNMENT_LEFT, -1, TEXT_SIZE, Color(1, 1, 1, opacity))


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
    if not event.is_pressed() or event.is_echo():
        return
    if event.is_action_pressed("ui_cancel"):
        get_viewport().set_input_as_handled()
        _finish()
    elif event.is_action_pressed("ui_accept") or event.is_action_pressed("ui_right"):
        get_viewport().set_input_as_handled()
        _turn(1)
    elif event.is_action_pressed("ui_left"):
        get_viewport().set_input_as_handled()
        _turn(-1)


func _finish() -> void:
    if not visible:
        return
    voice.stop()
    set_process(false)
    set_process_input(false)
    hide()
    finished.emit()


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


func _draw_artwork() -> void:
    var zoom := minf(size.x / 1280.0, size.y / 720.0)
    artwork.draw_set_transform((size - Vector2(1280, 720) * zoom) / 2, 0, Vector2.ONE * zoom)
    var art: Texture2D = pages[page][0]
    var crop := Rect2(0, crop_offsets[page], 1280, 595)
    artwork.draw_texture_rect_region(art, Rect2(0, 42, 1280, 595), crop)


func _draw() -> void:
    var zoom := minf(size.x / 1280.0, size.y / 720.0)
    draw_set_transform((size - Vector2(1280, 720) * zoom) / 2, 0, Vector2.ONE * zoom)
    for y in [12, 696]:
        for x in range(8, 1280, 32):
            draw_rect(Rect2(x, y, 19, 11), Color("242b32"))
    var box := StyleBoxFlat.new()
    box.bg_color = Color("091019f5")
    box.border_color = Color("b48c59")
    box.set_border_width_all(2)
    box.set_corner_radius_all(16)
    box.shadow_size = 8
    draw_style_box(box, Rect2(176, 536, 928, 137))
    draw_style_box(box, Rect2(520, 513, 240, 44))
    draw_string(FONT, Vector2(520, 543), pages[page][1], HORIZONTAL_ALIGNMENT_CENTER, 240, 21, GOLD)
    _draw_dialogue()
    var first_dot := 640 - 8 * (pages.size() - 1)
    for i in pages.size():
        draw_circle(Vector2(first_dot + 16 * i, 655), 3.5, GOLD if i == page else Color("555862"))
    if is_processing():
        return
    for x in [1050, 1062]:
        draw_polyline(PackedVector2Array([Vector2(x, 628), Vector2(x+8, 637), Vector2(x, 646)]), GOLD, 4, true)
