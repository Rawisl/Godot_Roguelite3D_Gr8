class_name DodgeTrail
extends Node
## What the commander shows while the dodge recharges, the speed-up after a dash: speed lines
## streaming behind it from feet to head, the lines of the Skeletal Centipede's roll. Child of the
## commander, or of another player's effects; whoever holds it calls set_active every tick.

## The boss's speed lines material (boss_roll_line in art/palette.md).
@export var lines_material: Material = preload("res://art/materials/boss_roll_speed_lines.tres")
## Lines behind the body: how many, how high the column goes, how far behind the model and how wide.
@export var line_count: int = 26
@export var line_column_height: float = 1.3
## Negative starts the lines in front of the model origin, inside the body, which hides their first part.
@export var line_distance: float = -0.22
@export var line_spread: float = 0.3
@export var line_length_min: float = 0.3
@export var line_length_max: float = 0.7
## Seconds the lines take to fade in and out.
@export var line_fade_time: float = 0.12

## The model the lines hang behind, set before this enters the tree; left empty, the parent's "Model" is looked for.
var model: Node3D
var _lines: RollSpeedLines
var _lines_level: float = 0.0
var _on: bool = false


func _ready() -> void:
	_build_lines()
	set_process(false)


func set_active(on: bool) -> void:
	if _lines == null or on == _on:
		return
	_on = on
	set_process(true)


## Fades the lines in or out, and stops once they are gone.
func _process(delta: float) -> void:
	var target := 1.0 if _on else 0.0
	_lines_level = move_toward(_lines_level, target, delta / maxf(line_fade_time, 0.01))
	ShaderParams.set_param(_lines, &"intensity", _lines_level)
	_lines.visible = _lines_level > 0.0
	if not _on and is_zero_approx(_lines_level):
		set_process(false)


func _build_lines() -> void:
	if model == null:
		model = get_parent().find_child("Model", true, false) as Node3D
	if model == null:
		return
	_lines = RollSpeedLines.new()
	_lines.name = "DodgeSpeedLines"
	_lines.line_count = line_count
	_lines.column_height = line_column_height
	_lines.radius = line_distance
	_lines.overlap = 0.0
	_lines.x_spread = line_spread
	_lines.length_min = line_length_min
	_lines.length_max = line_length_max
	_lines.material_override = lines_material
	_lines.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# The hit flash leaves the effect's own mesh alone.
	_lines.add_to_group(HitReactionManager.NO_FLASH_GROUP)
	_lines.hide()
	model.add_child(_lines)
	ShaderParams.set_param(_lines, &"intensity", 0.0)
