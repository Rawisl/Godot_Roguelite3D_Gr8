class_name BossWheelSwap
extends Control
## After the boss wheel or a bought card, with every slot taken: the skill icons jump from their row in the HUD to the
## middle of the screen, and one of them can be given up for the new skill. The icon pressed turns over into the new
## skill, then all of them go back to the row. All of it is quick. The button (or Esc) leaves the
## skills as they are. The screen that holds it (BossWheelScreen with the game frozen, SkillSwapScreen with it running)
## runs its clock (step), so it stands while the pause menu is open.

## The icons are back in the HUD. slot is the one given up, -1 for none.
signal closed(slot: int)

const RING: ShaderMaterial = preload("res://art/materials/gold_choice_ring.tres")

## Off for a game that runs on behind the icons, where the keys are the commander's.
@export var takes_focus := true
## Seconds an icon takes to come up, and how much later each next one leaves.
@export var rise_time := 0.22
@export var rise_apart := 0.03
## Seconds the chosen icon takes to turn over, and the icons to go back.
@export var turn_time := 0.18
@export var back_time := 0.17
## Seconds the words take to come and to go.
@export var words_time := 0.1
## Seconds after they are up before a key does something, so a key still held does not.
@export var key_guard := 0.4
## Radians a second the bright runs go round the borders, and seconds between the icons on their way up and down.
@export var ring_turn := 2.6
@export var bob_apart := 0.3
@export_group("Names")
@export var name_font: Font
@export var name_size := 28
@export var name_color := Color("e8d8b7")
@export var name_line_color := Color("0e0906")
@export var name_line := 8
## Below the middle of the icon, and the width a name may take before it breaks.
@export var name_drop := 146.0
@export var name_width := 300.0

## Seconds since the icons left the HUD.
var moment := 0.0

var _row: Control
var _won: StringName = &""
var _won_data: SkillData
var _slot := -1
var _ending := -1.0
var _turned := false
var _still := false

@onready var _title: Label = %Title
@onready var _close: Button = %Close
@onready var _names: Control = %Names


func _ready() -> void:
	visible = false
	_close.pressed.connect(choose.bind(-1))
	if not takes_focus:
		for button: Button in [_close] + choices():
			button.focus_mode = FOCUS_NONE
	_names.draw.connect(_draw_names)
	for i in choices().size():
		choices()[i].pressed.connect(choose.bind(i))
		# The names are drawn where the row has put the icons.
		choices()[i].item_rect_changed.connect(_names.queue_redraw)


func choices() -> Array[BossWheelChoice]:
	var found: Array[BossWheelChoice] = []
	found.assign(%Choices.get_children())
	return found


## held is the card in each slot, row the skill cells of the HUD in the same order (null: the icons just appear). still
## leaves out the moves (reduced motion).
func open(held: Array[StringName], won: StringName, skills: Dictionary[StringName, SkillData], row: Control,
		still: bool) -> void:
	_won = won
	_won_data = skills.get(SkillCard.skill_of(won))
	_row = row
	_still = still
	_slot = -1
	_ending = -1.0
	_turned = false
	for i in choices().size():
		var choice := choices()[i]
		choice.visible = i < held.size()
		choice.disabled = true
		choice.turn(1.0)
		if choice.visible:
			choice.show_skill(held[i], skills.get(SkillCard.skill_of(held[i])))
	_close.disabled = true
	_names.queue_redraw()
	visible = true
	if _row != null:
		_row.modulate.a = 0.0
	show_at(0.0)


## True while the icons wait for a press.
func is_waiting() -> bool:
	return visible and _ending < 0.0 and moment >= _up_from()


## True from the press on, while the icons go back.
func is_leaving() -> bool:
	return _ending >= 0.0


func choose(slot: int) -> void:
	if not is_waiting():
		return
	_slot = slot
	AudioManager.play(&"menu_select")
	_ending = 0.0
	_lock(true)


## Esc closes. Enter and the pad's button press what is in focus, but not at once.
func press_key(back: bool) -> bool:
	if _ending >= 0.0 or moment < _up_from() + key_guard:
		return true
	if back:
		choose(-1)
	return back


func step(delta: float) -> void:
	if _ending < 0.0:
		show_at(moment + delta)
		return
	moment += delta
	_ending += delta
	_show_ending()
	if _ending >= _turn_length() + back_time:
		_finish()


func _finish() -> void:
	drop()
	closed.emit(_slot)


## Takes the icons away at once, back into the HUD.
func drop() -> void:
	visible = false
	if is_instance_valid(_row):
		_row.modulate.a = 1.0


func _up_from() -> float:
	return 0.0 if _still else rise_time + rise_apart * (choices().size() - 1)


func _turn_length() -> float:
	return turn_time if _slot >= 0 else 0.0


## The icons this many seconds after they left the HUD.
func show_at(new_moment: float) -> void:
	moment = new_moment
	for i in choices().size():
		var share := 1.0 if _still else clampf((moment - rise_apart * i) / rise_time, 0.0, 1.0)
		_place(i, 1.0 - pow(1.0 - share, 3.0))
	_show_words(1.0 if _still else clampf((moment - rise_time * 0.6) / words_time, 0.0, 1.0))
	if _close.disabled and is_waiting():
		_lock(false)
		if takes_focus:
			# A focus nobody sees until an arrow key or the pad is used.
			_close.grab_focus(true)


func _show_ending() -> void:
	_show_words(1.0 - clampf(_ending / words_time, 0.0, 1.0))
	if _slot >= 0:
		var turned := clampf(_ending / turn_time, 0.0, 1.0)
		if turned >= 0.5 and not _turned:
			_turned = true
			choices()[_slot].show_skill(_won, _won_data)
			AudioManager.play(&"plank_impact")
		choices()[_slot].turn(1.0 if _still else maxf(absf(cos(PI * turned)), 0.02))
	var back := clampf((_ending - _turn_length()) / back_time, 0.0, 1.0)
	for i in choices().size():
		_place(i, 1.0 if _still else 1.0 - back * back)


func _place(i: int, share: float) -> void:
	if _row == null or i >= _row.get_child_count():
		return
	choices()[i].fly((_row.get_child(i) as Control).get_global_rect(), share)


func _show_words(share: float) -> void:
	_title.modulate.a = share
	_close.modulate.a = share
	_names.modulate.a = share
	RING.set_shader_parameter(&"turned", 0.0 if _still else fposmod(ring_turn * moment, TAU))
	for i in choices().size():
		choices()[i].show_waiting(share, 0.0 if _still else moment - rise_time - bob_apart * i)


## The names under the icons, which go up and down above them. All the outlines first, then all the letters: two draw
## calls, where labels would be two each.
func _draw_names() -> void:
	for outline in [true, false]:
		for choice in choices():
			if not choice.visible:
				continue
			var middle := _names.get_global_transform().affine_inverse() * choice.get_global_rect().get_center()
			var at := Vector2(middle.x - name_width * 0.5, _names.size.y * 0.5 + name_drop)
			if outline:
				_names.draw_multiline_string_outline(name_font, at, choice.skill_name, HORIZONTAL_ALIGNMENT_CENTER, name_width,
						name_size, 2, name_line, name_line_color)
			else:
				_names.draw_multiline_string(name_font, at, choice.skill_name, HORIZONTAL_ALIGNMENT_CENTER, name_width, name_size, 2, name_color)


func _lock(on: bool) -> void:
	_close.disabled = on
	for choice in choices():
		choice.disabled = on
