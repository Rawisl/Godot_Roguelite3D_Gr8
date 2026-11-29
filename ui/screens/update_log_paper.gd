extends Button

const BODY := preload("res://ui/theme/fonts/BeVietnamPro-Regular.ttf")
@export_group("Colours")
## Title ink; the update log sets it per entry type.
@export var ink := Color("#543a27")
## Shadow under the paper sheet.
@export var sheet_shadow := Color("#291b16aa")
## Paper colour once the entry has been read.
@export var paper_read := Color("#b5aa94")
## Paper colour while the entry is unread.
@export var paper_unread := Color("#e4c697")
## Thin inner border on the paper.
@export var paper_border := Color("#a18760")
## Thicker border while the paper is highlighted.
@export var highlight_border := Color("#7e592f")
## Title ink once the entry has been read.
@export var ink_read := Color("#504942")
## Rule line under the title.
@export var rule_line := Color("#a68b63")
## Description text.
@export var body_ink := Color("#473c31")
## Wax seal disc.
@export var seal_wax := Color("#875541")
## Ring pressed into the wax seal.
@export var seal_ring := Color("#cd9970")
## Stamp letters on the wax seal.
@export var seal_text := Color("#f0c39a")
## Dark base of the pin holding the paper.
@export var pin_shadow := Color("#725437")
## Brass head of the pin.
@export var pin_head := Color("#ceb37d")
## Red unread badge.
@export var unread_badge := Color("#bd3133")
@export_group("")

var unread := true:
	set(value):
		unread = value
		queue_redraw()
var description := ""
var tilt := 0.0
var stamp := ""
var _motion: Tween

func _ready() -> void:
	for changed in [mouse_entered, mouse_exited, visibility_changed]:
		changed.connect(_highlight)
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)
	resized.connect(_place)
	_place()

func _place() -> void:
	pivot_offset = size * 0.5
	rotation = tilt

func _highlight() -> void:
	var active := is_visible_in_tree() and not disabled and is_hovered()
	if _motion:
		_motion.kill()
	z_index = 1 if active else 0
	var target := Vector2.ONE * (1.07 if active else 1.0)
	if not is_visible_in_tree() or GameState.get_setting(&"reduced_motion", false):
		scale = target
	else:
		_motion = create_tween()
		_motion.tween_property(self, "scale", target, 0.13).set_trans(Tween.TRANS_SINE)
	queue_redraw()

func _draw() -> void:
	var w := size.x
	var h := size.y
	var sheet := PackedVector2Array([Vector2(2,4),Vector2(w*0.43,1),Vector2(w-3,4),
		Vector2(w-1,h*0.55),Vector2(w-5,h-2),Vector2(w*0.73,h-5),Vector2(w*0.70,h-9),
		Vector2(w*0.68,h-4),Vector2(3,h-1),Vector2(5,h*0.52)])
	draw_set_transform(Vector2(3,5))
	draw_colored_polygon(sheet, sheet_shadow)
	draw_set_transform(Vector2.ZERO)
	draw_colored_polygon(sheet, paper_read if disabled else paper_unread)
	draw_rect(Rect2(Vector2(11,12),size-Vector2(22,25)), paper_border, false, 1.5)
	if has_focus(true):
		draw_rect(Rect2(Vector2(8,9),size-Vector2(16,18)), highlight_border, false, 2)
	var color := ink_read if disabled else ink
	var font := get_theme_font(&"font")
	draw_string(font, Vector2(10,h*0.32),text,HORIZONTAL_ALIGNMENT_CENTER,w-20,27,color)
	draw_line(Vector2(w*0.18,h*0.38),Vector2(w*0.82,h*0.38),rule_line,1)
	draw_multiline_string(BODY,Vector2(21,h*0.56),description,HORIZONTAL_ALIGNMENT_CENTER,w-42,17,2,body_ink)
	var seal := Vector2(w-36,h-30)
	draw_circle(seal,13,seal_wax,true,-1,true)
	draw_arc(seal,10,0,TAU,24,seal_ring,1.4,true)
	draw_string(font,seal+Vector2(-11,5),stamp,HORIZONTAL_ALIGNMENT_CENTER,22,13,seal_text)
	draw_circle(Vector2(w*0.49,9),5,pin_shadow,true,-1,true)
	draw_circle(Vector2(w*0.49-1,7),3,pin_head,true,-1,true)
	if unread and not disabled:
		var badge := Vector2(w-18,17)
		draw_circle(badge,12,unread_badge,true,-1,true)
		draw_line(badge-Vector2(0,6),badge+Vector2(0,2),Color.WHITE,3,true)
		draw_circle(badge+Vector2(0,6),1.6,Color.WHITE,true,-1,true)
