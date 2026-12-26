@tool
extends Node3D
## The inferno map alone, to look at and walk: no run, health, towers or navmesh. It builds when the
## scene opens (in the editor too). F6: T turns the game's chase camera on and off (the mouse looks
## round with the cursor hidden, the wheel zooms; hold Alt or press Esc for the cursor, click to take
## it back), Tab shows the whole map, the wheel zooms, 1-4 show the Fortress at full, 75, 50 and 25
## percent.

const Kit := preload("res://levels/cave/cave_kit.gd")
## The game's own third-person numbers, and the rig's mouse sensitivity.
const CHASE: ChaseCameraSettings = preload("res://data/config/corridor_chase_camera.tres")
const SENSITIVITY := 0.15

var _chase := Camera3D.new()
var _orbit := ChaseCameraOrbit.new()
var _fade := ChaseCameraFade.new()
## The point the chase camera follows, smoothed behind the fox.
var _focus: Vector3
var _crosshair := CanvasLayer.new()

@onready var _scenery: Node3D = $Scenery
@onready var _camp: Node3D = $Camp
@onready var _rig: Node3D = $Rig
@onready var _camera: Camera3D = %Camera3D
@onready var _overview: Camera3D = $Overview
@onready var _player: CharacterBody3D = $PreviewPlayer

var _ground: PackedVector2Array
var _safe: Vector3


func _ready() -> void:
	# After the fox has moved, to keep it off the drop.
	process_physics_priority = 10
	_scenery.build()
	_camp.build()
	Kit.paint_glows([_scenery, _camp])
	# The preview has no run to swing the doors: leave them open.
	var doors := GateDoors.find(_camp.fortress_model)
	doors.open = 1.0
	doors.apply()
	_ground = Geometry2D.offset_polygon(PackedVector2Array(_scenery.outline()), -1.6)[0]
	_safe = _player.position
	add_child(_chase)
	_make_crosshair()


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	var at := _player.position
	if Geometry2D.is_point_in_polygon(Vector2(at.x, at.z), _ground):
		_safe = at
	else:
		_player.position = Vector3(_safe.x, at.y, _safe.z)
	_rig.position = Vector3(_player.position.x, 0.0, _player.position.z)
	if not _chase.current:
		return
	var actual := _player.global_position
	_orbit.actual_focus = actual
	_focus = _orbit.follow(_focus, actual, delta)
	_orbit.advance(delta, _focus)
	_fade.unframed = _orbit.is_unframed()
	_fade.update(_player, _orbit.get_pivot_gap(), delta, false)


func _process(_delta: float) -> void:
	if not Engine.is_editor_hint() and _chase.current and Input.is_physical_key_pressed(KEY_ALT):
		_hold_cursor(false)


func _unhandled_input(event: InputEvent) -> void:
	if Engine.is_editor_hint():
		return
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo:
		if key.physical_keycode == KEY_T:
			_set_chase(not _chase.current)
		elif key.physical_keycode == KEY_TAB:
			var overview := not _overview.current
			_set_chase(false)
			if overview:
				_overview.make_current()
		elif key.physical_keycode == KEY_ESCAPE:
			_hold_cursor(false)
		elif key.physical_keycode >= KEY_1 and key.physical_keycode <= KEY_4:
			_camp.set_damage(key.physical_keycode - KEY_1)
	var captured := Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	var motion := event as InputEventMouseMotion
	if motion != null and captured:
		_orbit.turn(motion.screen_relative, SENSITIVITY, _focus)
	var button := event as InputEventMouseButton
	if button == null or not button.pressed:
		return
	if _chase.current and button.button_index == MOUSE_BUTTON_LEFT:
		_hold_cursor(true)
		return
	var step := 0.0
	if button.button_index == MOUSE_BUTTON_WHEEL_UP:
		step = -1.0
	elif button.button_index == MOUSE_BUTTON_WHEEL_DOWN:
		step = 1.0
	if step == 0.0:
		return
	if _chase.current:
		_orbit.change_zoom(step, false, _focus)
	else:
		var active := _overview if _overview.current else _camera
		active.size = clampf(active.size + step * 2.0, 8.0, 110.0)


## Switches between the game's top-down camera and its chase camera, which starts looking east.
func _set_chase(on: bool) -> void:
	if on:
		_orbit.configure(_chase, CHASE.get_orbit_settings(), deg_to_rad(CHASE.start_yaw_deg))
		_orbit.exclude_body(_player)
		_fade.configure(CHASE.get_orbit_settings())
		_focus = _player.global_position
		_orbit.actual_focus = _focus
		_orbit.snap(_focus)
		_chase.make_current()
	else:
		_fade.restore()
		_camera.make_current()
	_hold_cursor(on)


## Hides and locks the mouse to look round with it, or gives it back.
func _hold_cursor(hold: bool) -> void:
	_crosshair.visible = hold
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if hold else Input.MOUSE_MODE_VISIBLE


## The small cross of the game's third-person view.
func _make_crosshair() -> void:
	_crosshair.visible = false
	add_child(_crosshair)
	for bar_size: Vector2 in [Vector2(16.0, 2.0), Vector2(2.0, 16.0)]:
		var bar := ColorRect.new()
		bar.color = Color(1.0, 1.0, 1.0, 0.85)
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bar.set_anchors_preset(Control.PRESET_CENTER)
		bar.offset_left = -bar_size.x * 0.5
		bar.offset_right = bar_size.x * 0.5
		bar.offset_top = -bar_size.y * 0.5
		bar.offset_bottom = bar_size.y * 0.5
		_crosshair.add_child(bar)
