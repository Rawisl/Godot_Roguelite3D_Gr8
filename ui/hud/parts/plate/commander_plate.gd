class_name CommanderPlate
extends Control
## What stands over the commander's head while the camera looks from above: the name, the swings toward the sword's last
## blow, the HP with the level in a gold diamond at its left end, and the steps of the passive cards that gather some;
## over the name a ring for the dragon and one for Ma Kiếm's units. The panel at the top left of the screen stays as it
## is. Everything comes from EventBus; of the commander it only reads where it stands. The third-person view has no room
## for it and hides it. The shapes of all its pieces (PlatePart) are drawn here, as one draw call.

const SWORD_PALETTES := preload("res://art/vfx/sword_palettes.gd").DEFAULTS
const STEPS := preload("res://ui/hud/parts/plate/plate_steps.tscn")
## Below this share of the HP the bar warns, as the panel at the top left does.
@export var commander_stats: CharacterStats = preload("res://data/config/commander_stats.tres")
## Metres over the commander's feet its lower edge stands, and pixels above that.
@export var head := 1.95
@export var gap := 8.0
## Pixels a metre takes on screen at which it has its full size, and the least and most it scales to.
@export var whole_at := 74.0
@export var least_scale := 0.72
@export var most_scale := 1.15
## A name too long for its row is written smaller, down to this size; past that it ends in dots.
@export var least_name_size := 14
## Where the middle of the level's diamond lies along the HP, from its left end.
@export var level_at := -7.0
## Pictures of the cards it has a row for; a card without one shows its cells alone.
@export var card_icons: Dictionary[StringName, Texture2D] = {}
## Cards whose row is big and bright, in a colour of its own here, and bursts with every kill (PlateSteps.make_loud).
## Kill Streak's own orange goes under on the sandy ground.
@export var loud_colors: Dictionary[StringName, Color] = {&"kill_streak": Color("#ff1f8f")}

var _from_above := true
var _alive := true
var _intro := false
var _rows: Dictionary[StringName, PlateSteps] = {}
var _placed := false
var _name_size := 0

@onready var _box: VBoxContainer = $Box
@onready var _name: Label = %Name
@onready var _hp: PlateHpBar = %Hp
@onready var _slashes: PlateSlashes = %Slashes
@onready var _cards: VBoxContainer = %Cards
@onready var _calls: HBoxContainer = %Calls
@onready var _level: PlateLevel = %Level


func _ready() -> void:
	# After the camera has moved, so it does not trail the commander by a frame.
	process_priority = 100
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_name_size = _name.get_theme_font_size(&"font_size")
	_tell_name()
	_name.resized.connect(_fit_name)
	for call: Control in _calls.get_children():
		call.visibility_changed.connect(_fit_calls)
	_fit_calls()
	for piece: PlatePart in [_level, _hp, _slashes] + _calls.get_children():
		_take_in(piece)
	# A row that comes or goes moves the bars after _process: placed again before they are drawn, they do not jump.
	_box.sort_children.connect(_place)
	_on_weapon_equipped(&"sword_base")
	EventBus.commander_hp_changed.connect(_on_hp_changed)
	EventBus.commander_died.connect(_set_alive.bind(false))
	EventBus.commander_revived.connect(_set_alive.bind(true))
	EventBus.weapon_equipped.connect(_on_weapon_equipped)
	EventBus.card_steps_changed.connect(_on_card_steps_changed)
	EventBus.camera_view_changed.connect(_on_view_changed)
	EventBus.camera_frame_changed.connect(_on_frame_changed)
	EventBus.run_started.connect(_on_run_started)
	# The commander, its sword and the camera may have been there first.
	var run_state := get_tree().get_first_node_in_group(&"run_state") as RunState
	if run_state != null:
		_on_weapon_equipped(run_state.equipped_weapon)
	var rig := get_tree().get_first_node_in_group(&"camera_rig") as CameraRig
	if rig != null:
		_on_view_changed(rig.get_view())


func _process(_delta: float) -> void:
	_place()


## Its shapes are drawn with the rest from now on.
func _take_in(piece: PlatePart) -> void:
	piece.painted.connect(queue_redraw)
	piece.item_rect_changed.connect(queue_redraw)
	piece.visibility_changed.connect(queue_redraw)


## Every piece in one mesh, the level last: it lies over the end of the HP.
func _draw() -> void:
	var mesh := WoodMesh.new(get_canvas_item())
	var pieces: Array[Node] = _calls.get_children() + _cards.get_children()
	pieces.append_array([_slashes, _hp, _level])
	var here := get_global_transform().affine_inverse()
	for piece: PlatePart in pieces:
		if piece.is_visible_in_tree() and not piece.is_queued_for_deletion():
			mesh.stamp(piece.shapes, here * piece.get_global_transform() * piece.place, Color(1.0, 1.0, 1.0, piece.modulate.a))
	mesh.flush()


## Shows it for whatever the commander's HP is now.
func _on_hp_changed(hp: int, max_hp: int) -> void:
	_set_alive(hp > 0)
	_hp.set_hp(hp, max_hp, max_hp > 0 and hp < max_hp * commander_stats.commander_low_hp_warning_pct)


func _on_run_started() -> void:
	_tell_name()
	_hp.reset()
	_slashes.reset()
	_set_alive(true)


func _tell_name() -> void:
	_name.text = AuthService.display_name if not AuthService.display_name.is_empty() else tr(&"hud.commander")
	_fit_name()


## The name has all the room its row leaves beside the strokes, and is written as big as that allows.
func _fit_name() -> void:
	var font := _name.get_theme_font(&"font")
	var written := _name_size
	while written > least_name_size and font.get_string_size(_name.text, HORIZONTAL_ALIGNMENT_LEFT, -1, written).x > _name.size.x:
		written -= 1
	if written != _name.get_theme_font_size(&"font_size"):
		_name.add_theme_font_size_override(&"font_size", written)


## The row over the name takes room only while something is called up.
func _fit_calls() -> void:
	_calls.visible = _calls.get_children().any(func(call: Control) -> bool: return call.visible)


func _set_alive(alive: bool) -> void:
	_alive = alive


func _on_view_changed(view: StringName) -> void:
	_from_above = view != &"THIRD_PERSON"


func _on_frame_changed(frame: StringName) -> void:
	_intro = frame == &"BOSS_INTRO"


func _on_weapon_equipped(weapon_id: StringName) -> void:
	var palette: SkillPalette = SWORD_PALETTES.get(weapon_id, SWORD_PALETTES[&"sword_base"])
	_slashes.set_colors(palette.band, palette.rim)


func _on_card_steps_changed(card_id: StringName, steps: int, most: int, time_share: float, color: Color) -> void:
	if most <= 0:
		if _rows.has(card_id):
			_rows[card_id].queue_free()
			_rows.erase(card_id)
			queue_redraw()
		return
	if not _rows.has(card_id):
		var made := STEPS.instantiate() as PlateSteps
		made.name = String(card_id).to_pascal_case()
		_cards.add_child(made)
		_take_in(made)
		made.set_icon(card_icons.get(card_id))
		if loud_colors.has(card_id):
			made.make_loud()
		_rows[card_id] = made
	_rows[card_id].show_steps(steps, most, time_share, loud_colors.get(card_id, color))


## Over the commander's head on screen; hidden while that point is behind the camera or the view is another.
func _place() -> void:
	var commander := get_tree().get_first_node_in_group(&"commander") as Node3D
	var camera := get_viewport().get_camera_3d()
	if not _from_above or not _alive or _intro or commander == null or camera == null:
		visible = false
		return
	var over := commander.global_position + Vector3.UP * head
	visible = not camera.is_position_behind(over)
	if not visible:
		return
	var at := camera.unproject_position(over)
	var metre := camera.unproject_position(over + camera.global_basis.x).distance_to(at)
	var by := clampf(metre / whole_at, least_scale, most_scale)
	scale = Vector2.ONE * by
	_level.position = _hp.position + Vector2(level_at, _hp.size.y * 0.5) - _level.size * 0.5
	# The foot of its last row: the box itself keeps the height it had when a row goes.
	position = (at + Vector2(-_box.size.x * 0.5, -_cards.get_rect().end.y - gap) * by).round()
