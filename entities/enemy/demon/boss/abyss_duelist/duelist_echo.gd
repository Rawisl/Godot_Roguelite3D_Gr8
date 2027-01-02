class_name DuelistEcho
extends Node3D
## A faint copy of the Abyss Duelist that stands where it made a cut, winds up and makes it again on the same ground.

## Loaded as it is needed: the model's script knows the boss, which knows its echoes.
const MODEL_PATH := "res://entities/enemy/demon/boss/models/abyss_duelist_model.tscn"
const LOOK := preload("res://art/materials/abyss_duelist_echo.tres")
## Colours of its cut, colder than those of the true one.
const FX_LOOK := preload("res://art/vfx/demon/looks/void.tres")
## Game seconds it still stands after its cut.
const FADE := 0.35
const STRENGTH := 0.55
## Seconds it takes to take shape, and to fly apart after its cut.
const FORM_TIME := 0.4
const BREAK_TIME := 0.16

var _model: AbyssDuelistModel
var _strike: DemonStrike
var _area: DemonArea
var _delay := 1.0
var _age := 0.0
var _struck := false
var _bodies: Array[MeshInstance3D] = []


func repeat(maker: DemonBoss, area: DemonArea, m: DemonBossMove, delay: float) -> void:
	CoopMode.repeat(self, &"repeat", [maker, area, m, delay])
	rotation.y = maker.rotation.y
	_area = area
	_strike = maker.strike_of(m.power)
	_strike.push = m.push
	_delay = maxf(delay, 0.01)
	_model = (load(MODEL_PATH) as PackedScene).instantiate() as AbyssDuelistModel
	# As big as its maker, by the holder both models stand in.
	scale = (maker.get_node(^"Model") as Node3D).scale
	add_child(_model)
	for mesh: MeshInstance3D in _model.find_children("*", "MeshInstance3D", true, false):
		mesh.material_override = LOOK
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_bodies.append(mesh)
	_model.show_second_sword(maker.stage >= 2)
	_model.copy_pose(m.pose, 0.0, 0.0)
	if not CoopMode.is_client():
		_area.mark(_delay)
	_thin_to(0.0)
	# Motes run together into its shape.
	AbyssSparks.gather(get_parent(), global_position + Vector3.UP * 2.2, 3.2, FORM_TIME, 26, FX_LOOK)


func _physics_process(delta: float) -> void:
	if _strike == null:
		return
	_age += delta * TimeManager.arena_scale_for(self)
	if _struck:
		_model.copy_pose(_model.held_pose, 0.0, 1.0 - (_age - _delay) / FADE)
		_thin_to(1.0 - (_age - _delay) / BREAK_TIME)
		if _age >= _delay + FADE:
			queue_free()
		return
	_model.copy_pose(_model.held_pose, _age / _delay, 0.0)
	_thin_to(_age / FORM_TIME)
	if _age < _delay:
		return
	_struck = true
	_strike.land_in(get_tree(), _area)
	_show_cut()
	if not CoopMode.is_client():
		EventBus.sfx_requested.emit(&"enemy_siege", global_position, -1)


func _show_cut() -> void:
	AbyssBlade.sweep(get_parent(), _area.origin + Vector3.UP * AbyssDuelist.SWEEP_HEIGHT, _area.way, _area.reach * 0.92, _area.arc_deg, FX_LOOK,
			_area.reach * 0.3, 0.45, 8.0).linger(0.32).wavering(0.09).with_embers(18)
	AbyssScar.arc(get_parent(), _area.origin, _area.way, _area.reach * 0.88, _area.arc_deg * 0.95, FX_LOOK, 0.6 + STRENGTH).with_dust(5, 5).smoulder(0.7)
	# Its body goes the way of the cut, in pieces.
	var points := PackedVector3Array()
	var ways := PackedVector3Array()
	for body in _bodies:
		if body.is_visible_in_tree():
			points.append(body.global_transform * body.get_aabb().get_center())
			ways.append((_area.way + Vector3.UP * 0.4).normalized())
	AbyssSparks.throw_from(get_parent(), AbyssSparks.Kind.CHIP, points, ways, 30, FX_LOOK, 8.0, 35.0)


func _thin_to(share: float) -> void:
	for body in _bodies:
		ShaderParams.set_param(body, &"fade", clampf(share, 0.0, 1.0))


## Taken away before its cut, it takes its warning along.
func _exit_tree() -> void:
	if _strike != null and not _struck and not CoopMode.is_client():
		_area.unmark()
