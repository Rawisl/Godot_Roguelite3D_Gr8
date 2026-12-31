class_name PassiveBolt
extends Node3D
## A shot of a passive card: flies from where it was sent along dir, or after a target when it has one,
## and hits each enemy it touches once, up to `hits` enemies, then is gone. Ticks on game time.
## The hit is a copy of `info` per enemy. The commander's death takes it away.

## Height above the ground the shot flies at.
const FLY_HEIGHT := 1.0

## Sent for each enemy the shot hits, after the damage, with the point it hit at.
signal struck(enemy: Node3D, point: Vector3)

var caster: Node3D
var info: DamageInfo
var dir := Vector3.FORWARD
## Followed while it lives; the shot then flies on straight.
var target: Node3D
## It flies past everybody but its target.
var only_target := false
var speed := 18.0
## Game seconds it hangs where it was sent before it flies and can hit.
var delay := 0.0
var distance := 8.0
var radius := 0.6
var hits := 1
## What it looks like, null when something else draws it.
var look: MeshInstance3D

var _flown := 0.0
var _hit: Dictionary = {}


## Sends a shot shaped by mesh and material from point (no look when mesh is null: something else draws it).
## Added beside the caster. Null when the caster is gone.
static func send(p_caster: Node3D, p_info: DamageInfo, point: Vector3, p_dir: Vector3, mesh: Mesh, material: Material) -> PassiveBolt:
	if p_caster == null or not is_instance_valid(p_caster) or not p_caster.is_inside_tree() or p_caster.get_parent() == null:
		return null
	var bolt := PassiveBolt.new()
	bolt.caster = p_caster
	bolt.info = p_info
	var flat := Vector3(p_dir.x, 0.0, p_dir.z)
	bolt.dir = flat.normalized() if not flat.is_zero_approx() else Vector3.FORWARD
	if mesh != null:
		bolt.look = MeshInstance3D.new()
		bolt.look.mesh = mesh
		bolt.look.material_override = material
		bolt.look.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		bolt.add_child(bolt.look)
	p_caster.get_parent().add_child(bolt)
	bolt.global_position = Vector3(point.x, point.y + FLY_HEIGHT, point.z)
	bolt._face()
	return bolt


func _ready() -> void:
	# A shot of another player's card does not go out with this player's fox.
	if not SkillActor.is_shown_only(caster):
		EventBus.commander_died.connect(queue_free)


func _physics_process(delta: float) -> void:
	SkillActor.play(caster, tick.bind(delta))


## delta is game time.
func tick(delta: float) -> void:
	if is_queued_for_deletion():
		return
	if caster == null or not is_instance_valid(caster):
		queue_free()
		return
	if is_instance_valid(target) and target.get("is_dead") != true:
		var to := target.global_position - global_position
		to.y = 0.0
		if not to.is_zero_approx():
			dir = to.normalized()
			_face()
	if delay > 0.0:
		delay -= delta
		return
	var step := minf(speed * delta, distance - _flown)
	global_position += dir * step
	_flown += step
	for enemy in PassiveFx.enemies_round(caster, Vector3(global_position.x, global_position.y - FLY_HEIGHT, global_position.z), radius):
		var key := enemy.get_instance_id()
		if _hit.has(key) or (only_target and enemy != target):
			continue
		_hit[key] = true
		var each := DamageInfo.outgoing(info.raw, info.dealt_mult, info.damage_type, info.source, 0.0, dir).caused_by(info.cause)
		each.is_passive = info.is_passive
		each.is_skill = info.is_skill
		each.guard_break = info.guard_break
		each.skill_id = info.skill_id
		enemy.call(&"take_damage", each)
		struck.emit(enemy, Vector3(enemy.global_position.x, global_position.y, enemy.global_position.z))
		if _hit.size() >= hits:
			queue_free()
			return
	if _flown >= distance:
		queue_free()


## Number of enemies hit so far.
func hit_count() -> int:
	return _hit.size()


func _face() -> void:
	if is_inside_tree() and not dir.is_zero_approx():
		look_at(global_position + dir, Vector3.UP)
