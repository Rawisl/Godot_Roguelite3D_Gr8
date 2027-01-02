class_name BloodSlash
extends BloodPicture
## The cut of a scythe of blood: a crescent with a body, pale along its edge and black and clotted at its back, drawn
## along the stroke. Drops are dragged off its back as it runs, splinters fly on along the stroke, and what is left
## breaks up into drops.

const LOOK := preload("res://art/materials/blood_slash.tres")
const BREAK_TIME := 0.34
const DROPS := 16
const CLOTS := 9

var _swing := 0.16
var _arc := 0.0
var _reach := 1.0
var _way := Vector3.BACK
var _side := 1.0
var _look: DemonFxLook
var _thrown := false


## Round middle, height included; way is its centre line. It runs from the left of way to the right, back with an arc
## below 0. tilt leans it over along way, in degrees.
static func cut(parent: Node, middle: Vector3, way: Vector3, reach: float, arc_deg: float, look: DemonFxLook, swing: float = 0.16,
		band: float = 1.7, tilt: float = 0.0) -> BloodSlash:
	CoopMode.echo(&"blood_slash", &"cut", [parent, middle, way, reach, arc_deg, look, swing, band, tilt])
	var slash := BloodSlash.new()
	slash.name = "BloodSlash"
	slash._swing = maxf(swing, 0.02)
	slash._arc = deg_to_rad(absf(arc_deg))
	slash._reach = reach
	slash._way = way
	slash._side = signf(arc_deg)
	slash._look = look
	slash.seconds = slash._swing + BREAK_TIME
	slash.mesh = AbyssShapes.crescent(reach, absf(arc_deg), band, 0.55, 0.55, 0.0)
	slash.material_override = LOOK
	slash.begin(parent, middle, look)
	slash.rotation = Vector3(deg_to_rad(tilt), atan2(way.x, way.z), 0.0)
	slash.put(&"side", slash._side)
	return slash


func show_at(_share: float) -> void:
	put(&"drawn", minf(age / _swing, 1.0))
	var broken := clampf((age - _swing) / BREAK_TIME, 0.0, 1.0)
	put(&"broken", broken)
	# It is still carried on a little by the stroke.
	position.y -= broken * 0.004
	if not _thrown and age >= _swing * 0.5:
		_thrown = true
		_throw()


func _throw() -> void:
	var points := PackedVector3Array()
	var along := PackedVector3Array()
	for i in 12:
		var angle := _arc * (i / 11.0 - 0.5) * _side
		var out := _way.rotated(Vector3.UP, -angle)
		points.append(global_position + out * _reach * randf_range(0.72, 0.98))
		along.append((out.cross(Vector3.UP) * _side + out * 0.5 + Vector3.UP * 0.35).normalized())
	BloodSpray.throw_from(get_parent(), BloodSpray.Kind.DROP, points, along, DROPS, _look, 7.5, 14.0)
	BloodSpray.throw_from(get_parent(), BloodSpray.Kind.CLOT, points, along, CLOTS, _look, 9.0, 10.0)
