class_name BroodFire
extends MultiMeshInstance3D
## The Brood Queen's fire: cards that turn to the camera, each with a flame torn out of noise, so that many of them run
## into one body of fire. bed() is a number of them to be placed with set_flame(); rise() a burst or a pillar that shoots
## up, holds and dies down, with light round its foot and smoke over it. Only a picture. Runs on arena time.

const LOOK := preload("res://art/materials/brood_queen_flame.tres")
const FLAMES := 15
const STEPS := 6

var _seconds := 0.6
var _age := 0.0
var _turn := 0.0

static var _card: Mesh


## A card a metre wide that stands on the origin, a metre high, cut across so that it can bend.
static func card() -> Mesh:
	if _card == null:
		var plane := PlaneMesh.new()
		plane.orientation = PlaneMesh.FACE_Z
		plane.size = Vector2.ONE
		plane.subdivide_depth = STEPS
		plane.center_offset = Vector3.UP * 0.5
		_card = plane
	return _card


static func bed(count: int, material: Material = LOOK) -> MultiMeshInstance3D:
	var flames := MultiMeshInstance3D.new()
	_fill(flames, count, material)
	return flames


static func _fill(flames: MultiMeshInstance3D, count: int, material: Material) -> void:
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_custom_data = true
	many.mesh = card()
	many.instance_count = count
	flames.multimesh = many
	flames.material_override = material
	flames.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# The shader turns them out of the box they are reckoned in.
	flames.extra_cull_margin = 4.0


## A flame at a point of the bed, up its own way. heat 1 is white at its root; place is where along what burns it stands,
## for a fire that spreads.
static func set_flame(flames: MultiMeshInstance3D, index: int, at: Vector3, up: Vector3, tall: float, wide: float, heat: float, place: float = 0.0) -> void:
	up = up.normalized()
	var right := up.cross(Vector3.BACK if absf(up.z) < 0.9 else Vector3.RIGHT).normalized()
	flames.multimesh.set_instance_transform(index, Transform3D(Basis(right * wide, up * tall, right.cross(up) * wide), at))
	flames.multimesh.set_instance_custom_data(index, Color(heat, place, 0.0, 0.0))


## height and radius in metres; it lives for seconds.
static func rise(parent: Node, at: Vector3, height: float, radius: float, look: DemonFxLook, seconds: float = 0.6) -> BroodFire:
	CoopMode.echo(&"brood_fire", &"rise", [parent, at, height, radius, look, seconds])
	var fire := AbyssPool.take(parent, BroodFire) as BroodFire
	fire.name = "Fire"
	if fire.multimesh == null:
		_fill(fire, FLAMES, LOOK)
	fire.global_position = at
	fire._seconds = maxf(seconds, 0.1)
	fire._age = 0.0
	fire._turn = randf() * 20.0
	for i in FLAMES:
		# Each a golden turn on from the last, the tall ones in the middle.
		var share := (i + 0.5) / FLAMES
		var out := Vector3.BACK.rotated(Vector3.UP, i * 2.4)
		var tall := height * lerpf(1.15, 0.4, share) * randf_range(0.75, 1.1)
		set_flame(fire, i, out * radius * sqrt(share), Vector3.UP + out * 0.4 * share, tall, minf(tall * 0.75, radius * 2.4 + 0.5) * randf_range(0.85, 1.15), 1.0 - share * 0.7)
	look.paint(fire)
	fire._show()
	BroodGlow.flash(parent, at + Vector3.UP * height * 0.3, height * 1.3 + radius * 2.0, look, seconds, 0.55)
	AbyssSparks.throw(parent, AbyssSparks.Kind.SMOKE, at + Vector3.UP * height * 0.5, Vector3.UP, clampi(roundi(height * 1.6), 3, 10), look, height * 0.8, 25.0, radius)
	AbyssSparks.throw(parent, AbyssSparks.Kind.MOTE, at + Vector3.UP * height * 0.3, Vector3.UP, clampi(roundi(height * 3.0), 4, 14), look, height * 1.4, 35.0, radius)
	return fire


func _process(delta: float) -> void:
	_age += delta * TimeManager.arena_scale_for(self)
	if _age >= _seconds:
		AbyssPool.give_back(self)
		return
	_show()


func _show() -> void:
	var share := _age / _seconds
	var risen := 1.0 - pow(1.0 - minf(share / 0.22, 1.0), 3.0)
	ShaderParams.set_param(self, &"power", maxf(risen, 0.01) * (1.0 - 0.75 * smoothstep(0.5, 1.0, share)))
	ShaderParams.set_param(self, &"tear", lerpf(0.34, 1.1, smoothstep(0.35, 1.0, share)))
	ShaderParams.set_param(self, &"clock", _turn + _age)
