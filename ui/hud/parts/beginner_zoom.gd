class_name BeginnerZoom
extends Control
## Shows how a HUD bar changed (BeginnerRun.bar_shown): the bar comes to the middle of the screen,
## enlarged over a dim, shows the HP it had, fills up to the HP it has and goes back to its place.
## The game pauses meanwhile. A bar that is not enlarged only gets a ring that breathes round it.

## Width the enlarged bar takes, as a share of the screen.
@export var zoom_width := 0.5
@export var move_time := 0.4
@export var hold_before := 0.45
@export var fill_time := 1.0
@export var hold_after := 0.7
## Colour of the ring round a bar that is not enlarged. Palette `beginner_light`.
@export var ring_color := Color("#ffc83d")
@export var fortress_bar: Control
@export var commander_status: Control
## Shows how to get more potions once the potion handed over was drunk.
@export var first_action: FirstAction

var _run: BeginnerRun
var _motion: Tween
## The bar moved, with what it had before: position, scale, z_index and whether its number showed.
var _moved: Control
var _home := {}
## The bar a ring breathes round, and until when in real time.
var _ringed: Control
var _ring_until := -INF
var _reduced_motion := false

@onready var _dim := %Dim as ColorRect


func _ready() -> void:
	hide()
	set_process(false)
	_run = BeginnerRun.find(get_tree())
	if _run == null:
		return
	_reduced_motion = GameState.get_setting(&"reduced_motion", false) == true
	_run.bar_shown.connect(_on_bar_shown, CONNECT_DEFERRED)


## Freed midway, as the run is left, it never reaches _put_back: its hold is given back here.
func _exit_tree() -> void:
	if _moved != null:
		TimeManager.release_pause(TimeManager.REASON_GUIDE)


func _on_bar_shown(bar: StringName, zoom: bool, before: int, after: int, max_hp: int) -> void:
	var holder := fortress_bar if bar == &"fortress" else commander_status
	if holder == null or not holder.is_visible_in_tree():
		_after(bar)
		return
	if not zoom or _moved != null:
		_ringed = holder
		_ring_until = TimeManager.real_time + _run.data.bar_zoom_time
		_dim.modulate.a = 0.0
		show()
		set_process(true)
		return
	_zoom(holder, bar, before, after, max_hp)


func _zoom(holder: Control, bar: StringName, before: int, after: int, max_hp: int) -> void:
	var hp_bar := holder.get_node(^"%Bar") as HpBar
	_moved = holder
	_home = {"position": holder.position, "scale": holder.scale, "z": holder.z_index,
			"number": hp_bar.always_show_value}
	TimeManager.request_pause(TimeManager.REASON_GUIDE)
	show()
	holder.z_index = z_index + 1
	hp_bar.always_show_value = true
	# The bar starts again from the HP it had, without the pale trail of a loss.
	hp_bar.reset()
	hp_bar.set_hp(before, max_hp)
	var screen := holder.get_parent_control().size
	var enlarged := Vector2.ONE * screen.x * zoom_width / holder.size.x
	var middle := screen * 0.5 - holder.size * enlarged * 0.5
	var move := 0.0 if _reduced_motion else move_time
	_dim.modulate.a = 0.0
	_motion = create_tween().set_ignore_time_scale().set_parallel()
	_motion.tween_property(_dim, "modulate:a", 1.0, move)
	_motion.tween_property(holder, "position", middle, move).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_motion.tween_property(holder, "scale", enlarged, move).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_motion.chain().tween_interval(hold_before)
	_motion.chain().tween_method(func(hp: float) -> void: hp_bar.set_hp(roundi(hp), max_hp),
			float(before), float(after), fill_time).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_motion.chain().tween_interval(hold_after)
	_motion.chain().tween_property(_dim, "modulate:a", 0.0, move)
	_motion.parallel().tween_property(holder, "position", _home.position, move).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_motion.parallel().tween_property(holder, "scale", _home.scale, move).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_motion.chain().tween_callback(_put_back.bind(bar))


func _put_back(bar: StringName) -> void:
	var hp_bar := _moved.get_node(^"%Bar") as HpBar
	_moved.position = _home.position
	_moved.scale = _home.scale
	_moved.z_index = _home.z
	hp_bar.always_show_value = _home.number
	_moved = null
	hide()
	TimeManager.release_pause(TimeManager.REASON_GUIDE)
	_after(bar)


func _after(bar: StringName) -> void:
	if bar == &"hero" and first_action != null:
		first_action.show_more_potions()


func _process(_delta: float) -> void:
	queue_redraw()
	if TimeManager.real_time >= _ring_until:
		_ringed = null
		set_process(false)
		if _moved == null:
			hide()


func _draw() -> void:
	if _ringed == null:
		return
	var rect := get_global_transform().affine_inverse() * _ringed.get_global_rect()
	var breath := 0.5 + 0.5 * sin(TimeManager.real_time * TAU * 1.2)
	var box := StyleBoxFlat.new()
	box.draw_center = false
	box.set_border_width_all(4)
	box.set_corner_radius_all(10)
	box.border_color = Color(ring_color, 0.55 + 0.45 * breath)
	box.shadow_color = Color(ring_color, 0.35 * breath)
	box.shadow_size = 12
	draw_style_box(box, rect.grow(6.0 + 3.0 * breath))
