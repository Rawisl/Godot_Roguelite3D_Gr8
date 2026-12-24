extends Node3D
## A cape or a robe hanging from a bone: it trails behind a boss that walks and stirs when it stands.

## Lean per metre a second of walking, and the most it leans.
const TRAIL := 0.09
const MOST := 0.42
const STIR := 0.045

var rest := Transform3D()
## How freely it swings: 1 for a cape, less for a robe round the legs.
var give := 1.0
var skeleton: Skeleton3D
var _was := Vector3.INF
var _lean := 0.0
var _time := 0.0


func _ready() -> void:
	transform = rest


func _process(delta: float) -> void:
	if not is_visible_in_tree() or delta <= 0.0:
		_was = Vector3.INF
		return
	var hold := (get_parent() as Node3D).global_transform
	# A bone at no size, as in the first frame of the clip a boss comes out of the ground with.
	if is_zero_approx(hold.basis.determinant()):
		_was = Vector3.INF
		return
	_time += delta
	var frame := skeleton.global_basis.orthonormalized()
	var at := skeleton.global_position
	var walk := 0.0 if _was == Vector3.INF else (at - _was).dot(frame.z) / delta
	_was = at
	# A boss put down somewhere else did not walk there.
	if absf(walk) > 20.0:
		walk = 0.0
	var aim := clampf(walk * TRAIL, -0.04, MOST) + sin(_time * 1.6) * STIR
	_lean = lerpf(_lean, aim * give, 1.0 - exp(-5.0 * delta))
	var hung := hold * rest
	hung.basis = Basis(frame.x, _lean) * Basis(frame.z, sin(_time * 1.1) * STIR * 0.5 * give) * hung.basis
	global_transform = hung
