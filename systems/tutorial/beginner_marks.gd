class_name BeginnerMarks
extends Node3D
## What the beginner run draws on the ground, in a colour that stands out from the sand
## (art/materials/beginner_mark.tres): the circle to stand in for a repair. It stays for as long as
## it is asked for.

const HEIGHT := 0.06
const RING_WIDTH := 0.16
## The circle swells and shrinks by this share, this many times a second.
const SWELL := 0.04
const SWELL_SPEED := 0.8

@export var material: Material

var _ring := MeshInstance3D.new()


func _ready() -> void:
	_ring.material_override = material
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ring.hide()
	add_child(_ring)


func _process(_delta: float) -> void:
	if _ring.visible:
		var swell := 1.0 + SWELL * sin(TAU * SWELL_SPEED * TimeManager.real_time)
		_ring.scale = Vector3(swell, 0.25, swell)


func show_circle(center: Vector3, radius: float) -> void:
	var torus := TorusMesh.new()
	torus.inner_radius = radius - RING_WIDTH
	torus.outer_radius = radius + RING_WIDTH
	torus.rings = 64
	_ring.mesh = torus
	_ring.global_position = Vector3(center.x, HEIGHT, center.z)
	_ring.show()


func hide_circle() -> void:
	_ring.hide()
