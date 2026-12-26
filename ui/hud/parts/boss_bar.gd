extends Control

const Feedback := preload("res://ui/hud/parts/health_feedback.gd")
## Phases that name the stage a boss has risen into, and the text of its tag.
const RISEN := {&"STAGE_2": "II", &"STAGE_3": "III"}

@export var bosses: Array[BossData] = []
## The rounded frame behind the HP; the enraged one has the dark red rim and the red glow.
@export var calm_style: StyleBox
@export var enraged_style: StyleBox
## Seconds for the damage trail to shrink after its initial hold.
@export var drain_time := 0.35
var _max_armor := 0
var _max_core := 0
## Stage shown on the layer tag of a boss with stages and no armor (the Necromancer's "II").
var _stage_text := ""
## Boss the bar shows, kept for a bar that hides and comes back within one fight.
var _data: BossData = null
## The wave determines the boss's display name.
var _wave := 0
var _feedback := Feedback.new()
## Draws the damage trail or heal glint over the bars.
var _overlay: Control
## Bar -> its fill style with square right corners, so it meets the trail, and its usual one.
var _joined_fills := {}
var _rounded_fills := {}
## Bar wearing the square fill, or null.
var _joined_bar: ProgressBar
@onready var _name: Label = %BossName
@onready var _bars: Control = %Bars
@onready var _core: ProgressBar = %CoreBar
@onready var _armor: ProgressBar = %ArmorBar
@onready var _frame: Panel = %Frame
@onready var _layer_tag: Label = %LayerTag
@onready var _resist_row: HBoxContainer = %ResistRow

func _ready() -> void:
	visible = false
	_overlay = Feedback.overlay(_bars)
	# Under the stage tag, which the trail would otherwise paint over.
	_bars.move_child(_overlay, _layer_tag.get_index())
	for bar: ProgressBar in [_armor, _core]:
		var rounded := bar.get_theme_stylebox(&"fill") as StyleBoxFlat
		var joined := rounded.duplicate() as StyleBoxFlat
		joined.corner_radius_top_right = 0
		joined.corner_radius_bottom_right = 0
		_rounded_fills[bar] = rounded
		_joined_fills[bar] = joined
	_overlay.draw.connect(_draw_feedback)
	_stop_feedback()
	EventBus.settings_changed.connect(_on_feedback_setting)
	_layer_tag.text = "x2"
	for type_name: String in Enums.DamageType.keys():
		var icon := preload("res://ui/hud/parts/damage_type_icon.gd").new()
		icon.name = type_name
		icon.damage_type = Enums.DamageType[type_name]
		icon.resisted = true
		icon.tooltip_text = "damage." + type_name.to_lower()
		icon.custom_minimum_size = Vector2(24, 24)
		_resist_row.add_child(icon)
	EventBus.boss_intro_started.connect(_on_boss_intro_started)
	EventBus.boss_spawned.connect(_on_boss_spawned)
	EventBus.boss_hp_changed.connect(_on_boss_hp_changed)
	EventBus.boss_phase_changed.connect(_on_boss_phase_changed)
	EventBus.boss_enraged.connect(_show_enraged_frame)
	EventBus.boss_defeated.connect(_hide)
	EventBus.run_started.connect(_hide)
	EventBus.state_changed.connect(_on_state_changed.unbind(1))

func _on_boss_intro_started(boss_id: StringName, wave_index: int) -> void:
	_wave = wave_index
	_show_boss(BossInfo.find(bosses, boss_id))

func _on_boss_spawned() -> void:
	if not visible:
		_show_boss(_data if _data != null else BossInfo.find(bosses, &""))

## A boss that rose into its second stage: the tag reads II and it goes by its new name.
func _on_boss_phase_changed(phase: StringName) -> void:
	_stage_text = RISEN.get(phase, "")
	if visible:
		_show_name()
	if visible and _stage_text != "":
		_layer_tag.text = _stage_text
		_layer_tag.visible = true

func _show_name() -> void:
	var risen := _stage_text != "" and _data != null and _data.id == &"necromancer"
	_name.text = tr(BossLooks.look_name_key(BossLooks.NECROMANCERS[1]) if risen else BossLooks.name_key(_data, _wave))

## Text of the stage tag, empty when it does not show.
func get_stage_text() -> String:
	return _layer_tag.text if _layer_tag.visible and _stage_text != "" else ""

func _show_boss(data: BossData) -> void:
	_data = data
	_max_armor = 0
	_max_core = 0
	_layer_tag.text = "x2"
	_show_name()
	# The bar is full as soon as it shows, before the boss reports its numbers at the end of the intro.
	var practice := RunLoader.lesson == &"combat"
	var armored := not practice and (data == null or data.armor_hp > 0)
	_stop_feedback()
	for bar: ProgressBar in [_armor, _core]:
		bar.max_value = 1
		bar.value = 1
	_armor.value = 1 if armored else 0
	_bars.visible = true
	_layer_tag.visible = armored
	_show_calm_frame()
	# Only the types the boss resists.
	for icon in _resist_row.get_children():
		icon.visible = data != null and data.resists(icon.damage_type)
	_resist_row.visible = not practice
	visible = true

## The first values after a spawn are the full ones, so the largest value seen is the segment size.
func _on_boss_hp_changed(armor_hp: int, core_hp: int, _phase: StringName) -> void:
	# The killing blow reports the empty HP again after boss_defeated, which must not bring the bar back.
	if armor_hp <= 0 and core_hp <= 0:
		_hide()
		return
	var first := not visible or _max_core == 0
	if not visible:
		var keep := _max_core
		_show_boss(_data if _data != null else BossInfo.find(bosses, &""))
		_max_core = keep
	# While the armor stands, the boss has two HP layers to get through; a boss in its second
	# stage shows II instead.
	_layer_tag.visible = armor_hp > 0 or _stage_text != ""
	_layer_tag.text = _stage_text if armor_hp <= 0 and _stage_text != "" else "x2"
	_resist_row.visible = armor_hp > 0
	_max_armor = maxi(_max_armor, armor_hp)
	_max_core = maxi(_max_core, core_hp)
	_armor.max_value = maxi(1, _max_armor)
	_core.max_value = maxi(1, _max_core)
	var armor_changed := _armor.value != armor_hp
	var segment := _armor if armor_changed else _core
	var old := segment.ratio
	_armor.value = armor_hp
	_core.value = core_hp
	if first or drain_time <= 0.0 or not Feedback.enabled():
		_stop_feedback()
	elif old != segment.ratio:
		if _joined_bar != segment:
			_stop_feedback()
			_joined_bar = segment
			segment.add_theme_stylebox_override(&"fill", _joined_fills[segment])
		_feedback.play(old, segment.ratio, drain_time)
		_overlay.show()
		set_process(true)
		_process(0.0)

func _process(_delta: float) -> void:
	var now := TimeManager.pausable_real_time
	if now - _feedback.started >= _feedback.duration:
		_stop_feedback()
		return
	_bars.position = _feedback.offset(now, 3.0)
	_overlay.queue_redraw()

func _draw_feedback() -> void:
	_feedback.paint(_overlay, TimeManager.pausable_real_time, true)

func _stop_feedback() -> void:
	if _joined_bar != null:
		_joined_bar.add_theme_stylebox_override(&"fill", _rounded_fills[_joined_bar])
		_joined_bar = null
	set_process(false)
	_bars.position = Vector2.ZERO
	_overlay.hide()
	_feedback.started = -INF

func _on_feedback_setting(_section: StringName, key: StringName, value: Variant) -> void:
	if key in [&"reduce_flash", &"reduced_motion"] and bool(value):
		_stop_feedback()

func _on_state_changed(new_state: StringName) -> void:
	if new_state == &"PREP":
		_hide()

func _hide() -> void:
	_stop_feedback()
	visible = false
	_show_calm_frame()
	if not _boss_alive():
		_stage_text = ""
		_data = null

## The bar can hide for a frame while a boss with stages falls and rises; it forgets the boss only
## once no boss is left.
func _boss_alive() -> bool:
	for boss in get_tree().get_nodes_in_group(&"boss"):
		if is_instance_valid(boss) and not bool(boss.get(&"is_dead")):
			return true
	return false

func _show_calm_frame() -> void:
	_frame.add_theme_stylebox_override(&"panel", calm_style)

func _show_enraged_frame() -> void:
	_frame.add_theme_stylebox_override(&"panel", enraged_style)
