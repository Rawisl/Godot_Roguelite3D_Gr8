extends "res://levels/inferno/bosses/dragon_fight_moves.gd"
## Viêm Long's mind on the playtest field (dragon_fight.tscn): it waits for the commander, says what it is
## doing, and can be started at any phase. It never goes for the gate, and its death ends nothing.

## It waits until the commander is this near, so there is time to pick a skill.
const WAKES_AT := 11.0
## Where the commander is put when the fight is started at phase 2: beside a thrower.
const BY_THROWER := Vector3(-3.0, 0.05, 11.5)


func ends_wave() -> bool:
	return false


func _storms() -> bool:
	return false


func _tell(_key: StringName) -> void:
	pass


func _say(text: String) -> void:
	_note.text = text


func _arrive() -> void:
	_make_note()
	body.position = START
	body.spawn_grace = false
	body.is_in_spawn_zone = false
	_mend()
	_boss_play("idle")
	_say("Chọn kỹ năng xong thì lại gần Viêm Long để bắt đầu\nF2 F3 F4: vào thẳng phase 1 2 3   F5: đánh lại từ đầu")
	# dragon_fight.tscn -- 2 opens at phase 2.
	var asked := OS.get_cmdline_user_args()
	if not asked.is_empty() and asked[0] in ["1", "2", "3"]:
		begin(int(asked[0]))


func _make_note() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 50
	add_child(layer)
	_note = Label.new()
	_note.add_theme_font_size_override(&"font_size", 24)
	_note.add_theme_color_override(&"font_outline_color", Color.BLACK)
	_note.add_theme_constant_override(&"outline_size", 6)
	_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_note.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_note.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_note.offset_top = 150.0
	layer.add_child(_note)


func _process(delta: float) -> void:
	super(delta)
	if phase == 0 and _away().length() < WAKES_AT:
		begin(1)


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	match key.physical_keycode:
		KEY_F2, KEY_F3, KEY_F4:
			if not over:
				begin(key.physical_keycode - KEY_F2 + 1)
		KEY_F5:
			get_tree().reload_current_scene()


## Drops whatever is going on and starts a phase from its beginning.
func begin(number: int) -> void:
	if phase == 0:
		EventBus.state_changed.emit(&"BOSS_COMBAT", &"PREP")
		if _bar != null:
			_bar.call(&"_show_boss", body.data)
		# The skill cards fold away: they would hide the health bar.
		var cards := get_tree().root.find_child("RewardPick", true, false)
		if cards != null and cards.has_method(&"collapse"):
			cards.call(&"collapse")
	_cut_off()
	_clear_helpers()
	phase = number
	stones = 0
	if _stone_bar != null:
		_stone_bar.hide()
	body.wear(number - 1)
	body.begin_phase(number)
	body.rotation = Vector3.ZERO
	body.position = START
	_take_bones()
	_face_hero(1.0)
	match number:
		1:
			_say("Phase 1")
			_ground_fight(FIRST_MOVES)
		2:
			_boss_play("hover", "")
			_hero.global_position = BY_THROWER
			_fly()
		3:
			_say("Phase 3")
			_ground_fight(LAST_MOVES)
