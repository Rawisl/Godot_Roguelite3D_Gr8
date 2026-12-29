class_name RaisedPillar
extends StaticBody3D
## A stone pillar that is forced up out of the ground for a while, as good to hide behind as those of the map. A blow brings
## it down like them (StonePillars.topple), and it crumbles when it is let go.

const PillarFall := preload("res://levels/dark_point/pillar_fall.gd")
const PIECE := &"ENV_11_Stone_Pillar_A"
const RADIUS := 1.15
const SIZE := 0.82
const HEIGHT := 5.0
const RISE_TIME := 0.45
const SINK_TIME := 0.4

var body := CollisionShape3D.new()
var _model := MeshInstance3D.new()
var _look: DemonFxLook
var _age := 0.0
var _sinks := -1.0


func _init() -> void:
	name = "RaisedPillar"
	collision_layer = 1 | Tower.SHOT_BLOCKER_LAYER
	collision_mask = 0


## Before it goes into the tree.
func dress(look: DemonFxLook) -> RaisedPillar:
	_look = look
	return self


func _ready() -> void:
	var shape := CylinderShape3D.new()
	shape.radius = RADIUS
	shape.height = HEIGHT * SIZE
	body.shape = shape
	body.position.y = shape.height * 0.5
	body.add_to_group(StonePillars.GROUP)
	add_child(body)
	_model.mesh = KitPieces.mesh_of(PIECE)
	_model.material_override = KitPieces.MATERIAL
	_model.scale = Vector3.ONE * SIZE
	add_child(_model)
	_stand(0.0)
	AbyssShock.roll(get_parent(), global_position + Vector3.UP * 0.05, 2.6, _look, 0.6, 0.35)
	AbyssRupture.burst(get_parent(), global_position, 2.2, 6, _look, 0.7).with_stones(5, 6).smoulder(0.8)
	AbyssSparks.throw(get_parent(), AbyssSparks.Kind.SMOKE, global_position + Vector3.UP * 0.2, Vector3.UP, 6, _look, 3.0, 80.0, 0.8)


func _process(delta: float) -> void:
	delta *= TimeManager.arena_scale_for(self)
	_age += delta
	if _sinks < 0.0:
		_stand(minf(_age / RISE_TIME, 1.0))
		return
	_sinks += delta
	_stand(1.0 - _sinks / SINK_TIME)
	if _sinks >= SINK_TIME:
		queue_free()


func _stand(share: float) -> void:
	var up := 1.0 - pow(1.0 - clampf(share, 0.0, 1.0), 3.0)
	_model.position.y = -HEIGHT * SIZE * (1.0 - up)


## A blow has struck it.
func fall(way: Vector3) -> void:
	_give_way()
	var down := PillarFall.new()
	get_parent().add_child(down)
	down.start(_model.mesh, _model.material_override, _model.global_transform, way, _look)
	queue_free()


## It is needed no more.
func crumble() -> void:
	if _sinks >= 0.0:
		return
	_give_way()
	_sinks = 0.0
	AbyssSparks.throw(get_parent(), AbyssSparks.Kind.CHIP, global_position + Vector3.UP * 1.5, Vector3.UP, 12, _look, 5.0, 85.0, 1.0)
	AbyssSparks.throw(get_parent(), AbyssSparks.Kind.SMOKE, global_position + Vector3.UP * 0.6, Vector3.UP, 7, _look, 2.5, 85.0, 1.0)


func _give_way() -> void:
	body.remove_from_group(StonePillars.GROUP)
	body.set_deferred(&"disabled", true)
