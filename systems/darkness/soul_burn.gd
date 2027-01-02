class_name SoulBurn
extends MultiMeshInstance3D
## The blue fire of a burst soul lamp on an enemy, for as long as the burn lasts. Only a picture: the damage is the
## burn of the enemy (Enemy.apply_burn). Shows in the dark as well. All its tongues are one draw call, and every one of
## these shares the same mesh.

const FLAME := preload("res://art/materials/dark_point_lamp_flame.tres")
const FADE := 0.35
const RISE := 0.12
## Round the body, as shares of its height: metres to the side, up, and to the front, and size.
const TONGUES: Array[Vector4] = [
	Vector4(0.0, 0.05, 0.12, 0.95), Vector4(-0.2, 0.22, -0.05, 0.7), Vector4(0.2, 0.3, -0.02, 0.62), Vector4(0.04, 0.5, -0.14, 0.55),
]

static var _tongues: MultiMesh

var _left := 0.0
var _size := 0.0
var _tall := 1.0


## Sets an enemy on fire, or keeps one that burns already burning.
static func set_on(unit: Enemy, seconds: float) -> SoulBurn:
	# A unit with no number yet would go out as a place, and a place cannot be set on fire.
	if CoopMode.word_of_unit(unit) != null:
		CoopMode.echo(&"soul_burn", &"set_on", [unit, seconds])
	var burn := unit.get_node_or_null(^"SoulBurn") as SoulBurn
	if burn == null:
		burn = sample()
		burn.name = "SoulBurn"
		burn.add_to_group(DarkVeil.SHOWN_GROUP)
		burn.add_to_group(HitReactionManager.NO_FLASH_GROUP)
		burn.set_meta(UnitMarkers.NO_OUTLINE_META, true)
		burn._tall = unit._head_top()
		burn.scale = Vector3.ONE * 0.01
		unit.add_child(burn)
		unit.health.died.connect(burn._end, CONNECT_ONE_SHOT)
	burn._left = seconds
	return burn


## One that hangs on nothing, for the shader warm-up.
static func sample() -> SoulBurn:
	if _tongues == null:
		_tongues = flames(TONGUES.size(), Vector2(0.83, 1.0))
		for i in TONGUES.size():
			var tongue := TONGUES[i]
			_tongues.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * tongue.w), Vector3(tongue.x, tongue.y, tongue.z)))
	var burn := SoulBurn.new()
	burn.multimesh = _tongues
	burn.material_override = FLAME
	burn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# The flames turn to the camera, out of the box they are reckoned in.
	burn.extra_cull_margin = 2.0
	return burn


## Room for count flames of one size, standing on their feet.
static func flames(count: int, size: Vector2) -> MultiMesh:
	var quad := QuadMesh.new()
	quad.size = size
	quad.center_offset = Vector3.UP * size.y * 0.5
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = quad
	many.instance_count = count
	return many


func _end() -> void:
	_left = minf(_left, FADE)


func _process(delta: float) -> void:
	# The copy of a unit on a co-op client does not say that it died.
	var unit := get_parent() as Enemy
	if unit != null and unit.is_dead:
		_end()
	delta *= TimeManager.arena_scale_for(self)
	_left -= delta
	if _left <= 0.0:
		queue_free()
		return
	_size = move_toward(_size, clampf(_left / FADE, 0.0, 1.0), delta / RISE)
	scale = Vector3.ONE * _tall * maxf(_size, 0.01)
