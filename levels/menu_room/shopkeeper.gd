extends Node3D
## The fox shopkeeper behind the bar in the menu room. The model comes with two 6 s clips of the
## same length, one for the rig (breathing, head and tail sway) and one for the eyelid shape key
## (two blinks); they are merged into one looping "Idle" so the blinks never cut the sway short.
## Every surface is redrawn with the game's toon shader, like the fox, so the room lights shade
## her the same way.

const TOON := preload("res://art/shaders/toon.gdshader")
const RIG_CLIP := &"ShopKeeper_Rig"
const LID_CLIP := &"ShopKeeper_Eyelids"

@export_group("Colours")
## Shadow side of the toon shading, as on the fox.
@export var shadow_tint := Color(0.3, 0.32, 0.45)
@export_group("")
## How strongly the room lights reach her. She stands right under the bar lamp, so less than the
## fox (0.75) keeps her colours from washing out to orange.
@export_range(0.0, 2.0) var light_strength := 0.35


func _ready() -> void:
	_apply_toon(self)
	var anim := find_child("AnimationPlayer", true, false) as AnimationPlayer
	if anim == null:
		push_warning("Shopkeeper: no AnimationPlayer in the model")
		return
	var body := anim.get_animation(RIG_CLIP)
	if body == null:
		return
	var idle := body.duplicate() as Animation
	var lids := anim.get_animation(LID_CLIP)
	if lids != null:
		for track in lids.get_track_count():
			lids.copy_track(track, idle)
	idle.loop_mode = Animation.LOOP_LINEAR
	anim.get_animation_library(&"").add_animation(&"Idle", idle)
	anim.play(&"Idle")


func _apply_toon(node: Node) -> void:
	for child in node.get_children():
		_apply_toon(child)
	var mesh := node as MeshInstance3D
	if mesh == null or mesh.mesh == null:
		return
	for surface in mesh.mesh.get_surface_count():
		var source := mesh.mesh.surface_get_material(surface) as BaseMaterial3D
		if source == null:
			continue
		var toon := ShaderMaterial.new()
		toon.shader = TOON
		if source.albedo_texture != null:
			toon.set_shader_parameter(&"albedo_texture", source.albedo_texture)
		toon.set_shader_parameter(&"albedo_color", source.albedo_color)
		toon.set_shader_parameter(&"shadow_tint", shadow_tint)
		toon.set_shader_parameter(&"light_strength", light_strength)
		mesh.set_surface_override_material(surface, toon)
