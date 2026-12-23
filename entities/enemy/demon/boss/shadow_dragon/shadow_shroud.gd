extends MeshInstance3D
## Shadow clinging to the commander: round the whole body while its skills are locked, or low round its feet while a hand
## holds it. Goes along with it and is gone with its time. Only a picture. Runs on arena time.

const LOOK := preload("res://art/materials/shadow_dragon_shroud.tres")
const FADE_TIME := 0.2

## Radians a second its bands turn.
@export var spin_speed: float = 3.0

## Tells that the skills are free again before the time is up, null for a shroud that only goes by its time.
var lock: SkillRunner

var _who: Node3D
var _left := 0.0
var _age := 0.0
var _height := 1.0


## Call it once it is in the tree.
func wrap(who: Node3D, seconds: float, radius: float, height: float, look: DemonFxLook) -> void:
	_who = who
	_left = seconds
	_height = height
	var tube := CylinderMesh.new()
	tube.top_radius = radius * 0.8
	tube.bottom_radius = radius
	tube.height = height
	tube.radial_segments = 20
	tube.rings = 1
	tube.cap_top = false
	tube.cap_bottom = false
	mesh = tube
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	material_override = LOOK
	look.paint(self)
	ShaderParams.set_param(self, &"height", height)
	_show()


func _process(delta: float) -> void:
	delta *= TimeManager.arena_scale_for(self)
	_left -= delta
	_age += delta
	if lock != null and lock.lock_left() <= 0.0:
		_left = minf(_left, FADE_TIME)
	if _left <= 0.0 or not is_instance_valid(_who) or _who.get(&"is_dead") == true:
		queue_free()
		return
	_show()


func _show() -> void:
	global_position = _who.global_position + Vector3.UP * (_height * 0.5 + 0.05)
	ShaderParams.set_param(self, &"spin", _age * spin_speed)
	ShaderParams.set_param(self, &"fade", clampf(minf(_age, _left) / FADE_TIME, 0.0, 1.0))
