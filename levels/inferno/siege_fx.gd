extends RefCounted
## Short-lived effects of the siege engines: a burst of flakes, and a thing flying to pieces.


const InfernoFx := preload("res://levels/inferno/enemies/inferno_fx.gd")

## Flakes thrown from at, gone after life seconds. parent must be in the tree.
static func burst(parent: Node, at: Vector3, colour: Color, count: int, speed: float, size := 0.14,
		life := 0.8, fall := 9.0) -> void:
	var particles := CPUParticles3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * size
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	material.billboard_keep_scale = true
	material.albedo_color = colour
	material.albedo_texture = InfernoFx.dot()
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	quad.material = material
	particles.mesh = quad
	particles.amount = count
	particles.lifetime = life
	particles.one_shot = true
	particles.explosiveness = 0.95
	particles.direction = Vector3.UP
	particles.spread = 75.0
	particles.initial_velocity_min = speed * 0.4
	particles.initial_velocity_max = speed
	particles.gravity = Vector3.DOWN * fall
	var shrink := Curve.new()
	shrink.add_point(Vector2(0.0, 1.0))
	shrink.add_point(Vector2(1.0, 0.0))
	particles.scale_amount_curve = shrink
	parent.add_child(particles)
	particles.global_position = at
	particles.finished.connect(particles.queue_free)
	particles.emitting = true


## Every mesh under root flies off on its own, tumbles to the ground and shrinks to nothing.
static func scatter(root: Node3D, seconds := 1.2) -> void:
	var pieces := root.find_children("*", "MeshInstance3D", true, false)
	for piece: MeshInstance3D in pieces:
		piece.top_level = true
	for piece: MeshInstance3D in pieces:
		var from := piece.global_transform
		var way := Vector2.from_angle(randf() * TAU) * randf_range(1.0, 4.0)
		var push := Vector3(way.x, randf_range(3.0, 6.5), way.y)
		var axis := Vector3(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0), 0.3).normalized()
		var spin := randf_range(2.0, 7.0)
		piece.create_tween().tween_method(func(t: float) -> void:
			var at := from.origin + push * t + Vector3.DOWN * 8.0 * t * t
			at.y = maxf(at.y, 0.1)
			var left := clampf((seconds - t) / (seconds * 0.35), 0.02, 1.0)
			piece.global_transform = Transform3D(Basis(axis, spin * t) * from.basis * Basis.from_scale(Vector3.ONE * left), at),
				0.0, seconds, seconds)
