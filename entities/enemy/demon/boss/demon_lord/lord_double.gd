class_name LordDouble
extends DemonProp
## A false Demon Lord: it strikes like the true one, weaker, and falls to a single hit. Its rim gives it away, and so do
## its eyes, which are out.

const BladeGlow := preload("res://entities/enemy/demon/boss/abyss_duelist/blade_glow.gd")
const FX_LOOK := preload("res://art/vfx/demon/looks/lord_shadow.tres")
const EYE := preload("res://art/materials/demon_eye.tres")
const DEAD_EYE := preload("res://art/materials/demon_lord_plate.tres")
const FLESH := preload("res://art/materials/demon_lord_hide.tres")
const FALSE_FLESH := preload("res://art/materials/demon_lord_double.tres")

var layer: DemonLord
## Game seconds until its next blow.
var wait := 1.0

var _wind := 0.0
var _blow := 0.0
var _area: DemonArea
var _glow: BladeGlow


func _ready() -> void:
	super()
	broken.connect(_drop_mark)
	broken.connect(vanish)
	_dress_as_shade()


## Eyes that are out, and flesh the ground shows through.
func _dress_as_shade() -> void:
	for mesh: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		if mesh.mesh == null:
			continue
		for i in mesh.mesh.get_surface_count():
			if mesh.mesh.surface_get_material(i) == EYE:
				mesh.set_surface_override_material(i, DEAD_EYE)
			elif mesh.get_active_material(i) in [FLESH, DemonLordModel.CAPE]:
				mesh.set_surface_override_material(i, FALSE_FLESH)


func _exit_tree() -> void:
	_drop_mark()


## How far its blow is wound up, 0 when none is.
func wind_share() -> float:
	return clampf(1.0 - _wind / maxf(layer.own().double_blow.windup, 0.01), 0.01, 1.0) if _area != null else 0.0


## How much of its last blow is left, 1 to 0.
func thrown_share() -> float:
	return _blow


func _tick_prop(delta: float) -> void:
	_blow = move_toward(_blow, 0.0, delta * 3.0)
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
		_glow.run(LordFx.HILT, LordFx.POINT, m.windup, FX_LOOK, 0.6)


func _land() -> void:
	var m := layer.own().double_blow
	layer.strike_of(m.power).land_in(get_tree(), _area)
	AbyssBlade.thrust(get_parent(), _area.origin + _area.way * 1.5 + Vector3.UP * 0.4, _area.way, _area.reach - 1.5, m.width * 0.5, FX_LOOK, 0.5) \
			.linger(0.3).with_embers(10, 8.0).wavering(0.06)
	AbyssScar.line(get_parent(), _area.origin + _area.way, _area.way, _area.reach - 1.0, FX_LOOK, m.width * 0.5).with_dust(5)
	layer.sound(&"double_cut", global_position)
	_area = null
	_blow = 1.0
	wait = m.cooldown


## It goes to violet smoke, struck down or not.
func vanish() -> void:
	var heart := global_position + Vector3.UP * 3.0
	AbyssSparks.throw(get_parent(), AbyssSparks.Kind.SMOKE, heart, Vector3.UP, 12, FX_LOOK, 3.0, 80.0, 1.5)
	AbyssSparks.throw(get_parent(), AbyssSparks.Kind.CHIP, heart, Vector3.UP, 14, FX_LOOK, 6.0, 80.0, 1.2)


func _drop_mark() -> void:
	if _area == null:
		return
	_area.unmark()
	if is_instance_valid(_glow):
		_glow.stop()
	_area = null
