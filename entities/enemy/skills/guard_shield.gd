extends Node3D
## The Brute's raised shield: a curved wall of light in front of it, one side of it per arc. It breaks
## with a flash on the blow it takes. Also draws the shock that answers that blow.

const Fx := preload("res://levels/cave/enemies/cave_fx.gd")
const MoveFx := preload("res://art/vfx/enemy_move_fx.gd")
const ROCK := preload("res://art/materials/enemy_rock.tres")
const EARTH := preload("res://art/materials/enemy_dust_earth.tres")
const SHIELD_MATERIAL := preload("res://art/materials/enemy_guard_shield.tres")
const CRACK_MATERIAL := preload("res://art/materials/enemy_guard_crack.tres")
const DUST_MATERIAL := preload("res://art/materials/enemy_guard_dust.tres")
## Metres between the crack patches along a shock.
const CRACK_SPACING := 1.6

@export var radius := 1.2
@export var height := 2.0
@export var shatter_seconds := 0.25

## What build() was called with.
var size := 0.0
var _mesh: MeshInstance3D


## A wall arc_deg wide, facing the unit's +Z.
func build(arc_deg: float) -> void:
	size = arc_deg
	# Kept out of the body's hit flash and ice.
	add_to_group(HitReactionManager.NO_FLASH_GROUP)
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var steps := 12
	var half := deg_to_rad(arc_deg) * 0.5
	for i in steps:
		var a := lerpf(-half, half, float(i) / steps)
		var b := lerpf(-half, half, float(i + 1) / steps)
		var low_a := Vector3(sin(a) * radius, 0.1, cos(a) * radius)
		var low_b := Vector3(sin(b) * radius, 0.1, cos(b) * radius)
		var up := Vector3.UP * height
		# Both faces: the camera sees it from either side of the unit.
		for point: Vector3 in [low_a, low_b, low_b + up, low_a, low_b + up, low_a + up,
				low_a, low_b + up, low_b, low_a, low_a + up, low_b + up]:
			tool.set_uv(Vector2(atan2(point.x, point.z) / TAU, point.y / height))
			tool.add_vertex(point)
	tool.generate_normals()
	_mesh = MeshInstance3D.new()
	_mesh.mesh = tool.commit()
	_mesh.material_override = SHIELD_MATERIAL.duplicate()
	_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_mesh)


## The blow is taken: the wall swells, fades and is gone.
func shatter() -> void:
	var holder := get_parent().get_parent() if get_parent() != null else null
	if holder != null:
		Fx.flash(holder, global_position + global_basis.z * radius + Vector3.UP, DUST_MATERIAL.albedo_color, 2.0)
	var tween := create_tween().set_parallel()
	tween.tween_property(self, "scale", scale * 1.25, shatter_seconds)
	tween.tween_property(_mesh.material_override, "shader_parameter/fade", 0.0, shatter_seconds)
	tween.chain().tween_callback(queue_free)


## Slabs of rock heaved up from from along way for length metres, over cracks that stay a little longer.
static func shock(holder: Node, from: Vector3, way: Vector3, length: float, width: float) -> void:
	MoveFx.slabs(holder, from, way, length, width, ROCK)
	var count := maxi(1, ceili(length / CRACK_SPACING))
	for i in count:
		var at := from + way * (length * (i + 0.5) / count)
		var material := CRACK_MATERIAL.duplicate() as ShaderMaterial
		material.set_shader_parameter(&"seed", randf() * 20.0)
		material.set_shader_parameter(&"progress", 0.0)
		var plane := PlaneMesh.new()
		plane.size = Vector2.ONE * maxf(width, length / count) * 1.15
		var patch := MeshInstance3D.new()
		patch.mesh = plane
		patch.material_override = material
		patch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(patch)
		patch.global_position = at + Vector3.UP * 0.05
		var tween := patch.create_tween()
		tween.tween_property(material, "shader_parameter/progress", 1.0, 0.15).set_delay(0.03 * i)
		tween.tween_interval(0.7)
		tween.tween_property(material, "shader_parameter/fade", 0.0, 0.5)
		tween.tween_callback(patch.queue_free)
		MoveFx.dust(holder, at + Vector3.UP * 0.2, Vector3.ZERO, 5, 0.4, 2.6, EARTH)
