class_name DodgeGlow
extends Node
## Purple shell over the commander's body while the dodge recharges, the glow the Skeletal
## Centipede gets after a roll. Child of the commander; the commander calls set_active every tick.

## Same material as the boss: colour and shell size are tuned in boss_roll_body_glow.tres.
@export var glow_material: Material = preload("res://art/materials/boss_roll_body_glow.tres")

var _glow: ShaderMaterial
var _meshes: Array = []
var _on: bool = false


func _ready() -> void:
	_glow = glow_material.duplicate() as ShaderMaterial
	_glow.set_shader_parameter(&"glow", 1.0)
	set_process(false)


func set_active(on: bool) -> void:
	if on == _on:
		return
	_on = on
	if on:
		_meshes = HitReactionManager.body_meshes(get_parent())
		for mesh in _meshes:
			var geometry := mesh as GeometryInstance3D
			if geometry.material_overlay == null:
				geometry.material_overlay = _glow
	set_process(not on)
	if not on:
		_clear()


## A hit flash that began over the glow hands it back when it ends, so the shell is cleared
## again until every mesh is free.
func _process(_delta: float) -> void:
	if _clear():
		set_process(false)


## Takes the shell off every mesh; true when no mesh holds any overlay any more.
func _clear() -> bool:
	var free := true
	for mesh in _meshes:
		if not is_instance_valid(mesh):
			continue
		var geometry := mesh as GeometryInstance3D
		if geometry.material_overlay == _glow:
			geometry.material_overlay = null
		elif geometry.material_overlay != null:
			free = false
	return free
