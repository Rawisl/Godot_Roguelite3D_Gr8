extends Node3D
## The shell round a warded unit. It bursts when the ward takes a hit, when the unit dies and when
## the unit is taken off the field.

const Fx := preload("res://levels/cave/enemies/cave_fx.gd")
const SHELL_MATERIAL := preload("res://art/materials/enemy_ward_shell.tres")
const BURST_MATERIAL := preload("res://art/materials/enemy_ward_burst.tres")
const META := &"ward_bubble"

@export var radius := 1.1
@export var centre_height := 1.0

var _unit: Enemy
var _gone := false


## Puts a bubble on unit unless it wears one already.
static func put_on(unit: Enemy) -> void:
	if unit.has_meta(META):
		return
	var bubble: Node3D = (load("res://entities/enemy/skills/ward_bubble.gd") as GDScript).new()
	unit.set_meta(META, bubble)
	unit.add_child(bubble)


func _ready() -> void:
	# Kept out of the body's hit flash and ice.
	add_to_group(HitReactionManager.NO_FLASH_GROUP)
	add_to_group(&"enemy_skill_object")
	_unit = get_parent() as Enemy
	position.y = centre_height
	var sphere := SphereMesh.new()
	sphere.radius = radius
	sphere.height = radius * 2.0
	sphere.radial_segments = 10
	sphere.rings = 5
	var shell := MeshInstance3D.new()
	shell.mesh = sphere
	shell.material_override = SHELL_MATERIAL
	shell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(shell)
	_unit.ward_changed.connect(_on_ward_changed)
	_unit.state_changed.connect(_on_state_changed)


func _on_ward_changed(on: bool) -> void:
	if not on:
		EventBus.sfx_requested.emit(&"ward_break", global_position, -1)
		_burst()


func _on_state_changed(new_state: Enums.EnemyState, _old_state: Enums.EnemyState) -> void:
	if new_state == Enums.EnemyState.DEAD:
		_burst()


func _exit_tree() -> void:
	_burst()


func _burst() -> void:
	if _gone:
		return
	_gone = true
	_unit.remove_meta(META)
	_unit.ward_changed.disconnect(_on_ward_changed)
	_unit.state_changed.disconnect(_on_state_changed)
	visible = false
	# Deferred: the unit may be on its way out of the tree right now.
	_flash_at.call_deferred(_unit.get_parent().get_instance_id(), global_position)
	queue_free()


static func _flash_at(holder_id: int, at: Vector3) -> void:
	var holder := instance_from_id(holder_id) as Node
	if holder == null or not holder.is_inside_tree() or holder.is_queued_for_deletion():
		return
	Fx.flash(holder, at, BURST_MATERIAL.albedo_color, 2.2)
