extends CanvasLayer
## The gate gives way on the frozen battlefield: two blows of a ram, the doors burst and the town is
## sacked (TownSack: the battle's own enemies, garrison and townsfolk), then the quarter behind the
## wall burns. The camera follows: the gate, the soldiers falling, the townsfolk one by one, the
## whole quarter. RunOutro follows it before the run summary. The skip button, or Esc, Space or
## Enter, goes to the end.
const SKIP_BUTTON := preload("res://ui/screens/parts/skip_button.gd")
const SKIP_KEYS: Array[Key] = [KEY_ESCAPE, KEY_SPACE, KEY_ENTER, KEY_KP_ENTER]
## Keys held in the fight do not skip what has only just begun.
const SKIP_AFTER := 1.0

## Real seconds into the film.
const TRAVEL_SECONDS := 2.0
const RAMS: Array[float] = [2.1, 2.8]
const RAM_SECONDS := 0.3
const BURST_AT := 3.5
const BURST_SECONDS := 0.75
const HORN_AT := 0.2
const MARCH_AT := 3.8
## Sounds long enough to run into the result screen after a skip.
const LONG_SOUNDS: Array[StringName] = [&"war_horn", &"horde_march", &"invader_roar", &"defeat_drums"]
const ROAR_AT := 4.1
## The camera: to the soldiers, then a cut to one of the townsfolk and to another, then back over
## the quarter.
const CLASH_FROM := 4.3
const CLASH_SECONDS := 1.1
const FOLK_FROM := 9.0
const FOLK_EACH := 1.6
const TOWN_FROM := 12.2
const TOWN_SECONDS := 1.6
const RAZE_AT := 12.6
const END_SECONDS := 15.0
## The sack is stepped no coarser than this.
const SACK_STEP := 1.0 / 30.0
const FADE_SECONDS := 0.9

## Both shots in the model's space: what is looked at, from which way, and how much is in view.
const GATE_TARGET := Vector3(-2.0, 1.4, 0.0)
const GATE_FROM := Vector3(16.0, 9.5, 3.5)
const GATE_SIZE := 14.0
## The quarter from the angle its own camera takes (CameraRig town_pitch, town_yaw).
const TOWN_TARGET := Vector3(-12.0, 0.8, 0.0)
const TOWN_PITCH := -45.0
const TOWN_YAW := 20.0
const TOWN_SIZE := 20.0
## The close shots: how much is in view, how steeply, and the sides tried, best first.
const CLASH_SIZE := 9.0
const FOLK_SIZE := 6.6
const CREEP := 0.9
const CLOSE_PITCH := -34.0
const CLASH_YAWS: Array = [-45.0, 45.0, -20.0, -75.0, 20.0]
const FOLK_YAWS: Array = [50.0, -40.0, 15.0, 85.0, -75.0]
const CAMERA_DISTANCE := 34.0

## Whether the film ends in black, for a run that leaves from here without a RunOutro.
var ends_black := true
## Real seconds played.
var time := 0.0

var _model: Node3D
var _camera: Camera3D
var _from_transform: Transform3D
var _from_size := 22.0
var _dim: ColorRect
var _gate: GateDoors
var _damage_fx: Array[Node] = []
## The town being sacked.
var _sack: TownSack
## Close shots after the breach: {from, blend, view, size}.
var _shots: Array[Dictionary] = []
## The commander kneeling on the field, which the raiders go round; null for none.
var _kneeling: Node3D
var _events: Array[Array] = []
var _shake := 0.0
var _playing := false
## A skipped film does not sound everything it jumped over at once.
var _hushed := false


func play(fortress: Node3D) -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 60
	var battlefield := get_parent()
	# The fires go on burning over the paused battle.
	_damage_fx = get_tree().get_nodes_in_group(FortressDamageFx.GROUP)
	for fx: FortressDamageFx in _damage_fx:
		fx.process_mode = Node.PROCESS_MODE_ALWAYS
	for node in battlefield.find_children("*", "CanvasLayer", true, false):
		if node != self:
			(node as CanvasLayer).hide()
	# It keeps running while paused and would fade the fortress for a commander standing behind it.
	for manager in battlefield.find_children("*", "OcclusionManager", true, false):
		(manager as OcclusionManager).enabled = false
	_dim = ColorRect.new()
	add_child(_dim)
	_dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_dim.color = Color(0.0, 0.0, 0.0, 0.0)
	_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var reduced_motion: bool = GameState.get_setting(&"reduced_motion", false) == true
	if reduced_motion or not is_instance_valid(fortress):
		if not ends_black:
			return
		var fade := create_tween().set_ignore_time_scale(true)
		fade.tween_property(_dim, "color:a", 1.0, FADE_SECONDS)
		await fade.finished
		return
	_model = fortress
	# A run abandoned from the Hazard room left the arena hidden.
	(_model.get_parent() as Node3D).show()
	_gate = (_damage_fx[0] as FortressDamageFx).gate if not _damage_fx.is_empty() else GateDoors.find(_model)
	# The film starts on a shut gate, wherever the commander left it.
	if _gate != null:
		_gate.open = 0.0
		_gate.apply()
	# A pat under way would hold the commander's paw out while it kneels.
	for found in battlefield.find_children("*", "TownPat", true, false):
		(found as TownPat).stop()
	_add_camera()
	_add_skip_button()
	# The commander turns to the gate, lets the sword fall and kneels until the film ends.
	var kneel := CommanderDefeatKneel.play(get_tree(), _model.global_transform * GATE_TARGET)
	_kneeling = kneel.get_parent() as Node3D if kneel != null else null
	_take_the_town()
	_events = [
		[HORN_AT, _sound.bind(&"war_horn")], [RAMS[0], _sack.alarm], [RAMS[0], _ram], [RAMS[1], _ram], [BURST_AT, _burst],
		[MARCH_AT, _sound.bind(&"horde_march")], [ROAR_AT, _sound.bind(&"invader_roar")], [RAZE_AT, _raze],
	]
	_playing = true
	while _playing and time < END_SECONDS:
		await get_tree().process_frame
		# The run was left while the film played.
		if not is_inside_tree() or not is_instance_valid(_model):
			return
		_advance(get_process_delta_time() / maxf(Engine.time_scale, 0.001))
	_playing = false
	if is_instance_valid(_camera):
		_camera.h_offset = 0.0
		_camera.v_offset = 0.0


## To the end: everything that was to happen has happened.
func skip() -> void:
	if not _playing:
		return
	_hushed = true
	for id in LONG_SOUNDS:
		AudioManager.stop_sound(id)
	_advance(maxf(0.0, (END_SECONDS - FADE_SECONDS if ends_black else END_SECONDS) - time), true)


## The run is over: no key or pad reaches the battlefield. The pointer is left for the skip button.
func _input(event: InputEvent) -> void:
	if event is InputEventKey:
		var key := event as InputEventKey
		if key.pressed and not key.echo and time >= SKIP_AFTER and key.physical_keycode in SKIP_KEYS:
			skip()
		get_viewport().set_input_as_handled()
	elif event is InputEventJoypadButton:
		get_viewport().set_input_as_handled()


func _advance(delta: float, skipped := false) -> void:
	time += delta
	while not _events.is_empty() and time >= float(_events[0][0]):
		(_events.pop_front()[1] as Callable).call()
	if _gate != null:
		_gate.jolt = 0.0
		for at in RAMS:
			if time >= at and time < at + RAM_SECONDS:
				_gate.jolt = sin((time - at) / RAM_SECONDS * PI)
		_gate.burst = clampf((time - BURST_AT) / BURST_SECONDS, 0.0, 1.0)
		_gate.apply()
	if skipped:
		_sack.hurry(delta)
	else:
		# Slow frames still play it step by step.
		var left := delta
		while left > 0.0:
			_sack.advance(minf(left, SACK_STEP))
			left -= SACK_STEP
	_move_camera(delta)
	if ends_black:
		_dim.color.a = smoothstep(END_SECONDS - FADE_SECONDS, END_SECONDS, time)


func _ram() -> void:
	_shake = 0.5
	_sound(&"gate_ram")
	_spray(Vector3(-1.6, 2.2, 0.0), FortressFxParts.puff(0.32, FortressFxParts.GATE_DUST), 24, 3.0, Vector3(0.0, -2.0, 0.0))


func _burst() -> void:
	_shake = 1.0
	_sound(&"gate_burst")
	# The battle's music gives way to the drums.
	AudioManager.play_music(null)
	_sound(&"defeat_drums")
	for fx: FortressDamageFx in _damage_fx:
		fx.breach()
	_spray(Vector3(-0.4, 1.6, 0.0), FortressFxParts.puff(0.32, FortressFxParts.GATE_DUST), 90, 6.0, Vector3(0.0, -2.0, 0.0))
	var splinters := FortressFxParts.block(Vector3(0.5, 0.09, 0.14), FortressFxParts.GATE_TIMBER)
	if not _damage_fx.is_empty() and (_damage_fx[0] as FortressDamageFx).metal:
		splinters = (_damage_fx[0] as FortressDamageFx).chip_mesh()
	_spray(Vector3(-0.4, 2.0, 0.0), splinters, 34, 8.0, Vector3(0.0, -12.0, 0.0))
	var chips: BoxMesh = (_damage_fx[0] as FortressDamageFx).chip_mesh() if not _damage_fx.is_empty() \
			else FortressFxParts.block(Vector3(0.34, 0.24, 0.3))
	_spray(Vector3(-0.6, 3.4, 0.0), chips, 18, 4.0,
			Vector3(0.0, -12.0, 0.0))
	_sack.breach()
	_plan_shots()


## Takes over everyone on the field and in the town. Done as the film opens, so that building the
## ways through the town does not hitch a blow on the gate.
func _take_the_town() -> void:
	var folk: Townsfolk = null
	for found in get_parent().find_children("*", "Townsfolk", true, false):
		folk = found as Townsfolk
	_sack = TownSack.new()
	_model.get_parent().add_child(_sack)
	_sack.setup(_model, TownArea.find(get_tree()), folk, get_tree().get_nodes_in_group(&"enemy"),
			_kneeling.global_position if is_instance_valid(_kneeling) else Vector3.INF,
			_camera.is_position_in_frustum if is_instance_valid(_camera) else Callable())


## Where the camera goes once the doors are down, from what the sack means to do.
func _plan_shots() -> void:
	_shots.clear()
	var clash: Vector3 = _sack.clashes[0] if not _sack.clashes.is_empty() else _sack.at_gate(-9.0, 0.0)
	_shots.append({"from": CLASH_FROM, "blend": CLASH_SECONDS, "size": CLASH_SIZE,
			"view": _close_view(clash, CLASH_YAWS)})
	# One of the townsfolk, then the one furthest from them.
	var folk: Array[Vector3] = []
	if not _sack.huddles.is_empty():
		var first := _sack.huddles[0]
		folk.append(first)
		var far := first
		for spot in _sack.huddles:
			if spot.distance_to(first) > far.distance_to(first):
				far = spot
		if far != first:
			folk.append(far)
	for i in folk.size():
		_shots.append({"from": FOLK_FROM + i * FOLK_EACH, "blend": 0.0, "size": FOLK_SIZE,
				"view": _close_view(folk[i], FOLK_YAWS)})


func _close_view(at: Vector3, yaws: Array) -> Transform3D:
	var yaw := _sack.best_view(at, CLOSE_PITCH, yaws)
	var tilt := Basis.from_euler(Vector3(deg_to_rad(CLOSE_PITCH), yaw, 0.0))
	var target := at + Vector3.UP * 0.8
	return Transform3D(Basis.IDENTITY, target + tilt * Vector3.BACK * CAMERA_DISTANCE).looking_at(target)


func _raze() -> void:
	for fx: FortressDamageFx in _damage_fx:
		fx.raze()


func _sound(id: StringName) -> void:
	if not _hushed:
		EventBus.sfx_requested.emit(id, Vector3.ZERO, -1)


func _add_camera() -> void:
	var previous := get_viewport().get_camera_3d()
	_camera = Camera3D.new()
	_model.get_parent().add_child(_camera)
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_from_transform = _gate_view()
	_from_size = GATE_SIZE
	if previous != null:
		_from_transform = previous.global_transform
		# A chase camera is in perspective and has no size to start from.
		if previous.projection == Camera3D.PROJECTION_ORTHOGONAL:
			_from_size = previous.size
		_camera.environment = previous.environment
		_camera.far = previous.far
	_camera.global_transform = _from_transform
	_camera.size = _from_size
	_camera.make_current()


func _gate_view() -> Transform3D:
	return _view(GATE_TARGET, GATE_FROM.normalized())


func _town_view() -> Transform3D:
	var tilt := Basis.from_euler(Vector3(deg_to_rad(TOWN_PITCH), deg_to_rad(TOWN_YAW), 0.0))
	return _view(TOWN_TARGET, tilt * Vector3.BACK)


func _view(target: Vector3, from: Vector3) -> Transform3D:
	var at := _model.global_transform * target
	return Transform3D(Basis.IDENTITY, at + from * CAMERA_DISTANCE).looking_at(at)


func _move_camera(delta: float) -> void:
	if not is_instance_valid(_camera):
		return
	if time < TRAVEL_SECONDS:
		var in_way := smoothstep(0.0, TRAVEL_SECONDS, time)
		_camera.global_transform = _from_transform.interpolate_with(_gate_view(), in_way)
		_camera.size = lerpf(_from_size, GATE_SIZE, in_way)
	else:
		# A slow push in on the gate, then the close shots, each creeping in, then out over the
		# quarter.
		var view := _gate_view()
		var size := GATE_SIZE - 1.5 * smoothstep(TRAVEL_SECONDS, CLASH_FROM, time)
		for i in _shots.size():
			var shot := _shots[i]
			if time < float(shot.from):
				break
			var until: float = _shots[i + 1].from if i + 1 < _shots.size() else TOWN_FROM
			var held: float = float(shot.size) - CREEP * smoothstep(float(shot.from), until, time)
			var blend: float = smoothstep(float(shot.from), float(shot.from) + float(shot.blend), time) \
					if float(shot.blend) > 0.0 else 1.0
			view = view.interpolate_with(shot.view, blend)
			size = lerpf(size, held, blend)
		var to_town := smoothstep(TOWN_FROM, TOWN_FROM + TOWN_SECONDS, time)
		_camera.global_transform = view.interpolate_with(_town_view(), to_town)
		_camera.size = lerpf(size, TOWN_SIZE, to_town)
	_shake = maxf(0.0, _shake - delta * 1.6)
	var strength: float = clampf(float(GameState.get_setting(&"screen_shake", 1.0)), 0.0, 1.0) * _shake
	_camera.h_offset = sin(time * 71.0) * 0.3 * strength
	_camera.v_offset = sin(time * 53.0) * 0.22 * strength


func _add_skip_button() -> void:
	var button: BaseButton = SKIP_BUTTON.new()
	add_child(button)
	button.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	button.offset_left = -104.0
	button.offset_top = -104.0
	button.offset_right = -32.0
	button.offset_bottom = -32.0
	button.pressed.connect(skip)


## A one-off spray at a point of the model, mostly out into the quarter.
func _spray(at: Vector3, mesh: Mesh, amount: int, speed: float, gravity: Vector3) -> void:
	var spray := CPUParticles3D.new()
	spray.emitting = false
	spray.one_shot = true
	spray.explosiveness = 0.92
	spray.amount = amount
	spray.lifetime = 1.2
	spray.mesh = mesh
	spray.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	spray.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	spray.emission_box_extents = Vector3(0.3, 1.0, 1.4)
	spray.direction = Vector3(-1.0, 0.45, 0.0)
	spray.spread = 55.0
	spray.initial_velocity_min = speed * 0.35
	spray.initial_velocity_max = speed
	spray.gravity = gravity
	spray.angle_min = -180.0
	spray.angle_max = 180.0
	spray.scale_amount_min = 0.6
	spray.scale_amount_max = 1.5
	_model.get_parent().add_child(spray)
	spray.process_mode = Node.PROCESS_MODE_ALWAYS
	spray.global_position = _model.global_transform * at
	spray.emitting = true
