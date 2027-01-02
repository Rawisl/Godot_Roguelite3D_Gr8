class_name CoopGather
extends Node3D
## The end of a won co-op run: copies of the party's foxes run together on one spot of the map, raise a paw and
## leave as light. Every machine plays it by itself from the list of who was in (CoopClient.party_at_end), so it
## costs no packet. The real foxes, the units and the HUD are hidden and stay hidden: the screen fades to the
## results with the field still empty, and all of it goes with the client.
## Colours are in art/materials/coop_gather_*.tres; see art/palette.md.

signal finished

const FOX_SHADE := preload("res://art/materials/coop_gather_fox.tres")
const BEAM := preload("res://art/materials/coop_gather_beam.tres")
const RING := preload("res://art/materials/coop_gather_ring.tres")
const MOTE := preload("res://art/materials/coop_gather_mote.tres")
const SKIP_BUTTON := preload("res://ui/screens/parts/skip_button.gd")
const SKIP_KEYS: Array[Key] = [KEY_ESCAPE, KEY_SPACE, KEY_ENTER, KEY_KP_ENTER]
const MODEL_GROUPS: Array[StringName] = [&"weapon_default_model", &"weapon_mount"]
const HIDDEN_UNDER_GAMEPLAY: Array[String] = ["Enemy", "Projectiles", "Effects", "CommanderSpawner"]
const IDLE := &"general/Idle_A"
const RUN := &"move/Running_A"
const DEATH := &"general/Death_A"
const CHEER := &"ranged/Ranged_Magic_Raise"
## Where each fox of a party of one to five stands, in metres (to the right of the camera, toward the camera):
## an open arc, since a fox standing behind another is all but hidden under its hat.
const SPOTS: Array[Array] = [
	[Vector2(0.0, 0.0)],
	[Vector2(-0.6, 0.0), Vector2(0.6, 0.0)],
	[Vector2(0.0, 0.45), Vector2(-1.1, -0.2), Vector2(1.1, -0.2)],
	[Vector2(-0.55, 0.35), Vector2(0.55, 0.35), Vector2(-1.6, -0.3), Vector2(1.6, -0.3)],
	[Vector2(0.0, 0.55), Vector2(-1.05, 0.15), Vector2(1.05, 0.15), Vector2(-1.95, -0.45), Vector2(1.95, -0.45)],
]
## How high the name of each of them stands, in metres, so that no two names lie over each other.
const NAME_HEIGHTS: Array[Array] = [
	[2.1],
	[2.1, 2.65],
	[2.1, 2.3, 2.3],
	[2.1, 2.65, 2.4, 2.8],
	[2.1, 2.3, 2.3, 2.45, 2.45],
]
## Where they run in from, in the same axes.
const STARTS: Array[Vector2] = [Vector2(2.2, 4.2), Vector2(-5.6, 1.0), Vector2(5.6, 1.4), Vector2(-4.8, -1.2), Vector2(4.6, -2.6)]

## Real seconds the fallen boss is seen before the scene cuts in.
@export var wait_seconds := 1.5
## Length of the scene.
@export var seconds := 6.2
## Metres the spot lies out from the map's DeployPoint, away from the walls.
@export var forward_metres := 4.0
@export_group("Run in")
## The first fox is there at arrive_at, each next one arrive_step later.
@export var arrive_at := 1.5
@export var arrive_step := 0.1
## A fox that was down lies this share of its way in, gets up between these two moments and is there at downed_at.
@export var downed_share := 0.4
@export var get_up_from := 0.2
@export var get_up_to := 1.0
@export var downed_at := 1.9
@export var turn_seconds := 0.2
@export_group("Leave")
@export var cheer_at := 2.2
@export var cheer_step := 0.05
@export var ring_from := 2.6
@export var ring_to := 3.4
## The ring reaches ring_margin past the fox standing farthest out, and is never smaller than ring_radius.
@export var ring_radius := 1.9
@export var ring_margin := 0.6
@export var beam_from := 3.3
@export var beam_to := 3.8
@export var beam_radius := 0.45
@export var beam_height := 5.0
## The first fox turns to light at leave_at, each next one leave_step later; all are gone at leave_to.
@export var leave_at := 3.8
@export var leave_step := 0.1
@export var leave_to := 5.0
@export_range(0.0, 1.0) var fox_lighten := 0.35
@export var motes := 40
@export_group("Picture")
## Height of the picture in metres, as the scene opens and once the camera has come in.
@export var camera_size := 9.0
@export var camera_size_close := 7.5
@export var camera_close_seconds := 3.0
## Height of the point looked at, and how far back the camera stands.
@export var camera_height := 1.1
@export var camera_distance := 30.0
## A name is cut to this many letters and made small enough to be no wider than name_width metres.
@export var name_length := 10
@export var name_width := 1.5
@export_group("Skip")
@export var skip_after := 1.0

var time := 0.0
var playing := false
var centre := Vector3.ZERO
## One per player, in the order of the party: {slot, root, model, player, label, spot, from, at, is_down, phase,
## shade, beam, beam_look, motes}.
var foxes: Array[Dictionary] = []
var camera: Camera3D

var _is_open := false
var _still := false
var _toward := Vector3.BACK
var _previous_camera: Camera3D
var _ring: MeshInstance3D
var _ring_look: ShaderMaterial
var _ring_reach := 0.0
var _skip_button: BaseButton
var _hidden: Array[Node] = []
## Card runners stopped for the scene -> how they ran before.
var _stopped: Dictionary[Node, int] = {}
## The floating words of the field and the layers each of them was drawn on.
var _words: Dictionary[Label3D, int] = {}
var _occlusion: Array[Node] = []
var _dialogs_were_held := false
var _sounds: Array = []


## Waits for the fallen boss to be seen, plays, and returns once it is over or skipped.
func play(party: Array[Dictionary]) -> void:
	await TimeManager.wait_pausable_real(wait_seconds)
	if not is_inside_tree():
		return
	open(party)
	await finished


## Stops the battle and sets the scene, at its first moment. The parent is the client of the run.
func open(party: Array[Dictionary]) -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_still = GameState.get_setting(&"reduced_motion", false) == true
	TimeManager.reset_time_scale()
	TimeManager.request_pause(TimeManager.REASON_VICTORY_OUTRO)
	# A box left open, as one asking to give the run up, would lie over the scene.
	ScreenManager.close_all_dialogs()
	_dialogs_were_held = ScreenManager.dialogs_held
	ScreenManager.dialogs_held = true
	_is_open = true
	playing = true
	_hide_battle()
	_set_camera()
	var count := mini(party.size(), SPOTS.size())
	_make_ring(count)
	for index in range(count):
		foxes.append(_make_fox(party[index], index, count))
	_add_skip_button()
	_sounds = [[arrive_at, &"film_ripple_people"], [beam_from, &"film_ripple_fox"], [leave_at, &"film_portal"]]
	show_at(0.0)


func skip() -> void:
	if not playing or time < skip_after:
		return
	_sounds.clear()
	show_at(seconds)
	_end()


func _process(delta: float) -> void:
	if not playing:
		return
	# A long frame, as the first one of the scene, does not jump over it.
	show_at(time + minf(delta, 0.1))
	if time >= seconds:
		_end()


## The run is over: no key or pad reaches the battlefield, from the cut until the next scene. The pointer is left
## for the skip button.
func _input(event: InputEvent) -> void:
	if not _is_open:
		return
	if event is InputEventKey:
		var key := event as InputEventKey
		if key.pressed and not key.echo and key.physical_keycode in SKIP_KEYS:
			skip()
		get_viewport().set_input_as_handled()
	elif event is InputEventJoypadButton:
		get_viewport().set_input_as_handled()


## Freed in the middle, as when the room is left: nothing stays stopped or hidden.
func _exit_tree() -> void:
	if not playing:
		return
	playing = false
	for node in _hidden:
		if is_instance_valid(node):
			node.set(&"visible", true)
	for runner: Variant in _stopped:
		if is_instance_valid(runner):
			(runner as Node).process_mode = _stopped[runner] as Node.ProcessMode
	for label: Variant in _words:
		if is_instance_valid(label):
			(label as Label3D).layers = _words[label]
	for node in _occlusion:
		if is_instance_valid(node):
			(node as OcclusionManager).enabled = true
	if is_instance_valid(_previous_camera) and _previous_camera.is_inside_tree():
		_previous_camera.make_current()
	_release()


## Everything on the field at one moment of the scene.
func show_at(moment: float) -> void:
	time = moment
	while not _sounds.is_empty() and time >= _sounds[0][0]:
		EventBus.sfx_requested.emit(_sounds.pop_front()[1], Vector3.ZERO, -1)
	_show_camera()
	_show_ring()
	for index in range(foxes.size()):
		_show_fox(foxes[index], index)


func _end() -> void:
	playing = false
	_skip_button.hide()
	# Given back first: the results must find the game running, or they cut to black instead of fading.
	_release()
	finished.emit()


func _release() -> void:
	ScreenManager.dialogs_held = _dialogs_were_held
	TimeManager.release_pause(TimeManager.REASON_VICTORY_OUTRO)


#region The field
## The foxes, units and corpses of the client and of the run, the HUD and the floating words. By the tree, not by
## groups: a boss that has just fallen is in no group any more.
func _hide_battle() -> void:
	var client := get_parent()
	var run: Node = client.get(&"run")
	for child in client.get_children():
		if child is Node3D and child != run and child != self:
			_hide(child)
	var gameplay := client.find_child("Gameplay", true, false)
	if gameplay != null:
		for part in HIDDEN_UNDER_GAMEPLAY:
			_hide(gameplay.get_node_or_null(part))
	for layer in client.find_children("*", "CanvasLayer", true, false):
		if not is_ancestor_of(layer):
			_hide(layer)
	# By layers: some of these words are shown again every frame by what owns them, and the game runs again under
	# the fade to the results.
	if run != null:
		for label: Label3D in run.find_children("*", "Label3D", true, false):
			_words[label] = label.layers
			label.layers = 0
	# What passive cards keep in the world hangs under plain nodes, which hide nothing below them.
	for runner in client.find_children("*", "PassiveRunner", true, false):
		_stopped[runner] = runner.process_mode
		runner.process_mode = Node.PROCESS_MODE_DISABLED
		for part in runner.find_children("*", "Node3D", true, false):
			if not part.get_parent() is Node3D:
				_hide(part)
	# The spots under the units stop where they were last put while the game stands.
	for spots in client.find_children("UnitShadows", "", true, false):
		_hide(spots)
	for manager in client.find_children("*", "OcclusionManager", true, false):
		if (manager as OcclusionManager).enabled:
			(manager as OcclusionManager).enabled = false
			_occlusion.append(manager)


func _hide(node: Node) -> void:
	if (node is Node3D or node is CanvasLayer) and node.get(&"visible") == true:
		node.set(&"visible", false)
		_hidden.append(node)


## Where the map says the commander deploys, out from the walls, so that it is the same on every machine whatever
## the foxes were doing.
func _find_centre() -> Vector3:
	var marker := get_parent().find_child("DeployPoint", true, false) as Node3D
	if marker != null:
		var out := -marker.global_basis.z
		out.y = 0.0
		return marker.global_position + out.normalized() * forward_metres
	var commander: Node3D = get_parent().get(&"commander")
	return commander.global_position if commander != null else Vector3.ZERO


## The angle of the battle's own camera when that one looks straight on; from another view, the angle of the films.
func _set_camera() -> void:
	centre = _find_centre()
	_previous_camera = get_viewport().get_camera_3d()
	var back := WinningOutro.CAMERA_OFFSET.normalized()
	camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	if _previous_camera != null:
		if _previous_camera.projection == Camera3D.PROJECTION_ORTHOGONAL:
			back = _previous_camera.global_basis.z.normalized()
		camera.environment = _previous_camera.environment
		camera.attributes = _previous_camera.attributes
		camera.cull_mask = _previous_camera.cull_mask
		camera.far = _previous_camera.far
	var flat := Vector3(back.x, 0.0, back.z)
	_toward = flat.normalized() if flat.length_squared() > 0.001 else Vector3.BACK
	add_child(camera)
	var target := centre + Vector3.UP * camera_height
	camera.global_transform = Transform3D(Basis.IDENTITY, target + back * camera_distance).looking_at(target)
	camera.make_current()


func _show_camera() -> void:
	if camera == null:
		return
	var close := 1.0 if _still else smoothstep(0.0, 1.0, time / camera_close_seconds)
	camera.size = lerpf(camera_size, camera_size_close, close)


## A spot of the scene's own axes on the field.
func _on_field(offset: Vector2) -> Vector3:
	var right := Vector3.UP.cross(_toward)
	return centre + right * offset.x + _toward * offset.y


## Behind the party stands the wall, so a start is pulled onto ground a fox can walk on.
func _on_ground(point: Vector3) -> Vector3:
	var navigation := get_world_3d().navigation_map
	if NavigationServer3D.map_get_iteration_id(navigation) == 0:
		return point
	var nearest := NavigationServer3D.map_get_closest_point(navigation, point)
	return Vector3(nearest.x, centre.y, nearest.z)
#endregion


#region The foxes
func _make_fox(player_of: Dictionary, index: int, count: int) -> Dictionary:
	var slot: int = player_of["slot"]
	var fur := CoopPlayerCard.fur_of(slot)
	var root := Node3D.new()
	add_child(root)
	var model := CoopAlly.MODEL.instantiate() as Node3D
	root.add_child(model)
	CoopAlly.paint(model, slot)
	var trails := model.get_node_or_null(^"FoxSlashTrails")
	if trails != null:
		trails.process_mode = Node.PROCESS_MODE_DISABLED
		(trails as Node3D).hide()
	# A copy must not be taken for the commander's own model by what equips weapons.
	for node in model.find_children("*", "", true, false):
		for group in MODEL_GROUPS:
			if node.is_in_group(group):
				node.remove_from_group(group)
	var animation := model.find_child("FoxAnimationPlayer", true, false) as AnimationPlayer
	animation.deterministic = true

	var label := _make_name(String(player_of["name"]))
	label.position.y = NAME_HEIGHTS[count - 1][index]
	root.add_child(label)

	var shade := FOX_SHADE.duplicate() as ShaderMaterial
	shade.set_shader_parameter(&"body_color", fur.lightened(fox_lighten))
	shade.set_shader_parameter(&"height", centre.y + 2.0)

	var spot := _on_field(SPOTS[count - 1][index])
	var beam_look := BEAM.duplicate() as ShaderMaterial
	beam_look.set_shader_parameter(&"beam_color", fur)
	beam_look.set_shader_parameter(&"height", beam_height)
	if _still:
		beam_look.set_shader_parameter(&"pulse_speed", 0.0)
	var beam := _make_beam(beam_look)
	add_child(beam)
	beam.global_position = spot
	var specks := _make_motes(fur.lightened(0.5))
	add_child(specks)
	specks.global_position = spot + Vector3.UP * 0.1

	return {"slot": slot, "root": root, "model": model, "player": animation, "label": label, "spot": spot,
			"from": _on_ground(_on_field(STARTS[index])), "at": downed_at if player_of["is_dead"] else arrive_at + arrive_step * index,
			"is_down": bool(player_of["is_dead"]), "phase": &"", "shade": shade, "beam": beam, "beam_look": beam_look,
			"motes": specks}


func _make_name(text: String) -> Label3D:
	var label := Label3D.new()
	label.text = text.left(name_length)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.font_size = 40
	label.outline_size = 10
	label.pixel_size = 0.007
	var font := ThemeDB.get_project_theme().default_font if ThemeDB.get_project_theme() != null else null
	if font == null:
		font = ThemeDB.fallback_font
	var pixels := font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, label.font_size).x + label.outline_size * 2.0
	if pixels * label.pixel_size > name_width:
		label.pixel_size = name_width / pixels
	return label


func _make_beam(look: ShaderMaterial) -> Node3D:
	var tube := CylinderMesh.new()
	tube.top_radius = beam_radius
	tube.bottom_radius = beam_radius
	tube.height = beam_height
	tube.cap_top = false
	tube.cap_bottom = false
	# Its foot at the node, so scaling the node grows it out of the ground.
	var beam := Node3D.new()
	var mesh := MeshInstance3D.new()
	mesh.mesh = tube
	mesh.position.y = beam_height * 0.5
	mesh.material_override = look
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	beam.add_child(mesh)
	beam.visible = false
	return beam


func _make_motes(color: Color) -> CPUParticles3D:
	var speck := QuadMesh.new()
	speck.size = Vector2(0.09, 0.125)
	speck.material = MOTE
	var specks := CPUParticles3D.new()
	specks.mesh = speck
	specks.emitting = false
	specks.amount = motes
	specks.lifetime = 1.1
	specks.lifetime_randomness = 0.35
	specks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	specks.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	specks.emission_box_extents = Vector3(0.35, 0.3, 0.35)
	specks.direction = Vector3.UP
	specks.spread = 18.0
	specks.gravity = Vector3(0.0, 1.4, 0.0)
	specks.initial_velocity_min = 0.6
	specks.initial_velocity_max = 1.8
	specks.scale_amount_min = 0.7
	specks.scale_amount_max = 1.3
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.18, 1.0])
	fade.colors = PackedColorArray([Color(1, 1, 1, 0.0), Color.WHITE, Color(1, 1, 1, 0.0)])
	specks.color_ramp = fade
	specks.color = color
	return specks


func _make_ring(count: int) -> void:
	_ring_reach = ring_radius
	for offset: Vector2 in SPOTS[count - 1]:
		_ring_reach = maxf(_ring_reach, offset.length() + ring_margin)
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * (_ring_reach + 0.8) * 2.0
	_ring_look = RING.duplicate() as ShaderMaterial
	_ring = MeshInstance3D.new()
	_ring.mesh = plane
	_ring.material_override = _ring_look
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ring.visible = false
	add_child(_ring)
	_ring.global_position = centre + Vector3.UP * 0.07


## Out to its size, then drawn in again as the last of the light goes.
func _show_ring() -> void:
	if _ring == null:
		return
	var share := smoothstep(ring_from, ring_to, time) * (1.0 - smoothstep(leave_to, seconds, time))
	# Drawn in to nothing its glow would be left as a star on the ground.
	_ring.visible = share > 0.25
	_ring_look.set_shader_parameter(&"radius", _ring_reach * share)
	_ring_look.set_shader_parameter(&"elapsed", time)


func _show_fox(fox: Dictionary, index: int) -> void:
	var root: Node3D = fox["root"]
	var spot: Vector3 = fox["spot"]
	var from: Vector3 = fox["from"]
	var at: float = fox["at"]
	var is_down: bool = fox["is_down"]

	var share: float
	if is_down and time < get_up_to:
		share = downed_share
	elif is_down:
		share = lerpf(downed_share, 1.0, ease(clampf((time - get_up_to) / (at - get_up_to), 0.0, 1.0), 0.7))
	else:
		share = 1.0 - pow(1.0 - clampf(time / at, 0.0, 1.0), 1.6)
	root.global_position = from.lerp(spot, share)

	var way := spot - from
	var heading := atan2(way.x, way.z)
	var to_camera := atan2(_toward.x, _toward.z)
	root.rotation.y = lerp_angle(heading, to_camera, clampf((time - at) / turn_seconds, 0.0, 1.0))

	var phase := &"run"
	if is_down and time < get_up_from:
		phase = &"down"
	elif is_down and time < get_up_to:
		phase = &"rise"
	elif time >= cheer_at + cheer_step * index:
		phase = &"cheer"
	elif time >= at:
		phase = &"idle"
	_show_clip(fox, phase)
	_show_leaving(fox, index)


func _show_clip(fox: Dictionary, phase: StringName) -> void:
	var animation: AnimationPlayer = fox["player"]
	# A clip that does not loop has run out while the fox still needs it.
	var ran_out: bool = phase in [&"run", &"idle"] and not animation.is_playing()
	if fox["phase"] == phase and not ran_out:
		return
	fox["phase"] = phase
	match phase:
		&"down":
			animation.play(DEATH)
			animation.seek(animation.get_animation(DEATH).length, true)
			animation.pause()
		&"rise":
			animation.play(DEATH, -1.0, -animation.get_animation(DEATH).length / (get_up_to - get_up_from), true)
		&"run":
			animation.play(RUN, 0.1)
		&"idle":
			animation.play(IDLE, 0.2)
		&"cheer":
			animation.play(CHEER, 0.15)


## The light round the fox, the fox turning into it and going from the feet up, and its name with it.
func _show_leaving(fox: Dictionary, index: int) -> void:
	var beam: Node3D = fox["beam"]
	var grown := smoothstep(beam_from, beam_to, time)
	beam.visible = grown > 0.0 and time < seconds
	beam.scale = Vector3(1.0, maxf(grown, 0.001), 1.0)
	var bright := float(BEAM.get_shader_parameter(&"strength"))
	if GameState.get_setting(&"reduce_flash", false) == true:
		bright *= 0.5
	(fox["beam_look"] as ShaderMaterial).set_shader_parameter(&"strength", bright * (1.0 - smoothstep(leave_to, seconds, time)))

	var start := leave_at + leave_step * index
	var gone := clampf((time - start) / maxf(leave_to - start, 0.01), 0.0, 1.0)
	var model: Node3D = fox["model"]
	if time >= start:
		var shade: ShaderMaterial = fox["shade"]
		for node in model.find_children("*", "MeshInstance3D", true, false):
			var mesh := node as MeshInstance3D
			if mesh.material_override != shade:
				mesh.material_override = shade
				mesh.material_overlay = null
				mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		shade.set_shader_parameter(&"dissolve", gone)
	model.visible = gone < 1.0
	var label: Label3D = fox["label"]
	label.modulate.a = 1.0 - gone
	label.outline_modulate.a = 1.0 - gone
	label.visible = gone < 1.0
	(fox["motes"] as CPUParticles3D).emitting = time >= start and time < leave_to
#endregion


## Over a sheet that takes the pointer, so no click reaches the battlefield.
func _add_skip_button() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 60
	add_child(layer)
	var sheet := Control.new()
	layer.add_child(sheet)
	sheet.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sheet.mouse_filter = Control.MOUSE_FILTER_STOP
	_skip_button = SKIP_BUTTON.new()
	layer.add_child(_skip_button)
	_skip_button.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	_skip_button.offset_left = -104.0
	_skip_button.offset_top = -104.0
	_skip_button.offset_right = -32.0
	_skip_button.offset_bottom = -32.0
	_skip_button.pressed.connect(skip)
