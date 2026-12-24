extends Node3D
## Model of a stealth unit (the Assassin). Draws every mesh at the unit's stealth opacity through
## its material: the opacity comes from the EnemyData of the unit above the model
## (stealth_opacity when is_stealth is on), never from a value in this script. Without a unit
## above it (a preview or a test) preview_opacity is used.
## Under an Enemy it follows is_in_stealth(): it fades to whole when the unit is revealed and back to
## the stealth opacity, with a smeared edge, when it is hidden again.
## The material is copied once per model, so each Assassin can have its own opacity.

@export var material: ShaderMaterial = preload("res://contents/assets/characters/enemy and boss/textures/assassin_material.tres")
## The eyes glow through the dark body; same opacity as the rest.
@export var eyes_material: ShaderMaterial = preload("res://contents/assets/characters/enemy and boss/textures/assassin_eyes.tres")
## Opacity shown when no unit data is found.
@export_range(0.0, 1.0) var preview_opacity := 0.5
## Seconds to go from hidden to whole and back.
@export var fade_seconds := 0.35
## How far the edges of a hidden unit break up into drifting noise (0 none).
@export_range(0.0, 1.0) var hidden_smear := 0.85

var _material: ShaderMaterial
var _eyes: ShaderMaterial
var _unit: Enemy


func _ready() -> void:
	_material = material.duplicate() as ShaderMaterial
	_eyes = eyes_material.duplicate() as ShaderMaterial
	for node in find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		mesh.material_override = _eyes if String(mesh.name).ends_with("Eyes") else _material
	set_opacity(_unit_opacity())
	_unit = _find_unit()
	set_process(_unit != null and _unit.data != null and _unit.data.is_stealth)
	if is_processing():
		_set_smear(hidden_smear)


func _process(delta: float) -> void:
	var hidden := _unit.data.stealth_opacity
	var goal := hidden if _unit.is_in_stealth() else 1.0
	var opacity := get_opacity()
	if is_equal_approx(opacity, goal):
		return
	opacity = move_toward(opacity, goal, (1.0 - hidden) * delta / maxf(fade_seconds, 0.01))
	set_opacity(opacity)
	_set_smear(hidden_smear * clampf(inverse_lerp(1.0, hidden, opacity), 0.0, 1.0))


func set_opacity(value: float) -> void:
	_material.set_shader_parameter(&"opacity", clampf(value, 0.0, 1.0))
	_eyes.set_shader_parameter(&"opacity", clampf(value, 0.0, 1.0))


func get_opacity() -> float:
	return float(_material.get_shader_parameter(&"opacity"))


func _set_smear(value: float) -> void:
	_material.set_shader_parameter(&"smear", value)
	_eyes.set_shader_parameter(&"smear", value)


func _find_unit() -> Enemy:
	var n := get_parent()
	while n != null:
		if n is Enemy:
			return n as Enemy
		n = n.get_parent()
	return null


func _unit_opacity() -> float:
	var n := get_parent()
	while n != null:
		var data: Variant = n.get(&"data")
		if data is Resource and data.get(&"is_stealth") != null:
			return float(data.get(&"stealth_opacity")) if data.get(&"is_stealth") else 1.0
		n = n.get_parent()
	return preview_opacity
