class_name ShadowShroud
extends MeshInstance3D
## Shadow clinging to the commander: two broken bands of light wound round the whole body while its skills are locked, or low
## round its feet while a hand or dark ground holds it, with scraps turning at its feet. Goes along with it, springs apart with
## its time. Only a picture. Runs on arena time.

const LOOK := preload("res://art/materials/shadow_dragon_shroud.tres")
const FADE_TIME := 0.2
const SCRAPS := 8

## Radians a second its bands turn.
@export var spin_speed: float = 3.0

## Tells that the skills are free again before the time is up, null for a shroud that only goes by its time.
var lock: SkillRunner

var _who: Node3D
var _left := 0.0
var _age := 0.0
var _height := 1.0
var _radius := 1.0
var _scraps: UmbraScraps


## Call it once it is in the tree.
func wrap(who: Node3D, seconds: float, radius: float, height: float, look: DemonFxLook) -> void:
	CoopMode.repeat(self, &"wrap", [who, seconds, radius, height, look])
	_who = who
	_left = seconds
	_height = height
	_radius = radius
	var tube := CylinderMesh.new()
	tube.top_radius = radius * 0.8
	tube.bottom_radius = radius
	tube.height = height
	tube.radial_segments = 24
	tube.rings = 1
	tube.cap_top = false
	tube.cap_bottom = false
	mesh = tube
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	material_override = LOOK
	look.paint(self)
	ShaderParams.set_param(self, &"height", height)
	# Low round the feet there is room for one turn only.
	if height < 1.0:
		ShaderParams.set_param(self, &"turns", 0.6)
	_scraps = UmbraScraps.orbit(get_parent(), who, radius * 1.15, 0.4, 60.0, SCRAPS, 0.17, 2.2)
	_show()


## Holds on for at least so many seconds more.
func keep(seconds: float) -> void:
	CoopMode.repeat(self, &"keep", [seconds])
	_left = maxf(_left, seconds)


func _process(delta: float) -> void:
	delta *= TimeManager.arena_scale_for(self)
	_left -= delta
	_age += delta
	if lock != null and lock.lock_left() <= 0.0:
		_left = minf(_left, FADE_TIME)
	if _left <= 0.0 or not is_instance_valid(_who) or _who.get(&"is_dead") == true:
		_burst()
		queue_free()
		return
	_show()


func _exit_tree() -> void:
	if is_instance_valid(_scraps):
		_scraps.stop()


## The bands break into pieces that drop to the ground.
func _burst() -> void:
	var spots: Array[Vector3] = []
	for i in SCRAPS:
		var out := Vector3.FORWARD.rotated(Vector3.UP, TAU * i / SCRAPS) * _radius
		spots.append(global_position + out + Vector3.UP * randf_range(-0.4, 0.4) * _height)
	UmbraScraps.scatter(get_parent(), spots, 1.6, 0.4, 0.2, 0.45)


func _show() -> void:
	global_position = _who.global_position + Vector3.UP * (_height * 0.5 + 0.05)
	ShaderParams.set_param(self, &"spin", _age * spin_speed)
	ShaderParams.set_param(self, &"fade", clampf(minf(_age, _left) / FADE_TIME, 0.0, 1.0))
