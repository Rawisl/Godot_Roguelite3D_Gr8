extends Node3D
## The Knight's holy ground: a soft gold ring on the floor as wide as the healing reaches.

const RING_MATERIAL := preload("res://art/materials/enemy_holy_ring.tres")
const CUE_MATERIAL := preload("res://art/materials/enemy_holy_cue.tres")

@export var band_width := 0.6


## What build() was called with.
var size := 0.0


func build(radius: float) -> void:
	size = radius
	# Kept out of the body's hit flash and ice.
	add_to_group(HitReactionManager.NO_FLASH_GROUP)
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var steps := 48
	for i in steps + 1:
		var angle := TAU * i / steps
		var out := Vector3(cos(angle), 0.0, sin(angle))
		tool.set_color(Color(1.0, 1.0, 1.0, 1.0))
		tool.add_vertex(out * radius)
		tool.set_color(Color(1.0, 1.0, 1.0, 0.0))
		tool.add_vertex(out * maxf(radius - band_width, 0.0))
	var ring := MeshInstance3D.new()
	ring.name = "Ring"
	ring.mesh = tool.commit()
	ring.material_override = RING_MATERIAL
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring.position.y = 0.04
	add_child(ring)


## Colour of the small light over an ally that was healed.
func cue_color() -> Color:
	return CUE_MATERIAL.albedo_color
