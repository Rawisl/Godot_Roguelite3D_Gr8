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

## Microseconds of a frame after which a slow build waits for the next.
const SLICE := 4000
## Steps of the film that _keep_apart goes through at a time.
const APART_AT_ONCE := 10

## All of it is there.
var built := false
var _begun := false
## What is still to build, the next one last, and what the part being built adds.
var _left: Array[Callable] = []
var _added: Array[Callable] = []
var _environment: Environment
var _kit_pieces: Dictionary[String, Mesh] = {}


## Homecoming builds itself as it comes in; these wait for build().
func _ready() -> void:
	own_world_3d = true
	render_target_update_mode = SubViewport.UPDATE_DISABLED


## What there is to build, in order.
func _parts() -> Array[Callable]:
	return []


## Builds the stage; slowly, only as much a frame as SLICE allows, so that what goes on meanwhile does not stop for it.
## Asked for at once while it is being built slowly, it is finished at once.
func build(slowly := false) -> void:
	if not _begun:
		_begun = true
		_left = _parts()
		_left.reverse()
	var began := Time.get_ticks_usec()
	while not _left.is_empty():
		(_left.pop_back() as Callable).call()
		_added.reverse()
		_left.append_array(_added)
		_added.clear()
		if slowly and Time.get_ticks_usec() - began >= SLICE:
			await get_tree().process_frame
			began = Time.get_ticks_usec()
	built = true


## Called while a part is built: more of it, built after it and before the next part.
func _then(part: Callable) -> void:
	_added.append(part)


## Homecoming's _keep_apart, a few steps at a time.
func _keep_apart() -> void:
	_begin_apart()
	for step in range(0, _apart_steps(), APART_AT_ONCE):
		_then(_step_apart.bind(step, mini(step + APART_AT_ONCE, _apart_steps())))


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
