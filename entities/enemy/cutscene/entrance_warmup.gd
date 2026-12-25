extends Node3D
## What a boss's entrance builds in code, one of each, for the shader warm-up (code_built_scripts in
## art/warmup/web_shader_warmup.tres): nothing of it is in a scene, so the browser would compile it
## in the middle of the entrance.

const BreakFx := preload("res://levels/cave/enemies/break_fx.gd")


func _ready() -> void:
	var fx := BreakFx.new()
	var quad := QuadMesh.new()
	# Rings, flames and circles.
	for shaped: bool in [true, false]:
		_show(quad, fx._glow(Color.WHITE, shaped))
	# The flash at the arrival, as cave_fx.gd makes it.
	var flash := BreakFx.Fx._puff_material().duplicate() as StandardMaterial3D
	flash.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	flash.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	flash.vertex_color_use_as_albedo = false
	_show(quad, flash)
	# Rubble, and the shadow under one that falls.
	var rubble := StandardMaterial3D.new()
	rubble.metallic = 0.1
	rubble.roughness = 0.55
	_show(BoxMesh.new(), rubble)
	var dark := StandardMaterial3D.new()
	dark.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dark.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_show(quad, dark)
	for entry in BreakFx.Pieces.kit(&"golem", null, Color.WHITE):
		_show(entry.mesh, entry.material)
	# Sparks and dust; a node added to fx goes with it, so they are taken from it.
	fx._sparks(Vector3.ZERO, 1, 0.1, 0.0, 0.1)
	fx._dust(1, 0.1)
	for puff in fx.get_children():
		fx.remove_child(puff)
		add_child(puff)
	fx.free()


func _show(mesh: Mesh, material: Material) -> void:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = material
	add_child(node)
