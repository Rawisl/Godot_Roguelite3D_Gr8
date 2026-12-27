class_name TownLooks
extends RefCounted
## Puts a townsperson together from KayKit pieces: a head, an outfit, legs, maybe a hat, a cape,
## weapons and a shield, with its own hair and cloth colour, all merged into one mesh so a person
## costs one draw call.
##
## A look is {head, body, legs, hair, dye, hat, cape, gear, head_size, happy}; only head and body
## must be there. `hat` and `cape` name the kit they come from, `gear` lists [piece, slot] pairs,
## `happy` asks for a second mesh whose eyes are closed in a smile (kept on the Body node, see
## set_happy).

const PARTS := preload("res://levels/arena/town/baked/townsfolk_parts.res")
const CLIPS := preload("res://levels/arena/town/baked/townsfolk_clips.res")
const TOON := preload("res://art/shaders/toon.gdshader")

## The order of the textures in the atlas.
const KITS: Array[String] = ["barbarian", "knight", "mage", "ranger", "rogue", "hooded"]
## The head's hat piece, by kit.
const HATS: Dictionary = {"barbarian": "BearHat", "knight": "Helmet", "mage": "Hat", "hooded": "Mask"}
## Hair colours: the kit whose hair swatch is borrowed.
const HAIR: Array[String] = ["barbarian", "knight", "mage", "ranger"]
## Cloth colours as [kit, swatch column, swatch row].
const DYES: Dictionary = {
	"blue": ["ranger", 0, 1],
	"green": ["rogue", 1, 1],
	"teal": ["rogue", 0, 1],
	"purple": ["mage", 0, 1],
	"wine": ["mage", 2, 1],
	"red": ["knight", 0, 1],
}
## The colours a garrison can wear; soldier() dresses a whole company in one.
const COMPANY: Array[String] = ["red", "blue", "green", "wine"]
## The swatches each outfit's cloth is painted from, the ones a dye replaces.
const CLOTH: Dictionary = {
	# The knight's cape and the paint on the shields; its armour stays steel.
	"knight": [Vector2i(0, 1), Vector2i(2, 2)],
	"mage": [Vector2i(0, 1), Vector2i(2, 1)],
	"ranger": [Vector2i(0, 1)],
	"rogue": [Vector2i(0, 1), Vector2i(1, 1)],
}
## Where the head joint is in the model, the point a bigger head grows from.
const NECK := Vector3(0, 1.241, 0)

static var _material: ShaderMaterial


## A node like an imported character: Rig_Medium/Skeleton3D/Body and an AnimationPlayer.
static func build(look: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = "Person"
	var rig := Node3D.new()
	rig.name = "Rig_Medium"
	root.add_child(rig)
	var skeleton := Skeleton3D.new()
	skeleton.name = "Skeleton3D"
	rig.add_child(skeleton)
	for bone in PARTS.bone_names:
		skeleton.add_bone(bone)
	for i in PARTS.bone_names.size():
		skeleton.set_bone_parent(i, PARTS.bone_parents[i])
		skeleton.set_bone_rest(i, PARTS.bone_rests[i])
	skeleton.reset_bone_poses()
	var body := MeshInstance3D.new()
	body.name = "Body"
	body.skin = PARTS.skin
	# A soft blob under the feet stands in for a real shadow, which would draw the mesh twice.
	body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.skeleton = ^".."
	_fill(body, look)
	skeleton.add_child(body)
	var player := AnimationPlayer.new()
	player.name = "AnimationPlayer"
	player.add_animation_library(&"", CLIPS)
	root.add_child(player)
	return root


## Swaps between the open eyes and the smiling ones, for a look built with `happy`.
static func set_happy(model: Node3D, happy: bool) -> void:
	var body := model.get_node(^"Rig_Medium/Skeleton3D/Body") as MeshInstance3D
	var face := &"happy" if happy else &"calm"
	if body.has_meta(face):
		body.mesh = body.get_meta(face)


## Closes the eyes in tears, for the fall of the Fortress; nothing opens them again.
static func set_weeping(model: Node3D, look: Dictionary) -> void:
	var weeping := look.duplicate()
	weeping.erase("happy")
	weeping["weeping"] = true
	_fill(model.get_node(^"Rig_Medium/Skeleton3D/Body") as MeshInstance3D, weeping)


## A look for somebody passing by: any head, outfit and colours that go together.
static func random(rng: RandomNumberGenerator) -> Dictionary:
	var pick := func(options: Array) -> String: return options[rng.randi_range(0, options.size() - 1)]
	var body: String = pick.call(["barbarian", "mage", "ranger", "rogue"])
	var look := {
		"head": pick.call(["barbarian", "knight", "mage", "ranger", "rogue"]),
		"body": body,
		"legs": pick.call([body, body, "rogue", "ranger"]),
		"hair": pick.call(HAIR),
	}
	if CLOTH.has(body) and rng.randf() < 0.7:
		look["dye"] = pick.call(DYES.keys())
	if PARTS.parts.has(body + "/Cape") and rng.randf() < 0.3:
		look["cape"] = body
	return look


## A soldier of the company whose colour is `colour`: in plate or in leathers, often helmeted.
## The caller adds what it carries to look.gear.
static func soldier(rng: RandomNumberGenerator, colour: String) -> Dictionary:
	var pick := func(options: Array) -> String: return options[rng.randi_range(0, options.size() - 1)]
	var armoured := rng.randf() < 0.65
	var body: String = "knight" if armoured else pick.call(["rogue", "ranger", "barbarian"])
	var look := {
		"head": pick.call(["barbarian", "knight", "mage", "ranger", "rogue"]),
		"body": body,
		"legs": "knight" if armoured or rng.randf() < 0.4 else body,
		"hair": pick.call(HAIR),
		"dye": colour,
		"gear": [],
	}
	if rng.randf() < (0.8 if armoured else 0.55):
		look["hat"] = "knight"
	# Only the outfit's own cape: another's cuts into its shoulders.
	if rng.randf() < 0.45 and PARTS.parts.has(body + "/Cape"):
		look["cape"] = body
	return look


static func _fill(body: MeshInstance3D, look: Dictionary) -> void:
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var bones := PackedInt32Array()
	var weights := PackedFloat32Array()
	var indices := PackedInt32Array()
	var eyes := PackedInt32Array()

	var outfit: String = look.body
	var legs: String = look.get("legs", outfit)
	var pieces: Array[String] = [outfit + "/Body", outfit + "/ArmLeft", outfit + "/ArmRight",
			legs + "/LegLeft", legs + "/LegRight", String(look.head) + "/Head"]
	if look.has("hat"):
		pieces.append("%s/%s" % [look.hat, HATS[look.hat]])
	# A shield on the back takes the cape's place, or one shows through the other.
	if look.has("cape") and not look.get("gear", []).any(func(carried: Array) -> bool: return carried[1] == "back"):
		pieces.append(String(look.cape) + "/Cape")

	for key in pieces:
		var piece: Dictionary = PARTS.parts[key]
		var kit := key.get_slice("/", 0)
		var name := key.get_slice("/", 1)
		var base := vertices.size()
		var helmeted: bool = name == "Head" and look.get("hat", "") == "knight"
		var vertex: PackedVector3Array = (piece.under_helmet if helmeted else piece.vertex).duplicate()
		var uv: PackedVector2Array = piece.uv.duplicate()
		var on_head: bool = name == "Head" or name == HATS.get(kit, "")
		var head_size: float = look.get("head_size", 1.0)
		if on_head and head_size != 1.0:
			for i in vertex.size():
				vertex[i] = NECK + (vertex[i] - NECK) * head_size
		if name == "Head":
			if look.has("hair"):
				_recolour(uv, piece.hair, kit, look.hair, 1, 0)
			for i: int in piece.eyes:
				eyes.append(base + i)
		elif look.has("dye") and CLOTH.has(kit) and name in ["Body", "ArmLeft", "ArmRight", "Cape"]:
			var dye: Array = DYES[look.dye]
			var cloth := PackedInt32Array()
			for i in uv.size():
				if _cell(uv[i]) in CLOTH[kit]:
					cloth.append(i)
			_recolour(uv, cloth, kit, dye[0], dye[1], dye[2])
		vertices.append_array(vertex)
		uvs.append_array(uv)
		normals.append_array(piece.normal)
		bones.append_array(piece.bones)
		weights.append_array(piece.weights)
		for i: int in piece.index:
			indices.append(base + i)

	# Gear sits rigidly on one bone.
	for carried: Array in look.get("gear", []):
		var piece: Dictionary = PARTS.parts["gear/" + String(carried[0])]
		var rest: Transform3D = PARTS.slot_rests[carried[1]]
		var bind: int = PARTS.slot_binds[carried[1]]
		var base := vertices.size()
		var uv: PackedVector2Array = piece.uv.duplicate()
		if look.has("dye") and String(carried[0]).begins_with("shield"):
			var dye: Array = DYES[look.dye]
			var paint := PackedInt32Array()
			for i in uv.size():
				if _cell(uv[i]) in CLOTH["knight"]:
					paint.append(i)
			_recolour(uv, paint, "knight", dye[0], dye[1], dye[2])
		for i in piece.vertex.size():
			vertices.append(rest * (piece.vertex[i] as Vector3))
			normals.append(rest.basis * (piece.normal[i] as Vector3))
			bones.append_array(PackedInt32Array([bind, 0, 0, 0]))
			weights.append_array(PackedFloat32Array([1.0, 0.0, 0.0, 0.0]))
		uvs.append_array(uv)
		for i: int in piece.index:
			indices.append(base + i)

	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_BONES] = bones
	arrays[Mesh.ARRAY_WEIGHTS] = weights
	arrays[Mesh.ARRAY_INDEX] = indices
	if look.get("weeping", false):
		_weep(vertices, eyes)
		arrays[Mesh.ARRAY_VERTEX] = vertices
	body.mesh = _mesh(arrays)
	if look.get("happy", false):
		_smile(vertices, eyes)
		arrays[Mesh.ARRAY_VERTEX] = vertices
		body.set_meta(&"calm", body.mesh)
		body.set_meta(&"happy", _mesh(arrays))


static func _mesh(arrays: Array) -> ArrayMesh:
	if _material == null:
		_material = ShaderMaterial.new()
		_material.shader = TOON
		_material.set_shader_parameter(&"albedo_texture", PARTS.atlas)
		_material.set_shader_parameter(&"albedo_color", Color.WHITE)
		_material.set_shader_parameter(&"shadow_tint", Color(0.3, 0.32, 0.45))
		_material.set_shader_parameter(&"light_strength", 0.6)
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, _material)
	return mesh


## The atlas swatch a coordinate lies in, counted within its own texture.
static func _cell(uv: Vector2) -> Vector2i:
	var local := Vector2(fposmod(uv.x * 3.0, 1.0), fposmod(uv.y * 2.0, 1.0))
	return Vector2i(int(local.x * 8.0), int(local.y * 4.0))


## Moves the listed coordinates from their swatch to the same place in another kit's swatch.
static func _recolour(uv: PackedVector2Array, which: PackedInt32Array, kit: String, donor: String,
		column: int, row: int) -> void:
	if which.is_empty():
		return
	var to := KITS.find(donor)
	var from := KITS.find(kit)
	for i in which:
		var local := Vector2(fposmod(uv[i].x * 3.0, 1.0), fposmod(uv[i].y * 2.0, 1.0))
		var inside := Vector2(fposmod(local.x * 8.0, 1.0), fposmod(local.y * 4.0, 1.0))
		if to != from or Vector2i(int(local.x * 8.0), int(local.y * 4.0)) != Vector2i(column, row):
			local = (Vector2(column, row) + inside) / Vector2(8, 4)
			uv[i] = (local + Vector2(to % 3, to / 3)) / Vector2(3, 2)


## Bends each eye into the "^" of someone enjoying themselves.
static func _smile(vertices: PackedVector3Array, eyes: PackedInt32Array) -> void:
	for side: float in [-1.0, 1.0]:
		var low := Vector3.ONE * INF
		var high := -low
		for i in eyes:
			if signf(vertices[i].x) == side:
				low = low.min(vertices[i])
				high = high.max(vertices[i])
		if low.x == INF:
			continue
		var centre := (low + high) * 0.5
		var half := (high - low) * 0.5
		for i in eyes:
			if signf(vertices[i].x) != side:
				continue
			var v := vertices[i]
			var across := clampf((v.x - centre.x) / maxf(half.x, 0.001), -1.0, 1.0)
			v.x = centre.x + (v.x - centre.x) * 1.4
			v.y = centre.y + (v.y - centre.y) * 0.22 + half.y * (0.75 * (1.0 - across * across) - 0.35)
			v.z += 0.008
			vertices[i] = v


## Squeezes each eye shut into a line that falls toward the outside, as someone crying.
static func _weep(vertices: PackedVector3Array, eyes: PackedInt32Array) -> void:
	for side: float in [-1.0, 1.0]:
		var low := Vector3.ONE * INF
		var high := -low
		for i in eyes:
			if signf(vertices[i].x) == side:
				low = low.min(vertices[i])
				high = high.max(vertices[i])
		if low.x == INF:
			continue
		var centre := (low + high) * 0.5
		var half := (high - low) * 0.5
		for i in eyes:
			if signf(vertices[i].x) != side:
				continue
			var v := vertices[i]
			var across := clampf((v.x - centre.x) / maxf(half.x, 0.001), -1.0, 1.0)
			v.x = centre.x + (v.x - centre.x) * 1.4
			v.y = centre.y + (v.y - centre.y) * 0.22 - across * side * half.y * 0.45
			v.z += 0.008
			vertices[i] = v
