class_name BroodWard
extends Node3D
## The cover over a whelp: a dome of jade scales that grows up out of the ground, motes going round it, a ring where it is
## struck, and scales flying apart at the end. Only a picture; the whelp says how long. Runs on arena time.

const LOOK := preload("res://art/vfx/demon/looks/ward.tres")
const DOME := preload("res://art/materials/brood_queen_ward.tres")
const MOTES := 7
const GROW_TIME := 0.28
const BREAK_TIME := 0.4
const RING_TIME := 0.45

@export var radius: float = 1.45
@export var height: float = 2.25

var _age := 0.0
var _broken := -1.0
var _ring := 1.0
var _dome: MeshInstance3D
var _motes: MultiMeshInstance3D


func _ready() -> void:
	_dome = MeshInstance3D.new()
	_dome.mesh = BroodShapes.dome()
	_dome.material_override = DOME
	_dome.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_dome.scale = Vector3(radius, height, radius)
	_dome.extra_cull_margin = 2.0
	_dome.add_to_group(HitReactionManager.NO_FLASH_GROUP)
	add_child(_dome)
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = AbyssShapes.shard()
	many.instance_count = MOTES
	_motes = MultiMeshInstance3D.new()
	_motes.multimesh = many
	var bright := StandardMaterial3D.new()
	bright.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bright.albedo_color = LOOK.glow.lerp(LOOK.core, 0.4)
	_motes.material_override = bright
	_motes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_motes.add_to_group(HitReactionManager.NO_FLASH_GROUP)
	add_child(_motes)
	hide()


func raise_up() -> void:
	if visible and _broken < 0.0:
		return
	_age = 0.0
	_broken = -1.0
	_ring = 1.0
	show()
	_draw_all()


func break_up() -> void:
	if not visible or _broken >= 0.0:
		return
	_broken = 0.0
	AbyssSparks.throw(_level(), AbyssSparks.Kind.CHIP, global_position + Vector3.UP * height * 0.6, Vector3.UP, 14, LOOK, 5.5, 80.0, radius * 0.8)


## A blow fell on it from a point.
func struck_from(point: Vector3) -> void:
	if not visible or _broken >= 0.0:
		return
	var way := (point - global_position) * Vector3(1.0, 0.0, 1.0)
	way = way.normalized() if way.length_squared() > 0.01 else Vector3.BACK
	_ring = 0.0
	ShaderParams.set_param(_dome, &"struck", (global_basis.orthonormalized().inverse() * way + Vector3.UP * 0.5).normalized())
	AbyssSparks.throw(_level(), AbyssSparks.Kind.CHIP, global_position + way * radius + Vector3.UP * height * 0.5, way + Vector3.UP * 0.4, 6, LOOK, 5.0, 35.0)


func _level() -> Node:
	return get_parent().get_parent()


func _process(delta: float) -> void:
	if not visible:
		return
	delta *= TimeManager.arena_scale_for(self)
	_age += delta
	_ring = minf(1.0, _ring + delta / RING_TIME)
	if _broken >= 0.0:
		_broken += delta / BREAK_TIME
		if _broken >= 1.0:
			hide()
			return
	_draw_all()


func _draw_all() -> void:
	ShaderParams.set_param(_dome, &"clock", _age)
	ShaderParams.set_param(_dome, &"grown", minf(_age / GROW_TIME, 1.0))
	ShaderParams.set_param(_dome, &"apart", maxf(_broken, 0.0))
	ShaderParams.set_param(_dome, &"ring", _ring)
	var left := 1.0 - maxf(_broken, 0.0)
	for i in MOTES:
		var angle := _age * (1.4 + 0.25 * (i % 3)) + TAU * i / MOTES
		var high := height * (0.18 + 0.55 * absf(sin(i * 1.9 + _age * 0.5)))
		var out := radius * 1.12 * sqrt(maxf(1.0 - pow(high / height, 2.0), 0.1))
		var size := (0.26 + 0.1 * sin(i * 2.7)) * left * minf(_age / GROW_TIME, 1.0)
		_motes.multimesh.set_instance_transform(i, Transform3D(Basis(Vector3.UP, -angle).rotated(Vector3.RIGHT, _age * 2.0 + i).scaled(Vector3.ONE * maxf(size, 0.001)),
				Vector3(cos(angle) * out, high, sin(angle) * out)))
