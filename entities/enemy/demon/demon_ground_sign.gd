extends MeshInstance3D
## A flat picture over the ground of a blow, a raising or a drain: veins, cracks, rings drawn inward, a breath. The
## material says which, this one feeds it its shape and its time. It may follow a unit, and lets go early once what it
## stands for is over. Only a picture. Runs on arena time.
## Its shaders read what they need of: reach, half_arc, box_width, share, age, fade, seed and the colours of the look.

const LIFT := 0.09
const FADE_TIME := 0.2

var _seconds := 1.0
var _age := 0.0
## Counts up from the moment it lets go, below 0 before.
var _fading := -1.0
var _followed: Node3D
var _follow_lift := 0.0
var _reason := Callable()


func lay(area: DemonArea, material: Material, look: DemonFxLook, seconds: float) -> void:
	name = "GroundSign"
	CoopMode.tell(["sign", area.pack(), material.resource_path, look.pack(), seconds])
	_seconds = maxf(seconds, 0.05)
	mesh = _plane_over(area)
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	material_override = material
	global_position = Vector3(area.origin.x, LIFT, area.origin.z)
	rotation.y = atan2(area.way.x, area.way.z)
	look.paint(self)
	ShaderParams.set_param(self, &"reach", area.reach)
	ShaderParams.set_param(self, &"half_arc", deg_to_rad(area.arc_deg) * 0.5)
	ShaderParams.set_param(self, &"box_width", area.width)
	ShaderParams.set_param(self, &"seed", randf() * 50.0)
	_show()


## Stays on a unit, that many metres over its feet, until the unit is gone.
func follow(node: Node3D, lift: float = LIFT) -> void:
	_followed = node
	_follow_lift = lift
	_keep_up()


## Lets go as soon as the check turns false, or the one it asks is gone.
func hold_while(check: Callable) -> void:
	_reason = check


static func _plane_over(area: DemonArea) -> PlaneMesh:
	var plane := PlaneMesh.new()
	if area.shape == DemonArea.Shape.LINE:
		plane.size = Vector2(area.width, area.reach)
		plane.center_offset = Vector3(0.0, 0.0, area.reach * 0.5)
		return plane
	plane.size = Vector2.ONE * area.reach * 2.0
	return plane


func _process(delta: float) -> void:
	delta *= TimeManager.arena_scale_for(self)
	_age += delta
	if _fading >= 0.0:
		_fading += delta
		if _fading >= FADE_TIME:
			queue_free()
			return
	elif _age >= _seconds or _is_over():
		_fading = 0.0
	_keep_up()
	_show()


func _is_over() -> bool:
	if _reason.is_null():
		return false
	return not _reason.is_valid() or not _reason.call()


func _keep_up() -> void:
	if is_instance_valid(_followed) and _followed.is_inside_tree():
		global_position = _followed.global_position + Vector3.UP * _follow_lift


func _show() -> void:
	ShaderParams.set_param(self, &"share", minf(_age / _seconds, 1.0))
	ShaderParams.set_param(self, &"age", _age)
	ShaderParams.set_param(self, &"fade", 1.0 - clampf(_fading / FADE_TIME, 0.0, 1.0))
