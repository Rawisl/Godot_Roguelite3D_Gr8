extends Node
## Looks at DemonHand beside the crystal of the dark point: open demon_hand_test.tscn and press F6.
##   1 to 4 its poses, the mouse held down turns it, the wheel comes closer, Space opens and closes it.
## Pictures: godot --path . tools/dark_fall_test/demon_hand_test.tscn -- --shots <folder>

const LEVEL := preload("res://levels/dark_point/dark_point_level.tscn")
const SCALE := 4.2
## Pose, how it stands (place, degrees), heat, the eye and what it looks at.
const VIEWS: Array[Array] = [
	[&"open", Vector3(0, 3.4, -4.5), Vector3(8, 0, 0), 1.0, Vector3(3.5, 3.0, 17.0), Vector3(0, 6.6, -4)],
	[&"claw", Vector3(0, 6.5, -6.5), Vector3(26, 0, 0), 1.2, Vector3(-9.0, 1.6, 13.0), Vector3(0, 6.4, -3)],
	[&"open", Vector3(0, 3.4, -4.5), Vector3(8, 180, 0), 1.0, Vector3(5.0, 5.0, 17.0), Vector3(0, 6.6, -4)],
	[&"grip", Vector3(0, 1.0, -4.3), Vector3(20, 0, 0), 1.8, Vector3(9.0, 5.0, 11.5), Vector3(0, 3.8, -1.5)],
	[&"fist", Vector3(0, 3.4, -4.5), Vector3(4, 25, 0), 2.0, Vector3(5.0, 4.0, 14.0), Vector3(0, 5.6, -4)],
	[&"open", Vector3(0, 3.4, -4.5), Vector3(8, 90, 0), 1.0, Vector3(0.0, 5.0, 17.0), Vector3(0, 6.2, -4)],
]

var _hand: DemonHand
var _camera: Camera3D
var _pose: Dictionary = DemonHand.POSES[&"open"]
var _wanted: Dictionary = _pose
var _closing := false


func _ready() -> void:
	var level := LEVEL.instantiate()
	add_child(level)
	_hand = DemonHand.new()
	add_child(_hand)
	_camera = Camera3D.new()
	add_child(_camera)
	_view(0)
	_camera.make_current()
	var args := OS.get_cmdline_user_args()
	if "--shots" in args:
		_shots(args[args.find("--shots") + 1])


func _view(which: int) -> void:
	var view := VIEWS[which]
	_wanted = DemonHand.POSES[view[0]]
	_hand.transform = Transform3D(Basis.from_euler(view[2] * PI / 180.0).scaled(Vector3.ONE * SCALE), view[1])
	_hand.heat = view[3]
	_camera.fov = 38.0 if view[0] in [&"grip", &"fist"] else 47.0
	_camera.look_at_from_position(view[4], view[5])


func _process(delta: float) -> void:
	_pose = DemonHand.mix(_pose, _wanted, 1.0 - exp(-9.0 * delta))
	_hand.take(_pose)


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo:
		if key.keycode >= KEY_1 and key.keycode <= KEY_4:
			_view([0, 1, 3, 4][key.keycode - KEY_1])
		elif key.keycode == KEY_SPACE:
			_closing = not _closing
			_wanted = DemonHand.POSES[&"fist" if _closing else &"open"]
	var motion := event as InputEventMouseMotion
	if motion != null and motion.button_mask != 0:
		_hand.rotate_y(motion.relative.x * 0.01)
	var wheel := event as InputEventMouseButton
	if wheel != null and wheel.pressed and wheel.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		_camera.translate_object_local(Vector3(0, 0, -1.0 if wheel.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0))


func _shots(folder: String) -> void:
	set_process(false)
	var sheet := Image.create(1920, 720, false, Image.FORMAT_RGB8)
	for i in VIEWS.size():
		_view(i)
		_hand.take(_wanted)
		_camera.make_current()
		for frame in 3:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var shot := get_viewport().get_texture().get_image()
		shot.convert(Image.FORMAT_RGB8)
		shot.save_png(folder.path_join("hand_%d.png" % i))
		shot.resize(640, 360)
		sheet.blit_rect(shot, Rect2i(0, 0, 640, 360), Vector2i(i % 3 * 640, i / 3 * 360))
	sheet.save_png(folder.path_join("hand.png"))
	get_tree().quit()
