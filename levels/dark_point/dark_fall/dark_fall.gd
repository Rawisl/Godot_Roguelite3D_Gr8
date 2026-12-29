class_name DarkFall
extends CanvasLayer
## The dark point is lost, over the frozen battle: the dark closes in, the eye of the map's comic opens in it, and a hand
## as big as a house comes out from under that eye, through the barrier, tears the crystal off its foot and crushes it.
## GameState plays it for DarkPointGame, as DefeatOutro is for the maps with a gate. Seen alone in tools/dark_fall_test. The skip button, or
## Esc, Space or Enter, goes to the end.

const ShardMeshes := preload("res://levels/dark_point/dark_fall/shard_meshes.gd")
## The model the crystal and its loose shards are in, and their names there.
const CORE := preload("res://contents/assets/environment/dark_point/crystal_core.glb")
const CORE_CRYSTAL := &"Core_Crystal"
const CORE_SHARDS: Array[StringName] = [&"Core_Shard_A", &"Core_Shard_B"]
const BARRIER := preload("res://art/shaders/dark_fall_barrier.gdshader")
const CRYSTAL := preload("res://art/shaders/dark_fall_crystal.gdshader")
const DARK := preload("res://art/shaders/dark_fall_dark.gdshader")
const EYE := preload("res://art/shaders/dark_fall_eye.gdshader")
const FLASH := preload("res://art/shaders/dark_fall_flash.gdshader")
const SKIP_BUTTON := preload("res://ui/screens/parts/skip_button.gd")
const SKIP_KEYS: Array[Key] = [KEY_ESCAPE, KEY_SPACE, KEY_ENTER, KEY_KP_ENTER]
## Keys held in the fight do not skip what has only just begun.
const SKIP_AFTER := 1.0
const SOUNDS: Dictionary[StringName, AudioStream] = {
	&"blow": preload("res://audio/sfx/defeat/gate_ram.wav"),
	&"glass": preload("res://audio/sfx/brood_queen/ward_hit.wav"),
	&"burst": preload("res://audio/sfx/brood_queen/ward_break.wav"),
	&"shatter": preload("res://audio/sfx/skills/ice_shatter.ogg"),
	&"void": preload("res://audio/sfx/hierophant/void_crack.ogg"),
	&"roar": preload("res://audio/sfx/defeat/horde_roar.wav"),
	&"crack": preload("res://audio/sfx/skills/ice_crumble.ogg"),
	&"end": preload("res://audio/sfx/boss_break/break_crystal.ogg"),
	&"drums": preload("res://audio/sfx/defeat/defeat_drums.wav"),
}

## Real seconds into the film.
const TRAVEL_SECONDS := 1.5
const EYE_AT := 1.35
const REACH_AT := 2.15
## Its claws strike the barrier, then go through.
const BLOW_AT := 2.7
const BURST_AT := 3.35
const GRAB_AT := 3.85
const CRACKS: Array[float] = [4.35, 4.95, 5.45]
## The crystal leaves its foot.
const TEAR_AT := 4.35
## It goes quiet, then the hand shuts.
const HUSH_AT := 5.75
const END_AT := 6.1
const BACK_AT := 6.75
const SHUT_AT := 7.75
const END_SECONDS := 8.4

## Metres up the dome the two foremost claws strike it at.
const BLOW_HEIGHTS: Array[float] = [3.9, 3.1]
## The colours of the dome of light, blue and red: it can be red as the run is lost (RingGate).
const CURTAIN_COLORS: Array[StringName] = [&"wall_color", &"line_color", &"shut_wall_color", &"shut_line_color",
		&"shut_crest_color", &"open_crest_color",
		&"hit_color", &"crack_color", &"last_crack_color"]
## Degrees of the view: down from the level.
const PITCH := 6.0
const ROUND := 10.0
## Degrees at least between the crystal and the commander before or behind it.
const ASIDE := 32.0
const FOV := 44.0
## What is in view from top to bottom, in metres, at the barrier and at the crystal.
const WIDE := 11.5
const CLOSE := 8.0
const FOCUS := Vector3(0.0, 3.6, 0.0)

## In the space of the view: x to its right, z toward it.
const EYE_PLACE := Vector3(2.5, 10.6, -30.0)
const EYE_SIZE := Vector2(43.0, 21.5)
const HAND_SIZE := 2.6
## The way the arm points, out of the dark behind the crystal: here from the left, as the right hand of one who faces
## the view. _side turns it round.
const HAND_WAY := Vector3(0.66, -0.30, 0.69)
## Middle of the crystal, and what of the hand comes to lie on it: palms wide from the wrist.
const HELD := Vector3(0.0, 2.1, 0.0)
const HOLD := Vector3(0.0, 0.98, 0.50)
## Metres it is back along its way: unseen, at the barrier.
const FAR := 25.0
const AT_WALL := 10.4
const LIFT := 1.5

## Whether the film ends in black, for a run that leaves from here without a RunOutro.
var ends_black := true
var time := 0.0
var speed := 1.0

var _home: Node3D
var _radius := 6.5
var _stage: Node3D
var _camera: Camera3D
var _from := {}
var _yaw_from := 0.0
var _yaw := 0.0
## Which way the view goes round, so that the crystal does not come before the commander.
var _round := 1.0
## 1: a right hand from the left. -1: a left hand from the right, for a commander who kneels on the left.
var _side := -1.0
var _dim: ColorRect
var _dark: ShaderMaterial
var _overlay: MeshInstance3D
var _overlay_was: Material
var _wall: ShaderMaterial
## The dome of light, a stand-in with a material of its own, and its colours as the film began.
var _curtain: ShaderMaterial
var _curtain_colors: Array[Color] = []
var _crystal: ShaderMaterial
var _flash: MeshInstance3D
var _eye: MeshInstance3D
var _hand: DemonHand
var _shown: MeshInstance3D
var _foot := Vector3.ZERO
var _hidden: Array[Node3D] = []
## The small shards that hang by the crystal: gone with it.
var _loose: Array[Node3D] = []
var _commander: Node3D
var _home_light := 10.0
var _commander_light := 0.0
## What lit the battle as it was lost: its lights (x, z, radius), and how dark the rest was, 0 in WAVE ???.
var _battle_lights := PackedVector4Array()
var _battle_dark := 1.0
var _events: Array[Array] = []
var _shake := 0.0
var _playing := false
var _hushed := false
var _random := RandomNumberGenerator.new()


## home: the barrier (group fortress), standing in the middle of the map.
func play(home: Node3D) -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 60
	var battlefield := get_parent()
	for node in battlefield.find_children("*", "CanvasLayer", true, false):
		if node != self:
			(node as CanvasLayer).hide()
	for manager in battlefield.find_children("*", "OcclusionManager", true, false):
		(manager as OcclusionManager).enabled = false
	_dim = ColorRect.new()
	add_child(_dim)
	_dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_dim.color = Color(0.0, 0.0, 0.0, 0.0)
	_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if GameState.get_setting(&"reduced_motion", false) == true or not is_instance_valid(home):
		if ends_black:
			var fade := create_tween().set_ignore_time_scale(true)
			fade.tween_property(_dim, "color:a", 1.0, 0.9)
			await fade.finished
		return
	_home = home
	# A run abandoned from the Hazard room may have left the map hidden.
	(_home.get_parent() as Node3D).show()
	_random.seed = 505
	_set_stage()
	_add_skip_button()
	if CommanderDefeatKneel.play(get_tree(), _home.global_position) != null:
		_commander = get_tree().get_first_node_in_group(&"commander") as Node3D
		var stands := _stage.to_local(_commander.global_position)
		# Its bearing off the line of sight, before the crystal or behind it alike: the view turns away from it.
		var off := wrapf(atan2(stands.x, stands.z) - _yaw, -PI * 0.5, PI * 0.5)
		_round = -1.0 if off > 0.0 else 1.0
		_side = -1.0 if stands.x * cos(_yaw) - stands.z * sin(_yaw) < 0.0 else 1.0
		_yaw += _round * maxf(0.0, deg_to_rad(ASIDE) - absf(off))
	_events = [[EYE_AT, _wake], [REACH_AT, _reach], [BLOW_AT, _blow], [BURST_AT, _burst], [GRAB_AT, _grab],
			[CRACKS[0], _crack], [CRACKS[1], _crack], [CRACKS[2], _crack], [END_AT, _shatter], [BACK_AT, _let_go]]
	_playing = true
	_advance(0.0)
	while _playing and time < END_SECONDS:
		await get_tree().process_frame
		if not is_inside_tree() or not is_instance_valid(_home):
			return
		_advance(get_process_delta_time() / maxf(Engine.time_scale, 0.001) * speed * _rate())
	_playing = false


func skip() -> void:
	if not _playing:
		return
	_hushed = true
	for node in get_children():
		if node is AudioStreamPlayer:
			(node as AudioStreamPlayer).stop()
	time = END_SECONDS
	_advance(0.0)


## The run is over: no key or pad reaches the battlefield. The pointer is left for the skip button.
func _input(event: InputEvent) -> void:
	if event is InputEventKey:
		var key := event as InputEventKey
		if key.pressed and not key.echo and time >= SKIP_AFTER and key.physical_keycode in SKIP_KEYS:
			skip()
		get_viewport().set_input_as_handled()
	elif event is InputEventJoypadButton:
		get_viewport().set_input_as_handled()


func _exit_tree() -> void:
	if is_instance_valid(_stage):
		_stage.queue_free()
	if is_instance_valid(_overlay):
		_overlay.material_override = _overlay_was
	for node in _hidden:
		if is_instance_valid(node):
			node.show()


#region The stage
func _set_stage() -> void:
	_stage = Node3D.new()
	_home.get_parent().add_child(_stage)
	_stage.global_position = _home.global_position
	_add_camera()
	_take_dark()
	_wall = _material(BARRIER, 17)
	var dome := _home.find_child("Blockout", true, false) as BarrierDome
	if dome != null:
		_radius = dome.radius
		_hide(dome)
		_curtain = dome.material_override.duplicate() as ShaderMaterial
		_curtain.set_shader_parameter(&"hit_count", 0)
		_curtain.set_shader_parameter(&"jolt", 0.0)
		# As broken as the battle left it: what was on its way out is out.
		var gone: float = _curtain.get_shader_parameter(&"hole_to")
		_curtain.set_shader_parameter(&"hole_from", gone)
		_wall.set_shader_parameter(&"hole_from", gone)
		_wall.set_shader_parameter(&"wounds", _curtain.get_shader_parameter(&"wounds"))
		for called in CURTAIN_COLORS:
			_curtain_colors.append(_curtain.get_shader_parameter(called))
		_piece(dome.mesh, _curtain).global_transform = dome.global_transform
		_piece(dome.mesh, _wall).global_transform = dome.global_transform
	_wall.set_shader_parameter(&"blows", _blow_places(0.0))
	for node in get_parent().find_children("*", "KitPieces", true, false):
		var kit := node as KitPieces
		if kit.piece in CORE_SHARDS:
			_loose.append(kit)
		elif kit.piece == CORE_CRYSTAL:
			_hide(kit)
			var model := KitPieces.mesh_of(kit.piece, kit.kit)
			var middles := ShardMeshes.middles(model, _random)
			_crystal = _material(CRYSTAL, 16)
			_crystal.set_shader_parameter(&"pieces", middles)
			_crystal.set_shader_parameter(&"height", model.get_aabb().end.y)
			_shown = _piece(ShardMeshes.crystal(model, middles, _random), _crystal)
			_shown.global_transform = kit.global_transform * kit.place(0)
			_foot = _shown.position
	var glow := QuadMesh.new()
	glow.size = Vector2.ONE
	_flash = _piece(glow, _material(FLASH, 17))
	_flash.position = FOCUS + Vector3.UP * 0.4
	_flash.scale = Vector3.ONE * 16.0
	var lid := QuadMesh.new()
	lid.size = Vector2.ONE
	_eye = _piece(lid, _material(EYE, 15))
	_eye.scale = Vector3(EYE_SIZE.x, EYE_SIZE.y, 1.0)
	_hand = DemonHand.new()
	_stage.add_child(_hand)


## One of each thing it draws, for the shader warm-up (dark_fall_warmup.gd).
static func samples() -> Array[Node]:
	var nodes: Array[Node] = [DemonHand.new()]
	var chance := RandomNumberGenerator.new()
	var crystal := KitPieces.mesh_of(CORE_CRYSTAL, CORE)
	var pieces: Array[Array] = [[ShardMeshes.dome(6.5, chance), BARRIER],
			[ShardMeshes.crystal(crystal, ShardMeshes.middles(crystal, chance), chance), CRYSTAL],
			[QuadMesh.new(), FLASH], [QuadMesh.new(), EYE], [QuadMesh.new(), DARK]]
	for piece in pieces:
		var body := MeshInstance3D.new()
		body.mesh = piece[0]
		var material := ShaderMaterial.new()
		material.shader = piece[1]
		body.material_override = material
		nodes.append(body)
	return nodes


func _material(shader: Shader, priority: int) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = shader
	material.render_priority = priority
	return material


func _piece(mesh: Mesh, material: Material) -> MeshInstance3D:
	var piece := MeshInstance3D.new()
	piece.mesh = mesh
	piece.material_override = material
	piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_stage.add_child(piece)
	return piece


func _hide(node: Node3D) -> void:
	node.hide()
	_hidden.append(node)


## The dark of the map, with a material of its own: the battle's is shared and stands still.
func _take_dark() -> void:
	var rule := DarknessRule.find(get_tree())
	if rule == null or rule.overlay == null:
		return
	_home_light = rule.home_light
	_commander_light = rule.data.commander_light
	_overlay = rule.overlay
	_overlay_was = _overlay.material_override
	_dark = _overlay_was.duplicate() as ShaderMaterial
	_dark.shader = DARK
	_overlay.material_override = _dark
	if _overlay.visible:
		_battle_dark = _number(&"strength", 1.0)
	else:
		_battle_dark = 0.0
	var lights: Variant = (_overlay_was as ShaderMaterial).get_shader_parameter(&"lights")
	if lights is PackedVector4Array:
		_battle_lights = (lights as PackedVector4Array).slice(0, int(_number(&"light_count", 0.0)))
	_overlay.show()


## A number of the battle's dark, or what it is when nothing has set it yet.
func _number(called: StringName, unset: float) -> float:
	var value: Variant = (_overlay_was as ShaderMaterial).get_shader_parameter(called)
	return unset if value == null else float(value)
#endregion


#region The view
func _add_camera() -> void:
	var before := get_viewport().get_camera_3d()
	_camera = Camera3D.new()
	_stage.add_child(_camera)
	_camera.near = 0.1
	_camera.far = 400.0
	_from = {"focus": FOCUS, "size": WIDE, "fov": FOV, "pitch": deg_to_rad(PITCH)}
	if before != null:
		_camera.environment = before.environment
		_camera.attributes = before.attributes
		var back := before.global_basis.z
		_yaw = atan2(back.x, back.z)
		_yaw_from = _yaw
		var local := _stage.to_local(before.global_position)
		# What it looks at on the ground, or some way ahead when it looks over the ground.
		var ahead := local.y / back.y if back.y > 0.15 else 20.0
		_from.focus = local - back * ahead
		_from.pitch = asin(clampf(back.y, -1.0, 1.0))
		if before.projection == Camera3D.PROJECTION_ORTHOGONAL:
			# A narrow lens from far off looks the same.
			_from.fov = 9.0
			_from.size = before.size
		else:
			_from.fov = before.fov
			_from.size = 2.0 * ahead * tan(deg_to_rad(before.fov) * 0.5)
	_camera.make_current()


func _move_camera(delta: float) -> void:
	var way := smoothstep(0.0, TRAVEL_SECONDS, time)
	var close := smoothstep(BURST_AT, HUSH_AT, time)
	var size := lerpf(WIDE, CLOSE, close) - 0.8 * smoothstep(EYE_AT, BLOW_AT, time)
	# Struck by the grab, thrown back as the hand shuts.
	size -= 1.1 * _pulse(GRAB_AT, 6.0)
	size += 5.0 * (1.0 - exp(-3.5 * maxf(0.0, time - END_AT)))
	size = lerpf(_from.size, size, way)
	var fov := lerpf(_from.fov, FOV, way)
	var pitch := lerpf(_from.pitch, deg_to_rad(PITCH - 3.0 * close), way)
	var yaw := lerpf(_yaw_from, _yaw, way) + _round * deg_to_rad(ROUND) * smoothstep(TRAVEL_SECONDS, END_AT, time)
	var focus: Vector3 = (_from.focus as Vector3).lerp(FOCUS + Vector3.UP * 0.5 * close, way)
	var back := Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch))
	_camera.fov = fov
	_camera.position = focus + back * (size * 0.5 / tan(deg_to_rad(fov) * 0.5))
	_camera.look_at(_stage.to_global(focus))
	_shake = maxf(0.0, _shake - delta * 1.7)
	var strength: float = clampf(float(GameState.get_setting(&"screen_shake", 1.0)), 0.0, 1.0) * _shake * _shake
	_camera.h_offset = sin(time * 71.0) * 0.26 * strength
	_camera.v_offset = sin(time * 53.0) * 0.2 * strength
#endregion


func _advance(delta: float) -> void:
	time += delta
	while not _events.is_empty() and time >= float(_events[0][0]):
		(_events.pop_front()[1] as Callable).call()
	_move_camera(delta)
	_draw_wall()
	_draw_crystal()
	_draw_dark()
	_draw_eye()
	_draw_hand()
	if ends_black:
		_dim.color.a = smoothstep(SHUT_AT + 0.15, END_SECONDS - 0.05, time)


## The world stands still for a moment as the hand shuts on the crystal, and as it shuts for good.
func _rate() -> float:
	return 0.3 if (time >= GRAB_AT and time < GRAB_AT + 0.03) or (time >= END_AT and time < END_AT + 0.05) else 1.0


## Turns the space of the view, as the film settles on it, to that of the stage.
func _view_space() -> Basis:
	return Basis(Vector3.UP, _yaw)


func _hand_way() -> Vector3:
	return (_view_space() * (HAND_WAY * Vector3(_side, 1.0, 1.0))).normalized()


## Where the claws strike, and how far the cracks have run from there.
func _blow_places(run: float) -> PackedVector4Array:
	var out := (_hand_way() * Vector3(-1.0, 0.0, -1.0)).normalized()
	var places := PackedVector4Array()
	for i in 2:
		var up := BLOW_HEIGHTS[i]
		var at := out.rotated(Vector3.UP, deg_to_rad(9.0 if i == 0 else -9.0)) * sqrt(maxf(_radius * _radius - up * up, 0.0))
		places.append(Vector4(at.x, up, at.z, run))
	return places


func _draw_wall() -> void:
	var light := 1.0
	if time > 0.3:
		# It fails in fits.
		light = 0.55 + 0.45 * signf(sin(time * 23.0) + sin(time * 37.0) + 0.5)
	light += 2.0 * _pulse(BLOW_AT, 6.0)
	if time >= BURST_AT:
		light = 0.0
	if _curtain != null:
		for i in CURTAIN_COLORS.size():
			var color := _curtain_colors[i]
			color.a = minf(color.a * light, 1.0)
			_curtain.set_shader_parameter(CURTAIN_COLORS[i], color)
	_wall.set_shader_parameter(&"burst", time - BURST_AT)
	# They creep on as it presses, and run all the way round before it gives.
	_wall.set_shader_parameter(&"blows", _blow_places(4.0 * _spring(BLOW_AT)
			+ 3.0 * smoothstep(BLOW_AT, BURST_AT, time) + 12.0 * smoothstep(BURST_AT - 0.25, BURST_AT, time)))


func _draw_crystal() -> void:
	if _crystal == null:
		return
	_crystal.set_shader_parameter(&"light", _glow())
	_crystal.set_shader_parameter(&"cracked", 0.38 * _spring(CRACKS[0]) + 0.3 * _spring(CRACKS[1]) + 0.32 * _spring(CRACKS[2]))
	_crystal.set_shader_parameter(&"burst", time - END_AT)
	_shown.position = _foot + Vector3.UP * _lift()
	var after := time - END_AT
	var material := _flash.material_override as ShaderMaterial
	material.set_shader_parameter(&"strength", 1.5 * exp(-after * 4.5) if after >= 0.0 else 0.1 * _glow() * _spring(GRAB_AT))
	material.set_shader_parameter(&"turn", time * 0.4)
	# Until then it only breaks through between the fingers.
	_flash.position = HELD + Vector3.UP * _lift()
	_flash.scale = Vector3.ONE * (12.0 + 16.0 * (1.0 - exp(-7.0 * maxf(after, 0.0))))


## Metres the crystal is off its foot: it holds on, then comes away with a jerk.
func _lift() -> float:
	return LIFT * (0.12 * _spring(TEAR_AT) + 0.88 * smoothstep(TEAR_AT + 0.35, HUSH_AT, time))


## Light of the crystal: it flares as it is seized and as it cracks, less each time, dies away in the hush, then gives
## all of it at once.
func _glow() -> float:
	var light := 1.0 - 0.25 * smoothstep(EYE_AT, BURST_AT, time) + 0.9 * _pulse(GRAB_AT, 5.0)
	for at in CRACKS:
		light += 0.9 * _pulse(at, 7.0) - 0.08 * smoothstep(at, at + 0.4, time)
	light = lerpf(light, 0.1, smoothstep(HUSH_AT, END_AT - 0.08, time))
	if time >= END_AT:
		light = 2.4 * exp(-(time - END_AT) * 2.6)
	return maxf(light, 0.0)


func _draw_dark() -> void:
	if _dark == null:
		return
	var flood := smoothstep(0.7, EYE_AT + 0.6, time)
	var home := lerpf(_home_light, 7.4, flood)
	home = lerpf(home, 5.0, smoothstep(BURST_AT, BURST_AT + 0.6, time))
	home = lerpf(home, 0.0, smoothstep(HUSH_AT, END_AT - 0.05, time))
	var after := time - END_AT
	if after >= 0.0:
		# Its last light runs out over the ground, and is gone.
		home = 17.0 * (1.0 - exp(-14.0 * after)) * (1.0 - smoothstep(0.2, 0.75, after))
	var lights := PackedVector4Array([Vector4(_home.global_position.x, _home.global_position.z, home, 0.0)])
	if is_instance_valid(_commander):
		var left := lerpf(_commander_light, 3.6, flood) * (1.0 - smoothstep(END_AT + 0.2, END_AT + 0.9, time))
		var at := _commander.global_position
		lights.append(Vector4(at.x, at.z, left, 0.0))
		_dark.set_shader_parameter(&"kneeling", Vector4(at.x, at.y + 1.0, at.z, minf(left * 0.6, 1.9)))
	# The towers go out one after the other.
	if flood < 1.0:
		for i in _battle_lights.size():
			if lights.size() < DarknessRule.MAX_LIGHTS:
				var light := _battle_lights[i]
				light.z *= 1.0 - smoothstep(0.0, 0.5, flood * 1.5 - float(i) / _battle_lights.size())
				lights.append(light)
	var count := lights.size()
	lights.resize(DarknessRule.MAX_LIGHTS)
	_dark.set_shader_parameter(&"lights", lights)
	_dark.set_shader_parameter(&"light_count", count)
	_dark.set_shader_parameter(&"strength", lerpf(_battle_dark, 1.0, smoothstep(0.0, 0.7, time)))
	var color: Color = (_overlay_was as ShaderMaterial).get_shader_parameter(&"dark_color")
	color.a = lerpf(lerpf(color.a, 0.93, flood), 1.0, smoothstep(CRACKS[1], END_AT, time))
	_dark.set_shader_parameter(&"dark_color", color)


## It opens in two steps, follows the hand, widens at the grab, and is the last thing there.
func _draw_eye() -> void:
	var open := 0.28 * smoothstep(EYE_AT, EYE_AT + 0.12, time) + 0.72 * smoothstep(EYE_AT + 0.35, EYE_AT + 0.6, time)
	open += 0.16 * smoothstep(GRAB_AT, GRAB_AT + 0.1, time) - 0.3 * smoothstep(CRACKS[1], HUSH_AT, time)
	open += 0.35 * _pulse(END_AT, 1.6)
	open *= 1.0 - smoothstep(SHUT_AT, SHUT_AT + 0.2, time)
	var material := _eye.material_override as ShaderMaterial
	material.set_shader_parameter(&"open", open)
	material.set_shader_parameter(&"pupil", 1.0 - 0.45 * smoothstep(GRAB_AT, GRAB_AT + 0.15, time) + 0.7 * _pulse(END_AT, 2.0))
	var down := Vector2(0.03, -0.1) * smoothstep(REACH_AT, BURST_AT, time)
	# Small darts of a living eye.
	var dart := Vector2(sin(floor(time * 3.1) * 4.7), sin(floor(time * 2.3) * 7.9)) * 0.012
	material.set_shader_parameter(&"look", down * (1.0 - smoothstep(BACK_AT, BACK_AT + 0.3, time)) + dart)
	_eye.position = Basis(Vector3.UP, atan2(_camera.position.x, _camera.position.z)) * (EYE_PLACE * Vector3(_side, 1.0, 1.0))


func _draw_hand() -> void:
	_hand.visible = time >= REACH_AT and time < SHUT_AT
	if not _hand.visible:
		return
	# Metres back along its way: a rush to the barrier, a push, through it, and home again.
	var back := lerpf(FAR, AT_WALL, 1.0 - pow(1.0 - clampf((time - REACH_AT) / (BLOW_AT - REACH_AT), 0.0, 1.0), 2.0))
	back += 0.9 * sin((time - BLOW_AT) * 9.0) * _pulse(BLOW_AT, 4.0) - 0.7 * smoothstep(BLOW_AT + 0.25, BURST_AT, time)
	var lunge := clampf((time - BURST_AT) / (GRAB_AT - BURST_AT), 0.0, 1.0)
	back = lerpf(back, 0.0, lunge * lunge * (3.0 - 2.0 * lunge))
	back += 20.0 * pow(clampf((time - BACK_AT) / (SHUT_AT - BACK_AT), 0.0, 1.0), 2.0)
	var poses := DemonHand.POSES
	var pose := DemonHand.mix(poses[&"claw"], poses[&"press"], smoothstep(BLOW_AT - 0.12, BLOW_AT + 0.05, time))
	pose = DemonHand.mix(pose, poses[&"open"], smoothstep(BURST_AT, BURST_AT + 0.2, time))
	pose = DemonHand.mix(pose, poses[&"hold"], smoothstep(GRAB_AT - 0.17, GRAB_AT + 0.02, time))
	var squeeze := 0.0
	for at in CRACKS:
		squeeze += 0.12 * _spring(at)
	squeeze = lerpf(squeeze, 1.0, smoothstep(END_AT - 0.04, END_AT + 0.09, time))
	_hand.take(DemonHand.mix(pose, poses[&"fist"], squeeze))
	# The arm's own axis along its way, the palm against the side of the crystal, the fingers round its front and the
	# thumb on top. From the right the hand is mirrored.
	var along := _hand_way()
	var palm := Vector3.UP.cross(along).normalized() * _side
	var stance := Basis(along.cross(palm) * _side, along, palm)
	var strain := smoothstep(GRAB_AT + 0.2, HUSH_AT, time) * (1.0 - smoothstep(END_AT, END_AT + 0.2, time))
	var shiver := Vector3(sin(time * 61.0), sin(time * 47.0), sin(time * 53.0)) * 0.05 * strain
	var held := HELD + Vector3.UP * _lift() + shiver
	_hand.transform = Transform3D(stance.scaled(Vector3.ONE * HAND_SIZE), held - along * back - stance * HOLD * HAND_SIZE)
	_hand.heat = 1.0 + 0.5 * _pulse(BLOW_AT, 4.0) + 0.9 * smoothstep(GRAB_AT, HUSH_AT, time) + 0.8 * _pulse(END_AT, 3.0) \
			- 1.4 * smoothstep(END_AT + 0.3, BACK_AT + 0.5, time)
	_hand.material.set_shader_parameter(&"lit_from", _stage.to_global(held))
	var seen := maxf(5.5, back * 0.85)
	_hand.material.set_shader_parameter(&"lost", Vector2(seen, seen + 5.5) * (1.0 - 0.75 * smoothstep(BACK_AT, SHUT_AT, time)))


## 1 at a moment, then dying away; 0 before it.
func _pulse(at: float, fall: float) -> float:
	return exp(-(time - at) * fall) if time >= at else 0.0


## 0 before a moment, then quickly up to 1.
func _spring(at: float) -> float:
	return 1.0 - exp(-(time - at) * 9.0) if time >= at else 0.0


#region What is heard
func _wake() -> void:
	# From here the dark lies over the lights of the lanes as well, under the eye, the crystal and the hand.
	if _dark != null:
		_dark.render_priority = 14
	AudioManager.play_music(null)
	_sound(&"void", -7.0)
	_sound(&"drums", -8.0)


func _reach() -> void:
	_sound(&"roar", -9.0)


func _blow() -> void:
	_shake = 0.9
	_sound(&"blow", -2.0)
	_sound(&"glass", -4.0)


func _burst() -> void:
	_shake = 0.9
	_sound(&"burst", -2.0)
	_sound(&"shatter", -4.0)


func _grab() -> void:
	_shake = 1.1
	_sound(&"blow", -1.0)


func _crack() -> void:
	_shake = maxf(_shake, 0.55)
	_sound(&"crack", -4.0)


func _shatter() -> void:
	_shake = 1.3
	for shard in _loose:
		_hide(shard)
	_sound(&"end", -1.0)
	_sound(&"void", -4.0)


func _let_go() -> void:
	_sound(&"roar", -14.0)


func _sound(id: StringName, volume_db: float) -> void:
	if _hushed:
		return
	var player := AudioStreamPlayer.new()
	player.stream = SOUNDS[id]
	player.volume_db = volume_db
	player.bus = &"UI"
	add_child(player)
	player.finished.connect(player.queue_free)
	player.play()
#endregion


func _add_skip_button() -> void:
	var button: BaseButton = SKIP_BUTTON.new()
	add_child(button)
	button.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	button.offset_left = -104.0
	button.offset_top = -104.0
	button.offset_right = -32.0
	button.offset_bottom = -32.0
	button.pressed.connect(skip)
