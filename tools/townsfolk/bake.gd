extends SceneTree
## Cuts the KayKit people into pieces that TownLooks can mix, on one skin and one texture atlas,
## and gathers the clips they use into one small library. Run after changing the lists below:
##   godot --headless --path . --script tools/townsfolk/bake.gd

const SOURCE := "res://contents/assets/characters/commander/Characters/gltf/%s.glb"
const CLIPS := "res://contents/assets/characters/additional animations/Animations/gltf/Rig_Medium/Rig_Medium_%s.glb"
const WEAPONS := "res://contents/assets/characters/commander/Assets/gltf/%s.gltf"
const OUT := "res://levels/arena/town/baked/"
const GRIEF := preload("res://tools/townsfolk/grief_clips.gd")
const CELL_PIXELS := 512
## The middle of a head, and how far inside the knight's helmet hair is drawn.
const HEAD_CENTRE := Vector3(0, 1.75, 0)
const UNDER_HELMET := 0.1

## Kit name to model file, in the order their textures sit in the atlas (see TownLooks.KITS).
const MODELS: Dictionary = {
	"barbarian": "Barbarian",
	"knight": "Knight",
	"mage": "Mage",
	"ranger": "Ranger",
	"rogue": "Rogue",
	"hooded": "Rogue_Hooded",
}
## What soldiers carry: the model file, and the kit whose texture it wears.
const GEAR: Dictionary = {
	"sword": ["sword_1handed", "knight"],
	"shield_round": ["shield_round_color", "knight"],
	"shield_square": ["shield_square_color", "knight"],
	"shield_badge": ["shield_badge_color", "knight"],
	"bow": ["bow_withString", "ranger"],
	"axe": ["axe_1handed", "barbarian"],
}
## The bones gear is hung on; the hand slots are in no body part's skin.
const SLOTS: Dictionary = {"right": "handslot.r", "left": "handslot.l", "back": "chest"}
## Where a shield sits on a back, from the chest bone: turned round and behind.
const BACK := Transform3D(Basis(Vector3(-1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, -1)), Vector3(0, -0.02, -0.4))
## Clips kept, by the source file they come from, and whether each loops.
const KEPT: Dictionary = {
	"General": {"Idle_A": true, "Idle_B": true, "Interact": true, "Hit_A": false, "Hit_B": false, "Death_A": false,
			"Death_B": false},
	"MovementBasic": {"Walking_A": true, "Walking_B": true, "Walking_C": true, "Running_A": true},
	"MovementAdvanced": {"Walking_Backwards": true},
	"Simulation": {"Sit_Floor_Idle": true, "Sit_Floor_Down": false, "Sit_Floor_StandUp": false,
			"Cheering": false, "Waving": true, "Push_Ups": true},
	"Tools": {"Hammering": true, "Working_A": true, "Working_B": true},
	"CombatMelee": {"Melee_1H_Attack_Chop": false, "Melee_1H_Attack_Slice_Diagonal": false,
			"Melee_1H_Attack_Stab": false, "Melee_Block": false, "Melee_Block_Hit": false,
			"Melee_Unarmed_Attack_Punch_A": false},
	"CombatRanged": {"Ranged_Bow_Idle": true, "Ranged_Bow_Draw": false, "Ranged_Bow_Aiming_Idle": true,
			"Ranged_Bow_Release": false},
}


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	_bake_clips()
	_bake_parts()
	quit()


func _bake_clips() -> void:
	var library := AnimationLibrary.new()
	for file: String in KEPT:
		var source := load(CLIPS % file) as AnimationLibrary
		for clip: String in KEPT[file]:
			var animation := source.get_animation(clip).duplicate(true) as Animation
			animation.loop_mode = Animation.LOOP_LINEAR if KEPT[file][clip] else Animation.LOOP_NONE
			library.add_animation(clip, animation)
	var model := (load(SOURCE % MODELS.knight) as PackedScene).instantiate()
	GRIEF.new().add(library, model.find_children("*", "Skeleton3D", true, false)[0])
	model.free()
	_save(library, OUT + "townsfolk_clips.res")


func _bake_parts() -> void:
	var baked := TownParts.new()
	baked.skin = Skin.new()
	var binds: Dictionary[StringName, int] = {}
	var atlas := Image.create_empty(CELL_PIXELS * 3, CELL_PIXELS * 2, false, Image.FORMAT_RGB8)
	var kit_index := 0

	for kit: String in MODELS:
		var model := (load(SOURCE % MODELS[kit]) as PackedScene).instantiate()
		var source := model.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
		if baked.bone_names.is_empty():
			for i in source.get_bone_count():
				baked.bone_names.append(source.get_bone_name(i))
				baked.bone_parents.append(source.get_bone_parent(i))
				baked.bone_rests.append(source.get_bone_rest(i))
		var texture: Image
		var slot := Vector2(kit_index % 3, kit_index / 3)

		for part: MeshInstance3D in source.find_children("*", "MeshInstance3D", false, false):
			# Each part has its own skin; its bone numbers are moved onto one shared list.
			var remap := PackedInt32Array()
			for i in part.skin.get_bind_count():
				var bone := part.skin.get_bind_name(i)
				if not binds.has(bone):
					binds[bone] = baked.skin.get_bind_count()
					baked.skin.add_named_bind(bone, part.skin.get_bind_pose(i))
				assert(baked.skin.get_bind_pose(binds[bone]).is_equal_approx(part.skin.get_bind_pose(i)),
						"%s: bind pose of %s differs between parts" % [kit, bone])
				remap.append(binds[bone])
			if texture == null:
				texture = (part.mesh.surface_get_material(0) as BaseMaterial3D).albedo_texture.get_image()
			assert(part.mesh.get_surface_count() == 1, "%s has more than one surface" % part.name)

			var arrays := part.mesh.surface_get_arrays(0)
			var vertex: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
			var eyes := PackedInt32Array()
			var hair := PackedInt32Array()
			var piece := String(part.name).get_slice("_", 1)
			for i in uv.size():
				# The textures are 8 by 4 swatches; heads keep hair in one and eyes in the next.
				var cell := Vector2i(int(uv[i].x * 8.0), int(uv[i].y * 4.0))
				if piece == "Head" and cell == Vector2i(1, 0):
					hair.append(i)
				if piece == "Head" and cell == Vector2i(2, 0) and vertex[i].z > 0.3 \
						and vertex[i].y > 1.5 and vertex[i].y < 1.75:
					eyes.append(i)
				uv[i] = (uv[i] + slot) / Vector2(3, 2)
			var bones := PackedInt32Array()
			for bone: int in arrays[Mesh.ARRAY_BONES]:
				bones.append(remap[bone])
			baked.parts["%s/%s" % [kit, piece]] = {
				"vertex": vertex,
				"normal": arrays[Mesh.ARRAY_NORMAL],
				"uv": uv,
				"bones": bones,
				"weights": arrays[Mesh.ARRAY_WEIGHTS],
				"index": arrays[Mesh.ARRAY_INDEX],
			}
			if piece == "Head":
				baked.parts["%s/Head" % kit].merge({"eyes": eyes, "hair": hair})
				print("BAKED ", kit, " eyes=", eyes.size(), " hair=", hair.size())

		if texture.is_compressed():
			texture.decompress()
		texture.convert(Image.FORMAT_RGB8)
		texture.resize(CELL_PIXELS, CELL_PIXELS, Image.INTERPOLATE_LANCZOS)
		atlas.blit_rect(texture, Rect2i(0, 0, CELL_PIXELS, CELL_PIXELS), Vector2i(slot) * CELL_PIXELS)
		kit_index += 1
		model.free()

	_tuck_hair(baked)
	_bake_gear(baked, binds)

	atlas.generate_mipmaps()
	var packed := PortableCompressedTexture2D.new()
	packed.keep_compressed_buffer = true
	packed.create_from_image(atlas, PortableCompressedTexture2D.COMPRESSION_MODE_LOSSLESS)
	baked.atlas = packed
	_save(baked, OUT + "townsfolk_parts.res")
	print("BAKED ", baked.parts.size(), " parts on ", baked.skin.get_bind_count(), " bones")


## Hair is modelled for a bare head and shows through a helmet made for another one, so each head
## also gets the shape it takes under the knight's helmet. Ears stay out, as on the knight's own
## head, and so does a beard.
func _tuck_hair(baked: TownParts) -> void:
	var shell: Dictionary = baked.parts["knight/Helmet"]
	for kit: String in MODELS:
		var head: Dictionary = baked.parts[kit + "/Head"]
		var vertex: PackedVector3Array = head.vertex.duplicate()
		var tucked := 0
		for i: int in head.hair:
			var out := vertex[i] - HEAD_CENTRE
			if kit == "barbarian" and vertex[i].z > 0.05 and vertex[i].y < 1.6:
				continue
			var steel := _nearest_hit(HEAD_CENTRE, out.normalized(), shell) - UNDER_HELMET
			if out.length() > steel:
				vertex[i] = HEAD_CENTRE + out.normalized() * steel
				tucked += 1
		head["under_helmet"] = vertex
		print("BAKED ", kit, " tucked=", tucked)


## How far along the ray the part is first met, INF when it is not.
func _nearest_hit(from: Vector3, toward: Vector3, part: Dictionary) -> float:
	var nearest := INF
	var index: PackedInt32Array = part.index
	var vertex: PackedVector3Array = part.vertex
	for t in range(0, index.size(), 3):
		var hit: Variant = Geometry3D.ray_intersects_triangle(from, toward, vertex[index[t]],
				vertex[index[t + 1]], vertex[index[t + 2]])
		if hit != null:
			nearest = minf(nearest, from.distance_to(hit))
	return nearest


## Weapons and shields, kept in their own space: TownLooks hangs each on a slot's bone.
func _bake_gear(baked: TownParts, binds: Dictionary[StringName, int]) -> void:
	for slot: String in SLOTS:
		var bone := StringName(SLOTS[slot])
		var rest := _global_rest(baked, baked.bone_names.find(bone))
		if not binds.has(bone):
			binds[bone] = baked.skin.get_bind_count()
			baked.skin.add_named_bind(bone, rest.affine_inverse())
		baked.slot_binds[slot] = binds[bone]
		baked.slot_rests[slot] = rest * BACK if slot == "back" else rest

	for gear: String in GEAR:
		var model := (load(WEAPONS % GEAR[gear][0]) as PackedScene).instantiate()
		var meshes := model.find_children("*", "MeshInstance3D", true, false)
		if model is MeshInstance3D:
			meshes.append(model)
		assert(meshes.size() == 1, "%s is not one mesh" % gear)
		var part := meshes[0] as MeshInstance3D
		var arrays := part.mesh.surface_get_arrays(0)
		var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
		var kit_index := MODELS.keys().find(GEAR[gear][1])
		var cells: Dictionary = {}
		for i in uv.size():
			cells[Vector2i(int(uv[i].x * 8.0), int(uv[i].y * 4.0))] = true
			uv[i] = (uv[i] + Vector2(kit_index % 3, kit_index / 3)) / Vector2(3, 2)
		baked.parts["gear/" + gear] = {
			"vertex": arrays[Mesh.ARRAY_VERTEX],
			"normal": arrays[Mesh.ARRAY_NORMAL],
			"uv": uv,
			"index": arrays[Mesh.ARRAY_INDEX],
		}
		print("BAKED ", gear, " swatches=", cells.keys())
		model.free()


func _global_rest(baked: TownParts, bone: int) -> Transform3D:
	var rest := baked.bone_rests[bone]
	var parent := baked.bone_parents[bone]
	return rest if parent < 0 else _global_rest(baked, parent) * rest


func _save(resource: Resource, path: String) -> void:
	var error := ResourceSaver.save(resource, path, ResourceSaver.FLAG_COMPRESS)
	if error != OK:
		push_error("Could not save %s: %s" % [path, error_string(error)])
