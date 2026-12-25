class_name SoulBurn
extends Node3D
## The blue fire of a burst soul lamp on an enemy, for as long as the burn lasts. Only a picture: the damage is the
## burn of the enemy (Enemy.apply_burn). Shows in the dark as well.

const FLAME := preload("res://art/materials/dark_point_lamp_flame.tres")
const FADE := 0.35
## Round the body: metres to the side and to the front as shares of its height, up its height, and size.
const TONGUES: Array[Vector4] = [
	Vector4(0.0, 0.12, 0.05, 0.95), Vector4(-0.2, -0.05, 0.22, 0.7), Vector4(0.2, -0.02, 0.3, 0.62), Vector4(0.04, -0.14, 0.5, 0.55),
]

var _left := 0.0
var _size := 0.0
var _motes: AbyssSparks


## Sets an enemy on fire, or keeps one that burns already burning.
static func set_on(unit: Enemy, seconds: float, look: DemonFxLook) -> SoulBurn:
	var burn := unit.get_node_or_null(^"SoulBurn") as SoulBurn
	if burn == null:
		burn = SoulBurn.new()
		burn.name = "SoulBurn"
		burn.add_to_group(DarkVeil.SHOWN_GROUP)
		unit.add_child(burn)
		burn._light(unit._head_top(), look)
		unit.health.died.connect(burn._end, CONNECT_ONE_SHOT)
	burn._left = seconds
	return burn


func _light(tall: float, look: DemonFxLook) -> void:
	for tongue in TONGUES:
		var quad := QuadMesh.new()
		quad.size = Vector2(0.83, 1.0) * tall * tongue.w
		quad.center_offset = Vector3.UP * quad.size.y * 0.5
		var flame := MeshInstance3D.new()
		flame.mesh = quad
		flame.material_override = FLAME
		flame.position = Vector3(tongue.x, tongue.z, tongue.y) * tall
		flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		flame.set_meta(UnitMarkers.NO_OUTLINE_META, true)
		flame.add_to_group(HitReactionManager.NO_FLASH_GROUP)
		add_child(flame)
	_motes = AbyssSparks.stream(self, AbyssSparks.Kind.MOTE, 8, look)
	_motes.add_to_group(HitReactionManager.NO_FLASH_GROUP)
	_motes.position.y = tall * 0.4
	_motes.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	_motes.emission_sphere_radius = tall * 0.3
	_motes.flow(true)
	scale = Vector3.ONE * 0.01


func _end() -> void:
	_left = minf(_left, FADE)


func _process(delta: float) -> void:
	delta *= TimeManager.arena_scale_for(self)
	_left -= delta
	if _left <= 0.0:
		queue_free()
		return
	_size = move_toward(_size, clampf(_left / FADE, 0.0, 1.0), delta / 0.12)
	scale = Vector3.ONE * maxf(_size, 0.01)
