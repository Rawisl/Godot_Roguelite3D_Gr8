class_name LordLinks
extends MultiMeshInstance3D
## A chain drawn between two points, link by link: either still, or thrown out of a hand and drawn back in.

## Game seconds it takes to its far end.
const OUT_TIME := 0.08
## Share of its time a chain that caught nobody stays stuck in the ground.
const STUCK_SHARE := 0.4

@export var link_mesh: Mesh
@export var link_length: float = 0.42

var _left := -1.0
var _seconds := 1.0
## Set while it is thrown.
var _hand: Node3D
var _hand_lift := Vector3.ZERO
var _goal := Vector3.ZERO
var _caught: Node3D


func _init() -> void:
	top_level = true


func span(from: Vector3, to: Vector3) -> void:
	var way := to - from
	var count := maxi(1, ceili(way.length() / link_length))
	if multimesh == null:
		multimesh = MultiMesh.new()
		multimesh.transform_format = MultiMesh.TRANSFORM_3D
		multimesh.mesh = link_mesh
	if multimesh.instance_count != count:
		multimesh.instance_count = count
	var along := way.normalized() if way.length_squared() > 0.0001 else Vector3.FORWARD
	var side := along.cross(Vector3.UP if absf(along.y) < 0.95 else Vector3.RIGHT).normalized()
	var flat := Basis(side, along.cross(side), along)
	for i in count:
		# Every other link is turned on its edge.
		var turn := flat * Basis(Vector3.BACK, PI * 0.5 * (i % 2))
		multimesh.set_instance_transform(i, Transform3D(turn, from + way * (i + 0.5) / count))
	global_transform = Transform3D.IDENTITY


## Shoots out of hand, lift over it, to goal. It holds on to caught and follows it in; with nobody caught it sticks in the
## ground and is drawn back empty. Gone after seconds.
func throw_at(hand: Node3D, lift: Vector3, goal: Vector3, caught: Node3D, seconds: float) -> void:
	_hand = hand
	_hand_lift = lift
	_goal = goal
	_caught = caught
	_seconds = maxf(seconds, 0.01)
	stay(_seconds)
	_draw_throw()


func _draw_throw() -> void:
	var from := _hand.global_position + _hand_lift
	var share := 1.0 - _left / _seconds
	var out := clampf(share * _seconds / OUT_TIME, 0.1, 1.0)
	var to := _goal
	if is_instance_valid(_caught):
		to = _caught.global_position + Vector3.UP
	else:
		out *= 1.0 - clampf((share - STUCK_SHARE) / (1.0 - STUCK_SHARE), 0.0, 0.95)
	span(from, from.lerp(to, out))


## Gone after so many game seconds.
func stay(seconds: float) -> void:
	_left = seconds


func _physics_process(delta: float) -> void:
	if _left < 0.0:
		return
	_left -= delta * TimeManager.arena_scale_for(self)
	if _left <= 0.0:
		queue_free()
	elif is_instance_valid(_hand):
		_draw_throw()
