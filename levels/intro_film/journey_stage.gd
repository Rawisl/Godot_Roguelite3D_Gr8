extends Homecoming
## What the two stages of the journey film (journey_road.gd, journey_home.gd) share: scenery in the flat colour of
## the film, the friends and the freed soldiers, and a camera that follows a list of shots.

const KIT := "res://contents/assets/environment/dark_point/dark_point_kit.glb"
const ASSETS := "res://contents/assets/"
## The six who go with the fox, each with what it holds in the right and in the left hand.
const FRIENDS: Array[Array] = [
	["knight", "sword", "shield"], ["mage", "", ""], ["barbarian", "axe", ""], ["ranger", "sword", ""], ["rogue_hooded", "sword", ""], ["rogue", "", ""],
]
const FRIEND_CREAM := Color(1.0, 0.84, 0.60)
const SOUL_ICE := Color(0.36, 0.80, 1.0)

var built := false
var _environment: Environment
var _kit_pieces: Dictionary[String, Mesh] = {}


## Homecoming builds itself as it comes in; these wait for build().
func _ready() -> void:
	own_world_3d = true
	render_target_update_mode = SubViewport.UPDATE_DISABLED


## What there is to build, in order.
func _parts() -> Array[Callable]:
	return []


## Builds the stage; a part a frame when it is done slowly, so that what goes on meanwhile does not stop for it.
func build(slowly := false) -> void:
	if built:
		return
	built = true
	for part in _parts():
		part.call()
		if slowly:
			await get_tree().process_frame


func _sort_rings() -> void:
	_rings.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])


func _set_the_dark() -> void:
	super()
	_environment = (find_children("*", "WorldEnvironment", false, false)[0] as WorldEnvironment).environment
	_camera.far = 400.0


## A thing of the scenery: a model or a mesh, or a piece of the dark point's kit by its name.
func _prop(group: Dictionary, what: String, across: float, far: float, size: float, turn: float, material: Material, high := 0.0) -> Node3D:
	var body: Node3D
	if what.begins_with("ENV_"):
		body = _still(_kit_piece(what))
	else:
		var source := load(what if what.begins_with("res://") else ASSETS + what)
		body = _still(source) if source is Mesh else (source as PackedScene).instantiate() as Node3D
	var parts := body.find_children("*", "MeshInstance3D", true, false)
	if body is MeshInstance3D:
		parts.append(body)
	for part: MeshInstance3D in parts:
		part.material_override = material
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Held by a node of its own: a model may bring a turn or a size with it.
	var holder := Node3D.new()
	holder.add_child(body)
	holder.position = at(across, far) + Vector3.UP * high
	holder.rotation.y = YAW + turn
	holder.scale = Vector3.ONE * size
	group["root"].add_child(holder)
	return holder


func _still(mesh: Mesh) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	return node


func _kit_piece(piece: String) -> Mesh:
	if _kit_pieces.is_empty():
		var kit := (load(KIT) as PackedScene).instantiate()
		for node in kit.find_children("ENV_*", "MeshInstance3D", true, false):
			_kit_pieces[String(node.name)] = (node as MeshInstance3D).mesh
		kit.free()
	return _kit_pieces[piece]


## One of the six, in the warm colour of those who belong to the fox.
func _friend(group: Dictionary, index: int, material: Material, place: Vector3) -> HomecomingActor:
	var friend := _person(group, FRIENDS[index][0], 0.8, material, place)
	if not String(FRIENDS[index][1]).is_empty():
		friend.hold(&"handslot.r", FRIENDS[index][1])
	if not String(FRIENDS[index][2]).is_empty():
		friend.hold(&"handslot.l", FRIENDS[index][2])
	return friend


## The light of a soldier who fell: ice, and lit from inside.
func _soul_material(group: Dictionary) -> ShaderMaterial:
	var material := _material(group, SOUL_ICE)
	material.set_shader_parameter(&"glowing", true)
	material.set_shader_parameter(&"glow_body", SOUL_ICE)
	material.set_shader_parameter(&"glow_rim", Color(0.80, 0.96, 1.0))
	return material


## Shots as in Homecoming.SHOTS: [from, seconds to come in, across, up the road, height, distance, yaw, pitch, up the road counted from the fox].
func _follow_shots(shots: Array[Array], view: Array[float], way: Array[Array]) -> void:
	for shot in shots:
		var from: float = shot[0]
		var blend: float = shot[1]
		var weight := smoothstep(from, from + blend, time) if blend > 0.0 and not still else (1.0 if time >= from else 0.0)
		if weight <= 0.0:
			continue
		var far: float = shot[3]
		if shot[8]:
			# A camera that does not travel waits where the fox was when the shot began.
			far += _along(way, from if still else time)
		var goal: Array[float] = [shot[2], far, shot[4], shot[5], shot[6], shot[7]]
		for index in range(view.size()):
			view[index] = lerpf(view[index], goal[index], weight)
	var target := at(view[0], view[1]) + Vector3.UP * view[2]
	var side := Vector3(sin(view[4]) * cos(view[5]), sin(view[5]), cos(view[4]) * cos(view[5]))
	_camera.look_at_from_position(target + side * view[3], target)
	var shake := 0.0
	if not still and not calm:
		for moment in _shakes:
			if time >= moment:
				shake = maxf(shake, 1.0 - smoothstep(moment, moment + 0.4, time))
	_camera.h_offset = sin(time * 83.0) * 0.12 * shake
	_camera.v_offset = cos(time * 71.0) * 0.12 * shake


## Where a road of [moment, metres up the road] is at a moment.
static func _along(road: Array[Array], moment: float) -> float:
	var far: float = road[0][1]
	for index in range(road.size() - 1):
		var from: float = road[index][0]
		far = lerpf(far, road[index + 1][1], clampf((moment - from) / (float(road[index + 1][0]) - from), 0.0, 1.0))
	return far
