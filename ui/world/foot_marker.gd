class_name FootMarker
extends Node3D
## The exact spot somebody is sent to: a small ring on the ground and an arrow over it that points down and bobs. Drawn
## over walls, as the ring of the range is.

const MATERIAL := preload("res://art/materials/range_ring.tres")

@export var color := Color(0.45, 0.95, 0.6)
@export var blocked_color := Color("#FF2D2D")
@export var ring_radius := 0.5
@export var ring_width := 0.12
## Metres over the ground of the arrow's tip, its height, and how far and how often it bobs.
@export var arrow_lift := 0.45
@export var arrow_height := 1.0
@export var bob := 0.16
@export var bob_speed := 5.0

var _arrow := Node3D.new()
var _paint: StandardMaterial3D
var _time := 0.0


func _ready() -> void:
	hide()
	_paint = MATERIAL.duplicate() as StandardMaterial3D
	_paint.albedo_color = color
	var ring := TorusMesh.new()
	ring.outer_radius = ring_radius
	ring.inner_radius = ring_radius - ring_width
	_add(self, ring, Vector3.UP * 0.05).scale.y = 0.1
	add_child(_arrow)
	var tip := CylinderMesh.new()
	tip.top_radius = arrow_height * 0.34
	tip.bottom_radius = 0.0
	tip.height = arrow_height * 0.5
	_add(_arrow, tip, Vector3.UP * tip.height * 0.5)
	var shaft := CylinderMesh.new()
	shaft.top_radius = arrow_height * 0.13
	shaft.bottom_radius = shaft.top_radius
	shaft.height = arrow_height * 0.5
	_add(_arrow, shaft, Vector3.UP * arrow_height * 0.75)


func show_at(at: Vector3, blocked := false) -> void:
	global_position = at
	_paint.albedo_color = blocked_color if blocked else color
	show()


func _process(delta: float) -> void:
	if visible:
		_time += delta
		_arrow.position.y = arrow_lift + bob * absf(sin(_time * bob_speed))


func _add(to: Node3D, mesh: Mesh, at: Vector3) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.material_override = _paint
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	to.add_child(part)
	part.position = at
	return part
