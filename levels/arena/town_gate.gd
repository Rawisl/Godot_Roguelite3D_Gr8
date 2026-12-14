class_name TownGate
extends Node3D
## The open gateway of the Fortress. The node stands in the arch, on the line the barrier closes, its
## +X out to the arena: a commander past that line is inside the quarter.
##
## The Fortress body stays whole, so enemies and their attacks meet the same wall as ever. It reaches
## a few metres out from the wall that is seen, so the commander ignores it: what stops it is the
## level's own city wall, which leaves the gateway open, and the barrier across the gateway while
## TownState.is_gate_open() says no.

## Collision layer only the commander reads ("town_gate").
const LAYER := 1 << 8
const ENEMY_LAYER := 1 << 2
const SHADER := preload("res://art/shaders/town_barrier.gdshader")
## The arch hides what of the sheet lies outside its curve.
const BARRIER_HEIGHT := 4.3
const BARRIER_THICKNESS := 0.3
## Past the line, so a commander caught against a closing barrier is pushed back out, not in.
const BARRIER_DEPTH := 0.2

## Half the width of the gateway.
@export var half_width: float = 1.82
## A commander that just walked out goes through enemies until it is this far from the line, so a
## crowd at the gate cannot keep it in.
@export var leave_clearance: float = 1.5

var _commander: CharacterBody3D
var _barrier_shape: CollisionShape3D
var _barrier_mesh: MeshInstance3D
var _was_inside := false
var _leaving := false


func _ready() -> void:
	_build_barrier()


## x: metres past the line toward the quarter (negative: arena side). y: metres off the middle.
func offset_of(point: Vector3) -> Vector2:
	var local := to_local(point)
	return Vector2(-local.x, local.z)


func is_barred() -> bool:
	return _barrier_mesh.visible


func _physics_process(_delta: float) -> void:
	if not is_instance_valid(_commander):
		_adopt_commander()
		return
	var town: TownState = _commander.get(&"town_state")
	var barred := not town.in_town and not town.is_gate_open()
	_barrier_mesh.visible = barred
	_barrier_shape.disabled = not barred
	_update_enemy_collision(town.in_town)


func _update_enemy_collision(inside: bool) -> void:
	if inside != _was_inside:
		_was_inside = inside
		_leaving = not inside
		if inside:
			_commander.collision_mask &= ~ENEMY_LAYER
	if _leaving and offset_of(_commander.global_position).x < -leave_clearance:
		_leaving = false
	if not inside and not _leaving:
		_commander.collision_mask |= ENEMY_LAYER


## Takes the Fortress body out of the commander's way and the barrier into it.
func _adopt_commander() -> void:
	var commander := get_tree().get_first_node_in_group(&"commander") as CharacterBody3D
	var fortress := get_tree().get_first_node_in_group(&"fortress") as CollisionObject3D
	if commander == null or fortress == null or commander.get(&"town_state") == null:
		return
	commander.add_collision_exception_with(fortress)
	commander.collision_mask |= LAYER
	_commander = commander


func _build_barrier() -> void:
	var size := Vector2(half_width * 2.0, BARRIER_HEIGHT)
	var body := StaticBody3D.new()
	body.collision_layer = LAYER
	body.collision_mask = 0
	body.position = Vector3(-BARRIER_DEPTH, BARRIER_HEIGHT * 0.5, 0.0)
	var box := BoxShape3D.new()
	box.size = Vector3(BARRIER_THICKNESS, BARRIER_HEIGHT, size.x)
	_barrier_shape = CollisionShape3D.new()
	_barrier_shape.shape = box
	body.add_child(_barrier_shape)
	add_child(body)
	var quad := QuadMesh.new()
	quad.size = size
	var material := ShaderMaterial.new()
	material.shader = SHADER
	material.set_shader_parameter(&"size", size)
	_barrier_mesh = MeshInstance3D.new()
	_barrier_mesh.name = "Barrier"
	_barrier_mesh.mesh = quad
	_barrier_mesh.material_override = material
	_barrier_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_barrier_mesh.position = Vector3(0.0, BARRIER_HEIGHT * 0.5, 0.0)
	# Down until the commander is there to be asked.
	_barrier_shape.disabled = true
	_barrier_mesh.visible = false
	_barrier_mesh.rotation.y = PI * 0.5
	add_child(_barrier_mesh)
