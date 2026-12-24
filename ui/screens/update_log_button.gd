extends Button

const FONT := preload("res://ui/theme/fonts/BeVietnamPro-Bold.ttf")
@export var draw_notice_glyph := true
@export_group("Colours")
## Icon colour when hovered or focused.
@export var gold_active := Color("#ffe1a3")
## Icon colour when idle.
@export var gold_idle := Color("#dfbd7f")
## Dark ring around the unread badge.
@export var badge_rim := Color("#6b201c")
## Red unread badge.
@export var badge_fill := Color("#c63335")
@export_group("")

var unread := 0:
	set(value):
		unread = value
		queue_redraw()

func _draw() -> void:
	var center := size * 0.5
	var gold := gold_active if is_hovered() or has_focus(true) else gold_idle
	draw_set_transform(center, 0, Vector2.ONE)
	if draw_notice_glyph:
		draw_colored_polygon(PackedVector2Array([Vector2(0,-16),Vector2(5,-11),Vector2(2,4),Vector2(0,7),Vector2(-2,4),Vector2(-5,-11)]), gold)
		draw_colored_polygon(PackedVector2Array([Vector2(0,9),Vector2(4,13),Vector2(0,17),Vector2(-4,13)]), gold)
	if unread > 0:
		var badge := Vector2(size.x * 0.5 - 4, -size.y * 0.5 + 4)
		draw_circle(badge, 14, badge_rim, true, -1, true)
		draw_circle(badge, 12, badge_fill, true, -1, true)
		draw_string(FONT, badge + Vector2(-14, 5), str(unread), HORIZONTAL_ALIGNMENT_CENTER, 28, 14, Color.WHITE)
