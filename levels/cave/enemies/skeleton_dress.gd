extends RefCounted
## Turns a KayKit skeleton model into one of the cave's variants: its colours (an atlas baked by
## tools/cave/bake_skeleton_variants.gd) and what it carries. Called from the model's own _ready,
## so it runs before Enemy joins the skinned parts.

const Kit := preload("res://levels/cave/cave_kit.gd")
const BASE := "res://contents/assets/characters/enemy and boss/"
const ITEMS := BASE + "assets/gltf/"
const ATLAS := "res://levels/cave/enemies/textures/skeleton_%s.png"
const MATERIAL := preload("res://contents/assets/characters/enemy and boss/textures/skeleton_material_B.tres")
const HELMET_SOURCE := BASE + "characters/gltf/Skeleton_Warrior.glb"
const KEG := "res://contents/assets/environment/kaykit_cave/dungeon/keg.gltf.glb"
const EYES := {
	&"tho_mo": Color(1.0, 0.71, 0.18),
	&"cung_bang": Color(0.31, 0.96, 1.0),
	&"thuoc_no": Color(1.0, 0.48, 0.09),
	&"ve_ngoc": Color(0.37, 0.95, 1.0),
}

## One material per atlas, shared by every unit, so their parts can be joined and batched.
static var _materials: Dictionary = {}
static var _helmet: Mesh = null
static var _helmet_seat := Transform3D.IDENTITY


## Dresses model (the root of a skeleton model scene) as look.
static func apply(model: Node3D, look: StringName) -> void:
	var skeleton := model.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	# Items are placed against the standing pose, not the rest pose.
	var player := model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if player != null and player.has_animation(&"general/Idle_A"):
		player.play(&"general/Idle_A")
		player.advance(0.0)
	_paint(model, look)
	match look:
		&"tho_mo":
			_miner(model, skeleton)
		&"cung_bang":
			var quiver := _wear(model, skeleton, "chest", ITEMS + "Skeleton_Quiver.gltf", 0.8,
					Vector3(-0.22, 0.14, -0.4), Vector3(0, 0, 26))
			_paint(quiver, look)
		&"thuoc_no":
			_bomber(model, skeleton)
		&"ve_ngoc":
			var mace := _grip(skeleton, "handslot.r", ITEMS + "Skeleton_Mace.gltf")
			_stand(model, mace, 0.7, Basis(Vector3.BACK, 0.85))
			var shield := _grip(skeleton, "handslot.l", ITEMS + "Skeleton_Shield_Large_A.gltf")
			_paint(mace, look)
			_paint(shield, look)


static func material_of(name: StringName, glow := Color.BLACK) -> ShaderMaterial:
	var key := [name, glow]
	if not _materials.has(key):
		var material := MATERIAL.duplicate() as ShaderMaterial
		material.set_shader_parameter(&"albedo_texture", load(ATLAS % name))
		if glow != Color.BLACK:
			material.set_shader_parameter(&"glow", glow)
			material.set_shader_parameter(&"glow_energy", 1.1)
		_materials[key] = material
	return _materials[key]


static func _paint(node: Node, look: StringName) -> void:
	var body := material_of(look)
	var eyes := material_of(look, EYES[look])
	var meshes := node.find_children("*", "MeshInstance3D", true, false)
	if node is MeshInstance3D:
		meshes.append(node)
	for mesh: MeshInstance3D in meshes:
		mesh.material_override = eyes if mesh.name.ends_with("Eyes") else body
		for surface in mesh.mesh.get_surface_count():
			mesh.set_surface_override_material(surface, null)


## A helmet with a lamp, and a pickaxe where the blade was.
static func _miner(model: Node3D, skeleton: Skeleton3D) -> void:
	_load_helmet()
	var helmet := MeshInstance3D.new()
	helmet.name = "MinerHelmet"
	helmet.mesh = _helmet
	helmet.material_override = material_of(&"mu")
	_attach(skeleton, "head").add_child(helmet)
	helmet.transform = _helmet_seat
	# The lamp sits on the front of the helmet, found from its own box.
	var box := helmet.get_aabb()
	var at := Vector3(box.get_center().x, box.position.y + box.size.y * 0.66, box.end.z)
	var lamp := Kit.new()
	lamp.rod(at + Vector3(0, 0, -0.08), at + Vector3(0, 0, 0.07), 0.13, 0.15, lamp.toon(Color(0.2, 0.2, 0.26)), lamp)
	var lens := SphereMesh.new()
	lens.radius = 0.11
	lens.height = 0.14
	lens.radial_segments = 8
	lens.rings = 4
	lamp.add(lens, lamp.shine(Color(1.0, 0.8, 0.36), 1.8), Transform3D(Basis(), at + Vector3(0, 0, 0.08)), lamp)
	helmet.add_child(lamp)

	var hand := model.find_child("RightHandSlot", true, false) as Node3D
	if hand == null or hand.get_child_count() == 0:
		return
	var pick := Kit.new()
	var wood: Material = pick.toon(Color(0.44, 0.27, 0.17))
	var iron: Material = pick.toon(Color(0.42, 0.45, 0.52))
	pick.rod(Vector3(0, -0.2, 0), Vector3(0, 0.95, 0), 0.06, 0.055, wood)
	for side: float in [-1.0, 1.0]:
		pick.rod(Vector3(0, 0.93, 0), Vector3(0.28 * side, 0.89, 0), 0.11, 0.08, iron)
		pick.rod(Vector3(0.26 * side, 0.89, 0), Vector3(0.52 * side, 0.7, 0), 0.085, 0.01, iron)
	var old := hand.get_child(0) as Node3D
	var place := old.transform
	var leaf := old
	while leaf.get_child_count() == 1 and not leaf.get_child(0) is MeshInstance3D and leaf.get_child(0) is Node3D:
		leaf = leaf.get_child(0) as Node3D
		place *= leaf.transform
	hand.add_child(pick)
	pick.transform = place * Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3.ZERO)
	old.visible = false


## A powder keg with a lit fuse on the back, in the bomb's place.
static func _bomber(model: Node3D, skeleton: Skeleton3D) -> void:
	var bomb := model.find_child("Bomb", true, false) as Node3D
	if bomb != null:
		bomb.visible = false
	var keg := _wear(model, skeleton, "chest", KEG, 0.72, Vector3(0.0, 0.02, -0.5), Vector3.ZERO)
	keg.name = "Keg"
	var kit := Kit.new()
	for mesh: MeshInstance3D in keg.find_children("*", "MeshInstance3D", true, false):
		var own := mesh.mesh.surface_get_material(0) as BaseMaterial3D
		mesh.material_override = kit.toon(Color(0.8, 0.62, 0.55), 0.0, own.albedo_texture if own != null else null)
	kit.free()

	var fuse := Kit.new()
	var rope: Material = fuse.toon(Color(0.2, 0.14, 0.1))
	var tip := Vector3(-0.18, 0.38, 0.0)
	fuse.rod(Vector3.ZERO, Vector3(0.0, 0.26, -0.04), 0.035, 0.035, rope)
	fuse.rod(Vector3(0.0, 0.26, -0.04), tip, 0.035, 0.03, rope)
	var spark: Material = fuse.shine(Color(1.0, 0.36, 0.02), 1.6)
	for way: Vector3 in [Vector3(0, 1, 0), Vector3(1, 0.3, 0), Vector3(-1, 0.3, 0), Vector3(0.6, -0.7, 0),
			Vector3(-0.6, -0.7, 0), Vector3(0, 0.2, 1)]:
		fuse.rod(tip, tip + way.normalized() * 0.14, 0.05, 0.004, spark)
	var hold := _attach(skeleton, "chest")
	hold.add_child(fuse)
	var pose := _bone_in_model(model, skeleton, "chest")
	fuse.transform = pose.affine_inverse() * Transform3D(Basis(), pose.origin + Vector3(-0.08, 0.34, -0.5))
	# The wind-up of the blast lights the keg instead of the hidden bomb.
	if model.has_method(&"add_fuse_meshes"):
		model.call(&"add_fuse_meshes", keg)


static func _load_helmet() -> void:
	if _helmet != null:
		return
	var warrior := (load(HELMET_SOURCE) as PackedScene).instantiate() as Node3D
	var helmet := warrior.find_child("Skeleton_Warrior_Helmet", true, false) as MeshInstance3D
	_helmet_seat = helmet.transform
	_helmet = _cap_only(helmet.mesh)
	warrior.free()


## The warrior's helmet down to its largest piece: the steel cap, without horns or spikes.
static func _cap_only(mesh: Mesh) -> ArrayMesh:
	var arrays := mesh.surface_get_arrays(0)
	var at: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var parent := {}
	var find := func(x: Vector3i) -> Vector3i:
		if not parent.has(x):
			parent[x] = x
		while parent[x] != x:
			parent[x] = parent[parent[x]]
			x = parent[x]
		return x
	var key := func(i: int) -> Vector3i:
		return Vector3i((at[i] * 1000.0).round())
	for i in range(0, index.size(), 3):
		var root_key: Vector3i = find.call(key.call(index[i]))
		for k in [1, 2]:
			var other: Vector3i = find.call(key.call(index[i + k]))
			if other != root_key:
				parent[other] = root_key
	var pieces := {}
	for i in range(0, index.size(), 3):
		pieces.get_or_add(find.call(key.call(index[i])), []).append(i)
	var cap: Array = []
	for piece: Array in pieces.values():
		if piece.size() > cap.size():
			cap = piece
	var out := SurfaceTool.new()
	out.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in cap:
		for k in 3:
			out.set_normal(normals[index[i + k]])
			out.set_uv(uvs[index[i + k]])
			out.add_vertex(at[index[i + k]])
	return out.commit()


## Transform of node in model's space.
static func _in_model(model: Node3D, node: Node3D) -> Transform3D:
	var result := Transform3D.IDENTITY
	var step := node
	while step != null and step != model:
		result = step.transform * result
		step = step.get_parent() as Node3D
	return result


static func _bone_in_model(model: Node3D, skeleton: Skeleton3D, bone: String) -> Transform3D:
	return _in_model(model, skeleton) * skeleton.get_bone_global_pose(skeleton.find_bone(bone))


static func _attach(skeleton: Skeleton3D, bone: String) -> BoneAttachment3D:
	var hold := BoneAttachment3D.new()
	skeleton.add_child(hold)
	hold.bone_name = bone
	hold.transform = skeleton.get_bone_global_pose(skeleton.find_bone(bone))
	return hold


static func _grip(skeleton: Skeleton3D, bone: String, path: String) -> Node3D:
	var item := (load(path) as PackedScene).instantiate() as Node3D
	_attach(skeleton, bone).add_child(item)
	return item


## Holds a weapon nearly upright, tipped by tip, whatever way the hand is turned.
static func _stand(model: Node3D, item: Node3D, size: float, tip: Basis) -> void:
	var hand := _in_model(model, item.get_parent() as Node3D)
	var scale := (hand * item.transform).basis.get_scale().x * size
	item.transform.basis = hand.basis.inverse() * tip.scaled(Vector3.ONE * scale)


## Puts a prop on a bone: scaled so its longest side is length, centred offset from the bone in the
## model's axes, turned by turn (degrees).
static func _wear(model: Node3D, skeleton: Skeleton3D, bone: String, path: String, length: float,
		offset: Vector3, turn: Vector3) -> Node3D:
	var prop := (load(path) as PackedScene).instantiate() as Node3D
	var box := AABB()
	var first := true
	for mesh: MeshInstance3D in prop.find_children("*", "MeshInstance3D", true, false):
		var part := _in_model(prop, mesh) * mesh.get_aabb()
		box = part if first else box.merge(part)
		first = false
	var factor := length / maxf(box.size.x, maxf(box.size.y, box.size.z))
	var pose := _bone_in_model(model, skeleton, bone)
	var basis := Basis.from_euler(turn * PI / 180.0)
	var desired := Transform3D(basis.scaled_local(Vector3.ONE * factor),
			pose.origin + offset - basis * (box.get_center() * factor))
	_attach(skeleton, bone).add_child(prop)
	prop.transform = pose.affine_inverse() * desired
	return prop
