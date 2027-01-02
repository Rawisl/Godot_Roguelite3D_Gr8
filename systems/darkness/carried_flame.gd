class_name CarriedFlame
extends Node3D
## The flame of the black spots the commander carries: it floats behind the shoulder, trails after the commander and
## grows with every spot. Only a picture; SoulLamps says how many there are.

## Metres from the commander: to the left of the way the model faces, behind it, and above its feet.
@export var side: float = 0.7
@export var behind: float = 0.35
@export var height: float = 1.35
## Size of the flame with one spot and with all the commander can carry.
@export var least: float = 0.4
@export var most: float = 1.15
## How much bigger it flares for a moment when a spot is picked up.
@export var flare: float = 0.3
## How fast it catches up with the commander, and how fast its size follows the count.
@export var follow: float = 9.0
@export var grow: float = 6.0
@export var look: DemonFxLook

var _wanted := 0.0
var _size := 0.0
var _flared := 0.0
var _count := 0
var _motes: AbyssSparks

@onready var _flame: MeshInstance3D = %Flame


func _ready() -> void:
	_motes = AbyssSparks.stream(self, AbyssSparks.Kind.MOTE, 8, look)
	_motes.position.y = 0.25
	_motes.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	_motes.emission_sphere_radius = 0.18


func size() -> float:
	return _wanted


func show_count(count: int, most_carried: int) -> void:
	if count > _count and GameState.get_setting(&"reduced_motion", false) != true:
		_flared = flare
	_count = count
	var share := float(count - 1) / maxf(most_carried - 1, 1.0)
	_wanted = lerpf(least, most, clampf(share, 0.0, 1.0)) if count > 0 else 0.0


## Called every frame with the living commander, or null when there is none to follow.
func trail(hero: Node3D, delta: float) -> void:
	var shown := hero != null and hero.is_visible_in_tree()
	if not shown:
		visible = false
		_motes.flow(false)
		return
	var goal := place_by(hero)
	# It does not fly across the map to a commander that was put somewhere else.
	if not visible or global_position.distance_to(goal) > 6.0:
		global_position = goal
	global_position = global_position.lerp(goal, 1.0 - exp(-follow * delta))
	_size = lerpf(_size, _wanted, 1.0 - exp(-grow * delta))
	_flared = move_toward(_flared, 0.0, delta)
	visible = _size > 0.03
	_motes.flow(_count > 0)
	_flame.scale = Vector3.ONE * maxf(_size * (1.0 + _flared), 0.01)


## Where it floats for that commander.
func place_by(hero: Node3D) -> Vector3:
	var facing: Vector3 = hero.call(&"model_facing") if hero.has_method(&"model_facing") else Vector3.FORWARD
	return hero.global_position - facing.cross(Vector3.UP).normalized() * side - facing * behind + Vector3.UP * height
