class_name SoulOrb
extends Node3D
## A soul ball dropped by the Soul Harvest card where an enemy fell: a small bright core in a thin halo. It floats
## and bobs for `life` game seconds, flies to the commander on a curve once it comes within `pull_radius` (faster
## the nearer it gets, rising to the chest, with a short glowing trail), and is taken within `pickup_radius`:
## `collected` is then sent and the ball is gone. In its last FADE_TIME seconds it blinks faster and dims.

signal collected

const FADE_TIME := 1.0
const FLOAT_HEIGHT := 0.7
const CHEST_HEIGHT := 1.1
const BOB_HEIGHT := 0.12
const BOB_SPEED := 4.0
const PULL_SPEED := 7.0
## The pull is this many times faster right at the commander than at the edge of pull_radius.
const PULL_BOOST := 2.5
## Metres the flight bows sideways at most.
const CURVE := 0.6
## Seconds between two trail lights while it flies in.
const TRAIL_GAP := 0.05
## Size of the halo against the core.
const HALO_SCALE := 2.6

var caster: Node3D
var life := 6.0
var pickup_radius := 1.6
var pull_radius := 3.5
## Called with the ball's position for each trail light while it flies in; empty for none.
var trail: Callable

var _age := 0.0
var _core: MeshInstance3D
var _halo: MeshInstance3D
var _ground := Vector3.ZERO
var _lift := 0.0
var _side := 1.0
var _trail_wait := 0.0


## Drops a ball at point, beside the caster: a core of mesh in core_material and a halo of the same mesh in
## halo_material. Null when the caster is gone.
static func drop(p_caster: Node3D, point: Vector3, mesh: Mesh, core_material: Material, halo_material: Material) -> SoulOrb:
	if p_caster == null or not is_instance_valid(p_caster) or not p_caster.is_inside_tree() or p_caster.get_parent() == null:
		return null
	var orb := SoulOrb.new()
	orb.caster = p_caster
	orb._core = orb._look(mesh, core_material, 1.0)
	orb._halo = orb._look(mesh, halo_material, HALO_SCALE)
	orb._side = 1.0 if randf() < 0.5 else -1.0
	p_caster.get_parent().add_child(orb)
	orb._ground = Vector3(point.x, p_caster.global_position.y, point.z)
	orb.global_position = orb._ground + Vector3.UP * FLOAT_HEIGHT
	return orb


func _look(mesh: Mesh, material: Material, size: float) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.scale = Vector3.ONE * size
	add_child(node)
	return node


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
	var height := FLOAT_HEIGHT + sin(_age * BOB_SPEED) * BOB_HEIGHT
	var bow := Vector3.ZERO
	if gap <= pull_radius:
		var near := 1.0 - clampf((gap - pickup_radius) / maxf(pull_radius - pickup_radius, 0.001), 0.0, 1.0)
		var step := minf(PULL_SPEED * (1.0 + (PULL_BOOST - 1.0) * near) * delta, gap)
		_ground += to / gap * step
		_lift = minf(_lift + delta * 3.0, 1.0)
		var across := Vector3(-to.z, 0.0, to.x) / gap
		bow = across * _side * CURVE * sin(near * PI)
		_trail_wait -= delta
		if _trail_wait <= 0.0 and trail.is_valid():
			_trail_wait = TRAIL_GAP
			trail.call(global_position)
	height = lerpf(height, CHEST_HEIGHT, _lift)
	global_position = _ground + bow + Vector3.UP * height
	var left := life - _age
	var dim := 0.0
	if left < FADE_TIME:
		var blink := 0.5 + 0.5 * signf(sin(_age * lerpf(12.0, 40.0, 1.0 - left / FADE_TIME)))
		dim = clampf(1.0 - left / FADE_TIME, 0.0, 1.0) * 0.6 + blink * 0.4
	if _core != null:
		_core.transparency = dim
	if _halo != null:
		_halo.transparency = minf(1.0, 0.3 + dim)
