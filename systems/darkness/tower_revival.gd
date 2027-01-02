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
## How much bigger the flame flares as a soul lands in it, and how fast that is over.
const FLARE := 0.35
const FLARE_FADE := 1.6

var slot: Slot
var souls := 0
## The commander is close enough to give. Kept by SoulLamps.
var hero_near := false
var _need := 1
var _flared := 0.0
var _flame_size := 0.0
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


## Co-op client: as many as the server has counted.
func follow(count: int) -> void:
	if count == souls:
		return
	souls = count
	take_soul()
	_show_count()


## A soul lands on the rubble.
func take_soul() -> void:
	if GameState.get_setting(&"reduced_motion", false) != true:
		_flared = FLARE


## The tower stands up out of its fire: a pillar of it, a wave of light and embers.
static func blaze(level: Node, at: Vector3, look: DemonFxLook) -> void:
	AbyssFlash.light(level, at + Vector3.UP * 2.0, look, 11.0, 5.0, 0.5)
	AbyssFire.rise(level, at, 6.0, 1.6, look, 0.9)
	AbyssShock.roll(level, at, 6.0, look, 1.2, 0.45)
	AbyssSparks.throw(level, AbyssSparks.Kind.EMBER, at + Vector3.UP, Vector3.UP, 24, look, 11.0, 60.0, 0.8)
	AbyssSparks.throw(level, AbyssSparks.Kind.MOTE, at + Vector3.UP, Vector3.UP, 12, look, 4.0, 80.0, 1.2)


func _show_count() -> void:
	_label.text = tr(&"hud.tower_revival").format({"souls": souls, "need": _need})


func _process(delta: float) -> void:
	_label.visible = hero_near or souls > 0
	var wanted := lerpf(FLAME_LEAST, FLAME_MOST, float(souls) / _need) if souls > 0 else 0.0
	_flame_size = lerpf(_flame_size, wanted, 1.0 - exp(-FLAME_SPEED * delta))
	_flared = move_toward(_flared, 0.0, delta * FLARE_FADE)
	_flame.scale = Vector3.ONE * maxf(_flame_size * (1.0 + _flared), 0.01)
	_flame.visible = _flame_size > 0.03
