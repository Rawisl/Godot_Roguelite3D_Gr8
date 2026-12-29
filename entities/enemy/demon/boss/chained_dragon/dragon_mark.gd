extends MeshInstance3D
## A flat sign on the ground for the Chained Dragon: where a stake will come down, whom a chain holds, its own shadow as
## it dives. It opens, lies for its time and closes; it goes along with whoever it follows. Only a picture. Runs on
## arena time.

const OPEN_TIME := 0.18
const HEIGHT := 0.07
## Game seconds before its end it flares up, and those a broken one takes to go.
const FLARE_TIME := 0.25
const BREAK_TIME := 0.35
## A mark that throbs draws in and out once a second, by this share of its size.
const THROB := 0.1

var follows: Node3D:
	set(value):
		follows = value
		_is_led = value != null
var throbs := false

var _radius := 1.0
var _left := 0.0
var _age := 0.0
var _is_led := false
var _cracked := false


## Call it once it is in the tree.
func lay(look: Material, radius: float, seconds: float) -> void:
	CoopMode.repeat(self, &"lay", [look, radius, seconds])
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE
	mesh = plane
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	material_override = look
	_radius = radius
	_left = seconds
	_show()


## It cracks and goes out where it lies.
func crack() -> void:
	CoopMode.repeat(self, &"crack", [])
	_cracked = true
	follows = null
	_left = BREAK_TIME


func _process(delta: float) -> void:
	delta *= TimeManager.arena_scale_for(self)
	_left -= delta
	_age += delta
	if _left <= 0.0 or (_is_led and not is_instance_valid(follows)):
		queue_free()
		return
	_show()


func _show() -> void:
	var at := follows.global_position if _is_led else global_position
	global_position = Vector3(at.x, HEIGHT, at.z)
	ShaderParams.set_param(self, &"flare", 0.0 if _cracked else 1.0 - clampf(_left / FLARE_TIME, 0.0, 1.0))
	ShaderParams.set_param(self, &"broken", 1.0 - _left / BREAK_TIME if _cracked else 0.0)
	# It stays open to the end, but for one that shows a shadow.
	var width := _radius * 2.0 * clampf(_age / OPEN_TIME, 0.05, 1.0)
	if throbs:
		width *= 1.0 + THROB * sin(_age * TAU)
	scale = Vector3(width, 1.0, width)
