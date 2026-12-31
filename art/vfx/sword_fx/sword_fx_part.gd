class_name SwordFxPart
extends Node3D
## One piece of an element's sword effects. It counts game time for its shaders (so the effect holds on Pause
## and follows the game speed), thins its particles on phones and on the lower particle limits, and reports
## them to the shared budget.

## Particle limit from which every particle shows; a lower limit shows its share, at least least_share.
const FULL_LIMIT := 3000.0

## Share of the particles a phone shows.
@export_range(0.0, 1.0) var phone_share := 0.55
@export_range(0.0, 1.0) var least_share := 0.35

## Seconds of game time since this piece was made.
var clock := 0.0
var _meshes: Array[GeometryInstance3D] = []
var _emitters: Array[GPUParticles3D] = []
## How far off its place a jolt holds it.
var _shifted := Vector3.ZERO


func _ready() -> void:
	add_to_group(ParticleBudget.GROUP)
	add_to_group(HitReactionManager.NO_FLASH_GROUP)
	# Each sword starts at a moment of its own, so two of them never look alike.
	clock = randf() * 50.0
	for node in find_children("*", "GeometryInstance3D", true, false):
		if node.owner != self and node.owner != owner:
			continue
		_meshes.append(node as GeometryInstance3D)
		if node is GPUParticles3D:
			_emitters.append(node as GPUParticles3D)
	_thin_out()


func _process(delta: float) -> void:
	clock += delta
	for mesh in _meshes:
		if mesh.visible:
			ShaderParams.set_param(mesh, &"clock", clock)


## Draws it by metres off the place it was put, for a jolt; Vector3.ZERO puts it back.
func shift(by: Vector3) -> void:
	if by != _shifted:
		global_position += by - _shifted
		_shifted = by


## Takes the particle amounts for this device and the particle limit; before each effect, since the limit
## may change in the settings.
func _thin_out() -> void:
	var share := clampf(ParticleBudget.limit / FULL_LIMIT, least_share, 1.0)
	if PhoneInput.enabled:
		share *= phone_share
	for emitter in _emitters:
		emitter.amount_ratio = share


## Starts a one-shot emitter over, unless the particle budget is full.
func _burst(emitter: GPUParticles3D) -> void:
	_thin_out()
	if ParticleBudget.has_room(get_tree(), roundi(emitter.amount * emitter.amount_ratio), true):
		emitter.restart()


func active_particles() -> int:
	var total := 0
	for emitter in _emitters:
		if emitter.emitting and emitter.is_visible_in_tree():
			total += roundi(emitter.amount * emitter.amount_ratio)
	return total


## A piece that is drawn several times over, each with a transform of its own, in one draw call.
static func many(mesh: Mesh) -> MultiMesh:
	var all := MultiMesh.new()
	all.transform_format = MultiMesh.TRANSFORM_3D
	all.mesh = mesh
	return all


## Shares the bits of an emitter out between ways that fan out from its own place evenly, in radians.
static func fan_out(emitter: GPUParticles3D, turns: PackedFloat32Array) -> void:
	_set_motion(emitter, &"arms", turns.size())
	_set_motion(emitter, &"arm_turn", turns[1] - turns[0] if turns.size() > 1 else 0.0)


static func _set_motion(emitter: GPUParticles3D, param: StringName, value: Variant) -> void:
	(emitter.process_material as ShaderMaterial).set_shader_parameter(param, value)
