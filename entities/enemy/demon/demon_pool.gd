class_name DemonPool
extends MeshInstance3D
## Ground a blow leaves burning or fouled: it hurts whoever stands in it on every beat, and may slow the
## commander. It is a circle, or the cone its blow covered. It stays its time whether the demon that laid it lives or not, and shows in the dark.

const SHRINK_TIME := 0.4

var _strike: DemonStrike
var _area: DemonArea
var _left := 0.0
var _beat := 0.0
var _clock := 0.0
var _slows := false


func lay(area: DemonArea, numbers: DemonData, strike: DemonStrike, look: Material) -> void:
	global_position = Vector3(area.origin.x, 0.05, area.origin.z)
	material_override = look
	_strike = strike
	_strike.is_dot = true
	_area = area
	if area.shape == DemonArea.Shape.CONE:
		rotation.y = atan2(area.way.x, area.way.z)
		ShaderParams.set_param(self, &"half_arc", deg_to_rad(area.arc_deg) * 0.5)
	_left = numbers.pool_seconds
	_beat = maxf(numbers.pool_interval, 0.1)
	_slows = numbers.pool_slows
	_resize()


func _physics_process(delta: float) -> void:
	if _strike == null:
		return
	delta *= TimeManager.arena_scale_for(self)
	_left -= delta
	if _left <= 0.0:
		queue_free()
		return
	_resize()
	_clock += delta
	if _clock < _beat:
		return
	_clock -= _beat
	for target in _strike.land_in(get_tree(), _area):
		# Only the commander: nothing here puts an effect on a tower.
		if _slows and target.is_in_group(&"commander"):
			target.call(&"apply_slow_status")


func _resize() -> void:
	var size := _area.reach * 2.0 * clampf(_left / SHRINK_TIME, 0.05, 1.0)
	scale = Vector3(size, 1.0, size)
