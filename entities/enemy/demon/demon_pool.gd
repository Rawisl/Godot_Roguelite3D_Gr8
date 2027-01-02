class_name DemonPool
extends MeshInstance3D
## Ground a blow leaves burning or fouled: it hurts whoever stands in it on every beat, and may slow the
## commander. It has the shape of the area it is given: a circle, a cone or a strip. It stays its time whether the demon that laid it lives or not, and shows in the dark.

const SHRINK_TIME := 0.4
const SCENE := "res://entities/enemy/demon/demon_pool.tscn"

var _strike: DemonStrike
var _area: DemonArea
var _left := 0.0
var _beat := 0.0
var _clock := 0.0
var _slows := false


## A new pool, not in the tree yet. Loaded when it is needed: its script knows the demons, and a preload in theirs lost
## the script of the pool when this file happened to load first.
static func create() -> DemonPool:
	return (load(SCENE) as PackedScene).instantiate() as DemonPool


func lay(area: DemonArea, seconds: float, interval: float, slows: bool, strike: DemonStrike, look: Material) -> void:
	# Told from here: a call from show_ground, a function of this file, would count as drawn by the players themselves.
	CoopMode.repeat(self, &"show_ground", [area, seconds, look])
	show_ground(area, seconds, look)
	_strike = strike
	_strike.is_dot = true
	_beat = maxf(interval, 0.1)
	_slows = slows


## Only the picture of it: without a strike it hurts nobody.
func show_ground(area: DemonArea, seconds: float, look: Material) -> void:
	global_position = Vector3(area.origin.x, 0.05, area.origin.z)
	material_override = look
	_area = area
	if area.shape == DemonArea.Shape.CONE:
		rotation.y = atan2(area.way.x, area.way.z)
		ShaderParams.set_param(self, &"half_arc", deg_to_rad(area.arc_deg) * 0.5)
	elif area.shape == DemonArea.Shape.LINE:
		rotation.y = atan2(area.way.x, area.way.z)
		global_position += area.way * area.reach * 0.5
		ShaderParams.set_param(self, &"strip", area.reach / maxf(area.width, 0.01))
	_left = seconds
	_resize()


func _physics_process(delta: float) -> void:
	if _area == null:
		return
	delta *= TimeManager.arena_scale_for(self)
	_left -= delta
	if _left <= 0.0:
		queue_free()
		return
	_resize()
	_clock += delta
	if _strike == null or _clock < _beat:
		return
	_clock -= _beat
	for target in _strike.land_in(get_tree(), _area):
		# Only the commander: nothing here puts an effect on a tower.
		if _slows and target.is_in_group(&"commander"):
			target.call(&"apply_slow_status")


func _resize() -> void:
	# Ground whose picture goes out by itself does not draw in.
	ShaderParams.set_param(self, &"seconds_left", _left)
	var share := 1.0 if _fades_by_itself() else clampf(_left / SHRINK_TIME, 0.05, 1.0)
	if _area.shape == DemonArea.Shape.LINE:
		scale = Vector3(_area.width * share, 1.0, _area.reach)
		return
	var size := _area.reach * 2.0 * share
	scale = Vector3(size, 1.0, size)


func _fades_by_itself() -> bool:
	return ShaderParams.get_param(self, &"seconds_left") != null
