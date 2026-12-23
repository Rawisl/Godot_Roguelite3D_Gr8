extends MeshInstance3D
## A short picture that runs once and is gone: rings of blood over the ground, or a dark red cloud that closes over a
## body while it is swapped for another.

const LOOK := preload("res://art/materials/demon_hierophant_bloom.tres")
const WAVE_TIME := 0.6
## The cloud is thickest at closed_at of its material, a share of this.
const CLOUD_TIME := 0.75

var _seconds := 1.0
var _age := 0.0


## Rings that run out to metres, one behind the other.
static func waves(metres: float, count: int, look: DemonFxLook) -> MeshInstance3D:
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * metres * 2.0
	return _make(plane, WAVE_TIME, count, look)


static func cloud(size: Vector2, look: DemonFxLook) -> MeshInstance3D:
	var quad := QuadMesh.new()
	quad.size = size
	return _make(quad, CLOUD_TIME, 0, look)


## Game seconds from its start until the cloud hides what is in it.
static func closing_time() -> float:
	return CLOUD_TIME * float(LOOK.get_shader_parameter(&"closed_at"))


static func _make(shape: Mesh, seconds: float, count: int, look: DemonFxLook) -> MeshInstance3D:
	var bloom := new()
	bloom.name = "Bloom"
	bloom.mesh = shape
	bloom.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bloom.material_override = LOOK
	bloom._seconds = seconds
	# The cloud is turned to the camera in its shader.
	bloom.extra_cull_margin = 4.0
	look.paint(bloom)
	ShaderParams.set_param(bloom, &"waves", float(count))
	return bloom


func _process(delta: float) -> void:
	_age += delta * TimeManager.arena_scale_for(self)
	if _age >= _seconds:
		queue_free()
		return
	ShaderParams.set_param(self, &"share", _age / _seconds)
