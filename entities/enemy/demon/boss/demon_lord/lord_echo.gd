class_name LordEcho
extends Node3D
## What the true body leaves behind as it strikes: its own shape at that moment, in violet, which does the same blow again a
## little later. Only a picture: LordTrueBody deals the blow.

const LOOK := preload("res://art/materials/demon_lord_spirit.tres")
## The biggest parts of the body are enough to know it by.
const MOST_PARTS := 14
const FADE_TIME := 0.35

var _parts: Array[MeshInstance3D] = []
var _waits := 1.0
var _age := 0.0
var _goes := -1.0
var _from := Vector3.ZERO
var _to := Vector3.ZERO
var _slide := 0.0
var _slid := 0.0


## In the tree already. Its blow comes after so many seconds.
func take_shape(lord: DemonLord, look: DemonFxLook, seconds: float) -> void:
	name = "Echo"
	_waits = maxf(seconds, 0.05)
	var worn: Array[MeshInstance3D] = []
	for mesh: MeshInstance3D in lord.model().find_children("*", "MeshInstance3D", true, false):
		if mesh.mesh != null and mesh.is_visible_in_tree() and not mesh.is_in_group(HitReactionManager.NO_FLASH_GROUP):
			worn.append(mesh)
	worn.sort_custom(func(a: MeshInstance3D, b: MeshInstance3D) -> bool: return a.get_aabb().size.length() > b.get_aabb().size.length())
	for mesh in worn.slice(0, MOST_PARTS):
		var part := MeshInstance3D.new()
		part.mesh = mesh.mesh
		part.material_override = LOOK
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		part.add_to_group(DarkVeil.SHOWN_GROUP)
		part.add_to_group(HitReactionManager.NO_FLASH_GROUP)
		add_child(part)
		part.global_transform = mesh.global_transform
		look.paint(part)
		_parts.append(part)
	_show(0.0)


## Shoots off along its blow.
func slide(way: Vector3, seconds: float) -> void:
	_from = position
	_to = position + way
	_slide = maxf(seconds, 0.05)
	_slid = 0.0


## It has struck, and fades.
func let_go() -> void:
	if _goes < 0.0:
		_goes = 0.0


## Another blow of it comes after so many seconds.
func wait(seconds: float) -> void:
	_age = 0.0
	_waits = maxf(seconds, 0.05)


func _process(delta: float) -> void:
	delta *= TimeManager.arena_scale_for(self)
	_age += delta
	if _slide > 0.0:
		_slid = minf(_slid + delta / _slide, 1.0)
		position = _from.lerp(_to, _slid)
	if _goes >= 0.0:
		_goes += delta
		if _goes >= FADE_TIME:
			queue_free()
			return
	_show(clampf(_age / _waits, 0.0, 1.0))


## Faint at first, burning as its blow comes.
func _show(share: float) -> void:
	var left := 1.0 - clampf(_goes / FADE_TIME, 0.0, 1.0) if _goes >= 0.0 else 1.0
	for part in _parts:
		ShaderParams.set_param(part, &"fill_alpha", lerpf(0.22, 0.62, share) * left)
		ShaderParams.set_param(part, &"burn", lerpf(0.4, 1.5, share * share) * left)
