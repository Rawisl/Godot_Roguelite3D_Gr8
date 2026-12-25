class_name SwordSpray
extends SwordFxPart
## The bits an element's sword knocks off an enemy where it hits: they fly the way the blade goes, sideways from
## a level cut and up from a rising one. With a flash (Star) of the element's own shape over it.
## Enemies one swing hits at the same moment share it: one emitter and one MultiMesh of stars for all of them.

## The most places it shows at once, as many as sword_fx_particles.gdshader has room for.
const MOST := 8
## Share of the bits a single place gets; from two places on they share all of them.
const BITS_FOR_ONE := 0.5

@export var star_time := 0.14
@export var star_size := 1.3
## Metres a second the bits fly the way of the blade, and how much of it is turned upward when the blade comes
## down, so they do not fly into the ground.
@export var push := 7.0
@export_range(0.0, 1.0) var lift_when_down := 0.8

var _age := -1.0
## The places struck, from this node; w is the size of the bits there.
var _spots := PackedVector4Array()

@onready var _bits := $Bits as GPUParticles3D
@onready var _star := $Star as MultiMeshInstance3D


func _ready() -> void:
	super()
	top_level = true
	var stars := MultiMesh.new()
	stars.transform_format = MultiMesh.TRANSFORM_3D
	stars.mesh = _bits.draw_pass_1
	stars.instance_count = MOST
	_star.multimesh = stars
	ShaderParams.set_param(_star, &"kind_of_mesh", 5.0)
	ShaderParams.set_param(_star, &"base_size", star_size * 0.5)
	hide()


func is_playing() -> bool:
	return _age >= 0.0


## Starts it over at a place; way is the way the blade goes.
func play(at: Vector3, way: Vector3) -> void:
	global_transform = Transform3D(Basis.IDENTITY, at)
	_age = 0.0
	_spots.clear()
	var flown := way.normalized()
	if flown.y < 0.0:
		flown.y = -flown.y * lift_when_down
	_set_motion(_bits, &"push", flown * push)
	ShaderParams.set_param(_star, &"mesh_age", 0.0)
	ShaderParams.set_param(_star, &"mesh_turn", randf())
	_star.show()
	show()
	also_at(at)


## Another enemy struck at the same moment. Those over MOST show nothing.
func also_at(at: Vector3) -> void:
	if _spots.size() >= MOST:
		return
	var from := at - global_position
	_star.multimesh.set_instance_transform(_spots.size(), Transform3D(Basis.IDENTITY, from))
	_spots.append(Vector4(from.x, from.y, from.z, 1.0))
	_star.multimesh.visible_instance_count = _spots.size()
	var all := _spots.duplicate()
	all.resize(MOST)
	_set_motion(_bits, &"spots", all)
	_set_motion(_bits, &"spot_count", _spots.size())
	_burst(_bits)


## How many places it shows now. For tests.
func places() -> int:
	return _spots.size() if is_playing() else 0


func _thin_out() -> void:
	super()
	if _bits != null:
		_bits.amount_ratio *= minf(BITS_FOR_ONE * maxi(_spots.size(), 1), 1.0)


func _process(delta: float) -> void:
	super(delta)
	if _age < 0.0:
		return
	_age += delta
	_star.visible = _age < star_time
	ShaderParams.set_param(_star, &"mesh_age", clampf(_age / star_time, 0.0, 1.0))
	if _age >= maxf(star_time, _bits.lifetime):
		_age = -1.0
		hide()
