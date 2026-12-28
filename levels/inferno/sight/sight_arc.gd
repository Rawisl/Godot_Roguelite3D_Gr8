extends Node3D
## The way a stone would fly, drawn while the winch is held (siege_sight.gd): dashes running along the
## whole flight, a ring where it comes down, and a hoop where it is as far off as the target, which is
## what the player leads the target with. The flight is the stone's own (siege_ballistics.gd), so it goes
## where this shows.

const Ballistics := preload("res://levels/inferno/sight/siege_ballistics.gd")

const DASHES := 48
## Seconds of flight shown at the most, for a stone lobbed nearly straight up.
const LONGEST := 4.0
## Dashes' worth of way the line runs forward in a second, so it reads which way the stone goes.
const FLOW := 2.5
## A dash's size for each metre it is from the eye, so it reads the same near and far.
const PER_METRE := 0.006
## Metres across the hoop: about how near a stone has to pass the dragon's parts to strike them.
const HOOP := 1.3
const LANDING := 1.2
const COLOUR := Color(1.0, 0.86, 0.3)
const HOOP_COLOUR := Color(1.0, 0.97, 0.9)

## By colour, kept for the run: freed with the arm, their shader would be compiled again at the next draw.
static var _paints := {}

var _dashes := MultiMesh.new()
var _hoop: MeshInstance3D
var _landing: MeshInstance3D
var _run := 0.0


func _ready() -> void:
	var dash := BoxMesh.new()
	dash.size = Vector3(1.0, 1.0, 3.5)
	dash.material = _paint(COLOUR)
	_dashes.transform_format = MultiMesh.TRANSFORM_3D
	_dashes.mesh = dash
	_dashes.instance_count = DASHES
	var line := MultiMeshInstance3D.new()
	line.multimesh = _dashes
	line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(line)
	_hoop = _torus(HOOP, 0.09, HOOP_COLOUR)
	_landing = _torus(LANDING, 0.14, COLOUR)
	visible = false


## Draws the flight of a stone thrown from `from`, seen from eye. range_off is the target's distance over
## the ground; no hoop for 0.
func show_flight(from: Vector3, velocity: Vector3, gravity: float, eye: Vector3, range_off: float,
		delta: float) -> void:
	visible = true
	_run = fmod(_run + delta * FLOW, 1.0)
	# When it meets the ground.
	var down := (velocity.y + sqrt(velocity.y * velocity.y + 2.0 * gravity * maxf(from.y, 0.0))) / gravity
	var shown := minf(down, LONGEST)
	for i in DASHES:
		var t := shown * (i + _run) / DASHES
		var at := Ballistics.point(from, velocity, gravity, t)
		var way := (velocity + Vector3.DOWN * gravity * t).normalized()
		var size := at.distance_to(eye) * PER_METRE
		_dashes.set_instance_transform(i, Transform3D(Basis.looking_at(way, _up_for(way)).scaled(Vector3.ONE * size), at))
	_landing.visible = down <= LONGEST
	if _landing.visible:
		_landing.position = Ballistics.point(from, velocity, gravity, down) * Vector3(1, 0, 1) + Vector3.UP * 0.1
	var ground := Vector2(velocity.x, velocity.z).length()
	var there := range_off / ground if ground > 0.1 else INF
	_hoop.visible = range_off > 0.0 and there < shown
	if _hoop.visible:
		var way := (velocity + Vector3.DOWN * gravity * there).normalized()
		# A torus lies about its Y: that is turned to the way the stone is going.
		_hoop.transform = Transform3D(Basis(Quaternion(Vector3.UP, way)), Ballistics.point(from, velocity, gravity, there))


static func _up_for(way: Vector3) -> Vector3:
	return Vector3.UP if absf(way.y) < 0.99 else Vector3.RIGHT


func _torus(radius: float, thick: float, colour: Color) -> MeshInstance3D:
	var mesh := TorusMesh.new()
	mesh.inner_radius = radius - thick
	mesh.outer_radius = radius + thick
	mesh.rings = 32
	mesh.ring_segments = 6
	mesh.material = _paint(colour)
	var ring := MeshInstance3D.new()
	ring.mesh = mesh
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ring)
	return ring


static func _paint(colour: Color) -> StandardMaterial3D:
	if _paints.has(colour):
		return _paints[colour]
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.albedo_color = colour
	paint.disable_fog = true
	_paints[colour] = paint
	return paint
