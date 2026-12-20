class_name ChestPickup
extends Node3D
## A chest on the arena: it is thrown from where the boss fell on an arc, lands with one small bounce
## and waits under a neon beam. The commander picks it up by walking within pickup_radius; after
## magnet_delay seconds on the ground it flies to the commander by itself. Plain nodes and code, with
## the colours in the chest's data and the beam material.

signal collected(chest_id: StringName)

const BEAM_MATERIAL: ShaderMaterial = preload("res://art/materials/slot_beam.tres")

enum Phase { FLYING, LANDED, ATTRACTED, DONE }

## Metres from the chest within which walking over it picks it up.
@export var pickup_radius := 1.5
## Seconds on the ground before the chest flies to the commander.
@export var magnet_delay := 3.0
## Seconds and height (metres) of the throw, and of the bounce after the landing.
@export var throw_time := 0.75
@export var throw_height := 3.2
@export var bounce_time := 0.28
@export var bounce_height := 0.45
## Metres per second of the flight to the commander: it starts slow and speeds up.
@export var magnet_speed := 7.0
@export var magnet_accel := 22.0
## The beam over the chest: height and width in metres, and its strength.
@export var beam_height := 2.0
@export var beam_radius := 0.32
@export var beam_strength := 0.9
## Where the flight to the commander aims, above the commander's feet.
@export var magnet_aim_height := 0.9
@export var wood_color := Color(0.42, 0.26, 0.12, 1.0)
@export var trim_color := Color(0.85, 0.66, 0.25, 1.0)
## Turn of the chest on the ground, in degrees per second.
@export var spin_speed := 40.0

var chest_id: StringName = &"ash"
var phase := Phase.FLYING

var _from := Vector3.ZERO
var _to := Vector3.ZERO
var _clock := 0.0
var _rest := 0.0
var _speed := 0.0
var _model := Node3D.new()
var _beam := MeshInstance3D.new()


func _ready() -> void:
	add_to_group(&"chest_pickup")
	add_child(_model)
	_build_model()
	_build_beam()


## Throws the chest from one point to another; call it after adding the chest to the tree.
func launch(chest: ChestData, from: Vector3, to: Vector3) -> void:
	chest_id = chest.id
	_from = from + Vector3.UP * 1.0
	_to = to
	global_position = _from
	phase = Phase.FLYING
	_clock = 0.0
	var beam_material := BEAM_MATERIAL.duplicate() as ShaderMaterial
	beam_material.set_shader_parameter(&"beam_color", chest.color)
	beam_material.set_shader_parameter(&"height", beam_height)
	beam_material.set_shader_parameter(&"strength", beam_strength)
	_beam.material_override = beam_material
	_beam.visible = false
	for part in _model.get_children():
		var mesh := part as MeshInstance3D
		if mesh != null and mesh.name == &"Trim":
			(mesh.material_override as StandardMaterial3D).albedo_color = chest.color.lerp(trim_color, 0.35)


func _physics_process(delta: float) -> void:
	match phase:
		Phase.FLYING:
			_step_throw(delta)
		Phase.LANDED:
			_step_landed(delta)
		Phase.ATTRACTED:
			_step_attracted(delta)


## Picks the chest up at once, whatever it is doing. The run end uses it for chests still on the ground.
func collect() -> void:
	if phase == Phase.DONE:
		return
	phase = Phase.DONE
	collected.emit(chest_id)
	queue_free()


func _step_throw(delta: float) -> void:
	_clock += delta
	var t := clampf(_clock / throw_time, 0.0, 1.0)
	var flat := _from.lerp(_to, t)
	flat.y = lerpf(_from.y, _to.y, t) + throw_height * 4.0 * t * (1.0 - t)
	global_position = flat
	_model.rotation.y += deg_to_rad(spin_speed * 4.0) * delta
	if t >= 1.0:
		phase = Phase.LANDED
		_rest = 0.0
		_clock = 0.0
		_beam.visible = true


func _step_landed(delta: float) -> void:
	_rest += delta
	_model.rotation.y += deg_to_rad(spin_speed) * delta
	# One small bounce right after the landing.
	if _clock < bounce_time:
		_clock += delta
		var t := clampf(_clock / bounce_time, 0.0, 1.0)
		global_position.y = _to.y + bounce_height * 4.0 * t * (1.0 - t)
	else:
		global_position.y = _to.y
	var commander := _commander()
	if commander == null:
		return
	var flat := commander.global_position - global_position
	flat.y = 0.0
	if flat.length() <= pickup_radius:
		collect()
	elif _rest >= magnet_delay:
		phase = Phase.ATTRACTED
		_speed = magnet_speed * 0.4


func _step_attracted(delta: float) -> void:
	var commander := _commander()
	if commander == null:
		return
	_speed += magnet_accel * delta
	var aim := commander.global_position + Vector3.UP * magnet_aim_height
	var to_aim := aim - global_position
	var step := _speed * delta
	_model.rotation.y += deg_to_rad(spin_speed * 6.0) * delta
	if to_aim.length() <= maxf(step, 0.5):
		collect()
		return
	global_position += to_aim.normalized() * step


func _commander() -> Node3D:
	var commander := get_tree().get_first_node_in_group(&"commander") as Node3D
	if commander == null or (commander.get(&"is_dead") == true):
		return null
	return commander


func _build_model() -> void:
	var body := MeshInstance3D.new()
	body.name = &"Body"
	var body_mesh := BoxMesh.new()
	body_mesh.size = Vector3(0.9, 0.5, 0.6)
	body.mesh = body_mesh
	body.position.y = 0.25
	body.material_override = _flat_material(wood_color)
	_model.add_child(body)
	var lid := MeshInstance3D.new()
	lid.name = &"Lid"
	var lid_mesh := BoxMesh.new()
	lid_mesh.size = Vector3(0.94, 0.22, 0.64)
	lid.mesh = lid_mesh
	lid.position.y = 0.61
	lid.material_override = _flat_material(wood_color.lightened(0.12))
	_model.add_child(lid)
	var trim := MeshInstance3D.new()
	trim.name = &"Trim"
	var trim_mesh := BoxMesh.new()
	trim_mesh.size = Vector3(0.96, 0.1, 0.66)
	trim.mesh = trim_mesh
	trim.position.y = 0.47
	trim.material_override = _flat_material(trim_color)
	_model.add_child(trim)


func _build_beam() -> void:
	var tube := CylinderMesh.new()
	tube.top_radius = beam_radius
	tube.bottom_radius = beam_radius
	tube.height = beam_height
	tube.radial_segments = 16
	tube.rings = 1
	tube.cap_top = false
	tube.cap_bottom = false
	_beam.mesh = tube
	_beam.position.y = beam_height * 0.5
	_beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_beam.visible = false
	add_child(_beam)


static func _flat_material(colour: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = colour
	material.roughness = 0.8
	return material
