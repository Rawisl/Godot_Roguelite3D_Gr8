class_name TowerSlowMark
extends MeshInstance3D

## Mark over a tower whose fire rate is slowed by a Sniper hit (TWR-19, CMB-17): a small
## billboard diamond above the roof, shown while status_effect_changed says FIRE_SLOW is on for
## this tower's slot. No toast. Colour in art/materials/tower_fire_slow_mark.tres and art/palette.md.

const MATERIAL := preload("res://art/materials/tower_fire_slow_mark.tres")
const EFFECT_ID := &"FIRE_SLOW"
const HEIGHT := 4.2
const SIZE := 0.6

var _tower: Node


func _ready() -> void:
	_tower = get_parent()
	var quad := QuadMesh.new()
	quad.size = Vector2(SIZE, SIZE)
	mesh = quad
	material_override = MATERIAL
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	position = Vector3(0.0, HEIGHT, 0.0)
	rotation_degrees = Vector3(0.0, 0.0, 45.0)
	visible = false
	EventBus.status_effect_changed.connect(_on_status_effect_changed)


func _on_status_effect_changed(target_kind: StringName, target_id: StringName, effect_id: StringName, active: bool, _duration: float) -> void:
	if target_kind != &"TOWER" or effect_id != EFFECT_ID or _tower == null:
		return
	if target_id != _tower.get(&"slot_id"):
		return
	visible = active
