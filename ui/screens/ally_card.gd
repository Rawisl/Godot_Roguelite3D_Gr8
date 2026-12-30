class_name AllyCard
extends Button
## One ally hero on the ally screen: a tall piece of rough wood with its portrait, its name, what it is for and the lives
## on its card. A hero that is not owned is dark. One picked for the next run has a gold rim and says so.

## The one layout serves the phone too, this much larger.
const PHONE_SCALE := 1.28

@export var rim_width := 6.0
@export var rim_color := Color("867e76")
@export var picked_rim_color := Color("ffc55c")
## Colour over the wood: resting, and under the mouse or with the keyboard on it.
@export var wood := Color(0.52, 0.47, 0.43)
@export var lit_wood := Color(0.86, 0.78, 0.7)
## Portrait and words of a hero that is not owned.
@export var missing_shade := Color(0.42, 0.42, 0.46)
@export var hover_scale := 1.04
## The card swells by this share when a roll brings its hero.
@export var gain_scale := 1.14

var data: AllyData

var _motion: Tween

@onready var _picture: TextureRect = %Picture
@onready var _name: Label = %Name
@onready var _role: Label = %Role
@onready var _lives: Label = %Lives
@onready var _picked: Control = %Picked
@onready var _picked_label: Label = %PickedLabel


func _ready() -> void:
	resized.connect(func() -> void: pivot_offset = size * 0.5)
	mouse_entered.connect(AudioManager.play.bind(&"menu_select"))
	for changed: Signal in [mouse_entered, mouse_exited, focus_entered, focus_exited]:
		changed.connect(_grow.bind(0.12))
	_picked_label.text = tr(&"allies.picked")
	if PhoneInput.enabled:
		_enlarge_for_phone()


func show_hero(hero: AllyData, lives: int, picked: bool) -> void:
	data = hero
	var owned := lives > 0
	_picture.texture = hero.avatar
	_name.text = tr(hero.name_key)
	_role.text = tr(AllyData.ROLE_KEYS[hero.role])
	_lives.text = UiFormat.tr_fmt(&"allies.lives", {"lives": lives}) if owned else tr(&"allies.none")
	_picked.visible = picked
	for part: Control in [_picture, _name, _role, _lives]:
		part.modulate = Color.WHITE if owned else missing_shade
	accessibility_name = "%s, %s, %s" % [_name.text, _role.text, _lives.text] + (", " + _picked_label.text if picked else "")
	var rim := picked_rim_color if picked else rim_color
	var lit := _face(rim, lit_wood)
	begin_bulk_theme_override()
	add_theme_stylebox_override(&"normal", _face(rim, wood))
	for state: StringName in [&"hover", &"pressed", &"hover_pressed", &"focus"]:
		add_theme_stylebox_override(state, lit)
	end_bulk_theme_override()


## A roll brought this hero: the card swells once.
func pop() -> void:
	if _motion != null:
		_motion.kill()
	scale = Vector2.ONE * gain_scale
	_grow(0.35)


func _grow(seconds: float) -> void:
	if _motion != null:
		_motion.kill()
	var lit := is_hovered() or has_focus(true)
	# Over its neighbours while it is larger than them.
	z_index = 1 if lit else 0
	_motion = create_tween()
	_motion.tween_property(self, ^"scale", Vector2.ONE * (hover_scale if lit else 1.0), seconds)


## Real font sizes, so the letters stay sharp on a small display.
func _enlarge_for_phone() -> void:
	custom_minimum_size *= PHONE_SCALE
	_picture.custom_minimum_size *= PHONE_SCALE
	for words: Label in [_name, _role, _lives, _picked_label]:
		words.add_theme_font_size_override(&"font_size", roundi(words.get_theme_font_size(&"font_size") * PHONE_SCALE))


func _face(rim: Color, over_wood: Color) -> ChestTile:
	var tile := ChestTile.new()
	tile.wood = over_wood
	tile.rim = rim
	tile.rim_width = rim_width
	tile.corner = 12.0
	# The same hero keeps its piece of wood.
	tile.pick = absi(hash(data.id)) % 35
	return tile
