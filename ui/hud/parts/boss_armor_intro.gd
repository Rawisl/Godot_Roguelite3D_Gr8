class_name BossArmorIntro
extends CenterCard
## The first time an account fights a boss with armour up, a moment after its health bar shows, this
## card explains the sign beside the boss's name: which damage type the boss resists, what that takes
## off, and which active skills are of each type. The first boss waves have no armour
## (GameConfig.armorless_boss_waves) and do not bring it up. Once per account (a guide flag in the save), only in
## runs the player started. Looks like HazardIntro and, as it, has no timer: only its button closes it.

const SEEN_KEY := "boss_armor_intro"
const ICON_SIZE := 54.0
const CELL_WIDTH := 122.0

## Where the skills come from, the same pool the cards are drawn from.
@export var pool: RewardPool
@export var name_font: Font
@export var name_color := Color(0.949, 0.9373, 0.902)
## Real seconds the fight goes on after the boss intro before the card stops it.
@export var delay := 2.0

## Pausable real time the card is due at, INF for none.
var _due := INF

@onready var _boss_name: Label = %BossName
@onready var _sign: Control = %Sign
@onready var _where: Label = %Where
@onready var _resisted_sign: Control = %ResistedSign
@onready var _resisted_title: Label = %ResistedTitle
@onready var _resisted_body: Label = %ResistedBody
@onready var _resisted_skills: GridContainer = %ResistedSkills
@onready var _full_sign: Control = %FullSign
@onready var _full_title: Label = %FullTitle
@onready var _full_skills: GridContainer = %FullSkills


func _ready() -> void:
	super()
	set_process(false)
	EventBus.state_changed.connect(_on_state_changed.unbind(1))


func _on_state_changed(state: StringName) -> void:
	var run := get_tree().get_first_node_in_group(&"run_state") as RunState
	var due := state == &"BOSS_COMBAT" and run != null and run.has_late_lessons and not SaveManager.has_seen_guide_page(SEEN_KEY)
	_due = TimeManager.pausable_real_time + delay if due else INF
	set_process(due)


func _process(_delta: float) -> void:
	if TimeManager.pausable_real_time < _due or TimeManager.is_paused or BeginnerRun.is_explaining(get_tree()):
		return
	var hero := get_tree().get_first_node_in_group(&"commander")
	if hero == null or hero.get(&"is_dead") or hero.call(&"is_in_hazard_room"):
		return
	var boss := _armored_boss()
	if boss == null:
		return
	set_process(false)
	SaveManager.mark_guide_page_seen(SEEN_KEY)
	show_boss(boss.data as BossData)
	# As the Hazard card: no timer, only its button closes it.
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


## Fills the card in for this boss.
func show_boss(data: BossData) -> void:
	var resisted: Enums.DamageType = data.resisted_types[0]
	var full := Enums.DamageType.MAGIC if resisted == Enums.DamageType.PHYSICAL else Enums.DamageType.PHYSICAL
	var words := {"boss": tr(data.display_name_key), "type": _type_name(resisted), "other": _type_name(full),
			"armor": roundi(data.armor_resist_reduction * 100.0), "after": roundi(data.resist_reduction * 100.0)}
	_boss_name.text = words.boss
	for mark: Control in [_sign, _resisted_sign]:
		mark.set(&"damage_type", resisted)
	_full_sign.set(&"damage_type", full)
	_where.text = UiFormat.tr_fmt(&"boss_armor.sign.body", words)
	_resisted_title.text = UiFormat.tr_fmt(&"boss_armor.resisted.title", words)
	_resisted_body.text = UiFormat.tr_fmt(&"boss_armor.resisted.body", words)
	_full_title.text = UiFormat.tr_fmt(&"boss_armor.full.title", words)
	_show_skills(_resisted_skills, resisted)
	_show_skills(_full_skills, full)


func _type_name(type: Enums.DamageType) -> String:
	return tr(StringName("damage." + Enums.damage_type_key(type).to_lower()))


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
