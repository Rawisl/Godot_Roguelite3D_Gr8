class_name TownPrompt
extends Control
## What can be done with the one person in reach: a small oak tag floating beside them, their name
## over a button for each action. One is always lit, the one the key does; the arrows or a pointer
## over it move the light, and a click or a tap does it.

signal chosen(action: StringName)

## Found by the stalls, so a click on the tag does not open one behind it.
const GROUP := &"town_prompt"
const CUT := 8.0
const PAD := Vector2(12, 8)
const NAME_SIZE := 18
const TEXT_SIZE := 20
const KEY_SIZE := 17
const CAP := 26.0
const GAP := 9.0
const ROW := 36.0
## A finger needs more than a pointer does.
const TOUCH_ROW := 46.0
## From the middle of the person to the near edge of the tag.
const ASIDE := 52.0
const MARGIN := 10.0
const NOTE_SIZE := 15
const LIT := Color(0.42, 0.25, 0.11, 0.96)

var who := ""
## Each row: {action: StringName, text: String}.
var rows: Array[Dictionary] = []
## The lit row.
var focus := 0

## The key that does the lit row, empty on a phone, and a line under the rows.
var _key := ""
var _note := ""
var _touch := false


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	texture_repeat = CanvasItem.TEXTURE_REPEAT_MIRROR
	visible = false
	add_to_group(GROUP)


## True when a shown tag is under the screen point.
static func covers(tree: SceneTree, point: Vector2) -> bool:
	var tag := tree.get_first_node_in_group(GROUP) as TownPrompt
	return tag != null and tag.visible and tag.get_global_rect().has_point(point)


func offer(name_of_person: String, actions: Array[Dictionary], key: String, note: String, touch: bool) -> void:
	# A tag that comes up again starts from its first button.
	if not visible:
		focus = 0
		queue_redraw()
	if name_of_person == who and actions == rows and key == _key and note == _note and touch == _touch:
		return
	if name_of_person != who or actions != rows:
		focus = 0
	who = name_of_person
	rows = actions
	_key = key
	_note = note
	_touch = touch
	var serif := DialogueWoodBoard.SERIF
	var body := DialogueBalloon.BODY
	var width := serif.get_string_size(who, HORIZONTAL_ALIGNMENT_LEFT, -1, NAME_SIZE).x
	var indent := 0.0 if _key.is_empty() else _cap_width(_key) + GAP
	for row in rows:
		width = maxf(width, body.get_string_size(row.text, HORIZONTAL_ALIGNMENT_LEFT, -1, TEXT_SIZE).x + indent + GAP)
	var note_height := 0.0
	if not _note.is_empty():
		width = maxf(width, body.get_string_size(_note, HORIZONTAL_ALIGNMENT_LEFT, -1, NOTE_SIZE).x)
		note_height = ceilf(body.get_height(NOTE_SIZE)) + 2.0
	size = Vector2(ceilf(width) + PAD.x * 2,
			ceilf(serif.get_height(NAME_SIZE)) + rows.size() * _row_height() + note_height + PAD.y * 2)
	queue_redraw()


func focused_action() -> StringName:
	return rows[focus].action if focus < rows.size() else &""


## Moves the light up or down the rows, round from one end to the other.
func move(step: int) -> void:
	_light(posmod(focus + step, maxi(1, rows.size())))


func _light(index: int) -> void:
	if index != focus:
		focus = index
		queue_redraw()


func _gui_input(event: InputEvent) -> void:
	var motion := event as InputEventMouseMotion
	if motion != null:
		var over := _row_at(motion.position)
		if over >= 0:
			_light(over)
		return
	var click := event as InputEventMouseButton
	if click == null or click.button_index != MOUSE_BUTTON_LEFT:
		return
	accept_event()
	var row := _row_at(click.position)
	if click.pressed and row >= 0:
		_light(row)
		chosen.emit(rows[row].action)


func _row_at(local: Vector2) -> int:
	for i in rows.size():
		if _row_rect(i).has_point(local):
			return i
	return -1


## Sits the tag beside the screen point `person`, on the side away from `commander`.
func place_beside(person: Vector2, commander: Vector2, view: Vector2) -> void:
	var x := person.x + ASIDE if person.x >= commander.x else person.x - ASIDE - size.x
	position = Vector2(x, person.y - size.y * 0.5).clamp(Vector2(MARGIN, MARGIN),
			view - size - Vector2(MARGIN, MARGIN))


## The middle of an action's row on screen.
func row_center(action: StringName) -> Vector2:
	for i in rows.size():
		if rows[i].action == action:
			return position + _row_rect(i).get_center()
	return Vector2.INF


func _row_height() -> float:
	return TOUCH_ROW if _touch else ROW


func _row_rect(index: int) -> Rect2:
	var top := PAD.y + DialogueWoodBoard.SERIF.get_height(NAME_SIZE) + index * _row_height()
	return Rect2(0, top, size.x, _row_height())


func _cap_width(key: String) -> float:
	var letters := DialogueWoodBoard.SERIF.get_string_size(key, HORIZONTAL_ALIGNMENT_LEFT, -1, KEY_SIZE).x
	return maxf(CAP, ceilf(letters) + 14.0)


func _draw() -> void:
	var w := size.x
	var h := size.y
	var outline := PackedVector2Array([Vector2(CUT, 0), Vector2(w - CUT, 0), Vector2(w, CUT), Vector2(w, h - CUT),
			Vector2(w - CUT, h), Vector2(CUT, h), Vector2(0, h - CUT), Vector2(0, CUT)])
	draw_set_transform(Vector2(3, 5))
	draw_colored_polygon(outline, Color(0, 0, 0, 0.4))
	draw_set_transform(Vector2.ZERO)
	var uvs := PackedVector2Array()
	for point in outline:
		uvs.append(Vector2(point.x / DialogueWoodBoard.GRAIN, point.y / maxf(h, 1.0)))
	draw_colored_polygon(outline, Color(0.92, 0.89, 0.86), uvs, DialogueWoodBoard.OAK)
	var inlay := Rect2(4, 4, w - 8, h - 8)
	draw_rect(inlay, Color(0.07, 0.045, 0.025, 0.74))
	draw_rect(inlay, Color(DialogueWoodBoard.BRONZE, 0.5), false, 1.0)
	var closed := outline.duplicate()
	closed.append(outline[0])
	draw_polyline(closed, DialogueWoodBoard.INK, 2.5, true)

	var serif := DialogueWoodBoard.SERIF
	var body := DialogueBalloon.BODY
	draw_string(serif, Vector2(PAD.x, PAD.y + serif.get_ascent(NAME_SIZE)), who, HORIZONTAL_ALIGNMENT_LEFT, -1,
			NAME_SIZE, DialogueWoodBoard.NAME_GOLD)
	for i in rows.size():
		var box := _row_rect(i).grow_individual(-6, -2, -6, -2)
		var lit := i == focus
		draw_rect(box, LIT if lit else DialogueChoice.IDLE)
		draw_rect(box, DialogueChoice.GOLD if lit else DialogueChoice.EDGE, false, 1.8 if lit else 1.0)
		var middle := box.get_center().y
		var x := PAD.x
		if not _key.is_empty():
			# Every row keeps the room, so the words stay in line as the light moves.
			if lit:
				var cap := Rect2(x, middle - CAP * 0.5, _cap_width(_key), CAP)
				draw_rect(cap, DialogueWoodBoard.PLATE)
				draw_rect(cap, DialogueWoodBoard.GOLD, false, 1.5)
				draw_string(serif, Vector2(cap.position.x, middle + (serif.get_ascent(KEY_SIZE)
						- serif.get_descent(KEY_SIZE)) * 0.5), _key, HORIZONTAL_ALIGNMENT_CENTER, cap.size.x,
						KEY_SIZE, DialogueWoodBoard.NAME_GOLD)
			x += _cap_width(_key) + GAP
		draw_string(body, Vector2(x, middle + (body.get_ascent(TEXT_SIZE) - body.get_descent(TEXT_SIZE)) * 0.5),
				rows[i].text, HORIZONTAL_ALIGNMENT_LEFT, -1, TEXT_SIZE,
				DialogueChoice.TEXT_LIT if lit else DialogueChoice.TEXT)
	if not _note.is_empty():
		draw_string(body, Vector2(PAD.x, h - PAD.y - body.get_descent(NOTE_SIZE)), _note,
				HORIZONTAL_ALIGNMENT_LEFT, -1, NOTE_SIZE, Color(DialogueBalloon.CREAM, 0.65))
