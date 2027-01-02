class_name AbyssFire
extends MultiMeshInstance3D
## A burst or a pillar of the abyss's fire: solid tongues round a white-hot heart, the tall ones in the middle, black
## smoke torn off its rim. It shoots up, holds and dies down.

const LOOK := preload("res://art/materials/abyss_fire.tres")
const SOFT := preload("res://art/materials/abyss_soft_fire.tres")
const TONGUES := 26

var _seconds := 0.6
var _age := 0.0
var _turn := 0.0


## A bed of tongues to be placed with set_tongue(). Soft ones are cards for a material of abyss_soft_flame.
static func bed(count: int, material: Material, soft: bool = false) -> MultiMeshInstance3D:
	var tongues := MultiMeshInstance3D.new()
	_fill(tongues, count, material, soft)
	return tongues


static func _fill(tongues: MultiMeshInstance3D, count: int, material: Material, soft: bool = false) -> void:
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_custom_data = true
	many.mesh = AbyssShapes.card() if soft else AbyssShapes.lick()
	many.instance_count = count
	tongues.multimesh = many
	tongues.material_override = material
	tongues.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# The shader bends them out of the box they are reckoned in.
	tongues.extra_cull_margin = 4.0


## A tongue at a point of the bed, up its own way, leaning out toward out. heat 1 is white at its root; place is where
## along what burns it stands, for a fire that spreads.
static func set_tongue(tongues: MultiMeshInstance3D, index: int, at: Vector3, up: Vector3, out: Vector3, tall: float, wide: float, heat: float,
		place: float = 0.0) -> void:
	var right := up.cross(out).normalized()
	if right.length_squared() < 0.5:
		right = up.cross(Vector3.RIGHT if absf(up.x) < 0.9 else Vector3.BACK).normalized()
	var stance := Basis(right, up.normalized(), right.cross(up).normalized())
	tongues.multimesh.set_instance_transform(index, Transform3D(stance.scaled_local(Vector3(wide, tall, wide)), at))
	tongues.multimesh.set_instance_custom_data(index, Color(heat, place, 0.0, 0.0))


## height and radius in metres; it lives for seconds.
static func rise(parent: Node, at: Vector3, height: float, radius: float, look: DemonFxLook, seconds: float = 0.6) -> AbyssFire:
	CoopMode.echo(&"abyss_fire", &"rise", [parent, at, height, radius, look, seconds])
	var fire := AbyssPool.take(parent, AbyssFire, look.soft) as AbyssFire
	fire.name = "Fire"
	if fire.multimesh == null:
		_fill(fire, TONGUES, SOFT if look.soft else LOOK, look.soft)
	fire.global_position = at
	fire._seconds = maxf(seconds, 0.1)
	fire._age = 0.0
	fire._turn = randf() * 20.0
	var wide := clampf(height * 0.42, radius * 0.9, radius * 1.9)
	for i in TONGUES:
		# Each a golden turn on from the last, from the middle out.
		var share := (i + 0.5) / TONGUES
		var out := Vector3.BACK.rotated(Vector3.UP, i * 2.4)
		var tall := height * lerpf(1.0, 0.3, share) * randf_range(0.6, 1.1)
		set_tongue(fire, i, out * radius * sqrt(share) * 0.85, (Vector3.UP + out * 0.35 * share).normalized(), out, tall,
				wide * randf_range(0.7, 1.1), 1.0 - share)
	look.paint(fire)
	fire._show()
	AbyssSparks.throw(parent, AbyssSparks.Kind.SMOKE, at + Vector3.UP * height * 0.35, Vector3.UP, clampi(roundi(height * 1.5), 3, 9), look,
			height * 0.9, 25.0, radius * 0.9)
	return fire


func _process(delta: float) -> void:
	_age += delta * TimeManager.arena_scale_for(self)
	if _age >= _seconds:
		AbyssPool.give_back(self)
		return
	_show()


func _show() -> void:
	var share := _age / _seconds
	var risen := 1.0 - pow(1.0 - minf(share / 0.2, 1.0), 3.0)
	ShaderParams.set_param(self, &"power", maxf(risen, 0.01) * (1.0 - smoothstep(0.55, 1.0, share)))
	ShaderParams.set_param(self, &"clock", _turn + _age)
