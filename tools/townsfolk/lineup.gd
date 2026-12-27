extends Node3D
## The townsfolk side by side, to look them over. Open lineup.tscn and press F6.
## Back row: the people with a look of their own. In front: a row of workers and one of soldiers for
## each company colour, drawn at random.
##   R  draw new workers and soldiers
##   H  children smile with their eyes shut
##   A / D, wheel  walk along the rows and come closer

const PER_ROW := 8
const GAP := 1.5

var _camera := Camera3D.new()
var _passers := Node3D.new()
var _children: Array[Node3D] = []
var _rng := RandomNumberGenerator.new()
var _happy := false


func _ready() -> void:
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("#5a4a3c")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("#b9aebc")
	var world := WorldEnvironment.new()
	world.environment = environment
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40, 25, 0)
	sun.light_color = Color("#ffe2bb")
	add_child(sun)
	_camera.fov = 40
	_camera.position = Vector3(0, 4.2, 12.5)
	_camera.rotation_degrees = Vector3(-15, 0, 0)
	add_child(_camera)
	add_child(_passers)

	var index := 0
	var named: Array = Townsfolk.REGULARS + [Townsfolk.VETERAN] + Townsfolk.CHILDREN
	for entry: Dictionary in named:
		var model := _stand(self, entry.look, entry.scale, _place(index, named.size(), 0))
		if entry in Townsfolk.CHILDREN:
			_children.append(model)
		var label := Label3D.new()
		label.text = entry.name
		label.font = DialogueBalloon.BODY
		label.font_size = 36
		label.outline_size = 10
		label.pixel_size = 0.006
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.position = model.position + Vector3(0, 2.3, 0)
		add_child(label)
		index += 1
	_draw_passers()


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo:
		match key.physical_keycode:
			KEY_R:
				_draw_passers()
			KEY_H:
				_happy = not _happy
				for model in _children:
					TownLooks.set_happy(model, _happy)
	var wheel := event as InputEventMouseButton
	if wheel != null and wheel.pressed:
		if wheel.button_index == MOUSE_BUTTON_WHEEL_UP:
			_camera.position -= _camera.basis.z
		elif wheel.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_camera.position += _camera.basis.z


func _process(delta: float) -> void:
	var side := float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A))
	_camera.position.x += side * delta * 5.0


func _draw_passers() -> void:
	for old in _passers.get_children():
		old.queue_free()
	for i in PER_ROW:
		_stand(_passers, TownLooks.random(_rng), 0.73, _place(i, PER_ROW, 1))
	var kits: Array = [[["sword", "right"], ["shield_square", "left"]], [["sword", "right"], ["shield_round", "left"]],
			[["bow", "left"]], [["axe", "right"], ["shield_badge", "back"]], []]
	for row in TownLooks.COMPANY.size():
		for i in PER_ROW:
			var look := TownLooks.soldier(_rng, TownLooks.COMPANY[row])
			look.gear = kits[i % kits.size()]
			_stand(_passers, look, 0.75, _place(i, PER_ROW, row + 2))


func _stand(under: Node3D, look: Dictionary, size: float, at: Vector3) -> Node3D:
	var model := TownLooks.build(look)
	model.scale = Vector3.ONE * size
	model.position = at
	under.add_child(model)
	(model.get_node(^"AnimationPlayer") as AnimationPlayer).play(&"Idle_A")
	return model


func _place(index: int, count: int, row: int) -> Vector3:
	return Vector3((index - (count - 1) * 0.5) * GAP, 0, row * 2.0 - 2.0)
