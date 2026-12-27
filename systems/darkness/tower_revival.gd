class_name TowerRevival
extends Node3D
## The fire the commander has given to a fallen tower: it burns on the rubble, grows with every soul, and with
## DarknessData.revive_souls of them the tower stands up again as it fell, with all its HP. SoulLamps feeds it.

const FLAME := preload("res://art/materials/dark_point_lamp_flame.tres")
## Size of the flame of one soul and of the last one, in metres.
const FLAME_SIZE := Vector2(1.2, 1.44)
const FLAME_LEAST := 0.5
const FLAME_MOST := 2.2
const FLAME_SPEED := 5.0
const LABEL_HEIGHT := 3.4

var slot: Slot
var souls := 0
## The commander is close enough to give. Kept by SoulLamps.
var hero_near := false
var _need := 1
var _flame := MeshInstance3D.new()
var _label := Label3D.new()


static func on(fallen: Slot, need: int) -> TowerRevival:
	var revival := TowerRevival.new()
	revival.slot = fallen
	revival._need = maxi(1, need)
	return revival


func _ready() -> void:
	var quad := QuadMesh.new()
	quad.size = FLAME_SIZE
	quad.center_offset = Vector3.UP * FLAME_SIZE.y * 0.5
	_flame.mesh = quad
	_flame.material_override = FLAME
	_flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_flame.scale = Vector3.ONE * 0.01
	add_child(_flame)
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.no_depth_test = true
	_label.font_size = 64
	_label.pixel_size = 0.006
	_label.outline_size = 16
	_label.position.y = LABEL_HEIGHT
	add_child(_label)
	_show_count()


## One more soul. True when it was the last one needed.
func add_soul() -> bool:
	souls += 1
	_show_count()
	return souls >= _need


func _show_count() -> void:
	_label.text = tr(&"hud.tower_revival").format({"souls": souls, "need": _need})


func _process(delta: float) -> void:
	_label.visible = hero_near or souls > 0
	var wanted := lerpf(FLAME_LEAST, FLAME_MOST, float(souls) / _need) if souls > 0 else 0.0
	_flame.scale = Vector3.ONE * maxf(lerpf(_flame.scale.x, wanted, 1.0 - exp(-FLAME_SPEED * delta)), 0.01)
	_flame.visible = _flame.scale.x > 0.03
