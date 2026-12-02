class_name HitShape
extends Resource

## One attack volume, in the attacker's own space at the rest pose (a bone name makes it follow
## that bone). Box: size is the full extent. Sphere, capsule and cylinder: size.x is the radius
## and size.y the height (a sphere ignores the height). Owners scale it with their model scale.
enum Kind { BOX, SPHERE, CAPSULE, CYLINDER }

@export var kind: Kind = Kind.BOX
@export var size: Vector3 = Vector3.ONE
@export var center: Vector3 = Vector3.ZERO
@export var rotation_deg: Vector3 = Vector3.ZERO
@export var bone: StringName = &""


## The shape's place relative to its anchor (the body origin, or the bone when bone is set).
func local_transform(scale: float = 1.0) -> Transform3D:
	var basis := Basis.from_euler(rotation_deg * (PI / 180.0))
	return Transform3D(basis, center * scale)


## Builds a new Shape3D of this kind. Prefer apply_to on a cached shape for repeated use.
func make_shape(scale: float = 1.0) -> Shape3D:
	var shape: Shape3D
	match kind:
		Kind.SPHERE:
			shape = SphereShape3D.new()
		Kind.CAPSULE:
			shape = CapsuleShape3D.new()
		Kind.CYLINDER:
			shape = CylinderShape3D.new()
		_:
			shape = BoxShape3D.new()
	apply_to(shape, scale)
	return shape


## Writes this shape's size into a shape of the matching type, without creating a new one.
## Returns false (and leaves the shape alone) when the type does not match the kind.
func apply_to(shape: Shape3D, scale: float = 1.0) -> bool:
	match kind:
		Kind.BOX:
			if not shape is BoxShape3D:
				return false
			(shape as BoxShape3D).size = size * scale
		Kind.SPHERE:
			if not shape is SphereShape3D:
				return false
			(shape as SphereShape3D).radius = size.x * scale
		Kind.CAPSULE:
			if not shape is CapsuleShape3D:
				return false
			var capsule := shape as CapsuleShape3D
			capsule.radius = size.x * scale
			capsule.height = maxf(size.y * scale, capsule.radius * 2.0)
		Kind.CYLINDER:
			if not shape is CylinderShape3D:
				return false
			var cylinder := shape as CylinderShape3D
			cylinder.radius = size.x * scale
			cylinder.height = size.y * scale
	return true
