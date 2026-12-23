extends Control

signal finished

const FONT := preload("res://ui/theme/fonts/BeVietnamPro-Bold.ttf")
const GOLD := Color("ffc570")

var pages: Array
var crop_offsets: Array[int]
var page := 0
@onready var artwork: Node2D = $Artwork


func _ready() -> void:
    artwork.draw.connect(_draw_artwork)
    resized.connect(artwork.queue_redraw)
    artwork.queue_redraw()


func _gui_input(event: InputEvent) -> void:
    if event is InputEventMouseButton and event.pressed:
        if event.button_index == MOUSE_BUTTON_LEFT:
            _turn(1)
        elif event.button_index == MOUSE_BUTTON_RIGHT:
            _turn(-1)
    elif event is InputEventScreenTouch and event.pressed and not ProjectSettings.get_setting("input_devices/pointing/emulate_mouse_from_touch"):
        accept_event()
        _turn(1)


func _unhandled_key_input(event: InputEvent) -> void:
    if not event.is_pressed() or event.is_echo():
        return
    if event.keycode in [KEY_SPACE, KEY_ENTER, KEY_RIGHT]:
        _turn(1)
    elif event.keycode == KEY_LEFT:
        _turn(-1)


func _turn(step: int) -> void:
    if page + step == pages.size():
        page = 0
        finished.emit()
    else:
        page = maxi(0, page + step)
    artwork.queue_redraw()
    queue_redraw()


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
    draw_multiline_string(FONT, Vector2(223, 599), pages[page][2], HORIZONTAL_ALIGNMENT_LEFT, 810, 25)
    var first_dot := 640 - 8 * (pages.size() - 1)
    for i in pages.size():
        draw_circle(Vector2(first_dot + 16 * i, 655), 3.5, GOLD if i == page else Color("555862"))
    for x in [1050, 1062]:
        draw_polyline(PackedVector2Array([Vector2(x, 628), Vector2(x+8, 637), Vector2(x, 646)]), GOLD, 4, true)
