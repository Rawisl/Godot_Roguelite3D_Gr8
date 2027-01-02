class_name DragonStreams
extends MultiMeshInstance3D
## Threads of force that bend their way into a part of the Black Dragon, or out of it: air drawn in before a bite, fire
## gathering in its mouth, the dark before a roar. It hangs on the part. Only a picture. Runs on arena time.

const LOOK := preload("res://art/materials/dragon_stream.tres")
const FADE_TIME := 0.12

static var _strip: Mesh

var _seconds := 1.0
var _age := 0.0
var _pace := 1.6
var _let_go := -1.0


## Drawn in from radius metres for seconds, faster toward the end. way and cone_deg keep it to one side: threads come from
## there only (in the space of the part).
static func draw_in(part: Node3D, seconds: float, look: DemonFxLook, radius: float = 3.0, count: int = 18, way: Vector3 = Vector3.ZERO,
		cone_deg: float = 60.0) -> DragonStreams:
	CoopMode.echo(&"dragon_streams", &"draw_in", [part, seconds, look, radius, count, way, cone_deg])
	var made := _run(part, seconds, look, radius, count, way, cone_deg, 1.0)
	CoopMode.track(made)
	return made


static func let_out(part: Node3D, seconds: float, look: DemonFxLook, radius: float = 3.0, count: int = 18, way: Vector3 = Vector3.ZERO,
		cone_deg: float = 60.0) -> DragonStreams:
	CoopMode.echo(&"dragon_streams", &"let_out", [part, seconds, look, radius, count, way, cone_deg])
	var made := _run(part, seconds, look, radius, count, way, cone_deg, -1.0)
	CoopMode.track(made)
	return made


static func _run(part: Node3D, seconds: float, look: DemonFxLook, radius: float, count: int, way: Vector3, cone_deg: float, inward: float) -> DragonStreams:
	var streams := DragonStreams.new()
	streams.name = "Streams"
	streams.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	streams.material_override = LOOK
	streams.extra_cull_margin = radius
	streams._seconds = maxf(seconds, 0.05)
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_custom_data = true
	many.mesh = _thread()
	many.instance_count = count
	streams.multimesh = many
	for i in count:
		# Spread evenly over a ball, or round a way.
		var up := 1.0 - 2.0 * (i + 0.5) / count
		var out := Vector3(sqrt(1.0 - up * up) * cos(i * 2.4), up, sqrt(1.0 - up * up) * sin(i * 2.4))
		if way != Vector3.ZERO:
			var side := way.cross(Vector3.UP if absf(way.y) < 0.9 * way.length() else Vector3.RIGHT).normalized()
			out = way.normalized().rotated(side, deg_to_rad(cone_deg) * sqrt((i + 0.5) / count)).rotated(way.normalized(), i * 2.4)
		var right := out.cross(Vector3.UP if absf(out.y) < 0.9 else Vector3.RIGHT).normalized()
		many.set_instance_transform(i, Transform3D(Basis(right, out, right.cross(out)), Vector3.ZERO))
		many.set_instance_custom_data(i, Color(fposmod(i * 0.618034, 1.0), randf_range(0.25, 0.5), 1.0 if i % 3 != 0 else -0.6, 0.0))
	part.add_child(streams)
	look.paint(streams)
	ShaderParams.set_param(streams, &"radius", radius)
	ShaderParams.set_param(streams, &"inward", inward)
	streams._show()
	return streams


## A strip of eight steps: UV.x from its head to its tail, UV.y across.
static func _thread() -> Mesh:
	if _strip == null:
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in 8:
			for corner: Array in [[i, 0.0], [i + 1, 0.0], [i + 1, 1.0], [i, 0.0], [i + 1, 1.0], [i, 1.0]]:
				tool.set_uv(Vector2(corner[0] / 8.0, corner[1]))
				tool.add_vertex(Vector3(corner[1] - 0.5, corner[0] / 8.0, 0.0))
		_strip = tool.commit()
	return _strip


## Threads that run straighter and wider than they are made: a jet.
func as_jet(width: float = 0.42) -> DragonStreams:
	CoopMode.refine(self, &"as_jet", [width])
	ShaderParams.set_param(self, &"wound", 0.2)
	ShaderParams.set_param(self, &"width", width)
	return self


## Lets go early.
func stop() -> void:
	CoopMode.refine(self, &"stop", [])
	if _let_go < 0.0:
		_let_go = 0.0


func _process(delta: float) -> void:
	delta *= TimeManager.arena_scale_for(self)
	_age += delta
	if _age >= _seconds:
		stop()
	if _let_go >= 0.0:
		_let_go += delta
		if _let_go >= FADE_TIME:
			queue_free()
			return
	_show()


func _show() -> void:
	var share := minf(_age / _seconds, 1.0)
	ShaderParams.set_param(self, &"clock", _age * _pace * (0.7 + 0.8 * share))
	ShaderParams.set_param(self, &"power", smoothstep(0.0, 0.25, share) * (1.0 - clampf(_let_go / FADE_TIME, 0.0, 1.0)))
