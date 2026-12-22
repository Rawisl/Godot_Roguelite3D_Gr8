class_name SoulOrb
extends Node3D
## A soul ball dropped by the Soul Harvest card where an enemy fell. It floats for `life` game seconds,
## drifts to the commander once it comes within `pull_radius`, and is taken within `pickup_radius`:
## `collected` is then sent and the ball is gone. It fades in its last FADE_TIME seconds.

signal collected

const FADE_TIME := 1.0
const FLOAT_HEIGHT := 0.7
const BOB_HEIGHT := 0.12
const BOB_SPEED := 4.0
const PULL_SPEED := 9.0

var caster: Node3D
var life := 6.0
var pickup_radius := 1.6
var pull_radius := 3.5

var _age := 0.0
var _look: MeshInstance3D
var _ground := Vector3.ZERO


## Drops a ball at point, beside the caster. Null when the caster is gone.
static func drop(p_caster: Node3D, point: Vector3, mesh: Mesh, material: Material) -> SoulOrb:
	if p_caster == null or not is_instance_valid(p_caster) or not p_caster.is_inside_tree() or p_caster.get_parent() == null:
		return null
	var orb := SoulOrb.new()
	orb.caster = p_caster
	orb._look = MeshInstance3D.new()
	orb._look.mesh = mesh
	orb._look.material_override = material
	orb._look.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	orb.add_child(orb._look)
	p_caster.get_parent().add_child(orb)
	orb._ground = Vector3(point.x, p_caster.global_position.y, point.z)
	orb.global_position = orb._ground + Vector3.UP * FLOAT_HEIGHT
	return orb


func _physics_process(delta: float) -> void:
	tick(delta)


## delta is game time.
func tick(delta: float) -> void:
	if is_queued_for_deletion():
		return
	_age += delta
	if caster == null or not is_instance_valid(caster) or _age >= life:
		queue_free()
		return
	var to := caster.global_position - _ground
	to.y = 0.0
	var gap := to.length()
	if gap <= pickup_radius:
		collected.emit()
		queue_free()
		return
	if gap <= pull_radius:
		_ground += to / gap * minf(PULL_SPEED * delta, gap)
	global_position = _ground + Vector3.UP * (FLOAT_HEIGHT + sin(_age * BOB_SPEED) * BOB_HEIGHT)
	if _look != null:
		_look.transparency = clampf((_age - (life - FADE_TIME)) / FADE_TIME, 0.0, 1.0)
