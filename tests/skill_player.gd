extends "res://tests/skill_lab.gd"
## Skill player. Run with F6. The skill lab with one button per skill: a press puts that skill into
## slot 1 (at the level in the box, low or high tier as ticked), clears its cooldown and casts it
## straight ahead, towards the dummy. The slider sets the game speed from slow motion to fast; the
## lab's panel is hidden. With "Lặp lại" ticked, the last skill pressed is cast again
## REPEAT_GAP game seconds after each cast ends, until it is unticked.

const SPEED_MIN := 0.05
const SPEED_MAX := 3.0
const SPEED_STEP := 0.05
const REPEAT_GAP := 0.4

var _level_box: SpinBox
var _high_tier: CheckBox
var _speed_label: Label
var _repeat: CheckBox
var _last_skill: StringName = &""
var _repeat_wait := 0.0


func _ready() -> void:
	super()
	_panel.visible = false
	(_toggles[&"panel"] as Button).visible = false
	_build_player_panel()


## The lab's panel stays hidden: H does nothing here.
func _toggle_panel() -> void:
	pass


func _process(delta: float) -> void:
	super(delta)
	if _repeat == null or not _repeat.button_pressed or _last_skill == &"":
		return
	if _commander.is_using_skill or TimeManager.is_paused:
		_repeat_wait = REPEAT_GAP
		return
	_repeat_wait -= delta
	if _repeat_wait <= 0.0:
		_repeat_wait = REPEAT_GAP
		_play_skill(_last_skill)


func _exit_tree() -> void:
	super()
	Engine.time_scale = 1.0


func _build_player_panel() -> void:
	var panel := PanelContainer.new()
	panel.anchor_top = 1.0
	panel.anchor_bottom = 1.0
	panel.anchor_left = 0.0
	panel.offset_left = 12
	# Grows upward from the bottom edge as tall as its rows need, so no button is cut off.
	panel.offset_top = -12
	panel.offset_bottom = -12
	panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	panel.offset_right = 760
	_ui.add_child(panel)
	var box := VBoxContainer.new()
	panel.add_child(box)

	var speed_row := HBoxContainer.new()
	box.add_child(speed_row)
	var title := Label.new()
	title.text = "Tốc độ"
	speed_row.add_child(title)
	var slider := HSlider.new()
	slider.min_value = SPEED_MIN
	slider.max_value = SPEED_MAX
	slider.step = SPEED_STEP
	slider.value = 1.0
	slider.custom_minimum_size.x = 360
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.value_changed.connect(_set_speed)
	speed_row.add_child(slider)
	_speed_label = Label.new()
	_speed_label.custom_minimum_size.x = 60
	speed_row.add_child(_speed_label)
	var reset := Button.new()
	reset.text = "x1"
	reset.pressed.connect(func() -> void: slider.value = 1.0)
	speed_row.add_child(reset)
	_set_speed(1.0)

	var option_row := HBoxContainer.new()
	box.add_child(option_row)
	var level_label := Label.new()
	level_label.text = "Cấp"
	option_row.add_child(level_label)
	_level_box = SpinBox.new()
	_level_box.min_value = 1
	_level_box.max_value = 10
	_level_box.value = 1
	option_row.add_child(_level_box)
	_high_tier = CheckBox.new()
	_high_tier.text = "Bậc cao"
	option_row.add_child(_high_tier)
	_repeat = CheckBox.new()
	_repeat.text = "Lặp lại"
	option_row.add_child(_repeat)

	var buttons := HFlowContainer.new()
	box.add_child(buttons)
	for id in _skill_ids:
		var b := Button.new()
		b.text = String(id)
		b.pressed.connect(_play_skill.bind(id))
		buttons.add_child(b)


## Engine.time_scale is set straight, not through TimeManager, which only takes whole steps.
func _set_speed(value: float) -> void:
	Engine.time_scale = value
	_speed_label.text = "x%.2f" % value


func _play_skill(id: StringName) -> void:
	var runner := _runner()
	if runner == null:
		return
	_last_skill = id
	var level := mini(int(_level_box.value), _skill_data(id).get_max_level())
	var old := runner.get_skill_id(0)
	if old != id:
		if old != &"":
			runner.remove_skill(old)
		if runner.state.active.has(id):
			runner.remove_skill(id)
		runner.set_skill_slot(id, 0, level)
	else:
		runner.set_skill_level(id, level)
	runner.high_tier[id] = _high_tier.button_pressed
	_announce_slots()
	_refresh_tier_button()
	runner.reset_cooldowns()
	_commander.cast_phone_skill(0, _cast_point())


## Straight up the screen, where the dummy stands.
func _cast_point() -> Vector3:
	return _commander.global_position + Vector3(0.0, 0.0, -4.0)
