extends MeshInstance3D
## A sign a demon draws with light: runes on the ground, a rift standing in the air, a low wall of energy running out.
## Its material (art/materials/demon_*.tres) says what it is; this keeps its time, its colours and its end. One mesh,
## no particles, on arena time. Stays where it was put, and goes with its parent.

const FADE_TIME := 0.25
## Seconds it takes to come up.
const RISE_TIME := 0.12
## What reduced flashing leaves of a flash.
const CALM := 0.4

## For one placed in a scene, which stays as long as its parent.
@export var look: DemonFxLook
## How much faster its light runs at the end of its time than at the start.
@export var quicken: float = 1.0

## 0 for one that stays until stop().
var _seconds := 0.0
var _age := 0.0
var _clock := 0.0
## Counts up from the moment it goes, below 0 before.
var _leaving := -1.0
var _flare_time := 0.0
var _flare_left := 0.0


## Flat on the ground, reach metres from the middle to the edge.
static func lay(parent: Node, at: Vector3, reach: float, material: Material, colours: DemonFxLook, seconds: float) -> MeshInstance3D:
	CoopMode.echo(&"demon_mark", &"lay", [parent, at, reach, material, colours, seconds])
	return lay_strip(parent, at, Vector2.ONE * reach * 2.0, material, colours, seconds)


## The same with a width and a length of its own; the length runs along its +Z.
static func lay_strip(parent: Node, at: Vector3, size: Vector2, material: Material, colours: DemonFxLook, seconds: float) -> MeshInstance3D:
	CoopMode.echo(&"demon_mark", &"lay_strip", [parent, at, size, material, colours, seconds])
	var plane := PlaneMesh.new()
	plane.size = size
	return _make(parent, at, plane, material, colours, seconds)


## Upright, middle at a point; turn it with rotation.
static func stand(parent: Node, at: Vector3, size: Vector2, material: Material, colours: DemonFxLook, seconds: float) -> MeshInstance3D:
	CoopMode.echo(&"demon_mark", &"stand", [parent, at, size, material, colours, seconds])
	var quad := QuadMesh.new()
	quad.size = size
	return _make(parent, at, quad, material, colours, seconds)


## A round wall on the ground, reach metres from its middle and height metres high.
static func wall(parent: Node, at: Vector3, reach: float, height: float, material: Material, colours: DemonFxLook, seconds: float) -> MeshInstance3D:
	CoopMode.echo(&"demon_mark", &"wall", [parent, at, reach, height, material, colours, seconds])
	var side := CylinderMesh.new()
	side.top_radius = reach
	side.bottom_radius = reach
	side.height = height
	side.radial_segments = 32
	side.rings = 1
	side.cap_top = false
	side.cap_bottom = false
	return _make(parent, at + Vector3.UP * height * 0.5, side, material, colours, seconds)


static func _make(parent: Node, at: Vector3, shape: Mesh, material: Material, colours: DemonFxLook, seconds: float) -> MeshInstance3D:
	var mark := new()
	mark.name = "Mark"
	mark.mesh = shape
	mark.material_override = material
	mark.look = colours
	mark._seconds = seconds
	# In metres of the world whatever the size of the unit it hangs on.
	mark.top_level = true
	parent.add_child(mark)
	mark.global_position = at
	return mark


func _ready() -> void:
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if look != null:
		look.paint(self)
	ShaderParams.set_param(self, &"calm", _calm())
	_show()


static func _calm() -> float:
	return CALM if GameState.get_setting(&"reduce_flash", false) == true else 1.0


## Lets it fade before its time.
func stop() -> void:
	if _leaving < 0.0:
		_leaving = 0.0


## What its light has run by, for another picture to go on from.
func light_clock() -> float:
	return _clock


## Brightens once over seconds and settles again.
func flare(seconds: float) -> void:
	_flare_time = maxf(seconds, 0.05)
	_flare_left = _flare_time


func _process(delta: float) -> void:
	delta *= TimeManager.arena_scale_for(self)
	_age += delta
	_clock += delta * lerpf(1.0, quicken, _share())
	_flare_left = maxf(0.0, _flare_left - delta)
	if _leaving >= 0.0:
		_leaving += delta
		if _leaving >= FADE_TIME:
			queue_free()
			return
	elif _seconds > 0.0 and _age >= _seconds:
		_leaving = 0.0
	_show()


func _share() -> float:
	return minf(_age / _seconds, 1.0) if _seconds > 0.0 else 1.0


func _show() -> void:
	ShaderParams.set_param(self, &"share", _share())
	ShaderParams.set_param(self, &"clock", _clock)
	ShaderParams.set_param(self, &"fade", minf(_age / RISE_TIME, 1.0) * (1.0 - clampf(_leaving / FADE_TIME, 0.0, 1.0)))
	ShaderParams.set_param(self, &"flare", sin(PI * _flare_left / _flare_time) * _calm() if _flare_left > 0.0 else 0.0)
