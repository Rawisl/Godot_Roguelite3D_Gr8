class_name UnitShadows
extends MultiMeshInstance3D
## A soft dark spot under every unit, bosses too, and under the commander, in place of a real shadow. A unit in the
## shadow map is a skinned mesh drawn once more for every cascade; the spots of a whole crowd are one draw.

const SHADER := preload("res://art/shaders/blob_shadow.gdshader")
## Floats of one transform in the buffer of a MultiMesh.
const STRIDE := 12
## Spots the buffer grows by.
const STEP := 64

## Radius of a spot against the radius a unit takes up on the ground. Wide enough to show round the feet: the camera
## looks down over the body.
@export var spread := 1.7
## The same for a boss, against how far its body reaches from its middle.
@export var boss_spread := 0.75
## Metres above the ground, so the spot does not flicker with it.
@export var lift := 0.05
## Radius of the commander's spot.
@export var hero_radius := 0.75

var _buffer := PackedFloat32Array()


func _init() -> void:
	# After everything that moves a unit in the frame.
	process_priority = 100
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# The units are all over the map, so it is always in view: no box to work out again every frame.
	custom_aabb = AABB(Vector3(-5000, -5000, -5000), Vector3(10000, 10000, 10000))
	var quad := PlaneMesh.new()
	quad.size = Vector2(2.0, 2.0)
	var dark := ShaderMaterial.new()
	dark.shader = SHADER
	# Under the rings and warnings drawn on the ground.
	dark.render_priority = -1
	quad.material = dark
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = quad
	multimesh.visible_instance_count = 0


## Spots shown now.
func count() -> int:
	return multimesh.visible_instance_count


func _process(_delta: float) -> void:
	var used := 0
	for node in get_tree().get_nodes_in_group(&"enemy"):
		var unit := node as Enemy
		if unit == null or not unit.shows_on_ground():
			continue
		var radius := unit.nav.radius * unit.scale.x * spread
		if unit.is_boss():
			# A dragon is far wider than the way it needs.
			radius = maxf(radius, unit.flat_hit_reach() * boss_spread)
		used = _put(used, unit.global_position, radius, unit.get_floor_normal() if unit.is_on_floor() else Vector3.UP)
	# In a leap only the model leaves the ground, so the spot stays below it.
	for node in get_tree().get_nodes_in_group(&"commander"):
		var hero := node as CharacterBody3D
		if hero != null and hero.is_visible_in_tree():
			used = _put(used, hero.global_position, hero_radius, hero.get_floor_normal() if hero.is_on_floor() else Vector3.UP)
	if used > 0:
		multimesh.buffer = _buffer
	multimesh.visible_instance_count = used


## Writes spot number `at` and returns the number of the next one.
func _put(at: int, ground: Vector3, radius: float, up: Vector3) -> int:
	if at >= multimesh.instance_count:
		multimesh.instance_count = at + STEP
		_buffer.resize(multimesh.instance_count * STRIDE)
	# Lies on a slope as the unit stands on it.
	var side := up.cross(Vector3.BACK).normalized() * radius
	var ahead := side.cross(up)
	var middle := ground + up * lift
	var i := at * STRIDE
	_buffer[i] = side.x
	_buffer[i + 1] = up.x
	_buffer[i + 2] = ahead.x
	_buffer[i + 3] = middle.x
	_buffer[i + 4] = side.y
	_buffer[i + 5] = up.y
	_buffer[i + 6] = ahead.y
	_buffer[i + 7] = middle.y
	_buffer[i + 8] = side.z
	_buffer[i + 9] = up.z
	_buffer[i + 10] = ahead.z
	_buffer[i + 11] = middle.z
	return at + 1
