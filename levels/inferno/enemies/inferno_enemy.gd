## Used by path, like the rest of the map.
extends "res://levels/cave/enemies/cave_enemy.gd"
## Base of the Inferno monsters: the cave's skill machine, with clips timed by the skill and the
## sounds and effects of this map.

const Fx := preload("res://levels/inferno/enemies/inferno_fx.gd")
const Blow := preload("res://levels/inferno/enemies/blow_fx.gd")
## Metres between the thuds of a heavy walker.
const STRIDE := 1.5

## Sound of its own blow, over the swing every unit makes.
@export var attack_sfx: StringName = &""
## Sound as it dies.
@export var death_sfx: StringName = &"inf_die_small"
## Colour of what flies off it as it dies.
@export var death_color := Color(1.0, 0.45, 0.1)
## A heavy one thuds and raises dust as it walks.
@export var heavy := false

var _walked := 0.0


func _ready() -> void:
	super()
	health.died.connect(_on_slain)


func _physics_process(delta: float) -> void:
	super(delta)
	if not heavy or is_dead:
		return
	_walked += Vector2(velocity.x, velocity.z).length() * delta
	if _walked >= STRIDE:
		_walked = 0.0
		sfx(&"inf_step_heavy")
		Fx.dust(holder(), global_position, 0.9, 5)


func _execute_melee_strike() -> void:
	var target: Node3D = current_target
	var struck := target != null and is_instance_valid(target) and _is_target_valid(target)
	var before := _health_left(target) if struck else 0
	super()
	if attack_sfx != &"":
		sfx(attack_sfx)
	if not struck or not is_instance_valid(target):
		return
	var at_hero := _is_hero(target)
	if Blow.swing(self, at_hero) and _health_left(target) < before:
		Blow.impact(self, target if at_hero else null)


## Every skill that lands on the commander sparks on it.
func strike_hero(centre: Vector3, radius: float, damage_mult: float, knockback: float) -> bool:
	var target := hero()
	var landed := super(centre, radius, damage_mult, knockback)
	if landed:
		Blow.impact(self, target)
	return landed


static func _health_left(target: Node) -> int:
	var whole := target.get(&"health") as HealthComponent
	return whole.hp if whole != null else 0


func _on_slain() -> void:
	if is_reviving:
		return
	sfx(death_sfx)
	Fx.embers(holder(), global_position + Vector3.UP * 0.8, 14, 4.0, death_color)


func holder() -> Node:
	return get_parent()


func look() -> Node3D:
	return get_node_or_null(^"Model/Look") as Node3D


func sfx(id: StringName, at := Vector3.INF) -> void:
	EventBus.sfx_requested.emit(id, at if at.is_finite() else global_position, -1)


## Plays clip from its start, to take seconds (0: at its own pace).
func play_timed(clip: StringName, seconds := 0.0) -> void:
	if anim_player == null or not anim_player.has_animation(clip):
		return
	var speed := 1.0
	if seconds > 0.0:
		speed = anim_player.get_animation(clip).length / seconds
	play_anim(clip, speed)
	anim_player.seek(0.0, true)


## A point metres ahead and height up.
func ahead(metres: float, height := 0.0) -> Vector3:
	return global_position + Vector3(sin(rotation.y), 0.0, cos(rotation.y)) * metres + Vector3.UP * height


func hero() -> Node3D:
	return _get_valid_commander()


func fortress() -> Node3D:
	return get_tree().get_first_node_in_group(&"fortress") as Node3D


## How far along way, up to reach, before something that stands is in the way, and what it is.
func clear_run(way: Vector3, reach: float) -> Array:
	var from := global_position + Vector3.UP * 0.7
	var query := PhysicsRayQueryParameters3D.create(from, from + way * reach, collision_mask)
	query.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return [reach, null]
	return [from.distance_to(hit.position), hit.collider]


## Living enemies of this map within radius, not this one.
func others_within(radius: float) -> Array[Enemy]:
	var found: Array[Enemy] = []
	for node in get_tree().get_nodes_in_group(&"enemy"):
		var other := node as Enemy
		if other != null and other != self and not other.is_dead and other.in_hazard_room == in_hazard_room \
				and flat_distance(other.global_position) <= radius:
			found.append(other)
	return found


## Hurts the commander for damage_mult of this unit's blow, wherever it stands. False on a miss.
func hurt_hero(damage_mult: float, knockback := 0.0) -> bool:
	var target := hero()
	if target == null:
		return false
	return strike_hero(target.global_position, 1.0, damage_mult, knockback)
