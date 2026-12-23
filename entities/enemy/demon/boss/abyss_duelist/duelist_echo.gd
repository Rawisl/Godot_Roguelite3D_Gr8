class_name DuelistEcho
extends Node3D
## A faint copy of the Abyss Duelist that stands where it made a cut, winds up and makes it again on the same ground.

## Loaded as it is needed: the model's script knows the boss, which knows its echoes.
const MODEL_PATH := "res://entities/enemy/demon/boss/models/abyss_duelist_model.tscn"
const LOOK := preload("res://art/materials/abyss_duelist_echo.tres")
## Colours of its cut, colder than those of the true one.
const FX_LOOK := preload("res://art/vfx/demon/looks/void.tres")
const BURST := preload("res://entities/enemy/demon/demon_burst.tscn")
## Game seconds it still stands after its cut.
const FADE := 0.35
const STRENGTH := 0.7

var _model: AbyssDuelistModel
var _strike: DemonStrike
var _area: DemonArea
var _blow_material: Material
var _delay := 1.0
var _age := 0.0
var _struck := false


func repeat(maker: DemonBoss, area: DemonArea, m: DemonBossMove, delay: float) -> void:
	rotation.y = maker.rotation.y
	_area = area
	_strike = maker.strike_of(m.power)
	_strike.push = m.push
	_blow_material = maker.boss().blow_material
	_delay = maxf(delay, 0.01)
	_model = (load(MODEL_PATH) as PackedScene).instantiate() as AbyssDuelistModel
	add_child(_model)
	for mesh: MeshInstance3D in _model.find_children("*", "MeshInstance3D", true, false):
		mesh.material_override = LOOK
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_model.show_second_sword(maker.stage >= 2)
	_model.copy_pose(m.pose, 0.0, 0.0)
	_area.mark(_delay)


func _physics_process(delta: float) -> void:
	if _strike == null:
		return
	_age += delta * TimeManager.arena_scale_for(self)
	if _struck:
		_model.copy_pose(_model.held_pose, 0.0, 1.0 - (_age - _delay) / FADE)
		if _age >= _delay + FADE:
			queue_free()
		return
	_model.copy_pose(_model.held_pose, _age / _delay, 0.0)
	if _age < _delay:
		return
	_struck = true
	_strike.land_in(get_tree(), _area)
	var spikes := BURST.instantiate() as DemonBurst
	get_parent().add_child(spikes)
	spikes.burst(_area, _blow_material, FX_LOOK, STRENGTH)
	DemonSweep.arc(get_parent(), _area.origin + Vector3.UP * AbyssDuelist.SWEEP_HEIGHT, _area.way, _area.reach, _area.arc_deg, FX_LOOK)
	EventBus.sfx_requested.emit(&"enemy_siege", global_position, -1)


## Taken away before its cut, it takes its warning along.
func _exit_tree() -> void:
	if _strike != null and not _struck:
		_area.unmark()
