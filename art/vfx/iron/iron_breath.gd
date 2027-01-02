class_name IronBreath
extends MeshInstance3D
## A breath under pressure: a heart of light from the mouth down onto the strip it hits and along it to the end, and round
## it burning smoke that is driven on, swells and turns black. stop() cuts it off. Only a picture. Runs on arena time.

const LOOK := preload("res://art/materials/iron_breath.tres")

## Game seconds it takes to the end of the strip, pours on, and thins out from the mouth.
@export var run_time: float = 0.17
@export var pour_time: float = 0.42
@export var fade_time: float = 0.3

var _mouth: Node3D
var _area: DemonArea
var _age := 0.0
var _look: DemonFxLook
var _next := 0.0

## Game seconds from one gust of smoke to the next, and the puffs in it.
const GUST_EVERY := 0.05
const GUST := 6


## Pours out of a marker on a model over a strip. Call it once it is in the tree.
func pour(mouth: Node3D, area: DemonArea, look: DemonFxLook) -> void:
	CoopMode.repeat(self, &"pour", [mouth, area, look])
	name = "Breath"
	_mouth = mouth
	_look = look
	_area = area
	top_level = true
	mesh = IronShapes.breath()
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	material_override = LOOK
	# The shader lays it out: the box of the mesh says nothing about where it is.
	extra_cull_margin = area.reach + 14.0
	global_transform = Transform3D(Basis.IDENTITY, area.origin)
	look.paint(self)
	ShaderParams.set_param(self, &"width", area.width)
	_show()


func stop() -> void:
	CoopMode.refine(self, &"stop", [])
	_age = maxf(_age, run_time + pour_time)


func _process(delta: float) -> void:
	_age += delta * TimeManager.arena_scale_for(self)
	if _age >= run_time + pour_time + fade_time:
		queue_free()
		return
	_gust()
	_show()


func _gust() -> void:
	if _age < _next or _age > run_time + pour_time:
		return
	_next = _age + GUST_EVERY
	var level := get_parent()
	if is_instance_valid(_mouth) and _mouth.is_inside_tree():
		var from := _mouth.global_position
		var down := (_area.origin * Vector3(1.0, 0.0, 1.0) + _area.way * _area.reach * 0.55 + Vector3.UP * 0.4 - from)
		IronDust.puff(level, IronDust.Kind.FIRE, from, 0.35, GUST, _look, 20.0, down)
	var front := minf(_age / run_time, 1.0)
	for i in 2:
		var at := _area.point_at(randf_range(0.25, 1.0) * front, randf_range(-0.6, 0.6))
		IronDust.puff(level, IronDust.Kind.FIRE, at + Vector3.UP * 0.3, _area.width * 0.35, 4, _look, 9.0, _area.way + Vector3.UP * 0.15)
	IronDust.puff(level, IronDust.Kind.HAZE, _area.point_at(front, 0.0), _area.width * 0.5, 2, _look, 5.0, _area.way)


func _show() -> void:
	if is_instance_valid(_mouth) and _mouth.is_inside_tree():
		ShaderParams.set_param(self, &"mouth", _mouth.global_position)
	var ground := _area.origin * Vector3(1.0, 0.0, 1.0)
	ShaderParams.set_param(self, &"touch", ground + _area.way * _area.reach * 0.62 + Vector3.UP * 0.5)
	ShaderParams.set_param(self, &"finish", ground + _area.way * _area.reach + Vector3.UP * 0.35)
	ShaderParams.set_param(self, &"front", minf(_age / run_time, 1.0))
	ShaderParams.set_param(self, &"gone", clampf((_age - run_time - pour_time) / fade_time, 0.0, 1.0))
	ShaderParams.set_param(self, &"clock", _age)
