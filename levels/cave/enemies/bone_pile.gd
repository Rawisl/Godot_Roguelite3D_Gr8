extends "res://levels/cave/enemies/choppable.gd"
## What an elite ice bones falls into the first time it is killed. It shakes harder and harder until the bones stand up
## again, unless the sword scatters it first.

const Fx := preload("res://levels/cave/enemies/cave_fx.gd")
const BONES: Array[PackedScene] = [
	preload("res://contents/assets/environment/kaykit_cave/halloween/bone_A.gltf"),
	preload("res://contents/assets/environment/kaykit_cave/halloween/bone_B.gltf"),
	preload("res://contents/assets/environment/kaykit_cave/halloween/bone_C.gltf"),
]
const COUNT := 13
const SHAKE := 0.07
const BONE := Color(0.5, 0.46, 0.38)

signal scattered

var _seconds := 3.0
var _age := 0.0
var _heap := Node3D.new()

static var _bone: StandardMaterial3D


## Call before it is added to the tree.
func setup(seconds: float, cuts: int, p_for_ally: bool) -> void:
	_seconds = seconds
	cuts_left = cuts
	for_ally = p_for_ally
	radius = 0.8


func _ready() -> void:
	super()
	add_child(_heap)
	if _bone == null:
		_bone = StandardMaterial3D.new()
		_bone.albedo_color = BONE
		_bone.roughness = 0.9
	for i in COUNT:
		var bone := BONES[i % BONES.size()].instantiate() as Node3D
		var turn := TAU * i / COUNT + randf_range(-0.3, 0.3)
		var out := 0.75 * (1.0 - float(i) / COUNT)
		bone.position = Vector3(cos(turn * 3.0) * out, 0.1 + 0.5 * float(i) / COUNT, sin(turn * 3.0) * out)
		bone.rotation = Vector3(randf_range(-0.5, 0.5), randf() * TAU, randf_range(-0.5, 0.5))
		bone.scale = Vector3.ONE * randf_range(1.3, 1.9)
		for mesh: MeshInstance3D in bone.find_children("*", "MeshInstance3D", true, false):
			mesh.material_override = _bone
		_heap.add_child(bone)
	for i in 5:
		var spike := MeshInstance3D.new()
		spike.mesh = Fx.spike_mesh()
		spike.material_override = Fx.ice_material(0.8)
		spike.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var turn := TAU * i / 5.0
		spike.position = Vector3(cos(turn), 0.0, sin(turn)) * 0.7
		spike.scale = Vector3(0.25, randf_range(0.4, 0.8), 0.25)
		_heap.add_child(spike)


func _physics_process(delta: float) -> void:
	_age += delta * TimeManager.arena_scale_for(self)
	var share := clampf(_age / _seconds, 0.0, 1.0)
	_heap.position = Vector3(sin(_age * 53.0), 0.0, cos(_age * 61.0)) * SHAKE * share * share


func _on_cut() -> void:
	_heap.scale = Vector3(1.15, 0.7, 1.15)
	Fx.shards(get_parent(), global_position + Vector3.UP * 0.3, 7, 1.4, 0.2, 0.4)
	EventBus.sfx_requested.emit(&"guard_break", global_position, -1)


func _on_broken() -> void:
	Fx.shards(get_parent(), global_position + Vector3.UP * 0.4, 16, 2.2, 0.3, 0.55)
	Fx.cloud(get_parent(), global_position + Vector3.UP * 0.2, 0.8, 10, 0.8, Fx.PALE)
	EventBus.sfx_requested.emit(&"ward_break", global_position, -1)
	scattered.emit()
	queue_free()
