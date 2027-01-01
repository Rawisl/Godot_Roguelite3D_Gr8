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

## The atlas is a grid of this many swatches. Its last row is free but for the eyes', and holds the colours of what is
## made here (tools/cave/bake_skeleton_variants.gd), so that a unit wears one material and is drawn in one call.
const GRID := Vector2i(8, 4)
const EYE_CELL := Vector2i(7, 3)
## Shines in full; the eyes get EYE_SHARE of that.
const SHINE_CELL := Vector2i(3, 3)
const EYE_SHARE := 0.6
const WOOD := Vector2i(0, 3)
const IRON := Vector2i(1, 3)
const LAMP := Vector2i(2, 3)
const ROPE := Vector2i(0, 3)
## The helmet's own swatches -> where the miner's atlas has them, as they mean something else on the body.
const HELMET_CELLS := {Vector2i(6, 2): Vector2i(4, 3), Vector2i(3, 0): Vector2i(5, 3), Vector2i(4, 0): Vector2i(6, 3)}

## One material per atlas, shared by every unit, so their parts can be joined and batched.
static var _materials: Dictionary = {}
static var _glow_mask: ImageTexture = null
## What was welded together, by name: the same for every unit.
static var _welded: Dictionary = {}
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


## Lights only the eyes and the shining swatch of an atlas, so that they need no material of their own.
static func glow_mask() -> ImageTexture:
	if _glow_mask == null:
		const CELL := Vector2i(8, 8)
		var image := Image.create_empty(GRID.x * CELL.x, GRID.y * CELL.y, false, Image.FORMAT_RGB8)
		image.fill_rect(Rect2i(SHINE_CELL * CELL, CELL).grow(-1), Color.WHITE)
		image.fill_rect(Rect2i(EYE_CELL * CELL, CELL), Color(EYE_SHARE, EYE_SHARE, EYE_SHARE).linear_to_srgb())
		_glow_mask = ImageTexture.create_from_image(image)
	return _glow_mask


## Makes the eyes of a material's atlas glow with energy, and nothing else on it but what SHINE_CELL colours.
static func light_eyes(material: ShaderMaterial, glow: Color, energy: float) -> void:
	material.set_shader_parameter(&"glow", glow)
	material.set_shader_parameter(&"glow_energy", energy / EYE_SHARE)
	material.set_shader_parameter(&"glow_texture", glow_mask())


static func material_of(name: StringName, glow := Color.BLACK) -> ShaderMaterial:
	var key := [name, glow]
	if not _materials.has(key):
		var material := MATERIAL.duplicate() as ShaderMaterial
		material.set_shader_parameter(&"albedo_texture", load(ATLAS % name))
		if glow != Color.BLACK:
			light_eyes(material, glow, 1.1)
		_materials[key] = material
	return _materials[key]


static func _paint(node: Node, look: StringName) -> void:
	var material := material_of(look, EYES[look])
	var meshes := node.find_children("*", "MeshInstance3D", true, false)
	if node is MeshInstance3D:
		meshes.append(node)
	for mesh: MeshInstance3D in meshes:
		mesh.material_override = material
		for surface in mesh.mesh.get_surface_count():
			mesh.set_surface_override_material(surface, null)


## The meshes under node as pieces for weld, all of one swatch.
static func _pieces(node: Node3D, cell: Vector2i) -> Array:
	return node.get_children().map(func(part: MeshInstance3D) -> Array: return [part.mesh, part.transform, cell])


## One mesh of many, laid out like the skinned parts of a unit so that it can be joined to them. pieces: [mesh, where it
## goes, its colours]; the colours are the swatch all of it takes, or {swatch: the one to use instead}, or null.
static func weld(pieces: Array) -> ArrayMesh:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var tangents := PackedFloat32Array()
	var uvs := PackedVector2Array()
	var order := PackedInt32Array()
	for piece: Array in pieces:
		var place: Transform3D = piece[1]
		var turn := place.basis.inverse().transposed()
		for surface in (piece[0] as Mesh).get_surface_count():
			var arrays := (piece[0] as Mesh).surface_get_arrays(surface)
			var at: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var out: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
			var base := points.size()
			for i in at.size():
				points.append(place * at[i])
				normals.append((turn * out[i]).normalized())
				tangents.append_array([1.0, 0.0, 0.0, 1.0])
				uvs.append(_recolour(arrays[Mesh.ARRAY_TEX_UV][i] if arrays[Mesh.ARRAY_TEX_UV] != null else Vector2.ZERO, piece[2]))
			if arrays[Mesh.ARRAY_INDEX] == null:
				order.append_array(PackedInt32Array(range(base, base + at.size())))
			else:
				for i: int in arrays[Mesh.ARRAY_INDEX]:
					order.append(base + i)
	var joined := []
	joined.resize(Mesh.ARRAY_MAX)
	joined[Mesh.ARRAY_VERTEX] = points
	joined[Mesh.ARRAY_NORMAL] = normals
	joined[Mesh.ARRAY_TANGENT] = tangents
	joined[Mesh.ARRAY_TEX_UV] = uvs
	joined[Mesh.ARRAY_INDEX] = order
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, joined)
	return mesh


static func _recolour(uv: Vector2, colours: Variant) -> Vector2:
	if colours is Vector2i:
		return (Vector2(colours as Vector2i) + Vector2(0.5, 0.5)) / Vector2(GRID)
	if colours is Dictionary:
		var spot := uv * Vector2(GRID)
		var cell := Vector2i(spot.floor())
		return (spot + Vector2((colours as Dictionary).get(cell, cell) - cell)) / Vector2(GRID)
	return uv


## A welded thing in the look's own material.
static func _worn(name: String, mesh: Mesh, look: StringName) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = name
	node.mesh = mesh
	node.material_override = material_of(look, EYES[look])
	return node


## A helmet with a lamp, and a pickaxe where the blade was.
static func _miner(model: Node3D, skeleton: Skeleton3D) -> void:
	if not _welded.has(&"helmet"):
		_welded[&"helmet"] = _make_helmet()
		_welded[&"pick"] = _make_pick()
	var helmet := _worn("MinerHelmet", _welded[&"helmet"], &"tho_mo")
	_attach(skeleton, "head").add_child(helmet)
	helmet.transform = _helmet_seat

	var hand := model.find_child("RightHandSlot", true, false) as Node3D
	if hand == null or hand.get_child_count() == 0:
		return
	var old := hand.get_child(0) as Node3D
	var place := old.transform
	var leaf := old
	while leaf.get_child_count() == 1 and not leaf.get_child(0) is MeshInstance3D and leaf.get_child(0) is Node3D:
		leaf = leaf.get_child(0) as Node3D
		place *= leaf.transform
	var pick := _worn("Pick", _welded[&"pick"], &"tho_mo")
	hand.add_child(pick)
	# Its points lie the way the blade's edge did, so they lead the swing.
	pick.transform = place
	old.visible = false


static func _make_helmet() -> ArrayMesh:
	_load_helmet()
	# The lamp sits on the front of the helmet, found from its own box.
	var box := _helmet.get_aabb()
	var at := Vector3(box.get_center().x, box.position.y + box.size.y * 0.66, box.end.z)
	var lamp := Kit.new()
	lamp.rod(at + Vector3(0, 0, -0.08), at + Vector3(0, 0, 0.07), 0.13, 0.15, null)
	var lens := SphereMesh.new()
	lens.radius = 0.11
	lens.height = 0.14
	lens.radial_segments = 8
	lens.rings = 4
	var pieces := [[_helmet, Transform3D.IDENTITY, HELMET_CELLS],
			[lens, Transform3D(Basis(), at + Vector3(0, 0, 0.08)), SHINE_CELL]] + _pieces(lamp, LAMP)
	lamp.free()
	return weld(pieces)


static func _make_pick() -> ArrayMesh:
	var wood := Kit.new()
	var iron := Kit.new()
	wood.rod(Vector3(0, -0.2, 0), Vector3(0, 0.95, 0), 0.06, 0.055, null)
	for side: float in [-1.0, 1.0]:
		iron.rod(Vector3(0, 0.93, 0), Vector3(0.28 * side, 0.89, 0), 0.11, 0.08, null)
		iron.rod(Vector3(0.26 * side, 0.89, 0), Vector3(0.52 * side, 0.7, 0), 0.085, 0.01, null)
	var pieces := _pieces(wood, WOOD) + _pieces(iron, IRON)
	wood.free()
	iron.free()
	return weld(pieces)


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

	if not _welded.has(&"fuse"):
		_welded[&"fuse"] = _make_fuse()
	var fuse := _worn("Fuse", _welded[&"fuse"], &"thuoc_no")
	var hold := _attach(skeleton, "chest")
	hold.add_child(fuse)
	var pose := _bone_in_model(model, skeleton, "chest")
	fuse.transform = pose.affine_inverse() * Transform3D(Basis(), pose.origin + Vector3(-0.08, 0.34, -0.5))
	# The wind-up of the blast lights the keg instead of the hidden bomb.
	if model.has_method(&"add_fuse_meshes"):
		model.call(&"add_fuse_meshes", keg)


static func _make_fuse() -> ArrayMesh:
	var rope := Kit.new()
	var spark := Kit.new()
	var tip := Vector3(-0.18, 0.38, 0.0)
	rope.rod(Vector3.ZERO, Vector3(0.0, 0.26, -0.04), 0.035, 0.035, null)
	rope.rod(Vector3(0.0, 0.26, -0.04), tip, 0.035, 0.03, null)
	for way: Vector3 in [Vector3(0, 1, 0), Vector3(1, 0.3, 0), Vector3(-1, 0.3, 0), Vector3(0.6, -0.7, 0),
			Vector3(-0.6, -0.7, 0), Vector3(0, 0.2, 1)]:
		spark.rod(tip, tip + way.normalized() * 0.14, 0.05, 0.004, null)
	var pieces := _pieces(rope, ROPE) + _pieces(spark, SHINE_CELL)
	rope.free()
	spark.free()
	return weld(pieces)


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
