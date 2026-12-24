class_name WoodBackButton
extends Button
## The Back button of every wood screen: the same plank in the same corner, bottom left. Under the mouse, or
## with the keyboard on it, it lights up like a lamp behind the plank: the wood warms, the iron bands turn to
## brass, light comes out of the gap and breathes, and the plank comes a little closer.
## The resting look is the ChestPlate of the button's own theme variation, so a screen can still choose its metal.

const STATES: Array[StringName] = [&"normal", &"hover", &"pressed", &"hover_pressed"]
## The breathing light moves in this many steps: the plank is redrawn when it takes one, not every frame.
const LIGHT_STEPS := 32.0

@export_group("Lit")
@export var lit_wood := Color(1.3, 1.2, 1.08)
@export var lit_metal := Color("d9a548")
## How much larger it gets, and the seconds it takes to light up.
@export var grow := 0.05
@export var light_time := 0.16
## The light breathes: seconds of one breath, and the share of the light that comes and goes.
@export var breath_time := 1.6
@export_range(0.0, 1.0) var breath_depth := 0.45
## How far the plank goes down when pressed.
@export var press_depth := 4.0

var _face: ChestPlate
var _rest_wood := Color.WHITE
var _rest_metal := Color.WHITE
var _rest_margins := Vector2.ZERO
var _light := 0.0
var _breath := 0.0
var _taking_look := false


func _ready() -> void:
	mouse_entered.connect(AudioManager.play.bind(&"menu_select"))
	for changed: Signal in [mouse_entered, mouse_exited, focus_entered, focus_exited, button_down, button_up, visibility_changed]:
		changed.connect(set_process.bind(true))
	_take_look()


func _notification(what: int) -> void:
	if what == NOTIFICATION_THEME_CHANGED and is_node_ready():
		_take_look()


## Copies the plate of the theme, so that this button can light up without the others.
func _take_look() -> void:
	if _taking_look:
		return
	_taking_look = true
	begin_bulk_theme_override()
	for state in STATES:
		remove_theme_stylebox_override(state)
	end_bulk_theme_override()
	var plate := get_theme_stylebox(&"normal") as ChestPlate
	if plate != null:
		_face = plate.duplicate() as ChestPlate
		_rest_wood = _face.wood
		_rest_metal = _face.metal_light
		_rest_margins = Vector2(_face.content_margin_top, _face.content_margin_bottom)
		begin_bulk_theme_override()
		for state in STATES:
			add_theme_stylebox_override(state, _face)
		end_bulk_theme_override()
	_taking_look = false
	_show_light()


func _process(delta: float) -> void:
	var lit := is_visible_in_tree() and not disabled and (is_hovered() or has_focus(true))
	var goal := 1.0 if lit else 0.0
	var still: bool = GameState.get_setting(&"reduced_motion", false) == true
	_light = move_toward(_light, goal, delta / light_time)
	_breath = fposmod(_breath + delta / breath_time, 1.0) if lit and not still else 0.0
	_show_light()
	# Once it has arrived it only goes on while it breathes.
	if _light == goal and (still or not lit):
		set_process(false)


func _show_light() -> void:
	if _face == null:
		return
	var still: bool = GameState.get_setting(&"reduced_motion", false) == true
	var share := smoothstep(0.0, 1.0, _light)
	var breath := 1.0 if still else 1.0 - breath_depth * (0.5 - 0.5 * cos(_breath * TAU))
	var shine := snappedf(share * breath, 1.0 / LIGHT_STEPS)
	var face_wood := _rest_wood.lerp(lit_wood, share)
	var down := press_depth if is_pressed() else 0.0
	pivot_offset = size * 0.5
	scale = Vector2.ONE * (1.0 if still else 1.0 + grow * share)
	if shine == _face.glow and face_wood == _face.wood and down == _face.sunk:
		return
	_face.wood = face_wood
	_face.metal_light = _rest_metal.lerp(lit_metal, share)
	_face.glow = shine
	_face.lamp = shine
	_face.sunk = down
	if _face.content_margin_top != _rest_margins.x + down:
		# The words go down with the plank. A new margin reports a change of the theme: not one to answer.
		_taking_look = true
		_face.content_margin_top = _rest_margins.x + down
		_face.content_margin_bottom = _rest_margins.y - down
		_taking_look = false
	queue_redraw()
