class_name BossArmorIntro
extends Control
## The first time an account fights a boss with armour up, a moment after its health bar shows, the
## screen dims, the fight going on, but for the boss's armour bar and the sign of the type it resists
## (beginner_light.gdshader). Then a notice comes over the dim in two halves: on the left, the
## resisted type loses most of its damage on the armour, with its active skills; on the right, the
## other type loses none and breaks the armour, with its skills; a title over them, and under them, in
## the middle, a line that towers always hurt the armour.
## Like what the beginner run hands over, a line under it then asks for any key, button or tap, and
## the press closes it. The first boss waves have no armour (GameConfig.armorless_boss_last_wave) and do
## not bring it up. Once per account (a guide flag in the save), only in runs the player started.

signal closed

const SEEN_KEY := "boss_armor_intro"
const COMMANDER := preload("res://entities/commander/commander.gd")
## Seconds between two looks for an armoured boss while none is on the field.
const LOOK_AGAIN := 0.25
const ICON_SIZE := 54.0
const CELL_WIDTH := 122.0
## The shader takes this many points and shapes at most (beginner_light.gdshader).
const MAX_POINTS := 96
const MAX_SHAPES := 8

## Where the skills come from, the same pool the cards are drawn from.
@export var pool: RewardPool
@export var name_font: Font
@export var name_color := Color(0.949, 0.9373, 0.902)
## The boss's health bar, whose armour bar and resisted sign are lit.
@export var boss_bar: Control
## The reward drawer: shut as the notice comes, so it does not lie over the boss's bar.
@export var drawer: Control
## Real seconds the fight goes on after the boss intro before the notice stops it.
@export var delay := 2.0
## Real seconds the armour bar and the sign are lit alone before the notice comes.
@export var focus_time := 1.2
## Real seconds the notice is read before a press is taken, so a key held from the fight lets
## nothing go by unseen.
@export var read_time := 1.0
## Seconds the light and the notice take to come and go.
@export var fade_time := 0.3
## The words that say what to do. Palette `boss_armor_hot`.
@export var hot_color := Color("#ff6b5e")
## Seconds one breath of the line that asks for the press takes, and the dimmest it gets.
@export var breath_time := 1.2
@export var breath_low := 0.45

## Pausable real time the notice is due at, INF for none.
var _due := INF
## The line under the notice asks for the press, which is taken from now on.
var _asking := false
var _motion: Tween
## 0..1: how much of the dim and the gold edges show.
var _strength := 0.0

@onready var _light := %Light as ColorRect
@onready var _shader := _light.material as ShaderMaterial
@onready var _notice := %Notice as Control
@onready var _resisted_sign: Control = %ResistedSign
@onready var _resisted_text := %ResistedText as RichTextLabel
@onready var _resisted_skills: GridContainer = %ResistedSkills
@onready var _full_sign: Control = %FullSign
@onready var _full_text := %FullText as RichTextLabel
@onready var _full_skills: GridContainer = %FullSkills
@onready var _tower_text := %TowerText as RichTextLabel
@onready var _title := %Title as Label
@onready var _continue := %Continue as Label


func _ready() -> void:
	hide()
	set_process(false)
	# Nothing stops while it shows: every click and touch goes through to the fight.
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for node in find_children("*", "Control", true, false):
		(node as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title.add_theme_color_override(&"font_color", hot_color)
	EventBus.state_changed.connect(_on_state_changed.unbind(1))


func _on_state_changed(state: StringName) -> void:
	var run := get_tree().get_first_node_in_group(&"run_state") as RunState
	var due := state == &"BOSS_COMBAT" and run != null and run.has_late_lessons and not SaveManager.has_seen_guide_page(SEEN_KEY)
	_due = TimeManager.pausable_real_time + delay if due else INF
	set_process(due or visible)


func _process(_delta: float) -> void:
	if visible:
		_follow()
		return
	if TimeManager.pausable_real_time < _due or TimeManager.is_paused or BeginnerRun.is_explaining(get_tree()) \
			or ReminderArrows.is_up(get_tree()):
		return
	var hero := get_tree().get_first_node_in_group(&"commander") as COMMANDER
	if hero == null or hero.is_dead or hero.is_in_hazard_room():
		return
	var boss := _armored_boss()
	if boss == null:
		# No armoured boss yet: look again in a moment, not every frame.
		_due = TimeManager.pausable_real_time + LOOK_AGAIN
		return
	_due = INF
	SaveManager.mark_guide_page_seen(SEEN_KEY)
	show_boss(boss.data as BossData)
	open()


## The boss on the field with armour left that resists something, null without one.
func _armored_boss() -> BossEnemy:
	for node in get_tree().get_nodes_in_group(&"enemy"):
		var boss := node as BossEnemy
		if boss == null or boss.is_dead or boss.current_armor_hp <= 0:
			continue
		if not (boss.data as BossData).resisted_types.is_empty():
			return boss
	return null


## Lights the armour bar and the sign, then brings the notice and, after it is
## read, the line that asks for the press.
func open() -> void:
	if visible:
		return
	show()
	set_process(true)
	if drawer != null and drawer.has_method(&"collapse"):
		drawer.call(&"collapse")
	_asking = false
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
	_motion.tween_interval(read_time)
	_motion.tween_callback(func() -> void: _asking = true)


func close() -> void:
	if not visible or not _asking:
		return
	_asking = false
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


## Once it asks, a new key, button or touch closes it; the press still reaches the fight.
func _input(event: InputEvent) -> void:
	if not visible:
		return
	var pressed: bool = (event is InputEventMouseButton or event is InputEventScreenTouch \
			or event is InputEventKey or event is InputEventJoypadButton) and event.is_pressed()
	if not pressed:
		return
	if _asking and not event.is_echo():
		close()


func _set_strength(value: float) -> void:
	_strength = value
	_shader.set_shader_parameter(&"strength", value)


## The light stays on the bar and the sign, and the line under the notice breathes.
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
		for icon: Control in (boss_bar.get_node(^"%ResistRow") as Control).get_children():
			if icon.visible and shapes.size() < MAX_SHAPES:
				var sign := _rect_of(icon)
				shapes.append(Vector4(points.size(), 1, maxf(sign.size.x, sign.size.y) * 0.5 + 10.0, 1.0))
				points.append(sign.get_center())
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
	_resisted_text.text = UiFormat.tr_fmt(&"boss_armor.resisted.text", words)
	_full_text.text = UiFormat.tr_fmt(&"boss_armor.full.text", words)
	_tower_text.text = UiFormat.tr_fmt(&"boss_armor.tower.text", words)
	_show_skills(_resisted_skills, resisted)
	_show_skills(_full_skills, full)


## The type's name inside a sentence, in small letters.
func _type_name(type: Enums.DamageType) -> String:
	return tr(StringName("damage." + Enums.damage_type_key(type).to_lower())).to_lower()


## Every active skill of the type, in two rows.
func _show_skills(row: GridContainer, type: Enums.DamageType) -> void:
	for old in row.get_children():
		row.remove_child(old)
		old.queue_free()
	for skill in pool.skills:
		if skill == null or skill.kind != SkillData.Kind.ACTIVE or skill.damage_type != type:
			continue
		row.add_child(_skill_cell(skill))
	row.columns = maxi(1, ceili(row.get_child_count() / 2.0))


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
	title.add_theme_font_size_override(&"font_size", 16)
	title.add_theme_color_override(&"font_color", name_color)
	cell.add_child(icon)
	cell.add_child(title)
	return cell
