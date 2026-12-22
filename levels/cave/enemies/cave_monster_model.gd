extends Node3D
## Look of a Winter Monsters enemy. The pack is bought and git-ignored (its licence forbids
## sharing the files), so nothing here refers to it at load time: the glb is loaded when the unit
## is made, and a plain ice shape stands in on a machine without the pack.
## The pack's clips are also added under the names Enemy plays (general/Hit_B and so on).

const PACK := "res://contents/assets/characters/rime_monsters/%s.glb"
const TOON := preload("res://art/shaders/toon.gdshader")
const LOOPING: Array[String] = ["Idle", "Walk", "Run", "Hover", "Fly", "Snow_Spin"]
## Name Enemy plays -> name in the pack.
const ALIASES := {
	&"Idle_A": &"Idle",
	&"Idle_B": &"Idle",
	&"Hit_B": &"Hit",
	&"Death_A": &"Death",
}

## Name of the glb in the pack.
@export var monster := ""
## Height of the model, in metres.
@export var height := 1.5
## Lifts the model off the ground, for the flyers.
@export var lift := 0.0
@export var stand_in_color := Color(0.55, 0.85, 1.0)
@export var rim := 0.15

## One material per source material, shared by every unit of the run.
static var _materials: Dictionary = {}


func _ready() -> void:
	var path := PACK % monster
	if not ResourceLoader.exists(path):
		_build_stand_in()
		return
	var model := (load(path) as PackedScene).instantiate() as Node3D
	model.name = "Pack"
	add_child(model)
	var box := _bounds(model)
	if box.size.y > 0.0:
		var factor := height / box.size.y
		model.scale = Vector3.ONE * factor
		model.position.y = lift - box.position.y * factor
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		for surface in mesh.mesh.get_surface_count():
			mesh.set_surface_override_material(surface, _toon_of(mesh.mesh.surface_get_material(surface)))
	var player := model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if player != null:
		_prepare_clips(player)


func _bounds(model: Node3D) -> AABB:
	var box := AABB()
	var first := true
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		var part := _drawn_transform(mesh) * mesh.get_aabb()
		box = part if first else box.merge(part)
		first = false
	return box


## Mesh space to model space as the mesh is drawn. A skinned mesh goes through its bones: the big
## and small slimes are scaled by their rig, and the bind pose takes that back out of the vertices,
## so the node transforms alone would count it twice.
func _drawn_transform(mesh: MeshInstance3D) -> Transform3D:
	var skeleton := mesh.get_node_or_null(mesh.skeleton) as Skeleton3D
	if mesh.skin == null or skeleton == null or mesh.skin.get_bind_count() == 0:
		return _transform_within(mesh)
	var bone := mesh.skin.get_bind_bone(0)
	if bone < 0:
		bone = skeleton.find_bone(mesh.skin.get_bind_name(0))
	return _transform_within(mesh) * skeleton.get_bone_global_rest(bone) * mesh.skin.get_bind_pose(0)


## Transform of node in the space of this model, without needing to be in the tree.
func _transform_within(node: Node3D) -> Transform3D:
	var result := node.transform
	var parent := node.get_parent() as Node3D
	while parent != null and parent != self and parent.name != &"Pack":
		result = parent.transform * result
		parent = parent.get_parent() as Node3D
	return result


func _toon_of(source: Material) -> Material:
	var original := source as BaseMaterial3D
	if original == null:
		return source
	var key := [original.get_instance_id(), rim]
	if _materials.has(key):
		return _materials[key]
	var material := ShaderMaterial.new()
	material.shader = TOON
	material.set_shader_parameter(&"albedo_texture", original.albedo_texture)
	material.set_shader_parameter(&"albedo_color", original.albedo_color)
	material.set_shader_parameter(&"bands", 3)
	material.set_shader_parameter(&"shadow_tint", Color(0.3, 0.3, 0.5))
	material.set_shader_parameter(&"rim_strength", rim)
	if original.emission_texture != null:
		material.set_shader_parameter(&"glow", Color.WHITE)
		material.set_shader_parameter(&"glow_texture", original.emission_texture)
		material.set_shader_parameter(&"glow_energy", 1.55)
	_materials[key] = material
	return material


func _prepare_clips(player: AnimationPlayer) -> void:
	for clip in LOOPING:
		if player.has_animation(clip):
			player.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	var library := AnimationLibrary.new()
	for alias: StringName in ALIASES:
		if player.has_animation(ALIASES[alias]):
			library.add_animation(alias, player.get_animation(ALIASES[alias]))
	if not player.has_animation_library(&"general"):
		player.add_animation_library(&"general", library)
	player.play(&"Idle")


func _build_stand_in() -> void:
	var material := StandardMaterial3D.new()
	material.albedo_color = stand_in_color
	material.emission_enabled = true
	material.emission = stand_in_color * 0.35
	var mesh := SphereMesh.new()
	mesh.radius = height * 0.4
	mesh.height = height
	mesh.radial_segments = 8
	mesh.rings = 4
	var shape := MeshInstance3D.new()
	shape.mesh = mesh
	shape.material_override = material
	shape.position.y = lift + height * 0.5
	add_child(shape)
