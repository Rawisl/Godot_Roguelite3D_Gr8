class_name PassiveProps
extends Node3D
## The things a passive card keeps in the world, so one look tells which card is held and how far it is. Each kind has a class of its own
## (PassivePart) that moves and draws it; none is nailed to the commander: they hang on springs, sail, swim or stick in enemies. This
## node tells them where the commander is, how fast it goes and which way it looks, and keeps the thin rings on the floor at a
## card's reach. PassiveCardFx makes one. Time is game time.

## Inner edge of a reach ring as a share of its radius: only a band is drawn, never the whole disc.
const RING_INNER := 0.78
## Faster than this the commander does not take its things along: a dash leaves them behind for a moment.
const CARRIED := 9.0
## Radians a second the way it looks follows the model, so what hangs behind it goes round and does not jump across.
const TURN_RATE := 9.0

var caster: Node3D
## Game seconds, where the commander stands, its speed over the floor and the way it looks, for the parts.
var clock := 0.0
var at := Vector3.ZERO
var velocity := Vector3.ZERO
var facing := Vector3.FORWARD
var shards := PassiveShards.new()
var souls := PassiveSouls.new()
var blades := PassiveBlades.new()
var orbs := PassiveOrbs.new()
var stuck := PassiveStuckSwords.new()
var stones := PassiveStones.new()
## The part of each card.
var _parts: Dictionary[StringName, PassivePart] = {&"frost_edge": shards, &"soul_harvest": souls, &"spell_echo": blades,
		&"elemental_resonance": orbs, &"spirit_charge": stuck, &"aftershock": stones}
var _rings: Dictionary[StringName, MeshInstance3D] = {}


func _ready() -> void:
	top_level = true
	for part: PassivePart in _parts.values():
		part.props = self
		add_child(part)
	if is_instance_valid(caster) and caster.is_inside_tree():
		at = caster.global_position
		facing = _looks()


## A mesh of its own, for what cannot be drawn together with others.
func piece(mesh: Mesh, material: Material, parent: Node = self) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Kept out of the body's hit flash and ice.
	node.add_to_group(HitReactionManager.NO_FLASH_GROUP)
	parent.add_child(node)
	return node


## A thin ring on the floor radius metres round the commander, in material.
func floor_ring(card: StringName, radius: float, material: ShaderMaterial) -> void:
	if not _rings.has(card):
		_rings[card] = piece(PassiveShapes.ring(RING_INNER), material.duplicate())
	_rings[card].scale = Vector3(radius, 1.0, radius)


## Takes everything card keeps round the commander away.
func clear(card: StringName) -> void:
	if _parts.has(card):
		_parts[card].clear()
	if _rings.has(card):
		_rings[card].queue_free()
		_rings.erase(card)


## point, moved out so far that it is not within gap metres of the commander's middle over the floor.
func off_the_body(point: Vector3, gap: float) -> Vector3:
	var out := Vector2(point.x - at.x, point.z - at.z)
	if out.length() >= gap:
		return point
	out = out.normalized() * gap if not out.is_zero_approx() else Vector2(-facing.x, -facing.z) * gap
	return Vector3(at.x + out.x, point.y, at.z + out.y)


func _looks() -> Vector3:
	var way: Vector3 = caster.call(&"model_facing") if caster.has_method(&"model_facing") else -caster.global_basis.z
	way.y = 0.0
	return way.normalized() if not way.is_zero_approx() else facing


func _process(delta: float) -> void:
	if caster == null or not is_instance_valid(caster) or delta <= 0.0:
		return
	clock += delta
	var now := caster.global_position
	var went := (now - at) / delta
	went.y = 0.0
	at = now
	velocity = velocity.lerp(went.limit_length(CARRIED), PassivePart.soft(25.0, delta))
	var turns := facing.signed_angle_to(_looks(), Vector3.UP)
	facing = facing.rotated(Vector3.UP, turns * PassivePart.soft(TURN_RATE, delta)).normalized()
	for part: PassivePart in _parts.values():
		part.tick(delta)
	for ring: MeshInstance3D in _rings.values():
		ring.global_position = at + Vector3.UP * 0.06
		(ring.material_override as ShaderMaterial).set_shader_parameter(&"game_time", clock)
