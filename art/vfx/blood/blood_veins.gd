class_name BloodVeins
extends RefCounted
## Veins that light up under the skin of a body made of loose parts: a shell a hair over each part, all dark until
## show_power(). Light runs along them to the heart, and a front can drain them from the hands inward.

const LOOK := preload("res://art/materials/blood_veins.tres")

var _shells: Array[MeshInstance3D] = []


## Wraps the parts of these names, every part when there are none.
func _init(model: Node3D, parts: Array[String], look: DemonFxLook, material: Material = LOOK) -> void:
	for body: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		if not parts.is_empty() and not parts.has(String(body.name)):
			continue
		if body.is_in_group(HitReactionManager.NO_FLASH_GROUP):
			continue
		var shell := MeshInstance3D.new()
		shell.name = "Veins"
		shell.mesh = body.mesh
		shell.material_override = material
		shell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		shell.visible = false
		shell.add_to_group(DarkVeil.SHOWN_GROUP)
		shell.add_to_group(HitReactionManager.NO_FLASH_GROUP)
		body.add_child(shell)
		look.paint(shell)
		_shells.append(shell)


## power 0 hides them. reach is how many metres from the heart they are still lit: small, and only the breast is left.
func show_power(power: float, clock: float, heart: Vector3, reach: float = 100.0) -> void:
	for shell in _shells:
		# A part of the body can go before the body does, and takes its shell along.
		if not is_instance_valid(shell):
			continue
		shell.visible = power > 0.01
		if shell.visible:
			ShaderParams.set_param(shell, &"power", power)
			ShaderParams.set_param(shell, &"clock", clock)
			ShaderParams.set_param(shell, &"heart", heart)
			ShaderParams.set_param(shell, &"reach", reach)


## Takes the shells off a body that lives on.
func strip() -> void:
	for shell: Variant in _shells:
		if is_instance_valid(shell):
			(shell as Node).queue_free()
	_shells.clear()
