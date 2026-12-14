extends Node3D
## Freezes the still figures of the intro film into plain meshes: poses the game's own character
## models, skins them once here, and saves each group as one mesh in art/intro_film/. The film then
## needs no models, rigs or animations for them, and draws a whole group in one go.
## The people who move are packed too, as bare bodies with only the clips they use: the exports leave
## those characters and most of the shared clips out.
## Run this scene once after changing a pose or a model:
##   --headless --path . res://tools/intro_film/bake_cast.tscn

const OUT := "res://art/intro_film/"
const CHARACTERS := "res://contents/assets/characters/"
const ENEMIES := CHARACTERS + "enemy and boss/"
const CLIPS := CHARACTERS + "additional animations/Animations/gltf/"
## Bones a second clip may take over, so a figure can walk with one and strike with another.
const UPPER_BONES: Array[String] = ["chest", "head", "upperarm", "lowerarm", "wrist", "hand", "handslot"]

const MEDIUM := {
	&"melee": CLIPS + "Rig_Medium/Rig_Medium_CombatMelee.glb",
	&"ranged": CLIPS + "Rig_Medium/Rig_Medium_CombatRanged.glb",
	&"move": CLIPS + "Rig_Medium/Rig_Medium_MovementBasic.glb",
	&"advanced": CLIPS + "Rig_Medium/Rig_Medium_MovementAdvanced.glb",
	&"simulation": CLIPS + "Rig_Medium/Rig_Medium_Simulation.glb",
}
const PEOPLE := CHARACTERS + "commander/Characters/gltf/"
const PROPS := CHARACTERS + "commander/Assets/gltf/"
const FOX := CHARACTERS + "fox_commander/fox_commander.glb"
## Size that makes the fox 1.75 m tall, ears and hat included.
const FOX_SIZE := 0.922
const LARGE := {&"melee": CLIPS + "Rig_Large/Rig_Large_CombatMelee.glb"}

## One figure: model, clip and the share of it to stop at, place, turn, and size next to the game's own.
## "upper" is a second clip for the arms and head; "aim" points bones along a direction of the figure
## (+Z is ahead); "bend" turns bones further; "set" gives bones a turn of their own; "hold" puts a prop
## in a hand as [scene, turn]; "hide" leaves out the parts with these names.
var _army: Array[Dictionary] = [
	# Front row: the captain of the bombers and two of them.
	{"model": ENEMIES + "captain_model.tscn", "clip": "melee/Melee_1H_Attack_Chop", "at": 0.36, "x": 0.0, "z": 0.5},
	{"model": ENEMIES + "suicide_squad_model.tscn", "clip": "move/Running_B", "at": 0.15, "x": -2.1, "z": 0.0},
	{"model": ENEMIES + "suicide_squad_model.tscn", "clip": "move/Running_B", "at": 0.6, "x": 2.1, "z": 0.0},
	# Second row: foot soldiers between two assassins.
	{"model": ENEMIES + "grunt_model.tscn", "clip": "move/Walking_A", "at": 0.1, "x": -1.9, "z": -2.6},
	{"model": ENEMIES + "grunt_model.tscn", "clip": "move/Walking_A", "at": 0.6, "x": 0.0, "z": -2.6},
	{"model": ENEMIES + "grunt_model.tscn", "clip": "melee/Melee_1H_Attack_Chop", "at": 0.4, "x": 1.9, "z": -2.6},
	{"model": ENEMIES + "assassin_model.tscn", "clip": "advanced/Sneaking", "at": 0.2, "x": -4.0, "z": -2.6},
	{"model": ENEMIES + "assassin_model.tscn", "clip": "advanced/Sneaking", "at": 0.7, "x": 4.0, "z": -2.6},
	# Third row: knight and brute between two riders.
	{"model": ENEMIES + "knight_model.tscn", "clip": "move/Walking_A", "at": 0.15, "x": -1.2, "z": -5.2},
	{"model": ENEMIES + "brute_model.tscn", "clip": "move/Walking_A", "at": 0.65, "x": 1.2, "z": -5.2},
	{"model": ENEMIES + "rider/rider_model.tscn", "clip": "simulation/Sit_Chair_Idle", "at": 0.0, "upper": "melee/Melee_1H_Attack_Chop", "upper_at": 0.36, "horse": 0.25, "x": -4.0, "z": -5.6},
	{"model": ENEMIES + "rider/rider_model.tscn", "clip": "simulation/Sit_Chair_Idle", "at": 0.0, "upper": "melee/Melee_1H_Attack_Chop", "upper_at": 0.42, "horse": 0.6, "x": 4.0, "z": -5.6},
	# Fourth row: crossbows outside, bows inside.
	{"model": ENEMIES + "archer_model.tscn", "clip": "ranged/Ranged_2H_Aiming", "at": 0.5, "x": -3.6, "z": -8.4},
	{"model": ENEMIES + "archer_model.tscn", "clip": "ranged/Ranged_2H_Aiming", "at": 0.5, "x": 3.6, "z": -8.4},
	{"model": ENEMIES + "sniper_model.tscn", "clip": "ranged/Ranged_Bow_Draw", "at": 0.5, "x": -1.2, "z": -8.4},
	{"model": ENEMIES + "sniper_model.tscn", "clip": "ranged/Ranged_Bow_Draw", "at": 0.5, "x": 1.2, "z": -8.4},
	# The generals, far behind and twice their size.
	{"model": ENEMIES + "boss_bulwark_model.tscn", "rig": LARGE, "clip": "melee/Melee_2H_Idle", "at": 0.2, "size": 2.0, "x": -5.6, "z": -13.2, "turn": 0.12},
	{"model": ENEMIES + "skeletal_centipede/skeletal_centipede_model.tscn", "clip": "dash_charging_front", "at": 0.6, "size": 5.2, "x": 6.6, "z": -14.6, "turn": -0.15},
]
var _necromancer: Array[Dictionary] = [
	{"model": "res://entities/enemy/necromancer/necromancer_model.tscn", "clip": "ranged/Ranged_Magic_Raise", "at": 0.55, "size": 2.4, "x": 0.0, "z": -13.2},
]


## Ripple 4: three foot soldiers round a mother who holds her child.
var _siege: Array[Dictionary] = [
	{"model": ENEMIES + "grunt_model.tscn", "clip": "melee/Melee_1H_Attack_Chop", "at": 0.36, "x": -1.75, "z": -0.3, "turn": atan2(1.75, 0.3)},
	{"model": ENEMIES + "grunt_model.tscn", "clip": "melee/Melee_1H_Attack_Chop", "at": 0.48, "x": 0.3, "z": -1.9, "turn": atan2(-0.3, 1.9)},
	{"model": ENEMIES + "grunt_model.tscn", "clip": "melee/Melee_1H_Attack_Chop", "at": 0.3, "x": 2.0, "z": -1.0, "turn": atan2(-2.0, 1.0)},
]
var _family: Array[Dictionary] = [
	{"model": PEOPLE + "Rogue.glb", "size": 0.75, "hide": ["Cape"], "clip": "simulation/Sit_Floor_Idle", "at": 0.0, "x": 0.15, "z": 0.0, "turn": -0.9,
		"bend": {"spine": Vector3(0.35, 0.0, 0.0), "head": Vector3(0.3, 0.0, 0.0)},
		"set": {"upperarm.l": Quaternion(Vector3.UP, Vector3(0.25, -0.35, 0.9).normalized()), "upperarm.r": Quaternion(Vector3.UP, Vector3(-0.25, -0.35, 0.9).normalized()),
			"lowerarm.l": Quaternion(Vector3.RIGHT, 0.5), "lowerarm.r": Quaternion(Vector3.RIGHT, 0.5)}},
	{"model": PEOPLE + "Mage.glb", "size": 0.40, "hide": ["Hat", "Cape"], "clip": "simulation/Sit_Floor_Idle", "at": 0.0, "x": -0.22, "y": 0.12, "z": 0.3, "turn": PI - 0.9},
]
## Ripple 5: a rider's thrust and the guard who stops it.
var _rider: Array[Dictionary] = [
	{"model": ENEMIES + "rider/rider_model.tscn", "clip": "simulation/Sit_Chair_Idle", "at": 0.0, "upper": "melee/Melee_1H_Attack_Slice_Diagonal", "upper_at": 0.52, "horse": 0.25,
		"x": -1.7, "z": -0.6, "turn": PI / 2.0, "sword": 1.45,
		"aim": {"upperarm.r": Vector3(-0.75, 0.8, 0.45), "lowerarm.r": Vector3(-0.3, 0.75, 1.0), "wrist.r": Vector3(-0.1, 0.3, 1.0), "hand.r": Vector3(0.0, 0.1, 1.0), "handslot.r": Vector3(0.02, -0.2, 1.0)}},
]
var _guard: Array[Dictionary] = [
	{"model": PEOPLE + "Knight.glb", "size": 0.75, "hide": ["Cape"], "clip": "melee/Melee_Blocking", "at": 0.5, "x": 0.95, "z": -0.35, "turn": 0.35 - PI / 2.0,
		"hold": {"handslot.r": [PROPS + "sword_1handed.gltf", 0.0], "handslot.l": [PROPS + "shield_square.gltf", 0.0]}},
]
## Ripples 7 to 10: the fox of earlier loops, fallen, leaning on the sword, up again, ready to go on.
var _foxes: Array[Dictionary] = [
	{"model": FOX, "size": FOX_SIZE * 1.3, "clip": "Death_A", "at": 0.99, "x": 0.0, "z": 0.0, "turn": PI / 4.0 + 0.5},
	{"model": FOX, "size": FOX_SIZE * 1.3, "clip": "Skill_BladeRain_Finale", "at": 0.5, "x": 0.0, "z": 0.0, "turn": PI / 4.0 + 0.95},
	{"model": FOX, "size": FOX_SIZE * 1.3, "clip": "Skill_BladeRain_Raise", "at": 0.9, "x": 0.0, "z": 0.0, "turn": 0.5},
	{"model": FOX, "size": FOX_SIZE * 1.3, "clip": "Skill_BladeRain_Point", "at": 0.4, "x": 0.0, "z": 0.0, "turn": PI * 0.8},
]

## For the winning outro: clips any figure of the Medium rig may play there, and the props it hands out.
const DEEDS := {
	"General": ["Death_A", "Death_B", "Hit_A", "Idle_A", "Idle_B", "Interact", "PickUp", "Throw"],
	"MovementBasic": ["Running_A", "Running_B", "Walking_A", "Jump_Full_Short", "Jump_Full_Long"],
	"Simulation": ["Cheering", "Waving", "Sit_Floor_Idle", "Sit_Floor_StandUp", "Sit_Chair_Idle"],
	"Tools": ["Hammering", "Chopping", "Digging"],
	"Special": ["Skeletons_Death", "Skeletons_Awaken_Floor"],
	"CombatMelee": ["Melee_1H_Attack_Chop", "Melee_Blocking"],
	"CombatRanged": ["Ranged_Bow_Draw", "Ranged_2H_Aiming", "Ranged_Magic_Summon", "Ranged_Magic_Raise"],
}
const HELD := {"sword": "sword_1handed", "shield": "shield_square", "axe": "axe_1handed", "mug": "mug_full", "blade": "sword_2handed"}

## The people of the quarter: the parts that stay off and the clips to keep, as "Library/Clip".
var _people := {
	"barbarian": {"model": "Barbarian.glb", "without": ["BearHat"], "clips": ["MovementBasic/Running_A", "Tools/Hammering"]},
	"mage": {"model": "Mage.glb", "without": ["Hat"], "clips": ["MovementBasic/Running_A", "Simulation/Waving", "General/Idle_A"]},
	"ranger": {"model": "Ranger.glb", "without": ["Quiver", "Cape"], "clips": ["Tools/Holding_A"]},
	"rogue": {"model": "Rogue.glb", "without": ["Cape"], "clips": ["MovementBasic/Running_A", "General/Idle_B"]},
	"rogue_hooded": {"model": "Rogue_Hooded.glb", "without": ["Mask"], "clips": ["Tools/Holding_B"]},
	"knight": {"model": "Knight.glb", "without": ["Cape"], "clips": []},
}


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	await _bake("siege", _siege)
	await _bake("siege_family", _family)
	await _bake("duel_rider", _rider)
	await _bake("duel_guard", _guard)
	for index in range(_foxes.size()):
		await _bake("fox_%d" % (index + 1), [_foxes[index]])
	await _bake("army", _army)
	await _bake("army_necromancer", _necromancer)
	for file: String in _people:
		_pack_person(file, _people[file])
	_pack_deeds()
	for file: String in HELD:
		_pack_prop(file, HELD[file])
	get_tree().quit()


func _pack_deeds() -> void:
	var deeds := AnimationLibrary.new()
	for part: String in DEEDS:
		# Some are imported as libraries and some as scenes with a player.
		var source: Resource = load(CLIPS + "Rig_Medium/Rig_Medium_%s.glb" % part)
		var scene: Node = (source as PackedScene).instantiate() if source is PackedScene else null
		var clips: Object = source if scene == null else scene.find_children("*", "AnimationPlayer", true, false)[0]
		for clip: String in DEEDS[part]:
			deeds.add_animation(clip, (clips.call(&"get_animation", clip) as Animation).duplicate(true))
		if scene != null:
			scene.free()
	var path := OUT + "deeds.res"
	print("%s: save %s" % [path, error_string(ResourceSaver.save(deeds, path, ResourceSaver.FLAG_COMPRESS))])


func _pack_prop(file: String, prop: String) -> void:
	var body := (load(PROPS + prop + ".gltf") as PackedScene).instantiate() as Node3D
	var part := body.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	var path := OUT + file + ".res"
	print("%s: save %s" % [path, error_string(ResourceSaver.save(_bare_mesh(part.mesh), path, ResourceSaver.FLAG_COMPRESS))])
	body.free()


func _pack_person(file: String, person: Dictionary) -> void:
	var body := (load(PEOPLE + person["model"]) as PackedScene).instantiate() as Node3D
	for node in body.find_children("*", "MeshInstance3D", true, false):
		var part := node as MeshInstance3D
		for left_out: String in person["without"]:
			if part.name.contains(left_out):
				part.get_parent().remove_child(part)
				part.free()
				break
	for node in body.find_children("*", "MeshInstance3D", true, false):
		(node as MeshInstance3D).mesh = _bare_mesh((node as MeshInstance3D).mesh)
	var player := AnimationPlayer.new()
	player.name = "AnimationPlayer"
	body.add_child(player)
	for clip: String in person["clips"]:
		var library := clip.get_slice("/", 0)
		if not player.has_animation_library(library):
			player.add_animation_library(library, AnimationLibrary.new())
		var source := load(CLIPS + "Rig_Medium/Rig_Medium_%s.glb" % library) as AnimationLibrary
		player.get_animation_library(library).add_animation(clip.get_slice("/", 1), source.get_animation(clip.get_slice("/", 1)).duplicate(true))
	# A packed scene keeps only what the root owns, and what came from the model is not made local.
	body.scene_file_path = ""
	for node in body.find_children("*", "", true, false):
		node.owner = body
	var packed := PackedScene.new()
	packed.pack(body)
	var path := OUT + file + ".scn"
	print("%s: save %s" % [path, error_string(ResourceSaver.save(packed, path, ResourceSaver.FLAG_COMPRESS))])
	body.free()


## Shape and bones only: the film paints every figure in one flat colour.
func _bare_mesh(mesh: Mesh) -> ArrayMesh:
	var bare := ArrayMesh.new()
	for surface in range(mesh.get_surface_count()):
		var arrays := mesh.surface_get_arrays(surface)
		for channel in [Mesh.ARRAY_TANGENT, Mesh.ARRAY_COLOR, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_TEX_UV2]:
			arrays[channel] = null
		bare.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return bare


func _bake(file: String, figures: Array[Dictionary]) -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for figure in figures:
		await _add_figure(tool, figure)
	tool.index()
	var mesh := tool.commit()
	var path := OUT + file + ".res"
	var error := ResourceSaver.save(mesh, path, ResourceSaver.FLAG_COMPRESS)
	print("%s: %d figures, %d vertices, box %s, save %s" % [path, figures.size(), mesh.surface_get_array_len(0), mesh.get_aabb(), error_string(error)])


func _add_figure(tool: SurfaceTool, figure: Dictionary) -> void:
	var holder := Node3D.new()
	add_child(holder)
	var model := (load(figure["model"]) as PackedScene).instantiate() as Node3D
	# The models' own scripts only animate glows and gaits.
	model.set_script(null)
	model.scale *= float(figure.get("size", 1.0))
	holder.add_child(model)
	for part: Node in model.find_children("*", "MeshInstance3D", true, false):
		for hidden: String in figure.get("hide", []):
			if part.name.contains(hidden):
				(part as MeshInstance3D).visible = false
	if figure.has("sword"):
		(model.find_child("Sword", true, false) as Node3D).scale *= float(figure["sword"])
	holder.position = Vector3(figure["x"], figure.get("y", 0.0), figure["z"])
	holder.rotation.y = figure.get("turn", 0.0)
	var players := model.find_children("*", "AnimationPlayer", true, false)
	if players.is_empty():
		# The plain characters come without one.
		var added := AnimationPlayer.new()
		model.add_child(added)
		players.append(added)
	_pose(players[0] as AnimationPlayer, figure)
	if figure.has("horse"):
		for player: AnimationPlayer in players:
			if player.has_animation(&"Run"):
				_stop_at(player, "Run", figure["horse"])
	_bend(model.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D, figure)
	# Weapons hang on bones and follow a frame later.
	await get_tree().process_frame
	await get_tree().process_frame
	for node in model.find_children("*", "MeshInstance3D", true, false):
		var part := node as MeshInstance3D
		if part.mesh != null and part.is_visible_in_tree():
			_add_part(tool, part)
	holder.queue_free()


func _pose(player: AnimationPlayer, figure: Dictionary) -> void:
	var rig: Dictionary = figure.get("rig", MEDIUM)
	for key: StringName in rig:
		if not player.has_animation_library(key) and str(figure["clip"]).contains("/"):
			player.add_animation_library(key, load(rig[key]))
	_stop_at(player, figure["clip"], figure["at"])
	if not figure.has("upper"):
		return
	var skeleton := player.get_parent().find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var lower: Array[Transform3D] = []
	for bone in range(skeleton.get_bone_count()):
		lower.append(skeleton.get_bone_pose(bone))
	_stop_at(player, figure["upper"], figure["upper_at"])
	for bone in range(skeleton.get_bone_count()):
		if not _is_upper(skeleton.get_bone_name(bone)):
			skeleton.set_bone_pose(bone, lower[bone])


func _bend(skeleton: Skeleton3D, figure: Dictionary) -> void:
	var bends: Dictionary = figure.get("bend", {})
	for bone: String in bends:
		var index := skeleton.find_bone(bone)
		skeleton.set_bone_pose_rotation(index, skeleton.get_bone_pose_rotation(index) * Quaternion.from_euler(bends[bone]))
	var turns: Dictionary = figure.get("set", {})
	for bone: String in turns:
		skeleton.set_bone_pose_rotation(skeleton.find_bone(bone), turns[bone])
	# From the shoulder out: each bone is turned in the pose its parent has by then.
	var aims: Dictionary = figure.get("aim", {})
	for bone: String in aims:
		var index := skeleton.find_bone(bone)
		var parent := skeleton.get_bone_global_pose(skeleton.get_bone_parent(index)).basis.orthonormalized()
		skeleton.set_bone_pose_rotation(index, Quaternion(Vector3.UP, (parent.inverse() * (aims[bone] as Vector3)).normalized()))
	var props: Dictionary = figure.get("hold", {})
	for bone: String in props:
		var hand := BoneAttachment3D.new()
		skeleton.add_child(hand)
		hand.bone_name = bone
		var prop := (load(props[bone][0]) as PackedScene).instantiate() as Node3D
		prop.rotation.y = props[bone][1]
		hand.add_child(prop)


func _stop_at(player: AnimationPlayer, clip: String, share: float) -> void:
	assert(player.has_animation(clip), "%s has no %s" % [player.get_path(), clip])
	player.play(clip)
	player.seek(player.get_animation(clip).length * share, true)
	# Stopped for good, so nothing moves the bones that are bent next.
	player.stop(true)


func _is_upper(bone: String) -> bool:
	for prefix in UPPER_BONES:
		if bone.begins_with(prefix):
			return true
	return false


func _add_part(tool: SurfaceTool, part: MeshInstance3D) -> void:
	var skeleton := part.get_node_or_null(part.skeleton) as Skeleton3D
	var bones: Array[Transform3D] = []
	if part.skin != null and skeleton != null:
		for bind in range(part.skin.get_bind_count()):
			var bone := part.skin.get_bind_bone(bind)
			if bone < 0:
				bone = skeleton.find_bone(part.skin.get_bind_name(bind))
			bones.append(skeleton.global_transform * skeleton.get_bone_global_pose(bone) * part.skin.get_bind_pose(bind))
	for surface in range(part.mesh.get_surface_count()):
		_add_surface(tool, part.mesh.surface_get_arrays(surface), part.global_transform, bones)


func _add_surface(tool: SurfaceTool, arrays: Array, place: Transform3D, bones: Array[Transform3D]) -> void:
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(points.size()))
	var at := PackedVector3Array()
	var facing := PackedVector3Array()
	var per_vertex := 0
	if not bones.is_empty():
		@warning_ignore("integer_division")
		per_vertex = (arrays[Mesh.ARRAY_BONES] as PackedInt32Array).size() / points.size()
	for index in range(points.size()):
		if per_vertex == 0:
			at.append(place * points[index])
			facing.append((place.basis * normals[index]).normalized())
			continue
		var point := Vector3.ZERO
		var normal := Vector3.ZERO
		for slot in range(per_vertex):
			var weight: float = arrays[Mesh.ARRAY_WEIGHTS][index * per_vertex + slot]
			if weight <= 0.0:
				continue
			var bone := bones[arrays[Mesh.ARRAY_BONES][index * per_vertex + slot]]
			point += bone * points[index] * weight
			normal += bone.basis * normals[index] * weight
		at.append(point)
		facing.append(normal.normalized())
	for index in indices:
		tool.set_normal(facing[index])
		tool.add_vertex(at[index])
