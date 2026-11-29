extends Button

const BODY := preload("res://ui/theme/fonts/BeVietnamPro-Regular.ttf")
var unread := true:
	set(value):
		unread = value
		queue_redraw()
var description := ""
var ink := Color("#543a27")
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
	draw_colored_polygon(sheet, Color("#291b16aa"))
	draw_set_transform(Vector2.ZERO)
	draw_colored_polygon(sheet, Color("#b5aa94") if disabled else Color("#e4c697"))
	draw_rect(Rect2(Vector2(11,12),size-Vector2(22,25)), Color("#a18760"), false, 1.5)
	if has_focus(true):
		draw_rect(Rect2(Vector2(8,9),size-Vector2(16,18)), Color("#7e592f"), false, 2)
	var color := Color("#504942") if disabled else ink
	var font := get_theme_font(&"font")
	draw_string(font, Vector2(10,h*0.32),text,HORIZONTAL_ALIGNMENT_CENTER,w-20,27,color)
	draw_line(Vector2(w*0.18,h*0.38),Vector2(w*0.82,h*0.38),Color("#a68b63"),1)
	draw_multiline_string(BODY,Vector2(21,h*0.56),description,HORIZONTAL_ALIGNMENT_CENTER,w-42,17,2,Color("#473c31"))
	var seal := Vector2(w-36,h-30)
	draw_circle(seal,13,Color("#875541"),true,-1,true)
	draw_arc(seal,10,0,TAU,24,Color("#cd9970"),1.4,true)
	draw_string(font,seal+Vector2(-11,5),stamp,HORIZONTAL_ALIGNMENT_CENTER,22,13,Color("#f0c39a"))
	draw_circle(Vector2(w*0.49,9),5,Color("#725437"),true,-1,true)
	draw_circle(Vector2(w*0.49-1,7),3,Color("#ceb37d"),true,-1,true)
	if unread and not disabled:
		var badge := Vector2(w-18,17)
		draw_circle(badge,12,Color("#bd3133"),true,-1,true)
		draw_line(badge-Vector2(0,6),badge+Vector2(0,2),Color.WHITE,3,true)
		draw_circle(badge+Vector2(0,6),1.6,Color.WHITE,true,-1,true)
