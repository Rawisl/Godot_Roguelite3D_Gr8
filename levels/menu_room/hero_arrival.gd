class_name HeroArrival
extends Node3D
## The flash a hero comes out of or goes up in: a shaft of light, a ring that runs out over the floor, and sparks. It
## removes itself.

@export var flash_time := 0.55
@export var light_energy := 3.0
@export var ring_reach := 1.05

@onready var _shaft: MeshInstance3D = %Shaft
@onready var _ring: MeshInstance3D = %Ring
@onready var _light: OmniLight3D = %Light
@onready var _sparks: CPUParticles3D = %Sparks


func _ready() -> void:
	_sparks.emitting = true
	var beam := _own_paint(_shaft)
	var wave := _own_paint(_ring)
	_light.light_energy = light_energy
	_shaft.scale = Vector3(1.0, 0.2, 1.0)
	_ring.scale = Vector3(0.2, 0.1, 0.2)
	var flash := create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	flash.tween_property(_shaft, ^"scale", Vector3(0.12, 1.25, 0.12), flash_time)
	flash.tween_property(beam, ^"albedo_color:a", 0.0, flash_time)
	flash.tween_property(_ring, ^"scale", Vector3(ring_reach, 0.1, ring_reach), flash_time)
	flash.tween_property(wave, ^"albedo_color:a", 0.0, flash_time)
	flash.tween_property(_light, ^"light_energy", 0.0, flash_time)
	flash.chain().tween_interval(_sparks.lifetime)
	flash.chain().tween_callback(queue_free)


## Each flash fades by itself.
func _own_paint(part: MeshInstance3D) -> StandardMaterial3D:
	var paint := part.get_active_material(0).duplicate() as StandardMaterial3D
	part.material_override = paint
	return paint
