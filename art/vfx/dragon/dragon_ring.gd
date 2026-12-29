class_name DragonRing
extends MeshInstance3D
## Force that runs out over the ground from the dragon, the front of a roar or the shock of a landing: a crooked wall that is
## torn apart as it goes. Only a picture. Runs on arena time.

const LOOK := preload("res://art/materials/dragon_ring.tres")
const SIDES := 44

static var _crooked: Mesh

var _reach := 8.0
var _height := 1.6
var _seconds := 0.6
var _age := 0.0
var _wait := 0.0


static func roll(parent: Node, at: Vector3, reach: float, look: DemonFxLook, height: float = 1.6, seconds: float = 0.6, wait: float = 0.0) -> DragonRing:
	CoopMode.echo(&"dragon_ring", &"roll", [parent, at, reach, look, height, seconds, wait])
	var ring := AbyssPool.take(parent, DragonRing) as DragonRing
	ring.name = "Ring"
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if ring.material_override == null:
		ring.material_override = LOOK
		ring.mesh = _wall()
	ring.global_position = at
	ring.rotation.y = randf() * TAU
	ring._reach = reach
	ring._height = height
	ring._seconds = seconds
	ring._age = 0.0
	ring._wait = wait
	look.paint(ring)
	ring._show()
	return ring


static func _wall() -> Mesh:
	if _crooked != null:
		return _crooked
	var dice := RandomNumberGenerator.new()
	dice.seed = 11
	var feet := PackedVector3Array()
	var tops := PackedVector3Array()
	for i in SIDES:
		var out := Vector3.BACK.rotated(Vector3.UP, TAU * i / SIDES)
		var far := 0.95 + 0.05 * sin(TAU * i / SIDES * 3.0) + dice.randf_range(-0.035, 0.035)
		feet.append(out * far)
		# It leans over the way it runs, torn along the top.
		tops.append(out * (far - 0.24 + dice.randf_range(-0.03, 0.03)) + Vector3.UP * dice.randf_range(0.45, 1.0))
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in SIDES:
		var n := (i + 1) % SIDES
		var a := float(i) / SIDES
		var b := float(i + 1) / SIDES
		for tri: Array in [[[feet[i], Vector2(a, 0.0)], [feet[n], Vector2(b, 0.0)], [tops[n], Vector2(b, 1.0)]],
				[[feet[i], Vector2(a, 0.0)], [tops[n], Vector2(b, 1.0)], [tops[i], Vector2(a, 1.0)]]]:
			var normal := ((tri[2][0] - tri[0][0]) as Vector3).cross(tri[1][0] - tri[0][0]).normalized()
			for corner: Array in tri:
				tool.set_normal(normal)
				tool.set_uv(corner[1])
				tool.add_vertex(corner[0])
	_crooked = tool.commit()
	return _crooked


func _process(delta: float) -> void:
	delta *= TimeManager.arena_scale_for(self)
	if _wait > 0.0:
		_wait -= delta
	else:
		_age += delta
	if _age >= _seconds:
		AbyssPool.give_back(self)
		return
	_show()


func _show() -> void:
	visible = _wait <= 0.0
	var share := _age / _seconds
	var out := lerpf(0.12, 1.0, 1.0 - pow(1.0 - share, 2.2)) * _reach
	scale = Vector3(out, _height * smoothstep(0.0, 0.3, share) * (1.0 - share * 0.4) + 0.05, out)
	ShaderParams.set_param(self, &"share", share)
	ShaderParams.set_param(self, &"clock", _age)
