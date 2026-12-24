extends Node3D
## Bakes the looks of campaign 1's bosses into entities/enemy/looks: for each look the repainted
## picture of its body (<look>.png), one picture all its decorations are painted from
## (<look>_parts.png, and <look>_glow.png where some of it shines) and the decorations themselves,
## seated on the posed model and joined into one mesh per bone (<look>.res, look_parts.gd).
## Run it with a window, then let the editor import the pictures:
##   godot --path . tools/boss_looks/bake_boss_looks.tscn

const Parts := preload("res://entities/enemy/looks/look_parts.gd")
const OUT := "res://entities/enemy/looks/"
const EB := "res://contents/assets/characters/enemy and boss/"
const CHARS := EB + "characters/gltf/"
const ITEMS := EB + "assets/gltf/"
const HERO := "res://contents/assets/characters/commander/Assets/gltf/"
const PROPS := "res://contents/assets/environment/kaykit_cave/halloween/"
const WORM := EB + "skeletal_centipede/skeletal_centipede.glb"
const ANIMS := "res://contents/assets/characters/additional animations/Animations/gltf/Rig_%s/Rig_%s_General.glb"

## Look -> builder, colours: bone, armour, cloth.
const CAST := {
	&"gatebreaker": ["_ram", ["e6ddcc", "776d66", "991f47"]],
	&"white_bone": ["_brood", ["dcd0bc", "6b5a52", "7a2440"]],
	&"iron_wall": ["_wall", ["cfcac0", "555c64", "8a2440"]],
	&"stinger": ["_sting", ["dcc69c", "7a4a30", "8a2a3c"]],
	&"butcher": ["_butcher", ["dcc2b4", "5a3a34", "a01c30"]],
	&"night_blade": ["_blades", ["6a6470", "26222a", "991f2f"]],
	&"soul_caller": ["_caller", ["e8e0d0", "3a3358", "2a2442"]],
	&"underlord": ["_lich", ["e8e0d0", "2c2740", "1f1a30"]],
}
## The decorations' picture: strips of paint, dark end to light end, on its left half; pictures of the
## pack's own items on its right.
const SHEET := 512
const STRIP := Vector2i(32, 128)
const PICTURE := 256

var rng := RandomNumberGenerator.new()
var skeleton: Skeleton3D
var player: AnimationPlayer
var look: Node3D
var colours: Array
## Triangles of the posed body: three corners and the bone they follow.
var faces: Array = []
var parts: Resource
var id: StringName
var sheet: Image
var shine: Image
var shines := false
var strips: Dictionary = {}
var pictures: Array[Image] = []


func _ready() -> void:
	var only := OS.get_cmdline_user_args()
	for name: StringName in CAST:
		if not only.is_empty() and not String(name) in only:
			continue
		id = name
		rng.seed = 11 + CAST.keys().find(name)
		colours = CAST[name][1]
		parts = Parts.new()
		sheet = Image.create_empty(SHEET, SHEET, false, Image.FORMAT_RGB8)
		shine = Image.create_empty(SHEET, SHEET, false, Image.FORMAT_RGB8)
		shines = false
		strips.clear()
		pictures.clear()
		look = Node3D.new()
		add_child(look)
		await call(CAST[name][0])
		_save()
		look.free()
	get_tree().quit()


func _save() -> void:
	var by_bone := {}
	var loose := []
	for hold: BoneAttachment3D in skeleton.find_children("*", "BoneAttachment3D", false, false):
		var bone := StringName(hold.bone_name)
		var space := (skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone(bone))).affine_inverse()
		for item: Node3D in hold.get_children():
			if item.has_meta(&"give"):
				var data := _empty()
				_gather(data, item, item.global_transform.affine_inverse())
				parts.cloth_bones.append(bone)
				parts.cloth_at.append(space * item.global_transform)
				parts.cloth_meshes.append(_joined(data))
				parts.cloth_give.append(item.get_meta(&"give"))
				continue
			if item.has_meta(&"loose"):
				var data := _empty()
				_gather(data, item, space)
				loose.append([bone, data])
				continue
			if not by_bone.has(bone):
				by_bone[bone] = _empty()
			_gather(by_bone[bone], item, space)
	for bone: StringName in by_bone:
		parts.bones.append(bone)
		parts.meshes.append(_joined(by_bone[bone]))
	for entry: Array in loose:
		parts.bones.append(entry[0])
		parts.meshes.append(_joined(entry[1]))
	parts.loose = loose.size()
	if not strips.is_empty() or not pictures.is_empty():
		sheet.save_png(OUT + "%s_parts.png" % id)
		if shines:
			shine.resize(SHEET / 2, SHEET / 2, Image.INTERPOLATE_NEAREST)
			shine.save_png(OUT + "%s_glow.png" % id)
	var error := OK
	if not parts.bones.is_empty() or parts.weapon != null or parts.tail != null:
		error = ResourceSaver.save(parts, OUT + "%s.res" % id, ResourceSaver.FLAG_COMPRESS)
	print("%s: %d bones, %d cloths, %d strips, %d pictures, %s" % [id, parts.bones.size(), parts.cloth_bones.size(),
			strips.size(), pictures.size(), error_string(error)])

# --- joining ---

func _empty() -> Dictionary:
	return {"points": PackedVector3Array(), "normals": PackedVector3Array(), "uvs": PackedVector2Array(),
			"order": PackedInt32Array(), "joints": PackedInt32Array()}


## Adds every mesh under node to data, moved into space (from the world).
func _gather(data: Dictionary, node: Node, space: Transform3D, joint := 0) -> void:
	var meshes := node.find_children("*", "MeshInstance3D", true, false)
	if node is MeshInstance3D:
		meshes.append(node)
	for piece: MeshInstance3D in meshes:
		for surface in piece.mesh.get_surface_count():
			_append(data, piece, surface, space * piece.global_transform, joint)


func _append(data: Dictionary, piece: MeshInstance3D, surface: int, at: Transform3D, joint: int) -> void:
	var arrays := piece.mesh.surface_get_arrays(surface)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var uvs := _painted_uvs(piece, arrays)
	var base: int = data.points.size()
	var turn := at.basis.inverse().transposed()
	for i in points.size():
		data.points.append(at * points[i])
		data.normals.append((turn * normals[i]).normalized())
		data.joints.append(joint)
	data.uvs.append_array(uvs)
	var order: Variant = arrays[Mesh.ARRAY_INDEX]
	if order == null:
		order = PackedInt32Array(range(points.size()))
	for i: int in order:
		data.order.append(base + i)


## Where each corner of a piece finds its paint on the sheet.
func _painted_uvs(piece: MeshInstance3D, arrays: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var material := piece.material_override
	if material != null and material.has_meta(&"picture"):
		var own: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
		var slot := _picture(material.get_meta(&"picture"))
		for uv in own:
			uv = Vector2(fposmod(uv.x, 1.0), fposmod(uv.y, 1.0)).clamp(Vector2.ONE * 0.004, Vector2.ONE * 0.996)
			out.append((Vector2(PICTURE, slot * PICTURE) + uv * PICTURE) / SHEET)
		return out
	var drawn := piece.mesh.has_meta(&"ramp") and (material == null or not material.has_meta(&"glow"))
	var ramp: Array = piece.mesh.get_meta(&"ramp") if drawn else material.get_meta(&"ramp")
	var strip := _strip(ramp, 0.0 if material == null else material.get_meta(&"glow", 0.0))
	var room := Vector2(STRIP) - Vector2.ONE * 3.0
	if piece.mesh.has_meta(&"ramp"):
		for uv: Vector2 in arrays[Mesh.ARRAY_TEX_UV]:
			out.append((Vector2(strip) + Vector2.ONE * 1.5 + uv * room) / SHEET)
		return out
	var box := AABB(points[0], Vector3.ZERO)
	for point in points:
		box = box.expand(point)
	for point in points:
		var from_foot := inverse_lerp(box.position.y, box.end.y, point.y) if box.size.y > 0.001 else 0.5
		var round_it := absf(atan2(point.x, point.z)) / PI
		out.append((Vector2(strip) + Vector2.ONE * 1.5 + Vector2(round_it, from_foot) * room) / SHEET)
	return out


## The corner of the strip of paint that runs from one colour to another, painted on first use with
## brush strokes along it and a worn light edge at its far end.
func _strip(ramp: Array, glow: float) -> Vector2i:
	var from: Color = ramp[0]
	var to: Color = ramp[1]
	var key := "%s %s %.2f" % [from.to_html(false), to.to_html(false), glow]
	if strips.has(key):
		return strips[key]
	var index := strips.size()
	assert(index < 32, "the sheet has room for 32 strips of paint")
	var at := Vector2i(index % 8 * STRIP.x, index / 8 * STRIP.y)
	strips[key] = at
	var strokes := FastNoiseLite.new()
	strokes.seed = index * 7 + 3
	strokes.frequency = 0.16
	for y in STRIP.y:
		for x in STRIP.x:
			var t := float(y) / (STRIP.y - 1)
			var stroke := strokes.get_noise_2d(x * 1.6, y * 0.18) * 0.34 + strokes.get_noise_2d(x * 0.7 + 90.0, y * 0.55) * 0.18
			var tone := from.lerp(to, t)
			if glow <= 0.0:
				tone = tone * (1.0 + stroke) * (1.0 + 0.16 * smoothstep(0.9, 1.0, t))
			tone.a = 1.0
			sheet.set_pixel(at.x + x, at.y + y, tone.clamp())
			if glow > 0.0:
				shines = true
				shine.set_pixel(at.x + x, at.y + y, tone * glow)
	return at


## Which of the sheet's two places an item's picture has.
func _picture(image: Image) -> int:
	var slot := pictures.find(image)
	if slot < 0:
		slot = pictures.size()
		assert(slot < 2, "the sheet has room for two pictures")
		pictures.append(image)
		var small := image.duplicate() as Image
		small.resize(PICTURE, PICTURE, Image.INTERPOLATE_BILINEAR)
		sheet.blit_rect(small, Rect2i(0, 0, PICTURE, PICTURE), Vector2i(PICTURE, slot * PICTURE))
	return slot


func _joined(data: Dictionary, skinned := false) -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = data.points
	arrays[Mesh.ARRAY_NORMAL] = data.normals
	arrays[Mesh.ARRAY_TEX_UV] = data.uvs
	arrays[Mesh.ARRAY_INDEX] = data.order
	if skinned:
		var bones := PackedInt32Array()
		var weights := PackedFloat32Array()
		for joint: int in data.joints:
			bones.append_array([joint, 0, 0, 0])
			weights.append_array([1.0, 0.0, 0.0, 0.0])
		arrays[Mesh.ARRAY_BONES] = bones
		arrays[Mesh.ARRAY_WEIGHTS] = weights
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## Makes node what the boss holds; its own axes are the hand slot's. size is in the sketch's metres.
func _hold(node: Node3D, size: float, at := Vector3.ZERO) -> void:
	add_child(node)
	node.transform = Transform3D(Basis().scaled(Vector3.ONE * size / _metre()), at)
	var data := _empty()
	_gather(data, node, Transform3D())
	parts.weapon = _joined(data)
	node.free()


## How long a unit of the skeleton is here.
func _metre() -> float:
	return skeleton.global_basis.get_scale().y

# --- bodies ---

## Stands a model height metres tall in its idle pose and keeps its surface for seating things on.
func _body(path: String, height: float, rig: String, clip: String) -> void:
	var model := (load(path) as PackedScene).instantiate() as Node3D
	look.add_child(model)
	var tall := 0.0
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		tall = maxf(tall, (mesh.global_transform * mesh.get_aabb()).end.y)
	model.scale *= height / tall
	skeleton = model.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var players := model.find_children("*", "AnimationPlayer", true, false)
	player = players[0] if not players.is_empty() else AnimationPlayer.new()
	if players.is_empty():
		model.add_child(player)
		player.root_node = ^".."
	if rig != "":
		player.add_animation_library(&"general", load(ANIMS % [rig, rig]))
	player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	player.play(clip)
	player.seek(0.05, true)


func _survey() -> void:
	for i in 3:
		await get_tree().process_frame
	faces.clear()
	for mesh: MeshInstance3D in look.find_children("*", "MeshInstance3D", true, false):
		if mesh.skin == null or not mesh.is_visible_in_tree():
			continue
		var posed := mesh.bake_mesh_from_current_skeleton_pose()
		for surface in posed.get_surface_count():
			var points: PackedVector3Array = posed.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]
			var order: PackedInt32Array = posed.surface_get_arrays(surface)[Mesh.ARRAY_INDEX]
			var bones := _bones_of(mesh, surface)
			for i in range(0, order.size(), 3):
				faces.append([mesh.global_transform * points[order[i]], mesh.global_transform * points[order[i + 1]],
						mesh.global_transform * points[order[i + 2]], bones[order[i]]])


## The bone each vertex mostly follows.
func _bones_of(mesh: MeshInstance3D, surface: int, rig: Skeleton3D = skeleton) -> PackedStringArray:
	var arrays := mesh.mesh.surface_get_arrays(surface)
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var count := (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	var per := weights.size() / count
	var names: PackedStringArray = []
	for bind in mesh.skin.get_bind_count():
		var named := String(mesh.skin.get_bind_name(bind))
		names.append(named if named != "" else rig.get_bone_name(mesh.skin.get_bind_bone(bind)))
	var out: PackedStringArray = []
	for v in count:
		var best := 0
		for k in per:
			if weights[v * per + k] > weights[v * per + best]:
				best = k
		out.append(names[bones[v * per + best]])
	return out


## Takes off every triangle that follows a bone starting with one of these names and keeps the body so.
func _cut(drop: PackedStringArray) -> void:
	for mesh: MeshInstance3D in look.find_children("*", "MeshInstance3D", true, false):
		if not mesh.visible:
			continue
		var left := ArrayMesh.new()
		for shape in mesh.mesh.get_blend_shape_count():
			left.add_blend_shape((mesh.mesh as ArrayMesh).get_blend_shape_name(shape))
		left.blend_shape_mode = (mesh.mesh as ArrayMesh).blend_shape_mode
		for surface in mesh.mesh.get_surface_count():
			var arrays := mesh.mesh.surface_get_arrays(surface)
			arrays[Mesh.ARRAY_INDEX] = _kept(arrays[Mesh.ARRAY_INDEX], _bones_of(mesh, surface), drop, false)
			var wide := (arrays[Mesh.ARRAY_BONES] as PackedInt32Array).size() \
					== (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() * 8
			left.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, mesh.mesh.surface_get_blend_shape_arrays(surface), {},
					Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS if wide else 0)
		mesh.mesh = left
		parts.body = left


func _kept(order: PackedInt32Array, bones: PackedStringArray, names: PackedStringArray, keep: bool) -> PackedInt32Array:
	var out := PackedInt32Array()
	for t in range(0, order.size(), 3):
		var named := false
		for corner in 3:
			for name in names:
				named = named or bones[order[t + corner]].begins_with(name)
		if named == keep:
			out.append_array(order.slice(t, t + 3))
	return out


# --- colours ---

func _tone(index: int) -> Color:
	return Color(colours[index])


## Plain paint, a little darker at a piece's foot.
func _paint(color: Color) -> Material:
	var material := StandardMaterial3D.new()
	material.set_meta(&"ramp", [color * 0.74, color * 1.06])
	return material


func _shine(color: Color, energy: float) -> Material:
	var material := StandardMaterial3D.new()
	material.set_meta(&"ramp", [color, color])
	material.set_meta(&"glow", energy)
	return material


func _skin(image: Image) -> Material:
	var material := StandardMaterial3D.new()
	material.set_meta(&"picture", image)
	return material


func _keep(material: Material, name := "") -> void:
	(material.get_meta(&"picture") as Image).save_png(OUT + "%s%s.png" % [id, name])


## A picture of the pack turned to this boss's bone, armour and cloth, keeping its light and dark.
func _repaint(picture: Texture2D, worm: bool) -> Material:
	var image := picture.get_image()
	if image.is_compressed():
		image.decompress()
	image.clear_mipmaps()
	image.convert(Image.FORMAT_RGB8)
	image.resize(512, 512, Image.INTERPOLATE_BILINEAR)
	for y in 512:
		for x in 512:
			var old := image.get_pixel(x, y)
			var hue := old.h * 360.0
			var to := _tone(0)
			var mean := 0.92
			if worm:
				mean = 0.72
				if old.s >= 0.2 or old.v <= 0.4:
					to = _tone(2) if hue >= 295.0 or hue < 10.0 else _tone(1)
					mean = 0.35 if hue >= 295.0 or hue < 10.0 else 0.5
			elif old.s >= 0.25 and (hue > 295.0 or hue < 8.0):
				to = _tone(2)
				mean = 0.55
			elif old.s >= 0.25 and hue < 60.0:
				continue
			elif old.s >= 0.18 or old.v <= 0.72:
				to = _tone(1)
				mean = 0.5
			image.set_pixel(x, y, to * clampf(old.v / mean, 0.35, 1.35))
	return _skin(image)


## A picture run through a ramp from dark to light.
func _ramp(picture: Texture2D, stops: Array) -> Material:
	var image := picture.get_image()
	if image.is_compressed():
		image.decompress()
	image.clear_mipmaps()
	image.convert(Image.FORMAT_RGB8)
	image.resize(256, 256, Image.INTERPOLATE_BILINEAR)
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array(range(stops.size()).map(func(i: int) -> float: return 0.1 + 0.8 * i / (stops.size() - 1)))
	ramp.colors = PackedColorArray(stops.map(func(code: String) -> Color: return Color(code)))
	for y in 256:
		for x in 256:
			image.set_pixel(x, y, ramp.sample(image.get_pixel(x, y).get_luminance()))
	return _skin(image)


## An old picture of the same thing: its colours half gone and warmed.
func _age(picture: Texture2D) -> Material:
	var image := picture.get_image()
	if image.is_compressed():
		image.decompress()
	image.clear_mipmaps()
	image.convert(Image.FORMAT_RGB8)
	image.resize(256, 256, Image.INTERPOLATE_BILINEAR)
	for y in 256:
		for x in 256:
			var old := image.get_pixel(x, y)
			var grey := old.get_luminance()
			image.set_pixel(x, y, old.lerp(Color(grey, grey, grey), 0.6) * Color(0.95, 0.88, 0.82))
	return _skin(image)


## The mark drawn on the Necromancer's face, faintly tinted and faintly alight in <look>_face_glow.
## Only the drawn mark: the skin round it, the same all along a row, is left as it is.
func _sigil(painted: Material, tint: Color, strength: float) -> void:
	var image := painted.get_meta(&"picture") as Image
	var glow := Image.create_empty(image.get_width(), image.get_height(), false, Image.FORMAT_RGB8)
	# The head's two cells of the 8 by 4 picture.
	var cell := Vector2i(image.get_width() / 8, image.get_height() / 4)
	for y in range(3 * cell.y, 4 * cell.y):
		var skin := image.get_pixel(4 * cell.x + 1, y)
		for x in range(4 * cell.x, 6 * cell.x):
			if skin.get_luminance() - image.get_pixel(x, y).get_luminance() > 0.02:
				var tone := skin.lerp(tint, strength)
				image.set_pixel(x, y, tone)
				glow.set_pixel(x, y, tone)
	glow.save_png(OUT + "%s_face_glow.png" % id)


# --- pieces ---

func _at(bone: String) -> Vector3:
	return skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone(bone)).origin


## First surface met from 'from' going 'way': {at, normal, bone}, empty on a miss.
func _ray(from: Vector3, way: Vector3, only := "") -> Dictionary:
	way = way.normalized()
	var best := INF
	var hit := {}
	for face: Array in faces:
		if only != "" and not String(face[3]).begins_with(only):
			continue
		var at: Variant = Geometry3D.ray_intersects_triangle(from, way, face[0], face[1], face[2])
		if at != null and from.distance_to(at) < best:
			best = from.distance_to(at)
			hit = {"at": at, "bone": face[3]}
	return hit


## Puts something on a bone, standing at 'at' with its Y along up and its Z toward front.
func _put(node: Node3D, bone: String, at: Vector3, up: Vector3, front: Vector3, size := 1.0) -> Node3D:
	up = up.normalized()
	var side := up.cross(front).normalized()
	if side.length_squared() < 0.5:
		side = up.cross(Vector3.RIGHT if absf(up.x) < 0.9 else Vector3.BACK).normalized()
	var world := Transform3D(Basis(side, up, side.cross(up)).scaled(Vector3.ONE * size), at)
	var hold := BoneAttachment3D.new()
	skeleton.add_child(hold)
	hold.bone_name = bone
	hold.add_child(node)
	node.transform = (skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone(bone))).affine_inverse() * world
	return node


func _mesh(mesh: Mesh, material: Material = null) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = material
	return node


func _scene(path: String, material: Material = null) -> Node3D:
	var node := (load(path) as PackedScene).instantiate() as Node3D
	var meshes := node.find_children("*", "MeshInstance3D", true, false)
	if node is MeshInstance3D:
		meshes.append(node)
	if material != null:
		for mesh: MeshInstance3D in meshes:
			mesh.material_override = material
	return node


## A tapering, bending spike along +Y that curls toward +Z: horns, thorns, ribs and, flattened by
## thin, blades. Its colour runs from root to tip.
func _horn(length: float, radius: float, bend: float, root: Color, tip: Color, thin := 1.0, belly := 0.0) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(-1)
	const STEPS := 7
	const SIDES := 6
	var rings: Array = []
	var at := Vector3.ZERO
	for step in STEPS + 1:
		var t := float(step) / STEPS
		var a := bend * t
		var way := Vector3(0, cos(a), sin(a))
		var out := Vector3(0, -sin(a), cos(a))
		var wide := maxf(radius * (pow(1.0 - t, 0.8) + belly * sin(PI * minf(1.0, t * 1.25))), 0.004)
		var ring: Array[Vector3] = []
		for k in SIDES:
			var turn := TAU * k / SIDES
			ring.append(at + Vector3.RIGHT * cos(turn) * wide * thin + out * sin(turn) * wide)
		rings.append([ring, smoothstep(0.1, 1.0, t)])
		at += way * length / STEPS
	for step in STEPS:
		for k in SIDES:
			var j := (k + 1) % SIDES
			for corner: Array in [[0, k], [1, k], [1, j], [0, k], [1, j], [0, j]]:
				# Round it and back, so the strokes meet.
				tool.set_uv(Vector2(1.0 - absf(1.0 - 2.0 * corner[1] / SIDES), rings[step + corner[0]][1]))
				tool.add_vertex(rings[step + corner[0]][0][corner[1]])
	tool.generate_normals()
	var mesh := tool.commit()
	mesh.set_meta(&"ramp", [root, tip])
	return mesh


## Torn cloth hanging from a ring: from angle to angle (0 is the front), radius and height at the top
## and at the hem.
func _cloth(from: float, to: float, top: Vector2, hem: Vector2, root: Color, tip: Color, ragged: float, strips := 13) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(-1)
	for k in strips:
		var a := lerpf(from, to, float(k) / strips)
		var b := lerpf(from, to, float(k + 1) / strips)
		var low := hem.y + rng.randf_range(0.0, ragged)
		var corners := [Vector3(sin(a), 0, cos(a)), Vector3(sin(b), 0, cos(b)), Vector3(sin((a + b) * 0.5), 0, cos((a + b) * 0.5))]
		var mid := low + (top.y - low) * 0.32
		var wide := lerpf(hem.x, top.x, 0.32)
		var left := float(k % 2)
		var points := [[corners[0] * top.x + Vector3.UP * top.y, left, 0.0], [corners[1] * top.x + Vector3.UP * top.y, 1.0 - left, 0.0],
				[corners[1] * wide + Vector3.UP * mid, 1.0 - left, 0.6], [corners[0] * wide + Vector3.UP * mid, left, 0.6],
				[corners[2] * hem.x + Vector3.UP * low, 0.5, 1.0]]
		for i: int in [0, 1, 2, 0, 2, 3, 3, 2, 4]:
			tool.set_uv(Vector2(points[i][1], points[i][2]))
			tool.add_vertex(points[i][0])
	tool.generate_normals()
	var mesh := tool.commit()
	mesh.set_meta(&"ramp", [root, tip])
	return mesh


func _box(size: Vector3) -> BoxMesh:
	var mesh := BoxMesh.new()
	mesh.size = size
	return mesh


func _log(radius: float, end: float, length: float, sides := 7) -> CylinderMesh:
	var mesh := CylinderMesh.new()
	mesh.bottom_radius = radius
	mesh.top_radius = end
	mesh.height = length
	mesh.radial_segments = sides
	mesh.rings = 1
	return mesh


func _child(parent: Node3D, mesh: Mesh, material: Material, at: Vector3, turn := Vector3.ZERO) -> MeshInstance3D:
	var node := _mesh(mesh, material)
	parent.add_child(node)
	node.position = at
	node.rotation = turn
	return node


func _giant(shape := Vector3.ONE) -> void:
	_body(CHARS + "Skeleton_Golem.glb", 3.5, "Large", "general/Idle_A")
	(look.get_child(0) as Node3D).scale *= shape
	_keep(_repaint(load(EB + "textures/skeleton_texture_B.png"), false))
	await _survey()


## _put for cloth that swings; give is how far.
func _hang(mesh: Mesh, bone: String, at: Vector3, front: Vector3, give: float) -> void:
	_put(_mesh(mesh), bone, at, Vector3.UP, front).set_meta(&"give", give)

# --- the giants ---

## Broken siege stakes through its back and a gate ram in its hands.
func _ram() -> void:
	await _giant()
	var bark: Material = _paint(Color("6b4526"))
	var pale: Material = _paint(Color("c79a62"))
	var iron: Material = _paint(Color("4c4f55"))
	var pale_iron: Material = _paint(Color("8a8d92"))
	# All but the first come off, the last one first: he throws them.
	for stake: Array in [[0.5, 1.85, 1.2, 0.7], [-0.55, 1.9, 1.2, -0.75], [0.25, 2.55, 1.6, 0.18], [-0.3, 2.75, 1.9, -0.2]]:
		var hit := _ray(Vector3(stake[0], stake[1], -5.0), Vector3.BACK)
		if hit.is_empty():
			continue
		var wood := Node3D.new()
		_child(wood, _log(0.15, 0.13, stake[2]), bark, Vector3(0, stake[2] * 0.4, 0))
		_child(wood, _log(0.13, 0.0, 0.4), pale, Vector3(0, stake[2] * 0.9 + 0.2, 0))
		_child(wood, _log(0.18, 0.18, 0.12), iron, Vector3(0, stake[2] * 0.45, 0))
		if stake[0] != 0.5:
			wood.set_meta(&"loose", true)
		_put(wood, hit.bone, hit.at, Vector3(stake[3], 1.0, -0.75), Vector3.BACK)
	# The same stake standing in the field, its point down in the ground and an iron head to be hit.
	var planted := Node3D.new()
	add_child(planted)
	_child(planted, _log(0.19, 0.24, 2.3, 9), bark, Vector3(0, 0.95, 0))
	_child(planted, _log(0.0, 0.19, 0.6, 9), pale, Vector3(0, -0.5, 0))
	_child(planted, _log(0.27, 0.27, 0.16, 9), iron, Vector3(0, 0.75, 0))
	_child(planted, _log(0.3, 0.3, 0.26, 9), iron, Vector3(0, 2.05, 0))
	_child(planted, _log(0.3, 0.24, 0.1, 9), pale_iron, Vector3(0, 2.22, 0))
	var data := _empty()
	_gather(data, planted, Transform3D())
	parts.weapon_piece = _joined(data)
	planted.free()
	# A hammer: the end of a gate ram on a haft the fist closes round.
	var hammer := Node3D.new()
	var hide: Material = _paint(Color("7a2038"))
	_child(hammer, _log(0.075, 0.085, 2.7, 8), bark, Vector3(0, 0.55, 0))
	_child(hammer, _log(0.1, 0.1, 0.6, 8), hide, Vector3(0, 0.0, 0))
	_child(hammer, _log(0.05, 0.13, 0.18, 8), iron, Vector3(0, -0.85, 0))
	var head := Node3D.new()
	hammer.add_child(head)
	head.position = Vector3(0, 1.75, 0)
	head.rotation.z = PI * 0.5
	_child(head, _log(0.31, 0.31, 0.95, 8), bark, Vector3.ZERO)
	for end: float in [-1.0, 1.0]:
		_child(head, _log(0.37, 0.37, 0.24, 8), iron, Vector3(0, end * 0.45, 0))
		_child(head, _log(0.34 if end > 0.0 else 0.2, 0.2 if end > 0.0 else 0.34, 0.16, 8), pale_iron, Vector3(0, end * 0.64, 0))
		for k in 4:
			var a := TAU * k / 4.0 + PI * 0.25
			_child(head, _horn(0.2, 0.07, 0.0, Color("4c4f55"), Color("c4c7cb")), null, Vector3(sin(a) * 0.34, end * 0.45, cos(a) * 0.34),
					Vector3(PI * 0.5, a, 0))
	_child(hammer, _horn(0.42, 0.11, 0.0, Color("4c4f55"), Color("c4c7cb")), null, Vector3(0, 1.95, 0))
	_hold(hammer, 1.0)


## Plated shoulders, a torn cape and a gate for a shield.
func _wall() -> void:
	await _giant(Vector3(0.84, 1.07, 0.86))
	var iron: Material = _paint(Color("2e3237"))
	var wood: Material = _paint(Color("55392a"))
	var own: Material = _paint(Color("6c747c"))
	var trim: Material = _paint(Color("3a4047"))
	for side: float in [-1.0, 1.0]:
		var bone := "upperarm.l" if side > 0.0 else "upperarm.r"
		# Two overlapping plates of its own armour, each with a dark rim.
		var plate := Node3D.new()
		for lame: Array in [[0.5, 0.34, -0.12, 0.1], [0.4, 0.34, 0.06, 0.0]]:
			var dome := SphereMesh.new()
			dome.radius = lame[0]
			dome.height = lame[1]
			dome.is_hemisphere = true
			dome.radial_segments = 8
			dome.rings = 2
			_child(plate, dome, own, Vector3(side * lame[3], lame[2], 0))
			_child(plate, _log(lame[0] * 1.04, lame[0] * 1.02, 0.07, 8), trim, Vector3(side * lame[3], lame[2], 0), Vector3(0, PI / 8.0, 0))
		_put(plate, bone, _at(bone) + Vector3(side * 0.13, 0.2, -0.02), Vector3(side * 0.42, 1, 0), Vector3.BACK, 0.95)
	var cape := _cloth(-0.75, 0.75, Vector2(0.62, 0.55), Vector2(0.95, -1.45), _tone(2), _tone(2).darkened(0.35), 0.45, 5)
	_hang(cape, "chest", _at("chest"), Vector3.FORWARD, 1.0)
	var gate := Node3D.new()
	for k in 5:
		_child(gate, _box(Vector3(0.33, 2.3 + 0.18 * (2 - absi(k - 2)), 0.16)), wood, Vector3((k - 2) * 0.35, 0, 0))
	for y: float in [-0.8, 0.0, 0.8]:
		_child(gate, _box(Vector3(1.86, 0.18, 0.24)), iron, Vector3(0, y, 0.02))
		for x: float in [-0.75, 0.75] if y == 0.0 else [-0.75, 0.0, 0.75]:
			_child(gate, _horn(0.4, 0.1, 0.0, Color("3a3e44"), Color("b9bdc2")), null, Vector3(x, y, 0.1), Vector3(PI * 0.5, 0, 0))
	var skull := _scene(PROPS + "skull.gltf", _paint(_tone(0)))
	gate.add_child(skull)
	skull.scale = Vector3.ONE * 0.8
	skull.position = Vector3(0, -0.3, 0.02)
	# The arm goes behind it.
	_hold(gate, 0.85, Vector3(0, 0, 0.34))
	# One of its planks with a length of band, to fly off when it breaks.
	var plank := Node3D.new()
	_child(plank, _box(Vector3(0.33, 1.3, 0.16)), wood, Vector3.ZERO)
	_child(plank, _box(Vector3(0.42, 0.18, 0.24)), iron, Vector3(0, 0.2, 0.02))
	_child(plank, _horn(0.4, 0.1, 0.0, Color("3a3e44"), Color("b9bdc2")), null, Vector3(0, 0.2, 0.1), Vector3(PI * 0.5, 0, 0))
	add_child(plank)
	var data := _empty()
	_gather(data, plank, Transform3D())
	parts.weapon_piece = _joined(data)
	plank.free()


## The blades of the fallen standing in its back, and horns.
func _butcher() -> void:
	await _giant()
	var steel := _age(load(HERO + "knight_texture.png"))
	# Where each went in (x, height over the chest), the way its grip points, the blade.
	var stabs := [[-0.42, 0.52, Vector3(-0.75, 1.0, -0.55), "sword_2handed"], [-0.1, 0.62, Vector3(-0.2, 1.0, -0.75), "sword_1handed"],
			[0.26, 0.56, Vector3(0.3, 1.0, -0.6), "sword_2handed"], [0.56, 0.4, Vector3(0.95, 0.9, -0.6), "sword_1handed"],
			[-0.5, 0.08, Vector3(-1.0, 0.4, -0.9), "sword_1handed"], [0.12, 0.1, Vector3(0.25, 0.5, -1.0), "sword_2handed"]]
	for stab: Array in stabs:
		var way: Vector3 = (stab[2] as Vector3).normalized()
		var aim := Vector3(stab[0], _at("chest").y + stab[1], 0.0)
		var hit := _ray(aim + way * 5.0, -way)
		if hit.is_empty():
			continue
		var blade := Node3D.new()
		var item := _scene(HERO + stab[3] + ".gltf", steel)
		blade.add_child(item)
		# Its point stands two handbreadths under the skin.
		item.rotation = Vector3(PI, rng.randf_range(-0.6, 0.6), 0)
		item.position.y = (1.96 if stab[3] == "sword_2handed" else 1.41) - 0.42
		_put(blade, hit.bone, hit.at, way, Vector3.BACK, 0.95)
		for k in 5:
			var a := TAU * k / 5.0
			var lump := SphereMesh.new()
			lump.radius = rng.randf_range(0.07, 0.1)
			lump.height = lump.radius * 1.5
			lump.radial_segments = 6
			lump.rings = 3
			_child(blade, lump, _paint(Color("4a1a1c")), Vector3(cos(a) * 0.12, -0.02, sin(a) * 0.07))
	var head := _at("head")
	for side: float in [-1.0, 1.0]:
		_put(_mesh(_horn(1.35, 0.17, 1.5, Color("5a3a34"), Color("efe0cc"))), "head", head + Vector3(side * 0.42, 0.5, 0.0),
				Vector3(side, 0.35, 0.1), Vector3(0, 1, 0))
		for k in 3:
			var hit := _ray(Vector3(side * (0.8 + k * 0.2), 6.0, 0.0), Vector3.DOWN)
			if not hit.is_empty():
				_put(_mesh(_horn(0.55 - k * 0.1, 0.11, 0.3, Color("5a3a34"), Color("efe0cc"))), hit.bone, hit.at - Vector3(0, 0.05, 0),
						Vector3(side * 0.5, 1, 0), Vector3(side, 0, 0))


# --- the centipedes ---

func _worm(drop: PackedStringArray = []) -> void:
	_body(WORM, 3.3, "", "walk")
	_keep(_repaint(load(EB + "skeletal_centipede/skeletal_centipede_texture_diffuse.png"), true))
	if not drop.is_empty():
		_cut(drop)


func _spine(z: float) -> Dictionary:
	var hit := _ray(Vector3(0.0, 6.0, z), Vector3.DOWN)
	return hit if not hit.is_empty() and (hit.bone as String).begins_with("Body") else _ray(Vector3(0.05, 6.0, z), Vector3.DOWN, "Body")


## The body as it is, in new colours only.
func _brood() -> void:
	_worm()


## A short body under a great jointed tail that arches over its head to a sting. The tail is one
## skinned mesh; scorpion_tail.gd moves its joints.
func _sting() -> void:
	_worm(["Leg_04", "Leg_05", "Leg_06", "Leg_07", "Body_03", "Body_04", "Body_05", "Tail"])
	await _survey()
	var tail := Node3D.new()
	look.add_child(tail)
	var shell := _paint(_tone(1))
	var flesh := _paint(_tone(2))
	const JOINTS := 11
	var at := Vector3.ZERO
	var bend := 1.2
	var data := _empty()
	for k in JOINTS + 1:
		var joint := Node3D.new()
		tail.add_child(joint)
		joint.position = at
		joint.rotation.x = -bend
		parts.tail_angles.append(-bend)
		if k == JOINTS:
			_sting_tip(joint, shell)
			_gather(data, joint, tail.global_transform.affine_inverse(), k)
			break
		var t := float(k) / (JOINTS - 1)
		var r := lerpf(0.44, 0.2, t)
		var long := lerpf(0.52, 0.4, t)
		# A flared plate over a waist of flesh, so each joint reads apart from the next.
		_child(joint, _log(r * 0.86, r, long * 0.34, 9), shell, Vector3(0, long * 0.17, 0))
		_child(joint, _log(r, r * 0.72, long * 0.6, 9), shell, Vector3(0, long * 0.64, 0))
		_child(joint, _log(r * 0.66, r * 0.66, long * 0.4, 9), flesh, Vector3(0, long, 0))
		# Bone plates down its back and ribs at its sides.
		_child(joint, _horn(r * 1.7, r * 0.42, 0.9, _tone(0).darkened(0.35), _tone(0)), null, Vector3(0, long * 0.35, r * 0.6), Vector3(1.0, 0, 0))
		for side: float in [-1.0, 1.0]:
			_child(joint, _horn(r * 1.35, r * 0.24, 0.8, _tone(0).darkened(0.35), _tone(0)), null,
					Vector3(side * r * 0.75, long * 0.4, 0), Vector3(0, 0, -side * 1.2))
		_gather(data, joint, tail.global_transform.affine_inverse(), k)
		parts.tail_lengths.append(long)
		at += joint.basis.y * long
		bend -= lerpf(0.05, 0.62, t)
	parts.tail = _joined(data, true)
	parts.tail_bone = &"Body_02"
	parts.tail_at = (skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone("Body_02"))).affine_inverse() \
			* Transform3D(Basis(), _at("Body_02") + Vector3(0, 0.05, -0.1))


## The sting: a segmented bulb in a cage of claws, and the amber needle.
func _sting_tip(tip: Node3D, shell: Material) -> void:
	for ring: Array in [[0.2, 0.36, 0.3, 0.1], [0.36, 0.38, 0.22, 0.36], [0.38, 0.27, 0.22, 0.58], [0.27, 0.12, 0.2, 0.79]]:
		_child(tip, _log(ring[0], ring[1], ring[2], 9), shell, Vector3(0, ring[3], 0))
	for k in 4:
		var a := TAU * k / 4.0 + 0.78
		_child(tip, _horn(0.95, 0.12, 0.75, _tone(1).darkened(0.2), _tone(0)), null, Vector3(sin(a) * 0.3, 0.0, cos(a) * 0.3), Vector3(0, a + PI, 0))
	_child(tip, _horn(1.3, 0.2, -0.9, Color.WHITE, Color.WHITE), _shine(Color("ff9a2a"), 0.9), Vector3(0, 0.6, 0))


## Rows of scythes along the spine, spread like wings.
func _blades() -> void:
	_worm()
	await _survey()
	var row := [[0.95, 1.5], [0.35, 2.1], [-0.3, 2.4], [-0.95, 2.1], [-1.55, 1.6], [-2.05, 1.1]]
	for blade: Array in row:
		var hit := _spine(blade[0])
		if hit.is_empty():
			continue
		for side: float in [-1.0, 1.0]:
			var long: float = blade[1]
			var edge := _mesh(_horn(long, long * 0.085, 1.05, Color("26222a"), Color("8a8494"), 0.2, 0.75))
			_put(edge, hit.bone, (hit.at as Vector3) + Vector3(side * 0.12, -0.1, 0), Vector3(side * 0.6, 1.0, -0.05), Vector3(side * 0.7, -0.4, -0.9))
			var core := _mesh(_horn(long * 0.96, long * 0.02, 1.05, Color.WHITE, Color.WHITE, 0.7), _shine(Color("e02818"), 0.7))
			_put(core, hit.bone, (hit.at as Vector3) + Vector3(side * 0.12, -0.1 + long * 0.03, long * 0.1), Vector3(side * 0.6, 1.0, -0.05), Vector3(side * 0.7, -0.4, -0.9))
	var head := _ray(_at("Head") + Vector3(0, 3.0, -0.1), Vector3.DOWN)
	if not head.is_empty():
		for k in 5:
			var a := (k - 2) * 0.42
			_put(_mesh(_horn(0.95 - absf(a) * 0.35, 0.1, 0.8, Color("26222a"), Color("8a2430"), 0.3, 0.5)), head.bone, head.at - Vector3(0, 0.08, 0),
					Vector3(sin(a), cos(a), -0.5), Vector3(0, 0, -1))


# --- the last boss ---

## The pack's picture is 8 by 4 strips of colour: gives some of them (column, row) a new top and foot.
func _strips(new: Dictionary) -> Material:
	var image := (load(CHARS + "Necromancer_skeleton_texture_A.png") as Texture2D).get_image()
	if image.is_compressed():
		image.decompress()
	image.clear_mipmaps()
	image.convert(Image.FORMAT_RGB8)
	image.resize(512, 512, Image.INTERPOLATE_NEAREST)
	for cell: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(4, 3), Vector2i(5, 3), Vector2i(6, 3)]:
		for y in 128:
			for x in 64:
				var at := Vector2i(cell.x * 64 + x, cell.y * 128 + y)
				image.set_pixelv(at, image.get_pixelv(at) * Color(0.8, 0.78, 0.8))
	for cell: Vector2i in new:
		var top := Color(new[cell][0])
		var foot := Color(new[cell][1])
		# The eyes are the lower half of the last strip.
		for y in range(64 if cell == Vector2i(7, 3) else 0, 128):
			for x in 64:
				image.set_pixel(cell.x * 64 + x, cell.y * 128 + y, top.lerp(foot, y / 127.0))
	return _skin(image)


## Stage 1: the one the intro shows, in full regalia. Face, hair, crown and coat are his own.
func _caller() -> void:
	_body(CHARS + "Necromancer.glb", 3.3, "Medium", "general/Idle_A")
	_keep(_strips({Vector2i(2, 2): ["5a4a94", "2a1f50"], Vector2i(7, 3): ["c58bff", "a860ff"], Vector2i(2, 0): ["b46cff", "b46cff"]}))
	_keep(_ramp(load(CHARS + "Necromancer_skeleton_texture_A.png"), ["2c2438", "5f5468", "a89c8c", "d8ccb4"]), "_crown")
	await _survey()
	var chest := _at("chest")
	_hang(_cloth(1.7, TAU - 1.7, Vector2(0.6, 0.2), Vector2(1.15, -chest.y + 0.06), Color("4a3d7c"), Color("171028"), 0.55, 11), "chest", chest, Vector3.BACK, 0.7)
	_shoulders()
	_staff(["241c38", "5a4e6c", "b8aca0", "f2ead8"], 1.6)
	# The book from his belt, open and floating at his other hand.
	var book := _scene(HERO + "spellbook_open.gltf", _ramp(load(HERO + "mage_texture.png"), ["1f1638", "4a3a78", "8f7fae", "c9bca4"]))
	add_child(book)
	var data := _empty()
	_gather(data, book, book.global_transform.affine_inverse().scaled_local(Vector3.ONE * 0.95 / _metre()))
	parts.prop = _joined(data)
	parts.prop_at = Vector3(1.3, 1.45, 0.55) / _metre()
	book.free()


## The skull staff in his hand, and where a flame sits on its skull.
func _staff(stops: Array, size: float) -> void:
	_hold(_scene(ITEMS + "Skeleton_Staff.gltf", _ramp(load(EB + "textures/skeleton_texture_B.png"), stops)), size)
	parts.flame_at = Vector3(-0.36, 0.84, 0) * size / _metre()
	# Upright by his side, as his chest stands, however the hand turns.
	var up := Vector3(-0.32, 1, 0.05).normalized()
	var side := up.cross(Vector3.BACK).normalized()
	var chest := (skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone("chest"))).basis.orthonormalized()
	parts.weapon_turn = chest.inverse() * Basis(side, up, side.cross(up))


## A skull and three short spikes of bone on each shoulder.
func _shoulders() -> void:
	var bone: Material = _paint(Color("e0d6c2"))
	for side: float in [-1.0, 1.0]:
		var arm := "upperarm.l" if side > 0.0 else "upperarm.r"
		var skull := _scene(PROPS + "skull.gltf", bone)
		_put(skull, arm, _at(arm) + Vector3(side * 0.2, 0.02, 0.06), Vector3(side * 0.35, 1, 0), Vector3(side * 0.5, 0, 1), 0.42)
		for k in 3:
			_put(_mesh(_horn(0.42 - k * 0.07, 0.06, 0.5, Color("85788c"), Color("f0e6d4"))), arm, _at(arm) + Vector3(side * (0.12 + k * 0.1), 0.14 - k * 0.04, -0.12),
					Vector3(side * (0.5 + k * 0.3), 1, -0.3), Vector3(side, 0, 0))


## Stage 2: the same sorcerer with all his power let loose. Still a man on his own feet: a
## long robe edged in violet, and soul fire on the skull of his staff.
func _lich() -> void:
	_body(CHARS + "Necromancer.glb", 3.7, "Medium", "general/Idle_A")
	var painted := _strips({Vector2i(2, 2): ["2c2350", "0e0a1c"], Vector2i(7, 3): ["e2b8ff", "c070ff"], Vector2i(2, 0): ["d090ff", "d090ff"],
			Vector2i(1, 0): ["dcdae8", "8d7cc0"], Vector2i(1, 1): ["dcdae8", "8d7cc0"], Vector2i(7, 0): ["3a3052", "1a1428"], Vector2i(6, 2): ["3a3052", "1a1428"],
			Vector2i(5, 2): ["4a4066", "221a36"], Vector2i(5, 0): ["c9a45c", "7a5a2c"], Vector2i(5, 1): ["c9a45c", "7a5a2c"], Vector2i(3, 2): ["c9a45c", "7a5a2c"]})
	_sigil(painted, Color("4dfff0"), 0.25)
	_keep(painted)
	_keep(_ramp(load(CHARS + "Necromancer_skeleton_texture_A.png"), ["2c2438", "5f5468", "b4a898", "e0d6c2"]), "_crown")
	await _survey()
	var chest := _at("chest")
	_hang(_cloth(1.65, TAU - 1.65, Vector2(0.66, 0.2), Vector2(1.3, -chest.y + 0.06), Color("241b42"), Color("5a2fa0"), 0.4, 12), "chest", chest, Vector3.BACK, 0.7)
	var hips := _at("hips")
	_hang(_cloth(0.5, TAU - 0.5, Vector2(0.52, 0.12), Vector2(0.8, -hips.y + 0.1), Color("1c1534"), Color("4a2a86"), 0.22, 13), "hips", hips, Vector3.BACK, 0.25)
	_shoulders()
	_staff(["1a1428", "4a3e60", "b8aca0", "f2ead8"], 1.8)
