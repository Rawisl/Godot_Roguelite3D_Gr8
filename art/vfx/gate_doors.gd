class_name GateDoors
extends RefCounted
## The two timber leaves of the arena fortress gate: planks knocked askew and leaves ajar as the HP
## goes, a jolt under the ram, and at the end both burst inward, the north one falling flat and the
## south one left leaning on its hinges. Poses are worked out in the fortress model's space.

const DOORS := ^"Gatehouse/RecessedTimberDoors"
## Where the leaves hang, in the model's space.
const LEAF_X := -2.05
const HINGE_Z := 1.73
## Degrees each leaf stands open from each damage stage: north, south.
const AJAR := {3: Vector2(5.0, 10.0)}
## Degrees the planks are turned from each damage stage.
const ASKEW := {
	2: {"NorthLeaf/Plank2": 5.0, "SouthLeaf/Plank3": -6.0},
	3: {"NorthLeaf/Plank2": 11.0, "SouthLeaf/Plank3": -13.0, "NorthLeaf/Plank4": -19.0},
}
## Degrees a ram blow throws both leaves in.
const JOLT_DEGREES := 12.0

var damage := 0
## 0 shut, 1 at the height of a ram blow.
var jolt := 0.0
## 0 hanging, 1 burst and at rest.
var burst := 0.0

var _north: Node3D
var _south: Node3D
## The dark panel behind the leaves, gone once the way is open.
var _backing: Node3D
## Node -> its transform as built.
var _rest: Dictionary = {}
## Transform from the doors' space to the model's.
var _doors_to_model: Transform3D


## Null for a model without the gate.
static func find(model: Node3D) -> GateDoors:
	var doors := model.get_node_or_null(DOORS) as Node3D
	if doors == null or not doors.has_node(^"NorthLeaf") or not doors.has_node(^"SouthLeaf"):
		return null
	var gate := GateDoors.new()
	gate._north = doors.get_node(^"NorthLeaf")
	gate._south = doors.get_node(^"SouthLeaf")
	gate._backing = doors.get_node_or_null(^"ShadowBacking")
	var step: Node = doors
	var xform := Transform3D.IDENTITY
	while step != model:
		xform = (step as Node3D).transform * xform
		step = step.get_parent()
	gate._doors_to_model = xform
	gate._rest[gate._north] = gate._north.transform
	gate._rest[gate._south] = gate._south.transform
	for planks: Dictionary in ASKEW.values():
		for path: String in planks:
			var plank := doors.get_node_or_null(path) as Node3D
			if plank != null:
				gate._rest[plank] = plank.transform
	return gate


func set_damage(stage: int) -> void:
	damage = stage
	apply()


func apply() -> void:
	if not is_instance_valid(_north) or not is_instance_valid(_south):
		return
	var doors := _north.get_parent() as Node3D
	var askew: Dictionary = ASKEW.get(mini(damage, 3), {})
	for node: Node3D in _rest:
		if node == _north or node == _south:
			continue
		var turn: float = askew.get(str(doors.get_path_to(node)), 0.0)
		node.transform = _turned(node, _rest[node], turn)
	var ajar: Vector2 = AJAR.get(mini(damage, 3), Vector2.ZERO)
	_pose(_north, _north_pose(deg_to_rad(ajar.x + JOLT_DEGREES * jolt)))
	_pose(_south, _south_pose(deg_to_rad(ajar.y + JOLT_DEGREES * jolt)))
	if _backing != null:
		_backing.visible = burst <= 0.0


## The north leaf is torn off: it falls inward, flat on the ground, as burst goes to 1.
func _north_pose(open: float) -> Transform3D:
	var hinge := Vector3(LEAF_X, 0.0, -HINGE_Z)
	var shut := _about(hinge, Basis(Vector3.UP, -open))
	if burst <= 0.0:
		return shut
	var foot := Vector3(LEAF_X, 0.0, -HINGE_Z * 0.5)
	var fallen := PI * 0.5 * burst * burst
	# One bounce as it lands.
	if burst > 0.8:
		fallen -= deg_to_rad(7.0) * sin((burst - 0.8) / 0.2 * PI)
	var thrown := Vector3(-1.5 * burst, 0.14 * burst + sin(burst * PI) * 0.7, -0.2 * burst)
	var basis := Basis(Vector3.UP, deg_to_rad(12.0) * burst) * Basis(Vector3.BACK, fallen)
	return Transform3D(Basis.IDENTITY, foot + thrown) * Transform3D(basis, Vector3.ZERO) \
			* Transform3D(Basis.IDENTITY, -foot) * shut


## The south leaf swings in on its hinge past square and hangs leaning into the way.
func _south_pose(open: float) -> Transform3D:
	var hinge := Vector3(LEAF_X, 0.0, HINGE_Z)
	var swing := lerpf(open, deg_to_rad(82.0), ease(burst, 0.4)) + sin(burst * PI) * deg_to_rad(9.0)
	return _about(hinge, Basis(Vector3.RIGHT, deg_to_rad(-9.0) * burst) * Basis(Vector3.UP, swing))


func _about(pivot: Vector3, basis: Basis) -> Transform3D:
	return Transform3D(basis, pivot - basis * pivot)


## Moves a leaf by change, a transform of the model's space.
func _pose(leaf: Node3D, change: Transform3D) -> void:
	var rest: Transform3D = _rest[leaf]
	leaf.transform = _doors_to_model.affine_inverse() * change * _doors_to_model * rest


## A plank turned in its own plane about its middle, and set a little proud of its neighbours.
func _turned(plank: Node3D, rest: Transform3D, degrees: float) -> Transform3D:
	var shape := plank as CSGPolygon3D
	if is_zero_approx(degrees) or shape == null:
		return rest
	var bounds := Rect2(shape.polygon[0], Vector2.ZERO)
	for point in shape.polygon:
		bounds = bounds.expand(point)
	var middle := Vector3(bounds.get_center().x, bounds.get_center().y, -shape.depth * 0.5)
	var turn := _about(middle, Basis(Vector3.BACK, deg_to_rad(degrees)))
	return rest * Transform3D(Basis.IDENTITY, Vector3(0.0, -0.07, 0.05)) * turn
