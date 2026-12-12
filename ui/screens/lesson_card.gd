class_name LessonCard
extends Button

var lesson_id: StringName


func show_lesson(id: StringName, icon: Texture2D, reason: StringName) -> void:
	lesson_id = id
	%Icon.texture = icon
	%Title.text = tr("practice.%s" % id)
	disabled = reason != &""
	%Reason.visible = disabled
	if disabled:
		focus_mode = Control.FOCUS_NONE
		mouse_default_cursor_shape = Control.CURSOR_ARROW
		%Icon.texture = preload("res://art/icons/lock_icon.png")
		%Reason.text = tr(reason)
		if id == &"hazard":
			%Title.text = "???"
		%Title.modulate = Color(0.68, 0.68, 0.68)
	accessibility_name = %Title.text + (" " + %Reason.text if disabled else "")
