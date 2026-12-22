extends Node3D
## Bakes the cave bosses' growths: each is seated on the posed model by a ray, then everything of one
## bone is joined into one mesh in that bone's space (levels/cave/enemies/growths/<variant>.res), and
## the two-headed bosses' repainted pictures are written beside the other cave textures. Run it with a
## window:  godot --path . tools/cave/bake_boss_growths.tscn

const Composite := preload("res://levels/cave/enemies/composite_model.gd")
const Golem := preload("res://levels/cave/enemies/golem_look.gd")
const Dress := preload("res://levels/cave/enemies/skeleton_dress.gd")
const Growths := preload("res://levels/cave/enemies/bone_growths.gd")
const ITEMS := "res://contents/assets/characters/enemy and boss/assets/gltf/"
const TEXTURES := "res://levels/cave/enemies/textures/"
const OUT := "res://levels/cave/enemies/growths/%s.res"
## The body's colours of each two-headed boss, by the light and dark of the pack's picture.
const BODY := {
	&"jailer": [[0.1, "16171b"], [0.35, "3a3a40"], [0.55, "6f6a66"], [0.75, "b7aa94"], [0.95, "e6dcc4"]],
	&"shield": [[0.1, "0c2024"], [0.35, "17525a"], [0.55, "2c8a88"], [0.75, "9cc9bd"], [0.95, "e4efe2"]],
	&"priest": [[0.1, "0f0d1c"], [0.35, "241f45"], [0.55, "443a78"], [0.75, "7f74b4"], [0.95, "cfc6ee"]],
}
## What each carries, and its colours.
const ITEM := {
	&"shield": ["Skeleton_Shield_Large_A.gltf", [[0.1, "0a1517"], [0.35, "1b343a"], [0.55, "3d5c60"], [0.75, "b9d6c8"], [0.95, "eef6e8"]]],
	&"priest": ["Skeleton_Scythe.gltf", [[0.1, "0f0d1c"], [0.35, "2c2450"], [0.55, "55478f"], [0.75, "a596d8"], [0.95, "e6dcff"]]],
}
const DRESS := {&"jailer": "_dress_a", &"shield": "_dress_b", &"priest": "_dress_c", &"crystal": "_dress_e", &"abyss": "_dress_f"}

var rng := RandomNumberGenerator.new()
var gem: Material = StandardMaterial3D.new()
var skeleton: Skeleton3D
## Triangles of the posed model: three corners, the bone they follow, the mesh.
var faces: Array = []
var hanging: Array[Node3D] = []


func _ready() -> void:
	_bake_pictures()
	for variant: StringName in DRESS:
		var giant: bool = variant in BODY
		var holder := Node3D.new()
		add_child(holder)
		var look := await _model(holder, giant)
		rng.seed = 7
		hanging.clear()
		call(DRESS[variant], look)
		_save(variant)
		holder.queue_free()
		await get_tree().process_frame
	get_tree().quit()


func _bake_pictures() -> void:
	for variant: StringName in BODY:
		_ramp(load(TEXTURES + "ice_golem.png"), BODY[variant]).save_png(TEXTURES + "boss_%s.png" % variant)
	for variant: StringName in ITEM:
		var item := (load(ITEMS + ITEM[variant][0]) as PackedScene).instantiate()
		var mesh := item.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
		var own := mesh.get_active_material(0) as BaseMaterial3D
		_ramp(own.albedo_texture, ITEM[variant][1]).save_png(TEXTURES + "boss_%s_item.png" % variant)
		item.free()


func _ramp(texture: Texture2D, stops: Array) -> Image:
	var image := texture.get_image()
	if image.is_compressed():
		image.decompress()
	image.convert(Image.FORMAT_RGB8)
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array(stops.map(func(stop: Array) -> float: return stop[0]))
	ramp.colors = PackedColorArray(stops.map(func(stop: Array) -> Color: return Color(stop[1])))
	for y in image.get_height():
		for x in image.get_width():
			image.set_pixel(x, y, ramp.sample(image.get_pixel(x, y).get_luminance()))
	return image


## Everything pinned to one bone becomes one mesh; each hook's chain becomes one of its own.
func _save(variant: StringName) -> void:
	var by_bone := {}
	var growths := Growths.new()
	for node: Node3D in hanging:
		var hold := node.get_parent() as BoneAttachment3D
		var data := _empty()
		for piece: MeshInstance3D in node.get_children():
			_append(data, piece, Transform3D(Basis(), -node.global_position) * piece.global_transform)
		growths.hang_bones.append(StringName(hold.bone_name))
		growths.hang_at.append(node.position)
		growths.hang_meshes.append(_mesh(data))
	for hold: BoneAttachment3D in skeleton.find_children("*", "BoneAttachment3D", false, false):
		var index := skeleton.find_bone(hold.bone_name)
		var space := (skeleton.global_transform * skeleton.get_bone_global_pose(index)).affine_inverse()
		for piece in hold.get_children():
			if piece is MeshInstance3D and piece.has_meta(&"tone"):
				if not by_bone.has(hold.bone_name):
					by_bone[hold.bone_name] = _empty()
				_append(by_bone[hold.bone_name], piece, space * (piece as MeshInstance3D).global_transform)
	for bone: String in by_bone:
		growths.bones.append(StringName(bone))
		growths.meshes.append(_mesh(by_bone[bone]))
	var error := ResourceSaver.save(growths, OUT % variant, ResourceSaver.FLAG_COMPRESS)
	print("%s: %d bones, %d hooks, %s" % [variant, growths.bones.size(), growths.hang_bones.size(), error_string(error)])


func _empty() -> Dictionary:
	return {"points": PackedVector3Array(), "normals": PackedVector3Array(), "colors": PackedColorArray(),
			"order": PackedInt32Array()}


func _append(data: Dictionary, piece: MeshInstance3D, at: Transform3D) -> void:
	var arrays := piece.mesh.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var colors: Variant = arrays[Mesh.ARRAY_COLOR]
	var tone: Color = piece.get_meta(&"tone")
	var base: int = data.points.size()
	var turn := at.basis.inverse().transposed()
	for i in points.size():
		data.points.append(at * points[i])
		data.normals.append((turn * normals[i]).normalized())
		data.colors.append(colors[i] if colors != null and tone.a < 0.0 else tone)
	var order: Variant = arrays[Mesh.ARRAY_INDEX]
	if order == null:
		order = PackedInt32Array(range(points.size()))
	for i: int in order:
		data.order.append(base + i)


func _mesh(data: Dictionary) -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = data.points
	arrays[Mesh.ARRAY_NORMAL] = data.normals
	arrays[Mesh.ARRAY_COLOR] = data.colors
	arrays[Mesh.ARRAY_INDEX] = data.order
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


func _model(holder: Node3D, giant: bool) -> Node3D:
	var look := Node3D.new()
	look.set_script(Composite if giant else Golem)
	if giant:
		look.set(&"kind", &"ice_giant")
	holder.add_child(look)
	var player := look.find_child("AnimationPlayer", true, false) as AnimationPlayer
	player.play(&"general/Idle_A")
	player.seek(0.0, true)
	player.pause()
	for i in 3:
		await get_tree().process_frame
	skeleton = look.find_child("Skeleton3D", true, false) as Skeleton3D
	_collect(look)
	return look

# --- the posed surface ---

func _collect(look: Node3D) -> void:
	faces.clear()
	for mesh: MeshInstance3D in look.find_children("*", "MeshInstance3D", true, false):
		if not mesh.is_visible_in_tree() or mesh.mesh is SphereMesh or String(mesh.name).contains("Axe") \
				or String(mesh.get_parent().name).contains("Axe"):
			continue
		var skinned := mesh.skin != null
		var posed: Mesh = mesh.bake_mesh_from_current_skeleton_pose() if skinned else mesh.mesh
		var rigid := ""
		var up: Node = mesh.get_parent()
		while up != look and rigid == "":
			if up is BoneAttachment3D:
				rigid = (up as BoneAttachment3D).bone_name
			up = up.get_parent()
		for surface in posed.get_surface_count():
			var arrays := posed.surface_get_arrays(surface)
			var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var order: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null \
					else PackedInt32Array(range(points.size()))
			var source := mesh.mesh.surface_get_arrays(surface) if skinned else []
			for i in range(0, order.size(), 3):
				var bone := rigid
				if skinned:
					bone = _bone_of(mesh.skin, source, order[i])
				faces.append([mesh.global_transform * points[order[i]], mesh.global_transform * points[order[i + 1]],
						mesh.global_transform * points[order[i + 2]], bone, mesh])

func _bone_of(skin: Skin, arrays: Array, vertex: int) -> String:
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var per := weights.size() / (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	var best := 0
	for k in per:
		if weights[vertex * per + k] > weights[vertex * per + best]:
			best = k
	var bind := bones[vertex * per + best]
	var named := String(skin.get_bind_name(bind))
	return named if named != "" else skeleton.get_bone_name(skin.get_bind_bone(bind))

## First surface met from 'from' going 'way': {at, normal, bone}, empty on a miss. only keeps faces
## whose bone (or mesh) it accepts.
func _ray(from: Vector3, way: Vector3, only := Callable()) -> Dictionary:
	way = way.normalized()
	var best := INF
	var hit := {}
	for face: Array in faces:
		if only.is_valid() and not only.call(face[3], face[4]):
			continue
		var at: Variant = Geometry3D.ray_intersects_triangle(from, way, face[0], face[1], face[2])
		if at == null:
			continue
		var far := from.distance_to(at)
		if far < best:
			best = far
			var normal := ((face[2] - face[0]) as Vector3).cross(face[1] - face[0]).normalized()
			if normal.dot(way) > 0.0:
				normal = -normal
			hit = {"at": at, "normal": normal, "bone": face[3]}
	return hit

## Puts node on bone where it stands now.
func _pin(node: Node3D, bone: String) -> void:
	var index := skeleton.find_bone(bone)
	var hold := Dress._attach(skeleton, bone)
	var base := skeleton.global_transform * skeleton.get_bone_global_pose(index)
	var world := node.global_transform
	node.get_parent().remove_child(node)
	hold.add_child(node)
	node.transform = base.affine_inverse() * world

func _bone_at(name: String) -> Vector3:
	return skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone(name)).origin

# --- pieces ---

func _flat(color: Color, metal := false) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.6 if metal else 1.0
	return material

func _face(tool: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, ca: Color, cb: Color, cc: Color) -> void:
	var normal := (c - a).cross(b - a)
	if normal.length_squared() < 1e-9:
		return
	var outward := (a + b + c) / 3.0
	outward.y = 0.0
	if normal.dot(outward) < 0.0:
		var p := b; b = c; c = p
		var q := cb; cb = cc; cc = q
		normal = -normal
	tool.set_normal(normal.normalized())
	for pair: Array in [[a, ca], [b, cb], [c, cc]]:
		tool.set_color(pair[1])
		tool.add_vertex(pair[0])

## A faceted six-sided crystal along +Y whose colour runs from the stone it breaks out of to its tip.
func _crystal_mesh(length: float, radius: float, stone: Color, tip: Color) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var levels := [[0.0, 0.8, 0.0], [0.3, 1.0, 0.3], [0.72, 0.74, 0.75]]
	var rings: Array = []
	var turn := rng.randf() * TAU
	for level: Array in levels:
		var ring: Array[Vector3] = []
		for k in 6:
			var a := turn + TAU * k / 6.0
			var r: float = radius * level[1] * rng.randf_range(0.85, 1.15)
			ring.append(Vector3(cos(a) * r, length * level[0], sin(a) * r))
		var color := stone.lerp(tip, level[2])
		color.a = level[2] * level[2]
		rings.append([ring, color])
	var point := Vector3(rng.randf_range(-0.2, 0.2) * radius, length, rng.randf_range(-0.2, 0.2) * radius)
	var bright := tip.lightened(0.35)
	bright.a = 1.0
	for i in rings.size() - 1:
		for k in 6:
			var j := (k + 1) % 6
			var low: Array = rings[i]
			var high: Array = rings[i + 1]
			_face(tool, low[0][k], low[0][j], high[0][j], low[1], low[1], high[1])
			_face(tool, low[0][k], high[0][j], high[0][k], low[1], high[1], high[1])
	var last: Array = rings[-1]
	for k in 6:
		_face(tool, last[0][k], last[0][(k + 1) % 6], point, last[1], last[1], bright)
	return tool.commit()

func _spawn(mesh: Mesh, material: Material, at: Transform3D) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = material
	var tone := Color(0, 0, 0, -1.0)
	if material is StandardMaterial3D and material != gem:
		var flat := (material as StandardMaterial3D).albedo_color
		tone = Color(flat.r, flat.g, flat.b, 0.0)
	node.set_meta(&"tone", tone)
	add_child(node)
	node.global_transform = at
	return node

## A crystal rooted in the surface at hit, leaning toward lean; its foot is buried.
func _spike(hit: Dictionary, lean: Vector3, length: float, radius: float, stone: Color, tip: Color) -> void:
	var way := ((hit.normal as Vector3) + lean).normalized()
	var buried := radius * 1.3
	var basis := Basis(Quaternion(Vector3.UP, way))
	var node := _spawn(_crystal_mesh(length + buried, radius, stone, tip), gem, Transform3D(basis, hit.at - way * buried))
	_pin(node, hit.bone)

## Lumps of the host's own material pushed up round a growth.
func _rubble(hit: Dictionary, spread: float, size: float, stone: Color, count: int) -> void:
	var normal: Vector3 = hit.normal
	var side := normal.cross(Vector3.RIGHT if absf(normal.x) < 0.9 else Vector3.UP).normalized()
	for k in count:
		var out := side.rotated(normal, TAU * k / count + rng.randf_range(-0.3, 0.3)) * spread
		var near := _ray(hit.at + out + normal * 0.5, -normal)
		if near.is_empty() or (near.at as Vector3).distance_to(hit.at) > spread * 2.2:
			continue
		var lump := SphereMesh.new()
		var r := size * rng.randf_range(0.7, 1.2)
		lump.radius = r
		lump.height = r * 0.9
		lump.radial_segments = 5
		lump.rings = 2
		var basis := Basis(Quaternion(Vector3.UP, near.normal))
		_pin(_spawn(lump, _flat(stone), Transform3D(basis, near.at - (near.normal as Vector3) * r * 0.22)), near.bone)

## One big crystal and its brood, each with its own foot on the surface.
func _cluster(from: Vector3, way: Vector3, length: float, radius: float, stone: Color, tip: Color, small: int,
		only := Callable()) -> void:
	var hit := _ray(from, way, only)
	if hit.is_empty():
		push_warning("cluster missed")
		return
	var lean: Vector3 = -way.normalized() * 0.5 + Vector3.UP * 0.6
	_spike(hit, lean, length, radius, stone, tip)
	var normal: Vector3 = hit.normal
	var side := normal.cross(Vector3.RIGHT if absf(normal.x) < 0.9 else Vector3.UP).normalized()
	for k in small:
		var out := side.rotated(normal, TAU * k / small + 0.4) * radius * rng.randf_range(1.2, 1.6)
		var near := _ray(hit.at + out + normal * 0.6, -normal, only)
		if near.is_empty() or (near.at as Vector3).distance_to(hit.at) > radius * 4.0:
			continue
		_spike(near, lean * 0.7 + out.normalized() * 0.55, length * rng.randf_range(0.3, 0.55), radius * rng.randf_range(0.45, 0.62),
				stone, tip)
	_rubble(hit, radius * 1.15, radius * 0.42, stone.darkened(0.25), 6)

func _link(at: Vector3, along: Vector3, out: Vector3, index: int, material: Material) -> MeshInstance3D:
	var ring := TorusMesh.new()
	ring.inner_radius = 0.05
	ring.outer_radius = 0.105
	ring.rings = 10
	ring.ring_segments = 5
	# Links alternate between lying on the surface and standing across it.
	var x := along.normalized()
	var y := (out - x * out.dot(x)).normalized()
	var basis := Basis(x, y, x.cross(y))
	if index % 2 == 1:
		basis = Basis(x, x.cross(y), -y)
	return _spawn(ring, material, Transform3D(basis.scaled_local(Vector3(1.25, 1, 1)), at))

## A chain lying on the front of the body from a to b (sides from its middle, heights from the floor).
func _chain_over(look: Node3D, a: Vector2, b: Vector2, material: Material) -> void:
	var count := int(a.distance_to(b) / 0.15)
	var middle := look.global_position.x
	var points: Array = []
	for i in count + 1:
		var p := a.lerp(b, float(i) / count)
		var hit := _ray(Vector3(middle + p.x, p.y, 6.0), Vector3(0, 0, -1))
		if not hit.is_empty() and (hit.at as Vector3).z > -0.2:
			points.append([(hit.at as Vector3) + Vector3(0, 0, 0.06), hit.bone])
	for i in points.size() - 1:
		var from: Vector3 = points[i][0]
		var to: Vector3 = points[i + 1][0]
		# Bridged where the body steps back, so the links stay joined.
		var steps := maxi(1, int(ceil(from.distance_to(to) / 0.16)))
		for k in steps:
			_pin(_link(from.lerp(to, float(k) / steps), to - from, Vector3(0, 0, 1), i + k, material), points[i][1])

## A node on bone that stays upright, for what hangs from it.
func _anchor(at: Vector3, bone: String) -> Node3D:
	var node := Node3D.new()
	add_child(node)
	node.global_position = at
	_pin(node, bone)
	hanging.append(node)
	return node

func _put_under(node: Node3D, parent: Node3D) -> void:
	var world := node.global_transform
	node.get_parent().remove_child(node)
	parent.add_child(node)
	node.global_transform = world

## Links hanging straight down from a point; returns the anchor and the last link's place.
func _dangle(from: Vector3, count: int, material: Material, bone: String) -> Array:
	var anchor := _anchor(from, bone)
	var at := from
	for i in count:
		at = from + Vector3(0, -0.15 * i, 0)
		_put_under(_link(at, Vector3.DOWN, Vector3(0, 0, 1), i, material), anchor)
	return [anchor, at]

## A meat hook under end.
func _hook(anchor: Node3D, end: Vector3, material: Material) -> void:
	var centre := end + Vector3(0, -0.3, 0)
	var points: Array[Vector3] = [end]
	for k in 8:
		var a := PI * 0.5 - TAU * 0.68 * k / 7.0
		points.append(centre + Vector3(cos(a) * 0.17, sin(a) * 0.17, 0))
	for i in points.size() - 1:
		var from := points[i]
		var to := points[i + 1]
		var rod := CylinderMesh.new()
		var last := i == points.size() - 2
		rod.bottom_radius = 0.05
		rod.top_radius = 0.0 if last else 0.05
		rod.height = from.distance_to(to) + (0.12 if last else 0.04)
		rod.radial_segments = 6
		var node := _spawn(rod, material, Transform3D(Basis(Quaternion(Vector3.UP, (to - from).normalized())), (from + to) * 0.5))
		_put_under(node, anchor)

## An iron cuff that follows the limb's own section, with a broken chain hanging from its outer side.
func _cuff(elbow: String, hand: String, t: float, material: Material) -> void:
	var a := _bone_at(elbow)
	var b := _bone_at(hand)
	var axis := (b - a).normalized()
	var first := axis.cross(Vector3.FORWARD).normalized()
	var limb := func(bone: String, _mesh: Variant) -> bool: return bone == elbow or bone == hand
	var rows: Array = []
	for edge: float in [-0.11, 0.11]:
		var centre := a.lerp(b, t) + axis * edge
		var row: Array = []
		for k in 24:
			var out := first.rotated(axis, TAU * k / 24.0)
			var hit := _ray(centre + out * 1.4, -out, limb)
			var skin: Vector3 = hit.at if not hit.is_empty() else centre + out * 0.2
			row.append([skin, out])
		rows.append(row)
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var quad := func(p: Vector3, q: Vector3, r: Vector3, s: Vector3, normal: Vector3) -> void:
		for corners: Array in [[p, q, r], [p, r, s]]:
			if (corners[2] - corners[0] as Vector3).cross(corners[1] - corners[0]).dot(normal) < 0.0:
				corners = [corners[0], corners[2], corners[1]]
			tool.set_normal(normal)
			for v: Vector3 in corners:
				tool.add_vertex(v)
	var outer: Vector3 = Vector3.ZERO
	var side := signf(a.x - _bone_at("B-hips").x)
	for k in 24:
		var j := (k + 1) % 24
		var out: Vector3 = rows[0][k][1]
		var low_k: Vector3 = rows[0][k][0] + out * 0.07
		var low_j: Vector3 = rows[0][j][0] + rows[0][j][1] * 0.07
		var high_k: Vector3 = rows[1][k][0] + out * 0.07
		var high_j: Vector3 = rows[1][j][0] + rows[1][j][1] * 0.07
		quad.call(low_k, low_j, high_j, high_k, out)
		quad.call(rows[0][k][0], rows[0][j][0], low_j, low_k, -axis)
		quad.call(high_k, high_j, rows[1][j][0], rows[1][k][0], axis)
		if outer == Vector3.ZERO or high_k.x * side > outer.x * side:
			outer = high_k
		if k % 4 == 0:
			var bolt := SphereMesh.new()
			bolt.radius = 0.04
			bolt.height = 0.07
			bolt.radial_segments = 6
			bolt.rings = 2
			_pin(_spawn(bolt, material, Transform3D(Basis(), (low_k + high_k) * 0.5 + out * 0.01)), elbow)
	_pin(_spawn(tool.commit(), material, Transform3D.IDENTITY), elbow)
	_dangle(outer + Vector3(side * 0.05, -0.05, 0), 5, material, elbow)

# --- what each boss wears ---

func _no_axe(look: Node3D) -> void:
	for node: Node in look.find_children("*Axe*", "", true, false):
		(node as Node3D).visible = false

## Short iron thorns driven into both shoulders.
func _thorns(color: Color, tip: Color, long: float) -> void:
	var top := _bone_at("head").y + 3.0
	var shoulder := _bone_at("upperarm.l")
	var middle := _bone_at("head").x
	for side: float in [-1.0, 1.0]:
		for k in 3:
			var hit := _ray(Vector3(middle + side * (1.08 + k * 0.23), top, shoulder.z), Vector3.DOWN)
			if not hit.is_empty():
				_spike(hit, Vector3(side * 0.25, 1.2, -0.1), long * (1.0 - k * 0.2), 0.13, color, tip)

func _dress_a(look: Node3D) -> void:
	var iron := _flat(Color("23242a"), true)
	var rust := _flat(Color("8a5a38"), true)
	_thorns(Color("2c2d33"), Color("a09c92", 0.0), 0.5)
	var chest := _bone_at("chest").y
	_chain_over(look, Vector2(-0.95, chest + 0.55), Vector2(0.75, chest - 0.55), rust)
	_chain_over(look, Vector2(0.95, chest + 0.55), Vector2(-0.75, chest - 0.55), rust)
	var hand := _bone_at("handslot.l")
	var chain := _dangle(hand + Vector3(0, -0.05, 0.12), 6, iron, "handslot.l")
	_hook(chain[0], chain[1], rust)

func _dress_b(look: Node3D) -> void:
	_no_axe(look)
	_thorns(Color("17525a"), Color("cfe6dc", 0.0), 0.5)

func _dress_c(look: Node3D) -> void:
	_no_axe(look)
	for index in 2:
		var head := (look.get(&"_heads") as Array)[index][0] as MeshInstance3D
		var box := head.global_transform * head.get_aabb()
		var tip := Color("e3a8ff") if box.get_center().x < look.global_position.x else Color("9fe8ff")
		var skull := func(_bone: String, mesh: Variant) -> bool: return mesh == head
		for k in 5:
			var a := PI * (0.15 + 0.175 * k)
			var from := box.get_center() + Vector3(cos(a) * box.size.x * 0.2, box.size.y, sin(a) * box.size.z * 0.1)
			var hit := _ray(from, Vector3.DOWN, skull)
			if not hit.is_empty():
				_spike(hit, Vector3(cos(a) * 0.45, 0.9, -0.2), 0.42 if k == 2 else 0.28, 0.07, Color("443a78"), tip)
	var iron := _flat(Color("24262c"), true)
	var hips := _bone_at("hips")
	for k in 3:
		var hit := _ray(Vector3(look.global_position.x + (k - 1) * 0.55, hips.y + 0.2, 6.0), Vector3(0, 0, -1))
		if hit.is_empty():
			continue
		var from: Vector3 = (hit.at as Vector3) + Vector3(0, 0, 0.08)
		var chain := _dangle(from, 3 if k != 1 else 4, iron, hit.bone)
		var end: Vector3 = chain[1]
		# A soul shard in an iron cap, hung on the chain.
		var cap := CylinderMesh.new()
		cap.top_radius = 0.05
		cap.bottom_radius = 0.13
		cap.height = 0.11
		cap.radial_segments = 6
		_put_under(_spawn(cap, iron, Transform3D(Basis(), end + Vector3(0, -0.12, 0))), chain[0])
		var drop := _crystal_mesh(0.36, 0.12, Color("7a4bd0"), Color("f0c8ff"))
		_put_under(_spawn(drop, gem, Transform3D(Basis(Vector3.RIGHT, PI), end + Vector3(0, -0.14, 0))), chain[0])

func _dress_e(look: Node3D) -> void:
	var stone := Color("354d75")
	var tip := Color("7ff0ff")
	var top := _bone_at("B-head").y + 2.0
	var left := _bone_at("B-upperArm.L")
	var right := _bone_at("B-upperArm.R")
	var big := left if left.x < right.x else right
	var little := right if left.x < right.x else left
	_cluster(Vector3(big.x * 1.0 + signf(big.x - look.global_position.x) * 0.15, top, big.z - 0.15), Vector3.DOWN, 0.85, 0.17, stone, tip, 4)
	_cluster(Vector3(little.x + signf(little.x - look.global_position.x) * 0.15, top, little.z - 0.15), Vector3.DOWN, 0.5, 0.12, stone, tip, 3)
	var chest := _bone_at("B-chest")
	_cluster(Vector3(chest.x - 0.25, chest.y + 0.35, -6.0), Vector3(0, 0, 1), 0.6, 0.14, stone, tip, 3)
	var side := "L" if _bone_at("B-hand.L").x > look.global_position.x else "R"
	var arm := _bone_at("B-forearm." + side).lerp(_bone_at("B-hand." + side), 0.4)
	var limb := func(bone: String, _mesh: Variant) -> bool: return bone == "B-forearm." + side or bone == "B-hand." + side
	_cluster(arm + Vector3(2.0, 0.5, 0), Vector3(-1.0, -0.25, 0), 0.42, 0.105, stone, tip, 2, limb)

func _dress_f(look: Node3D) -> void:
	var stone := Color("302944")
	var head := _bone_at("B-head")
	var skull := func(bone: String, _mesh: Variant) -> bool: return bone == "B-head" or bone == "B-jaw"
	for k in 7:
		var a := TAU * k / 7.0 + PI * 0.5
		var hit := _ray(head + Vector3(cos(a) * 0.23, 2.0, sin(a) * 0.19 - 0.02), Vector3.DOWN, skull)
		if not hit.is_empty():
			_spike(hit, Vector3(cos(a) * 0.45, 1.0, sin(a) * 0.4), 0.55 if k % 2 == 0 else 0.34, 0.085, stone, Color("cfeaff"))
	for name: String in ["B-upperArm.L", "B-upperArm.R"]:
		var shoulder := _bone_at(name)
		var side := signf(shoulder.x - look.global_position.x)
		for k in 3:
			var from := Vector3(shoulder.x + side * (k * 0.2 - 0.05), head.y + 2.0, shoulder.z - 0.12)
			var hit := _ray(from, Vector3.DOWN)
			if not hit.is_empty():
				_spike(hit, Vector3(side * 0.45, 0.5, -0.35), 0.6 - k * 0.12, 0.14, stone, Color("6a5a8c", 0.0))
				_rubble(hit, 0.17, 0.07, stone, 4)
	var chest := _bone_at("B-chest")
	var heart := _ray(Vector3(head.x, chest.y + 0.12, 6.0), Vector3(0, 0, -1))
	if not heart.is_empty():
		for way: float in [1.0, -1.0]:
			var mesh := _crystal_mesh(0.34, 0.13, Color("8a4fd8"), Color("f2ccff"))
			var basis := Basis(Vector3.RIGHT, 0.0 if way > 0.0 else PI)
			_pin(_spawn(mesh, gem, Transform3D(basis, (heart.at as Vector3) + Vector3(0, 0, -0.02))), heart.bone)
		_rubble({"at": heart.at, "normal": Vector3(0, 0, 1), "bone": heart.bone}, 0.2, 0.085, stone, 7)
	var links := _flat(Color("6b6677"), true)
	_cuff("B-forearm.L", "B-hand.L", 0.4, links)
	_cuff("B-forearm.R", "B-hand.R", 0.4, links)
