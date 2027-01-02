extends RefCounted
## The cave monsters' effects, built from code: ice spikes and shards, shockwave rings, cracks in the
## ground, swing arcs, frost mist and flashes. Each call adds its own nodes under holder (world
## positions) and they free themselves.

const ICE := preload("res://levels/cave/enemies/fx/cave_ice.gdshader")
const CRACKS := preload("res://art/shaders/skill_rupture_cracks.gdshader")
const PALE := Color(0.86, 0.97, 1.0)
const FROST := Color(0.45, 0.85, 1.0)

static var _spike: ArrayMesh
static var _ice: Dictionary = {}
static var _puff: StandardMaterial3D
static var _orbs: Dictionary[float, SphereMesh] = {}


## A six-sided crystal one metre tall and one wide, standing on the origin.
static func spike_mesh() -> ArrayMesh:
	if _spike != null:
		return _spike
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tip := Vector3.UP
	for i in 6:
		var a := TAU * i / 6.0
		var b := TAU * (i + 1) / 6.0
		var low_a := Vector3(cos(a), 0.0, sin(a)) * 0.34
		var low_b := Vector3(cos(b), 0.0, sin(b)) * 0.34
		var mid_a := Vector3(cos(a) * 0.5, 0.32, sin(a) * 0.5)
		var mid_b := Vector3(cos(b) * 0.5, 0.32, sin(b) * 0.5)
		for face: Array in [[low_a, mid_a, mid_b], [low_a, mid_b, low_b], [mid_a, tip, mid_b]]:
			var normal: Vector3 = (face[1] - face[0]).cross(face[2] - face[0]).normalized()
			var centre: Vector3 = (face[0] + face[1] + face[2]) / 3.0
			if normal.dot(Vector3(centre.x, 0.0, centre.z)) < 0.0:
				normal = -normal
			for point: Vector3 in face:
				tool.set_normal(normal)
				tool.add_vertex(point)
	_spike = tool.commit()
	return _spike


static func ice_material(alpha: float = 0.92) -> ShaderMaterial:
	if not _ice.has(alpha):
		var material := ShaderMaterial.new()
		material.shader = ICE
		material.set_shader_parameter(&"alpha", alpha)
		_ice[alpha] = material
	return _ice[alpha]


static func glow_material(color: Color, additive: bool = true) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.vertex_color_use_as_albedo = true
	if additive:
		material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	material.albedo_color = color
	return material


## Crystals bursting out of the floor on a ring of radius around at, leaning outward, then sinking.
static func spikes(holder: Node, at: Vector3, radius: float, count: int, height: float, delay: float = 0.0,
		hold: float = 0.45) -> void:
	CoopMode.echo(&"cave_fx", &"spikes", [holder, at, radius, count, height, delay, hold])
	var root := _root(holder, at)
	var start := randf() * TAU
	for i in count:
		var turn := start + TAU * i / count + randf_range(-0.2, 0.2)
		var out := Vector3(cos(turn), 0.0, sin(turn))
		var spike := _mesh(root, spike_mesh(), ice_material())
		spike.position = out * radius * randf_range(0.85, 1.1)
		var lean := Basis(out.cross(Vector3.DOWN).normalized(), randf_range(0.15, 0.45))
		spike.basis = lean * Basis(Vector3.UP, randf() * TAU)
		var tall := height * randf_range(0.65, 1.15)
		var full := Vector3(tall * 0.36, tall, tall * 0.36)
		var small := Vector3(full.x, 0.01, full.z)
		spike.scale = small
		spike.visible = false
		var tween := spike.create_tween()
		tween.tween_interval(delay + randf() * 0.04 + 0.001)
		tween.tween_callback(spike.show)
		tween.tween_property(spike, "scale", full, 0.13).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tween.tween_interval(hold)
		tween.tween_property(spike, "scale", small, 0.35).set_ease(Tween.EASE_IN)
	_free_after(root, delay + hold + 0.7)


## Lumps of ice thrown up and out from at, falling back to the floor.
static func shards(holder: Node, at: Vector3, count: int, spread: float, size: float, seconds: float = 0.6) -> void:
	CoopMode.echo(&"cave_fx", &"shards", [holder, at, count, spread, size, seconds])
	var root := _root(holder, at)
	for i in count:
		var shard := _mesh(root, spike_mesh(), ice_material())
		shard.scale = Vector3(0.5, 1.0, 0.5) * size * randf_range(0.6, 1.3)
		shard.rotation = Vector3(randf() * TAU, randf() * TAU, randf() * TAU)
		var turn := randf() * TAU
		var end := Vector3(cos(turn), 0.0, sin(turn)) * spread * randf_range(0.35, 1.0)
		var fall := -at.y + holder_floor(holder)
		var rise := randf_range(0.5, 1.6)
		var tween := shard.create_tween()
		tween.tween_method(func(u: float) -> void:
			shard.position = end * u + Vector3.UP * (fall * u * u + rise * 4.0 * u * (1.0 - u)), 0.0, 1.0, seconds)
		tween.tween_property(shard, "scale", Vector3.ONE * 0.01, 0.2)
	_free_after(root, seconds + 0.3)


## The floor height effects fall back to: the holder's own.
static func holder_floor(holder: Node) -> float:
	CoopMode.echo(&"cave_fx", &"holder_floor", [holder])
	var body := holder as Node3D
	return body.global_position.y if body != null else 0.0


## A flat shockwave running out to radius.
static func ring(holder: Node, at: Vector3, radius: float, color: Color, seconds: float = 0.4,
		width: float = 0.35) -> void:
	CoopMode.echo(&"cave_fx", &"ring", [holder, at, radius, color, seconds, width])
	var material := glow_material(color)
	var node := _mesh(_root(holder, at + Vector3.UP * 0.08), _band(0.0, TAU, 1.0 - width, 1.0, false), material)
	node.scale = Vector3.ONE * radius * 0.15
	var tween := node.create_tween().set_parallel()
	tween.tween_property(node, "scale", Vector3.ONE * radius, seconds).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_property(material, "albedo_color:a", 0.0, seconds).set_ease(Tween.EASE_IN)
	_free_after(node.get_parent(), seconds + 0.05)


## An upright strip of light of unit radius from angle from to angle to, bright at the floor and gone
## a metre up. Scale x and z by the radius and y by the height wanted.
static func curtain(from: float, to: float) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var steps := maxi(8, ceili((to - from) / 0.13))
	for i in steps + 1:
		var angle := lerpf(from, to, float(i) / steps)
		var out := Vector3(cos(angle), 0.0, sin(angle))
		tool.set_color(Color.WHITE)
		tool.add_vertex(out)
		tool.set_color(Color(1.0, 1.0, 1.0, 0.0))
		tool.add_vertex(out + Vector3.UP)
	return tool.commit()


## Frozen cracks splitting the floor out to radius, then fading.
static func cracks(holder: Node, at: Vector3, radius: float, seconds: float = 1.4, core := PALE,
		glow := Color(0.1, 0.55, 1.0)) -> void:
	CoopMode.echo(&"cave_fx", &"cracks", [holder, at, radius, seconds, core, glow])
	var material := ShaderMaterial.new()
	material.shader = CRACKS
	material.set_shader_parameter(&"core_color", core)
	material.set_shader_parameter(&"glow_color", glow)
	material.set_shader_parameter(&"seed", randf() * 20.0)
	material.set_shader_parameter(&"progress", 0.0)
	material.set_shader_parameter(&"fade", 1.0)
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * (radius * 2.0 / 0.95)
	var node := _mesh(_root(holder, at + Vector3.UP * 0.05), plane, material)
	var tween := node.create_tween()
	tween.tween_property(material, "shader_parameter/progress", 1.0, 0.16)
	tween.tween_interval(seconds * 0.45)
	tween.tween_property(material, "shader_parameter/fade", 0.0, seconds * 0.55)
	_free_after(node.get_parent(), seconds + 0.2)


## A blade's path: a crescent sweeping past the front of yaw.
static func arc(holder: Node, at: Vector3, yaw: float, radius: float, color: Color, sweep_deg: float = 150.0,
		tilt: float = 0.35, width: float = 0.45, seconds: float = 0.24) -> void:
	CoopMode.echo(&"cave_fx", &"arc", [holder, at, yaw, radius, color, sweep_deg, tilt, width, seconds])
	var root := _root(holder, at)
	root.rotation.y = yaw
	var material := glow_material(color)
	var half := deg_to_rad(sweep_deg) * 0.5
	var node := _mesh(root, _band(PI / 2.0 - half, PI / 2.0 + half, 1.0 - width, 1.0, true), material)
	node.scale = Vector3.ONE * radius
	node.rotation.z = tilt
	node.rotation.y = 0.7
	var tween := node.create_tween().set_parallel()
	tween.tween_property(node, "rotation:y", -0.35, seconds).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_property(material, "albedo_color:a", 0.0, seconds).set_ease(Tween.EASE_IN)
	_free_after(root, seconds + 0.05)


## A faceted ball of light, made once for each radius: what a caster swells as it draws.
static func orb_mesh(radius: float) -> SphereMesh:
	if not _orbs.has(radius):
		var ball := SphereMesh.new()
		ball.radius = radius
		ball.height = radius * 2.0
		ball.radial_segments = 8
		ball.rings = 4
		_orbs[radius] = ball
	return _orbs[radius]


## A soft ball of light that swells and goes out.
static func flash(holder: Node, at: Vector3, color: Color, size: float, seconds: float = 0.22) -> void:
	CoopMode.echo(&"cave_fx", &"flash", [holder, at, color, size, seconds])
	var material := _puff_material().duplicate() as StandardMaterial3D
	material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	material.vertex_color_use_as_albedo = false
	material.albedo_color = color
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * size
	var node := _mesh(_root(holder, at), quad, material)
	node.scale = Vector3.ONE * 0.4
	var tween := node.create_tween().set_parallel()
	tween.tween_property(node, "scale", Vector3.ONE, seconds).set_ease(Tween.EASE_OUT)
	tween.tween_property(material, "albedo_color:a", 0.0, seconds).set_ease(Tween.EASE_IN)
	_free_after(node.get_parent(), seconds + 0.05)


## A line of light from one point to another that thins out.
static func link(holder: Node, from: Vector3, to: Vector3, color: Color, seconds: float = 0.45) -> void:
	CoopMode.echo(&"cave_fx", &"link", [holder, from, to, color, seconds])
	var way := to - from
	if way.length_squared() < 0.01:
		return
	var material := glow_material(color)
	var box := BoxMesh.new()
	box.size = Vector3(0.14, 0.14, way.length())
	var node := _mesh(_root(holder, (from + to) * 0.5), box, material)
	node.global_basis = Basis.looking_at(way, Vector3.UP if absf(way.normalized().y) < 0.99 else Vector3.RIGHT)
	var tween := node.create_tween().set_parallel()
	tween.tween_property(node, "scale", Vector3(0.1, 0.1, 1.0), seconds)
	tween.tween_property(material, "albedo_color:a", 0.0, seconds).set_ease(Tween.EASE_IN)
	_free_after(node.get_parent(), seconds + 0.05)


## A stream of frost mist from from toward to, spread degrees wide, for seconds.
static func stream(holder: Node, from: Vector3, to: Vector3, spread: float, seconds: float, amount: int,
		size: float, color: Color) -> void:
	CoopMode.echo(&"cave_fx", &"stream", [holder, from, to, spread, seconds, amount, size, color])
	var mist := _particles(amount, 0.45, size, color)
	mist.direction = (to - from).normalized()
	mist.spread = spread
	var speed := from.distance_to(to) / mist.lifetime
	mist.initial_velocity_min = speed * 0.6
	mist.initial_velocity_max = speed * 1.05
	holder.add_child(mist)
	mist.global_position = from
	mist.emitting = true
	var tween := mist.create_tween()
	tween.tween_interval(seconds)
	tween.tween_callback(mist.set.bind(&"emitting", false))
	tween.tween_interval(mist.lifetime + 0.1)
	tween.tween_callback(mist.queue_free)


## One puff of mist or dust billowing out from at.
static func cloud(holder: Node, at: Vector3, radius: float, amount: int, size: float, color: Color) -> void:
	CoopMode.echo(&"cave_fx", &"cloud", [holder, at, radius, amount, size, color])
	var mist := _particles(amount, 0.6, size, color)
	mist.one_shot = true
	mist.explosiveness = 0.95
	mist.direction = Vector3.UP
	mist.spread = 180.0
	mist.flatness = 0.75
	mist.initial_velocity_min = radius * 1.2
	mist.initial_velocity_max = radius * 2.6
	mist.damping_min = radius * 3.0
	mist.damping_max = radius * 4.0
	holder.add_child(mist)
	mist.global_position = at
	mist.emitting = true
	_free_after(mist, 1.0)


## A claw or fang pair snapping shut in front of yaw.
static func bite(holder: Node, at: Vector3, yaw: float, size: float, color: Color) -> void:
	CoopMode.echo(&"cave_fx", &"bite", [holder, at, yaw, size, color])
	var root := _root(holder, at)
	root.rotation.y = yaw
	for side: float in [-1.0, 1.0]:
		var material := glow_material(color)
		var fang := _mesh(root, _band(-1.1, 1.1, 0.62, 1.0, true), material)
		# Stood up facing forward, one curve on each side.
		fang.basis = Basis(Vector3.RIGHT, PI / 2.0) * Basis(Vector3.UP, 0.0 if side > 0.0 else PI)
		fang.scale = Vector3.ONE * size * 0.55
		fang.position = Vector3(side * size * 0.55, 0.0, 0.0)
		var tween := fang.create_tween()
		tween.tween_property(fang, "position:x", -side * size * 0.3, 0.09).set_ease(Tween.EASE_IN)
		tween.tween_property(material, "albedo_color:a", 0.0, 0.18)
	flash(holder, at, color, size * 1.3, 0.16)
	_free_after(root, 0.3)


# Building blocks.

static func _root(holder: Node, at: Vector3) -> Node3D:
	var root := Node3D.new()
	holder.add_child(root)
	root.global_position = at
	return root


static func _mesh(parent: Node, mesh: Mesh, material: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	return node


static func _free_after(node: Node, seconds: float) -> void:
	var tween := node.create_tween()
	tween.tween_interval(seconds)
	tween.tween_callback(node.queue_free)


## A flat strip of unit radius from angle from to angle to, bright on the outer edge and fading in;
## tapered gives it pointed ends, as a crescent.
static func _band(from: float, to: float, inner: float, outer: float, tapered: bool) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var steps := 28
	for i in steps + 1:
		var u := float(i) / steps
		var angle := lerpf(from, to, u)
		var out := Vector3(cos(angle), 0.0, sin(angle))
		var thick := sin(PI * u) if tapered else 1.0
		tool.set_color(Color(1.0, 1.0, 1.0, thick))
		tool.add_vertex(out * outer)
		tool.set_color(Color(1.0, 1.0, 1.0, 0.0))
		tool.add_vertex(out * lerpf(outer, inner, thick))
	return tool.commit()


static func _puff_material() -> StandardMaterial3D:
	if _puff != null:
		return _puff
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	gradient.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0.55), Color(1, 1, 1, 0.0)])
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.width = 64
	texture.height = 64
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	_puff = StandardMaterial3D.new()
	_puff.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_puff.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_puff.albedo_texture = texture
	_puff.vertex_color_use_as_albedo = true
	_puff.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	_puff.billboard_keep_scale = true
	return _puff


static func _particles(amount: int, lifetime: float, size: float, color: Color) -> CPUParticles3D:
	var mist := CPUParticles3D.new()
	mist.emitting = false
	mist.amount = amount
	mist.lifetime = lifetime
	mist.gravity = Vector3.ZERO
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * size
	quad.material = _puff_material()
	mist.mesh = quad
	var grow := Curve.new()
	grow.add_point(Vector2(0.0, 0.35))
	grow.add_point(Vector2(1.0, 1.0))
	mist.scale_amount_curve = grow
	mist.scale_amount_min = 0.7
	mist.scale_amount_max = 1.3
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	ramp.colors = PackedColorArray([Color(1, 1, 1, 0.85), Color(color, 0.6), Color(color, 0.0)])
	mist.color_ramp = ramp
	mist.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mist
