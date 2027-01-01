class_name BossArmorIntro
extends Control
## Two lessons, one for each damage type a boss's armour can resist. The first time an account fights a boss
## that resists the type, with its armour up, a moment after its health bar shows, the game freezes and the screen dims
## but for the boss's armour bar (beginner_light.gdshader). Then a notice
## comes over the dim: how much the armour takes off the type, every active skill of the other type, which
## loses nothing on this boss, and a line that towers always hurt the armour.
## Like what the beginner run hands over, a line under it then asks for any key, button or tap, and
## the press closes it and does nothing else. In the first moment (lock_time) every press is swallowed, so one meant for
## the fight does not close it unseen. The first boss waves have no armour (GameConfig.armorless_boss_last_wave) and do
## not bring it up. Each once per account (a guide flag in the save), only in runs the player started.

signal closed

## The guide flag of each lesson, by the type the boss resists.
const SEEN_KEYS: Dictionary[Enums.DamageType, String] = {
	Enums.DamageType.PHYSICAL: "boss_resists_physical",
	Enums.DamageType.MAGIC: "boss_resists_magic",
}
const COMMANDER := preload("res://entities/commander/commander.gd")
## Seconds between two looks for an armoured boss while none is on the field.
const LOOK_AGAIN := 0.25
const ICON_SIZE := 60.0
const CELL_WIDTH := 160.0
const NAME_SIZE := 18
## Most skills in one row.
const MAX_COLUMNS := 9
## The shader takes this many points and shapes at most (beginner_light.gdshader).
const MAX_POINTS := 96
const MAX_SHAPES := 8
## Most seconds one frame takes off the lock: a hitch as the lesson opens shows the player nothing.
const MAX_STEP := 0.05

## Where the skills come from, the same pool the cards are drawn from.
@export var pool: RewardPool
@export var name_font: Font
@export var name_color := Color(0.949, 0.9373, 0.902)
## The boss's health bar, whose armour bar is lit.
@export var boss_bar: Control
## The reward drawer: shut as the notice comes, so it does not lie over the boss's bar.
@export var drawer: Control
## Real seconds the fight goes on after the boss intro before the notice stops it.
@export var delay := 2.0
## Real seconds the armour bar is lit alone before the notice comes.
@export var focus_time := 0.7
## Real seconds from the start in which presses do nothing. The line that asks for one comes when they are over.
@export var lock_time := 1.0
## Seconds the light and the notice take to come and go.
@export var fade_time := 0.3
## Room left free at each side of the screen.
@export var side_room := 36.0
## The words that say what to do. Palette `boss_armor_hot`.
@export var hot_color := Color("#ff6b5e")
## Seconds one breath of the line that asks for the press takes, and the dimmest it gets.
@export var breath_time := 1.2
@export var breath_low := 0.45

## Pausable real time the notice is due at, INF for none.
var _due := INF
## The line under the notice asks for the press, which is taken from now on.
var _asking := false
## Seconds of the lock still to run.
var _lock_left := 0.0
var _motion: Tween
## 0..1: how much of the dim and the gold edges show.
var _strength := 0.0

@onready var _light := %Light as ColorRect
@onready var _shader := _light.material as ShaderMaterial
@onready var _notice := %Notice as Control
@onready var _resisted_sign: Control = %ResistedSign
@onready var _resisted_text := %ResistedText as RichTextLabel
@onready var _full_sign: Control = %FullSign
@onready var _full_text := %FullText as RichTextLabel
@onready var _frame := %Frame as PanelContainer
@onready var _full_skills: HFlowContainer = %FullSkills
@onready var _tower_text := %TowerText as RichTextLabel
@onready var _title := %Title as Label
@onready var _continue := %Continue as Label


func _ready() -> void:
	hide()
	set_process(false)
	# Presses are taken in _input, wherever they land.
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for node in find_children("*", "Control", true, false):
		(node as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title.add_theme_color_override(&"font_color", hot_color)
	EventBus.state_changed.connect(_on_state_changed.unbind(1))
	resized.connect(_fit_skills)


## Freed while it is up, as when the run is left: nothing stays frozen.
func _exit_tree() -> void:
	if visible:
		TimeManager.release_pause(TimeManager.REASON_BOSS_ARMOR)


func _on_state_changed(state: StringName) -> void:
	var run := get_tree().get_first_node_in_group(&"run_state") as RunState
	var due := state == &"BOSS_COMBAT" and run != null and run.has_late_lessons \
			and SEEN_KEYS.keys().any(func(type: Enums.DamageType) -> bool: return not _is_known(type))
	_due = TimeManager.pausable_real_time + delay if due else INF
	set_process(due or visible)


func _process(delta: float) -> void:
	if visible:
		if _lock_left > 0.0 and not TimeManager.is_paused_besides(TimeManager.REASON_BOSS_ARMOR):
			_lock_left -= minf(delta / maxf(Engine.time_scale, 0.001), MAX_STEP)
			_asking = _lock_left <= 0.0
		_follow()
		return
	if TimeManager.pausable_real_time < _due or TimeManager.is_paused or BeginnerRun.is_explaining(get_tree()) \
			or ReminderArrows.is_up(get_tree()) or RewardTray.asks_for_slot(get_tree()):
		return
	var hero := get_tree().get_first_node_in_group(&"commander") as COMMANDER
	if hero == null or hero.is_dead or hero.is_in_hazard_room():
		return
	var boss := _unknown_boss()
	if boss == null:
		# No such boss yet: look again in a moment, not every frame.
		_due = TimeManager.pausable_real_time + LOOK_AGAIN
		return
	_due = INF
	SaveManager.mark_guide_page_seen(SEEN_KEYS[(boss.data as BossData).resisted_types[0]])
	show_boss(boss.data as BossData)
	open()


## True once the account has had the lesson about bosses that resist this type.
static func _is_known(type: Enums.DamageType) -> bool:
	return SaveManager.has_seen_guide_page(SEEN_KEYS[type])


## The boss on the field with armour left that resists a type not explained yet, null without one.
func _unknown_boss() -> BossEnemy:
	for node in get_tree().get_nodes_in_group(&"enemy"):
		var boss := node as BossEnemy
		if boss == null or boss.is_dead or boss.current_armor_hp <= 0:
			continue
		var resisted := (boss.data as BossData).resisted_types
		if not resisted.is_empty() and not _is_known(resisted[0]):
			return boss
	return null


## Freezes the game and lights the armour bar, then brings the notice and, once the lock is over, the line that asks for
## the press.
func open() -> void:
	if visible:
		return
	show()
	set_process(true)
	TimeManager.request_pause(TimeManager.REASON_BOSS_ARMOR)
	if drawer != null and drawer.has_method(&"collapse"):
		drawer.call(&"collapse")
	_asking = false
	_lock_left = lock_time
	_strength = 0.0
	_notice.modulate.a = 0.0
	_continue.modulate.a = 0.0
	_continue.text = tr(&"phone.beginner.gift.continue" if PhoneInput.enabled else &"beginner.gift.continue")
	_follow()
	if _motion != null:
		_motion.kill()
	_motion = create_tween().set_ignore_time_scale()
	_motion.tween_method(_set_strength, 0.0, 1.0, fade_time)
	_motion.tween_interval(focus_time - fade_time)
	_motion.tween_property(_notice, "modulate:a", 1.0, fade_time)


func close() -> void:
	if not visible or not _asking:
		return
	_asking = false
	TimeManager.release_pause(TimeManager.REASON_BOSS_ARMOR)
	if _motion != null:
		_motion.kill()
	_motion = create_tween().set_ignore_time_scale().set_parallel()
	_motion.tween_method(_set_strength, _strength, 0.0, fade_time)
	_motion.tween_property(_notice, "modulate:a", 0.0, fade_time)
	_motion.chain().tween_callback(_closed)


func _closed() -> void:
	hide()
	set_process(false)
	closed.emit()


## While it holds the game every press stops here; once it asks, a new key, button or touch closes it. Under the pause
## menu, say when the window lost the focus, the presses are the menu's.
func _input(event: InputEvent) -> void:
	if not visible or not TimeManager.has_pause_reason(TimeManager.REASON_BOSS_ARMOR) \
			or TimeManager.is_paused_besides(TimeManager.REASON_BOSS_ARMOR):
		return
	var pressed: bool = (event is InputEventMouseButton or event is InputEventScreenTouch \
			or event is InputEventKey or event is InputEventJoypadButton) and event.is_pressed()
	if not pressed:
		return
	get_viewport().set_input_as_handled()
	if _asking and not event.is_echo():
		close()


func _set_strength(value: float) -> void:
	_strength = value
	_shader.set_shader_parameter(&"strength", value)


## The light stays on the armour bar, and the line under the notice breathes.
func _follow() -> void:
	var points := PackedVector2Array()
	var shapes := PackedVector4Array()
	if boss_bar != null and boss_bar.is_visible_in_tree():
		var bar := _rect_of(boss_bar.get_node(^"%ArmorBar") as Control)
		if bar.has_area():
			var radius := minf(8.0, bar.size.y * 0.5)
			var inner := bar.grow(-radius)
			shapes.append(Vector4(points.size(), 4, radius + 6.0, 1.0))
			points.append_array([inner.position, Vector2(inner.end.x, inner.position.y), inner.end, Vector2(inner.position.x, inner.end.y)])
	_shader.set_shader_parameter(&"shape_count", shapes.size())
	points.resize(MAX_POINTS)
	shapes.resize(MAX_SHAPES)
	_shader.set_shader_parameter(&"points", points)
	_shader.set_shader_parameter(&"shapes", shapes)
	_shader.set_shader_parameter(&"size", size)
	if _asking:
		var beat := fmod(TimeManager.real_time, breath_time) / breath_time
		var still: bool = GameState.get_setting(&"reduced_motion", false) == true
		_continue.modulate.a = 1.0 if still else lerpf(breath_low, 1.0, 0.5 + 0.5 * cos(TAU * beat))


func _rect_of(control: Control) -> Rect2:
	return get_global_transform().affine_inverse() * control.get_global_rect()


## Fills the notice in for this boss.
func show_boss(data: BossData) -> void:
	var resisted: Enums.DamageType = data.resisted_types[0]
	var full := Enums.DamageType.MAGIC if resisted == Enums.DamageType.PHYSICAL else Enums.DamageType.PHYSICAL
	var words := {"type": _type_name(resisted), "other": _type_name(full),
			"armor": roundi(data.armor_resist_reduction * 100.0),
			"hot": "[color=#%s]" % hot_color.to_html(false), "/hot": "[/color]"}
	_resisted_sign.set(&"damage_type", resisted)
	_full_sign.set(&"damage_type", full)
	_title.text = UiFormat.tr_fmt(&"boss_resist.title", words)
	_resisted_text.text = UiFormat.tr_fmt(&"boss_resist.resisted", words)
	_full_text.text = UiFormat.tr_fmt(&"boss_resist.use", words)
	_tower_text.text = UiFormat.tr_fmt(&"boss_resist.tower", words)
	_show_skills(full)
	_fit_skills()


## The type's name inside a sentence, in small letters.
func _type_name(type: Enums.DamageType) -> String:
	return tr(StringName("damage." + Enums.damage_type_key(type).to_lower())).to_lower()


## Every active skill of the type.
func _show_skills(type: Enums.DamageType) -> void:
	for old in _full_skills.get_children():
		_full_skills.remove_child(old)
		old.queue_free()
	for skill in pool.skills:
		if skill == null or skill.kind != SkillData.Kind.ACTIVE or skill.damage_type != type:
			continue
		_full_skills.add_child(_skill_cell(skill))


## Lays the skills in rows as even as can be, no wider than the screen has room for; a short last row is centred.
func _fit_skills() -> void:
	var count := _full_skills.get_child_count()
	if count == 0:
		return
	var gap := float(_full_skills.get_theme_constant(&"h_separation"))
	var room := size.x - 2.0 * side_room - _frame.get_theme_stylebox(&"panel").get_minimum_size().x
	var most := clampi(floori((room + gap) / (CELL_WIDTH + gap)), 1, MAX_COLUMNS)
	var columns := ceili(count / ceilf(count / float(most)))
	_full_skills.custom_minimum_size.x = columns * (CELL_WIDTH + gap) - gap


func _skill_cell(skill: SkillData) -> Control:
	var cell := VBoxContainer.new()
	cell.custom_minimum_size.x = CELL_WIDTH
	cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var icon := TextureRect.new()
	# Without the rank's rim: its colour says nothing here.
	icon.texture = skill.icon_plain if skill.icon_plain != null else skill.icon
	icon.custom_minimum_size = Vector2.ONE * ICON_SIZE
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	var title := Label.new()
	title.text = tr(skill.name_key)
	title.custom_minimum_size.x = CELL_WIDTH
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_override(&"font", name_font)
	title.add_theme_font_size_override(&"font_size", NAME_SIZE)
	title.add_theme_color_override(&"font_color", name_color)
	cell.add_child(icon)
	cell.add_child(title)
	return cell
