extends Node3D
## Slash trails of the Fox Commander combo (ribbons swept in Blender, one per combo hit).
## The melee clips key each ribbon's visible and trail_time (on the ribbon's own material copy), so
## this script only gives each ribbon its life and opacity.
## "Reduce flashing" (setting reduce_flash) hides the bright white trails through the shader's
## opacity instead of visible, which the clips would set back on the next hit.
## Skills reuse the melee clips, so the commander hides the trails the same way while a skill runs
## (set_skill_hidden); the trails belong to the plain sword combo only.
## The trails stay out of the hit flash: its overlay would draw the whole ribbon in flat white,
## ignoring the shader's fade, so a hit during a slash showed a pale disc round the commander.

var _reduce_flash := false
var _skill_hidden := false


func _ready() -> void:
	add_to_group(HitReactionManager.NO_FLASH_GROUP)
	# The first write copies the shared material for each ribbon, so the clips can key trail_time
	# per ribbon. Each ribbon states its own life in its "trail_life" metadata.
	for mesh in find_children("*", "GeometryInstance3D", true, false):
		if mesh.has_meta(&"trail_life"):
			ShaderParams.set_param(mesh as GeometryInstance3D, &"life", float(mesh.get_meta(&"trail_life")))
	_reduce_flash = GameState.get_setting(&"reduce_flash", false) == true
	_apply()
	EventBus.settings_changed.connect(_on_settings_changed)


## Hides every trail while a skill plays a melee clip. When the skill ends the ribbons the clip
## turned on are hidden before the opacity comes back, so none of them shows up late; the next
## slash keys its own ribbon visible again.
func set_skill_hidden(hidden: bool) -> void:
	if hidden == _skill_hidden:
		return
	_skill_hidden = hidden
	if not hidden:
		for mesh in find_children("*", "GeometryInstance3D", true, false):
			(mesh as GeometryInstance3D).visible = false
	_apply()


func is_skill_hidden() -> bool:
	return _skill_hidden


func _on_settings_changed(_section: StringName, key: StringName, value: Variant) -> void:
	if key == &"reduce_flash":
		_reduce_flash = value == true
		_apply()


func _apply() -> void:
	var opacity := 0.0 if _reduce_flash or _skill_hidden else 1.0
	for mesh in find_children("*", "GeometryInstance3D", true, false):
		ShaderParams.set_param(mesh as GeometryInstance3D, &"opacity", opacity)
