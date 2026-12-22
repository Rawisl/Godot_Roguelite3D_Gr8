class_name LordDouble
extends DemonProp
## A false Demon Lord: it strikes like the true one, weaker, and falls to a single hit. Its rim gives it away.

var layer: DemonLord
## Game seconds until its next blow.
var wait := 1.0

var _wind := 0.0
var _area: DemonArea


func _ready() -> void:
	super()
	broken.connect(_drop_mark)


func _exit_tree() -> void:
	_drop_mark()


## How far its blow is wound up, 0 when none is.
func wind_share() -> float:
	return clampf(1.0 - _wind / maxf(layer.own().double_blow.windup, 0.01), 0.01, 1.0) if _area != null else 0.0


func _tick_prop(delta: float) -> void:
	if not is_instance_valid(layer) or layer.own().double_blow == null:
		return
	if _area != null:
		_wind -= delta
		if _wind <= 0.0:
			_land()
		return
	wait -= delta
	var who := layer.hero()
	if wait <= 0.0 and who != null:
		_wind_up(who)


func _wind_up(who: Node3D) -> void:
	var m := layer.own().double_blow
	var way := (who.global_position - global_position) * Vector3(1.0, 0.0, 1.0)
	way = way.normalized() if way.length_squared() > 0.01 else _facing()
	rotation.y = atan2(way.x, way.z)
	_area = DemonArea.line(global_position * Vector3(1.0, 0.0, 1.0), way, m.size, m.width)
	_wind = m.windup
	_area.mark(m.windup)


func _land() -> void:
	var m := layer.own().double_blow
	layer.strike_of(m.power).land_in(get_tree(), _area)
	layer.burst(_area)
	_area = null
	wait = m.cooldown


func _drop_mark() -> void:
	if _area == null:
		return
	_area.unmark()
	_area = null
