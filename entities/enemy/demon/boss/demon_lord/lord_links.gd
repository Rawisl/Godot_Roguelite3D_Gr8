class_name LordLinks
extends MultiMeshInstance3D
## A chain drawn between two points, link by link: either still, or thrown out of a hand and drawn back in, or let go and
## drawn back up. A glint runs down it. Thrown, its head drags smoke and embers after it.

## Game seconds it takes to its far end.
const OUT_TIME := 0.08
## Share of its time a chain that caught nobody stays stuck in the ground.
const STUCK_SHARE := 0.4
## Metres from the grip of what it bears to the middle of its head.
const HEAD_BACK := 2.2

@export var link_mesh: Mesh
@export var link_length: float = 0.42

var _left := -1.0
var _seconds := 1.0
## Set while it is thrown.
var _hand: Node3D
var _hand_lift := Vector3.ZERO
var _goal := Vector3.ZERO
var _caught: Node3D
var _clock := 0.0
var _runs := 1.0
## Turned round its own length, and shaken from side to side, in metres.
var _twist := 0.0
var _shake := 0.0
var _anchor := Vector3.ZERO
var _end := Vector3.ZERO
var _lets_go := false
var _wake: Array[AbyssSparks] = []
## What hangs on its far end.
var _head: Node3D


func _init() -> void:
	top_level = true
	material_override = preload("res://art/materials/demon_lord_links.tres")
	extra_cull_margin = 2.0


func span(from: Vector3, to: Vector3) -> void:
	_anchor = from
	_end = to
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
		var share := (i + 0.5) / count
		# Every other link is turned on its edge.
		var turn := flat * Basis(Vector3.BACK, PI * 0.5 * (i % 2) + _twist * share)
		# Held at both ends, it swings most in the middle.
		var swing := side * sin(_clock * 31.0 + i * 0.9) * _shake * sin(PI * share)
		multimesh.set_instance_transform(i, Transform3D(turn, from + way * share + swing))
	global_transform = Transform3D.IDENTITY


func colour(look: DemonFxLook) -> LordLinks:
	look.paint(self)
	return self


## How it hangs: turns round itself over its length, and metres it shakes by.
func strained(turns: float, shake: float) -> LordLinks:
	_twist = turns * TAU
	_shake = shake
	return self


## Shoots out of hand, lift over it, to goal. It holds on to caught and follows it in; with nobody caught it sticks in the
## ground and is drawn back empty. Gone after seconds.
func throw_at(hand: Node3D, lift: Vector3, goal: Vector3, caught: Node3D, seconds: float) -> void:
	_hand = hand
	_hand_lift = lift
	_goal = goal
	_caught = caught
	_seconds = maxf(seconds, 0.01)
	_runs = -1.0 if caught != null else 1.0
	_shake = 0.05 if caught != null else 0.16
	stay(_seconds)
	_draw_throw()


## Something heavy flies at its far end, and comes back with it. In the tree already.
func bearing(head: Node3D) -> LordLinks:
	_head = head
	add_child(head)
	head.top_level = true
	return self


## Smoke and embers behind its head as it flies.
func dragging(look: DemonFxLook) -> LordLinks:
	for kind: AbyssSparks.Kind in [AbyssSparks.Kind.SMOKE, AbyssSparks.Kind.EMBER]:
		var trail := AbyssSparks.stream(self, kind, 10 if kind == AbyssSparks.Kind.SMOKE else 14, look)
		trail.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		trail.emission_sphere_radius = 0.25
		trail.initial_velocity_max = 1.5
		trail.flow(true)
		_wake.append(trail)
	return self


## It has let go: its far end is drawn up to where it hangs from, in so many seconds.
func let_go(seconds: float) -> void:
	_lets_go = true
	_goal = _end
	_runs = -1.0
	_shake = 0.3
	_seconds = maxf(seconds, 0.05)
	stay(_seconds)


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
	if _head != null:
		var way := (_end - from).normalized()
		_head.global_transform = Transform3D(Basis.looking_at(-way, Vector3.UP), _end - way * HEAD_BACK)
	for trail in _wake:
		trail.global_position = _end
		trail.flow(share < 0.5 or is_instance_valid(_caught))


## Gone after so many game seconds.
func stay(seconds: float) -> void:
	_left = seconds


func _physics_process(delta: float) -> void:
	delta *= TimeManager.arena_scale_for(self)
	_clock += delta
	ShaderParams.set_param(self, &"clock", _clock)
	ShaderParams.set_param(self, &"runs", _runs)
	if _left < 0.0:
		return
	_left -= delta
	if _left <= 0.0:
		queue_free()
	elif _lets_go:
		var share := 1.0 - _left / _seconds
		span(_anchor, _anchor.lerp(_goal, 1.0 - share * share))
	elif is_instance_valid(_hand):
		_draw_throw()
