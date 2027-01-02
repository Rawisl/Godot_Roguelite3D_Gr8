class_name TownGate
extends Node3D
## The gateway of the Fortress. The node stands in the arch, on the line the doors close, its +X out
## to the arena: a commander past that line is inside the quarter.
##
## The Fortress body stays whole, so enemies and their attacks meet the same wall as ever. It reaches
## a few metres out from the wall that is seen, so the commander ignores it: what stops it is the
## level's own city wall, which leaves the gateway open, and the unseen barrier across the gateway
## while TownState.is_gate_open() says no. What is seen is the timber doors: they stand open, wave or
## not, and shut behind a commander that went out until TownState.reopen_left has run out.

## Collision layer only the commander reads ("town_gate").
const LAYER := 1 << 8
const ENEMY_LAYER := 1 << 2
const BARRIER_HEIGHT := 4.3
const BARRIER_THICKNESS := 0.3
## Just past the line: a commander stopped from the arena side never gets across it.
const BARRIER_DEPTH := 0.2
## How far from the line a commander still counts as in the gateway.
const REACH := 2.0
## Kept between a commander set back and the barrier.
const BARRIER_GAP := 0.01
## Game seconds the doors take to swing.
const SWING_SECONDS := 0.45
## How near the line a commander inside brings the doors open while they are shut to the arena.
const OPEN_REACH := 4.5

## Half the width of the gateway.
@export var half_width: float = 1.82

var _commander: CharacterBody3D
var _barrier_shape: CollisionShape3D
## 0 shut, 1 open.
var _swing := 0.0
var _was_inside := false
var _leaving := false


func _ready() -> void:
	_build_barrier()


## x: metres past the line toward the quarter (negative: arena side). y: metres off the middle.
func offset_of(point: Vector3) -> Vector2:
	var local := to_local(point)
	return Vector2(-local.x, local.z)


func is_barred() -> bool:
	return not _barrier_shape.disabled


## 0 while the doors are shut, 1 once they stand open.
func opening() -> float:
	return _swing


## Puts a commander the barrier closed on back on its own side: the arena, or the quarter for one
## that was inside. Run after the commander has moved.
func keep_to_side(commander: CharacterBody3D, inside: bool) -> void:
	var offset := offset_of(commander.global_position)
	if absf(offset.y) > half_width or absf(offset.x) > REACH:
		return
	var clearance := BARRIER_THICKNESS * 0.5 + _body_radius(commander) + BARRIER_GAP
	var limit := BARRIER_DEPTH + clearance if inside else BARRIER_DEPTH - clearance
	if (inside and offset.x >= limit) or (not inside and offset.x <= limit):
		return
	var local := to_local(commander.global_position)
	local.x = -limit
	commander.global_position = to_global(local)


func _physics_process(delta: float) -> void:
	if not is_instance_valid(_commander):
		_adopt_commander()
		return
	_update_barrier()
	var town: TownState = _commander.get(&"town_state")
	_update_enemy_collision(town.in_town)
	_swing_doors(town, delta)


func _update_barrier() -> void:
	if not is_instance_valid(_commander):
		return
	var town: TownState = _commander.get(&"town_state")
	_barrier_shape.disabled = town.is_gate_open()


func _swing_doors(town: TownState, delta: float) -> void:
	# The doors belong to the fortress model, which the damage effects drive as well.
	var damage := get_tree().get_first_node_in_group(&"fortress_damage_fx")
	var doors := damage.get(&"gate") as GateDoors if damage != null else null
	if doors == null:
		return
	var wanted := town.is_gate_open() and (town.is_open_to_arena()
			or offset_of(_commander.global_position).length() <= OPEN_REACH) or _is_ally_at_the_gate()
	var next := move_toward(_swing, 1.0 if wanted else 0.0, delta / SWING_SECONDS)
	# Exactly, or the last sliver of a swing is skipped and the doors never quite shut.
	if next == _swing:
		return
	_swing = next
	doors.open = smoothstep(0.0, 1.0, _swing)
	doors.apply()


## True when another player's commander is seen in the gateway (co-op): the doors stand open for them too. The barrier
## is this commander's alone and does not move for it.
func _is_ally_at_the_gate() -> bool:
	return get_tree().get_nodes_in_group(SkillActor.SHOWN).any(func(ally: Node) -> bool:
		var body := ally as Node3D
		return body != null and body.is_visible_in_tree() and offset_of(body.global_position).length() <= OPEN_REACH)


func _update_enemy_collision(inside: bool) -> void:
	if inside != _was_inside:
		_was_inside = inside
		_leaving = not inside
		if inside:
			_commander.collision_mask &= ~ENEMY_LAYER
	if _leaving and _is_past_crowd():
		_leaving = false
	if not inside and not _leaving:
		_commander.collision_mask |= ENEMY_LAYER


## True once a commander that walked out is beyond the line enemies stand on to hit the Fortress
## (or far off it) and no enemy is inside its body.
func _is_past_crowd() -> bool:
	var fortress := get_tree().get_first_node_in_group(&"fortress") as Node3D
	var radius := _body_radius(_commander)
	var offset := offset_of(_commander.global_position)
	# Called by name: naming the Fortress class here closes a cycle of script dependencies.
	var slot: Vector3 = fortress.call(&"get_melee_slot_position", self)
	var melee_line := maxf(0.0, -offset_of(slot).x)
	# Their line, then an enemy's radius and its own.
	var clear := melee_line + radius * 2.0
	if -offset.x < clear and offset.length() < clear * 2.0:
		return false
	for node in get_tree().get_nodes_in_group(&"enemy"):
		var enemy := node as CharacterBody3D
		if enemy == null or enemy.collision_layer & ENEMY_LAYER == 0:
			continue
		var apart := enemy.global_position - _commander.global_position
		if Vector2(apart.x, apart.z).length() < radius + _body_radius(enemy):
			return false
	return true


static func _body_radius(body: Node3D) -> float:
	var node := body.get_node_or_null(^"CollisionShape3D") as CollisionShape3D
	if node == null or not node.shape is CapsuleShape3D:
		return 0.0
	return (node.shape as CapsuleShape3D).radius * node.global_basis.get_scale().x


## Takes the Fortress body out of the commander's way and the barrier into it.
func _adopt_commander() -> void:
	var commander := get_tree().get_first_node_in_group(&"commander") as CharacterBody3D
	var fortress := get_tree().get_first_node_in_group(&"fortress") as CollisionObject3D
	if commander == null or fortress == null or commander.get(&"town_state") == null:
		return
	commander.add_collision_exception_with(fortress)
	commander.collision_mask |= LAYER
	_commander = commander
	# The barrier moves the moment the commander goes in or out, ahead of its next step.
	EventBus.town_state_changed.connect(_update_barrier.unbind(1))


func _build_barrier() -> void:
	var body := StaticBody3D.new()
	body.collision_layer = LAYER
	body.collision_mask = 0
	body.position = Vector3(-BARRIER_DEPTH, BARRIER_HEIGHT * 0.5, 0.0)
	var box := BoxShape3D.new()
	box.size = Vector3(BARRIER_THICKNESS, BARRIER_HEIGHT, half_width * 2.0)
	_barrier_shape = CollisionShape3D.new()
	_barrier_shape.shape = box
	body.add_child(_barrier_shape)
	add_child(body)
	# Down until the commander is there to be asked.
	_barrier_shape.disabled = true
