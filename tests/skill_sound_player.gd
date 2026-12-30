extends "res://tests/skill_player.gd"
## Skill sound player. Run with F6. The skill player with only the active skills whose sounds still wait for a
## pass, in two groups: those that borrow the sounds of another skill, each row with the skills it borrows from
## to compare with, and those with sounds of their own. One dummy that cannot die stands in front of the
## commander; it goes back to its spot before each cast, and so does a commander that has gone too far from it.
## Pressing the button of a skill that takes a second press while it runs (Moon Beat) is that press.
## Pressing another skill ends the one before it.
## "Lặp lại" waits for the effect to end, so a long sound is heard whole. The save is kept in memory.

const MemorySave := preload("res://tests/memory_save.gd")
## Skill id -> the skills whose sounds it plays (SkillSfx.cues and moment_cues).
const BORROWED: Dictionary[StringName, Array] = {
	&"lightning_strike": [&"gravity_well"],
	&"fox_fire": [&"firebomb", &"sword_wave", &"sky_blade"],
	&"wind_step": [&"whirlwind"],
	&"mirror_fox": [&"sky_blade", &"ground_pound"],
	&"spirit_shield": [&"sky_blade", &"ground_pound"],
	&"phantom_echo": [&"sky_blade", &"sword_wave"],
	&"arcane_lance": [&"sky_blade", &"sword_wave", &"gravity_well"],
	&"celestial_rupture": [&"sky_blade", &"ground_pound"],
	&"torrent": [&"whirlwind"],
	&"blood_pact": [&"ground_pound"],
	&"spirit_line": [&"whirlwind"],
	&"mirror_array": [&"sword_wave"],
	&"ice_lotus": [&"sword_wave"],
	&"star_shower": [&"ground_pound", &"ice_lotus"],
	&"after_image": [&"sword_wave", &"ice_lotus"],
}
const OWN: Array[StringName] = [&"spirit_talisman", &"nine_tails", &"soul_lantern",
	&"eclipse", &"chain_bolt",
	&"moon_beat", &"star_chart"]
## What else has to be done to hear every sound of a skill.
const HINTS: Dictionary[StringName, String] = {
	&"phantom_echo": "chém thường (chuột trái) để bóng chém theo",
	&"spirit_talisman": "chém trúng quái (chuột trái) để phóng bùa",
	&"spirit_shield": "bật \"Quái đánh trả\" để nghe tiếng đỡ đòn",
	&"moon_beat": "bấm lại đúng lúc vòng sáng chạm vạch",
	&"star_chart": "dùng vài chiêu khác trước để có sao trên sân",
}
## Metres from the commander's start to the dummy: standing still, and close enough to hit back.
const STAND_DISTANCE := 4.0
const FIGHT_DISTANCE := 1.2
## A commander farther than this from the dummy is put back at the start before a cast.
const MAX_DISTANCE := 5.0
## The panel's small text, so it leaves the commander in view, and how faint the buttons to compare with are.
const FONT_SIZE := 15
const SOURCE_ALPHA := 0.8

var _hint: Label


func _ready() -> void:
	MemorySave.use()
	super()


func _build_player_panel() -> void:
	# The skill player's own rows without its buttons, then the two groups.
	var all := _skill_ids
	_skill_ids = []
	super()
	_skill_ids = all
	var box := _level_box.get_parent().get_parent()
	var fight := CheckBox.new()
	fight.text = "Quái đánh trả"
	fight.toggled.connect(_set_fight)
	_level_box.get_parent().add_child(fight)

	_add_title(box, "Đang mượn tiếng (bên phải là chiêu gốc để so)")
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override(&"h_separation", 24)
	box.add_child(grid)
	for id in BORROWED:
		var row := HBoxContainer.new()
		row.add_child(_skill_button(id))
		var arrow := Label.new()
		arrow.text = "←"
		row.add_child(arrow)
		for source: StringName in BORROWED[id]:
			var button := _skill_button(source)
			button.modulate.a = SOURCE_ALPHA
			row.add_child(button)
		grid.add_child(row)

	_add_title(box, "Có tiếng riêng")
	var flow := HFlowContainer.new()
	box.add_child(flow)
	for id in OWN:
		flow.add_child(_skill_button(id))
	_hint = Label.new()
	_hint.text = "Bấm một chiêu để nghe"
	box.add_child(_hint)


func _add_title(box: Node, text: String) -> void:
	var title := Label.new()
	title.text = text
	title.modulate = Color(1.0, 0.85, 0.4)
	box.add_child(title)


func _skill_button(id: StringName) -> Button:
	var button := Button.new()
	button.text = tr(_skill_data(id).name_key)
	button.add_theme_font_size_override(&"font_size", FONT_SIZE)
	button.tooltip_text = String(id)
	button.pressed.connect(_press_skill.bind(id))
	return button


func _press_skill(id: StringName) -> void:
	_hint.text = "%s (%s)" % [tr(_skill_data(id).name_key), id]
	if HINTS.has(id):
		_hint.text += ": " + HINTS[id]
	var runner := _runner()
	if runner != null and runner.get_skill_id(0) == id and runner.press_again(0):
		return
	_end_other_skill(id)
	_place_fighters()
	super._play_skill(id)


## Ends the skill pressed before, so its sounds do not play over the ones of id.
func _end_other_skill(id: StringName) -> void:
	var runner := _runner()
	if runner == null or _last_skill == &"" or _last_skill == id:
		return
	# A cast still going would refuse the next one.
	_commander._interrupt_skill()
	if runner._effect_alive(_last_skill):
		(runner._effects[_last_skill] as Node).queue_free()
	EventBus.skill_cast_interrupted.emit(_last_skill)


## Called by "Lặp lại" only: the buttons go through _press_skill.
func _play_skill(id: StringName) -> void:
	var runner := _runner()
	if runner == null or runner._effect_alive(id):
		return
	_place_fighters()
	super(id)


func _cast_point() -> Vector3:
	return _dummy.global_position if is_instance_valid(_dummy) else super()


func _spawn_dummy() -> void:
	super()
	# No hit takes the last point of HP, and the lab heals it every few seconds.
	_dummy.health.min_hp = 1
	_dummy.global_position = _dummy_spot()


func _dummy_spot() -> Vector3:
	return Vector3(0.0, 0.0, -(STAND_DISTANCE if _dummy_mode == DummyMode.IDLE else FIGHT_DISTANCE))


func _place_fighters() -> void:
	if not is_instance_valid(_dummy):
		return
	_dummy.global_position = _dummy_spot()
	if _commander.global_position.distance_to(_dummy.global_position) > MAX_DISTANCE:
		_commander.global_position = Vector3.ZERO


func _set_fight(on: bool) -> void:
	_dummy_mode = DummyMode.ATTACK_ONLY if on else DummyMode.IDLE
	_apply_dummy_mode()
	_place_fighters()
