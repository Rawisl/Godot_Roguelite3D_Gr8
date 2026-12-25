extends MeshInstance3D
## Light that runs up a blade while a blow winds up: from the hilt at first, to the point as the blow falls. It hangs on
## the part that is the blade (or on a wing, along its edge) and follows it. One ribbon turned to the camera.

const LOOK := preload("res://art/materials/demon_beam.tres")
const SOFT := preload("res://art/materials/abyss_soft_beam.tres")
const FADE_TIME := 0.15
## Metres it is drawn toward the camera, so the blade does not hide it.
const TOWARD_CAMERA := 0.4
## Metres a second the light on it runs, at the start and at the end.
const SLOW_FLOW := 3.0
const FAST_FLOW := 11.0

var _hilt := Vector3.ZERO
var _tip := Vector3.FORWARD
var _seconds := 1.0
var _thickness := 0.5
var _age := 0.0
## Counts up from the moment it lets go, below 0 before.
var _fading := -1.0
var _flow := 0.0


## Hung on its part already. hilt and tip are in that part's own space, thickness in metres.
func run(hilt: Vector3, tip: Vector3, seconds: float, look: DemonFxLook, thickness: float) -> void:
	name = "BladeGlow"
	_hilt = hilt
	_tip = tip
	_seconds = maxf(seconds, 0.05)
	_thickness = thickness
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	quad.subdivide_width = 6
	mesh = quad
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	material_override = SOFT if look.soft else LOOK
	# The shader lays the ribbon out: the box of the quad says nothing about where it is.
	extra_cull_margin = 20.0
	add_to_group(DarkVeil.SHOWN_GROUP)
	add_to_group(HitReactionManager.NO_FLASH_GROUP)
	look.paint(self)
	ShaderParams.set_param(self, &"sag", 0.0)
	_show()


## Lets go early: the wind-up was cut short.
func stop() -> void:
	if _fading < 0.0:
		_fading = 0.0


func _process(delta: float) -> void:
	delta *= TimeManager.arena_scale_for(self)
	_age += delta
	var share := minf(_age / _seconds, 1.0)
	_flow += delta * lerpf(SLOW_FLOW, FAST_FLOW, share)
	if _fading >= 0.0:
		_fading += delta
		if _fading >= FADE_TIME:
			queue_free()
			return
	elif share >= 1.0:
		_fading = 0.0
	_show()


func _show() -> void:
	var share := minf(_age / _seconds, 1.0)
	var part := get_parent() as Node3D
	var from := part.to_global(_hilt)
	var to := part.to_global(_hilt.lerp(_tip, maxf(share, 0.05)))
	var camera := get_viewport().get_camera_3d()
	if camera != null:
		var nearer := (camera.global_position - from).normalized() * TOWARD_CAMERA
		from += nearer
		to += nearer
	ShaderParams.set_param(self, &"start", from)
	ShaderParams.set_param(self, &"end", to)
	ShaderParams.set_param(self, &"width", _thickness * lerpf(0.5, 1.0, share) * (1.0 - clampf(_fading / FADE_TIME, 0.0, 1.0)))
	ShaderParams.set_param(self, &"flow", _flow)
