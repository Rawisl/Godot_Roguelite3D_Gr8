class_name FortressFxParts
extends RefCounted
## The meshes and colours the fortress's damage effects share: FortressDamageFx, OuterDefences and
## the defeat film (DefeatOutro) all throw the same dust and the same stone, so they are made here.
## The colours are listed in art/palette.md ("Hư hại Fortress").

## Fallen stone: the blocks at the wall foot and the chips of the breach.
const STONE := Color(0.47, 0.45, 0.4)
## Splintered gate timber in the breach.
const GATE_TIMBER := Color(0.36, 0.23, 0.13)
## Dust of the gate being rammed and bursting.
const GATE_DUST := Color(0.66, 0.57, 0.46, 0.42)
## Dust of a palisade or a spiked frame going down.
const FIELD_DUST := Color(0.64, 0.53, 0.38, 0.45)


## A faceted ball of dust or smoke. Coloured by the particle when vertex_colored, else by color.
static func puff(radius: float, color: Color = Color.WHITE, vertex_colored: bool = false) -> SphereMesh:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if vertex_colored:
		material.vertex_color_use_as_albedo = true
		material.vertex_color_is_srgb = true
	else:
		material.albedo_color = color
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 6
	mesh.rings = 3
	mesh.material = material
	return mesh


## A rough lump of stone or wood.
static func block(size: Vector3, color: Color = STONE) -> BoxMesh:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 1.0
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = material
	return mesh
