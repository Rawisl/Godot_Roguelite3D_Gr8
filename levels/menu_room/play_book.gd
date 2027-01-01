class_name PlayBook
extends Node3D
## A single parchment on the bar. Sliding both rolls exposes the map from the centre.
## Its drawing and hit targets share the flat part of the same sheet.
const METRES_PER_PIXEL := 0.001
const SIZE := Vector2(PlayBookPage.SIZE) * METRES_PER_PIXEL
const CENTRE := Vector3(0.04, 0.008, 0)

@export var open_time := 0.75

var openness := 0.0
var page_now: PlayBookPage
var _sheet := MeshInstance3D.new()
var _paper := ShaderMaterial.new()
var _rolls: Array[Node3D] = []
var _opening: Tween
var _pin := MapPin.new()


func _ready() -> void:
	var plane := PlaneMesh.new()
	plane.size = SIZE
	_sheet.mesh = plane
	_sheet.position = CENTRE
	_sheet.material_override = _paper
	_paper.shader = preload("res://levels/menu_room/map_sheet.gdshader")
	_paper.set_shader_parameter(&"light", preload("res://art/ui/play_book/map_light.webp"))
	add_child(_sheet)
	for side in 2:
		var roll := Node3D.new()
		add_child(roll)
		_rolls.append(roll)
		# The exposed ends show the inner layers of the roll.
		_cylinder(roll, 1.0, SIZE.y, Color("fce4ba"))
		_cylinder(roll, 0.94, SIZE.y + 0.004, Color("9a6938"))
		_cylinder(roll, 0.84, SIZE.y + 0.006, Color("edc588"))
		_cylinder(roll, 0.63, SIZE.y + 0.008, Color("6b4328"))
	add_child(_pin)
	_pin.hide()
	_set_open(0.0)


func _cylinder(roll: Node3D, radius: float, height: float, tone: Color) -> void:
	var cylinder := CylinderMesh.new()
	cylinder.top_radius = radius
	cylinder.bottom_radius = radius
	cylinder.height = height
	cylinder.radial_segments = 32
	cylinder.rings = 1
	var paper := StandardMaterial3D.new()
	paper.albedo_color = tone
	paper.albedo_texture = PlayBookPage.PARCHMENT
	paper.roughness = 1.0
	paper.metallic_specular = 0.0
	paper.emission_enabled = true
	paper.emission = tone * 0.18
	# The kind of lit material the room already has, see tests/test_map_warmup_runner.gd.
	paper.cull_mode = BaseMaterial3D.CULL_DISABLED
	var part := MeshInstance3D.new()
	part.mesh = cylinder
	part.material_override = paper
	part.rotation.x = PI / 2.0
	roll.add_child(part)


func wake() -> void:
	if page_now != null:
		return
	page_now = _new_page()
	_paper.set_shader_parameter(&"picture", page_now.get_viewport().get_texture())


func sleep() -> void:
	if page_now == null:
		return
	_paper.set_shader_parameter(&"picture", null)
	page_now.get_viewport().queue_free()
	page_now = null


func open(instant := false) -> void:
	_roll_to(1.0, instant)


func close(instant := false) -> void:
	_roll_to(0.0, instant)


func select_mode(choice: StringName, instant := false) -> void:
	if page_now != null:
		page_now.select_mode(choice, instant)
		_pin.go_to(to_local(point_at(PlayBookPage.PINS[page_now.choice])), instant or GameState.get_setting(&"reduced_motion", false))


func point_at(at: Vector2) -> Vector3:
	var offset := at * METRES_PER_PIXEL - SIZE * 0.5
	return to_global(CENTRE + Vector3(offset.x, 0, offset.y))


func _roll_to(target: float, instant: bool) -> void:
	if _opening != null:
		_opening.kill()
	if instant or GameState.get_setting(&"reduced_motion", false):
		_pin.visible = target >= 1.0
		_set_open(target)
		return
	_opening = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	if target < 1.0:
		_pin.pull_out()
	_opening.tween_method(_set_open, openness, target, open_time * absf(target - openness))
	if target >= 1.0:
		_opening.tween_callback(_pin.drop)


func _set_open(value: float) -> void:
	openness = value
	var radius := lerpf(0.079, 0.039, value)
	var half_width := lerpf(radius, SIZE.x * 0.5, value)
	for i in _rolls.size():
		var side := -1.0 if i == 0 else 1.0
		_rolls[i].position = CENTRE + Vector3(side * half_width, radius, 0.0)
		_rolls[i].scale = Vector3(radius, radius, 1.0)
		_rolls[i].rotation.z = -side * value * TAU * 2.5
	# Reveal a central slice of the drawing without stretching it.
	var fraction := half_width * 2.0 / SIZE.x
	_sheet.visible = value > 0.0
	_sheet.scale.x = fraction
	_paper.set_shader_parameter(&"shown", fraction)


func _new_page() -> PlayBookPage:
	var view := SubViewport.new()
	view.transparent_bg = true
	view.disable_3d = true
	view.gui_disable_input = true
	view.size_2d_override = PlayBookPage.SIZE
	view.size_2d_override_stretch = true
	# Supersample the small type when the map is foreshortened.
	var fine := clampf(get_viewport().get_visible_rect().size.y * get_viewport().get_screen_transform().get_scale().y / 900.0, 0.7, 1.4)
	view.size = Vector2i(Vector2(PlayBookPage.SIZE) * fine)
	view.render_target_update_mode = SubViewport.UPDATE_ONCE
	var page := PlayBookPage.new()
	view.add_child(page)
	add_child(view)
	return page
