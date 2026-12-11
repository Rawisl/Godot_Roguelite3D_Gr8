class_name BattleCryZone
extends Node3D
## The red Battle Cry circle on the ground round the commander's feet. It grows from start_scale of
## its radius to the full radius in grow_time, stays until zone_time seconds after the cast, then
## fades out over fade_time and frees itself. While it stays, every regular unit inside the circle as
## drawn is taunted onto the commander for taunt_time seconds; after that the unit targets by the
## usual 70/30 rule again. Bosses are not checked. A unit already taunted is left alone, so its timer
## runs from the moment the circle caught it.
## The circle lives on its own once cast: a dodge that cuts the cast does not take it away. Only
## end() (death, or the commander dropping every action) stops it early.

const RING_MATERIAL := preload("res://art/materials/battle_cry_ring.tres")

## Share of the radius the circle starts at.
@export var start_scale := 0.2
## Seconds the circle takes to grow to its full radius.
@export var grow_time := 0.3
## Seconds the circle takes to fade out after zone_time.
@export var fade_time := 0.35
## Height above the commander's feet, so the ground does not hide it.
@export var ring_lift := 0.05
## Room outside the radius for the glow, in metres.
@export var ring_margin := 1.0

var radius := 6.0
var zone_time := 2.0
var taunt_time := 10.0
## Seconds since the cast.
var elapsed := 0.0

var _commander: Node3D
var _ring: MeshInstance3D
var _ended := false


## Starts the circle round commander. Call it before or after the node enters the tree.
func setup(commander: Node3D, zone_radius: float, time: float, taunt: float) -> void:
	_commander = commander
	# A child of the commander: the hit flash would draw the whole plane in flat white.
	add_to_group(HitReactionManager.NO_FLASH_GROUP)
	radius = maxf(zone_radius, 0.01)
	zone_time = maxf(time, 0.0)
	taunt_time = taunt
	top_level = true
	_ring = MeshInstance3D.new()
	_ring.name = "Ring"
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * 2.0 * (radius + ring_margin)
	_ring.mesh = plane
	_ring.material_override = RING_MATERIAL
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_ring)
	ShaderParams.set_param(_ring, &"radius", current_radius())
	ShaderParams.set_param(_ring, &"fade", 1.0)


func _physics_process(delta: float) -> void:
	tick(delta)


## One step of the circle: follows the commander, taunts who is inside, grows and fades.
func tick(delta: float) -> void:
	elapsed += delta
	if not is_instance_valid(_commander) or bool(_commander.get(&"is_dead")):
		end()
	if is_inside_tree() and is_instance_valid(_commander) and _commander.is_inside_tree():
		global_position = _commander.global_position + Vector3.UP * ring_lift
	if is_taunting():
		taunt_inside()
	ShaderParams.set_param(_ring, &"radius", current_radius())
	ShaderParams.set_param(_ring, &"fade", current_fade())
	if is_done():
		queue_free()


## Radius of the circle as drawn now, in metres.
func current_radius() -> float:
	var k := clampf(elapsed / maxf(grow_time, 0.001), 0.0, 1.0)
	return radius * lerpf(start_scale, 1.0, 1.0 - pow(1.0 - k, 2.0))


## 1 while the circle stays, down to 0 over fade_time after it.
func current_fade() -> float:
	var end_at := _end_time()
	if elapsed <= end_at:
		return 1.0
	return clampf(1.0 - (elapsed - end_at) / maxf(fade_time, 0.001), 0.0, 1.0)


## True while units walking into the circle are taunted.
func is_taunting() -> bool:
	return not _ended and elapsed <= zone_time


func is_done() -> bool:
	return elapsed >= _end_time() + fade_time


## Stops the taunt now; the circle fades out from here.
func end() -> void:
	if _ended:
		return
	_ended = true
	zone_time = minf(zone_time, elapsed)


## Taunts every regular unit inside the circle as drawn that is not taunted yet.
func taunt_inside() -> void:
	if not is_instance_valid(_commander):
		return
	var r := current_radius()
	var radius_sq := r * r
	for node in get_tree().get_nodes_in_group(&"enemy"):
		var enemy := node as Node3D
		if enemy == null or not is_instance_valid(enemy) or enemy.is_queued_for_deletion():
			continue
		if enemy.is_in_group(&"boss") or bool(enemy.get(&"taunted_by_player")):
			continue
		var diff := enemy.global_position - _commander.global_position
		diff.y = 0.0
		if diff.length_squared() <= radius_sq and enemy.has_method(&"apply_commander_taunt"):
			enemy.call(&"apply_commander_taunt", _commander, taunt_time)


func _end_time() -> float:
	return zone_time
