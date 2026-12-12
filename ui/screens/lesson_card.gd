class_name LessonCard
extends Button
## One lesson on the lesson board: its number, a red tag when it is required, its crest, name,
## what it teaches, and whether it was learned already. Pressed (and not dragged) it asks to start.

## Colour of the status line once the lesson is learned, and while it is not.
@export var learned_color := Color("#8fcf6e")
@export var waiting_color := Color("#a9a79f")

var lesson_id: StringName = &""


## number from 1; icon for the crest.
func show_lesson(lesson: Dictionary, number: int, icon: Texture2D, learned: bool) -> void:
	lesson_id = lesson.id
	var id := String(lesson.id)
	%Number.text = UiFormat.tr_fmt(&"tutorial.board.number", {"n": number})
	%Tag.get_parent().visible = lesson.get("required", false)
	%Icon.texture = icon
	%Title.text = tr("tutorial.lesson.%s.title" % id)
	%Desc.text = tr("tutorial.lesson.%s.desc" % id)
	%Status.text = tr(&"tutorial.board.learned" if learned else &"tutorial.board.not_learned")
	%Status.add_theme_color_override(&"font_color", learned_color if learned else waiting_color)
	accessibility_name = "%s. %s" % [%Number.text, %Title.text]


func point_to_required_tag() -> void:
	var tag: Label = %Tag
	var hand := HandPointer.new()
	hand.from_right = true
	hand.hand_width = 46.0
	hand.tap_distance = 8.0
	tag.add_child(hand)
	var place := func() -> void:
		hand.point_at = Vector2(tag.size.x + 3.0, tag.size.y * 0.5)
	tag.resized.connect(place)
	place.call()
