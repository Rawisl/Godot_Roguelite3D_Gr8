class_name UnitVanish
extends RefCounted
## A unit that goes without being killed: its body turns to one mass of ash with a lit rim, which is eaten away
## block by block from the ground up, and the unit is freed at the end. Works on any model: the look is laid over
## every solid mesh, skinned or not, and everything else hung on the unit is hidden.
## The unit has to be out of the game already (see Enemy.cull): this only shows it going.

## Its colours and the size of the blocks: enemy_vanish in art/palette.md.
const LOOK := preload("res://art/materials/enemy_vanish.tres")
## Game seconds one unit takes, and at most how much later than the first one it starts.
const SECONDS := 0.7
const SPREAD := 0.25


static func play(unit: Node3D) -> void:
	# Nothing to see of a unit the dark hides.
	if unit.get(&"in_dark") == true:
		unit.queue_free()
		return
	var clips := unit.get(&"anim_player") as AnimationPlayer
	if clips != null:
		clips.pause()
	var body := HitReactionManager.body_meshes(unit)
	var look := LOOK.duplicate() as ShaderMaterial
	for node in unit.find_children("*", "GeometryInstance3D", true, false):
		var mesh := node as GeometryInstance3D
		if not body.has(mesh):
			mesh.visible = false
			continue
		mesh.material_override = look
		mesh.material_overlay = null
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# It runs on under a pause: the film of a won run stops the tree the moment the last boss falls.
	var tween := unit.create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tween.tween_interval(randf() * SPREAD)
	tween.tween_method(func(share: float) -> void: look.set_shader_parameter(&"dissolve", share), 0.0, 1.0, SECONDS)
	tween.tween_callback(unit.queue_free)
