class_name BossLooks
extends RefCounted
## Campaign 1's bosses: three made from the Bulwark's body, three from the centipede's, and the two
## stages of the Necromancer. Which one a wave brings, what it is called, and putting its colours and
## decorations (tools/boss_looks/bake_boss_looks.gd) on the model. Looks only.

const PATH := "res://entities/enemy/looks/%s"
const BASE_MATERIAL: ShaderMaterial = preload("res://contents/assets/characters/enemy and boss/textures/skeleton_material_B.tres")
const Cloth := preload("res://entities/enemy/looks/boss_cloth.gd")
const Tail := preload("res://entities/enemy/looks/scorpion_tail.gd")

## In the order of Bulwark.Style.
const BULWARKS: Array[StringName] = [&"gatebreaker", &"iron_wall", &"butcher"]
## Waves 10, 20, 30, then round again.
const CENTIPEDES: Array[StringName] = [&"white_bone", &"stinger", &"night_blade"]
const NECROMANCERS: Array[StringName] = [&"soul_caller", &"underlord"]
const EYES := {
	&"gatebreaker": Color("ffbb33"), &"iron_wall": Color("ffbb33"), &"butcher": Color("ff6a30"),
}
## How much a look slims or stretches the model it is put on.
const SHAPE := {&"iron_wall": Vector3(0.84, 1.07, 0.86)}
## How brightly the mark on a face shines: barely.
const FACE_GLOW := 0.075

static var _materials: Dictionary = {}


## The style of the Bulwark a wave brings (Bulwark.Style); the seed settles it once the campaign is
## won, so the intro, the arena and the Hazard Trial copy agree.
static func bulwark_style(wave: int, run_seed: int) -> int:
	if wave <= 0:
		return 0
	if wave > GameConfig.victory_wave:
		var rng := RandomNumberGenerator.new()
		rng.seed = hash([run_seed, "bulwark_style", wave])
		return rng.randi_range(0, BULWARKS.size() - 1)
	return clampi(appearance(&"bulwark", wave) - 1, 0, BULWARKS.size() - 1)


## The look of the boss a wave brings, &"" for a boss that has none of these.
static func of(boss_id: StringName, wave: int, run_seed := -1) -> StringName:
	match boss_id:
		&"bulwark":
			return BULWARKS[bulwark_style(wave, run_seed if run_seed >= 0 else _run_seed())]
		&"skeletal_centipede":
			return CENTIPEDES[posmod(appearance(boss_id, wave) - 1, CENTIPEDES.size()) if wave > 0 else 0]
		&"necromancer":
			return NECROMANCERS[0]
	return &""


## Locale key of what the boss of a wave is called.
static func name_key(data: EnemyData, wave: int) -> String:
	if data == null:
		return ""
	var look := of(data.id, wave)
	return data.display_name_key if look == &"" else look_name_key(look)


static func look_name_key(look: StringName) -> String:
	return "boss.look.%s" % look


## Which time in the run this is that a wave brings the boss: 1 on its first wave.
static func appearance(boss_id: StringName, wave: int) -> int:
	var interval := maxi(1, GameConfig.boss_wave_interval)
	var script := load(BossEnemy.WAVE_SCRIPT_PATH) as WaveScript
	var scripted := script.get_boss_appearance(boss_id, wave, interval) if script != null else 0
	return scripted if scripted > 0 else maxi(1, wave / interval)


static func _run_seed() -> int:
	var tree := Engine.get_main_loop() as SceneTree
	var run_state := tree.get_first_node_in_group(&"run_state") if tree != null else null
	return int(run_state.run_seed) if run_state != null and "run_seed" in run_state else 0


## What a look wears (look_parts.gd), null for one that is only repainted.
static func parts(look: StringName) -> Resource:
	var path := PATH % look + ".res"
	return load(path) if ResourceLoader.exists(path) else null


## A look's paint: "" for its body, "_parts" for its decorations. Shared; duplicate it to change it.
static func material(look: StringName, which := "") -> ShaderMaterial:
	var key := String(look) + which
	if not _materials.has(key):
		var made := BASE_MATERIAL.duplicate() as ShaderMaterial
		made.set_shader_parameter(&"albedo_texture", load(PATH % key + ".png"))
		var glow := PATH % look + "_glow.png"
		if which == "_parts" and ResourceLoader.exists(glow):
			made.set_shader_parameter(&"glow", Color.WHITE)
			made.set_shader_parameter(&"glow_energy", 0.9)
			made.set_shader_parameter(&"glow_texture", load(glow))
		var face := PATH % look + "_face_glow.png"
		if which == "" and ResourceLoader.exists(face):
			made.set_shader_parameter(&"glow", Color.WHITE)
			made.set_shader_parameter(&"glow_energy", FACE_GLOW)
			made.set_shader_parameter(&"glow_texture", load(face))
		_materials[key] = made
	return _materials[key]


## Puts a look's decorations on a skeleton, painted with paint. Returns what was added to it, for
## take_off(); the weapon and the prop are the caller's to place.
static func put_on(skeleton: Skeleton3D, look: StringName, paint: Material) -> Array[Node]:
	var added: Array[Node] = []
	var worn := parts(look)
	if worn == null:
		return added
	var bones: Array[StringName] = worn.get(&"bones")
	var meshes: Array[Mesh] = worn.get(&"meshes")
	for i in bones.size():
		var hold := _bone(skeleton, bones[i])
		hold.add_child(piece(meshes[i], paint))
		added.append(hold)
	var cloth_bones: Array[StringName] = worn.get(&"cloth_bones")
	var cloth_at: Array[Transform3D] = worn.get(&"cloth_at")
	var cloth_meshes: Array[Mesh] = worn.get(&"cloth_meshes")
	for i in cloth_bones.size():
		var hold := _bone(skeleton, cloth_bones[i])
		var cloth := Cloth.new()
		cloth.rest = cloth_at[i]
		cloth.give = worn.cloth_give[i]
		cloth.skeleton = skeleton
		hold.add_child(cloth)
		cloth.add_child(piece(cloth_meshes[i], paint))
		added.append(hold)
	if worn.tail != null:
		var hold := _bone(skeleton, worn.tail_bone)
		var tail := Tail.new()
		tail.build(worn, paint)
		hold.add_child(tail)
		added.append(hold)
	return added


static func take_off(added: Array[Node]) -> void:
	for node in added:
		if is_instance_valid(node):
			if node.get_parent() != null:
				node.get_parent().remove_child(node)
			node.queue_free()
	added.clear()


static func piece(mesh: Mesh, paint: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = paint
	return node


static func _bone(skeleton: Skeleton3D, bone: StringName) -> BoneAttachment3D:
	var hold := BoneAttachment3D.new()
	hold.bone_name = bone
	skeleton.add_child(hold)
	return hold
