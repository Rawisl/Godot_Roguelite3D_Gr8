class_name SkillRing
extends Node3D
## A cut that goes round the commander, or part of the way, of a skill used with a sword that has an element: the
## sword's own cut (SwordCut) laid along the turn, and its bits thrown off the edge. The skill says each frame how far
## the turn has come (turn), so the band keeps time with the clip. It goes out on its own once the turn is over.

## Radians between two of the places the way of the turn is made of.
const STEP := 0.16

## The way of a turn by its angle, shared by every cut that turns as far.
static var _paths: Dictionary[float, Dictionary] = {}

## Share of the edge's speed the bits off it keep.
var bit_push := 0.1

var _cut: SwordCut
var _bits: GPUParticles3D
var _span := TAU
var _last_edge := Vector3.INF
var _ended := false
## Seconds since the last bit left the edge.
var _quiet := 0.0
var _clock := randf() * 50.0


## A ring of sword's look between two distances from the middle, for a turn of span radians: counter-clockwise seen
## from above, clockwise below 0. It turns height metres over the ground.
static func of(sword: SwordFx, inner: float, outer: float, span: float, height: float) -> SkillRing:
	var ring := SkillRing.new()
	ring.name = "SkillRing"
	ring._span = span
	ring.bit_push = sword.bit_push
	ring._cut = sword.new_cut()
	ring._cut.guard_at = inner
	ring._cut.edge_at = outer
	ring._cut.longest_step = INF
	ring._cut.life = sword.ring_life
	ring._cut.floor_below = height
	ring.add_child(ring._cut)
	ring._bits = sword.new_bits()
	ring.add_child(ring._bits)
	return ring


static func _path(span: float) -> Dictionary:
	if not _paths.has(span):
		var count := maxi(ceili(absf(span) / STEP), 2) + 1
		var hands := PackedVector3Array()
		var tips := PackedVector3Array()
		hands.resize(count)
		for i in count:
			tips.append(Vector3.RIGHT.rotated(Vector3.UP, span * i / (count - 1)))
		_paths[span] = {"t0": 0.0, "t1": (count - 1) / SwordCut.SAMPLE_RATE, "base": hands, "tip": tips}
	return _paths[span]


## The turn has come share of the way (0..1); middle is where its centre is, its +X where the turn began.
func turn(share: float, middle: Transform3D) -> void:
	if _ended:
		return
	var path := _path(_span)
	if _last_edge == Vector3.INF:
		_cut.begin(path, middle)
	_cut.advance(clampf(share, 0.0, 1.0) * float(path.t1), middle)
	_throw_bits()
	if not _cut.is_cutting():
		end()


## Breaks the turn off where it is.
func end() -> void:
	_ended = true
	_cut.end()
	_bits.emitting = false


func _throw_bits() -> void:
	var edge := _cut.edge_now()
	var delta := get_process_delta_time()
	if _last_edge != Vector3.INF and delta > 0.0 and not edge.is_equal_approx(_last_edge):
		SwordFxPart._set_motion(_bits, &"from_point", _last_edge)
		SwordFxPart._set_motion(_bits, &"to_point", edge)
		SwordFxPart._set_motion(_bits, &"push", (edge - _last_edge) / delta * bit_push)
		_bits.emitting = ParticleBudget.has_room(get_tree(), 0, true)
	_last_edge = edge


func _process(delta: float) -> void:
	_clock += delta
	ShaderParams.set_param(_bits, &"clock", _clock)
	_quiet = 0.0 if _bits.emitting else _quiet + delta


## Nothing of it is left on screen.
func is_done() -> bool:
	return _ended and _cut.is_free() and _quiet >= _bits.lifetime


func active_particles() -> int:
	return roundi(_bits.amount * _bits.amount_ratio) if _bits.emitting else 0


## For tests.
func cut() -> SwordCut:
	return _cut
