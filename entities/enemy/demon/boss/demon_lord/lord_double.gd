class_name LordDouble
extends DemonProp
## A false Demon Lord: it strikes like the true one, weaker, and falls to a single hit. Its rim gives it away, and so do
## its eyes, which are out.

const BladeGlow := preload("res://entities/enemy/demon/boss/abyss_duelist/blade_glow.gd")
const FX_LOOK := preload("res://art/vfx/demon/looks/shadow.tres")
const EYE := preload("res://art/materials/demon_eye.tres")
const DEAD_EYE := preload("res://art/materials/demon_lord_plate.tres")

var layer: DemonLord
## Game seconds until its next blow.
var wait := 1.0

var _wind := 0.0
var _area: DemonArea
var _glow: BladeGlow


func _ready() -> void:
	super()
	broken.connect(_drop_mark)
	_put_out_eyes()


func _put_out_eyes() -> void:
	for mesh: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		if mesh.mesh == null:
			continue
		for i in mesh.mesh.get_surface_count():
			if mesh.mesh.surface_get_material(i) == EYE:
				mesh.set_surface_override_material(i, DEAD_EYE)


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
	var blade := find_child("Weapon", true, false) as Node3D
	if blade != null:
		_glow = BladeGlow.new()
		blade.add_child(_glow)
		_glow.run(DemonLord.HILT, DemonLord.POINT, m.windup, FX_LOOK, 0.6)


func _land() -> void:
	var m := layer.own().double_blow
	layer.strike_of(m.power).land_in(get_tree(), _area)
	layer.burst(_area)
	DemonSweep.cut(get_parent(), _area.origin + Vector3.UP * 0.12, _area.way, _area.reach, m.width * 0.6, FX_LOOK)
	_area = null
	wait = m.cooldown


func _drop_mark() -> void:
	if _area == null:
		return
	_area.unmark()
	if is_instance_valid(_glow):
		_glow.stop()
	_area = null
