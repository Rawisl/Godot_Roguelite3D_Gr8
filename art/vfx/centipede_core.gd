class_name CentipedeCore
extends Node3D

## Crystal core on the front of the chest bone (the sternum) of the Skeletal Centipede. While the
## armor holds it sits at rest, dull and unlit. At the armor break it slides forward a little and
## glows neon (red once enraged). Its front never passes frame_front, the limit set by the model.
## BossFxManager owns the pulse: it feeds set_glow_energy() and picks the state. The push follows
## the delta of _process, so it runs on game time (x2, x3, stops while paused).
## Local axes are skeleton space: Y up, +Z forward. All colours are in boss_centipede_core.tres.

## Crystal z at rest, while the armor holds.
@export var sunk_z: float = 0.0
## How far the crystal slides forward when exposed. Tuned so its centre reaches the sternum surface:
## a thin front sliver sticks out while armored, half of it once the armor breaks.
@export var push_distance: float = 0.0096
## Game seconds the slide takes.
@export var push_time: float = 0.4
## Furthest local z the front face of the crystal may reach.
@export var frame_front: float = 0.0222

var _exposed := false
var _lit := false
var _enraged := false
var _glow_energy := 0.0
var _push := 0.0
var _material: ShaderMaterial
var _depth := 0.0

@onready var _crystal: Node3D = $Crystal


func _ready() -> void:
	var meshes := _crystal.find_children("*", "MeshInstance3D", true, false)
	# Own copy of the material, so the shared resource on disk is never changed at run time.
	_material = (meshes[0] as MeshInstance3D).material_override.duplicate() as ShaderMaterial
	for node in meshes:
		var mesh_instance := node as MeshInstance3D
		mesh_instance.material_override = _material
		# Furthest point of the crystal in front of its centre.
		var bounds := mesh_instance.mesh.get_aabb()
		_depth = maxf(_depth, (bounds.position.z + bounds.size.z) * mesh_instance.scale.z * _crystal.scale.z)
	show_sunk()
	set_lit(false)


func _process(delta: float) -> void:
	if not _exposed or _push >= 1.0:
		return
	_push = minf(_push + delta / maxf(push_time, 0.001), 1.0)
	_place_crystal()


## The crystal at rest, as long as the armor holds.
func show_sunk() -> void:
	_exposed = false
	_push = 0.0
	_place_crystal()


## The crystal slides forward over push_time.
func show_exposed() -> void:
	if _exposed:
		return
	_exposed = true


func is_exposed() -> bool:
	return _exposed


func set_enraged(on: bool) -> void:
	_enraged = on
	_material.set_shader_parameter(&"enraged", 1.0 if on else 0.0)


## Lit: the crystal glows. Unlit it stays dull and the glow energy reads 0.
func set_lit(on: bool) -> void:
	_lit = on
	_material.set_shader_parameter(&"glow", 1.0 if on else 0.0)


func is_lit() -> bool:
	return _lit


func set_glow_energy(energy: float) -> void:
	_glow_energy = energy
	_material.set_shader_parameter(&"glow_energy", energy)


func get_glow_energy() -> float:
	return _glow_energy if _lit else 0.0


## Colour of the glow in the material: the enraged colour once enraged, else neon.
func get_glow_color() -> Color:
	return _material.get_shader_parameter(&"enraged_color" if _enraged else &"neon_color")


## Local z of the front face of the crystal.
func crystal_front_z() -> float:
	return _crystal.position.z + _depth


func _place_crystal() -> void:
	var z := sunk_z + push_distance * smoothstep(0.0, 1.0, _push)
	# Never past the front of the bone frame.
	z = minf(z, frame_front - _depth)
	_crystal.position.z = z
